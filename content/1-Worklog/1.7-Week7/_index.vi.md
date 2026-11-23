---
title: "Worklog Tuần 7"
date: 2026-11-23
weight: 1
chapter: false
pre: " <b> 1.7. </b> "
---

### Mục tiêu tuần 7

- Rà soát lại yêu cầu nhận mộc thực tập (bản cập nhật ngày 21/11/2026) và lập kế hoạch hoàn thành.
- Hoàn thiện bản đề xuất (Proposal) cho Workshop: kiến trúc, dịch vụ, dự toán chi phí.
- Bắt đầu học Lambda và API Gateway để chuẩn bị triển khai.

### Công việc trong tuần

| Ngày | Công việc | Kết quả | Tài liệu tham khảo |
|---|---|---|---|
| Thứ 2, 23/11/2026 | - Đọc lại trang yêu cầu Workshop và tiêu chuẩn Workshop (cập nhật 21/11/2026), đối chiếu với tiến độ hiện tại.<br>- Lập kế hoạch theo tuần đến hạn nộp, thu gọn phạm vi Workshop về phần cốt lõi.<br>- Kiểm tra khả năng triển khai ở Region Sydney: S3 Vectors, mô hình embedding cho Bedrock Knowledge Bases.<br>- Viết bản đề xuất (8 mục) bằng tiếng Việt và tiếng Anh.<br>- Tự vẽ sơ đồ kiến trúc bằng draw.io với bộ AWS Architecture Icons.<br>- Lập dự toán chi phí trên AWS Pricing Calculator cho kịch bản 200 nhân viên, khoảng 22.000 câu hỏi/tháng. | - Xác nhận S3 Vectors và Cohere Embed Multilingual khả dụng ở Asia Pacific (Sydney).<br>- Hoàn thành Proposal song ngữ: bài toán, kiến trúc, lý do chọn dịch vụ, đối chiếu Well-Architected, lộ trình, rủi ro.<br>- Sơ đồ kiến trúc gồm CloudFront, S3, API Gateway (HTTP API), Lambda, Bedrock Knowledge Bases, S3 Vectors, CloudWatch, SNS.<br>- Dự toán khoảng 6,20 USD/tháng (74,40 USD/12 tháng); chi phí mô hình sinh (Nova Lite) chiếm khoảng 76%.<br>- Đề xuất 6 giải pháp tối ưu chi phí (S3 Vectors thay OpenSearch Serverless, HTTP API, Lambda Arm, giới hạn token, log retention, AWS Budgets). | [Yêu cầu Workshop](https://hcm-rules.awsfcaj.com/project/requirement)<br>[Tiêu chuẩn Workshop](https://hcm-rules.awsfcaj.com/project/standard)<br>[S3 Vectors Regions](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors-regions-quotas.html)<br>[Bedrock Knowledge Bases – Regions & models](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-supported.html)<br>[Dự toán chi phí](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd) |
| | | | |
| | | | |

### Kết quả đạt được tuần 7

- (Điền vào cuối tuần)

### Khó khăn và cách giải quyết

- Ô "Average requests per minute" trên Pricing Calculator chỉ nhận số nguyên. Cách giải quyết: quy đổi 22.000 request/tháng thành 1 request/phút trong 12 giờ/ngày, giữ nguyên tổng tải.
- S3 Vectors không phải dịch vụ riêng trên Pricing Calculator. Cách giải quyết: tìm thấy và cấu hình trong mục Amazon S3 (feature S3 Vectors).
- Nhập nhầm đơn vị request của API Gateway (triệu request) khiến dự toán sai lệch lớn. Cách giải quyết: kiểm tra từng dòng trên trang summary và sửa lại đơn vị.
