# Trợ lý hỏi đáp tài liệu nội bộ trên AWS

Trợ lý chat RAG serverless trả lời câu hỏi của nhân viên dựa trên tài liệu công ty, có trích dẫn nguồn.

- Website Workshop: https://ngocmanhnct.github.io/fcaj-internship-report/
- Mã nguồn: https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src
- Video demo: https://youtu.be/RjkagTCufV0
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

Trợ lý chat RAG (Retrieval-Augmented Generation) serverless trên AWS. Nhân viên đặt câu hỏi bằng tiếng Việt trên trang web; hệ thống tìm các đoạn liên quan nhất trong tài liệu công ty bằng Amazon Bedrock Knowledge Bases (vector lưu trên Amazon S3 Vectors) rồi để Amazon Nova Lite viết câu trả lời chỉ dựa trên các đoạn đó, luôn kèm nguồn và ngày hiệu lực. Câu hỏi ngoài tài liệu nhận câu "không tìm thấy" cố định thay vì câu trả lời bịa.

Để dùng thật, phần mở rộng thêm đăng nhập bằng Amazon Cognito, phân quyền tài liệu theo vai trò (nhân viên, quản lý, quản lý tài liệu), giới hạn câu hỏi mỗi ngày, Amazon Bedrock Guardrails, AWS WAF, tự đồng bộ khi tài liệu thay đổi và trang web để người giữ tài liệu tự upload, đổi nhãn, xoá tài liệu mà không cần tài khoản AWS. Toàn bộ là serverless nên chi phí theo mức sử dụng và gần như bằng 0 khi không ai dùng. Nhiệm vụ của từng dịch vụ nằm ở mục "AWS Service Responsibilities" bên dưới.

## End-to-End Workflow

Số thứ tự khớp với sơ đồ kiến trúc (`architecture.xml`, toàn bộ hệ thống gồm cả phần mở rộng).

Luồng hỏi đáp:

1. Người dùng mở giao diện chat qua CloudFront bằng HTTPS. AWS WAF kiểm tra mọi request trước; CloudFront đọc file tĩnh từ bucket giao diện private qua OAC.
2. Người dùng đăng nhập ở trang managed login của Cognito (Authorization Code + PKCE); token có nhóm `nhan-vien` hoặc `quan-ly`.
3. Trình duyệt gửi `POST /ask` với `{"question": "..."}` kèm access token tới CloudFront (cùng domain với giao diện). CloudFront chuyển request tới HTTP API và gắn header bí mật.
4. JWT authorizer của API Gateway xác thực token; request không có token hợp lệ bị trả 401. API Gateway cũng áp throttling.
5. API Gateway gọi Lambda; Lambda từ chối request thiếu header bí mật (403) và kiểm tra câu hỏi.
6. Lambda tăng bộ đếm trong ngày của người hỏi trong DynamoDB (`rag-usage`); hỏi quá 50 câu trong ngày bị trả 429.
7. Lambda gọi `RetrieveAndGenerate` của Knowledge Base với bộ lọc `access_level` theo nhóm của người hỏi và Guardrail.
8. Knowledge Base tạo embedding cho câu hỏi bằng Cohere Embed Multilingual v3 và tìm 10 đoạn gần nghĩa nhất trong S3 Vectors, chỉ trong các đoạn người hỏi được xem.
9. Amazon Nova Lite sinh câu trả lời kèm trích dẫn; Guardrails chặn tấn công prompt trong câu hỏi và che số CCCD, số điện thoại trong câu trả lời.
10. Phản hồi 👍/👎 đi qua `POST /feedback` theo đường 3–5, Lambda lưu vào DynamoDB (`rag-feedback`).

Lambda trả `{"answer": "...", "sources": [{"file": "...", "excerpt": "...", "effectiveDate": "..."}], "requestId": "..."}`; giao diện hiển thị câu trả lời, danh sách nguồn mở rộng được kèm ngày hiệu lực và thời gian trả lời. Câu hỏi ngoài tài liệu nhận một câu trả lời "không tìm thấy" cố định.

Quản lý tài liệu trên web: (D) người thuộc nhóm `quan-ly-tai-lieu` gọi `/docs` theo đường 3–5; Lambda kiểm tra nhóm trong token, rồi liệt kê, đổi nhãn, xoá tài liệu, hoặc ghi nhãn trước rồi cấp URL upload ký trước; (E) trình duyệt gửi file thẳng lên bucket tài liệu bằng URL đó (tối đa 10 MB, hạn 5 phút). Mọi thay đổi ở D–E chạy tiếp luồng A–C.

Cập nhật tài liệu: (A) tải lên hoặc xóa tài liệu (kèm file `.metadata.json`) làm S3 gửi sự kiện tới Lambda `rag-kb-sync`; (B) hàm này chạy Sync (`StartIngestionJob`) và gộp các sự kiện đến gần nhau; (C) Knowledge Base cắt đoạn, tạo embedding và ghi vector vào S3 Vectors. Ngay câu hỏi tiếp theo đã dùng được nội dung mới.

Giám sát: metric của Lambda, API Gateway và log JSON của Lambda được gửi lên CloudWatch. Lỗi Bedrock đã được xử lý trả 502 và được alarm 5xx của API phát hiện; lỗi không xử lý được (thiếu cấu hình, timeout) được alarm lỗi Lambda phát hiện. Alarm gửi tới SNS topic, SNS gửi email cho quản trị viên.

Bản cơ bản (mục 5.4–5.8 của Workshop) không có WAF, Cognito, DynamoDB, Guardrails và bộ lọc `access_level`: trình duyệt gọi thẳng HTTP API, quản trị viên tự bấm Sync thay cho bước A–B.

## AWS Service Responsibilities

- **Amazon S3 (bucket tài liệu)**: lưu tài liệu gốc; private, bật Versioning, mã hóa SSE-S3.
- **Amazon Bedrock Knowledge Bases**: RAG được AWS quản lý: cắt đoạn (chunking mặc định, khoảng 300 token), tạo embedding, truy xuất và sinh câu trả lời kèm trích dẫn qua API `RetrieveAndGenerate`.
- **Amazon S3 Vectors**: nơi lưu vector. Chọn thay Amazon OpenSearch Serverless (tính phí theo số OCU được cấp mỗi giờ) vì S3 Vectors không cần cấp năng lực trước, chỉ tính theo dung lượng và số truy vấn.
- **Model trên Amazon Bedrock**: Cohere Embed Multilingual v3 (vector 1024 chiều, hỗ trợ tiếng Việt) và Amazon Nova Lite (model sinh cỡ nhỏ, rẻ, chạy ngay tại Sydney).
- **AWS Lambda (`rag-query-handler`, Python 3.13, arm64, 512 MB, timeout 25 giây)**: kiểm tra câu hỏi (không rỗng, tối đa 500 ký tự), gọi `RetrieveAndGenerate` với prompt tiếng Việt chỉ cho phép dùng các đoạn tài liệu tìm được, giới hạn câu trả lời 400 token với temperature 0,2, gộp trích dẫn thành danh sách nguồn, trả mã lỗi rõ ràng (400, 429, 502, 504) và ghi một dòng log JSON cho mỗi request.
- **Amazon API Gateway (HTTP API `rag-api`, route `POST /ask`)**: đưa Lambda ra ngoài, CORS chỉ cho domain CloudFront, throttling 5 request/giây (burst 10).
- **Amazon CloudFront + Amazon S3 (bucket giao diện)**: phân phối giao diện chat tĩnh (HTML, CSS, JavaScript) qua HTTPS; bucket vẫn private nhờ Origin Access Control (OAC).
- **Amazon CloudWatch + Amazon SNS**: log lưu 14 ngày, câu truy vấn Logs Insights, dashboard và 3 alarm (lỗi Lambda, thời gian chạy Lambda, lỗi 5xx của API) gửi email qua SNS. AWS Budgets cảnh báo chi phí.
- **AWS IAM**: role quyền tối thiểu. Role của Lambda chỉ được truy xuất đúng một Knowledge Base và chỉ gọi Nova Lite (`bedrock:RetrieveAndGenerate` bắt buộc dùng `Resource: "*"`); service role của Knowledge Base do Bedrock tạo, giới hạn trong bucket tài liệu và vector store. Không có access key trong code.
- **Phần mở rộng bảo mật và vận hành (đã triển khai, mục 5.9 của Workshop)**:
  - **Amazon Cognito** (user pool `rag-users`, nhóm `nhan-vien`, `quan-ly` và `quan-ly-tai-lieu`): đăng nhập bằng managed login theo luồng Authorization Code + PKCE; chỉ quản trị viên tạo tài khoản.
  - **JWT authorizer** trên `POST /ask` và `POST /feedback`: request không có token hợp lệ bị trả 401 ngay tại API Gateway, Lambda không chạy.
  - **Phân quyền tài liệu**: mỗi tài liệu có file `.metadata.json` với `access_level`, `effective_date`, `owner`; Lambda lọc kết quả truy xuất theo nhóm Cognito của người hỏi (nhân viên chỉ thấy `all`, quản lý thấy thêm `manager`); tài liệu thiếu nhãn bị loại.
  - **Amazon DynamoDB**: bảng `rag-usage` giới hạn 50 câu hỏi mỗi người mỗi ngày bằng một lệnh cập nhật có điều kiện; bảng `rag-feedback` lưu phản hồi 👍/👎 (không lưu tên hay email); cả hai tự xóa bản ghi cũ bằng TTL.
  - **Amazon Bedrock Guardrails** (`rag-guardrail`, dùng phiên bản đã publish): chặn tấn công prompt trong câu hỏi, che số CCCD và số điện thoại bằng regex; kiểm tra bám nguồn có sẵn nhưng tắt mặc định (xem giới hạn). Prompt coi tài liệu chỉ là dữ liệu tham khảo, không làm theo lệnh cài trong tài liệu.
  - **AWS WAF** (`rag-web-acl`, gắn vào CloudFront): tối đa 200 request mỗi 5 phút cho mỗi IP và danh sách IP có tiếng xấu do AWS cập nhật. API đi qua CloudFront cùng domain với giao diện; CloudFront gắn header bí mật, Lambda từ chối request gọi thẳng API.
  - **Lambda `rag-kb-sync`**: sự kiện S3 khi thêm hoặc xóa tài liệu tự chạy Sync, gộp các sự kiện gần nhau.
  - **Parser nâng cao bằng Amazon Nova Lite** cho file PDF: đọc được PDF scan không có lớp chữ.
  - **Vai trò Quản lý tài liệu** (nhóm `quan-ly-tai-lieu`, thêm ngày 19/12/2026): người giữ tài liệu upload, đổi người được xem và xoá tài liệu ngay trên trang web, không cần tài khoản AWS. Lambda kiểm tra quyền theo nhóm trong token, ghi file nhãn trước rồi mới cấp URL upload ký trước (tối đa 10 MB, hạn 5 phút, file đi thẳng lên S3), làm sạch tên file, ghi log từng thao tác; có thêm mức xem `doc_admin` cho tài liệu riêng của nhóm này.

## Additional (Optional)

- **Kiểm thử**: 35 ca kiểm thử đơn vị dùng botocore Stubber, không cần tài khoản AWS (10 ca cho bản cơ bản, 13 ca cho phần mở rộng của Lambda, 3 ca cho `rag-kb-sync`, 9 ca cho vai trò Quản lý tài liệu) và 17 ca kiểm thử đầu cuối: 11 câu trong phạm vi (có 2 câu cần suy luận đơn giản), 2 câu ngoài tài liệu, đầu vào lỗi, 30 request dồn dập để kiểm tra throttling và một ca cập nhật kiến thức (tải tài liệu mới, Sync, hỏi về nội dung mới). Kết quả ngày 29/11/2026: 11/11 câu trong phạm vi trả lời đúng kèm nguồn đúng (lần chạy đầu 9/11, đã sửa prompt và viết lại một đoạn tài liệu); 2/2 câu ngoài tài liệu không bịa; độ trễ trung bình 0,94 giây, chậm nhất 1,16 giây; gửi dồn 30 request: 10 thành công, 2 bị API Gateway trả 429, 18 trả 503 do tài khoản mới chỉ cho 10 Lambda chạy đồng thời, không có lỗi 500; ca cập nhật kiến thức trả lời đúng ngay sau khi Sync. Phần mở rộng (30/11/2026): chưa đăng nhập bị 401; gọi thẳng API Gateway với token hợp lệ bị 403 vì thiếu header bí mật (chạy 02/12); nhân viên hỏi tài liệu của quản lý nhận câu "không tìm thấy", quản lý nhận đúng câu trả lời kèm nguồn và ngày hiệu lực; câu tấn công prompt bằng tiếng Anh bị Guardrails chặn, bằng tiếng Việt thì quy tắc trong prompt vẫn giữ được; lệnh cài trong tài liệu không được làm theo; số CCCD và số điện thoại bị che; câu hỏi về PDF scan trả lời đúng; hỏi quá 50 câu trong ngày bị 429; tải tài liệu lên tự chạy Sync; gửi dồn khoảng 400 request từ một IP thì 266 request thành công, 133 request sau đó bị WAF chặn (403). Tài liệu bổ sung (02/12/2026): thêm 6 tài liệu (Word, Excel, PDF có lớp chữ, một tài liệu tiếng Anh, một tài liệu chỉ dành cho quản lý); bài kiểm thử gọi thẳng Lambda (không cần đăng nhập) phát hiện ca làm thêm giờ bị sai vì đoạn đúng tụt xuống hạng 6, nên tăng số đoạn lấy về từ 5 lên 7; sau đó 28/28 ca khớp, kể cả câu hỏi tiếng Việt được trả lời từ tài liệu tiếng Anh với đúng nguồn. Chiều 02/12, hỏi lại các câu chung bằng vai trò quản lý thì câu về làm thêm giờ bị "không tìm thấy" (quản lý được xem thêm tài liệu lương thưởng nên đoạn đúng tụt xuống hạng 8), nên tăng lên 10 đoạn; chạy lại hai lần đều 28/28 ca với nhân viên và 14/14 ca với quản lý. Cũng phát hiện đoạn trích nguồn hiện trên giao diện không đi qua Guardrails, nên Lambda tự che số CCCD và số điện thoại trong đoạn trích bằng cùng biểu thức chính quy. Vai trò Quản lý tài liệu (19/12/2026): nhân viên và quản lý gọi `/docs` bị 403; upload một tài liệu thử thì Sync tự chạy và hỏi được sau khoảng 1 phút; upload trùng tên bị 409; đổi nhãn sang "Chỉ quản lý" thì chỉ quản lý còn hỏi được; xoá thì Sync xoá vector và không ai hỏi được nữa; tài liệu nhãn `doc_admin` chỉ nhóm này hỏi được (7/7 ca đạt). Khi thử cũng phát hiện nút xoá dịch khỏi chỗ con trỏ lúc chờ xác nhận, đã sửa bằng chữ xác nhận ngắn và độ rộng nút cố định.
- **Well-Architected**: Security (bucket private, OAC, HTTPS, IAM quyền tối thiểu, CORS, kiểm tra đầu vào, mã hóa khi lưu trữ; phần mở rộng thêm đăng nhập Cognito, JWT authorizer, phân quyền tài liệu ngay ở bước truy xuất, Guardrails, WAF và header bí mật giữa CloudFront và API); Reliability (dịch vụ managed nhiều AZ, SDK tự thử lại, Versioning, alarm đã thử bằng lỗi thật); Performance Efficiency (serverless tự co giãn, CloudFront cache, giới hạn số đoạn truy xuất và độ dài câu trả lời); Cost Optimization (S3 Vectors, Nova Lite, HTTP API, arm64, log retention, Budgets); Operational Excellence (log có cấu trúc, dashboard, alarm, hướng dẫn dọn dẹp).
- **Giới hạn đã biết**: tier Classic của Guardrails chưa hỗ trợ tiếng Việt cho bộ lọc tấn công prompt và kiểm tra bám nguồn. Câu tấn công bằng tiếng Việt chỉ được chặn bởi quy tắc trong prompt; kiểm tra bám nguồn tắt mặc định vì chặn nhầm câu trả lời đúng (10/11 câu đúng khi bật, 11/11 khi tắt). Tier Standard hỗ trợ tiếng Việt nhưng cần cross-Region inference, tài khoản Free plan chưa dùng được. Tài khoản mới chỉ cho 10 Lambda chạy đồng thời, cần tăng quota khi dùng thật.
- **Hướng phát triển**: lưu lịch sử hội thoại bằng Amazon DynamoDB, chuyển Guardrails sang tier Standard, liên kết Cognito với hệ thống đăng nhập sẵn có của công ty (SAML hoặc OIDC), tăng quota Lambda chạy đồng thời.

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

Model sinh câu trả lời chiếm khoảng 76% tổng chi phí. Khi không có ai dùng, chỉ còn phí lưu trữ và alarm (dưới 1 USD/tháng). Giải pháp tối ưu: S3 Vectors thay OpenSearch Serverless (tính phí theo số OCU được cấp mỗi giờ), model sinh cỡ nhỏ, giới hạn token mỗi request, HTTP API thay REST API, Lambda arm64, log lưu 14 ngày, throttling và AWS Budgets.

Phần mở rộng (chi tiết ở mục 5.10 của Workshop): Cognito 0 (dưới 10.000 MAU miễn phí), DynamoDB 0,02, Guardrails lọc tấn công prompt 3,30, regex che dữ liệu cá nhân 0 (miễn phí), AWS WAF 7,03, Lambda tự Sync và parser Nova Lite gần như 0. Cộng thêm 10,35 USD/tháng, tổng **16,55 USD/tháng (198,60/năm)**. Nếu bật kiểm tra bám nguồn của Guardrails: thêm 17,60 USD/tháng, tổng 34,15 USD/tháng. Đo trên CloudWatch ngày 02/12, mỗi câu hỏi dùng khoảng 4.580 token đầu vào khi lấy 10 đoạn và khoảng 45 token đầu ra (ước tính giả định 2.000 và 300); tính lại theo số đo này, Nova Lite khoảng 7,0 USD/tháng thay vì 4,72, tổng bản cơ bản khoảng 8,5 USD/tháng và kèm phần mở rộng khoảng 18,85 USD/tháng. Chi phí thực tế khi làm workshop (Cost Explorer, 01/11 đến 13/12/2026, chưa trừ credit): 3,09 USD, trong đó AWS WAF 2,93 USD và Bedrock 0,15 USD; credit của gói Free đã trừ hết nên số tiền phải trả là 0 USD.
