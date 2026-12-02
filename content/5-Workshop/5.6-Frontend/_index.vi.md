---
title : "Bước 3: Giao diện web với S3 và CloudFront"
date : 2026-11-28
weight : 6
chapter : false
pre : " <b> 5.6. </b> "
---

Bước này đưa giao diện chat lên Internet qua HTTPS. File giao diện nằm trong một S3 bucket private; Amazon CloudFront là cửa duy nhất đọc được bucket đó nhờ Origin Access Control (OAC).

**Kết quả cần đạt:** mở link `https://<id>.cloudfront.net`, hỏi một câu và thấy câu trả lời kèm nguồn; mở link S3 trực tiếp bị từ chối (403).

#### 1. Chuẩn bị file giao diện

Giao diện gồm 3 file trong [`workshop-src/frontend/`](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src/frontend): `index.html`, `app.js`, `style.css`. Mở `app.js`, thay địa chỉ API bằng Invoke URL ở Bước 2 và thêm `/ask` ở cuối:

```javascript
const API_URL =
  window.RAG_API_URL || "https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask";
```

Những điểm chính của giao diện:

+ Ô nhập câu hỏi có bộ đếm ký tự (tối đa 500, khớp giới hạn của Lambda); nhấn **Enter** để gửi, **Shift + Enter** để xuống dòng.
+ Ba câu hỏi mẫu để người dùng bấm thử ngay.
+ Trạng thái "Đang tìm trong tài liệu…" trong lúc chờ; hiển thị thời gian trả lời.
+ Danh sách nguồn có thể mở ra xem đoạn trích.
+ Thông báo lỗi dễ hiểu cho `400`, `429`, `5xx` và khi mất mạng; tự thử lại một lần với lỗi tạm thời (`429`, `503`, `504`); hủy request sau 30 giây.

Hai chi tiết nhỏ nhưng quan trọng trong `app.js`:

```javascript
// Đang gõ dấu tiếng Việt (Telex/VNI) thì Enter chưa phải lệnh gửi.
if (event.key === "Enter" && !event.shiftKey && !event.isComposing) { ... }

// Luôn gán nội dung bằng textContent, không dùng innerHTML,
// để nội dung trả về không thể chèn mã HTML/JavaScript vào trang (chống XSS).
answer.textContent = data.answer || "Chưa có câu trả lời.";
```

#### 2. Tạo bucket giao diện và tải file lên

1. **Amazon S3** → **Create bucket** → **Bucket name**: `rag-frontend-<tên>-<số>`, Region Sydney.
2. Giữ **Block all public access** bật → **Create bucket**.
3. Không bật **Static website hosting**. CloudFront đọc bucket qua REST endpoint kèm chữ ký OAC, không cần website endpoint.
4. Mở bucket → **Upload** 3 file `index.html`, `app.js`, `style.css` (đặt ở thư mục gốc của bucket).

#### 3. Tạo CloudFront distribution

1. Mở **Amazon CloudFront** → **Create distribution**.
2. **Origin domain**: chọn bucket `rag-frontend-<tên>-<số>` (dạng `rag-frontend-<tên>-<số>.s3.ap-southeast-2.amazonaws.com`). Không chọn địa chỉ dạng `s3-website`, vì OAC không hoạt động với website endpoint.
3. **Origin access**: chọn **Origin access control settings (recommended)** → **Create new OAC** (giữ **Sign requests**).
4. **Viewer protocol policy**: **Redirect HTTP to HTTPS**.
5. **Web Application Firewall (WAF)**: chọn không bật để tránh phát sinh phí.
6. **Default root object**: `index.html`.
7. Bấm **Create distribution**, chờ trạng thái **Deployed** (vài phút).

![Origin access control của CloudFront](/images/5-Workshop/5.6-Frontend/01-cloudfront-oac.png)

*Origin `rag-api` do phần mở rộng (mục 5.9) thêm vào.*

#### 4. Cho phép CloudFront đọc bucket

Sau khi tạo distribution, console hiện policy gợi ý (hoặc có nút tự cập nhật bucket policy). Nếu cần dán thủ công: mở bucket `rag-frontend-<tên>-<số>` → **Permissions** → **Bucket policy** → **Edit**, dán policy dạng sau:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCloudFrontServicePrincipalReadOnly",
      "Effect": "Allow",
      "Principal": { "Service": "cloudfront.amazonaws.com" },
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::rag-frontend-<tên>-<số>/*",
      "Condition": {
        "StringEquals": {
          "AWS:SourceArn": "arn:aws:cloudfront::<ACCOUNT_ID>:distribution/<DISTRIBUTION_ID>"
        }
      }
    }
  ]
}
```

Policy chỉ cho dịch vụ CloudFront đọc file (`s3:GetObject`), và điều kiện `AWS:SourceArn` giới hạn thêm là đúng distribution này. Distribution khác, kể cả trong cùng tài khoản, cũng không đọc được.

![Bucket policy cho CloudFront](/images/5-Workshop/5.6-Frontend/02-bucket-policy.png)

#### 5. Giới hạn CORS về đúng domain CloudFront

1. Quay lại **API Gateway** → `rag-api` → **CORS** → **Configure**.
2. Đổi **Access-Control-Allow-Origin** từ `*` thành đúng `https://<id>.cloudfront.net` → **Save**.

Domain phải khớp từng ký tự: có `https://`, không có dấu `/` ở cuối. Từ giờ chỉ trang web của bạn gọi được API từ trình duyệt.

![CORS chỉ cho domain CloudFront](/images/5-Workshop/5.6-Frontend/03-cors-cloudfront.png)

*Header `authorization` do phần mở rộng (mục 5.9) thêm vào.*

#### 6. Kiểm tra

1. Mở `https://<id>.cloudfront.net`, bấm một câu hỏi mẫu: phải thấy câu trả lời, danh sách nguồn và thời gian trả lời.
2. Mở thử địa chỉ S3 trực tiếp của file, ví dụ `https://rag-frontend-<tên>-<số>.s3.ap-southeast-2.amazonaws.com/index.html`: phải nhận lỗi `403 AccessDenied`.

Kết quả thứ hai chứng minh bucket vẫn private: người dùng chỉ vào được qua CloudFront và HTTPS.

![Giao diện trả lời câu hỏi](/images/5-Workshop/5.6-Frontend/04-ui-answer.png)

*Chụp ngày 29/11 trên link CloudFront, trước khi bật đăng nhập ở phần mở rộng (mục 5.9).*

![Truy cập S3 trực tiếp bị từ chối](/images/5-Workshop/5.6-Frontend/05-s3-403.png)

*Trình duyệt hiện cùng lỗi này dưới dạng XML; ảnh chụp kết quả `curl` trong CloudShell.*

#### 7. Khi sửa giao diện

Mỗi lần sửa file: upload lại file lên bucket, rồi vào distribution → **Invalidations** → **Create invalidation** → nhập `/*`. Nếu không, CloudFront tiếp tục phục vụ bản cũ trong bộ nhớ đệm.

#### Lỗi hay gặp

| Hiện tượng | Nguyên nhân và cách xử lý |
| --- | --- |
| Trình duyệt báo lỗi CORS (xem trong DevTools → Console) | Allow origin chưa khớp đúng domain CloudFront: phải có `https://`, không có `/` ở cuối. |
| Sửa file rồi vẫn thấy bản cũ | Chưa tạo invalidation `/*`. |
| CloudFront trả 403 cho chính trang chủ | Chưa dán bucket policy, hoặc chọn nhầm origin dạng `s3-website`, hoặc quên Default root object `index.html`. |
| Giao diện hiện khung vàng "Chưa cấu hình địa chỉ API" | `API_URL` trong `app.js` vẫn là địa chỉ mẫu. |

#### Lỗi đã thử trên hệ thống thật (02/12/2026)

1. **Sửa file nhưng vẫn thấy bản cũ.** Upload file thử `cache-test.txt` có nội dung `v1`, mở qua CloudFront, rồi upload đè bản `v2`: CloudFront vẫn trả `v1` kèm header `x-cache: Hit from cloudfront`, vì behavior mặc định dùng cache policy `CachingOptimized` (giữ bản cache tới 24 giờ). Tạo invalidation cho đúng đường dẫn đó: lệnh chờ báo xong sau 24 giây, và CloudFront trả `v2` (`x-cache: Miss from cloudfront`). Đã xóa file thử và invalidate lại.
2. **Gõ sai đường dẫn thì nhận 403 chứ không phải 404.** Mở `/khong-co-trang-nay.html` qua CloudFront: HTTP 403, nội dung XML `<Code>AccessDenied</Code>`, header `x-cache: Error from cloudfront`. Lý do: bucket policy chỉ cho CloudFront quyền `s3:GetObject`, không có `s3:ListBucket`, nên S3 không cho biết file có tồn tại hay không. Quên upload `app.js` cũng nhận đúng lỗi 403 này, dễ tưởng nhầm là lỗi phân quyền. Muốn trả 404 thì cấp thêm `s3:ListBucket` cho CloudFront, hoặc cấu hình **Custom error response** cho mã 403.
3. **Mở thẳng bucket.** `https://<bucket>.s3.ap-southeast-2.amazonaws.com/index.html` trả `403 AccessDenied`: bucket vẫn private, chỉ CloudFront đọc được, đúng như thiết kế.

```bash
F=https://<id>.cloudfront.net
curl -s -i "$F/cache-test.txt" | grep -i '^x-cache'      # Hit: CloudFront đang trả bản cache
aws cloudfront create-invalidation --distribution-id <DISTRIBUTION_ID> --paths /cache-test.txt
curl -s -i "$F/khong-co-trang-nay.html" | head -1         # HTTP/2 403
```
