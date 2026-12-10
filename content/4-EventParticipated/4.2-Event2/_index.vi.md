---
title: "Event 2"
date: 2026-11-28
weight: 2
chapter: false
pre: " <b> 4.2. </b> "
---

# AWS re:Invent 2026 Watch & Build Party – Ho Chi Minh City

### Thông tin sự kiện

+ **Thời gian:** 09:00–12:00, thứ Bảy, 05/12/2026
+ **Địa điểm:** Tầng 26, Bitexco Financial Tower, TP. Hồ Chí Minh (trực tiếp)
+ **Đơn vị tổ chức:** AWS Student Builder Group HUFLIT
+ **Vai trò tham gia:** Người tham dự, thí sinh phần thi Build Time

### Mục đích của sự kiện

Điểm nhanh các nội dung về Kiro tại AWS re:Invent 2026 và cho người tham dự tự tay làm một ứng dụng fullstack với Kiro theo hướng AI-SDLC. Sự kiện mở cho mọi người yêu thích công nghệ và thân thiện với người mới bắt đầu.

### Chương trình

+ 09:00: Khai mạc
+ 09:10: Watch Party, điểm nhanh session về Kiro tại AWS re:Invent 2026
+ 09:25: Chia sẻ chuyên đề Kiro và AI-SDLC
+ 09:45: Công bố đề thi Build Fullstack App
+ 09:55: Build Time, mini-hackathon 90 phút với Kiro
+ 11:25: Lucky Spin
+ 11:40: Trao giải và bế mạc

### Nội dung chính tiếp thu

Ở phần Build Time, mình dùng Kiro với quy trình AgentWorks để xây web shop fullstack cho Take Ownership, một cửa hàng bán laptop, điện thoại và máy tính bảng tân trang, trong 90 phút. Mình thi cùng Huỳnh Gia Định.

+ **Quy trình AgentWorks:** Kiro phân tích yêu cầu, lập kế hoạch rồi mới code và kiểm thử. Tài liệu của từng bước nằm trong thư mục `agentworks-docs/` (yêu cầu, kế hoạch thực hiện, nhật ký kiểm tra).
+ **Kết quả:** cửa hàng có tìm kiếm, lọc theo loại và hạng, sắp xếp, giỏ hàng và thanh toán; trang quản trị sản phẩm và đơn hàng; trang tổng quan; tra cứu đơn bằng số điện thoại; tính năng tự đề xuất là lọc theo pin tối thiểu. Stack: React + Vite, FastAPI, SQLite; test bằng Vitest, pytest và Playwright.
+ **Sự cố trong giờ thi:** Bedrock giới hạn request khi cả phòng cùng chạy; app build xong nhưng trang trắng vì import kiểu TypeScript thiếu chữ `type` khi bật `verbatimModuleSyntax`; test e2e lúc đầu dùng chung database với app thật nên phải tách ra database và cổng riêng.
+ **Repo bài thi:** [https://github.com/ngocmanhnct/take-ownership](https://github.com/ngocmanhnct/take-ownership)

### Bài học rút ra và áp dụng

+ Viết yêu cầu và kế hoạch trước khi code giúp AI agent làm đúng phạm vi hơn, nhưng mình vẫn phải tự kiểm tra kết quả: Kiro báo đã làm tính năng so sánh máy trong khi code không có, nên trước khi nộp phải đối chiếu lại với code.
+ Đọc đúng dòng lỗi giúp sửa nhanh: lỗi trang trắng chỉ cần sửa 8 dòng import.
+ Test phải tách khỏi dữ liệu thật, bằng database và cổng riêng cho test e2e.
+ Commit nhỏ theo từng phần đã chạy được, thay vì dồn một commit lớn cuối giờ.
+ Mình sẽ áp dụng cách làm này cho các dự án sau: viết yêu cầu và kế hoạch trước khi để AI code, và luôn tự kiểm tra lại kết quả.

### Hình ảnh check-in

![Ảnh check-in Event 2](/images/4-EventParticipated/4.2-Event2/checkin.jpg)

Quà giveaway nhận được tại sự kiện: bình nước AWS.

![Bình nước AWS nhận ở sự kiện](/images/4-EventParticipated/4.2-Event2/qua-tang.jpg)
