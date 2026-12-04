---
title: "Worklog Tuần 1"
date: 2026-10-12
weight: 1
chapter: false
pre: " <b> 1.1. </b> "
---

### Mục tiêu tuần 1

- Nắm quy định và tiêu chí đánh giá của chương trình FCAJ.
- Chọn đề tài Workshop cá nhân.
- Tạo tài khoản AWS an toàn (Budgets, MFA) và bắt đầu học nền tảng IAM.

### Công việc trong tuần

| Ngày | Công việc | Kết quả | Tài liệu tham khảo |
|---|---|---|---|
| Thứ 6, 16/10/2026 | - Đọc nội quy, quy định Workshop, tiêu chí chấm điểm và quy định chuyên cần của FCAJ.<br>- Tìm hiểu danh mục lab trên First Cloud Journey.<br>- So sánh 3 hướng đề tài (xử lý đơn hàng serverless, hệ thống giám sát, trợ lý hỏi đáp tài liệu).<br>- Tìm hiểu chi phí vector store cho Amazon Bedrock Knowledge Bases (OpenSearch Serverless và Amazon S3 Vectors).<br>- Lập lộ trình học các lab nền tảng.<br>- Tạo tài khoản AWS theo hình thức đăng ký mới (AWS Builder ID, quản lý theo project).<br>- Xử lý lỗi project mặc định ở trạng thái "Closed": tạo project mới trong AWS Settings.<br>- Tạo AWS Budget theo dõi mức tiêu credit hằng tháng.<br>- Lab 000002 (IAM): tìm hiểu IAM User, Group, Role, Policy và cấu trúc policy JSON (Effect, Action, Resource).<br>- Lab 000057 (S3 Static Website): tạo S3 bucket, bật Static website hosting, cấp quyền đọc công khai bằng bucket policy; sau đó khóa bucket về private và phân phối qua Amazon CloudFront với Origin Access Control (OAC).<br>- Dựng website báo cáo thực tập: fork template FCAJ, cài Hugo v0.134.3, chạy thử local, điền thông tin sinh viên và worklog tuần 1. | - Nắm được các yêu cầu bắt buộc: 10 buổi lên văn phòng, 3 event, 3 blog, Workshop cá nhân, báo cáo song ngữ.<br>- Chốt đề tài: **Trợ lý hỏi đáp tài liệu nội bộ doanh nghiệp trên AWS** (S3, Bedrock Knowledge Bases, S3 Vectors, Lambda, API Gateway, Cognito, DynamoDB, CloudWatch).<br>- Chọn S3 Vectors thay cho OpenSearch Serverless để tránh chi phí nền cố định.<br>- Tài khoản hoạt động ở gói Free (credit $100, 6 tháng), Region cố định Asia Pacific (Sydney) `ap-southeast-2`.<br>- Phát hiện tài khoản kiểu mới không hỗ trợ IAM user đăng nhập console nên không làm được phần Switch Role của lab; thay bằng bài thực hành tạo policy `lab02-ReadCompanyDocs` (chỉ `s3:GetObject`) và role `lab02-LambdaReadDocsRole` cho Lambda.<br>- Hiểu hai mặt của một role: trust policy (ai được đội role) và permission policy (role được làm gì).<br>- Đã dọn dẹp role và policy sau lab.<br>- Host thành công website tĩnh trên S3 (website endpoint, có index và error document).<br>- Phân phối website qua CloudFront bằng HTTPS, bucket giữ private; chỉ distribution CloudFront được đọc object nhờ OAC và bucket policy có điều kiện `AWS:SourceArn`.<br>- Đã dọn dẹp: tắt và xóa CloudFront distribution, xóa OAC, làm trống và xóa S3 bucket.<br>- Website báo cáo chạy được trên máy (localhost:1313), song ngữ Việt/Anh. | [Quy định Workshop](https://hcm-rules.awsfcaj.com/3-project/)<br>[Tiêu chí chấm](https://hcm-rules.awsfcaj.com/5-scoring/)<br>[First Cloud Journey](https://cloudjourney.awsstudygroup.com/)<br>[S3 Vectors GA](https://aws.amazon.com/blogs/aws/amazon-s3-vectors-now-generally-available-with-increased-scale-and-performance)<br>[Sign up for AWS (new)](https://docs.aws.amazon.com/accounts/latest/reference/sign-in-new.html)<br>[Compare sign-up options](https://docs.aws.amazon.com/accounts/latest/reference/sign-up-for-aws.html)<br>[Lab 000002 – IAM](https://000002.awsstudygroup.com)<br>[Lab 000057 – S3 Static Website](https://000057.awsstudygroup.com)<br>[FCAJ workshop template](https://github.com/thienluhoan/fcj-workshop-template) |

### Kết quả đạt được tuần 1

- Nắm được các yêu cầu để nhận mộc thực tập và chốt đề tài Workshop: trợ lý hỏi đáp tài liệu nội bộ trên AWS.
- Có tài khoản AWS ở Region Sydney, có AWS Budget theo dõi chi phí.
- Hoàn thành 2 lab nền tảng: IAM (policy và role cho Lambda) và S3 Static Website (bucket private phân phối qua CloudFront OAC); đã dọn dẹp tài nguyên sau lab.
- Website báo cáo chạy được trên máy, song ngữ Việt/Anh.

### Khó khăn và cách giải quyết

- Project mặc định sau khi đăng ký ở trạng thái "Closed", console báo "This project is currently inaccessible". Cách giải quyết: kiểm tra trong AWS Settings, tạo project mới.
- Tài khoản đăng ký theo hình thức mới không hỗ trợ IAM user đăng nhập console, nên lab IAM (phần Switch Role) không làm theo hướng dẫn gốc được. Cách giải quyết: đối chiếu tài liệu AWS, chuyển sang bài thực hành tạo policy và role cho dịch vụ Lambda, vẫn bao quát cùng khái niệm.
