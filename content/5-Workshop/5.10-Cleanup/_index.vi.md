---
title : "Dọn dẹp tài nguyên"
date : 2026-11-28
weight : 10
chapter : false
pre : " <b> 5.10. </b> "
---

Xin chúc mừng bạn đã hoàn thành workshop! Bạn đã xây dựng một trợ lý hỏi đáp tài liệu nội bộ chạy hoàn toàn serverless: Knowledge Base với S3 Vectors, Lambda và HTTP API, giao diện qua CloudFront OAC, cùng hệ thống giám sát bằng CloudWatch và SNS.

Hãy xóa tài nguyên theo đúng thứ tự dưới đây để không phát sinh chi phí. Thứ tự này đi từ phía người dùng vào trong, để không tài nguyên nào còn trỏ tới một tài nguyên đã bị xóa.

{{% notice warning %}}
Thao tác xóa không thể hoàn tác. Kiểm tra kỹ tên tài nguyên (tiền tố `rag-`) trước khi bấm xóa, nhất là khi tài khoản có tài nguyên của dự án khác.
{{% /notice %}}

#### 1. CloudFront

1. **CloudFront** → chọn distribution của workshop → **Disable**. Chờ cột **Last modified** hiện thời gian (không còn Deploying), có thể mất vài phút.
2. Chọn lại distribution → **Delete**.
3. **Origin access** (menu bên trái, mục Security) → chọn OAC đã tạo → **Delete**.

#### 2. Bucket giao diện

**S3** → chọn `rag-frontend-<tên>-<số>` → **Empty** (gõ `permanently delete` để xác nhận) → **Delete** (gõ tên bucket để xác nhận).

#### 3. HTTP API

**API Gateway** → chọn `rag-api` → **Delete**.

#### 4. Lambda và log

1. **Lambda** → chọn `rag-query-handler` → **Actions** → **Delete**.
2. **CloudWatch** → **Log groups** → chọn `/aws/lambda/rag-query-handler` → **Actions** → **Delete log group(s)**. Xóa Lambda không tự xóa log group.

#### 5. Giám sát

1. **CloudWatch** → **Alarms** → chọn `rag-lambda-errors`, `rag-lambda-slow`, `rag-api-5xx` → **Actions** → **Delete**.
2. **CloudWatch** → **Dashboards** → chọn `rag-dashboard` → **Delete**.
3. **SNS** → **Topics** → chọn `rag-alerts` → **Delete**; vào **Subscriptions** xóa subscription email nếu còn.

#### 6. Knowledge Base

**Bedrock** → **Knowledge Bases** → chọn `rag-company-kb` → **Delete**.

#### 7. S3 Vectors

Xóa Knowledge Base không xóa vector store đã tạo bằng Quick create.

1. **S3** → **Vector buckets** → mở vector bucket của Knowledge Base (tên đã ghi lại ở Bước 1).
2. Chọn vector index → **Delete**.
3. Quay lại danh sách, chọn vector bucket → **Delete**.

#### 8. Bucket tài liệu

**S3** → chọn `rag-docs-<tên>-<số>` → **Empty** → **Delete**. Vì bucket bật Versioning, thao tác **Empty** trên console xóa cả các phiên bản cũ; nếu còn phiên bản sót lại, bucket sẽ không xóa được.

#### 9. IAM

1. **IAM** → **Roles** → tìm `rag-query-handler` → xóa role của Lambda (inline policy `rag-bedrock-query` bị xóa theo).
2. Tìm `AmazonBedrockExecutionRoleForKnowledgeBase` → xóa service role của Knowledge Base.
3. **IAM** → **Policies** → lọc **Customer managed**, tìm các policy có chữ `KnowledgeBase` do Bedrock tạo kèm service role → **Delete**.

#### 10. Kiểm tra lại

| Nơi kiểm tra | Phải thấy |
| --- | --- |
| CloudFront | Không còn distribution và OAC của workshop |
| S3 (General purpose buckets và Vector buckets) | Không còn bucket nào bắt đầu bằng `rag-` hoặc vector bucket của Knowledge Base |
| Lambda, API Gateway, Bedrock Knowledge Bases | Không còn `rag-query-handler`, `rag-api`, `rag-company-kb` |
| CloudWatch, SNS | Không còn alarm, dashboard, log group, topic của workshop |
| IAM | Không còn role và policy của workshop |
| Billing and Cost Management | Sau 1–2 ngày, không còn chi phí mới phát sinh từ các dịch vụ trên |

{{% notice note %}}
**Cần bổ sung ảnh:** trang Billing sau khi dọn dẹp, không còn chi phí phát sinh mới (`01-billing-after-cleanup.png`).
{{% /notice %}}
<!-- ![Billing sau khi dọn dẹp](/images/5-Workshop/5.10-Cleanup/01-billing-after-cleanup.png) -->
