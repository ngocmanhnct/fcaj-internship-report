---
title : "Chi phí và tối ưu chi phí"
date : 2026-11-28
weight : 9
chapter : false
pre : " <b> 5.9. </b> "
---

#### 1. Chi phí khi làm workshop

Hầu hết dịch vụ trong bài tính tiền theo lượng sử dụng, nên chi phí làm workshop rất nhỏ:

+ **Amazon Bedrock:** mỗi câu hỏi tốn khoảng 0,0002 USD (khoảng 2.000 token đầu vào và 300 token đầu ra với Nova Lite). Hỏi thử khoảng 100 câu chỉ vài cent. Sync vài tài liệu nhỏ gần như bằng 0.
+ **Lambda, API Gateway, CloudFront, S3, S3 Vectors:** với vài trăm request và vài MB dữ liệu, chi phí gần như bằng 0.
+ **CloudWatch:** 3 alarm và 1 dashboard; nếu còn trong Free Tier thì không mất phí, nếu không thì mỗi alarm khoảng 0,10 USD/tháng.

Ước tính tổng cộng **dưới 1 USD** nếu dọn dẹp ngay sau khi xong.

{{% notice note %}}
**Cần bổ sung:** chi phí thực tế sau khi làm workshop: ảnh trang **Billing and Cost Management → Bills** hoặc **Cost Explorer** lọc theo dịch vụ (`01-actual-cost.png`).
{{% /notice %}}
<!-- ![Chi phí thực tế](/images/5-Workshop/5.9-Cost/01-actual-cost.png) -->

#### 2. Dự toán khi vận hành thật

Dự toán lập bằng AWS Pricing Calculator, Region Asia Pacific (Sydney): [xem bảng dự toán](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd).

Kịch bản tải:

+ 200 nhân viên, mỗi người khoảng 5 câu hỏi mỗi ngày làm việc, tương đương khoảng 22.000 câu hỏi mỗi tháng.
+ Mỗi câu hỏi khoảng 2.000 token đầu vào (prompt, câu hỏi và các đoạn tài liệu) và 300 token đầu ra.
+ Kho tài liệu khoảng 50 file, khoảng 1.500 vector 1024 chiều, cập nhật vài lần mỗi tháng.

| Dịch vụ | Cấu hình chính | Chi phí/tháng |
| --- | --- | --- |
| Amazon Bedrock – Amazon Nova Lite | 22.000 request, 2.000 token vào / 300 token ra mỗi request | 4,72 USD |
| Amazon Bedrock – Cohere Embed Multilingual | Embedding câu hỏi và tài liệu | 0,14 USD |
| AWS Lambda | Arm, 512 MB, 22.000 request × 5 giây | 0,00 USD (trong Free Tier) |
| Amazon API Gateway (HTTP API) | 22.000 request | 0,08 USD |
| Amazon S3 Standard | 1 GB tài liệu và frontend | 0,05 USD |
| Amazon S3 Vectors | 1 index, 1.500 vector, 22.000 truy vấn | 0,06 USD |
| Amazon CloudFront | 1 GB truyền dữ liệu | 0,18 USD |
| Amazon CloudWatch | 1 GB log, 3 alarm | 0,97 USD |
| **Tổng** | | **6,20 USD/tháng (74,40 USD/12 tháng)** |

Nhận xét: model sinh câu trả lời chiếm khoảng 76% tổng chi phí, nên đây là trọng tâm khi tối ưu. Nếu không tính Free Tier, chi phí Lambda vẫn dưới 1 USD/tháng.

#### 3. Chi phí khi hệ thống để không

Khi không có ai hỏi, Bedrock, Lambda, API Gateway và CloudFront không phát sinh phí. Chỉ còn phí lưu trữ (vài MB trên S3 và S3 Vectors) và phí alarm, tổng cộng dưới 1 USD/tháng. Đây là ưu điểm lớn của kiến trúc serverless so với máy chủ chạy thường trực.

#### 4. Các giải pháp tối ưu chi phí đã áp dụng

| Giải pháp | Tác dụng |
| --- | --- |
| Amazon S3 Vectors thay Amazon OpenSearch Serverless | OpenSearch Serverless có phí nền tối thiểu vài trăm USD/tháng kể cả khi không có truy vấn; S3 Vectors chỉ khoảng 0,06 USD/tháng với tải của dự án |
| Model sinh cỡ nhỏ (Nova Lite) | Rẻ hơn nhiều lần so với model lớn; có thể chuyển sang Nova Micro nếu chất lượng vẫn đạt |
| Giới hạn token mỗi request | Câu hỏi tối đa 500 ký tự, 5 đoạn truy xuất, câu trả lời tối đa 400 token |
| HTTP API thay REST API, Lambda arm64 | Giảm giá mỗi request và mỗi GB-giây chạy Lambda |
| Log retention 14 ngày | Log không bị lưu và tính phí vĩnh viễn |
| AWS Budgets và throttling | Cảnh báo sớm khi chi phí tăng bất thường; chặn việc gọi API dồn dập làm tốn tiền Bedrock |

Hướng tối ưu thêm nếu lượng người dùng tăng: lưu sẵn câu trả lời cho các câu hỏi phổ biến, thử Nova Micro hoặc giảm số đoạn truy xuất khi chất lượng vẫn đạt.
