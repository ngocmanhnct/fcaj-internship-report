---
title : "Bước 4: Giám sát với CloudWatch và SNS"
date : 2026-11-28
weight : 7
chapter : false
pre : " <b> 5.7. </b> "
---

Bước này giúp quản trị viên biết hệ thống đang chạy thế nào và được báo ngay khi có sự cố, qua ba lớp: **log** (từng request), **metric** (số liệu tổng hợp trên dashboard) và **alarm** (email khi vượt ngưỡng).

**Kết quả cần đạt:** nhận được một email cảnh báo thật từ lần thử báo động, alarm trở về OK sau khi sửa, dashboard có số liệu từ các lần gọi API.

#### 1. Tạo SNS topic nhận cảnh báo

1. Mở **Amazon SNS** → **Topics** → **Create topic** → **Type**: **Standard** → **Name**: `rag-alerts` → **Create topic**.
2. **Create subscription** → **Protocol**: **Email** → **Endpoint**: email của bạn → **Create subscription**.
3. Mở hộp thư, bấm **Confirm subscription**. Trạng thái subscription phải chuyển thành **Confirmed** thì mới nhận được cảnh báo.

{{% notice note %}}
**Cần bổ sung ảnh:** subscription email ở trạng thái Confirmed (`01-sns-confirmed.png`).
{{% /notice %}}
<!-- ![Subscription email đã xác nhận](/images/5-Workshop/5.7-Monitoring/01-sns-confirmed.png) -->

#### 2. Tạo 3 alarm

Với mỗi alarm: **CloudWatch** → **Alarms** → **Create alarm** → **Select metric**, chọn metric theo bảng dưới → đặt điều kiện → **Notification**: trạng thái **In alarm** gửi tới `rag-alerts` (nên thêm một thông báo cho trạng thái **OK** để biết khi hệ thống hồi phục) → đặt tên → **Create alarm**.

| Alarm | Metric | Thống kê, chu kỳ | Điều kiện | Phát hiện |
| --- | --- | --- | --- | --- |
| `rag-lambda-errors` | Lambda → By Function Name → `rag-query-handler` → **Errors** | Sum, 5 phút | ≥ 1 | Lambda bị lỗi không xử lý được: thiếu cấu hình, lỗi code, timeout |
| `rag-lambda-slow` | Lambda → `rag-query-handler` → **Duration** | Average, 5 phút | > 15000 ms | Bedrock chậm bất thường, người dùng phải chờ lâu |
| `rag-api-5xx` | ApiGateway → By Api Id → API của `rag-api` (stage `$default`) → **5xx** | Sum, 5 phút | ≥ 1 | Mọi lỗi phía server mà người dùng nhận được, kể cả lỗi Bedrock đã được code bắt và trả `502` |

Ở mục **Additional configuration**, chọn **Missing data treatment**: **Treat missing data as good (not breaching threshold)**. Không có request nghĩa là không có lỗi, nên alarm nên ở trạng thái OK thay vì Insufficient data.

Vì sao cần cả hai alarm lỗi: code bắt lỗi của Bedrock và trả `502` có thông báo thân thiện, nên với Lambda đó là một lần chạy thành công và metric Errors không tăng. Chỉ metric 5xx của API mới thấy lỗi này. Ngược lại, khi Lambda thiếu cấu hình hoặc bị timeout, cả hai alarm cùng báo.

{{% notice note %}}
**Cần bổ sung ảnh:** danh sách 3 alarm (`02-alarms.png`).
{{% /notice %}}
<!-- ![Ba alarm của hệ thống](/images/5-Workshop/5.7-Monitoring/02-alarms.png) -->

#### 3. Tạo dashboard

1. **CloudWatch** → **Dashboards** → **Create dashboard** → **Name**: `rag-dashboard`.
2. Thêm widget dạng **Line**:
   + Lambda `rag-query-handler`: **Invocations**, **Errors**, **Duration**, **Throttles**.
   + API `rag-api`: **Count**, **4xx**, **5xx**, **Latency**.
3. **Save dashboard**.

Dashboard nằm trong Free Tier của CloudWatch (3 dashboard đầu tiên miễn phí).

{{% notice note %}}
**Cần bổ sung ảnh:** dashboard `rag-dashboard` có số liệu từ các lần gọi API (`03-dashboard.png`).
{{% /notice %}}
<!-- ![Dashboard rag-dashboard](/images/5-Workshop/5.7-Monitoring/03-dashboard.png) -->

#### 4. Phân tích log bằng Logs Insights

Vì mỗi request được ghi thành một dòng JSON, CloudWatch Logs Insights tự nhận ra các trường như `event`, `latencyMs`, `sourceCount`. Vào **CloudWatch** → **Logs Insights**, chọn log group `/aws/lambda/rag-query-handler`, dán câu truy vấn rồi bấm **Run query**.

Số request, độ trễ trung bình, p90 và chậm nhất:

```
fields @timestamp, latencyMs
| filter event = "answered"
| stats count() as requests, avg(latencyMs) as avgMs, pct(latencyMs, 90) as p90Ms, max(latencyMs) as maxMs
```

Đếm lỗi theo loại:

```
fields @timestamp, event, errorCode, reason
| filter event in ["bedrock_error", "config_error", "rejected"]
| stats count() as total by event, errorCode
```

Thêm hai câu truy vấn khác (câu trả lời không có nguồn, độ trễ theo từng 5 phút) có trong `workshop-src/monitoring/logs-insights-queries.md`.

{{% notice note %}}
**Cần bổ sung ảnh:** kết quả câu truy vấn độ trễ (`04-logs-insights.png`).
{{% /notice %}}
<!-- ![Kết quả Logs Insights](/images/5-Workshop/5.7-Monitoring/04-logs-insights.png) -->

#### 5. Thử báo động bằng lỗi thật

Hai lần thử dưới đây cho thấy hai loại lỗi được phát hiện bởi hai alarm khác nhau.

**Lần 1: Lambda lỗi thật**

1. Lambda → **Configuration** → **Environment variables** → **Edit**, xóa trắng giá trị `KB_ID` (hoặc xóa hẳn biến này) → **Save**.
2. Gọi API 2–3 lần (bằng giao diện hoặc curl). API trả `500 Internal Server Error` vì code dừng lại khi thiếu cấu hình.
3. Chờ vài phút: `rag-lambda-errors` chuyển sang **In alarm** và email cảnh báo được gửi tới. `rag-api-5xx` cũng báo, vì người dùng nhận lỗi 500.

**Lần 2: lỗi Bedrock được xử lý**

1. Đặt `KB_ID` thành một giá trị sai (ví dụ `WRONGKB123`) → **Save**.
2. Gọi API 2–3 lần. API trả `502` với thông báo "Chưa tạo được câu trả lời lúc này…": code đã bắt lỗi từ Bedrock.
3. Lần này chỉ `rag-api-5xx` báo; `rag-lambda-errors` không đổi vì Lambda vẫn chạy xong bình thường.

**Khôi phục:** đặt lại `KB_ID` đúng, gọi API một lần để chắc chắn đã trả lời được, chờ khoảng 5–10 phút để các alarm trở về **OK**.

Kết quả khi làm Workshop này (ngày 30/11/2026, giờ Việt Nam):

- **Lần 1:** 02:55 xóa `KB_ID`, gọi API 3 lần đều nhận `500`. Chưa đầy 1 phút sau, cả `rag-lambda-errors` và `rag-api-5xx` chuyển sang **In alarm**, email cảnh báo được gửi tới.
- **Lần 2:** 03:11 đặt `KB_ID` sai, gọi API 3 lần đều nhận `502`. Khoảng 1 phút sau chỉ `rag-api-5xx` chuyển sang **In alarm**; `rag-lambda-errors` vẫn **OK** vì Lambda vẫn chạy xong.
- **Khôi phục:** đặt lại `KB_ID` đúng, API trả `200`, khoảng 6 phút sau `rag-api-5xx` về **OK** và gửi email báo đã ổn.

{{% notice note %}}
**Cần bổ sung ảnh:** lịch sử alarm chuyển từ ALARM về OK (`06-alarm-history.png`).
{{% /notice %}}
![Email cảnh báo SNS gửi khi rag-api-5xx chuyển sang ALARM (đã che Account ID và API ID)](/images/5-Workshop/5.7-Monitoring/05-alarm-email.png)
<!-- ![Lịch sử alarm ALARM về OK](/images/5-Workshop/5.7-Monitoring/06-alarm-history.png) -->

#### 6. Cảnh báo chi phí

AWS Budgets là lớp giám sát thứ tư: email khi chi phí thực tế hoặc dự báo vượt ngưỡng đã đặt (ví dụ 10 USD/tháng). Với ứng dụng gọi model AI, đây là cách phát hiện sớm khi có người gọi API quá nhiều.

#### Lỗi hay gặp

| Hiện tượng | Nguyên nhân và cách xử lý |
| --- | --- |
| Không nhận được email | Subscription chưa ở trạng thái Confirmed, hoặc email nằm trong thư mục Spam. |
| Alarm ở trạng thái Insufficient data | Chưa có request nào, hoặc chưa chọn Treat missing data as good. Gọi API vài lần là có dữ liệu. |
| Không thấy metric của API | Chọn **ApiGateway** → **By Api Id** (hoặc theo Api Id và Stage), đúng ID của `rag-api`. |
| Đã hết lỗi mà alarm vẫn ở **In alarm** rất lâu | Không có request mới thì điểm dữ liệu lỗi cũ vẫn là điểm gần nhất, nên alarm giữ nguyên trạng thái (lần thử đầu tiên của Workshop này giữ hơn 10 phút). Gọi API vài lần bằng câu hỏi bình thường; khi khung 5 phút chứa lỗi đã qua, alarm về **OK**. |

