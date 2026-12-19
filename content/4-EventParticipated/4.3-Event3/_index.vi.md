---
title: "Event 3"
date: 2026-11-28
weight: 3
chapter: false
pre: " <b> 4.3. </b> "
---

# The Software Factory: Kỹ sư tương lai sẽ làm gì khi AI viết code thay bạn?

### Thông tin sự kiện

+ **Thời gian:** 09:00, thứ Bảy, 19/12/2026 (workshop 3 giờ)
+ **Địa điểm:** Văn phòng AWS, tầng 26, Bitexco Financial Tower, TP. Hồ Chí Minh (trực tiếp)
+ **Đơn vị tổ chức:** DurrowJones và First Cloud AI Journey (FCAJ)
+ **Vai trò tham gia:** Người tham dự

### Mục đích của sự kiện

Buổi chia sẻ dành cho sinh viên các ngành công nghệ, trả lời câu hỏi: khi AI agent đảm nhận phần lớn việc lập trình, kỹ sư cần năng lực cốt lõi nào. Nội dung đi từ AI-assisted coding, agentic development đến mô hình Software Factory, kèm phần hỏi đáp và giao lưu tại văn phòng AWS.

### Diễn giả

+ **Mr. Anurag (Anu)**, CEO DurrowJones
+ **Mr. Nguyễn Hoài Nhân**, AI Engineering Lead

### Nội dung chính tiếp thu

Câu hỏi xuyên suốt buổi workshop: khi AI viết gần hết code, kỹ sư còn lại gì để làm? Buổi bắt đầu bằng hai câu hỏi gây tranh cãi: code có nên không do con người viết, và có nên không do con người review?

**1. Agent viết code, nút thắt là kiểm chứng**

+ Nút thắt đã dịch từ hạ tầng (trước 2001) sang con người (2001–2022), và nay là niềm tin và quản trị, vì AI sinh code nhanh hơn người review kịp.
+ Kỹ sư làm việc ở lớp outer harness quanh agent: CLAUDE.md, Skills, MCP, Hooks, Governance. Hai lớp trong (model và Claude Code) do Anthropic xây.
+ Thay vì viết từng prompt, hãy thiết kế vòng lặp (Goal, Act, Observe, Adjust, Stop) với mục tiêu cụ thể, cấp đúng context vào đúng lúc, và chọn model phù hợp cho từng việc.
+ Rủi ro: speed gap, security gap, compliance gap, cost gap, comprehension debt, intent debt, và lớn nhất là "cognitive surrender" (ngừng suy nghĩ, tin mọi thứ AI nói).

**2. Năm sự đánh đổi** (không có đáp án chung, phải chọn mức cân bằng theo bối cảnh dự án)

+ Tốc độ và chất lượng: code nhanh mà khó bảo trì thì chưa chắc nhanh thật.
+ Tự chủ và kiểm soát: AI càng tự chủ, người càng ít thấy; ranh giới do ai quyết định?
+ Sinh code và kiểm chứng: sinh code rẻ, kiểm chứng đắt; bên viết không nên là bên duy nhất kiểm tra.
+ Sức mạnh và an toàn: PostHog từng xây 44 công cụ cố định, rồi chuyển sang cho agent tự viết code trong sandbox.
+ Năng suất và học hỏi: khi AI làm việc cấp đầu, junior học phán đoán bằng cách nào?

**3. Software Factory**

+ Factory chuyển phần lớn bước thủ công sang hạ tầng an toàn: việc đến từ hàng đợi, mỗi agent có môi trường cô lập, verification chạy trước khi người review.
+ Lợi thế cạnh tranh dịch từ đoạn code đã viết sang nhà máy sản xuất code (ý của Guillermo Rauch, Vercel).
+ StrongDM: người viết specs và scenarios, agent lặp đến khi chạy được, theo hai luật "không người viết code, không người review code". DurrowJones thêm Luật 3: business phải phê duyệt.
+ Factory của DurrowJones (đã ra mắt cho một số khách hàng châu Âu) gồm các bước interview, triage, plan, test-driven, build, review, UAT, release, production, với năm cổng do người duyệt (product owner, architect, developer, product owner, release manager).
+ Mức tự chủ tùy dự án: ứng dụng tùy biến, nhiều quy tắc, rủi ro cao thì giữ nhiều cổng; ứng dụng chuẩn, rủi ro thấp thì cho tự chủ hơn. Bắt đầu với nhiều cổng, chỉ bỏ bớt khi đã tin kết quả.

**4. Thế hệ kỹ sư tiếp theo:** ba năng lực, minh họa bằng tính năng hoàn tiền một món ($20 trong đơn $60)

+ **Tư duy hệ thống:** thấy việc hoàn tiền chạm tới thanh toán, kho, sổ cái, thông báo; ghi quyết định thành ADR ("hoàn tiền là bản ghi mới, không sửa bản cũ").
+ **Phán đoán kỹ thuật:** 12 test xanh vẫn chưa phải là xong; bước validation cho thấy mới chứng minh được 2 trên 4 tiêu chí chấp nhận (đơn giảm 10% bị hoàn $20 thay vì $18). Bên kiểm tra không được là agent đã viết code.
+ **Làm chủ hệ thống:** để lại as-built note, decision log, runbook, để sự cố lúc 2 giờ sáng không cần gọi tác giả.

### Bài học rút ra và áp dụng

Kỹ sư của ngày mai có thể viết ít code hơn, nhưng phải quyết định nhiều hơn: cái gì cần xây, chỉ đạo cách xây và chịu trách nhiệm về kết quả giao ra.

### Hình ảnh check-in

![Ảnh check-in Event 3](/images/4-EventParticipated/4.3-Event3/checkin.jpg)

*Chụp tại văn phòng AWS sáng 19/12/2026; khuôn mặt những người ngồi phía sau đã được làm mờ.*
