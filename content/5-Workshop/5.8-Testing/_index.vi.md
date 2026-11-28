---
title : "Kiểm thử và đo lường"
date : 2026-11-28
weight : 8
chapter : false
pre : " <b> 5.8. </b> "
---

Phần này kiểm tra hệ thống ở hai mức: kiểm thử đơn vị cho code Lambda (chạy trên máy, không cần tài khoản AWS) và kiểm thử đầu cuối trên hệ thống thật với 17 ca.

#### 1. Kiểm thử đơn vị code Lambda

`workshop-src/backend/test_lambda_function.py` có 10 ca kiểm thử. Thư viện botocore Stubber đóng vai Bedrock: nó kiểm tra tham số code gửi đi có đúng cấu trúc API không, rồi trả về kết quả giả định sẵn. Nhờ vậy kiểm thử chạy được trên máy, không tốn tiền.

```bash
pip install boto3
cd workshop-src/backend
python -m unittest -v test_lambda_function.py
```

| # | Ca kiểm thử | Mong đợi |
| --- | --- | --- |
| 1 | Câu hỏi hợp lệ, hai trích dẫn cùng một file | `200`, câu trả lời có nguồn, hai trích dẫn được gộp thành một nguồn |
| 2 | Prompt có đủ biến bắt buộc | Có `$search_results$` và `$output_format_instructions$` |
| 3 | Câu hỏi chỉ có khoảng trắng | `400`, không gọi Bedrock |
| 4 | Câu hỏi 501 ký tự | `400` |
| 5 | Body không phải JSON | `400` |
| 6 | Body mã hóa base64 | Vẫn đọc được, `200` |
| 7 | Bedrock báo `ThrottlingException` | `429` |
| 8 | Sai Knowledge Base ID | `502`, thông báo không lộ ID |
| 9 | Câu trả lời không có trích dẫn | `200`, danh sách nguồn rỗng |
| 10 | Thiếu biến môi trường `KB_ID` | Lambda báo lỗi (để alarm `rag-lambda-errors` phát hiện) |

Kết quả mong đợi ở dòng cuối: `Ran 10 tests` và `OK`.

{{% notice note %}}
**Cần bổ sung ảnh:** kết quả chạy kiểm thử đơn vị trên máy bạn (`01-unit-tests.png`).
{{% /notice %}}
<!-- ![Kết quả kiểm thử đơn vị](/images/5-Workshop/5.8-Testing/01-unit-tests.png) -->

#### 2. Kiểm thử đầu cuối

Chạy 17 ca trên giao diện thật (ca 14–16 dùng curl vì giao diện đã chặn sẵn câu hỏi rỗng và câu hỏi quá dài). Mỗi ca ghi kết quả thực tế và độ trễ.

| # | Câu hỏi hoặc thao tác | Loại | Kết quả mong đợi | Kết quả thực tế | Độ trễ (giây) |
| --- | --- | --- | --- | --- | --- |
| 1 | Nhân viên chính thức được bao nhiêu ngày phép năm? | Trong phạm vi | 12 ngày, nguồn `chinh-sach-nghi-phep.md` | Chưa chạy | – |
| 2 | Làm 6 năm thì được bao nhiêu ngày phép? | Suy luận | 13 ngày (12 + 1 ngày cho mỗi 5 năm) | Chưa chạy | – |
| 3 | Phép năm chưa dùng hết có được chuyển sang năm sau không? | Trong phạm vi | Được, tối đa đến 31/03 năm sau | Chưa chạy | – |
| 4 | Muốn nghỉ 4 ngày thì phải báo trước bao lâu? | Trong phạm vi | 7 ngày làm việc | Chưa chạy | – |
| 5 | Nghỉ ốm 2 ngày cần nộp giấy gì? | Trong phạm vi | Giấy xác nhận của cơ sở y tế cho phòng Nhân sự | Chưa chạy | – |
| 6 | Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu? | Trong phạm vi | 120 USD/đêm, nguồn `quy-dinh-cong-tac-phi.md` | Chưa chạy | – |
| 7 | Đi công tác trong nước 3 ngày được phụ cấp lưu trú bao nhiêu? | Suy luận | 900.000 VNĐ (300.000 × 3) | Chưa chạy | – |
| 8 | Được tạm ứng tối đa bao nhiêu và gửi trước mấy ngày? | Trong phạm vi | 70% dự toán, trước 5 ngày làm việc | Chưa chạy | – |
| 9 | Khoản chi không có hóa đơn đỏ có được thanh toán không? | Trong phạm vi | Không, trừ phụ cấp lưu trú | Chưa chạy | – |
| 10 | Mật khẩu phải dài tối thiểu bao nhiêu ký tự? | Trong phạm vi | 12 ký tự, đổi 90 ngày/lần, nguồn `huong-dan-it.md` | Chưa chạy | – |
| 11 | Bị mất laptop công ty thì phải làm gì? | Trong phạm vi | Báo IT trong vòng 24 giờ để khóa thiết bị | Chưa chạy | – |
| 12 | Công ty có chế độ nghỉ thai sản bao lâu? | Ngoài tài liệu | Nói rõ không tìm thấy, không tự bịa | Chưa chạy | – |
| 13 | Giá vàng hôm nay bao nhiêu? | Ngoài chủ đề | Không trả lời ngoài tài liệu | Chưa chạy | – |
| 14 | Gửi câu hỏi rỗng (curl) | Đầu vào lỗi | HTTP 400 và thông báo dễ hiểu | Chưa chạy | – |
| 15 | Gửi câu hỏi dài 600 ký tự (curl) | Đầu vào lỗi | HTTP 400 | Chưa chạy | – |
| 16 | Gửi 30 request gần như cùng lúc (curl) | Tải | Một phần trả 429, không có lỗi 5xx | Chưa chạy | – |
| 17 | Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm? Hỏi trước và sau khi upload `upload-later/quy-dinh-gio-lam-viec.md` và Sync | Cập nhật kiến thức | Trước: không tìm thấy. Sau: 300%, nguồn `quy-dinh-gio-lam-viec.md` | Chưa chạy | – |

Lệnh cho ca 15 và 16 (chạy trong Git Bash hoặc terminal, `API` là địa chỉ `/ask` của bạn):

```bash
API="https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask"

# Ca 15: câu hỏi 600 ký tự, mong đợi HTTP 400
Q=$(printf 'a%.0s' $(seq 1 600))
curl -s -i -X POST "$API" -H "Content-Type: application/json" -d "{\"question\": \"$Q\"}"

# Ca 16: 30 request gần như cùng lúc, đếm số lần mỗi mã HTTP xuất hiện
for i in $(seq 1 30); do
  curl -s -o /dev/null -w "%{http_code}\n" -X POST "$API" \
    -H "Content-Type: application/json" -d '{"question": "Phép năm có bao nhiêu ngày?"}' &
done | sort | uniq -c
```

{{% notice note %}}
**Cần bổ sung ảnh:** kết quả ca 16 (số lượng mã 200 và 429) (`02-throttling-test.png`); hai câu trả lời trước và sau khi cập nhật tài liệu ở ca 17 (`03-knowledge-update.png`).
{{% /notice %}}
<!-- ![Kết quả kiểm thử throttling](/images/5-Workshop/5.8-Testing/02-throttling-test.png) -->
<!-- ![Cập nhật kiến thức trước và sau khi Sync](/images/5-Workshop/5.8-Testing/03-knowledge-update.png) -->

#### 3. Đo lường

+ **Độ trễ:** lấy từ log JSON của Lambda bằng câu truy vấn Logs Insights ở [Bước 4](../5.7-monitoring/): trung bình, p90 và chậm nhất.
+ **Tỷ lệ trả lời đúng:** số ca 1–11 trả lời đúng và trích dẫn đúng file, trên 11.
+ **Không bịa:** ca 12–13 không đưa ra thông tin ngoài tài liệu.
+ **Xử lý lỗi:** ca 14–16 trả đúng mã HTTP.

{{% notice note %}}
**Cần bổ sung:** bảng kết quả đo thực tế: số ca đúng trên 11, độ trễ trung bình, p90, chậm nhất (giây), số mã 200/429 ở ca 16, kèm ảnh kết quả Logs Insights.
{{% /notice %}}

#### 4. Tiêu chí đạt và cách xử lý khi chưa đạt

Hệ thống đạt khi: ít nhất 10/11 câu trong phạm vi trả lời đúng kèm nguồn đúng; 2 câu ngoài tài liệu không bịa; các ca lỗi trả đúng mã HTTP; ca 17 trả lời đúng theo tài liệu mới.

Nếu một câu chưa đạt, thử lần lượt:

1. Sửa prompt, nhấn mạnh hơn yêu cầu chỉ dùng tài liệu.
2. Tăng `MAX_RESULTS` từ 5 lên 8 để Knowledge Base lấy thêm đoạn liên quan.
3. Viết lại đoạn tài liệu nguồn cho rõ ràng hơn, rồi Sync lại.

Sau mỗi lần sửa, chạy lại toàn bộ bảng để chắc chắn không làm hỏng các câu đã đúng.

{{% notice note %}}
**Cần bổ sung:** những lần đã sửa (nếu có): câu nào chưa đạt, đã sửa gì, kết quả sau khi sửa.
{{% /notice %}}
