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
