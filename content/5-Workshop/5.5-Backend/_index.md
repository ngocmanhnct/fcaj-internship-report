---
title : "Step 2: Backend with Lambda and HTTP API"
date : 2026-11-28
weight : 5
chapter : false
pre : " <b> 5.5. </b> "
---

This step builds the back end. Lambda receives the question, calls the Knowledge Base and returns the answer with its sources; an HTTP API exposes the function as an HTTPS address that the web interface can call.

**Goal:** calling `POST /ask` with curl or Postman returns JSON with an answer and a source list, and every request shows up in the CloudWatch logs.

#### 1. Create the Lambda function

1. Open **AWS Lambda** → **Create function** → **Author from scratch**.
2. **Function name**: `rag-query-handler`.
3. **Runtime**: **Python 3.13**. **Architecture**: **arm64**.
4. **Execution role**: **Create a new role with basic Lambda permissions**. This role can already write logs to CloudWatch.
5. Click **Create function**.
6. Go to **Configuration** → **General configuration** → **Edit**: **Memory** `512` MB, **Timeout** `0 min 25 sec` → **Save**.

Why these values:

+ **25-second timeout:** an HTTP API waits at most 30 seconds for Lambda. Lambda's default of 3 seconds is not enough to wait for Bedrock to retrieve passages and generate an answer. With 25 seconds, Lambda always finishes and returns a clear error before API Gateway gives up.
+ **arm64 (Graviton):** about 20% cheaper per GB-second than x86.
+ **512 MB:** the function mostly waits for Bedrock, so it needs little memory; 512 MB is enough for boto3 to start quickly.

{{% notice note %}}
**Screenshot to add:** the Lambda General configuration page: arm64, 512 MB, 25-second timeout (`01-lambda-config.png`).
{{% /notice %}}
<!-- ![Lambda configuration](/images/5-Workshop/5.5-Backend/01-lambda-config.png) -->

#### 2. Set the environment variables

**Configuration** → **Environment variables** → **Edit** → add 3 variables:

| Key | Value | Meaning |
| --- | --- | --- |
| `KB_ID` | Knowledge Base ID from Step 1 | The Knowledge Base to query |
| `MODEL_ARN` | `arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0` | The answer generation model, running in Sydney |
| `MAX_RESULTS` | `5` | Number of chunks retrieved per question |

Why environment variables: switching the Knowledge Base or the model needs no code change, and the code on GitHub contains no IDs or account-specific settings.

#### 3. Write the code

Open the **Code** tab, replace the whole content of `lambda_function.py` with the code from [`workshop-src/backend/lambda_function.py`](https://github.com/ngocmanhnct/fcaj-internship-report/blob/main/workshop-src/backend/lambda_function.py), then click **Deploy**.

The code does four things:

1. **Validates the input:** reads `{"question": "..."}` from the body. An empty question, one longer than 500 characters, or a body that is not JSON gets `400` right away, without calling Bedrock, so it costs nothing.
2. **Calls the Knowledge Base:** `retrieve_and_generate` retrieves the 5 most relevant chunks; Nova Lite generates an answer of at most 400 tokens with `temperature` 0.2 so the answer stays close to the documents.
3. **Formats the result:** merges citations from the same file; each source has the file name and up to 300 characters of the cited passage.
4. **Handles errors and logs:** a throttled Bedrock call returns `429`, other Bedrock errors return `502`, a timeout returns `504`, each with a friendly Vietnamese message and no internal details. Each request writes one JSON log line with the request ID, latency, number of sources and error code; the question text is never logged.

The most important part is the prompt (in Vietnamese, it tells the model to answer only from the passages, reply with a fixed "not found" sentence when the passages do not contain the answer, never invent figures, read the conditions attached to each rule, show the arithmetic for calculation questions, and answer in plain text without Markdown):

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

The three rules about conditions, arithmetic and plain text were added after the first test run (see [section 5.8](../5.8-testing/)).

Both `$search_results$` and `$output_format_instructions$` must stay in the prompt. The Knowledge Base replaces `$search_results$` with the retrieved passages; `$output_format_instructions$` tells the model how to mark citations. Without the second variable, the response has no citations and the interface shows no sources.

{{%expand "Show the full lambda_function.py (comments are in Vietnamese)" %}}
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

#### 4. Grant least-privilege permissions

1. **Configuration** → **Permissions** → click the role name (like `rag-query-handler-role-xxxx`) to open IAM.
2. **Add permissions** → **Create inline policy** → **JSON** tab.
3. Paste the policy below (also in `workshop-src/backend/iam-policy.json`) and replace `<ACCOUNT_ID>` and `<KB_ID>`.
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

What each permission does:

+ `bedrock:Retrieve` only on the `rag-company-kb` Knowledge Base, so the function cannot read any other Knowledge Base.
+ `bedrock:InvokeModel` only on Nova Lite, so the function cannot call other, more expensive models.
+ `bedrock:RetrieveAndGenerate` must use `"Resource": "*"` because this action does not support resource-level restrictions. The effective scope is still narrow because the two statements above limit the Knowledge Base and the model.

{{% notice note %}}
**Screenshot to add:** the `rag-bedrock-query` inline policy on the Lambda role (`02-iam-policy.png`).
{{% /notice %}}
<!-- ![Least-privilege inline policy](/images/5-Workshop/5.5-Backend/02-iam-policy.png) -->

#### 5. Test in the Lambda console

1. **Test** tab → **Create new event** → **Event name**: `ask-ok` → paste the content of `workshop-src/backend/events/ask-ok.json` → **Save** → **Test**.
2. Repeat with `ask-empty.json` and `ask-out-of-scope.json`.

| Event | Question | Expected result |
| --- | --- | --- |
| `ask-ok` | How many days of annual leave does a permanent employee get? | `statusCode` 200, the answer says 12 days, the source is `chinh-sach-nghi-phep.md` |
| `ask-empty` | (empty) | `statusCode` 400 with the message "Vui lòng nhập câu hỏi." (please enter a question) |
| `ask-out-of-scope` | How long is maternity leave? (not in the documents) | `statusCode` 200, the "not found" answer, usually with no sources |

{{% notice note %}}
**Screenshot to add:** the successful test result of the `ask-ok` event (`03-lambda-test.png`).
{{% /notice %}}
<!-- ![Testing Lambda in the console](/images/5-Workshop/5.5-Backend/03-lambda-test.png) -->

#### 6. Set log retention

After the first test, Lambda has created the log group `/aws/lambda/rag-query-handler`.

1. Open **CloudWatch** → **Log groups** → select `/aws/lambda/rag-query-handler`.
2. **Actions** → **Edit retention setting(s)** → **14 days** → **Save**.

Why: by default logs are kept forever (Never expire) and keep costing storage; 14 days is enough to investigate problems during the workshop.

Every request produces one JSON log line. The `event` field tells what happened: `answered` (answer returned), `rejected` (invalid question), `bedrock_error` (error from Bedrock), `config_error` (missing environment variable). Other fields: `requestId`, `latencyMs`, `sourceCount`, `errorCode`.

{{% notice note %}}
**Screenshot to add:** a JSON log line in the log stream (`04-log-json.png`).
{{% /notice %}}
<!-- ![JSON log in CloudWatch](/images/5-Workshop/5.5-Backend/04-log-json.png) -->

#### 7. Create the HTTP API

1. Open **Amazon API Gateway** → **Create API** → **HTTP API** → **Build**.
2. **Integrations** → **Add integration** → **Lambda** → Region `ap-southeast-2` → select `rag-query-handler`.
3. **API name**: `rag-api` → **Next**.
4. **Configure routes**: **Method** `POST`, **Resource path** `/ask`, **Integration target** `rag-query-handler` → **Next**.
5. **Stages**: keep the `$default` stage with **Auto-deploy** on → **Next** → **Create**.
6. Note the **Invoke URL** (like `https://<api-id>.execute-api.ap-southeast-2.amazonaws.com`).

The console automatically allows API Gateway to invoke this function. Why an HTTP API rather than a REST API: it is cheaper, has lower latency and has everything this workshop needs (Lambda integration, CORS, throttling).

{{% notice note %}}
**Screenshot to add:** the `POST /ask` route and its integration with `rag-query-handler` (`05-api-route.png`).
{{% /notice %}}
<!-- ![HTTP API route and integration](/images/5-Workshop/5.5-Backend/05-api-route.png) -->

#### 8. Enable CORS

1. In `rag-api` → **CORS** → **Configure**.
2. **Access-Control-Allow-Origin**: `*` (temporary; [Step 3](../5.6-frontend/) changes it to the CloudFront domain).
3. **Access-Control-Allow-Methods**: `POST`, `OPTIONS`.
4. **Access-Control-Allow-Headers**: `content-type`.
5. **Access-Control-Max-Age**: `300` → **Save**.

Why: the interface (CloudFront domain) and the API (execute-api domain) are on different domains, so the browser lets the page call the API only if the API returns CORS headers that allow that domain.

#### 9. Throttling

1. **Protect** → **Throttling** → select the `$default` stage → **Default route throttling** → **Edit**.
2. **Burst limit** `10`, **Rate limit** `5` → **Save**.

Why: the MVP has no sign-in, so anyone who knows the API address can call it. Throttling allows 5 requests per second (bursts up to 10); anything above gets `429` from API Gateway without invoking Lambda, so it costs nothing on Bedrock.

{{% notice note %}}
**Screenshot to add:** the CORS and throttling settings of the `$default` stage (`06-cors-throttling.png`).
{{% /notice %}}
<!-- ![CORS and throttling](/images/5-Workshop/5.5-Backend/06-cors-throttling.png) -->

#### 10. Call the API

Run in a terminal (Git Bash on Windows), replacing `<api-id>` with your API ID:

```bash
API="https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask"

# Valid question: expect HTTP 200 with answer and sources
curl -s -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": "Nhân viên được bao nhiêu ngày phép năm?"}'

# Empty question: expect HTTP 400
curl -s -i -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": ""}'

# Out-of-scope question ("What is the gold price today?"): expect the "not found" answer
curl -s -X POST "$API" -H "Content-Type: application/json" \
  -d '{"question": "Giá vàng hôm nay bao nhiêu?"}'
```

A successful response looks like this:

```json
{
  "answer": "…",
  "sources": [
    { "file": "chinh-sach-nghi-phep.md", "excerpt": "…" }
  ]
}
```

{{% notice note %}}
**Screenshot to add:** the curl or Postman result for the valid question (`07-curl-result.png`).
{{% /notice %}}
<!-- ![Calling the API with curl](/images/5-Workshop/5.5-Backend/07-curl-result.png) -->

#### Common issues

| Symptom | Cause and fix |
| --- | --- |
| `AccessDeniedException` in the logs | A permission is missing; check which action the log mentions and the `<ACCOUNT_ID>` and `<KB_ID>` values in the policy. |
| `Task timed out after 3.00 seconds` | The timeout was not raised to 25 seconds. |
| `ValidationException` about the model or the Knowledge Base | Wrong Region in `MODEL_ARN`, or wrong `KB_ID`. |
| The API returns `{"message":"Internal Server Error"}` | Lambda failed with an unhandled error (usually a missing environment variable); check the Lambda logs. |

{{% notice note %}}
**To add:** any real problem you hit in this step and how you solved it.
{{% /notice %}}
