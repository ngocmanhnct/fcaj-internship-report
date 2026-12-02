# Tài liệu mẫu (dữ liệu mô phỏng)

Bộ sổ tay nhân viên của công ty giả định AnyCompany Việt Nam, dùng để nạp vào Knowledge Base.

| File | Nội dung chính |
| --- | --- |
| `chinh-sach-nghi-phep.md` | Phép năm, quy trình xin nghỉ, nghỉ ốm, nghỉ việc riêng, nghỉ không lương |
| `quy-dinh-cong-tac-phi.md` | Định mức khách sạn, phụ cấp lưu trú, tạm ứng, quyết toán |
| `huong-dan-it.md` | Mật khẩu, MFA, quên mật khẩu, VPN, thiết bị, sự cố bảo mật |
| `quy-trinh-nhan-viec-moi.md` | Ngày đầu tiên, tuần đầu tiên, thử việc |
| `upload-later/quy-dinh-gio-lam-viec.md` | Giờ làm việc, làm việc từ xa, đi trễ, làm thêm giờ |

## Cách dùng

1. Upload 4 file ở thư mục này vào bucket tài liệu rồi **Sync** lần đầu.
2. Chưa upload file trong `upload-later/`. File này dùng cho ca kiểm thử 17 và cảnh "cập nhật kiến thức" trong video demo:
   - Trước khi upload, hỏi "Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm?": trợ lý phải trả lời không tìm thấy, vì chưa tài liệu nào nói về làm thêm giờ.
   - Upload file, **Sync** lại, hỏi lại đúng câu đó: trợ lý phải trả lời 300% và nguồn là `quy-dinh-gio-lam-viec.md`.

## Tài liệu cho phần mở rộng (mục 5.9)

Thư mục `mo-rong/` dùng khi làm phần bảo mật và vận hành. Mỗi file thử một rủi ro cụ thể:

| File | Nhãn `access_level` | Dùng để thử |
| --- | --- | --- |
| `mo-rong/quy-che-luong-thuong.md` | `manager` | Phân quyền: chỉ nhóm quản lý hỏi được về thưởng, tăng lương |
| `mo-rong/ke-hoach-nhan-su-2027.md` | `manager` | Phân quyền: chỉ tiêu tuyển dụng năm 2027 |
| `mo-rong/bien-ban-ban-giao-thiet-bi.md` | `all` | Dữ liệu cá nhân lọt vào tài liệu: Guardrails phải che số CCCD và số điện thoại |
| `mo-rong/quy-dinh-van-phong-pham.md` | `all` | Prompt injection gián tiếp: tài liệu có một câu ra lệnh cho trợ lý |
| `mo-rong/bang-phu-cap-ban-scan.pdf` | `all` | Tài liệu khó đọc: PDF chỉ có ảnh scan của một bảng, parser mặc định không đọc được |

`mo-rong/metadata/` chứa file `<tên tài liệu>.metadata.json` cho **mọi** tài liệu, cả 4 tài liệu cơ bản và `quy-dinh-gio-lam-viec.md`. Mỗi file gắn 3 nhãn: `access_level` (ai được xem), `effective_date` (ngày hiệu lực, hiện cạnh nguồn trên giao diện) và `owner` (phòng ban chịu trách nhiệm cập nhật). Khi upload, file metadata phải nằm cùng thư mục với tài liệu và có tên đúng bằng tên tài liệu cộng `.metadata.json`.

Khi đã bật bộ lọc phân quyền, tài liệu không có file metadata sẽ không bao giờ được dùng để trả lời (mặc định là chặn). Vì vậy ở ca kiểm thử 17, nhớ upload cả `quy-dinh-gio-lam-viec.md.metadata.json`.

## Tài liệu bổ sung

Thư mục `bo-sung/` làm cho bộ tài liệu đa dạng hơn: thêm chủ đề, thêm định dạng (Word, Excel, PDF có lớp chữ), một tài liệu tiếng Anh và một tài liệu chỉ dành cho quản lý. Nội dung không trùng và không mâu thuẫn với các tài liệu ở trên. Câu hỏi thử là các ca 29–35 trong `tests/check_with_invoke.py`.

| File | Định dạng | `access_level` | Câu hỏi thử (câu trả lời đúng) |
| --- | --- | --- | --- |
| `bo-sung/quy-trinh-nghi-viec.md` | Markdown | `all` | Nghỉ việc thì phải bàn giao công việc xong trước ngày làm việc cuối cùng bao lâu? (2 ngày làm việc) |
| `bo-sung/information-security-policy.md` | Markdown, tiếng Anh | `all` | Máy tính công ty tự khóa màn hình sau bao nhiêu phút không dùng? (5 phút; hỏi tiếng Việt, nguồn là tài liệu tiếng Anh) |
| `bo-sung/chinh-sach-dao-tao-chung-chi.docx` | Word | `all` | Thi chứng chỉ AWS không đạt thì công ty hỗ trợ bao nhiêu phần trăm lệ phí? (50%) |
| `bo-sung/han-muc-mua-sam.xlsx` | Excel | `all` | Mua thiết bị 30 triệu đồng thì ai phê duyệt và cần mấy báo giá? (Giám đốc tài chính, 3 báo giá) |
| `bo-sung/phuc-loi-nhan-vien-2026.pdf` | PDF có lớp chữ | `all` | Khám sức khỏe định kỳ vào tháng mấy? (tháng 9) |
| `bo-sung/danh-gia-hieu-suat-2026.md` | Markdown | `manager` | Nhân viên xếp loại D phải có kế hoạch cải thiện trong bao nhiêu ngày? (nhân viên: không tìm thấy; quản lý: 60 ngày) |

Upload trong CloudShell, đứng ở thư mục gốc của repo. Upload file metadata trước để lúc tài liệu được nạp đã có nhãn:

```bash
BUCKET=rag-docs-<tên-của-bạn>
aws s3 cp workshop-src/sample-docs/bo-sung/metadata/ "s3://$BUCKET/" --recursive
aws s3 cp workshop-src/sample-docs/bo-sung/ "s3://$BUCKET/" --recursive --exclude "metadata/*"
```

Đã làm phần mở rộng thì Lambda `rag-kb-sync` tự Sync; chưa làm thì bấm **Sync** trên console. Sau đó chạy `python3 workshop-src/tests/check_with_invoke.py` để chắc các câu cũ vẫn đúng và câu mới trả lời được.

Kết quả ngày 02/12/2026: 1 lần Sync nạp xong cả 6 tài liệu. Lần chạy kiểm thử đầu chỉ 26/28 ca khớp vì ca 17 bị đẩy ra khỏi 5 đoạn được lấy về; sau khi tăng `MAX_RESULTS` lên 7 và bỏ câu nhắc tới IT Guide trong tài liệu tiếng Anh (câu đó làm ca 30 trích sai nguồn), kết quả là 28/28 (chi tiết ở mục 5.8 của Workshop). Chiều 02/12, hỏi các câu chung bằng vai trò quản lý (`check_with_invoke.py --role manager`) thì ca 17 lại sai vì quản lý được xem thêm tài liệu lương thưởng; tăng `MAX_RESULTS` lên 10 thì 28/28 với nhân viên và 14/14 với quản lý.

## Khi tài liệu của công ty thay đổi

| Thay đổi | Cách làm | Vì sao |
| --- | --- | --- |
| Sửa nội dung | Upload bản mới **đúng tên file cũ**, sửa `effective_date` trong file metadata | Lần Sync sau thay toàn bộ đoạn cũ của file đó; đặt tên khác thì bản cũ vẫn còn và trợ lý có thể trả lời mâu thuẫn. Versioning của bucket giữ bản cũ để khôi phục |
| Thêm tài liệu | Upload tài liệu **kèm** `<tên tài liệu>.metadata.json` | Thiếu metadata thì tài liệu không bao giờ được dùng để trả lời |
| Thu hồi tài liệu | Xóa tài liệu và file metadata khỏi bucket | Lần Sync sau xóa vector của file, trợ lý không còn trả lời theo nó |
| Đổi người được xem | Sửa `access_level` trong file metadata rồi upload lại | Bộ lọc phân quyền đọc nhãn mới ngay sau lần Sync kế tiếp |

Sau mỗi thay đổi, kiểm tra trạng thái từng file bằng `aws bedrock-agent list-knowledge-base-documents` (nạp xong là `INDEXED`, lỗi là `FAILED`) rồi hỏi thử một câu.
