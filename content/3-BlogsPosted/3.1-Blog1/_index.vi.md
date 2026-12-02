---
title: "Blog 1"
date: 2026-11-28
weight: 1
chapter: false
pre: " <b> 3.1. </b> "
---

# Bedrock báo lỗi quyền IAM, nhưng thủ phạm thật là quota bằng 0

+ **Link bài đăng:** [https://www.facebook.com/groups/awsstudygroupfcj/posts/2354908918607400/](https://www.facebook.com/groups/awsstudygroupfcj/posts/2354908918607400/)
+ **Ngày đăng:** 30/11/2026 (nhóm AWS Study Group VN)

### Tóm tắt

Bài kể lại lần dựng chatbot hỏi đáp tài liệu nội bộ bằng Amazon Bedrock Knowledge Bases ở Region Sydney trên tài khoản AWS mới, khi bước nạp tài liệu báo liền ba lỗi trông như ba nguyên nhân khác nhau: lỗi đăng ký AWS Marketplace, lỗi IAM role không được gọi model embedding và lỗi `ThrottlingException`. Kiểm tra policy cho thấy role đã đủ quyền, còn lỗi throttling dẫn tới nguyên nhân thật: quota gọi model on-demand của Nova Lite và Cohere Embed Multilingual trong tài khoản đều bằng 0 và ghi Not adjustable. Cách xử lý là mở case với AWS Support, ghi rõ Region và tên từng quota; hơn một giờ sau quota đã có giá trị, Sync lại thì hết lỗi, riêng một file bị kẹt ở trạng thái FAILED phải upload lại rồi mới Sync được. Bài kèm hai lệnh AWS CLI để kiểm tra quota và trạng thái từng file, và rút ra bài học: tài khoản mới gặp cùng lúc nhiều lỗi khác loại thì nên xem Service Quotas trước khi sửa IAM.

### Hình ảnh

![Bài đăng Blog 1 trên AWS Study Group](/images/3-BlogsPosted/3.1-Blog1/post.png)
