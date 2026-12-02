---
title : "Tổng quan workshop"
date : 2026-11-28
weight : 1
chapter : false
pre : " <b> 5.1. </b> "
---

#### Bài toán

Ở nhiều công ty, phòng Nhân sự và IT mất nhiều thời gian trả lời những câu hỏi lặp đi lặp lại: "Tôi được bao nhiêu ngày phép?", "Đi công tác được thanh toán khách sạn bao nhiêu?", "Quên mật khẩu thì làm gì?". Câu trả lời đã có sẵn trong tài liệu nội bộ, nhưng tài liệu nằm rải rác ở nhiều file nên nhân viên ngại tự tìm và thường hỏi trực tiếp.

#### Giải pháp

Workshop xây dựng một **trợ lý hỏi đáp tài liệu nội bộ** dạng chat:

+ Nhân viên hỏi bằng tiếng Việt, tự nhiên như hỏi đồng nghiệp.
+ Hệ thống tìm các đoạn tài liệu liên quan nhất, rồi để mô hình ngôn ngữ lớn tổng hợp câu trả lời.
+ Mỗi câu trả lời **kèm nguồn trích dẫn** (tên file và đoạn trích) để người dùng tự kiểm chứng.
+ Câu hỏi không có trong tài liệu thì trợ lý nói rõ là không tìm thấy, không tự bịa.
+ Quản trị viên chỉ cần tải tài liệu mới lên S3 và đồng bộ, trợ lý sẽ dùng được kiến thức mới mà không cần sửa code.

Kỹ thuật được dùng là **RAG (Retrieval-Augmented Generation)**: trước khi sinh câu trả lời, hệ thống truy xuất các đoạn tài liệu liên quan và đưa vào prompt. Nhờ vậy mô hình trả lời dựa trên dữ liệu của công ty thay vì kiến thức chung của nó.

#### Dịch vụ AWS sử dụng

| Dịch vụ | Vai trò trong workshop |
| --- | --- |
| Amazon S3 | Lưu tài liệu gốc (bucket private, bật Versioning) và các file của giao diện web |
| Amazon Bedrock Knowledge Bases | Cắt đoạn tài liệu, tạo embedding, truy xuất và sinh câu trả lời kèm trích dẫn |
| Amazon S3 Vectors | Lưu vector của các đoạn tài liệu với chi phí thấp |
| Amazon Bedrock (Cohere Embed Multilingual v3, Amazon Nova Lite) | Model tạo embedding cho tiếng Việt và model sinh câu trả lời |
| AWS Lambda | Kiểm tra câu hỏi, gọi Knowledge Base, định dạng câu trả lời và danh sách nguồn |
| Amazon API Gateway (HTTP API) | Cung cấp API `POST /ask`, kiểm soát CORS và giới hạn tốc độ |
| Amazon CloudFront | Phân phối giao diện qua HTTPS, giữ bucket private nhờ Origin Access Control |
| Amazon CloudWatch, Amazon SNS | Log, metric, dashboard, alarm và email cảnh báo |
| AWS IAM | Role quyền tối thiểu cho Lambda và Knowledge Base |
| Amazon Cognito (mở rộng) | Đăng nhập, chia người dùng thành nhóm nhân viên và quản lý |
| Amazon DynamoDB (mở rộng) | Đếm số câu hỏi mỗi người mỗi ngày, lưu phản hồi 👍/👎 |
| Amazon Bedrock Guardrails (mở rộng) | Chặn tấn công prompt, che số CCCD và số điện thoại |
| AWS WAF (mở rộng) | Giới hạn số request mỗi IP, chặn IP có tiếng xấu |

#### Sau workshop bạn làm được

+ Tạo Knowledge Base dùng S3 Vectors và nạp tài liệu tiếng Việt.
+ Viết Lambda bằng Python gọi `RetrieveAndGenerate`, xử lý lỗi rõ ràng và ghi log dạng JSON.
+ Đưa Lambda ra ngoài bằng HTTP API có throttling và CORS.
+ Host giao diện web tĩnh an toàn bằng S3 private kết hợp CloudFront OAC.
+ Giám sát hệ thống bằng CloudWatch alarm, dashboard và email qua SNS.
+ Kiểm thử chất lượng câu trả lời, đo độ trễ và ước tính chi phí vận hành.
+ (Mở rộng) Chuẩn bị cho môi trường thật: đăng nhập, phân quyền tài liệu theo nhóm, Guardrails, giới hạn sử dụng, WAF, tự Sync khi tài liệu đổi và đọc PDF scan.

#### Thông tin nhanh

+ **Region:** Asia Pacific (Sydney) `ap-southeast-2`.
+ **Thời gian thực hiện:** khoảng 3–4 giờ, thêm khoảng 1 giờ nếu làm phần mở rộng.
+ **Chi phí làm workshop:** ước tính dưới 1 USD nếu dọn dẹp ngay sau khi xong; phần mở rộng thêm khoảng 0,23 USD cho mỗi ngày giữ WAF (chi tiết ở [mục 5.10](../5.10-cost/)).
+ **Dữ liệu:** sổ tay nhân viên mô phỏng của công ty giả định AnyCompany Việt Nam.
+ **Mã nguồn:** thư mục [workshop-src trên GitHub](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src).

#### Demo

Giao diện đang chạy: <https://d1bq1lk7wg4hpm.cloudfront.net>. Trang yêu cầu đăng nhập bằng tài khoản Cognito (hai tài khoản mẫu nhân viên và quản lý, không công khai). Sau khi bài được duyệt, hệ thống sẽ được xóa theo mục 5.11 và link này không còn hoạt động.

{{% notice note %}}
**Cần bổ sung:** link video demo 3–5 phút (YouTube chế độ Unlisted hoặc Google Drive).
{{% /notice %}}
