---
title: "Event 1"
date: 2026-11-28
weight: 1
chapter: false
pre: " <b> 4.1. </b> "
---

# First Cloud AI Journey Meetup

### Thông tin sự kiện

+ **Thời gian:** 09:00–12:00, thứ Bảy, 24/10/2026
+ **Địa điểm:** Tầng 26, Bitexco Financial Tower, 02 Hải Triều, phường Sài Gòn, TP. Hồ Chí Minh (trực tiếp)
+ **Đơn vị tổ chức:** Cộng đồng AWS Study Group / First Cloud AI Journey (FCAJ)
+ **Vai trò tham gia:** Người tham dự

### Mục đích của sự kiện

Buổi gặp mặt của cộng đồng FCAJ, nơi các kỹ sư và AWS Community Builder chia sẻ cách họ dùng AWS trong dự án thật: voice AI, chia sẻ tài nguyên giữa nhiều tài khoản, kiểm thử bảo mật tự động và vận hành AI agent.

### Diễn giả

+ Kiet Tran – Revve AI
+ Long Huynh – Styl Solution
+ Thinh Nguyen – Styl Solution
+ Xuan An – Leader, AWS Student Builder Group HCMUTE
+ Khoa Kieu – Tech Lead, ACB
+ Nghi Danh – AWS Community Builder

### Nội dung chính tiếp thu

1. **Hear, Think, Speak: xây dựng contact center voice-AI tiếng Việt trên AWS** (Kiet Tran – Revve AI): kiến trúc voice AI độ trễ thấp, kèm demo trực tiếp một AI voice agent phỏng vấn sàng lọc bằng tiếng Việt cho vị trí Cloud Engineer.
2. **AWS Resource Access Manager** (Long Huynh – Styl Solution): cách chia sẻ tài nguyên an toàn giữa các tài khoản trong AWS Organization bằng cách kết hợp IAM policy với Service Control Policy (SCP).
3. **Pentest trên AWS với AWS Continuum / Security Agent** (Thinh Nguyen – Styl Solution): kiểm tra bảo mật hạ tầng từ sớm, gồm review code Terraform ngay trên Pull Request của GitLab/GitHub và chạy pentest tự động bằng Security Agent trên môi trường SIT/UAT trước khi deploy.
4. **Amazon Bedrock AgentCore** (Xuan An – Leader, AWS Student Builder Group HCMUTE): chạy AI agent trên production với Agent Runtime (microVM) và bộ nhớ nhiều tầng: Short-term đồng bộ, Long-term bất đồng bộ.
5. **Kiro Crew** (Khoa Kieu – Tech Lead, ACB và Nghi Danh – AWS Community Builder): chạy AI agent 24/7 để review code và kiểm tra hệ thống, tạo Artifact, quản lý context window (Auto Compact ở mức 70–90%, chia nhỏ context) và đặt Guardrails để agent không xoá hạ tầng hay làm lộ secret.

### Bài học rút ra và áp dụng

+ **Voice AI (phiên 1):** học được các kỹ thuật thực tế để giảm độ trễ khi xử lý giọng nói thời gian thực trên AWS.
+ **IAM nhiều tài khoản và RAM (phiên 2):** phiên này đi sâu vào IAM và quản trị AWS Organization cho doanh nghiệp nên mình chưa tiếp thu được nhiều; mình cần nắm chắc IAM cơ bản trước.
+ **Bảo mật tự động (phiên 3):** thấy được cách các pipeline bảo mật và pentest tự động bắt lỗi cấu hình sai ngay từ bước Pull Request và môi trường SIT/UAT.
+ **Amazon Bedrock (phiên 4):** phiên này giúp mình biết đến Amazon Bedrock và hình dung rõ cách AgentCore cách ly môi trường chạy và quản lý bộ nhớ.
+ **Một cách dùng AI mới (phiên 5):** biết thêm cách đưa AI agent vào công việc phát triển và vận hành phần mềm, nhất là quản lý context window, dọn bộ nhớ cũ và đặt guardrail bảo mật.

**Áp dụng vào Workshop:** Workshop của mình dùng Amazon Bedrock (Knowledge Bases và Guardrails) để làm trợ lý hỏi đáp tài liệu nội bộ, dùng Guardrails che số CCCD và số điện thoại, và cấp cho mỗi thành phần một IAM role với quyền tối thiểu.

### Hình ảnh check-in

![Ảnh check-in Event 1](/images/4-EventParticipated/4.1-Event1/checkin.jpg)
