---
title: "Các bài blogs đã đăng"
date: 2026-11-28
weight: 3
chapter: false
pre: " <b> 3. </b> "
---

Các bài blog dưới đây được đăng trên nhóm [AWS Study Group](https://www.facebook.com/groups/awsstudygroupfcj).

### [Blog 1 – Bedrock báo lỗi quyền IAM, nhưng thủ phạm thật là quota bằng 0](3.1-blog1/)

Ba lỗi khác nhau khi nạp tài liệu vào Bedrock Knowledge Bases trên tài khoản AWS mới (Marketplace, IAM và throttling) hóa ra có chung một nguyên nhân: quota gọi model on-demand bằng 0. Bài chỉ cách nhận ra điều này trong Service Quotas, mở case với AWS Support để được cấp quota, và xử lý file bị kẹt ở trạng thái FAILED sau khi Sync lại. Đăng ngày 30/11/2026.

### [Blog 2 – S3 private + CloudFront OAC: sửa file vẫn thấy bản cũ, thiếu file lại báo 403](3.2-blog2/)

Hai lỗi khi host web tĩnh bằng bucket S3 private đặt sau CloudFront OAC, đều được thử lại trong CloudShell: sửa file vẫn thấy bản cũ vì cache policy CachingOptimized giữ file tới 24 giờ (xử lý bằng invalidation hoặc đổi tên file), và file không tồn tại báo 403 thay vì 404 vì CloudFront không có quyền `s3:ListBucket`. Bài nêu hai cách xử lý theo tài liệu AWS cùng lưu ý của từng cách. Đăng ngày 03/12/2026.

### [Blog 3 – S3 Vectors cho Bedrock Knowledge Bases: phần vector chỉ khoảng 0,06 USD/tháng, nhưng có 3 điều nên biết trước](3.3-blog3/)

Dùng Amazon S3 Vectors làm vector store cho Bedrock Knowledge Bases: S3 Vectors gồm những gì, cách gắn vào Knowledge Base và lọc tài liệu theo metadata. Theo số đo thực tế, phần vector chỉ khoảng 0,06 USD/tháng, còn phần lớn chi phí nằm ở token của model. Bài nêu thêm 3 điều nên biết trước: qua Knowledge Bases chỉ có semantic search, metadata có giới hạn, và lọc metadata cộng top-K nhỏ có thể làm mất câu trả lời. Đăng ngày 11/12/2026.
