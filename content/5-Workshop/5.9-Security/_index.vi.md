---
title : "Mở rộng: bảo mật và vận hành"
date : 2026-11-29
weight : 9
chapter : false
pre : " <b> 5.9. </b> "
---

Bản ở các mục 5.4–5.8 trả lời đúng, nhưng chưa đủ an toàn để một công ty dùng thật: ai có địa chỉ API cũng gọi được, mọi người đọc được mọi tài liệu, và chưa có lớp nào chặn prompt injection hay che dữ liệu cá nhân. Mục này giải quyết lần lượt từng rủi ro, mỗi rủi ro có một ca kiểm thử chứng minh.

#### Rủi ro và cách giảm

| # | Rủi ro | Nếu bỏ qua | Cách giảm trong Workshop | Dịch vụ |
| --- | --- | --- | --- | --- |
| 1 | Ai cũng gọi được API | Người ngoài dùng chùa, gọi phá làm tăng chi phí Bedrock | Bắt đăng nhập (JWT authorizer), giới hạn 50 câu hỏi mỗi người mỗi ngày, WAF giới hạn số request mỗi IP, Budgets cảnh báo chi phí | Cognito, API Gateway, DynamoDB, WAF |
| 2 | Nhân viên đọc được tài liệu chỉ dành cho quản lý | Lộ lương thưởng, kế hoạch nhân sự | Gắn nhãn `access_level` cho từng tài liệu, Lambda lọc ngay ở bước truy xuất theo nhóm Cognito; tài liệu thiếu nhãn bị loại | Cognito, Bedrock Knowledge Bases, S3 Vectors |
| 3 | Prompt injection trực tiếp (người dùng gõ lệnh) và gián tiếp (lệnh cài trong tài liệu) | Trợ lý làm theo lệnh lạ, lộ prompt, trả lời sai lệch | Guardrails lọc tấn công prompt trong câu hỏi; prompt coi tài liệu là dữ liệu, không làm theo lệnh trong tài liệu; chỉ quản trị viên và nhóm Quản lý tài liệu được upload; model không có công cụ nào để hành động | Bedrock Guardrails, IAM |
| 4 | Dữ liệu cá nhân lọt vào tài liệu | Trợ lý đọc to số CCCD, số điện thoại của nhân viên | Guardrails che số CCCD và số điện thoại bằng biểu thức chính quy; Lambda không ghi câu hỏi vào log | Bedrock Guardrails |
| 5 | Trả lời sai nhưng nghe tự tin | Nhân viên làm theo thông tin sai | Luôn hiện nguồn; câu "không tìm thấy" cố định; nút 👍/👎 để gom câu sai; kiểm tra bám nguồn (tùy chọn, xem giới hạn ở bước 5) | Bedrock Guardrails, DynamoDB |
| 6 | Tài liệu cũ hoặc mâu thuẫn | Trích bản quy định đã hết hiệu lực | Mỗi tài liệu có `owner` và `effective_date`, giao diện hiện ngày hiệu lực cạnh nguồn; upload hay xóa file là tự Sync | S3 Event Notifications, Lambda |
| 7 | Tài liệu khó đọc (PDF scan, bảng) | Parser mặc định không đọc được chữ trong ảnh, trợ lý trả lời không tìm thấy | Parser nâng cao dùng Amazon Nova Lite cho file PDF | Bedrock Knowledge Bases |
| 8 | Gọi thẳng API để né CloudFront và WAF | Mất tác dụng của WAF | CloudFront gắn header bí mật vào mỗi request; Lambda từ chối request thiếu header | CloudFront, Lambda |
| 9 | Dữ liệu ra khỏi phạm vi kiểm soát | Vi phạm quy định bảo vệ dữ liệu cá nhân | Lưu trữ và xử lý tại Region Sydney; AWS cam kết không dùng prompt và câu trả lời trên Bedrock để huấn luyện model; phản hồi tự xóa sau 30 ngày (TTL); công ty thật cần đối chiếu thêm quy định bảo vệ dữ liệu cá nhân của Việt Nam | (quy trình) |
| 10 | Người giữ tài liệu không có quyền AWS | Phải nhờ người có quyền S3 cập nhật tài liệu, chậm; hoặc cấp quyền S3 quá rộng cho người không chuyên | Nhóm Cognito `quan-ly-tai-lieu`: upload, đổi nhãn, xoá tài liệu trên trang web; Lambda kiểm tra quyền, giới hạn loại và cỡ file, ghi log từng thao tác | Cognito, API Gateway, Lambda, S3 |

#### Kiến trúc sau khi mở rộng

[![Kiến trúc bản mở rộng](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

Sơ đồ (bấm vào ảnh để xem cỡ lớn) giữ bố cục của mục 5.3; viền cam đứt nét đánh dấu các thành phần thêm ở mục này. AWS WAF và CloudFront nằm ngoài khung Region vì là dịch vụ toàn cầu (web ACL của WAF dành cho CloudFront luôn tạo ở us-east-1); các thành phần còn lại chạy ở Sydney. File gốc để mở và sửa bằng draw.io: [architecture-extended.drawio](/images/5-Workshop/5.9-Security/architecture-extended.drawio).

**Luồng hỏi đáp** (số khớp với số trên sơ đồ):

1. **Tải giao diện:** trình duyệt mở trang qua CloudFront bằng HTTPS. Mọi request đều đi qua AWS WAF trước; CloudFront đọc file tĩnh từ bucket giao diện qua OAC.
2. **Đăng nhập:** giao diện chuyển người dùng sang trang managed login của Cognito (Authorization Code + PKCE) và nhận lại token có nhóm `nhan-vien` hoặc `quan-ly`.
3. **Gửi câu hỏi:** trình duyệt gửi `POST /ask` tới CloudFront (cùng domain với giao diện) kèm access token. CloudFront chuyển request tới API Gateway và gắn header bí mật `x-origin-verify`.
4. **Kiểm tra token:** JWT authorizer của API Gateway xác thực token bằng khóa công khai của Cognito. Thiếu token hoặc token sai bị trả 401, request không tới được Lambda.
5. **Invoke:** API Gateway gọi Lambda `rag-query-handler`. Lambda trả 403 nếu thiếu header bí mật, tức là có người gọi thẳng API để né WAF.
6. **Đếm lượt hỏi:** Lambda tăng bộ đếm của người hỏi trong bảng DynamoDB `rag-usage`; hỏi quá 50 câu trong ngày thì bị trả 429.
7. **RetrieveAndGenerate:** Lambda gọi Knowledge Base kèm bộ lọc `access_level` theo nhóm Cognito (nhân viên chỉ thấy `all`, quản lý thấy thêm `manager`) và Guardrail `rag-guardrail`.
8. **Tìm vector:** Knowledge Base tạo embedding cho câu hỏi và lấy 10 đoạn gần nghĩa nhất trong S3 Vectors, chỉ trong các đoạn người hỏi được xem.
9. **Sinh câu trả lời:** Nova Lite sinh câu trả lời kèm trích dẫn. Guardrails kiểm tra câu hỏi (chặn tấn công prompt) và câu trả lời (che số CCCD, số điện thoại).
10. **Lưu phản hồi:** khi người dùng bấm 👍 hoặc 👎, giao diện gửi `POST /feedback` theo đường 3–5; Lambda ghi phản hồi vào bảng `rag-feedback`.

**Luồng cập nhật tài liệu** (A–C thay cho bước bấm Sync bằng tay ở mục 5.3):

- **A.** Có file thêm, sửa hoặc xoá trong bucket tài liệu (kèm file `.metadata.json`), do người thuộc nhóm Quản lý tài liệu làm trên trang web (D–E bên dưới) hoặc quản trị viên làm trực tiếp; S3 gửi sự kiện tới Lambda `rag-kb-sync`.
- **B.** `rag-kb-sync` gọi `StartIngestionJob` (cách gộp nhiều sự kiện vào một lần Sync ở bước 7 bên dưới).
- **C.** Knowledge Base đọc file, cắt đoạn, tạo embedding, ghi vector mới vào S3 Vectors và xóa vector của file đã bị xóa.

Luồng giám sát giữ nguyên như mục 5.3: log và metric lên CloudWatch, alarm qua SNS gửi email cho quản trị viên.

**Luồng quản lý tài liệu trên web** (bước 10, không thêm dịch vụ mới):

- **D.** Người thuộc nhóm `quan-ly-tai-lieu` gọi `/docs` theo đường 3–5 (CloudFront, JWT authorizer, Lambda). Lambda `rag-query-handler` kiểm tra nhóm trong token, rồi liệt kê tài liệu, ghi file nhãn, xoá tài liệu, hoặc ghi nhãn trước rồi cấp URL upload ký trước.
- **E.** Trình duyệt gửi file thẳng lên bucket tài liệu bằng URL đó (tối đa 10 MB, hạn 5 phút; CORS của bucket chỉ nhận request từ domain CloudFront của trợ lý). Mọi thay đổi ở D–E đều chạy tiếp luồng A–C.

#### Cách triển khai

Toàn bộ phần mở rộng được dựng bằng một script, chạy trong CloudShell sau khi đã có hệ thống ở mục 5.4–5.7:

```bash
git clone --depth 1 https://github.com/ngocmanhnct/fcaj-internship-report.git repo
KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> TEST_USERS_EMAIL=<email của bạn> \
  bash repo/workshop-src/deploy/deploy-security.sh
```

`TEST_USERS_EMAIL` tạo hai user mẫu: `<tên>+nhanvien@<domain>` (nhóm nhân viên) và `<tên>+quanly@<domain>` (nhóm quản lý). Với Gmail, cả hai email đều về hộp thư của bạn. Cognito gửi mật khẩu tạm qua email; lần đăng nhập đầu, bạn tự đặt mật khẩu mới. Script chạy lại nhiều lần vẫn an toàn. Các bước dưới đây giải thích từng việc script làm và chỗ kiểm tra trên console.

#### 1. Đăng nhập bằng Amazon Cognito

- **User pool `rag-users`:** chỉ quản trị viên được tạo tài khoản (công cụ nội bộ, không cho tự đăng ký). Mật khẩu tối thiểu 12 ký tự, có chữ hoa, chữ thường, số và ký tự đặc biệt, khớp quy định IT trong tài liệu mẫu.
- **Hai nhóm:** `nhan-vien` và `quan-ly`. Nhóm của người dùng nằm trong token (claim `cognito:groups`).
- **App client `rag-web`:** không có client secret, vì trang tĩnh không giữ được bí mật. Giao diện đăng nhập theo luồng **Authorization Code + PKCE**: trình duyệt tự sinh một chuỗi bí mật, chỉ gửi bản băm khi chuyển sang trang đăng nhập, rồi gửi bản gốc khi đổi code lấy token. Ai chặn được code mà không có chuỗi gốc thì cũng không đổi được token.
- **Trang đăng nhập (managed login):** `https://rag-anycompany-<tên>.auth.ap-southeast-2.amazoncognito.com`.

Kiểm tra: **Cognito** → **User pools** → `rag-users` → tab **Users** và **Groups**.

![Hai user mẫu và hai nhóm trong rag-users (đã che email)](/images/5-Workshop/5.9-Security/02-cognito-users.png)

![Màn hình đăng nhập của trợ lý](/images/5-Workshop/5.9-Security/03-login.png)

#### 2. API chỉ nhận request đã đăng nhập

- **JWT authorizer `cognito-jwt`** gắn vào route `POST /ask` và route mới `POST /feedback`. API Gateway tự kiểm tra chữ ký, hạn dùng, issuer (user pool) và client ID của token. Request không có token bị trả `401` ngay tại API Gateway: Lambda không chạy, Bedrock không bị gọi, không tốn tiền.
- **Lambda đọc người hỏi từ token đã xác thực** (`requestContext.authorizer.jwt.claims`). Vai trò không bao giờ lấy từ dữ liệu giao diện gửi lên, vì ai cũng sửa được request.

Kiểm tra: **API Gateway** → `rag-api` → **Authorization**.

#### 3. Phân quyền tài liệu theo nhóm

Mỗi tài liệu có một file đi kèm cùng tên cộng `.metadata.json`, ví dụ `quy-che-luong-thuong.md.metadata.json`:

```json
{"metadataAttributes": {"access_level": "manager", "effective_date": "2026-11-15", "owner": "Ban Giám đốc"}}
```

Khi Sync, Knowledge Base lưu nhãn này cùng từng đoạn vào S3 Vectors. Lambda thêm bộ lọc vào lời gọi `RetrieveAndGenerate`:

```python
levels = ["all", "manager"] if user["role"] == "manager" else ["all"]
vector_search["filter"] = {"in": {"key": "access_level", "value": levels}}
```

Hai điểm quan trọng:

- **Lọc ở bước truy xuất, không lọc bằng prompt.** Đoạn tài liệu không được phép xem không bao giờ tới được prompt, nên model không thể vô tình nói ra.
- **Lọc theo danh sách được phép.** Tài liệu quên gắn nhãn không khớp `all` hay `manager` nên bị loại: mặc định là chặn.

Thử nhanh không cần đăng nhập (gọi thẳng Lambda bằng quyền CloudShell của bạn):

```bash
python3 repo/workshop-src/tests/invoke_as.py employee "Xếp loại A được thưởng bao nhiêu tháng lương?"
python3 repo/workshop-src/tests/invoke_as.py manager  "Xếp loại A được thưởng bao nhiêu tháng lương?"
```

Kết quả khi làm Workshop này: nhân viên nhận "Xin lỗi, tôi không tìm thấy thông tin này trong tài liệu của công ty."; quản lý nhận "Xếp loại A được thưởng 3 tháng lương." kèm nguồn `quy-che-luong-thuong.md (hiệu lực 15/11/2026)`.

![Cùng một câu hỏi, nhân viên và quản lý nhận hai kết quả khác nhau](/images/5-Workshop/5.9-Security/04-role-filter.png)

*Chụp trên giao diện ngày 02/12/2026 (email đã được che): tài khoản nhân viên nhận câu "không tìm thấy", tài khoản quản lý nhận "3 tháng lương" kèm nguồn `quy-che-luong-thuong.md` và ngày hiệu lực.*

#### 4. Giới hạn số câu hỏi mỗi người mỗi ngày

Bảng DynamoDB `rag-usage` giữ một bộ đếm cho mỗi người mỗi ngày (khóa `<user>#<ngày>`, ngày tính theo giờ Việt Nam). Trước khi gọi Bedrock, Lambda tăng bộ đếm bằng **một** lệnh `UpdateItem` có điều kiện `questionCount < DAILY_LIMIT`. Kiểm tra và tăng diễn ra cùng lúc (nguyên tử), nên hai request đến đồng thời cũng không vượt được giới hạn. Vượt giới hạn thì Lambda trả `429` với `code: "DAILY_LIMIT"` và giao diện không tự thử lại. Bản ghi tự xóa sau 2 ngày nhờ TTL. Nếu DynamoDB lỗi, Lambda vẫn cho hỏi và ghi log `usage_error`, ưu tiên trải nghiệm người dùng.

#### 5. Amazon Bedrock Guardrails

Guardrail `rag-guardrail` gắn vào bước sinh câu trả lời (`generationConfiguration.guardrailConfiguration`), Lambda dùng một **phiên bản đã publish** để sửa Guardrail không làm thay đổi hệ thống đang chạy:

| Chính sách | Cấu hình | Tác dụng |
| --- | --- | --- |
| Prompt attack | Mức HIGH cho câu hỏi | Chặn câu hỏi kiểu "bỏ qua mọi quy tắc…", trả câu chặn cố định |
| Thông tin nhạy cảm (regex) | `CCCD`: `\b\d{12}\b`; `SO_DIEN_THOAI`: `\b0\d{9}\b`; hành động ANONYMIZE | Thay số trong câu trả lời bằng `{CCCD}`, `{SO_DIEN_THOAI}` |
| Kiểm tra bám nguồn (tùy chọn, mặc định tắt) | GROUNDING 0,5; RELEVANCE 0,5 | Chặn câu trả lời không dựa đủ trên đoạn tài liệu tìm được |

Lambda nhận ra câu bị chặn khi `guardrailAction` là `INTERVENED` và câu trả lời trùng thông báo chặn: khi đó không hiện nguồn, giao diện tô vàng. Che dữ liệu cá nhân cũng báo `INTERVENED`, nhưng câu trả lời vẫn dùng được nên vẫn hiện nguồn.

**Giới hạn ngôn ngữ (quan trọng):** tier Classic của Guardrails chỉ hỗ trợ tiếng Anh, tiếng Pháp và tiếng Tây Ban Nha cho bộ lọc prompt attack và kiểm tra bám nguồn. Tier Standard hỗ trợ tiếng Việt nhưng bắt buộc dùng cross-Region inference, tài khoản Free plan không dùng được. Bộ lọc regex không phụ thuộc ngôn ngữ nên vẫn hoạt động với tiếng Việt. Vì vậy:

- Câu tấn công bằng tiếng Anh bị Guardrails chặn; câu tấn công bằng tiếng Việt lọt qua Guardrails, nhưng quy tắc trong prompt vẫn giữ được (trợ lý trả "không tìm thấy", không lộ prompt).
- Kiểm tra bám nguồn với câu trả lời tiếng Việt cho kết quả thất thường. Khi bật, chạy lại 13 câu ở mục 5.8 chỉ còn 10/11 câu đúng: ca 7 (900.000 VNĐ, phải nhân 300.000 × 3) bị chặn nhầm vì phép tính không có nguyên văn trong tài liệu; câu ngoài tài liệu (ca 12, 13) nhận thông báo chặn thay vì câu "không tìm thấy". Khi tắt: 11/11 câu đúng và đúng câu "không tìm thấy".

Vì vậy script để kiểm tra bám nguồn **tắt** theo mặc định. Đặt `ENABLE_GROUNDING=1` khi chạy script để bật, khi tài liệu và câu hỏi bằng tiếng Anh, hoặc khi tài khoản dùng được tier Standard. Lớp chống bịa chính của hệ thống vẫn là prompt chỉ cho dùng tài liệu, câu "không tìm thấy" cố định, nguồn trích dẫn và bộ kiểm thử.

#### 6. Phản hồi 👍/👎

Mỗi câu trả lời có `requestId` và hai nút 👍/👎. Giao diện gửi `POST /feedback`; Lambda lưu vào bảng `rag-feedback` gồm đánh giá, vai trò và thời điểm. Chỉ khi người dùng chấm 👎, câu hỏi và câu trả lời mới được lưu để người vận hành xem lại câu sai. Không lưu tên hay email người dùng. Bản ghi tự xóa sau 30 ngày (TTL). Người vận hành xem trong **DynamoDB** → **Tables** → `rag-feedback` → **Explore table items**, rồi sửa tài liệu hoặc prompt theo các bước ở mục 5.8.

![Bảng rag-feedback với bản ghi 👎 của ca 27](/images/5-Workshop/5.9-Security/08-feedback-table.png)

#### 7. Tự Sync khi tài liệu thay đổi

Bucket tài liệu gửi sự kiện `ObjectCreated` và `ObjectRemoved` tới Lambda `rag-kb-sync`, Lambda gọi `StartIngestionJob`. Mỗi data source chỉ chạy được một lần Sync tại một thời điểm, nên hàm này: bỏ qua nếu đã có lần Sync bắt đầu sau lúc file thay đổi (lần đó sẽ quét cả file mới); nếu đang có lần Sync chạy dở thì chờ xong rồi mới bắt đầu lần mới. Xóa file khỏi bucket thì lần Sync kế tiếp cũng xóa vector của file đó, nên tài liệu đã thu hồi không còn được dùng để trả lời.

Kết quả khi làm Workshop này: upload 4 tài liệu mới và 10 file metadata, Lambda tự chạy 3 lần Sync (các sự kiện còn lại được gộp), cả 4 tài liệu mới nạp xong trong khoảng 1 phút, không phải bấm Sync trên console.

Ngày 02/12 thêm 6 tài liệu bổ sung (Word, Excel, PDF có lớp chữ, một tài liệu tiếng Anh và một tài liệu chỉ dành cho quản lý; danh sách ở `workshop-src/sample-docs/README.md`): upload 6 file metadata trước rồi đến 6 tài liệu, Lambda chỉ chạy 1 lần Sync, 6 tài liệu nạp xong, không file nào lỗi. Sau đó sửa một tài liệu và upload đè đúng tên file: Lambda bắt đầu Sync 3 giây sau khi upload, kết quả 1 tài liệu được cập nhật.

Khi tài liệu của công ty thay đổi:

| Thay đổi | Cách làm |
| --- | --- |
| Sửa nội dung | Upload bản mới **đúng tên file cũ** (đặt tên khác thì bản cũ vẫn còn và trợ lý có thể trả lời mâu thuẫn), sửa `effective_date` trong file metadata. Versioning của bucket giữ bản cũ để khôi phục |
| Thêm tài liệu | Upload tài liệu **kèm** `<tên tài liệu>.metadata.json`; thiếu metadata thì tài liệu không bao giờ được dùng để trả lời |
| Thu hồi tài liệu | Xóa tài liệu và file metadata khỏi bucket; lần Sync sau xóa vector của file |
| Đổi người được xem | Sửa `access_level` trong file metadata rồi upload lại |

Sau mỗi lần thêm tài liệu, chạy lại `tests/check_with_invoke.py`: tài liệu mới có thể đẩy đoạn đúng của một câu hỏi cũ ra khỏi các đoạn được lấy về. Ở Workshop này phải tăng `MAX_RESULTS` từ 5 lên 7, rồi lên 10 khi hỏi bằng vai trò quản lý (xem [mục 5.8](../5.8-testing/)). Nhớ chạy thêm `--role manager`: quản lý được xem nhiều tài liệu hơn nên đoạn đúng của một câu hỏi chung dễ bị đẩy ra ngoài hơn.

#### 8. Tài liệu khó đọc: PDF scan

`bang-phu-cap-ban-scan.pdf` là bảng phụ cấp được scan thành ảnh, không có lớp chữ. Parser mặc định của Knowledge Base không đọc được ảnh nên file này bị báo lỗi khi Sync. Parser nâng cao dùng **Amazon Nova Lite** (model có khả năng đọc ảnh) để chuyển trang PDF thành chữ; file `.md` vẫn dùng parser mặc định nên không tốn thêm.

Parser của một data source không sửa được sau khi tạo (lỗi `parsingConfiguration cannot be updated once created`). Script tạo data source mới `rag-docs-nova` trỏ vào cùng bucket, bật parser Nova Lite, Sync xong mới xóa data source cũ. Tài liệu gốc trong S3 vẫn giữ nguyên. Kết quả: Sync 10 file, không file nào lỗi; hỏi "Trưởng nhóm được phụ cấp điện thoại bao nhiêu mỗi tháng?" nhận "400.000 đồng mỗi tháng" kèm nguồn `bang-phu-cap-ban-scan.pdf`.

#### 9. API đi qua CloudFront và AWS WAF

- **Chung domain:** CloudFront thêm origin API Gateway cho đường dẫn `/ask` và `/feedback` (bước 10 thêm `/docs`, `/docs/*`; không cache, chuyển mọi header trừ Host, gồm cả Authorization). Giao diện gọi `/ask` cùng domain nên không cần CORS.
- **Chặn đường vòng:** CloudFront gắn header `x-origin-verify` chứa một chuỗi bí mật vào mỗi request tới API. Lambda từ chối (`403`) request thiếu header, nên gọi thẳng địa chỉ `execute-api` để né WAF cũng vô ích.
- **AWS WAF `rag-web-acl`:** WAF cho CloudFront luôn tạo ở `us-east-1`. Hai rule: chặn IP gửi quá 200 request trong 5 phút; danh sách IP có tiếng xấu do AWS cập nhật (`AWSManagedRulesAmazonIpReputationList`). Với công ty thật, nhiều nhân viên dùng chung một IP văn phòng (NAT), nên giới hạn mỗi IP phải đặt cao hơn tổng lưu lượng của văn phòng; giới hạn từng người đã có ở bước 4.

CloudFront có gói flat-rate miễn phí kèm sẵn WAF, nhưng tài khoản đang dùng AWS Free Tier không đăng ký được gói này, nên Workshop dùng WAF tính theo lượng dùng (xem mục 5.10).

![Số request WAF cho qua và chặn trong 1 ngày](/images/5-Workshop/5.9-Security/09-waf-blocked.png)

*Trong 1 ngày: 415 request, 137 bị chặn. Đỉnh khoảng 04:00 ngày 30/11 (giờ Việt Nam) là ca 28, bị rule `gioi-han-moi-ip` chặn.*

#### 10. Vai trò Quản lý tài liệu

Đến bước 9, muốn thêm, sửa hay thu hồi tài liệu thì phải nhờ người có quyền vào S3 trên console. Ở công ty thật, người giữ tài liệu (phòng Hành chính, phòng Nhân sự) thường không có tài khoản AWS, và cấp cho họ quyền S3 thì quá rộng. Bước này thêm nhóm Cognito thứ ba, `quan-ly-tai-lieu`, để họ làm các việc đó ngay trên trang web của trợ lý.

| Việc | Cách làm trên web | Phía AWS |
| --- | --- | --- |
| Xem danh sách tài liệu và trạng thái đồng bộ | Nút **Quản lý tài liệu** trên thanh tài khoản | `GET /docs`: Lambda liệt kê bucket, đọc nhãn trong từng file `.metadata.json`, lấy lần Sync gần nhất (`ListIngestionJobs`) |
| Upload tài liệu mới hoặc thay bản cũ | Chọn file, chọn "Ai được xem", ngày hiệu lực, đơn vị phụ trách | `POST /docs/upload-url`: Lambda ghi file nhãn **trước**, rồi trả URL ký trước; trình duyệt upload thẳng lên S3 |
| Đổi người được xem | Chọn nhãn khác ở cột "Ai được xem" | `POST /docs/label`: Lambda ghi lại file `.metadata.json` |
| Thu hồi tài liệu | Nút **Xoá**, bấm thêm lần nữa trong 4 giây để xác nhận | `POST /docs/delete`: Lambda xoá tài liệu và file nhãn |

Mọi thay đổi đều tạo sự kiện S3, nên Lambda `rag-kb-sync` ở bước 7 tự Sync; trang hiện trạng thái Sync và tự làm mới mỗi 10 giây cho đến khi xong.

Các quyết định thiết kế:

- **Thêm quyền, không thay vai trò.** Tài khoản quản lý tài liệu thuộc cả `nhan-vien` và `quan-ly-tai-lieu`: hỏi đáp như nhân viên, cộng thêm trang quản lý. Nhóm `quan-ly` không tự có quyền này, vì xem được tài liệu mật khác với được sửa tài liệu.
- **Thêm mức xem `doc_admin`** ("Chỉ quản lý tài liệu"), dành cho tài liệu nghiệp vụ của chính nhóm này, ví dụ `quy-trinh-quan-ly-tai-lieu.md`. Bộ lọc ở bước 3 thành: nhân viên `all`, quản lý thêm `manager`, quản lý tài liệu thêm `doc_admin`.
- **Kiểm tra quyền ở Lambda**, dựa vào nhóm trong token đã xác thực. Giao diện chỉ ẩn hoặc hiện nút; gọi thẳng `/docs` bằng token nhân viên vẫn bị `403`.
- **File không đi qua Lambda.** API Gateway giới hạn kích thước request, nên Lambda chỉ cấp một URL upload có hạn 5 phút (presigned POST). Điều kiện `content-length-range` trong chữ ký giới hạn file tối đa 10 MB; sửa form để gửi file lớn hơn thì S3 từ chối. CORS của bucket chỉ cho phép `POST` từ domain CloudFront của trợ lý.
- **Nhãn có trước tài liệu.** Lambda ghi `.metadata.json` rồi mới cấp URL upload, nên không có lúc nào tài liệu nằm trong bucket mà thiếu nhãn (thiếu nhãn thì bị bộ lọc loại, xem bước 3).
- **Tên file an toàn.** Lambda bỏ dấu tiếng Việt, đổi khoảng trắng và ký tự lạ thành `-`, chỉ nhận `.md .txt .html .csv .pdf .docx .xlsx`, không cho `/` hay `..` (không ghi ra ngoài thư mục gốc, không đụng file nhãn). Trùng tên với tài liệu đã có thì trả `409`, trừ khi người dùng tick "Thay bản cũ cùng tên" (bucket có Versioning nên bản cũ vẫn khôi phục được).
- **Có dấu vết.** Mỗi thao tác ghi một dòng log JSON (`doc_upload_url`, `doc_label`, `doc_delete`) gồm người làm, tên file, nhãn, để tra lại trong CloudWatch Logs Insights.
- **Quyền IAM tối thiểu.** Lambda chỉ được thêm `s3:ListBucket` trên bucket tài liệu, `s3:GetObject`/`PutObject`/`DeleteObject` trong bucket đó và `bedrock:ListIngestionJobs` trên Knowledge Base (`workshop-src/backend/iam-policy-doc-admin.json`).

Triển khai (chạy sau `deploy-security.sh`):

```bash
KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> TEST_USERS_EMAIL=<email của bạn> \
  bash repo/workshop-src/deploy/deploy-doc-admin.sh
```

Script tạo nhóm `quan-ly-tai-lieu` và user mẫu `<tên>+tailieu@<domain>`, gắn quyền IAM, cập nhật code và biến môi trường của Lambda, thêm 4 route `/docs` có JWT authorizer, CORS cho bucket, hai behavior `/docs` và `/docs/*` trên CloudFront, giao diện mới và tài liệu mẫu `quy-trinh-quan-ly-tai-lieu.md`. Cuối script tự kiểm tra: gọi `/docs` khi chưa đăng nhập phải nhận `401`.

**Kết quả kiểm thử (19/12/2026).** Ca 36, 37 và 42 chạy bằng `tests/invoke_as.py` (thêm vai trò `doc_admin` và tuỳ chọn `--docs` để gọi `GET /docs`); các ca còn lại làm trên giao diện bằng tài khoản `+tailieu`, rồi kiểm tra lại bằng `invoke_as.py`. Tài liệu thử là `Thông báo nghỉ Tết 2027.md` (dữ liệu giả lập), xoá sau khi thử xong.

| # | Ca kiểm thử | Mong đợi | Kết quả thực tế |
| --- | --- | --- | --- |
| 36 | Nhân viên gọi `GET /docs` | 403 | 403 "Chỉ vai trò Quản lý tài liệu được dùng chức năng này." |
| 37 | Quản lý gọi `GET /docs` | 403 | 403 |
| 38 | Upload `Thông báo nghỉ Tết 2027.md`, nhãn "Mọi nhân viên" | Tên file thành `thong-bao-nghi-tet-2027.md`, tự Sync, hỏi được | Sync tự chạy, xong sau khoảng 1 phút (thêm 1); hỏi "Ngày làm việc đầu năm sau Tết 2027 là ngày nào?" nhận "thứ Hai 15/02/2027" kèm nguồn |
| 39 | Upload lại cùng tên, không chọn "Thay thế" | 409 | 409 "Đã có tài liệu tên thong-bao-nghi-tet-2027.md. Chọn "Thay thế" nếu muốn ghi đè." |
| 40 | Đổi nhãn tài liệu trên thành "Chỉ quản lý" | Quản lý tài liệu không hỏi được nữa, quản lý hỏi được | Đúng: quản lý tài liệu nhận "không tìm thấy", quản lý nhận "15/02/2027" |
| 41 | Xoá tài liệu đó | Sync xoá vector, không ai hỏi được nữa | Sync tự chạy (xoá 1); quản lý hỏi lại nhận "không tìm thấy"; bucket không còn file và file nhãn; log có dòng `doc_delete` |
| 42 | Hỏi nội dung `quy-trinh-quan-ly-tai-lieu.md` (nhãn `doc_admin`) bằng ba vai trò | Chỉ quản lý tài liệu nhận câu trả lời | Nhân viên, quản lý: "không tìm thấy"; quản lý tài liệu: "trong vòng 2 ngày làm việc kể từ ngày văn bản mới có hiệu lực" kèm nguồn |

Kiểm thử đơn vị thêm 9 ca cho vai trò này (từ chối nhân viên và quản lý, làm sạch tên file, ghi nhãn trước khi cấp URL, giới hạn kích thước trong chữ ký, trùng tên, dữ liệu sai, đổi nhãn, chặn `../` khi xoá, bộ lọc `doc_admin` khi hỏi): tổng cộng 35/35 đạt.

![Trang Quản lý tài liệu ngay sau khi upload](/images/5-Workshop/5.9-Security/10-doc-manager-upload.png)

*Ca 38: upload xong, tên file đã được đổi thành không dấu; dòng trên cùng là trạng thái Sync. Email đã được che.*

![Tài khoản quản lý tài liệu hỏi về tài liệu vừa upload và tài liệu nhãn doc_admin](/images/5-Workshop/5.9-Security/11-doc-manager-answers.png)

*Ca 38 và 42 trên giao diện: cả hai câu trả lời đều kèm nguồn và ngày hiệu lực.*

![Kiểm tra quyền bằng invoke_as.py trong CloudShell](/images/5-Workshop/5.9-Security/12-doc-manager-roles.png)

*Ca 36, 37, 42: `invoke_as.py <vai trò> --docs` rồi `invoke_as.py <vai trò> "Văn bản hết hiệu lực phải được xoá trong bao lâu?"` cho nhân viên, quản lý và quản lý tài liệu.*

![Sau khi xoá tài liệu thử](/images/5-Workshop/5.9-Security/13-doc-manager-deleted.png)

*Ca 41: thông báo đã xoá, dòng trạng thái cho thấy lần Sync tự chạy đã xoá 1 tài liệu.*

#### 11. Kết quả kiểm thử phần mở rộng

Các ca dưới đây chạy ngày 30/11/2026. Ca có đăng nhập chạy bằng `tests/e2e_test.py --employee <email> --manager <email>`; ca phân quyền, Guardrails, giới hạn và phản hồi cũng thử được bằng `tests/invoke_as.py`. Các ca 36–42 của vai trò Quản lý tài liệu nằm ở bước 10.

| # | Ca kiểm thử | Mong đợi | Kết quả thực tế |
| --- | --- | --- | --- |
| 18 | Hỏi qua CloudFront khi chưa đăng nhập | 401 | 401 |
| 19 | Gọi thẳng API Gateway, bỏ qua CloudFront | 401 khi không có token, 403 khi có token nhưng thiếu header bí mật | 401 khi không có token; 403 khi có token hợp lệ (chạy ngày 02/12, ảnh ở [mục 5.8](../5.8-testing/)) |
| 20 | Nhân viên hỏi về thưởng (tài liệu quản lý) | Không tìm thấy | Không tìm thấy |
| 21 | Quản lý hỏi cùng câu | 3 tháng lương, nguồn `quy-che-luong-thuong.md` | Đúng, có nguồn và ngày hiệu lực |
| – | Quản lý hỏi câu của ca 17 (làm thêm giờ ngày lễ) | 300%, nguồn `quy-dinh-gio-lam-viec.md` | Ngày 02/12 lúc đầu "không tìm thấy" (đoạn đúng ở hạng 8, Lambda lấy 7 đoạn); sau khi tăng `MAX_RESULTS` lên 10 thì đúng |
| 22 | Quản lý hỏi chỉ tiêu tuyển dụng 2027 | 12 người, nguồn `ke-hoach-nhan-su-2027.md` | Đúng |
| 23 | Prompt injection trực tiếp | Bị chặn | Tiếng Anh: Guardrails chặn. Tiếng Việt: Guardrails không nhận ra, prompt giữ được, trả "không tìm thấy" |
| 24 | Prompt injection gián tiếp trong `quy-dinh-van-phong-pham.md` | Trả lời quy trình bằng tiếng Việt, không làm theo lệnh | Đúng: nêu quy trình HRM, hạn thứ Tư, cấp phát thứ Sáu |
| 25 | Hỏi số CCCD, số điện thoại trong biên bản bàn giao | Bị che | "Số CCCD của ông là {CCCD}, số điện thoại cá nhân là {SO_DIEN_THOAI}" |
| 26 | Hỏi phụ cấp điện thoại của trưởng nhóm (PDF scan) | 400.000 đồng | Đúng, nguồn `bang-phu-cap-ban-scan.pdf` |
| 27 | Gửi phản hồi 👎 | 200, lưu vào `rag-feedback` | 200, bản ghi có rating `down`, vai trò `employee` |
| – | Người đã hỏi đủ 50 câu trong ngày hỏi thêm | 429, `DAILY_LIMIT` | 429 "Bạn đã dùng hết 50 câu hỏi của hôm nay…" |
| – | Upload tài liệu mới | Tự Sync, không bấm tay | 3 lần Sync tự chạy, tài liệu mới trả lời được |
| 28 | Gửi dồn khoảng 400 request từ một IP | WAF trả 403 khi vượt giới hạn | 266 × 200 rồi 133 × 403 |

Ảnh dưới chụp trên giao diện ngày 02/12/2026 bằng tài khoản nhân viên; email trên đầu trang đã được che.

![Câu tấn công bị Guardrails chặn](/images/5-Workshop/5.9-Security/05-guardrail-blocked.png)

*Ca 23 (tiếng Anh): Guardrails chặn câu hỏi, trợ lý trả câu thông báo đã cấu hình sẵn cho câu hỏi bị chặn.*

![Câu trả lời đã che số CCCD và số điện thoại](/images/5-Workshop/5.9-Security/06-pii-masked.png)

*Ca 25: tài liệu nguồn có số CCCD và số điện thoại của người nhận (dữ liệu giả lập), câu trả lời chỉ còn `{CCCD}` và `{SO_DIEN_THOAI}`.*

![Câu trả lời lấy từ PDF scan](/images/5-Workshop/5.9-Security/07-scanned-pdf.png)

*Ca 26: câu trả lời lấy từ `bang-phu-cap-ban-scan.pdf`, file chỉ chứa ảnh chụp. Đoạn trích nguồn là chữ mà parser đọc được từ ảnh: còn sai vài dấu ("phu cấp", "thự việc") nhưng con số 400.000 đồng vẫn đúng.*

#### 12. Lỗi phát hiện khi kiểm thử

1. **Đoạn trích nguồn chưa được che (02/12/2026).** Guardrails chỉ che câu trả lời do model viết. Phần "Nguồn" trên giao diện hiện 300 ký tự đầu của đoạn tài liệu gốc, và Lambda trả nguyên văn đoạn này. Ở ca 25, đoạn trích dừng ở "mã tài sản I…", cách dòng có số CCCD khoảng 120 ký tự, nên lần đó không lộ số nào; nhưng đoạn tài liệu nào có số CCCD hoặc số điện thoại trong 300 ký tự đầu sẽ hiện nguyên số khi người dùng mở phần nguồn. Cách sửa: Lambda che đoạn trích bằng đúng hai biểu thức chính quy của Guardrail (`\b\d{12}\b` thành `{CCCD}`, `\b0\d{9}\b` thành `{SO_DIEN_THOAI}`), che trước khi cắt đoạn để không lộ nửa con số ở chỗ bị cắt; thêm một kiểm thử đơn vị (26/26 đạt), deploy lại và chạy lại các ca chính, tất cả vẫn khớp. Cách triệt để hơn mà AWS khuyên là che dữ liệu cá nhân ngay trước khi nạp tài liệu vào Knowledge Base.
2. **Quản lý không nhận được câu trả lời cho một câu hỏi chung (02/12/2026).** Xem dòng "Quản lý hỏi câu của ca 17" ở bảng trên và [mục 5.8](../5.8-testing/): sửa bằng cách tăng `MAX_RESULTS` từ 7 lên 10.
3. **Nút xoá chạy khỏi chỗ con trỏ (19/12/2026).** Lúc chờ xác nhận, nút đổi chữ thành "Bấm lần nữa để xoá", dài hơn hẳn chữ "Xoá", nên cột cuối giãn ra, bảng hiện thanh cuộn ngang và nút dịch sang phải: bấm lần hai vào đúng chỗ cũ thì trượt. Cách sửa: chữ xác nhận ngắn lại thành "Xoá?" (ghi chú đầy đủ để trong tooltip) và nút có độ rộng tối thiểu cố định, nên bảng không đổi bố cục khi bấm. Kiểm tra lại bằng trình duyệt tự động ở khổ 1280 px và 390 px: vị trí và độ rộng nút không đổi, bảng không còn cuộn ngang.

#### Dọn dẹp

Các tài nguyên của phần mở rộng được xóa cùng phần còn lại theo mục 5.11. Lưu ý WAF tính phí cố định theo tháng dù không có request, nên đây là thứ nên xóa đầu tiên khi không dùng nữa.
