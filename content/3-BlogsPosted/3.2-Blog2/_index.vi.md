---
title: "Blog 2"
date: 2026-11-28
weight: 2
chapter: false
pre: " <b> 3.2. </b> "
---

# S3 private + CloudFront OAC: sửa file vẫn thấy bản cũ, thiếu file lại báo 403

+ **Link bài đăng:** [https://www.facebook.com/groups/awsstudygroupfcj/posts/2357006768397615/](https://www.facebook.com/groups/awsstudygroupfcj/posts/2357006768397615/)
+ **Ngày đăng:** 03/12/2026 (nhóm AWS Study Group VN)

### Tóm tắt

Bài viết kể hai lỗi gặp khi host giao diện web tĩnh bằng một bucket S3 private đặt sau Amazon CloudFront với Origin Access Control (OAC), cả hai đều được thử lại trong CloudShell. Lỗi thứ nhất: upload đè file mới nhưng CloudFront vẫn trả bản cũ (`x-cache: Hit`), vì cache policy CachingOptimized giữ file tới 24 giờ khi file không có header `Cache-Control`. Bài hướng dẫn tạo invalidation (1.000 đường dẫn đầu tiên mỗi tháng được miễn phí) và cách lâu dài là đổi tên file mỗi khi đổi nội dung, đồng thời lưu ý thêm `?v=2` vào link không có tác dụng vì policy này không đưa query string vào cache key. Lỗi thứ hai: file không tồn tại trả 403 AccessDenied thay vì 404, vì S3 chỉ trả 404 cho người gọi có quyền `s3:ListBucket`, trong khi CloudFront chỉ được cấp `s3:GetObject`. Bài nêu hai cách xử lý theo tài liệu AWS là cấp thêm `s3:ListBucket` (nhớ giữ Default root object) hoặc dùng Custom error response (áp dụng cho cả distribution), và kết bằng một lệnh `curl` xem nhanh mã trả về và trạng thái cache của một file.

### Hình ảnh

{{% notice note %}}
**Cần bổ sung ảnh:** ảnh chụp bài đăng trên nhóm, lưu vào `static/images/3-BlogsPosted/3.2-Blog2/post.png`, rồi xóa dấu `<!--` và `-->` ở dòng ảnh bên dưới.
{{% /notice %}}
<!-- ![Bài đăng Blog 2 trên AWS Study Group](/images/3-BlogsPosted/3.2-Blog2/post.png) -->
