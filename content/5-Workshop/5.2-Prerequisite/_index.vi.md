---
title : "Chuẩn bị"
date : 2026-11-28
weight : 2
chapter : false
pre : " <b> 5.2. </b> "
---

#### Tài khoản AWS và Region

+ Một tài khoản AWS có quyền quản trị, hoặc ít nhất đủ quyền với S3, Bedrock, Lambda, API Gateway, CloudFront, CloudWatch, SNS và IAM.
+ Toàn bộ workshop chạy ở Region **Asia Pacific (Sydney) `ap-southeast-2`**. Trước mỗi bước, kiểm tra Region ở góc trên bên phải console: tài nguyên tạo nhầm Region sẽ không thấy nhau, ví dụ Lambda ở Region khác không gọi được Knowledge Base ở Sydney.
+ Nên tạo một **AWS Budgets** cảnh báo chi phí (ví dụ 10 USD/tháng) trước khi bắt đầu, để nhận email ngay khi chi phí tăng bất thường.

#### Model trên Amazon Bedrock

Workshop dùng hai model, đều chạy được tại Sydney:

| Model | Dùng để | Model ID |
| --- | --- | --- |
| Cohere Embed Multilingual v3 | Đổi tài liệu và câu hỏi thành vector 1024 chiều; hỗ trợ tốt tiếng Việt | `cohere.embed-multilingual-v3` |
| Amazon Nova Lite | Sinh câu trả lời từ các đoạn tài liệu tìm được | `amazon.nova-lite-v1:0` |

Vào **Amazon Bedrock → Model catalog**, tìm hai model trên và kiểm tra tài khoản dùng được ở Region Sydney. Nếu lúc Sync hoặc lúc hỏi thử báo lỗi không có quyền dùng model, xem mục Lỗi hay gặp ở [Bước 1](../5.4-knowledge-base/).

#### Công cụ trên máy

+ Trình duyệt web (Chrome, Edge hoặc Firefox).
+ **curl** hoặc **Postman** để gọi thử API. Trên Windows, chạy các lệnh curl trong **Git Bash** (cài kèm Git for Windows) để dùng đúng cú pháp trong bài.
+ (Tùy chọn) **Python 3.10 trở lên** và thư viện `boto3` để chạy kiểm thử đơn vị của Lambda trên máy.

#### Mã nguồn và tài liệu mẫu

Tải thư mục [workshop-src](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src) về máy:

| Thư mục | Nội dung |
| --- | --- |
| `sample-docs/` | 4 tài liệu mẫu để nạp vào Knowledge Base |
| `sample-docs/upload-later/` | 1 tài liệu dùng để thử cập nhật kiến thức ở [phần kiểm thử](../5.8-testing/) |
| `backend/` | Code Lambda, kiểm thử đơn vị, test event, IAM policy |
| `frontend/` | Giao diện chat: `index.html`, `app.js`, `style.css` |
| `monitoring/` | Các câu truy vấn CloudWatch Logs Insights |

Bộ tài liệu mẫu là sổ tay nhân viên của công ty giả định **AnyCompany Việt Nam**:

| File | Nội dung chính |
| --- | --- |
| `chinh-sach-nghi-phep.md` | Phép năm, quy trình xin nghỉ, nghỉ ốm, nghỉ việc riêng, nghỉ không lương |
| `quy-dinh-cong-tac-phi.md` | Định mức khách sạn, phụ cấp lưu trú, tạm ứng, quyết toán |
| `huong-dan-it.md` | Mật khẩu, MFA, quên mật khẩu, VPN, thiết bị, sự cố bảo mật |
| `quy-trinh-nhan-viec-moi.md` | Ngày đầu tiên, tuần đầu tiên, thử việc |
| `upload-later/quy-dinh-gio-lam-viec.md` | Giờ làm việc, làm việc từ xa, đi trễ, làm thêm giờ |

#### Quy ước đặt tên

Mọi tài nguyên đặt tiền tố `rag-` để dễ tìm và dễ dọn dẹp:

| Tài nguyên | Tên dùng trong bài |
| --- | --- |
| S3 bucket tài liệu | `rag-docs-<tên>-<số>` |
| Knowledge Base | `rag-company-kb` |
| Lambda function | `rag-query-handler` |
| HTTP API | `rag-api` |
| S3 bucket giao diện | `rag-frontend-<tên>-<số>` |
| SNS topic | `rag-alerts` |
| CloudWatch alarm | `rag-lambda-errors`, `rag-lambda-slow`, `rag-api-5xx` |
| CloudWatch dashboard | `rag-dashboard` |

Tên S3 bucket phải là duy nhất trên toàn AWS, nên thay `<tên>-<số>` bằng tên của bạn và vài chữ số, ví dụ `rag-docs-manh-2026`.

{{% notice tip %}}
Giao diện console của AWS thay đổi theo thời gian. Nếu tên nút trong bài khác đôi chút với màn hình của bạn, hãy tìm mục có ý nghĩa tương tự; các thông số cấu hình vẫn giữ nguyên.
{{% /notice %}}
