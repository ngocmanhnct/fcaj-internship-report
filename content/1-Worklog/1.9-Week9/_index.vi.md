---
title: "Worklog Tuần 9"
date: 2026-11-26
weight: 9
chapter: false
pre: " <b> 1.9. </b> "
---

### Tuần 9 (26/11–2/12/2026)

### Mục tiêu

- Hoàn thiện Proposal và triển khai bản cốt lõi của Workshop.
- Bổ sung bảo mật, kiểm thử hệ thống và ghi lại bài học triển khai.

### Công việc trong tuần

- Hoàn thiện Proposal song ngữ, sơ đồ kiến trúc và dự toán chi phí.
- Triển khai S3, Bedrock Knowledge Base với S3 Vectors, Lambda, HTTP API, giao diện qua CloudFront OAC, CloudWatch và SNS.
- Xử lý quota gọi mô hình bằng 0: kiểm tra Service Quotas, mở case AWS Support và đồng bộ lại tài liệu.
- Bổ sung Cognito, DynamoDB, Guardrails, tự đồng bộ tài liệu, parser PDF scan và AWS WAF.
- Thêm 6 tài liệu mẫu ở định dạng Word, Excel, PDF, tiếng Anh và tài liệu dành cho quản lý; kiểm thử lại hai vai trò.
- Thử alarm bằng lỗi thật và đăng Blog 1, Blog 2.

### Kết quả đạt được

- 4/4 tài liệu đồng bộ thành công sau khi quota được cấp; bản cốt lõi trả lời tiếng Việt kèm nguồn.
- Kiểm thử đạt 11/11 câu hỏi của bản cốt lõi, 28/28 ca cho nhân viên và 14/14 ca cho quản lý; unit test đạt 26/26.
- Hai alarm hoạt động khi thử lỗi; kiểm tra quyền tài liệu, giới hạn truy cập, Guardrails và WAF.
- Blog 1 và Blog 2 đã được đăng. Dự toán bản mở rộng khoảng 16,55 USD/tháng.
- Ghi nhận giới hạn: contextual grounding chặn nhầm một số câu trả lời tiếng Việt nên tắt tính năng này.

### Tài liệu học tập

- [Serverless với Lambda và API Gateway 000066](https://000066.awsfcaj.com/)
- [Tăng quota 000063](https://000063.awsfcaj.com/)
- [Hỗ trợ AWS 000009](https://000009.awsfcaj.com/)
- [CloudWatch 000008](https://000008.awsfcaj.com/)
- [Amazon Cognito 000141](https://000141.awsfcaj.com/)
- [Amazon DynamoDB 000060](https://000060.awsfcaj.com/)
- [AWS WAF 000026](https://000026.awsfcaj.com/)
