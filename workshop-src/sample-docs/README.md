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
