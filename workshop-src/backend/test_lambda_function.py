"""
Kiểm thử đơn vị cho lambda_function.py, chạy được trên máy, không cần tài khoản AWS.

Cách chạy (cần Python 3.10+ và boto3):
    pip install boto3
    python -m unittest -v test_lambda_function.py

botocore Stubber thay cho Bedrock thật: nó kiểm tra tham số gửi đi có đúng
cấu trúc API không, rồi trả về một response giả định sẵn.
"""

import base64
import json
import os
import unittest

# Đặt biến môi trường TRƯỚC khi import module (module đọc chúng lúc import).
os.environ.setdefault("AWS_DEFAULT_REGION", "ap-southeast-2")
os.environ.setdefault("AWS_ACCESS_KEY_ID", "testing")
os.environ.setdefault("AWS_SECRET_ACCESS_KEY", "testing")
os.environ["KB_ID"] = "TESTKB1234"
os.environ["MODEL_ARN"] = "arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0"

from botocore.stub import ANY, Stubber  # noqa: E402

import lambda_function as fn  # noqa: E402


class FakeContext:
    aws_request_id = "req-test-001"


def http_event(body, base64_encoded=False):
    """Tạo event giống HTTP API (payload 2.0) gửi cho Lambda."""
    if base64_encoded:
        body = base64.b64encode(body.encode("utf-8")).decode("ascii")
    return {
        "version": "2.0",
        "routeKey": "POST /ask",
        "rawPath": "/ask",
        "headers": {"content-type": "application/json"},
        "requestContext": {"http": {"method": "POST", "path": "/ask"}},
        "body": body,
        "isBase64Encoded": base64_encoded,
    }


SAMPLE_RESPONSE = {
    "output": {"text": "Nhân viên chính thức được hưởng **12 ngày phép năm**."},
    "citations": [
        {
            "generatedResponsePart": {
                "textResponsePart": {"text": "12 ngày phép năm", "span": {"start": 0, "end": 49}}
            },
            "retrievedReferences": [
                {
                    "content": {"text": "Nhân viên chính thức được hưởng   12 ngày phép năm."},
                    "location": {
                        "type": "S3",
                        "s3Location": {"uri": "s3://rag-docs-demo/chinh-sach-nghi-phep.md"},
                    },
                },
                {
                    # Cùng file, đoạn khác: phải gộp, chỉ hiện một nguồn.
                    "content": {"text": "Cứ đủ 5 năm làm việc, số ngày phép được cộng thêm 1 ngày."},
                    "location": {
                        "type": "S3",
                        "s3Location": {"uri": "s3://rag-docs-demo/chinh-sach-nghi-phep.md"},
                    },
                },
            ],
        }
    ],
    "sessionId": "session-1",
}


class LambdaHandlerTests(unittest.TestCase):
    def setUp(self):
        self.stubber = Stubber(fn._bedrock)
        self.stubber.activate()

    def tearDown(self):
        self.stubber.deactivate()

    def call(self, body, **kwargs):
        result = fn.lambda_handler(http_event(body, **kwargs), FakeContext())
        return result["statusCode"], json.loads(result["body"])

    def test_tra_loi_kem_nguon_va_gop_nguon_trung(self):
        expected_params = {
            "input": {"text": "Nhân viên chính thức được bao nhiêu ngày phép năm?"},
            "retrieveAndGenerateConfiguration": {
                "type": "KNOWLEDGE_BASE",
                "knowledgeBaseConfiguration": {
                    "knowledgeBaseId": "TESTKB1234",
                    "modelArn": os.environ["MODEL_ARN"],
                    "retrievalConfiguration": {"vectorSearchConfiguration": {"numberOfResults": 5}},
                    "generationConfiguration": ANY,
                },
            },
        }
        self.stubber.add_response("retrieve_and_generate", SAMPLE_RESPONSE, expected_params)

        status, body = self.call(json.dumps({"question": "  Nhân viên chính thức được bao nhiêu ngày phép năm?  "}))

        self.assertEqual(status, 200)
        self.assertIn("12 ngày", body["answer"])
        self.assertNotIn("**", body["answer"])  # bỏ ký hiệu Markdown trước khi trả về
        self.assertEqual(len(body["sources"]), 1)
        self.assertEqual(body["sources"][0]["file"], "chinh-sach-nghi-phep.md")
        self.assertNotIn("   ", body["sources"][0]["excerpt"])  # khoảng trắng thừa đã được gọn lại
        self.stubber.assert_no_pending_responses()

    def test_prompt_giu_bien_bat_buoc(self):
        self.assertIn("$search_results$", fn.PROMPT_TEMPLATE)
        self.assertIn("$output_format_instructions$", fn.PROMPT_TEMPLATE)

    def test_cau_hoi_rong_tra_400_khong_goi_bedrock(self):
        status, body = self.call(json.dumps({"question": "   "}))
        self.assertEqual(status, 400)
        self.assertEqual(body["error"], "Vui lòng nhập câu hỏi.")
        self.stubber.assert_no_pending_responses()

    def test_cau_hoi_qua_dai_tra_400(self):
        status, body = self.call(json.dumps({"question": "a" * 501}))
        self.assertEqual(status, 400)
        self.assertIn("500", body["error"])

    def test_body_khong_phai_json_tra_400(self):
        status, _ = self.call("đây không phải JSON")
        self.assertEqual(status, 400)

    def test_body_base64_van_doc_duoc(self):
        self.stubber.add_response("retrieve_and_generate", SAMPLE_RESPONSE, None)
        status, _ = self.call(json.dumps({"question": "Phép năm?"}), base64_encoded=True)
        self.assertEqual(status, 200)

    def test_bedrock_qua_tai_tra_429(self):
        self.stubber.add_client_error("retrieve_and_generate", service_error_code="ThrottlingException")
        status, body = self.call(json.dumps({"question": "Phép năm?"}))
        self.assertEqual(status, 429)
        self.assertIn("bận", body["error"])

    def test_sai_kb_id_tra_502_khong_lo_chi_tiet(self):
        self.stubber.add_client_error(
            "retrieve_and_generate",
            service_error_code="ResourceNotFoundException",
            service_message="Knowledge base TESTKB1234 not found",
        )
        status, body = self.call(json.dumps({"question": "Phép năm?"}))
        self.assertEqual(status, 502)
        self.assertNotIn("TESTKB1234", body["error"])

    def test_khong_co_citation_van_tra_loi(self):
        self.stubber.add_response(
            "retrieve_and_generate",
            {"output": {"text": fn.NOT_FOUND_ANSWER}, "citations": [], "sessionId": "session-2"},
            None,
        )
        status, body = self.call(json.dumps({"question": "Giá vàng hôm nay?"}))
        self.assertEqual(status, 200)
        self.assertEqual(body["sources"], [])

    def test_thieu_cau_hinh_thi_lambda_bao_loi(self):
        original = fn.KB_ID
        fn.KB_ID = ""
        try:
            with self.assertRaises(RuntimeError):
                fn.lambda_handler(http_event(json.dumps({"question": "Phép năm?"})), FakeContext())
        finally:
            fn.KB_ID = original


if __name__ == "__main__":
    unittest.main()
