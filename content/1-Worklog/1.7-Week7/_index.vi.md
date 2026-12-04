---
title: "Worklog Tuần 7"
date: 2026-11-23
weight: 7
chapter: false
pre: " <b> 1.7. </b> "
---

### Mục tiêu tuần 7

- Rà soát lại yêu cầu nhận mộc thực tập (bản cập nhật ngày 21/11/2026) và lập kế hoạch hoàn thành.
- Hoàn thiện bản đề xuất (Proposal) cho Workshop: kiến trúc, dịch vụ, dự toán chi phí.
- Bắt đầu học Lambda và API Gateway để chuẩn bị triển khai.
- Triển khai phần cốt lõi của Workshop lên AWS và kiểm thử end-to-end.

### Công việc trong tuần

- Lên văn phòng (buổi 3).
- Đọc lại trang yêu cầu Workshop và tiêu chuẩn Workshop (cập nhật 21/11/2026), đối chiếu với tiến độ hiện tại.
- Lập kế hoạch theo tuần đến hạn nộp, thu gọn phạm vi Workshop về phần cốt lõi.
- Kiểm tra khả năng triển khai ở Region Sydney: S3 Vectors, mô hình embedding cho Bedrock Knowledge Bases.
- Viết bản đề xuất (8 mục) bằng tiếng Việt và tiếng Anh.
- Tự vẽ sơ đồ kiến trúc bằng draw.io với bộ AWS Architecture Icons.
- Lập dự toán chi phí trên AWS Pricing Calculator cho kịch bản 200 nhân viên, khoảng 22.000 câu hỏi/tháng.
- Viết mã nguồn Workshop, có dùng trợ lý AI (Claude) hỗ trợ: hàm Lambda Python gọi `RetrieveAndGenerate` của Bedrock Knowledge Bases và trả về câu trả lời kèm nguồn, giao diện chat HTML/JavaScript, 4 tài liệu mẫu (chính sách nghỉ phép, quy định công tác phí, hướng dẫn IT, quy trình nhận việc mới).
- Đọc hiểu code và chạy kiểm thử đơn vị.
- Dựng khung các mục Workshop song ngữ trên website và bản nháp `summary.md`, `architecture.xml`.
- Viết script triển khai bằng AWS CLI và script kiểm thử end-to-end.
- Triển khai phần cốt lõi ở Region Sydney bằng script: S3 bucket tài liệu (bật Versioning, mã hóa SSE-S3), Knowledge Base dùng Cohere Embed Multilingual v3 và S3 Vectors, Lambda (Python 3.13, arm64, 512 MB) và HTTP API, giao diện trên S3 private qua CloudFront OAC, alarm CloudWatch gửi email qua SNS.
- Sync tài liệu gặp lần lượt lỗi AWS Marketplace, lỗi quyền IAM và `ThrottlingException`; kiểm tra Service Quotas thấy quota gọi model on-demand của Nova Lite và Cohere Embed Multilingual bằng 0, nên mở case AWS Support xin tăng quota.
- Chạy bộ kiểm thử end-to-end qua API, đo độ trễ bằng CloudWatch Logs Insights.
- Bật GitHub Pages cho website báo cáo.
- Đăng ký lịch văn phòng tuần 30/11–4/12 trên Portal.

### Kết quả đạt được tuần 7

- Xác nhận S3 Vectors và Cohere Embed Multilingual khả dụng ở Asia Pacific (Sydney).
- Hoàn thành Proposal song ngữ: bài toán, kiến trúc, lý do chọn dịch vụ, đối chiếu Well-Architected, lộ trình, rủi ro.
- Sơ đồ kiến trúc gồm CloudFront, S3, API Gateway (HTTP API), Lambda, Bedrock Knowledge Bases, S3 Vectors, CloudWatch, SNS.
- Dự toán khoảng 6,20 USD/tháng (74,40 USD/12 tháng); chi phí mô hình sinh (Nova Lite) chiếm khoảng 76%.
- Đề xuất 6 giải pháp tối ưu chi phí (S3 Vectors thay OpenSearch Serverless, HTTP API, Lambda Arm, giới hạn token, log retention, AWS Budgets).
- Mã nguồn và tài liệu mẫu nằm trong thư mục `workshop-src/` của repo báo cáo.
- Kiểm thử đơn vị của Lambda đạt.
- Script `deploy/deploy-aws-cli.sh` dựng toàn bộ phần cốt lõi bằng một lệnh.
- Khung Workshop có sẵn các chỗ cần điền kết quả và ảnh.
- Khoảng 1 giờ sau khi mở case, quota có giá trị (Nova Lite 20 request/phút, Cohere 200 request/phút); Sync lại xong 4/4 tài liệu, một file bị FAILED phải tải lên lại.
- Hỏi qua API ra câu trả lời tiếng Việt kèm nguồn; 11/11 câu hỏi đúng kèm nguồn sau khi sửa prompt (lần đầu 9/11); độ trễ trung bình trong Lambda 0,94 giây.
- Ca kiểm thử throttling: 10 request thành công, 2 request bị 429, 18 request bị 503.
- Giao diện chạy trên link CloudFront; mở thẳng link S3 bị 403 đúng thiết kế.
- Website báo cáo chạy công khai trên GitHub Pages.
- Đăng ký thứ 3 (1/12), thứ 4 (2/12) và thứ 6 (4/12).

### Khó khăn và cách giải quyết

- Ô "Average requests per minute" trên Pricing Calculator chỉ nhận số nguyên. Cách giải quyết: quy đổi 22.000 request/tháng thành 1 request/phút trong 12 giờ/ngày, giữ nguyên tổng tải.
- S3 Vectors không phải dịch vụ riêng trên Pricing Calculator. Cách giải quyết: tìm thấy và cấu hình trong mục Amazon S3 (feature S3 Vectors).
- Nhập nhầm đơn vị request của API Gateway (triệu request) khiến dự toán sai lệch lớn. Cách giải quyết: kiểm tra từng dòng trên trang summary và sửa lại đơn vị.
- Sync Knowledge Base báo ba lỗi khác nhau dù role đã đủ quyền. Nguyên nhân là tài khoản mới có quota gọi model on-demand bằng 0. Cách giải quyết: mở case AWS Support ghi rõ Region và từng quota (chi tiết trong Blog 1).
- Lần chạy kiểm thử đầu chỉ 9/11 câu đúng. Cách giải quyết: chỉnh lại prompt trả lời, chạy lại được 11/11.

### Tài liệu tham khảo

- [Yêu cầu Workshop](https://hcm-rules.awsfcaj.com/project/requirement)
- [Tiêu chuẩn Workshop](https://hcm-rules.awsfcaj.com/project/standard)
- [S3 Vectors Regions](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors-regions-quotas.html)
- [Bedrock Knowledge Bases – Regions & models](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-supported.html)
- [Dự toán chi phí](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd)
- [Bedrock Knowledge Bases](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base.html)
- [RetrieveAndGenerate API](https://docs.aws.amazon.com/bedrock/latest/APIReference/API_agent-runtime_RetrieveAndGenerate.html)
- [Lambda với Python](https://docs.aws.amazon.com/lambda/latest/dg/lambda-python.html)
- [Quota của Amazon Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/quotas.html)
- [Amazon S3 Vectors](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors.html)
- [HTTP API](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api.html)
- [CloudFront OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)
- [Workshop mục 5.4](../../5-workshop/5.4-knowledge-base/)

Ghi chú: tuần này mình dùng trợ lý AI (Claude) hỗ trợ viết code, chạy script triển khai và kiểm thử.
