---
title: "Workshop"
date: 2026-11-28
weight: 5
chapter: false
pre: " <b> 5. </b> "
---

# Trợ lý hỏi đáp tài liệu nội bộ trên AWS

#### Tổng quan

Workshop này hướng dẫn xây dựng một trợ lý hỏi đáp dạng chat cho nhân viên công ty. Nhân viên hỏi bằng tiếng Việt về nghỉ phép, công tác phí, quy định IT…; hệ thống tìm các đoạn tài liệu liên quan và sinh câu trả lời **kèm nguồn trích dẫn**. Kỹ thuật sử dụng là RAG (Retrieval-Augmented Generation) trên các dịch vụ serverless của AWS, không có máy chủ nào chạy thường trực.

Dịch vụ chính: Amazon S3, Amazon Bedrock Knowledge Bases, Amazon S3 Vectors, AWS Lambda, Amazon API Gateway (HTTP API), Amazon CloudFront, Amazon CloudWatch, Amazon SNS và AWS IAM. Phần mở rộng (mục 5.9) dùng thêm Amazon Cognito, Amazon DynamoDB, Amazon Bedrock Guardrails và AWS WAF. Toàn bộ chạy ở Region Asia Pacific (Sydney) `ap-southeast-2`, riêng WAF cho CloudFront được tạo ở `us-east-1` theo quy định của AWS.

Dữ liệu trong workshop là **dữ liệu mô phỏng**: bộ sổ tay nhân viên của công ty giả định AnyCompany Việt Nam.

#### Nội dung

1. [Tổng quan workshop](5.1-workshop-overview/)
2. [Chuẩn bị](5.2-prerequisite/)
3. [Kiến trúc và luồng dữ liệu](5.3-architecture/)
4. [Bước 1: Tạo Knowledge Base](5.4-knowledge-base/)
5. [Bước 2: Backend với Lambda và HTTP API](5.5-backend/)
6. [Bước 3: Giao diện web với S3 và CloudFront](5.6-frontend/)
7. [Bước 4: Giám sát với CloudWatch và SNS](5.7-monitoring/)
8. [Kiểm thử và đo lường](5.8-testing/)
9. [Mở rộng: bảo mật và vận hành](5.9-security/)
10. [Chi phí và tối ưu chi phí](5.10-cost/)
11. [Dọn dẹp tài nguyên](5.11-cleanup/)
