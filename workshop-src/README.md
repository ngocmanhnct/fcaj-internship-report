# Trợ lý hỏi đáp tài liệu nội bộ trên AWS – mã nguồn Workshop FCAJ

Mã nguồn cho hệ thống RAG serverless: giao diện web (S3 + CloudFront) → Amazon API Gateway (HTTP API)
→ AWS Lambda → Amazon Bedrock Knowledge Bases (S3 Vectors + Amazon Nova Lite). Region: Asia Pacific (Sydney) `ap-southeast-2`.
Phần mở rộng (mục 5.9) thêm Amazon Cognito, Amazon DynamoDB, Amazon Bedrock Guardrails, AWS WAF và vai trò Quản lý tài liệu (upload, đổi nhãn, xoá tài liệu ngay trên web).

## Cấu trúc thư mục

| Đường dẫn | Nội dung |
| --- | --- |
| `backend/lambda_function.py` | Lambda `rag-query-handler`: kiểm tra câu hỏi, gọi `RetrieveAndGenerate`, trả `answer` + `sources` |
| `backend/test_lambda_function.py` | 32 ca kiểm thử đơn vị (10 ca bản cơ bản, 13 ca phần mở rộng, 9 ca vai trò Quản lý tài liệu), chạy trên máy, không cần tài khoản AWS |
| `backend/kb_sync_function.py` | Lambda `rag-kb-sync` (mở rộng): nhận sự kiện S3, tự chạy `StartIngestionJob` khi tài liệu đổi |
| `backend/test_kb_sync_function.py` | 3 ca kiểm thử đơn vị cho `rag-kb-sync` |
| `backend/events/*.json` | Test event dán vào tab **Test** của console Lambda |
| `backend/iam-policy.json` | Inline policy quyền tối thiểu cho role của Lambda (thay `<ACCOUNT_ID>`, `<KB_ID>`) |
| `backend/iam-policy-extension.json` | Quyền thêm cho phần mở rộng: DynamoDB và `bedrock:ApplyGuardrail` |
| `backend/iam-policy-doc-admin.json` | Quyền thêm cho vai trò Quản lý tài liệu: liệt kê, đọc, ghi, xoá file trong bucket tài liệu và xem trạng thái Sync |
| `frontend/` | Giao diện chat: `index.html`, `app.js`, `style.css` |
| `monitoring/logs-insights-queries.md` | Câu truy vấn CloudWatch Logs Insights: độ trễ, lỗi, câu trả lời không có nguồn |
| `deploy/deploy-aws-cli.sh` | Script AWS CLI dựng Lambda, HTTP API, giao diện S3 + CloudFront và phần giám sát |
| `deploy/deploy-security.sh` | Script dựng toàn bộ phần mở rộng (mục 5.9), chạy sau `deploy-aws-cli.sh` |
| `deploy/deploy-doc-admin.sh` | Script dựng vai trò Quản lý tài liệu (mục 5.9, bước 10), chạy sau `deploy-security.sh` |
| `tests/e2e_test.py` | Kiểm thử đầu cuối 17 ca của mục 5.8 và các ca 18–28 của phần mở rộng qua API thật, ghi bảng kết quả `e2e-results.md` |
| `tests/invoke_as.py` | Gọi thẳng Lambda dưới vai trò nhân viên, quản lý hoặc quản lý tài liệu để thử phân quyền, không cần đăng nhập; `--docs` gọi `GET /docs` |
| `sample-docs/` | Tài liệu mẫu (dữ liệu mô phỏng) để nạp vào Knowledge Base |
| `sample-docs/mo-rong/` | Tài liệu của phần mở rộng (tài liệu chỉ cho quản lý, PDF scan, tài liệu có lệnh cài sẵn) và `metadata/*.metadata.json` gắn nhãn phân quyền |
| `sample-docs/quan-ly-tai-lieu/` | Tài liệu mẫu chỉ nhóm Quản lý tài liệu được xem (nhãn `doc_admin`) |

## Triển khai (tóm tắt, chi tiết xem tài liệu kế hoạch)

1. **Lambda**: tạo function `rag-query-handler`, runtime Python 3.13, kiến trúc arm64, 512 MB, timeout 25 giây.
   Dán nội dung `backend/lambda_function.py` vào `lambda_function.py` trên console rồi bấm **Deploy**.
2. **Biến môi trường**: `KB_ID` = ID Knowledge Base; `MODEL_ARN` = `arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0`; `MAX_RESULTS` = `10` (ban đầu dùng 5, xem mục 5.8 của Workshop).
3. **Quyền**: thêm inline policy từ `backend/iam-policy.json` vào execution role của Lambda.
4. **Thử trên console**: tab **Test**, dán `backend/events/ask-ok.json`, bấm **Test**, kết quả phải có `statusCode: 200`.
5. **HTTP API**: route `POST /ask` tích hợp Lambda; bật CORS; throttling rate 5, burst 10.
6. **Frontend**: trong `frontend/app.js`, thay `API_URL` bằng Invoke URL của API + `/ask`; upload 3 file lên bucket frontend;
   phân phối qua CloudFront với Origin Access Control; mỗi lần sửa file thì tạo invalidation `/*`.

## Triển khai nhanh bằng AWS CLI (tùy chọn)

`deploy/deploy-aws-cli.sh` dựng các bước 1–6 ở trên và phần giám sát bằng AWS CLI, dành cho người đã tạo xong Knowledge Base (mục 5.4). Chạy trong AWS CloudShell ở Region Sydney:

```bash
git clone --depth 1 https://github.com/ngocmanhnct/fcaj-internship-report.git repo
KB_ID=<ID Knowledge Base> FE_BUCKET=rag-frontend-<tên>-<số> ALERT_EMAIL=<email nhận cảnh báo> \
  bash repo/workshop-src/deploy/deploy-aws-cli.sh
```

Script chạy lại nhiều lần vẫn an toàn. Cuối cùng nó in địa chỉ API và địa chỉ CloudFront (lưu ở `~/rag-outputs.txt`) và chạy vài ca kiểm thử nhanh. Sau khi chạy, mở email và bấm **Confirm subscription** để nhận cảnh báo.

## Phần mở rộng: bảo mật và vận hành (mục 5.9)

`deploy/deploy-security.sh` dựng đăng nhập bằng Cognito, JWT authorizer, phân quyền tài liệu theo nhóm, giới hạn câu hỏi mỗi ngày, Guardrails, phản hồi 👍/👎, tự Sync, parser Nova Lite cho PDF scan, WAF và đưa API về chung domain CloudFront. Chạy sau `deploy-aws-cli.sh`, trong CloudShell ở Region Sydney:

```bash
KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> TEST_USERS_EMAIL=<email của bạn> \
  bash repo/workshop-src/deploy/deploy-security.sh
```

Tùy chọn: `DAILY_LIMIT` (mặc định 50), `ENABLE_GROUNDING=1` bật kiểm tra bám nguồn (mặc định tắt vì tier Classic của Guardrails chưa hỗ trợ tiếng Việt), `ENABLE_FM_PARSING=0` bỏ parser nâng cao, `ENABLE_WAF=0` bỏ WAF (WAF tính phí cố định khoảng 7 USD/tháng). Sau khi dựng phần mở rộng, `deploy-aws-cli.sh` tự dừng để không ghi đè cấu hình bảo mật; chỉ đặt `ALLOW_RESET=1` khi thật sự muốn quay về bản cơ bản.

### Vai trò Quản lý tài liệu (mục 5.9, bước 10)

`deploy/deploy-doc-admin.sh` thêm nhóm Cognito `quan-ly-tai-lieu`, quyền IAM `rag-doc-admin`, 4 route `/docs` có JWT authorizer, CORS cho bucket tài liệu, behavior `/docs` và `/docs/*` trên CloudFront và trang Quản lý tài liệu trong giao diện. Chạy sau `deploy-security.sh`:

```bash
KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> TEST_USERS_EMAIL=<email của bạn> \
  bash repo/workshop-src/deploy/deploy-doc-admin.sh
```

`TEST_USERS_EMAIL` tạo user mẫu `<tên>+tailieu@<domain>` thuộc cả `nhan-vien` và `quan-ly-tai-lieu`. Thử quyền nhanh: `python3 tests/invoke_as.py employee --docs` (mong đợi `403`), `python3 tests/invoke_as.py doc_admin --docs` (mong đợi `200`).

## Chạy kiểm thử trên máy

```bash
pip install boto3
cd backend
python -m unittest -v test_lambda_function.py test_kb_sync_function.py
```

Kết quả mong đợi: `Ran 35 tests`, `OK`.

## Kiểm thử đầu cuối trên hệ thống thật

Chỉ cần Python 3, không cần cài thêm thư viện. Ca 17 cần upload `sample-docs/upload-later/quy-dinh-gio-lam-viec.md` và Sync, nên chạy riêng trước và sau khi Sync:

```bash
python3 tests/e2e_test.py https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask
python3 tests/e2e_test.py <địa chỉ API> --only 17
```

Sau khi dựng phần mở rộng, API bắt buộc đăng nhập và script mặc định gọi qua CloudFront. Đặt mật khẩu cho 2 user mẫu (đăng nhập một lần trên giao diện) rồi chạy:

```bash
python3 tests/e2e_test.py --employee <tên>+nhanvien@<domain> --manager <tên>+quanly@<domain>
python3 tests/e2e_test.py --waf-test --only 28   # gửi dồn khoảng 400 request để thử WAF
python3 tests/invoke_as.py manager "Xếp loại A được thưởng bao nhiêu tháng lương?"
```

## Ghi chú thiết kế

- **Prompt giữ `$output_format_instructions$`**: thiếu biến này thì `RetrieveAndGenerate` không trả về citations, giao diện sẽ không có nguồn.
- **Mã lỗi rõ ràng**: 400 câu hỏi không hợp lệ (không gọi Bedrock, không tốn tiền), 429 Bedrock quá tải, 502 Bedrock lỗi, 504 chờ quá lâu.
- **Hai loại lỗi, hai alarm**: lỗi Bedrock được bắt và trả 502, nên alarm `rag-api-5xx` sẽ báo. Thiếu biến môi trường, crash hoặc timeout
  làm Lambda báo lỗi thật, nên alarm `rag-lambda-errors` sẽ báo. Muốn thử alarm Lambda: tạm xóa trắng `KB_ID`.
- **Log**: mỗi request in một dòng JSON (độ trễ, số nguồn, mã lỗi). Không ghi nội dung câu hỏi vào log.
- **Không có access key trong code**: Lambda dùng quyền của IAM role; ID cấu hình đặt ở biến môi trường.
- **Chống XSS ở giao diện**: mọi nội dung trả về được gán bằng `textContent`, không dùng `innerHTML`.
- **Thử lại**: boto3 tự thử lại khi Bedrock bận (retry mode `standard`); giao diện tự thử lại một lần với 429, 503, 504 (trừ 429 do hết lượt hỏi trong ngày).
- **Phân quyền ở bước truy xuất** (mở rộng): Lambda lọc theo `access_level` trong lời gọi `RetrieveAndGenerate`, nên đoạn tài liệu không được xem không bao giờ vào prompt. Tài liệu thiếu nhãn bị loại.
- **Vai trò lấy từ token đã xác thực** (mở rộng): `requestContext.authorizer.jwt.claims`, không lấy từ dữ liệu giao diện gửi lên.
- **Chặn đường vòng** (mở rộng): CloudFront gắn header `x-origin-verify` chứa chuỗi bí mật; Lambda trả 403 nếu thiếu. Chuỗi này chỉ nằm trong biến môi trường của Lambda và cấu hình CloudFront, không có trong repo.
- **Mỗi tính năng mở rộng bật bằng một biến môi trường**: để trống thì Lambda chạy đúng như bản cơ bản.
