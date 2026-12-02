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
from unittest import mock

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


def http_event(body, base64_encoded=False, route="POST /ask", claims=None, headers=None):
    """Tạo event giống HTTP API (payload 2.0) gửi cho Lambda.

    claims: thông tin người dùng mà JWT authorizer chuyển tới (bản mở rộng, mục 5.9).
    """
    if base64_encoded:
        body = base64.b64encode(body.encode("utf-8")).decode("ascii")
    path = route.split(" ", 1)[1]
    request_context = {"http": {"method": "POST", "path": path}}
    if claims is not None:
        request_context["authorizer"] = {"jwt": {"claims": claims, "scopes": None}}
    return {
        "version": "2.0",
        "routeKey": route,
        "rawPath": path,
        "headers": {"content-type": "application/json", **(headers or {})},
        "requestContext": request_context,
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


EMPLOYEE = {"sub": "user-nv-01", "cognito:groups": "[nhan-vien]"}
MANAGER = {"sub": "user-ql-01", "cognito:groups": "[quan-ly]"}


class ExtensionTests(unittest.TestCase):
    """Phần mở rộng (mục 5.9): mỗi ca chỉ bật đúng tính năng đang kiểm tra."""

    def setUp(self):
        self.bedrock = Stubber(fn._bedrock)
        self.dynamodb = Stubber(fn._dynamodb)
        self.bedrock.activate()
        self.dynamodb.activate()

    def tearDown(self):
        self.bedrock.deactivate()
        self.dynamodb.deactivate()

    def call(self, body, **kwargs):
        result = fn.lambda_handler(http_event(body, **kwargs), FakeContext())
        return result["statusCode"], json.loads(result["body"])

    def expect_filter(self, levels):
        expected_params = {
            "input": {"text": "Quỹ thưởng năm nay?"},
            "retrieveAndGenerateConfiguration": {
                "type": "KNOWLEDGE_BASE",
                "knowledgeBaseConfiguration": {
                    "knowledgeBaseId": "TESTKB1234",
                    "modelArn": os.environ["MODEL_ARN"],
                    "retrievalConfiguration": {
                        "vectorSearchConfiguration": {
                            "numberOfResults": 5,
                            "filter": {"in": {"key": "access_level", "value": levels}},
                        }
                    },
                    "generationConfiguration": ANY,
                },
            },
        }
        self.bedrock.add_response("retrieve_and_generate", SAMPLE_RESPONSE, expected_params)

    def test_doc_nhom_tu_claim_cua_jwt(self):
        self.assertEqual(fn._parse_groups("[nhan-vien quan-ly]"), {"nhan-vien", "quan-ly"})
        self.assertEqual(fn._parse_groups(["quan-ly"]), {"quan-ly"})
        self.assertEqual(fn._parse_groups(None), set())

    @mock.patch.object(fn, "ENABLE_ACCESS_FILTER", True)
    def test_quan_ly_duoc_xem_tai_lieu_all_va_manager(self):
        self.expect_filter(["all", "manager"])
        status, _ = self.call(json.dumps({"question": "Quỹ thưởng năm nay?"}), claims=MANAGER)
        self.assertEqual(status, 200)
        self.bedrock.assert_no_pending_responses()

    @mock.patch.object(fn, "ENABLE_ACCESS_FILTER", True)
    def test_nhan_vien_chi_duoc_xem_tai_lieu_all(self):
        self.expect_filter(["all"])
        status, _ = self.call(json.dumps({"question": "Quỹ thưởng năm nay?"}), claims=EMPLOYEE)
        self.assertEqual(status, 200)
        self.bedrock.assert_no_pending_responses()

    @mock.patch.object(fn, "REQUIRE_AUTH", True)
    def test_chua_dang_nhap_tra_401_khong_goi_bedrock(self):
        status, body = self.call(json.dumps({"question": "Phép năm?"}))
        self.assertEqual(status, 401)
        self.assertIn("đăng nhập", body["error"])
        self.bedrock.assert_no_pending_responses()

    @mock.patch.object(fn, "ORIGIN_SECRET", "chuoi-bi-mat")
    def test_goi_thang_api_khong_qua_cloudfront_tra_403(self):
        status, _ = self.call(json.dumps({"question": "Phép năm?"}), headers={"x-origin-verify": "doan-bua"})
        self.assertEqual(status, 403)
        self.bedrock.add_response("retrieve_and_generate", SAMPLE_RESPONSE, None)
        status, _ = self.call(json.dumps({"question": "Phép năm?"}), headers={"x-origin-verify": "chuoi-bi-mat"})
        self.assertEqual(status, 200)

    @mock.patch.object(fn, "USAGE_TABLE", "rag-usage")
    def test_vuot_gioi_han_moi_ngay_tra_429_khong_goi_bedrock(self):
        self.dynamodb.add_client_error("update_item", service_error_code="ConditionalCheckFailedException")
        status, body = self.call(json.dumps({"question": "Phép năm?"}), claims=EMPLOYEE)
        self.assertEqual(status, 429)
        self.assertEqual(body["code"], "DAILY_LIMIT")
        self.bedrock.assert_no_pending_responses()

    @mock.patch.object(fn, "USAGE_TABLE", "rag-usage")
    def test_con_luot_hoi_thi_dem_roi_goi_bedrock(self):
        expected_key = {"pk": {"S": ANY}}
        self.dynamodb.add_response("update_item", {}, {
            "TableName": "rag-usage", "Key": expected_key, "UpdateExpression": ANY,
            "ConditionExpression": ANY, "ExpressionAttributeNames": ANY, "ExpressionAttributeValues": ANY,
        })
        self.bedrock.add_response("retrieve_and_generate", SAMPLE_RESPONSE, None)
        status, body = self.call(json.dumps({"question": "Phép năm?"}), claims=EMPLOYEE)
        self.assertEqual(status, 200)
        self.assertEqual(body["requestId"], "req-test-001")
        self.dynamodb.assert_no_pending_responses()

    @mock.patch.object(fn, "GUARDRAIL_ID", "gr-test")
    @mock.patch.object(fn, "GUARDRAIL_VERSION", "1")
    def test_guardrail_chan_thi_khong_hien_nguon(self):
        blocked = dict(SAMPLE_RESPONSE, output={"text": fn.BLOCKED_OUTPUT_MESSAGE}, guardrailAction="INTERVENED")
        self.bedrock.add_response("retrieve_and_generate", blocked, {
            "input": ANY,
            "retrieveAndGenerateConfiguration": {
                "type": "KNOWLEDGE_BASE",
                "knowledgeBaseConfiguration": {
                    "knowledgeBaseId": ANY, "modelArn": ANY, "retrievalConfiguration": ANY,
                    "generationConfiguration": {
                        "promptTemplate": ANY, "inferenceConfig": ANY,
                        "guardrailConfiguration": {"guardrailId": "gr-test", "guardrailVersion": "1"},
                    },
                },
            },
        })
        status, body = self.call(json.dumps({"question": "Phép năm?"}))
        self.assertEqual(status, 200)
        self.assertTrue(body["blocked"])
        self.assertEqual(body["sources"], [])

    @mock.patch.object(fn, "GUARDRAIL_ID", "gr-test")
    def test_guardrail_che_du_lieu_ca_nhan_van_hien_nguon(self):
        masked = dict(SAMPLE_RESPONSE, output={"text": "Số CCCD trong hồ sơ là {CCCD}."}, guardrailAction="INTERVENED")
        self.bedrock.add_response("retrieve_and_generate", masked, None)
        status, body = self.call(json.dumps({"question": "Số CCCD trong hồ sơ?"}))
        self.assertEqual(status, 200)
        self.assertNotIn("blocked", body)
        self.assertEqual(len(body["sources"]), 1)

    @mock.patch.object(fn, "FEEDBACK_TABLE", "rag-feedback")
    def test_phan_hoi_cau_sai_luu_ca_cau_hoi_va_cau_tra_loi(self):
        self.dynamodb.add_response("put_item", {}, {
            "TableName": "rag-feedback",
            "Item": {
                "pk": {"S": "req-abc"}, "rating": {"S": "down"}, "role": {"S": "employee"},
                "createdAt": ANY, "expiresAt": ANY,
                "question": {"S": "Phép năm?"}, "answer": {"S": "Sai rồi"},
            },
        })
        payload = {"requestId": "req-abc", "rating": "down", "question": "Phép năm?", "answer": "Sai rồi"}
        status, body = self.call(json.dumps(payload), route="POST /feedback", claims=EMPLOYEE)
        self.assertEqual(status, 200)
        self.assertTrue(body["ok"])
        self.dynamodb.assert_no_pending_responses()

    @mock.patch.object(fn, "FEEDBACK_TABLE", "rag-feedback")
    def test_phan_hoi_rating_sai_tra_400(self):
        status, _ = self.call(json.dumps({"requestId": "req-abc", "rating": "5 sao"}), route="POST /feedback")
        self.assertEqual(status, 400)

    def test_nguon_co_ngay_hieu_luc_tu_metadata(self):
        ref = {
            "content": {"text": "Làm thêm giờ ngày lễ: 300%."},
            "location": {"type": "S3", "s3Location": {"uri": "s3://rag-docs-demo/quy-dinh-gio-lam-viec.md"}},
            "metadata": {"effective_date": "2026-12-01", "access_level": "all"},
        }
        sources = fn._extract_sources([{"retrievedReferences": [ref]}])
        self.assertEqual(sources[0]["effectiveDate"], "2026-12-01")

    def test_doan_trich_nguon_che_cccd_va_so_dien_thoai(self):
        # Guardrails chỉ che câu trả lời; đoạn trích nguồn phải được Lambda tự che (lỗi tìm thấy ngày 02/12/2026)
        ref = {
            "content": {"text": "Người nhận: Trần Văn Bình. Số CCCD: 079123456789. Số điện thoại: 0901234567."},
            "location": {"type": "S3", "s3Location": {"uri": "s3://rag-docs-demo/bien-ban-ban-giao-thiet-bi.md"}},
        }
        excerpt = fn._extract_sources([{"retrievedReferences": [ref]}])[0]["excerpt"]
        self.assertNotIn("079123456789", excerpt)
        self.assertNotIn("0901234567", excerpt)
        self.assertIn("Số CCCD: {CCCD}", excerpt)
        self.assertIn("Số điện thoại: {SO_DIEN_THOAI}", excerpt)


if __name__ == "__main__":
    unittest.main()
