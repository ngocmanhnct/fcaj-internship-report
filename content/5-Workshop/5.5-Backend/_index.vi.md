---
title : "Bước 2: Backend với Lambda và HTTP API"
date : 2026-11-28
weight : 5
chapter : false
pre : " <b> 5.5. </b> "
---

Bước này tạo phần xử lý phía sau. Lambda nhận câu hỏi, gọi Knowledge Base và trả về câu trả lời kèm nguồn; HTTP API đưa Lambda ra ngoài thành một địa chỉ HTTPS để giao diện web gọi.

**Kết quả cần đạt:** gọi `POST /ask` bằng curl hoặc Postman nhận về JSON có câu trả lời và danh sách nguồn; log của từng request hiện trong CloudWatch.

#### 1. Tạo Lambda function

1. Mở **AWS Lambda** → **Create function** → **Author from scratch**.
2. **Function name**: `rag-query-handler`.
3. **Runtime**: **Python 3.13**. **Architecture**: **arm64**.
4. **Execution role**: **Create a new role with basic Lambda permissions**. Role này có sẵn quyền ghi log vào CloudWatch.
5. Bấm **Create function**.
6. Vào **Configuration** → **General configuration** → **Edit**: **Memory** `512` MB, **Timeout** `0 min 25 sec` → **Save**.

Vì sao các thông số này:

+ **Timeout 25 giây:** HTTP API chờ Lambda tối đa 30 giây. Mặc định 3 giây của Lambda không đủ để chờ Bedrock tìm tài liệu và sinh câu trả lời. Đặt 25 giây để Lambda luôn kết thúc và trả lỗi rõ ràng trước khi API Gateway cắt kết nối.
+ **arm64 (Graviton):** giá mỗi GB-giây thấp hơn x86 khoảng 20%.
+ **512 MB:** Lambda chủ yếu chờ Bedrock trả lời nên không cần nhiều bộ nhớ; 512 MB đủ để khởi động thư viện boto3 nhanh.

{{% notice note %}}
**Cần bổ sung ảnh:** trang General configuration của Lambda: arm64, 512 MB, timeout 25 giây (`01-lambda-config.png`).
{{% /notice %}}
<!-- ![Cấu hình Lambda](/images/5-Workshop/5.5-Backend/01-lambda-config.png) -->

#### 2. Khai báo biến môi trường

**Configuration** → **Environment variables** → **Edit** → thêm 3 biến:

| Key | Value | Ý nghĩa |
| --- | --- | --- |
| `KB_ID` | ID Knowledge Base ở Bước 1 | Knowledge Base cần truy vấn |
| `MODEL_ARN` | `arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0` | Model sinh câu trả lời, chạy ngay tại Sydney |
| `MAX_RESULTS` | `5` | Số đoạn tài liệu lấy về cho mỗi câu hỏi |

Vì sao dùng biến môi trường: đổi Knowledge Base hay model không phải sửa code, và code đưa lên GitHub không chứa ID hay cấu hình riêng của tài khoản.

#### 3. Viết code

Mở tab **Code**, thay toàn bộ nội dung `lambda_function.py` bằng code trong [`workshop-src/backend/lambda_function.py`](https://github.com/ngocmanhnct/fcaj-internship-report/blob/main/workshop-src/backend/lambda_function.py) rồi bấm **Deploy**.

Code làm bốn việc:

1. **Kiểm tra đầu vào:** đọc `{"question": "..."}` từ body. Câu hỏi rỗng, dài quá 500 ký tự hoặc body không phải JSON thì trả `400` ngay, không gọi Bedrock nên không tốn tiền.
2. **Gọi Knowledge Base:** `retrieve_and_generate` lấy 5 đoạn liên quan nhất; Nova Lite sinh câu trả lời tối đa 400 token với `temperature` 0,2 để câu trả lời bám sát tài liệu.
3. **Định dạng kết quả:** gộp các trích dẫn cùng file; mỗi nguồn gồm tên file và tối đa 300 ký tự của đoạn trích.
4. **Xử lý lỗi và ghi log:** Bedrock quá tải trả `429`, lỗi khác từ Bedrock trả `502`, chờ quá lâu trả `504`, kèm thông báo tiếng Việt và không lộ chi tiết nội bộ. Mỗi request ghi một dòng log JSON gồm request ID, độ trễ, số nguồn và mã lỗi; không ghi nội dung câu hỏi.

Phần quan trọng nhất là prompt:

```python
PROMPT_TEMPLATE = f"""Bạn là trợ lý hỏi đáp nội bộ của công ty. Luôn trả lời bằng tiếng Việt.

Quy tắc bắt buộc:
- Chỉ dùng thông tin có trong các đoạn tài liệu bên dưới.
- Nếu tài liệu không có thông tin để trả lời, chỉ trả lời đúng một câu: "{NOT_FOUND_ANSWER}"
- Không tự bịa số liệu, thời hạn hay quy định.
- Đọc kỹ điều kiện đi kèm mỗi quy định (số ngày nghỉ, thâm niên, trong nước hay nước ngoài) để chọn đúng quy định khớp với câu hỏi.
- Câu hỏi cần tính toán: nêu ngắn gọn phép tính từ số liệu trong tài liệu rồi mới kết luận.
- Trả lời ngắn gọn bằng văn bản thuần, không dùng ký hiệu Markdown như ** hay #; nêu chính xác con số, thời hạn và điều kiện nếu tài liệu có.

Các đoạn tài liệu:
$search_results$

$output_format_instructions$"""
```

Ba quy tắc về điều kiện, phép tính và văn bản thuần được thêm sau lần kiểm thử đầu tiên (xem [mục 5.8](../5.8-testing/)).

Hai biến `$search_results$` và `$output_format_instructions$` bắt buộc phải giữ. Knowledge Base thay `$search_results$` bằng các đoạn tài liệu tìm được; `$output_format_instructions$` là hướng dẫn để model đánh dấu trích dẫn. Thiếu biến thứ hai thì kết quả trả về không có citations và giao diện sẽ không hiện nguồn.

{{%expand "Xem toàn bộ code lambda_function.py" %}}
```python
"""
rag-query-handler
=================
Lambda xử lý câu hỏi cho "Trợ lý hỏi đáp tài liệu nội bộ" (FCAJ Workshop).

Luồng xử lý (khớp bước 2 -> 6 trên sơ đồ kiến trúc):
  Amazon API Gateway (HTTP API, payload format 2.0)
    -> AWS Lambda (file này): đọc và kiểm tra câu hỏi
    -> Amazon Bedrock Knowledge Bases (RetrieveAndGenerate):
         tìm các đoạn tài liệu liên quan trong Amazon S3 Vectors,
         rồi Amazon Nova Lite sinh câu trả lời kèm trích dẫn
    -> trả JSON {"answer": ..., "sources": [...]} về giao diện web.

Biến môi trường (Configuration -> Environment variables):
  KB_ID        ID của Knowledge Base, ví dụ ABCDEFGHIJ
  MODEL_ARN    arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0
  MAX_RESULTS  Số đoạn tài liệu lấy về cho mỗi câu hỏi (mặc định 5)

CORS do HTTP API xử lý (cấu hình ở API Gateway), nên code không tự thêm header CORS.
"""

import base64
import json
import os
import time

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError

# ---------------------------------------------------------------------------
# 1. Cấu hình: đọc từ biến môi trường, không ghi cứng ID vào code
# ---------------------------------------------------------------------------
KB_ID = os.environ.get("KB_ID", "")
MODEL_ARN = os.environ.get("MODEL_ARN", "")
MAX_RESULTS = int(os.environ.get("MAX_RESULTS", "5"))

MAX_QUESTION_CHARS = 500  # Chặn câu hỏi quá dài: tránh prompt dài làm tốn token
MAX_ANSWER_TOKENS = 400   # Giới hạn độ dài câu trả lời: kiểm soát chi phí Nova Lite
TEMPERATURE = 0.2         # Thấp để câu trả lời bám sát tài liệu, ít "sáng tạo"
EXCERPT_CHARS = 300       # Độ dài đoạn trích hiển thị cho mỗi nguồn

NOT_FOUND_ANSWER = "Xin lỗi, tôi không tìm thấy thông tin này trong tài liệu của công ty."

# ---------------------------------------------------------------------------
# 2. Client Bedrock: tạo MỘT LẦN, bên ngoài handler
#    Lambda giữ lại môi trường giữa các lần gọi liên tiếp (warm start), nên
#    client được dùng lại, không phải mở kết nối mới cho mỗi request.
#    - read_timeout 20 giây < timeout Lambda 25 giây < giới hạn 30 giây của HTTP API.
#    - retries "standard": tự thử lại khi Bedrock báo bận, thời gian chờ tăng dần.
#    Không truyền access key: Lambda tự dùng quyền của IAM role gắn với nó.
# ---------------------------------------------------------------------------
_bedrock = boto3.client(
    "bedrock-agent-runtime",
    config=Config(
        connect_timeout=5,
        read_timeout=20,
        retries={"max_attempts": 3, "mode": "standard"},
    ),
)

# ---------------------------------------------------------------------------
# 3. Prompt tiếng Việt cho bước sinh câu trả lời
#    $search_results$            : Knowledge Base thay bằng các đoạn tài liệu tìm được.
#    $output_format_instructions$: PHẢI giữ lại. Thiếu biến này thì kết quả trả về
#                                  không có citations, giao diện sẽ không hiện nguồn.
#    Câu hỏi của người dùng được truyền riêng qua tham số input, không cần đặt vào prompt.
# ---------------------------------------------------------------------------
PROMPT_TEMPLATE = f"""Bạn là trợ lý hỏi đáp nội bộ của công ty. Luôn trả lời bằng tiếng Việt.

Quy tắc bắt buộc:
- Chỉ dùng thông tin có trong các đoạn tài liệu bên dưới.
- Nếu tài liệu không có thông tin để trả lời, chỉ trả lời đúng một câu: "{NOT_FOUND_ANSWER}"
- Không tự bịa số liệu, thời hạn hay quy định.
- Đọc kỹ điều kiện đi kèm mỗi quy định (số ngày nghỉ, thâm niên, trong nước hay nước ngoài) để chọn đúng quy định khớp với câu hỏi.
- Câu hỏi cần tính toán: nêu ngắn gọn phép tính từ số liệu trong tài liệu rồi mới kết luận.
- Trả lời ngắn gọn bằng văn bản thuần, không dùng ký hiệu Markdown như ** hay #; nêu chính xác con số, thời hạn và điều kiện nếu tài liệu có.

Các đoạn tài liệu:
$search_results$

$output_format_instructions$"""


def lambda_handler(event, context):
    """Điểm vào của Lambda. API Gateway gọi hàm này mỗi lần có request POST /ask."""
    started = time.monotonic()
    request_id = getattr(context, "aws_request_id", "local-test")

    # 4. Đọc và kiểm tra câu hỏi. Lỗi do người dùng -> 400, không gọi Bedrock (không tốn tiền).
    question, error = _parse_question(event)
    if error:
        _log("rejected", request_id, started, reason=error)
        return _response(400, {"error": error})

    # Thiếu cấu hình là lỗi phía hệ thống: để Lambda báo lỗi (raise) thay vì trả 4xx.
    # Lỗi không bắt này được tính vào metric "Errors" của Lambda -> alarm rag-lambda-errors.
    if not KB_ID or not MODEL_ARN:
        _log("config_error", request_id, started, errorCode="MissingConfiguration")
        raise RuntimeError("Thiếu biến môi trường KB_ID hoặc MODEL_ARN")

    # 5. Gọi Bedrock Knowledge Bases: truy xuất + sinh câu trả lời trong một lần gọi.
    try:
        result = _bedrock.retrieve_and_generate(
            input={"text": question},
            retrieveAndGenerateConfiguration={
                "type": "KNOWLEDGE_BASE",
                "knowledgeBaseConfiguration": {
                    "knowledgeBaseId": KB_ID,
                    "modelArn": MODEL_ARN,
                    "retrievalConfiguration": {
                        "vectorSearchConfiguration": {"numberOfResults": MAX_RESULTS}
                    },
                    "generationConfiguration": {
                        "promptTemplate": {"textPromptTemplate": PROMPT_TEMPLATE},
                        "inferenceConfig": {
                            "textInferenceConfig": {
                                "maxTokens": MAX_ANSWER_TOKENS,
                                "temperature": TEMPERATURE,
                            }
                        },
                    },
                },
            },
        )
    except ClientError as exc:
        # Lỗi từ phía AWS (thiếu quyền, sai KB_ID, Bedrock quá tải...).
        # Ghi mã lỗi vào log để tra cứu, nhưng KHÔNG gửi chi tiết nội bộ cho người dùng.
        code = exc.response.get("Error", {}).get("Code", "Unknown")
        _log("bedrock_error", request_id, started, errorCode=code)
        if code == "ThrottlingException":
            return _response(429, {"error": "Hệ thống đang bận, vui lòng thử lại sau vài giây."})
        return _response(502, {"error": "Chưa tạo được câu trả lời lúc này, vui lòng thử lại sau."})
    except BotoCoreError as exc:
        # Lỗi mạng hoặc chờ quá read_timeout.
        _log("bedrock_error", request_id, started, errorCode=type(exc).__name__)
        return _response(504, {"error": "Hệ thống phản hồi quá lâu, vui lòng thử lại."})

    # 6. Lấy câu trả lời và danh sách nguồn rồi trả về.
    #    Giao diện hiển thị văn bản thuần, nên bỏ dấu ** nếu model vẫn dùng Markdown.
    answer = ((result.get("output") or {}).get("text") or "").replace("**", "").strip() or NOT_FOUND_ANSWER
    sources = _extract_sources(result.get("citations") or [])
    _log(
        "answered",
        request_id,
        started,
        questionChars=len(question),
        sourceCount=len(sources),
    )
    return _response(200, {"answer": answer, "sources": sources})


def _parse_question(event):
    """Trả về (câu hỏi, None) nếu hợp lệ, hoặc (None, thông báo lỗi tiếng Việt)."""
    raw = event.get("body") or ""
    # API Gateway mã hóa base64 phần body với một số kiểu nội dung: giải mã trước.
    if event.get("isBase64Encoded"):
        try:
            raw = base64.b64decode(raw).decode("utf-8")
        except (ValueError, UnicodeDecodeError):
            return None, "Dữ liệu gửi lên không hợp lệ."

    try:
        body = json.loads(raw) if raw else {}
    except json.JSONDecodeError:
        return None, 'Dữ liệu gửi lên phải là JSON, ví dụ {"question": "..."}.'
    if not isinstance(body, dict):
        return None, 'Dữ liệu gửi lên phải là JSON, ví dụ {"question": "..."}.'

    question = body.get("question")
    if not isinstance(question, str) or not question.strip():
        return None, "Vui lòng nhập câu hỏi."
    question = question.strip()
    if len(question) > MAX_QUESTION_CHARS:
        return None, f"Câu hỏi tối đa {MAX_QUESTION_CHARS} ký tự."
    return question, None


def _extract_sources(citations):
    """Gom các tài liệu được trích dẫn, mỗi file một lần, kèm một đoạn trích ngắn."""
    sources = []
    seen = set()
    for citation in citations:
        for ref in citation.get("retrievedReferences") or []:
            uri = ((ref.get("location") or {}).get("s3Location") or {}).get("uri", "")
            if not uri or uri in seen:
                continue
            seen.add(uri)
            text = " ".join(((ref.get("content") or {}).get("text") or "").split())
            excerpt = text[:EXCERPT_CHARS] + ("…" if len(text) > EXCERPT_CHARS else "")
            sources.append({"file": uri.rsplit("/", 1)[-1], "excerpt": excerpt})
    return sources


def _log(event_name, request_id, started, **fields):
    """In MỘT dòng JSON ra CloudWatch Logs.

    Dòng log thuần JSON giúp CloudWatch Logs Insights tự nhận ra các trường
    (latencyMs, errorCode, sourceCount...) để thống kê. Không ghi nội dung câu hỏi,
    chỉ ghi độ dài, để tránh lưu thông tin nội bộ vào log.
    """
    record = {
        "event": event_name,
        "requestId": request_id,
        "latencyMs": int((time.monotonic() - started) * 1000),
    }
    record.update(fields)
    print(json.dumps(record, ensure_ascii=False))


def _response(status_code, payload):
    """Định dạng response theo payload format 2.0 của HTTP API."""
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json; charset=utf-8"},
        "body": json.dumps(payload, ensure_ascii=False),
    }
```
{{% /expand %}}

#### 4. Cấp quyền tối thiểu cho Lambda

1. **Configuration** → **Permissions** → bấm tên role (dạng `rag-query-handler-role-xxxx`) để mở IAM.
2. **Add permissions** → **Create inline policy** → tab **JSON**.
3. Dán policy dưới đây (có sẵn trong `workshop-src/backend/iam-policy.json`), thay `<ACCOUNT_ID>` và `<KB_ID>`.
4. **Next** → **Policy name**: `rag-bedrock-query` → **Create policy**.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "RetrieveFromCompanyKb",
      "Effect": "Allow",
      "Action": "bedrock:Retrieve",
      "Resource": "arn:aws:bedrock:ap-southeast-2:<ACCOUNT_ID>:knowledge-base/<KB_ID>"
    },
    {
      "Sid": "RetrieveAndGenerate",
      "Effect": "Allow",
      "Action": "bedrock:RetrieveAndGenerate",
      "Resource": "*"
    },
    {
      "Sid": "InvokeNovaLite",
      "Effect": "Allow",
      "Action": "bedrock:InvokeModel",
      "Resource": "arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0"
    }
  ]
}
```

Giải thích từng quyền:

+ `bedrock:Retrieve` chỉ trên đúng Knowledge Base `rag-company-kb`, nên Lambda không đọc được Knowledge Base nào khác.
+ `bedrock:InvokeModel` chỉ trên Nova Lite, nên Lambda không gọi được model khác đắt tiền hơn.
+ `bedrock:RetrieveAndGenerate` phải dùng `"Resource": "*"` vì action này không hỗ trợ giới hạn theo tài nguyên. Phạm vi thực tế vẫn hẹp vì hai quyền trên đã giới hạn Knowledge Base và model.

{{% notice note %}}
**Cần bổ sung ảnh:** inline policy `rag-bedrock-query` trong role của Lambda (`02-iam-policy.png`).
{{% /notice %}}
<!-- ![Inline policy quyền tối thiểu](/images/5-Workshop/5.5-Backend/02-iam-policy.png) -->

#### 5. Thử trên console Lambda

1. Tab **Test** → **Create new event** → **Event name**: `ask-ok` → dán nội dung `workshop-src/backend/events/ask-ok.json` → **Save** → **Test**.
2. Lặp lại với `ask-empty.json` và `ask-out-of-scope.json`.

| Event | Câu hỏi | Kết quả mong đợi |
| --- | --- | --- |
| `ask-ok` | Nhân viên chính thức được bao nhiêu ngày phép năm? | `statusCode` 200, câu trả lời nêu 12 ngày, nguồn là `chinh-sach-nghi-phep.md` |
| `ask-empty` | (rỗng) | `statusCode` 400, thông báo "Vui lòng nhập câu hỏi." |
| `ask-out-of-scope` | Công ty có chế độ nghỉ thai sản bao lâu? | `statusCode` 200, câu trả lời "không tìm thấy thông tin", thường không có nguồn |

{{% notice note %}}
**Cần bổ sung ảnh:** kết quả Test thành công của event `ask-ok` (`03-lambda-test.png`).
{{% /notice %}}
<!-- ![Test Lambda trên console](/images/5-Workshop/5.5-Backend/03-lambda-test.png) -->

#### 6. Đặt thời gian lưu log

Sau lần test đầu tiên, Lambda đã tạo log group `/aws/lambda/rag-query-handler`.

1. Mở **CloudWatch** → **Log groups** → chọn `/aws/lambda/rag-query-handler`.
2. **Actions** → **Edit retention setting(s)** → **14 days** → **Save**.

Vì sao: mặc định log được giữ vĩnh viễn (Never expire) và tốn phí lưu trữ mãi; 14 ngày đủ để điều tra lỗi trong thời gian chạy workshop.

Mỗi request tạo một dòng log JSON. Trường `event` cho biết loại sự kiện: `answered` (trả lời thành công), `rejected` (câu hỏi không hợp lệ), `bedrock_error` (lỗi từ Bedrock), `config_error` (thiếu biến môi trường). Các trường khác: `requestId`, `latencyMs`, `sourceCount`, `errorCode`.

{{% notice note %}}
**Cần bổ sung ảnh:** một dòng log JSON trong log stream (`04-log-json.png`).
{{% /notice %}}
<!-- ![Log JSON trong CloudWatch](/images/5-Workshop/5.5-Backend/04-log-json.png) -->

#### 7. Tạo HTTP API

1. Mở **Amazon API Gateway** → **Create API** → **HTTP API** → **Build**.
2. **Integrations** → **Add integration** → **Lambda** → Region `ap-southeast-2` → chọn `rag-query-handler`.
3. **API name**: `rag-api` → **Next**.
4. **Configure routes**: **Method** `POST`, **Resource path** `/ask`, **Integration target** `rag-query-handler` → **Next**.
5. **Stages**: giữ stage `$default`, bật **Auto-deploy** → **Next** → **Create**.
6. Ghi lại **Invoke URL** (dạng `https://<api-id>.execute-api.ap-southeast-2.amazonaws.com`).

Console tự thêm quyền cho API Gateway được gọi Lambda này. Vì sao chọn HTTP API thay vì REST API: rẻ hơn, độ trễ thấp hơn và có đủ những gì bài này cần (tích hợp Lambda, CORS, throttling).

{{% notice note %}}
**Cần bổ sung ảnh:** route `POST /ask` và integration tới `rag-query-handler` (`05-api-route.png`).
{{% /notice %}}
<!-- ![Route và integration của HTTP API](/images/5-Workshop/5.5-Backend/05-api-route.png) -->

#### 8. Bật CORS

1. Trong `rag-api` → **CORS** → **Configure**.
2. **Access-Control-Allow-Origin**: `*` (tạm thời; [Bước 3](../5.6-frontend/) sẽ đổi thành domain CloudFront).
3. **Access-Control-Allow-Methods**: `POST`, `OPTIONS`.
4. **Access-Control-Allow-Headers**: `content-type`.
5. **Access-Control-Max-Age**: `300` → **Save**.

Vì sao: giao diện (domain CloudFront) và API (domain execute-api) khác domain, nên trình duyệt chỉ cho trang web gọi API khi API trả về header CORS cho phép domain đó.

#### 9. Giới hạn tốc độ (throttling)

1. **Protect** → **Throttling** → chọn stage `$default` → phần **Default route throttling** → **Edit**.
2. **Burst limit** `10`, **Rate limit** `5` → **Save**.

Vì sao: bản MVP chưa có đăng nhập, ai biết địa chỉ API cũng gọi được. Throttling giới hạn 5 request mỗi giây (cho phép dồn tối đa 10); vượt quá thì API Gateway trả `429` mà không gọi Lambda, nên không tốn tiền Bedrock.

{{% notice note %}}
**Cần bổ sung ảnh:** cấu hình CORS và throttling của stage `$default` (`06-cors-throttling.png`).
{{% /notice %}}
<!-- ![CORS và throttling](/images/5-Workshop/5.5-Backend/06-cors-throttling.png) -->

#### 10. Gọi thử API

Chạy trong terminal (trên Windows dùng Git Bash), thay `<api-id>` bằng ID của API:

```bash
API="https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask"

# Câu hỏi đúng: mong đợi HTTP 200, có answer và sources
curl -s -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": "Nhân viên được bao nhiêu ngày phép năm?"}'

# Câu hỏi rỗng: mong đợi HTTP 400
curl -s -i -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": ""}'

# Câu hỏi ngoài phạm vi: mong đợi câu trả lời "không tìm thấy"
curl -s -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": "Giá vàng hôm nay bao nhiêu?"}'
```

Kết quả thành công có dạng:

```json
{
  "answer": "…",
  "sources": [
    { "file": "chinh-sach-nghi-phep.md", "excerpt": "…" }
  ]
}
```

{{% notice note %}}
**Cần bổ sung ảnh:** kết quả gọi API bằng curl hoặc Postman cho câu hỏi đúng (`07-curl-result.png`).
{{% /notice %}}
<!-- ![Gọi API bằng curl](/images/5-Workshop/5.5-Backend/07-curl-result.png) -->

#### Lỗi hay gặp

| Hiện tượng | Nguyên nhân và cách xử lý |
| --- | --- |
| `AccessDeniedException` trong log | Thiếu quyền; đọc log xem thiếu action nào, kiểm tra lại `<ACCOUNT_ID>`, `<KB_ID>` trong policy. |
| `Task timed out after 3.00 seconds` | Quên tăng timeout lên 25 giây. |
| `ValidationException` về model hoặc Knowledge Base | Sai Region trong `MODEL_ARN`, hoặc sai `KB_ID`. |
| API trả `{"message":"Internal Server Error"}` | Lambda bị lỗi không xử lý được (thường do thiếu biến môi trường); xem log của Lambda. |

{{% notice note %}}
**Cần bổ sung:** lỗi thực tế bạn gặp ở bước này (nếu có) và cách đã xử lý.
{{% /notice %}}
