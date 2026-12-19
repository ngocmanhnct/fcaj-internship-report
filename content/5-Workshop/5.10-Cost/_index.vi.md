---
title : "Chi phí và tối ưu chi phí"
date : 2026-11-28
weight : 10
chapter : false
pre : " <b> 5.10. </b> "
---

#### 1. Chi phí khi làm workshop

Hầu hết dịch vụ trong bài tính tiền theo lượng sử dụng, nên chi phí làm workshop rất nhỏ:

+ **Amazon Bedrock:** mỗi câu hỏi tốn khoảng 0,0003 USD (đo thực tế khoảng 4.580 token đầu vào và 50 token đầu ra với Nova Lite khi lấy 10 đoạn). Hỏi thử khoảng 100 câu chỉ vài cent. Sync vài tài liệu nhỏ gần như bằng 0.
+ **Lambda, API Gateway, CloudFront, S3, S3 Vectors:** với vài trăm request và vài MB dữ liệu, chi phí gần như bằng 0.
+ **CloudWatch:** 3 alarm và 1 dashboard; nếu còn trong Free Tier thì không mất phí, nếu không thì mỗi alarm khoảng 0,10 USD/tháng.
+ **Phần mở rộng (mục 5.9):** Cognito, DynamoDB và Guardrails với vài chục câu hỏi thử chỉ tốn vài cent. Riêng AWS WAF tính phí cố định theo giờ (5 USD/tháng cho web ACL, 1 USD/tháng cho mỗi rule), tức khoảng 0,23 USD cho mỗi ngày còn giữ web ACL.

Ước tính tổng cộng **dưới 1 USD** nếu dọn dẹp ngay sau khi xong; nếu làm cả phần mở rộng, cộng thêm khoảng 0,23 USD cho mỗi ngày giữ WAF.

![Chi phí thực tế từ 01/11 đến 13/12/2026 trong Cost Explorer](/images/5-Workshop/5.10-Cost/01-actual-cost.png)

*Cost Explorer từ 01/11 đến 13/12/2026, nhóm theo dịch vụ, lọc bỏ khoản Credit để thấy chi phí sử dụng thật (số của tháng 12 là ước tính đến ngày chụp). Khi không lọc, tổng là 0 USD vì credit của gói Free đã trừ hết.*

Số thực tế khớp với ước tính ở trên:

+ Tổng cộng 3,09 USD cho toàn bộ quá trình làm, kiểm thử và giữ hệ thống chạy để chờ duyệt.
+ AWS WAF chiếm 2,93 USD (khoảng 95%), đúng với mức khoảng 0,23 USD cho mỗi ngày giữ web ACL.
+ Bedrock chỉ 0,15 USD cho tất cả các lần hỏi thử và kiểm thử. Cohere Embed, S3, Lambda, API Gateway, CloudFront, DynamoDB, Cognito và CloudWatch đều dưới 0,01 USD.
+ Không tính WAF, phần còn lại khoảng 0,16 USD, dưới mức 1 USD đã ước tính.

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

Đo thực tế bằng metric `InputTokenCount` và `OutputTokenCount` của Amazon Bedrock trên CloudWatch (ngày 02/12): khi lấy 5 đoạn, mỗi câu hỏi dùng khoảng 2.700 token đầu vào; 7 đoạn là khoảng 3.450 token; 10 đoạn (mức đang dùng, để quản lý vẫn tìm đúng đoạn, xem [mục 5.8](../5.8-testing/)) là khoảng 4.580 token. Câu trả lời thực tế chỉ khoảng 45–50 token đầu ra, ít hơn nhiều so với 300 token giả định. Giá token đầu ra của Nova Lite gấp 4 lần token đầu vào, nên tính lại với số đo của 10 đoạn thì Nova Lite khoảng 7,0 USD/tháng, tổng bản cơ bản khoảng 8,5 USD/tháng (bảng trên giữ nguyên số của AWS Pricing Calculator). So với 7 đoạn, mỗi tháng tốn thêm khoảng 1,7 USD.

##### Phần mở rộng (mục 5.9)

Các khoản dưới đây tính theo bảng giá công khai của [Amazon Bedrock](https://aws.amazon.com/bedrock/pricing/), [AWS WAF](https://aws.amazon.com/waf/pricing/), [Amazon Cognito](https://aws.amazon.com/cognito/pricing/) và [Amazon DynamoDB](https://aws.amazon.com/dynamodb/pricing/on-demand/), cùng kịch bản tải ở trên:

| Dịch vụ | Cấu hình chính | Chi phí/tháng |
| --- | --- | --- |
| Amazon Cognito (Essentials) | 200 người dùng hoạt động mỗi tháng | 0,00 USD (10.000 MAU đầu tiên miễn phí, không hết hạn sau 12 tháng) |
| Amazon DynamoDB (on-demand) | 22.000 lượt tăng bộ đếm, khoảng 2.000 phản hồi; bản ghi tự xóa bằng TTL | 0,02 USD |
| Bedrock Guardrails – prompt attack | 22.000 câu hỏi × 1 text unit (tối đa 1.000 ký tự), 0,15 USD/1.000 text unit | 3,30 USD |
| Bedrock Guardrails – regex CCCD, số điện thoại | Áp dụng cho câu trả lời | 0,00 USD (bộ lọc regex miễn phí) |
| AWS WAF | 1 web ACL (5 USD), 2 rule (1 USD mỗi rule), khoảng 50.000 request (0,60 USD/triệu) | 7,03 USD |
| Lambda `rag-kb-sync`, S3 Event Notifications | Vài chục lần chạy mỗi tháng | 0,00 USD (trong Free Tier) |
| Vai trò Quản lý tài liệu (`/docs`, URL upload ký trước) | Vài chục thao tác mỗi tháng, file đi thẳng lên S3 | 0,00 USD (trong Free Tier) |
| Parser Nova Lite | Chỉ file PDF, vài trang mỗi lần cập nhật | dưới 0,01 USD |
| **Cộng thêm** | | **10,35 USD/tháng** |
| Kiểm tra bám nguồn (nếu bật) | 22.000 câu × khoảng 8 text unit (đoạn tài liệu, câu hỏi và câu trả lời đều tính), 0,10 USD/1.000 text unit | 17,60 USD |

| Phương án | Theo AWS Pricing Calculator | Theo số đo token (10 đoạn) | 12 tháng (theo số đo) |
| --- | --- | --- | --- |
| Bản cơ bản (mục 5.4–5.7) | 6,20 USD/tháng | 8,50 USD/tháng | 102,00 USD |
| Cơ bản + mở rộng (mặc định, tắt kiểm tra bám nguồn) | 16,55 USD/tháng | 18,85 USD/tháng | 226,20 USD |
| Cơ bản + mở rộng + kiểm tra bám nguồn | 34,15 USD/tháng | 36,45 USD/tháng | 437,40 USD |

Nhận xét:

+ Phần mở rộng làm chi phí tăng khoảng 2,2–2,7 lần nhưng vẫn dưới 0,10 USD cho mỗi nhân viên mỗi tháng.
+ WAF là khoản lớn nhất và là phí cố định: vẫn khoảng 7 USD/tháng dù không ai hỏi. Từ 1/2/2027, AWS đổi cách tính WAF: bỏ phí web ACL và rule, thay bằng 0,01 USD mỗi giờ cho mỗi tài nguyên được bảo vệ (khoảng 7,30 USD/tháng). Với dự án này, tổng phí WAF gần như không đổi, khoảng 7,33 USD/tháng.
+ Kiểm tra bám nguồn tính trên cả các đoạn tài liệu truy xuất, nên một mình nó đã đắt hơn gấp đôi toàn bộ bản cơ bản. Cộng với việc tier Classic chưa hỗ trợ tiếng Việt, đây là lý do thứ hai để tắt mặc định.

#### 3. Chi phí khi hệ thống để không

Khi không có ai hỏi, Bedrock, Lambda, API Gateway và CloudFront không phát sinh phí. Chỉ còn phí lưu trữ (vài MB trên S3 và S3 Vectors) và phí alarm, tổng cộng dưới 1 USD/tháng. Đây là ưu điểm lớn của kiến trúc serverless so với máy chủ chạy thường trực.

Ngoại lệ là AWS WAF của phần mở rộng: khoảng 7 USD/tháng kể cả khi không có request. Cognito, DynamoDB và Guardrails không tính phí khi không dùng.

#### 4. Các giải pháp tối ưu chi phí đã áp dụng

| Giải pháp | Tác dụng |
| --- | --- |
| Amazon S3 Vectors thay Amazon OpenSearch Serverless | OpenSearch Serverless tính phí theo số OCU được cấp mỗi giờ (theo thông báo năm 2024 của AWS, tối thiểu 2 OCU cho production, 1 OCU cho dev/test; collection group mới cho phép đặt tối thiểu 0 OCU); S3 Vectors không cần cấp năng lực, chỉ khoảng 0,06 USD/tháng với tải của dự án |
| Model sinh cỡ nhỏ (Nova Lite) | Rẻ hơn nhiều lần so với model lớn; có thể chuyển sang Nova Micro nếu chất lượng vẫn đạt |
| Giới hạn token mỗi request | Câu hỏi tối đa 500 ký tự, 10 đoạn truy xuất, câu trả lời tối đa 400 token |
| HTTP API thay REST API, Lambda arm64 | Giảm giá mỗi request và mỗi GB-giây chạy Lambda |
| Log retention 14 ngày | Log không bị lưu và tính phí vĩnh viễn |
| AWS Budgets và throttling | Cảnh báo sớm khi chi phí tăng bất thường; chặn việc gọi API dồn dập làm tốn tiền Bedrock |
| JWT authorizer ở API Gateway (mở rộng) | Request chưa đăng nhập bị chặn trước khi tới Lambda, không tốn tiền Lambda hay Bedrock |
| Giới hạn 50 câu hỏi mỗi người mỗi ngày (mở rộng) | Đặt trần chi phí Bedrock cho mỗi tài khoản, kể cả khi tài khoản bị lộ |
| Bộ lọc regex thay bộ lọc PII có sẵn (mở rộng) | Regex miễn phí và nhận được số CCCD 12 chữ số; bộ lọc PII có sẵn tính 0,10 USD/1.000 text unit và không có loại CCCD của Việt Nam |
| Tắt kiểm tra bám nguồn theo mặc định (mở rộng) | Bớt khoảng 17,60 USD/tháng khi tính năng này chưa hỗ trợ tiếng Việt |
| DynamoDB on-demand và TTL (mở rộng) | Không trả tiền cho dung lượng đọc ghi để không; bản ghi cũ tự xóa, không tốn phí xóa |
| Parser nâng cao chỉ cho PDF (mở rộng) | File `.md` dùng parser mặc định, không tốn token model |

Hướng tối ưu thêm nếu lượng người dùng tăng: lưu sẵn câu trả lời cho các câu hỏi phổ biến, thử Nova Micro hoặc giảm số đoạn truy xuất khi chất lượng vẫn đạt. Khi tài khoản không còn ở gói Free, có thể xem xét gói giá cố định (flat-rate) của CloudFront: gói thấp nhất 0 USD/tháng đã kèm WAF, phù hợp nếu lưu lượng nằm trong hạn mức của gói.
