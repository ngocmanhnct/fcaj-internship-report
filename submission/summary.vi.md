# Trợ lý hỏi đáp tài liệu nội bộ trên AWS

Trợ lý chat RAG serverless trả lời câu hỏi của nhân viên dựa trên tài liệu công ty, có trích dẫn nguồn.

- Website Workshop: https://ngocmanhnct.github.io/fcaj-internship-report/
- Mã nguồn: https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src
- Video demo: [CẦN ĐIỀN: link video]
- Region: Asia Pacific (Sydney) `ap-southeast-2`

## Problem Statement

Phòng Nhân sự và IT mất nhiều thời gian trả lời các câu hỏi lặp lại (phép năm, công tác phí, quên mật khẩu, thủ tục nhận việc). Câu trả lời đã có trong tài liệu nội bộ, nhưng tài liệu nằm rải rác nhiều file nên nhân viên ít tự tra cứu mà thường hỏi trực tiếp.

Công ty cần một trợ lý:

- trả lời câu hỏi bằng tiếng Việt tự nhiên, bất kỳ lúc nào;
- chỉ trả lời từ tài liệu của công ty, nói rõ khi tài liệu không có thông tin thay vì tự bịa;
- hiển thị tài liệu nguồn của mỗi câu trả lời để nhân viên tự kiểm chứng;
- cập nhật được tài liệu mới mà không phải sửa code;
- chi phí vận hành thấp cho công ty khoảng 200 nhân viên, gần như bằng 0 khi không có ai dùng.

Dự án dùng dữ liệu mô phỏng: bộ sổ tay nhân viên của công ty giả định AnyCompany Việt Nam.

## Proposed Solution

Ứng dụng RAG (Retrieval-Augmented Generation) serverless trên AWS:

- **Amazon S3 (bucket tài liệu)**: lưu tài liệu gốc; private, bật Versioning, mã hóa SSE-S3.
- **Amazon Bedrock Knowledge Bases**: RAG được AWS quản lý: cắt đoạn (chunking mặc định, khoảng 300 token), tạo embedding, truy xuất và sinh câu trả lời kèm trích dẫn qua API `RetrieveAndGenerate`.
- **Amazon S3 Vectors**: nơi lưu vector. Chọn thay Amazon OpenSearch Serverless vì không có phí nền, chỉ tính theo dung lượng và số truy vấn.
- **Model trên Amazon Bedrock**: Cohere Embed Multilingual v3 (vector 1024 chiều, hỗ trợ tiếng Việt) và Amazon Nova Lite (model sinh cỡ nhỏ, rẻ, chạy ngay tại Sydney).
- **AWS Lambda (`rag-query-handler`, Python 3.13, arm64, 512 MB, timeout 25 giây)**: kiểm tra câu hỏi (không rỗng, tối đa 500 ký tự), gọi `RetrieveAndGenerate` với prompt tiếng Việt chỉ cho phép dùng các đoạn tài liệu tìm được, giới hạn câu trả lời 400 token với temperature 0,2, gộp trích dẫn thành danh sách nguồn, trả mã lỗi rõ ràng (400, 429, 502, 504) và ghi một dòng log JSON cho mỗi request.
- **Amazon API Gateway (HTTP API `rag-api`, route `POST /ask`)**: đưa Lambda ra ngoài, CORS chỉ cho domain CloudFront, throttling 5 request/giây (burst 10).
- **Amazon CloudFront + Amazon S3 (bucket giao diện)**: phân phối giao diện chat tĩnh (HTML, CSS, JavaScript) qua HTTPS; bucket vẫn private nhờ Origin Access Control (OAC).
- **Amazon CloudWatch + Amazon SNS**: log lưu 14 ngày, câu truy vấn Logs Insights, dashboard và 3 alarm (lỗi Lambda, thời gian chạy Lambda, lỗi 5xx của API) gửi email qua SNS. AWS Budgets cảnh báo chi phí.
- **AWS IAM**: role quyền tối thiểu. Role của Lambda chỉ được truy xuất đúng một Knowledge Base và chỉ gọi Nova Lite (`bedrock:RetrieveAndGenerate` bắt buộc dùng `Resource: "*"`); service role của Knowledge Base do Bedrock tạo, giới hạn trong bucket tài liệu và vector store. Không có access key trong code.

## End-to-End Workflow

Luồng hỏi đáp (số khớp với sơ đồ kiến trúc):

1. Người dùng mở giao diện chat qua CloudFront (HTTPS). CloudFront đọc file tĩnh từ bucket giao diện private qua OAC.
2. Trình duyệt gửi `POST /ask` với `{"question": "..."}` tới HTTP API. API Gateway kiểm tra CORS và throttling.
3. API Gateway gọi Lambda.
4. Lambda kiểm tra câu hỏi và gọi `RetrieveAndGenerate` của Knowledge Base.
5. Knowledge Base tạo embedding cho câu hỏi bằng Cohere Embed Multilingual v3 và tìm 5 đoạn gần nghĩa nhất trong S3 Vectors.
6. Knowledge Base gửi các đoạn đó cùng prompt tới Amazon Nova Lite để sinh câu trả lời kèm trích dẫn.

Lambda trả `{"answer": "...", "sources": [{"file": "...", "excerpt": "..."}]}`; giao diện hiển thị câu trả lời, danh sách nguồn mở rộng được và thời gian trả lời. Câu hỏi ngoài tài liệu nhận một câu trả lời "không tìm thấy" cố định.

Nạp tài liệu: quản trị viên tải tài liệu lên bucket tài liệu rồi chạy Sync trên Knowledge Base. Knowledge Base cắt đoạn, tạo embedding và ghi vector vào S3 Vectors; ngay câu hỏi tiếp theo đã dùng được nội dung mới.

Giám sát: metric của Lambda, API Gateway và log JSON của Lambda được gửi lên CloudWatch. Lỗi Bedrock đã được xử lý trả 502 và được alarm 5xx của API phát hiện; lỗi không xử lý được (thiếu cấu hình, timeout) được alarm lỗi Lambda phát hiện. Alarm gửi tới SNS topic, SNS gửi email cho quản trị viên.

## Additional (Optional)

- **Kiểm thử**: 10 ca kiểm thử đơn vị cho Lambda dùng botocore Stubber (không cần tài khoản AWS) và 17 ca kiểm thử đầu cuối: 11 câu trong phạm vi (có 2 câu cần suy luận đơn giản), 2 câu ngoài tài liệu, đầu vào lỗi, 30 request dồn dập để kiểm tra throttling và một ca cập nhật kiến thức (tải tài liệu mới, Sync, hỏi về nội dung mới). Kết quả ngày 29/11/2026: 11/11 câu trong phạm vi trả lời đúng kèm nguồn đúng (lần chạy đầu 9/11, đã sửa prompt và viết lại một đoạn tài liệu); 2/2 câu ngoài tài liệu không bịa; độ trễ trung bình 0,94 giây, chậm nhất 1,16 giây; gửi dồn 30 request: 10 thành công, 2 bị API Gateway trả 429, 18 trả 503 do tài khoản mới chỉ cho 10 Lambda chạy đồng thời, không có lỗi 500; ca cập nhật kiến thức trả lời đúng ngay sau khi Sync.
- **Well-Architected**: Security (bucket private, OAC, HTTPS, IAM quyền tối thiểu, CORS, kiểm tra đầu vào, mã hóa khi lưu trữ); Reliability (dịch vụ managed nhiều AZ, SDK tự thử lại, Versioning, alarm đã thử bằng lỗi thật); Performance Efficiency (serverless tự co giãn, CloudFront cache, giới hạn số đoạn truy xuất và độ dài câu trả lời); Cost Optimization (S3 Vectors, Nova Lite, HTTP API, arm64, log retention, Budgets); Operational Excellence (log có cấu trúc, dashboard, alarm, hướng dẫn dọn dẹp).
- **Giới hạn đã biết**: API của bản MVP chưa có đăng nhập. Biện pháp giảm thiểu: throttling, giới hạn đầu vào và đầu ra, CORS chỉ cho domain CloudFront, cảnh báo AWS Budgets.
- **Hướng phát triển**: Amazon Cognito để đăng nhập, Amazon DynamoDB lưu lịch sử hội thoại, tự động Sync Knowledge Base khi tài liệu thay đổi.

## Cost

Dự toán bằng AWS Pricing Calculator, Region Asia Pacific (Sydney): https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd

Giả định: 200 nhân viên, mỗi người khoảng 5 câu hỏi mỗi ngày làm việc (khoảng 22.000 câu hỏi/tháng); mỗi câu hỏi khoảng 2.000 token đầu vào và 300 token đầu ra; khoảng 50 tài liệu (khoảng 1.500 vector 1024 chiều).

| Dịch vụ | Cấu hình | Chi phí/tháng (USD) |
| --- | --- | --- |
| Amazon Bedrock – Amazon Nova Lite | 22.000 request, 2.000 token vào / 300 token ra mỗi request | 4,72 |
| Amazon Bedrock – Cohere Embed Multilingual | Embedding câu hỏi và tài liệu | 0,14 |
| AWS Lambda | arm64, 512 MB, 22.000 request × 5 giây | 0,00 (Free Tier) |
| Amazon API Gateway (HTTP API) | 22.000 request | 0,08 |
| Amazon S3 Standard | 1 GB tài liệu và file giao diện | 0,05 |
| Amazon S3 Vectors | 1 index, 1.500 vector, 22.000 truy vấn | 0,06 |
| Amazon CloudFront | 1 GB truyền dữ liệu | 0,18 |
| Amazon CloudWatch | 1 GB log, 3 alarm | 0,97 |
| **Tổng** | | **6,20/tháng (74,40/năm)** |

Model sinh câu trả lời chiếm khoảng 76% tổng chi phí. Khi không có ai dùng, chỉ còn phí lưu trữ và alarm (dưới 1 USD/tháng). Giải pháp tối ưu: S3 Vectors thay OpenSearch Serverless (phí nền vài trăm USD/tháng), model sinh cỡ nhỏ, giới hạn token mỗi request, HTTP API thay REST API, Lambda arm64, log lưu 14 ngày, throttling và AWS Budgets.
