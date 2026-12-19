# Bộ file nộp FCAJ Submission (bản nháp)

Nộp tại https://fcajsubmission.vercel.app/ . Bạn làm một mình nên là trưởng nhóm của nhóm 1 người
(nên hỏi lại ban tổ chức một câu cho chắc). Mỗi nhóm chỉ có 3 lần nộp, cổng đóng theo lịch của đợt.

| File | Dùng để | Trước khi nộp |
| --- | --- | --- |
| `summary.md` | File summary .md, bản tiếng Anh, đủ 6 mục theo thông báo nộp bài: Problem Statement, Proposed Solution, End-to-End Workflow, AWS Service Responsibilities, Additional (Optional), Cost | Thay các chỗ `[TO FILL: ...]` bằng kết quả thật; không chèn ảnh; dưới 2 MB |
| `summary.vi.md` | Bản tiếng Việt cùng nội dung, dùng nếu ban tổ chức yêu cầu tiếng Việt | Thay các chỗ `[CẦN ĐIỀN: ...]` |
| `architecture.xml` | File AWS Architecture .xml | Bản sao sơ đồ kiến trúc đầy đủ (gồm phần mở rộng) `static/images/5-Workshop/5.9-Security/architecture-extended.drawio`, dạng XML không nén; số 1–10, A–C và D–E trên sơ đồ khớp mục End-to-End Workflow của hai file summary. Nếu sửa sơ đồ, export lại: draw.io → File → Export as → XML → bỏ chọn Compressed |

Thông tin cần điền trên form: tên nhóm, họ tên, mã số sinh viên, email.

Kiểm tra lần cuối:

- [ ] Sơ đồ khớp đúng hệ thống đang chạy (dịch vụ, tên, luồng).
- [ ] Không còn chỗ `[TO FILL]` hoặc `[CẦN ĐIỀN]` trong file nộp.
- [ ] Link Workshop (GitHub Pages) và link video mở được ở chế độ ẩn danh.
- [ ] Số liệu chi phí khớp với bảng trong Proposal và mục 5.10.
