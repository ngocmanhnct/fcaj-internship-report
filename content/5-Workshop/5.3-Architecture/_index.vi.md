---
title : "Kiến trúc và luồng dữ liệu"
date : 2026-11-28
weight : 3
chapter : false
pre : " <b> 5.3. </b> "
---

![Sơ đồ kiến trúc trợ lý hỏi đáp tài liệu nội bộ](/images/2-Proposal/architecture.drawio.png)

#### Luồng hỏi đáp

Các số dưới đây khớp với số trên sơ đồ.

1. **Tải giao diện (HTTPS):** người dùng mở trang web qua Amazon CloudFront. CloudFront lấy `index.html`, `app.js`, `style.css` từ bucket S3 frontend. Bucket này private, chỉ CloudFront đọc được nhờ Origin Access Control (OAC).
2. **Gửi câu hỏi:** trình duyệt gửi `POST /ask` với nội dung `{"question": "..."}` tới Amazon API Gateway (HTTP API). API Gateway kiểm tra CORS và giới hạn tốc độ (throttling).
3. **Invoke:** API Gateway gọi Lambda `rag-query-handler`.
4. **RetrieveAndGenerate:** Lambda kiểm tra câu hỏi (không rỗng, tối đa 500 ký tự), rồi gọi API `RetrieveAndGenerate` của Bedrock Knowledge Bases kèm prompt tiếng Việt.
5. **Tìm vector liên quan:** Knowledge Base đổi câu hỏi thành vector bằng Cohere Embed Multilingual v3, rồi tìm 10 đoạn tài liệu gần nghĩa nhất trong Amazon S3 Vectors.
6. **Sinh câu trả lời:** Knowledge Base ghép các đoạn đó vào prompt, gọi Amazon Nova Lite sinh câu trả lời và đánh dấu phần nào của câu trả lời lấy từ đoạn tài liệu nào (citations).

Lambda nhận kết quả, gộp các trích dẫn cùng file thành danh sách nguồn, rồi trả JSON `{"answer": "...", "sources": [...]}` ngược về trình duyệt qua API Gateway.

#### Luồng nạp tài liệu (đường Sync trên sơ đồ)

1. Quản trị viên tải tài liệu (`.md`, `.txt`, `.pdf`, `.docx`…) lên bucket S3 tài liệu.
2. Quản trị viên bấm **Sync** trên Knowledge Base. Knowledge Base đọc từng file, cắt thành các đoạn khoảng 300 token (chunking mặc định), tạo embedding cho từng đoạn và ghi vector vào S3 Vectors.
3. Từ câu hỏi tiếp theo, trợ lý đã dùng được nội dung mới. Không cần sửa code hay deploy lại.

#### Luồng giám sát

+ Lambda ghi mỗi request thành một dòng log JSON (độ trễ, số nguồn, mã lỗi) vào Amazon CloudWatch Logs. Lambda và API Gateway tự gửi metric (số request, số lỗi, thời gian chạy) lên CloudWatch.
+ Ba CloudWatch alarm theo dõi lỗi của Lambda, thời gian chạy của Lambda và lỗi 5xx của API. Khi vượt ngưỡng, alarm gửi thông báo tới Amazon SNS, SNS gửi email cho quản trị viên.

#### Vì sao chọn các dịch vụ này

| Dịch vụ | Lý do chọn | Phương án đã cân nhắc |
| --- | --- | --- |
| Amazon Bedrock Knowledge Bases | RAG được AWS quản lý trọn gói: cắt đoạn, embedding, truy xuất, trích dẫn; không phải tự viết pipeline | Tự viết pipeline bằng LangChain: nhiều code và nhiều thứ phải vận hành hơn |
| Amazon S3 Vectors | Tính phí theo dung lượng và số truy vấn, không phải cấp năng lực trước | Amazon OpenSearch Serverless: tính phí theo số OCU được cấp mỗi giờ, phải đặt mức năng lực tối thiểu và tối đa |
| Cohere Embed Multilingual v3 | Hỗ trợ nhiều ngôn ngữ, trong đó có tiếng Việt | Amazon Titan Text Embeddings V2: phương án dự phòng |
| Amazon Nova Lite | Model cỡ nhỏ, rẻ, chạy ngay tại Sydney, đủ tốt để tóm tắt từ tài liệu | Model lớn hơn: chất lượng cao hơn nhưng đắt hơn nhiều lần |
| AWS Lambda | Chỉ tính tiền khi có request, tự co giãn | EC2 hoặc container: tốn tiền cả khi không có ai dùng |
| Amazon API Gateway (HTTP API) | Rẻ hơn và độ trễ thấp hơn REST API, đủ CORS và throttling | REST API: nhiều tính năng hơn nhưng không cần cho bài này |
| Amazon CloudFront + S3 | HTTPS, cache gần người dùng, bucket vẫn private | S3 static website hosting: chỉ có HTTP và bucket phải public |

#### Đối chiếu AWS Well-Architected Framework

| Trụ cột | Cách workshop đáp ứng |
| --- | --- |
| Operational Excellence | Log JSON cho mọi request, câu truy vấn Logs Insights, dashboard, 3 alarm gửi email qua SNS, log lưu 14 ngày, hướng dẫn dọn dẹp đầy đủ |
| Security | Bucket private, CloudFront OAC, HTTPS; IAM role quyền tối thiểu (Lambda chỉ đọc đúng một Knowledge Base, chỉ gọi đúng Nova Lite); không có access key trong code; CORS chỉ cho domain CloudFront; kiểm tra đầu vào; dữ liệu S3 được mã hóa SSE-S3 |
| Reliability | Toàn bộ là dịch vụ managed chạy trên nhiều Availability Zone; Versioning cho tài liệu; boto3 tự thử lại khi Bedrock bận; mã lỗi rõ ràng (400, 429, 502, 504); alarm phát hiện lỗi đã được thử bằng lỗi thật |
| Performance Efficiency | Serverless tự co giãn theo lượng request; CloudFront cache giao diện; số đoạn truy xuất (5) và giới hạn độ dài câu trả lời (400 token) được chọn có lý do; Lambda arm64 |
| Cost Optimization | S3 Vectors thay OpenSearch Serverless; Nova Lite; HTTP API; Lambda arm64; log retention 14 ngày; AWS Budgets; dự toán khoảng 6,20 USD/tháng cho 200 nhân viên (đo thực tế khoảng 8,5 USD/tháng, xem mục 5.10) |

#### Giới hạn đã biết

API của bản MVP chưa có đăng nhập: ai biết địa chỉ API đều gọi được. Các biện pháp giảm thiểu đã áp dụng:

+ Throttling 5 request/giây (tối đa dồn 10) ở API Gateway, vượt quá thì trả `429` mà không gọi Bedrock.
+ Câu hỏi tối đa 500 ký tự, câu trả lời tối đa 400 token để giới hạn chi phí mỗi request.
+ CORS chỉ cho phép domain CloudFront, nên trang web khác không nhúng được API này.
+ AWS Budgets gửi email khi chi phí vượt ngưỡng.

Phần mở rộng ở [mục 5.9](../5.9-security/) giải quyết giới hạn này: bắt buộc đăng nhập bằng Amazon Cognito, phân quyền tài liệu theo nhóm, giới hạn câu hỏi mỗi người mỗi ngày bằng Amazon DynamoDB, Amazon Bedrock Guardrails, AWS WAF, tự động Sync khi tài liệu thay đổi và vai trò Quản lý tài liệu để người giữ tài liệu tự cập nhật trên web. Lưu lịch sử hội thoại vẫn là hướng mở rộng tiếp theo.
