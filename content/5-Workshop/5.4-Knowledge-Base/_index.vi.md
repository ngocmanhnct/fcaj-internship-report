---
title : "Bước 1: Tạo Knowledge Base"
date : 2026-11-28
weight : 4
chapter : false
pre : " <b> 5.4. </b> "
---

Bước này tạo "bộ nhớ" cho trợ lý: một S3 bucket chứa tài liệu và một Knowledge Base đọc bucket đó, cắt đoạn, tạo embedding rồi lưu vector vào Amazon S3 Vectors.

**Kết quả cần đạt:** hỏi thử trên console ra câu trả lời đúng, trích dẫn trỏ đúng file nguồn.

#### 1. Tạo bucket chứa tài liệu

1. Mở **Amazon S3** → **Create bucket**.
2. **Bucket type**: General purpose. **Bucket name**: `rag-docs-<tên>-<số>`.
3. **Block all public access**: giữ nguyên trạng thái bật.
4. **Bucket Versioning**: chọn **Enable**.
5. **Default encryption**: giữ mặc định **SSE-S3**.
6. Bấm **Create bucket**.

Vì sao: bucket private nên chỉ Knowledge Base đọc được qua IAM role, không ai truy cập trực tiếp từ Internet. Versioning giữ lại phiên bản cũ khi tài liệu bị ghi đè hoặc xóa nhầm. SSE-S3 mã hóa dữ liệu khi lưu trữ mà không tốn thêm phí.

![Bucket tài liệu bật Versioning và mã hóa SSE-S3](/images/5-Workshop/5.4-Knowledge-Base/01-bucket-properties.png)

#### 2. Tải tài liệu mẫu lên bucket

1. Mở bucket vừa tạo → **Upload** → **Add files**.
2. Chọn 4 file trong `workshop-src/sample-docs/`: `chinh-sach-nghi-phep.md`, `quy-dinh-cong-tac-phi.md`, `huong-dan-it.md`, `quy-trinh-nhan-viec-moi.md`.
3. Bấm **Upload**.

Chưa tải file trong thư mục `upload-later/`. File đó dùng để thử tính năng cập nhật kiến thức ở [phần kiểm thử](../5.8-testing/).

![Bucket tài liệu](/images/5-Workshop/5.4-Knowledge-Base/02-uploaded-docs.png)

*Ảnh chụp sau khi làm phần mở rộng (mục 5.9), nên ngoài 4 file `.md` của bước này còn có tài liệu của phần mở rộng và các file `.metadata.json`.*

#### 3. Tạo Knowledge Base

1. Mở **Amazon Bedrock** → **Knowledge Bases** → mở menu **Create Managed KB** → chọn **Unstructured Vector Store KB** (Knowledge Base dùng vector store cho tài liệu dạng văn bản).
2. Trang thông tin chung: **Knowledge Base name** đặt `rag-company-kb`; **IAM permissions** chọn **Create and use a new service role** (Bedrock tự tạo role được đọc bucket tài liệu và ghi vào vector store); **Data source** chọn **Amazon S3** → **Next**.
3. Trang data source: **S3 URI** bấm **Browse S3**, chọn bucket `rag-docs-<tên>-<số>`; giữ parser mặc định và **Default chunking** (mỗi đoạn khoảng 300 token) → **Next**.
4. Trang embedding và vector store: ở **Embeddings model** bấm **Select model**, chọn **Cohere** → **Embed Multilingual v3**, kiểu gọi **On-demand**.
5. **Vector store**: chọn **Quick create a new vector store** → **Amazon S3 Vectors** → **Next**.
6. Trang **Review**: kiểm tra lại cấu hình → **Create Knowledge Base**. Quá trình tạo mất vài phút.

Giao diện Bedrock thay đổi khá thường xuyên. Nếu tên nút trên console của bạn khác, cứ chọn: Knowledge Base dùng vector store, data source Amazon S3, embedding Cohere Embed Multilingual v3, vector store Amazon S3 Vectors.

Vì sao chọn S3 Vectors: Amazon OpenSearch Serverless tính phí theo số OCU (đơn vị năng lực tính toán) được cấp mỗi giờ, và mức OCU tối thiểu đặt cho collection vẫn được tính kể cả khi không ai hỏi. S3 Vectors không cần cấp năng lực trước, chỉ tính theo dung lượng lưu và số lần truy vấn. Với lượng tài liệu và lượt hỏi nhỏ, S3 Vectors rẻ hơn rất nhiều; đổi lại độ trễ truy vấn cao hơn một chút, vẫn chấp nhận được với ứng dụng chat.

Vì sao chọn Cohere Embed Multilingual v3: model hỗ trợ nhiều ngôn ngữ, trong đó có tiếng Việt, nên câu hỏi và tài liệu tiếng Việt được so khớp theo nghĩa chính xác hơn.

![Cấu hình Knowledge Base](/images/5-Workshop/5.4-Knowledge-Base/03-kb-config.png)

#### 4. Đồng bộ dữ liệu (Sync)

1. Trong `rag-company-kb`, ở phần **Data source**, chọn data source vừa tạo → **Sync**.
2. Chờ đồng bộ hoàn tất, mở lịch sử Sync kiểm tra đủ 4 tài liệu được nạp và không có file lỗi.

Sync là bước làm việc thật sự: đọc file, cắt đoạn, gọi Cohere tạo embedding cho từng đoạn và ghi vector vào S3 Vectors. Mỗi khi thêm, sửa hoặc xóa tài liệu trong bucket, phải Sync lại thì Knowledge Base mới thấy thay đổi.

![Sync hoàn tất](/images/5-Workshop/5.4-Knowledge-Base/04-sync-complete.png)

*Ảnh chụp sau phần mở rộng: data source đã được thay bằng `rag-docs-nova` dùng parser Nova Lite (mục 5.9). Lần Sync đầu nạp 10 tài liệu; các lần sau do Lambda `rag-kb-sync` tự chạy khi tài liệu thay đổi.*

#### 5. Hỏi thử trên console

1. Bấm **Test Knowledge Base**.
2. **Select model**: chọn **Amazon Nova Lite**.
3. Hỏi lần lượt ba câu:
   + `Nhân viên chính thức được bao nhiêu ngày phép năm?`
   + `Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu?`
   + `Mật khẩu phải dài tối thiểu bao nhiêu ký tự?`
4. Với mỗi câu trả lời, mở phần chi tiết nguồn (**Show source details**) để xem đoạn tài liệu được trích.

Kết quả mong đợi: câu trả lời nêu đúng con số trong tài liệu (12 ngày, 120 USD/đêm, 12 ký tự) và nguồn trỏ đúng file (`chinh-sach-nghi-phep.md`, `quy-dinh-cong-tac-phi.md`, `huong-dan-it.md`).

![Hỏi thử Knowledge Base trên console](/images/5-Workshop/5.4-Knowledge-Base/05-kb-test.png)

#### 6. Ghi lại thông tin cho các bước sau

| Thông tin | Lấy ở đâu | Dùng ở |
| --- | --- | --- |
| Knowledge Base ID | Trang chi tiết Knowledge Base | Biến môi trường `KB_ID` của Lambda, IAM policy |
| Account ID (12 chữ số) | Góc trên bên phải console | IAM policy |
| Tên S3 vector bucket và vector index | Phần vector store của Knowledge Base | Dọn dẹp |
| Tên service role của Knowledge Base | Phần IAM permissions | Dọn dẹp |

#### Lỗi hay gặp

| Hiện tượng | Nguyên nhân và cách xử lý |
| --- | --- |
| Không thấy Amazon S3 Vectors trong danh sách vector store | Kiểm tra Region là Sydney và đang chọn **Quick create a new vector store**. Không chọn OpenSearch Serverless: dịch vụ này tính phí theo năng lực được cấp mỗi giờ, không hợp với tải nhỏ của workshop. |
| Báo không có quyền dùng model | Kiểm tra trang của model trong **Model catalog**; tài khoản phải dùng được cả Cohere Embed Multilingual v3 và Amazon Nova Lite. |
| Sync báo lỗi hoặc bỏ qua file | Kiểm tra định dạng file được hỗ trợ và bucket cùng Region với Knowledge Base. |
| Hỏi thử nhưng trợ lý trả lời không tìm thấy | Chưa Sync hoặc Sync chưa xong; xem lại lịch sử Sync. |
| Sync báo "AWS Marketplace subscription cannot be completed"; hỏi thử báo "The knowledge base IAM role is not authorized to invoke the embedding model" dù role đã có quyền `bedrock:InvokeModel`; gọi Nova Lite báo `ThrottlingException` "Too many tokens per day" | Quota on-demand của model trong tài khoản đang bằng 0. Vào **Service Quotas** → **Amazon Bedrock**, tìm "On-demand model inference requests per minute for Amazon Nova Lite" và "... for Cohere Embed Multilingual". Nếu bằng 0 và không có nút yêu cầu tăng, mở case với AWS Support (loại Account, nhóm Service Quotas), ghi rõ Region và tên quota. Khi làm Workshop này, tài khoản gặp đúng lỗi này; hơn một giờ sau khi mở case, quota có giá trị (Nova Lite 20 request/phút, Cohere 200 request/phút) dù case chưa có phản hồi. |
| Một file báo **FAILED** "The server encountered an internal error while processing the request", Sync lại vẫn lỗi | Upload lại chính file đó (tạo phiên bản mới) rồi Sync. Khi làm Workshop này, file `huong-dan-it.md` bị lỗi này sau các lần Sync thất bại lúc quota còn bằng 0; upload lại thì nạp được. Xem trạng thái từng file bằng lệnh `aws bedrock-agent list-knowledge-base-documents`. |

#### Chi phí của bước này

Sync vài file nhỏ chỉ tốn vài nghìn token embedding, gần như bằng 0. Mỗi câu hỏi thử tốn dưới 1 cent. Giữ lại các tài nguyên này cho các bước sau.
