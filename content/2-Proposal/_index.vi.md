---
title: "Bản đề xuất"
date: 2026-11-23
weight: 2
chapter: false
pre: " <b> 2. </b> "
---

# Trợ lý hỏi đáp tài liệu nội bộ trên AWS
## Giải pháp RAG Serverless giúp nhân viên tra cứu quy trình, chính sách công ty

### 1. Tóm tắt điều hành
Dự án xây dựng một trợ lý hỏi đáp cho một doanh nghiệp giả định quy mô khoảng 200 nhân viên. Nhân viên đặt câu hỏi bằng tiếng Việt về quy trình, chính sách nội bộ (nghỉ phép, công tác phí, quy định IT…), hệ thống trả lời dựa trên kho tài liệu của công ty và **trích dẫn nguồn**. Quản trị viên chỉ cần tải tài liệu mới lên là hệ thống cập nhật được kiến thức.

Giải pháp áp dụng kỹ thuật RAG (Retrieval-Augmented Generation) trên nền tảng serverless của AWS: Amazon Bedrock Knowledge Bases quản lý toàn bộ quy trình cắt đoạn, tạo embedding và truy xuất; Amazon S3 Vectors lưu vector với chi phí thấp; AWS Lambda và Amazon API Gateway cung cấp API; giao diện web tĩnh được phân phối qua Amazon CloudFront. Hệ thống không cần máy chủ thường trực, chi phí tỷ lệ theo lượng sử dụng.

### 2. Tuyên bố vấn đề
*Vấn đề hiện tại*
Phòng HR và IT tốn nhiều thời gian trả lời các câu hỏi lặp lại mà câu trả lời đã có sẵn trong tài liệu. Tài liệu nằm rải rác ở nhiều file, nhân viên khó tìm đúng thông tin và thường hỏi trực tiếp thay vì tự tra cứu.

*Giải pháp*
Một trợ lý hỏi đáp dạng chat: nhân viên hỏi bằng ngôn ngữ tự nhiên, hệ thống tìm các đoạn tài liệu liên quan nhất và dùng mô hình ngôn ngữ lớn để tổng hợp câu trả lời, kèm tên tài liệu nguồn để người dùng tự kiểm chứng. Câu trả lời chỉ dựa trên tài liệu của công ty, giảm rủi ro mô hình "bịa" thông tin.

*Mục tiêu*
- Nhân viên hỏi bằng tiếng Việt và nhận câu trả lời dựa trên tài liệu của công ty, kèm tên tài liệu nguồn; câu hỏi tài liệu không đề cập thì hệ thống trả lời là không tìm thấy.
- Quản trị viên cập nhật kiến thức bằng cách tải tài liệu mới lên S3 và đồng bộ Knowledge Base, không phải sửa code.
- Không có máy chủ chạy thường trực; chi phí theo mức sử dụng, ước tính khoảng 6,20 USD/tháng cho 200 nhân viên (mục 6).
- Có giám sát và cảnh báo qua email khi Lambda lỗi hoặc độ trễ tăng.
- Có hướng dẫn song ngữ từng bước để người khác triển khai lại và dọn dẹp tài nguyên.

*Phạm vi*
- Trong phạm vi: giao diện web hỏi đáp, API, Knowledge Base trên S3 Vectors với tài liệu mẫu, giám sát bằng CloudWatch và SNS, dự toán chi phí, hướng dẫn triển khai và dọn dẹp.
- Ngoài phạm vi ban đầu: đăng nhập và phân quyền, lưu lịch sử hội thoại, đồng bộ tự động (chỉ làm nếu còn thời gian, xem mục 3), dữ liệu thật của doanh nghiệp.

*Phạm vi dữ liệu*
Dự án dùng **dữ liệu mô phỏng**: bộ sổ tay nhân viên mẫu do sinh viên tự soạn và một số văn bản công khai. Khi áp dụng thực tế, doanh nghiệp chỉ cần thay bằng tài liệu của mình trong S3 bucket.

*Lợi ích*
- Giảm số câu hỏi lặp lại gửi tới HR/IT.
- Nhân viên tra cứu được 24/7, có nguồn trích dẫn rõ ràng.
- Chi phí vận hành thấp nhờ kiến trúc serverless và vector store trên S3.

### 3. Kiến trúc giải pháp

[![Sơ đồ kiến trúc trợ lý hỏi đáp tài liệu nội bộ](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

*Sơ đồ kiến trúc đầy đủ sau khi làm phần mở rộng (bấm vào ảnh để xem cỡ lớn). Viền cam đứt nét đánh dấu các thành phần mở rộng; các số 1–10, A–C và D–E được giải thích ở [mục 5.9](../5-workshop/5.9-security/). Kiến trúc cơ bản lúc lập đề xuất ở [mục 5.3](../5-workshop/5.3-architecture/).*

*Luồng hỏi đáp*
1. Người dùng mở giao diện web (S3 + CloudFront) và gửi câu hỏi.
2. API Gateway nhận request và gọi Lambda.
3. Lambda gọi Bedrock Knowledge Bases (`RetrieveAndGenerate`): Knowledge Base tìm các đoạn tài liệu liên quan trong S3 Vectors, sau đó mô hình sinh câu trả lời kèm trích dẫn.
4. Lambda trả câu trả lời và danh sách nguồn về giao diện.

*Luồng nạp tài liệu*
1. Quản trị viên tải tài liệu (PDF, DOCX, TXT) lên S3 bucket nguồn.
2. Chạy đồng bộ (sync) Knowledge Base: tài liệu được cắt đoạn, tạo embedding và lưu vào S3 Vectors.

*Dịch vụ AWS sử dụng và lý do lựa chọn*
- *Amazon S3*: lưu tài liệu gốc và host giao diện web tĩnh. Bền, rẻ, là nguồn dữ liệu được Bedrock Knowledge Bases hỗ trợ trực tiếp.
- *Amazon Bedrock Knowledge Bases*: dịch vụ RAG được AWS quản lý (cắt đoạn, embedding, truy xuất), không phải tự vận hành pipeline.
- *Amazon S3 Vectors*: nơi lưu vector. Chọn thay cho Amazon OpenSearch Serverless vì OpenSearch Serverless tính phí theo năng lực tính toán (OCU) được cấp mỗi giờ, không phù hợp với lượng truy cập nhỏ; S3 Vectors chỉ tính phí theo dung lượng và số truy vấn. Đánh đổi: độ trễ truy vấn cao hơn, chấp nhận được với ứng dụng chat.
- *Amazon Bedrock (mô hình nền tảng)*: Cohere Embed Multilingual để tạo embedding (hỗ trợ tốt tiếng Việt) và Amazon Nova Lite để sinh câu trả lời (mô hình cỡ nhỏ, chi phí thấp). Trả phí theo token, không cần thuê máy chủ GPU.
- *AWS Lambda*: xử lý request hỏi đáp, ghép prompt tiếng Việt và định dạng trích dẫn. Chỉ tính phí khi chạy.
- *Amazon API Gateway (HTTP API)*: cung cấp API cho giao diện web, chi phí thấp hơn REST API, có throttling để chống lạm dụng.
- *Amazon CloudFront*: phân phối giao diện qua HTTPS; S3 bucket giữ private nhờ Origin Access Control (OAC).
- *Amazon CloudWatch + Amazon SNS*: log, metric và cảnh báo qua email khi Lambda lỗi hoặc độ trễ tăng cao.
- *AWS IAM*: mỗi thành phần có role riêng theo nguyên tắc quyền tối thiểu.

*Mở rộng nếu đủ thời gian*: Amazon Cognito (đăng nhập), Amazon DynamoDB (lưu lịch sử hội thoại), tự động đồng bộ Knowledge Base khi có tài liệu mới.

*Kết quả phần mở rộng* ([mục 5.9](../5-workshop/5.9-security/)): đã làm Cognito (đăng nhập, phân quyền tài liệu theo nhóm nhân viên và quản lý) và tự động đồng bộ; DynamoDB dùng để giới hạn số câu hỏi mỗi ngày và lưu phản hồi 👍/👎 thay cho lịch sử hội thoại; thêm AWS WAF và Amazon Bedrock Guardrails.

*Đối chiếu AWS Well-Architected Framework*
- *Security*: bucket private, CloudFront OAC, IAM role quyền tối thiểu cho Lambda (chỉ được gọi Knowledge Base cần dùng), không hard-code thông tin đăng nhập.
- *Reliability*: toàn bộ dịch vụ được AWS quản lý, tự mở rộng; Lambda có retry và log lỗi.
- *Performance Efficiency*: serverless tự co giãn theo lượng request; CloudFront cache giao diện.
- *Cost Optimization*: S3 Vectors thay OpenSearch Serverless, mô hình sinh cỡ nhỏ, không có tài nguyên chạy thường trực, AWS Budgets cảnh báo chi phí.
- *Operational Excellence*: CloudWatch dashboard, alarm và hướng dẫn clean-up đầy đủ.

### 4. Triển khai kỹ thuật
*Các giai đoạn*
1. *Nghiên cứu và thiết kế*: học Lambda, API Gateway, Bedrock; vẽ kiến trúc; viết đề xuất.
2. *Xây dựng lõi RAG*: tạo S3 bucket, Knowledge Base với S3 Vectors, nạp tài liệu mẫu, viết Lambda và API.
3. *Giao diện và giám sát*: giao diện web hỏi đáp, CloudFront, CloudWatch alarm, SNS.
4. *Đánh giá, chi phí, tài liệu*: kiểm thử với bộ câu hỏi mẫu, dự toán chi phí, quay video demo, viết hướng dẫn và clean-up.

*Yêu cầu kỹ thuật*
- Region: Asia Pacific (Sydney) `ap-southeast-2`.
- Lambda viết bằng Python, dùng AWS SDK (boto3).
- Giao diện web tĩnh HTML/JavaScript gọi API qua `fetch`.

### 5. Lộ trình & mốc triển khai
- *Tuần 23–29/11*: học Lambda và API Gateway, vẽ kiến trúc, hoàn thiện đề xuất.
- *Tuần 30/11–06/12*: Knowledge Base + S3 Vectors + Lambda + API Gateway, hỏi đáp chạy được qua API.
- *Tuần 07–13/12*: giao diện web, CloudFront, CloudWatch alarm, dự toán chi phí.
- *Tuần 14–20/12*: kiểm thử, video demo, viết hướng dẫn workshop song ngữ, clean-up.

### 6. Ước tính ngân sách
Dự toán lập bằng AWS Pricing Calculator, Region Asia Pacific (Sydney):
[Xem bảng dự toán trên AWS Pricing Calculator](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd)

*Kịch bản tải*
- 200 nhân viên, mỗi người khoảng 5 câu hỏi/ngày làm việc, tương đương khoảng 22.000 câu hỏi/tháng.
- Mỗi câu hỏi: khoảng 2.000 token đầu vào (câu hỏi, prompt và các đoạn tài liệu truy xuất) và 300 token đầu ra.
- Kho tài liệu khoảng 50 file, khoảng 1.500 vector 1024 chiều, cập nhật vài lần mỗi tháng.

*Chi phí hạ tầng theo tháng*

| Dịch vụ | Cấu hình chính | Chi phí/tháng |
|---|---|---|
| Amazon Bedrock – Amazon Nova Lite | 22.000 request, 2.000 token vào / 300 token ra mỗi request | 4,72 USD |
| Amazon Bedrock – Cohere Embed Multilingual | Embedding câu hỏi và tài liệu (tiếng Việt) | 0,14 USD |
| AWS Lambda | Arm, 512 MB, 22.000 request × 5 giây | 0,00 USD (trong Free Tier) |
| Amazon API Gateway (HTTP API) | 22.000 request | 0,08 USD |
| Amazon S3 Standard | 1 GB tài liệu và frontend | 0,05 USD |
| Amazon S3 Vectors | 1 index, 1.500 vector, 22.000 truy vấn | 0,06 USD |
| Amazon CloudFront | 1 GB truyền dữ liệu | 0,18 USD |
| Amazon CloudWatch | 1 GB log, 3 alarm | 0,97 USD |
| **Tổng** | | **6,20 USD/tháng (74,40 USD/12 tháng)** |

*Nhận xét*: chi phí mô hình sinh văn bản chiếm khoảng 76% tổng chi phí, nên đây là trọng tâm tối ưu. Nếu không tính Free Tier, chi phí Lambda ước khoảng dưới 1 USD/tháng.

*Giải pháp tối ưu chi phí*
- Dùng **Amazon S3 Vectors** thay cho Amazon OpenSearch Serverless: OpenSearch Serverless tính phí theo số OCU được cấp mỗi giờ (theo thông báo năm 2024 của AWS, tối thiểu 2 OCU cho production, 1 OCU cho dev/test), trong khi S3 Vectors chỉ khoảng 0,06 USD/tháng với tải của dự án.
- Chọn mô hình sinh cỡ nhỏ (Nova Lite); có thể chuyển sang Nova Micro nếu chất lượng trả lời vẫn đạt yêu cầu.
- Giới hạn số đoạn tài liệu truy xuất và độ dài câu trả lời để giảm token mỗi request.
- Dùng **HTTP API** thay cho REST API và Lambda kiến trúc **Arm (Graviton)** để giảm chi phí.
- Đặt thời gian lưu log CloudWatch (retention) thay vì mặc định lưu vĩnh viễn.
- Thiết lập AWS Budgets cảnh báo khi chi phí vượt ngưỡng.

### 7. Đánh giá rủi ro
*Ma trận rủi ro*
- Câu trả lời sai hoặc không có trong tài liệu: ảnh hưởng cao, xác suất trung bình.
- Chi phí Bedrock vượt dự kiến: ảnh hưởng trung bình, xác suất thấp.
- Mô hình cần dùng chưa có ở Region Sydney: ảnh hưởng trung bình, xác suất thấp.

*Chiến lược giảm thiểu*
- Prompt yêu cầu mô hình chỉ trả lời từ tài liệu và nói "không tìm thấy" khi không có thông tin; luôn hiển thị nguồn.
- AWS Budgets cảnh báo chi phí; API Gateway throttling; chọn mô hình sinh cỡ nhỏ.
- Kiểm tra danh sách mô hình khả dụng ở Region trước khi triển khai, có phương án mô hình thay thế.

### 8. Kết quả kỳ vọng
- Một hệ thống hỏi đáp chạy thực tế, trả lời bằng tiếng Việt kèm trích dẫn nguồn.
- Hướng dẫn workshop từng bước để người khác triển khai lại được.
- Bảng chi phí và các bài học về tối ưu chi phí cho ứng dụng RAG trên AWS.
