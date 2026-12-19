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
+ Quản trị viên chỉ cần tải tài liệu mới lên S3 và đồng bộ, trợ lý sẽ dùng được kiến thức mới mà không cần sửa code. Ở phần mở rộng, người giữ tài liệu (vai trò Quản lý tài liệu) tự upload, đổi người được xem và thu hồi tài liệu ngay trên trang web, không cần tài khoản AWS.

Kỹ thuật được dùng là **RAG (Retrieval-Augmented Generation)**: trước khi sinh câu trả lời, hệ thống truy xuất các đoạn tài liệu liên quan và đưa vào prompt. Nhờ vậy mô hình trả lời dựa trên dữ liệu của công ty thay vì kiến thức chung của nó.

[![Kiến trúc trợ lý hỏi đáp tài liệu nội bộ, bản đầy đủ phần mở rộng](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

*Kiến trúc đầy đủ sau phần mở rộng (bấm vào ảnh để xem cỡ lớn). Bản cơ bản giải thích ở [mục 5.3](../5.3-architecture/), các thành phần mở rộng (khung cam nét đứt) ở [mục 5.9](../5.9-security/).*

#### Kết quả đạt được

| Tiêu chí | Kết quả | Chi tiết |
| --- | --- | --- |
| Trả lời đúng, kèm đúng nguồn | 28/28 câu hỏi kiểm thử với tài khoản nhân viên, 14/14 với tài khoản quản lý | [Mục&nbsp;5.8](../5.8-testing/) |
| Kiểm thử đơn vị | 35/35 ca đạt, chạy trên máy, không cần tài khoản AWS | [Mục&nbsp;5.8](../5.8-testing/) |
| Độ trễ | Trung bình 0,94 giây, p90 1,12 giây cho cả tìm đoạn lẫn sinh câu trả lời (đo từ CloudShell ngày 29/11) | [Mục&nbsp;5.8](../5.8-testing/) |
| Bảo mật | Đăng nhập bằng Cognito, lọc tài liệu theo nhóm ngay ở bước truy xuất, Guardrails chặn tấn công prompt và che số CCCD, số điện thoại, WAF giới hạn request | [Mục&nbsp;5.9](../5.9-security/) |
| Cập nhật kiến thức | Tải tài liệu lên S3 là Knowledge Base tự Sync, không cần sửa code; vai trò Quản lý tài liệu upload, đổi nhãn, xoá tài liệu ngay trên web (7/7 ca kiểm thử đạt) | [Mục&nbsp;5.9](../5.9-security/) |
| Chi phí vận hành cho 200 nhân viên | Khoảng 8,5 USD/tháng cho bản cơ bản theo số token đo thật; phần mở rộng thêm khoảng 10,35 USD/tháng | [Mục&nbsp;5.10](../5.10-cost/) |
| Dọn dẹp | Hướng dẫn xoá từng tài nguyên theo thứ tự, kèm bảng kiểm tra lại | [Mục&nbsp;5.11](../5.11-cleanup/) |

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
| Amazon Cognito (mở rộng) | Đăng nhập, chia người dùng thành nhóm nhân viên, quản lý và quản lý tài liệu |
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
+ (Mở rộng) Chuẩn bị cho môi trường thật: đăng nhập, phân quyền tài liệu theo nhóm, Guardrails, giới hạn sử dụng, WAF, tự Sync khi tài liệu đổi, đọc PDF scan và trang quản lý tài liệu cho người không có tài khoản AWS.

#### Lộ trình workshop

| Mục | Bạn làm gì | Thời gian (ước tính) |
| --- | --- | --- |
| [5.2 Chuẩn bị](../5.2-prerequisite/) | Kiểm tra tài khoản, Region Sydney, model Bedrock, công cụ và mã nguồn mẫu | 15 phút |
| [5.3 Kiến trúc](../5.3-architecture/) | Hiểu luồng hỏi đáp và lý do chọn từng dịch vụ | 10 phút |
| [5.4 Knowledge Base](../5.4-knowledge-base/) | Tạo bucket tài liệu, Knowledge Base dùng S3 Vectors, Sync và hỏi thử | 45 phút |
| [5.5 Backend](../5.5-backend/) | Lambda gọi `RetrieveAndGenerate` và HTTP API `POST /ask` | 60 phút |
| [5.6 Giao diện](../5.6-frontend/) | Giao diện chat trên S3 private và CloudFront OAC | 30 phút |
| [5.7 Giám sát](../5.7-monitoring/) | Dashboard, alarm và email cảnh báo qua SNS | 30 phút |
| [5.8 Kiểm thử](../5.8-testing/) | Kiểm thử đơn vị, kiểm thử đầu cuối, đo độ trễ | 30 phút |
| [5.9 Mở rộng](../5.9-security/) | Đăng nhập, phân quyền tài liệu, Guardrails, WAF, tự Sync, đọc PDF scan, vai trò Quản lý tài liệu | 60 phút |
| [5.10 Chi phí](../5.10-cost/) | Dự toán, số đo thực tế và các cách tối ưu | 10 phút |
| [5.11 Dọn dẹp](../5.11-cleanup/) | Xoá tài nguyên theo đúng thứ tự | 20 phút |

#### Thông tin nhanh

+ **Region:** Asia Pacific (Sydney) `ap-southeast-2`.
+ **Thời gian thực hiện:** khoảng 4 giờ cho bản cơ bản, thêm khoảng 1 giờ nếu làm phần mở rộng (cộng từ bảng lộ trình ở trên).
+ **Chi phí làm workshop:** ước tính dưới 1 USD nếu dọn dẹp ngay sau khi xong; phần mở rộng thêm khoảng 0,23 USD cho mỗi ngày giữ WAF. Thực tế đến 13/12 là 3,09 USD, trong đó WAF 2,93 USD vì hệ thống được giữ lại chờ duyệt (chi tiết ở [mục 5.10](../5.10-cost/)).
+ **Dữ liệu:** sổ tay nhân viên mô phỏng của công ty giả định AnyCompany Việt Nam.
+ **Mã nguồn:** thư mục [workshop-src trên GitHub](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src).

#### Demo

Giao diện đang chạy: <https://d1bq1lk7wg4hpm.cloudfront.net>. Trang yêu cầu đăng nhập bằng tài khoản Cognito (ba tài khoản mẫu nhân viên, quản lý và quản lý tài liệu, không công khai). Sau khi bài được duyệt, hệ thống sẽ được xóa theo mục 5.11 và link này không còn hoạt động.

Video demo (4:46): <https://youtu.be/RjkagTCufV0>. Video quay trên hệ thống thật: hỏi đáp có trích nguồn, phân quyền theo vai trò, Guardrails, bảo vệ tầng API, tự đồng bộ khi upload, vai trò Quản lý tài liệu, giám sát, kiểm thử và chi phí. Giọng đọc tạo bằng ElevenLabs (elevenlabs.io); email và mã tài nguyên trong video đã được che.

{{< youtube RjkagTCufV0 >}}
