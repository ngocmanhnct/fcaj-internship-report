# Danh sách ảnh và kết quả cần bổ sung cho mục 5. Workshop

Mỗi khung **Cần bổ sung** trên website là một việc dưới đây. Khi làm đến bước nào trên console, chụp ảnh của bước đó ngay.

Cách chèn ảnh:

1. Lưu ảnh đúng tên vào thư mục ghi ở dòng **Thư mục ảnh** của từng mục bên dưới.
2. Trong file `_index.vi.md` và `_index.md` của mục đó, ngay dưới khung **Cần bổ sung** có sẵn một dòng ảnh dạng `<!-- ![...](/images/...) -->`. Xóa `<!--` và `-->` để ảnh hiện ra.
3. Xóa khung `{{% notice note %}} ... {{% /notice %}}` tương ứng ở cả hai file.
4. Chạy `hugo server` để xem lại trước khi commit.

Không chụp lộ Account ID đầy đủ, access key, email cá nhân nếu không cần; có thể che bớt bằng công cụ chỉnh ảnh.

## 5.1 Tổng quan workshop

Thư mục ảnh: `static/images/5-Workshop/5.1-Workshop-overview/`

- [x] Link giao diện đang chạy (đã điền 02/12).
- [x] Link video demo: https://youtu.be/RjkagTCufV0 (4:46, YouTube Unlisted, đăng 19/12).

## 5.4 Bước 1: Tạo Knowledge Base

Thư mục ảnh: `static/images/5-Workshop/5.4-Knowledge-Base/`

- [x] Tab Properties của bucket: Versioning Enabled, mã hóa SSE-S3 (`01-bucket-properties.png`, chụp 30/11).
- [x] Danh sách file trong bucket (`02-uploaded-docs.png`, chụp 30/11 sau phần mở rộng nên có thêm tài liệu và file metadata, đã ghi chú dưới ảnh).
- [x] Trang chi tiết Knowledge Base: Cohere Embed Multilingual v3, Amazon S3 Vectors (`03-kb-config.png`, đã che KB ID và Account ID).
- [x] Lịch sử Sync của data source `rag-docs-nova` (`04-sync-complete.png`, đã ghi chú dưới ảnh).
- [x] Hỏi thử trên console, có mở chi tiết nguồn (`05-kb-test.png`).
- [x] Lỗi thực tế ở bước này (đã ghi quota bằng 0 và lỗi một file Sync thất bại, ngày 29/11).

## 5.5 Bước 2: Backend với Lambda và HTTP API

Thư mục ảnh: `static/images/5-Workshop/5.5-Backend/`

- [x] Cấu hình Lambda: 512 MB, 25 giây, Python 3.13, arm64 (`01-lambda-config.png`).
- [x] Inline policy `rag-bedrock-query` (`02-iam-policy.png`, đã che Account ID và KB ID).
- [x] Gọi thử Lambda (`03-lambda-test.png`): sau phần mở rộng event `ask-ok` bị từ chối nên thay bằng kết quả `tests/invoke_as.py` trong CloudShell, có chú thích dưới ảnh.
- [x] Dòng log JSON trong log stream (`04-log-json.png`).
- [x] Route `POST /ask` và integration tới `rag-query-handler` (`05-api-route.png`).
- [x] CORS và throttling của stage `$default` (`06-cors-throttling.png`).
- [x] Kết quả gọi API cho câu hỏi đúng (`07-curl-result.png`, chụp 02/12 bằng `e2e_test.py` vì API đã cần token; đã che email).
- [x] Lỗi đã thử trên hệ thống thật (02/12): timeout của Lambda và CORS.

## 5.6 Bước 3: Giao diện web với S3 và CloudFront

Thư mục ảnh: `static/images/5-Workshop/5.6-Frontend/`

- [x] Origin của distribution và Origin access control (`01-cloudfront-oac.png`, đã che ID).
- [x] Bucket policy của bucket giao diện (`02-bucket-policy.png`, đã che Account ID và distribution ID).
- [x] CORS với domain CloudFront (`03-cors-cloudfront.png`).
- [x] Giao diện đang trả lời trên link CloudFront (`04-ui-answer.png`, chụp 29/11 trước khi bật đăng nhập).
- [x] Lỗi 403 khi mở link S3 trực tiếp (`05-s3-403.png`, chụp kết quả `curl` trong CloudShell).
- [x] Lỗi đã thử trên hệ thống thật (02/12): cache CloudFront, đường dẫn sai trả 403, mở thẳng bucket.

## 5.7 Bước 4: Giám sát với CloudWatch và SNS

Thư mục ảnh: `static/images/5-Workshop/5.7-Monitoring/`

- [x] Subscription email Confirmed (`01-sns-confirmed.png`, đã che email).
- [x] Danh sách 3 alarm (`02-alarms.png`).
- [x] Dashboard `rag-dashboard` (`03-dashboard.png`, khoảng 19:30–22:00 UTC ngày 29/11).
- [x] Kết quả câu truy vấn độ trễ (`04-logs-insights.png`, trang Log Analytics mới).
- [x] Email cảnh báo (`05-alarm-email.png`, đã che Account ID, ngày 30/11).
- [x] Đồ thị và lịch sử alarm `rag-api-5xx` (`06-alarm-history.png`, đã che Account ID).
- [x] Lỗi thực tế ở bước này (đã ghi alarm giữ trạng thái lâu khi không có request, ngày 30/11).

## 5.8 Kiểm thử và đo lường

Thư mục ảnh: `static/images/5-Workshop/5.8-Testing/`

- [x] Kết quả kiểm thử đơn vị, 35 ca (`01-unit-tests.png`, chụp lại trong CloudShell ngày 19/12 sau khi thêm vai trò Quản lý tài liệu).
- [x] Kết quả ca 16 (`02-throttling-test.png`, chạy lại 02/12 bằng `e2e_test.py --employee … --only 1 16 19`: 10 × 200, 8 × 429, 12 × 503; đã che email).
- [x] Hai câu trả lời trước và sau khi cập nhật tài liệu ở ca 17 (`03-knowledge-update.png`, chụp trên giao diện ngày 02/12 bằng tài khoản quản lý, đã che email).
- [x] Độ trễ trong Lambda theo từng 5 phút (`04-logs-insights-latency.png`).
- [x] Kết quả `tests/check_with_invoke.py` sau khi thêm 6 tài liệu bổ sung, 28/28 (`05-check-with-invoke.png`, chụp 02/12).
- [x] Bảng kết quả đo thực tế (đã điền ngày 29/11; ảnh Logs Insights ở dòng trên).
- [x] Những lần đã sửa (đã điền ngày 29/11).

## 5.9 Mở rộng: bảo mật và vận hành

Thư mục ảnh: `static/images/5-Workshop/5.9-Security/`

- [x] Sơ đồ kiến trúc bản mở rộng (`01-architecture-extended.png`, vẽ 02/12, vẽ lại 19/12 thêm luồng D–E của vai trò Quản lý tài liệu; file gốc `architecture-extended.drawio` cùng thư mục, ảnh PNG cũng nhúng sẵn sơ đồ nên mở thẳng bằng draw.io được). Sửa sơ đồ thì xuất lại PNG và chép XML không nén sang `submission/architecture.xml`.
- [x] User và nhóm trong `rag-users` (`02-cognito-users.png`, đã che email và mã user).
- [x] Màn hình đăng nhập của trợ lý (`03-login.png`, chụp 30/11).
- [x] Cùng một câu hỏi, nhân viên và quản lý nhận hai kết quả khác nhau (`04-role-filter.png`, ghép 2 ảnh chụp trên giao diện ngày 02/12, đã che email).
- [x] Câu tấn công bị chặn (`05-guardrail-blocked.png`), câu trả lời đã che CCCD (`06-pii-masked.png`), câu trả lời từ PDF scan (`07-scanned-pdf.png`): chụp trên giao diện ngày 02/12 bằng tài khoản nhân viên, đã che email.
- [x] Bảng `rag-feedback` (`08-feedback-table.png`) và số request bị WAF chặn (`09-waf-blocked.png`), chụp 30/11.
- [x] Kết quả ca 19 khi có token: 403 (chạy 02/12), đã điền vào bảng ở bước 11 của cả hai file và vào summary.
- [x] Kết quả các ca 18, 20–28 (đã điền ngày 30/11).
- [x] Vai trò Quản lý tài liệu, chụp 19/12 bằng tài khoản `+tailieu` (đã che email): trang quản lý ngay sau khi upload (`10-doc-manager-upload.png`), câu trả lời từ tài liệu vừa upload và tài liệu nhãn `doc_admin` (`11-doc-manager-answers.png`), kiểm tra quyền ba vai trò bằng `invoke_as.py` trong CloudShell (`12-doc-manager-roles.png`, cắt bỏ thanh trên có tên tài khoản), sau khi xoá tài liệu thử (`13-doc-manager-deleted.png`). Kết quả ca 36–42 đã điền vào bước 10 của cả hai file.

## 5.10 Chi phí và tối ưu chi phí

Thư mục ảnh: `static/images/5-Workshop/5.10-Cost/`

- [x] Chi phí thực tế sau khi làm workshop: ảnh trang **Billing and Cost Management → Bills** hoặc **Cost Explorer** lọc theo dịch vụ (`01-actual-cost.png`).

## 5.11 Dọn dẹp tài nguyên

Thư mục ảnh: `static/images/5-Workshop/5.11-Cleanup/`

- [ ] Cần bổ sung ảnh: trang Billing sau khi dọn dẹp, không còn chi phí phát sinh mới (`01-billing-after-cleanup.png`).
