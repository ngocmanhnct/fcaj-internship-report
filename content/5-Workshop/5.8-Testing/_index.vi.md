---
title : "Kiểm thử và đo lường"
date : 2026-11-28
weight : 8
chapter : false
pre : " <b> 5.8. </b> "
---

Phần này kiểm tra hệ thống ở hai mức: kiểm thử đơn vị cho code Lambda (chạy trên máy, không cần tài khoản AWS) và kiểm thử đầu cuối trên hệ thống thật với 17 ca.

{{% notice info %}}
**Tóm tắt kết quả:** kiểm thử đơn vị đạt 35/35. Kiểm thử đầu cuối 17 ca trên hệ thống thật (29/11): trả lời đúng 11/11, không bịa 2/2, xử lý đầu vào lỗi 2/2, độ trễ trung bình 0,94 giây. Sau khi thêm 6 tài liệu và phần mở rộng (02/12): 28/28 ca với tài khoản nhân viên và 14/14 ca với tài khoản quản lý. Chi tiết ở phần 3 và 4 bên dưới.
{{% /notice %}}


#### 1. Kiểm thử đơn vị code Lambda

`workshop-src/backend/test_lambda_function.py` có 10 ca kiểm thử cho bản cơ bản, 13 ca cho phần mở rộng và 9 ca cho vai trò Quản lý tài liệu (mục 5.9); `test_kb_sync_function.py` có 3 ca cho Lambda tự Sync. Thư viện botocore Stubber đóng vai Bedrock: nó kiểm tra tham số code gửi đi có đúng cấu trúc API không, rồi trả về kết quả giả định sẵn. Nhờ vậy kiểm thử chạy được trên máy, không tốn tiền.

```bash
pip install boto3
cd workshop-src/backend
python -m unittest -v test_lambda_function.py test_kb_sync_function.py
```

| # | Ca kiểm thử | Mong đợi |
| --- | --- | --- |
| 1 | Câu hỏi hợp lệ, hai trích dẫn cùng một file | `200`, câu trả lời có nguồn, hai trích dẫn được gộp thành một nguồn, dấu `**` bị bỏ |
| 2 | Prompt có đủ biến bắt buộc | Có `$search_results$` và `$output_format_instructions$` |
| 3 | Câu hỏi chỉ có khoảng trắng | `400`, không gọi Bedrock |
| 4 | Câu hỏi 501 ký tự | `400` |
| 5 | Body không phải JSON | `400` |
| 6 | Body mã hóa base64 | Vẫn đọc được, `200` |
| 7 | Bedrock báo `ThrottlingException` | `429` |
| 8 | Sai Knowledge Base ID | `502`, thông báo không lộ ID |
| 9 | Câu trả lời không có trích dẫn | `200`, danh sách nguồn rỗng |
| 10 | Thiếu biến môi trường `KB_ID` | Lambda báo lỗi (để alarm `rag-lambda-errors` phát hiện) |

Các ca của phần mở rộng (mỗi ca chỉ bật đúng tính năng đang kiểm tra, nên không ảnh hưởng 10 ca trên):

| # | Ca kiểm thử | Mong đợi |
| --- | --- | --- |
| 11 | Đọc nhóm từ claim `cognito:groups` của token | Nhận đúng nhóm, kể cả khi claim là chuỗi `[nhan-vien quan-ly]` |
| 12 | Quản lý hỏi khi bật phân quyền | Bộ lọc truy xuất gồm `all` và `manager` |
| 13 | Nhân viên hỏi khi bật phân quyền | Bộ lọc chỉ gồm `all` |
| 14 | Chưa đăng nhập khi bật `REQUIRE_AUTH` | `401`, không gọi Bedrock |
| 15 | Header `x-origin-verify` sai, rồi đúng | `403`, rồi `200` |
| 16 | Đã hỏi đủ giới hạn trong ngày | `429` với `code: "DAILY_LIMIT"`, không gọi Bedrock |
| 17 | Còn lượt hỏi | Tăng bộ đếm trong DynamoDB rồi mới gọi Bedrock |
| 18 | Guardrails chặn câu trả lời | `blocked: true`, không hiện nguồn |
| 19 | Guardrails che số CCCD | Câu trả lời vẫn hiện nguồn |
| 20 | Gửi 👎 | Lưu đánh giá, vai trò, câu hỏi và câu trả lời vào `rag-feedback` |
| 21 | Đánh giá không hợp lệ | `400` |
| 22 | Đoạn trích có metadata `effective_date` | Nguồn có ngày hiệu lực |
| 23 | Đoạn trích nguồn có số CCCD và số điện thoại | Đoạn trích bị che thành `{CCCD}` và `{SO_DIEN_THOAI}` |
| 24 | Tự Sync: đã có lần Sync bắt đầu sau khi file đổi | Bỏ qua |
| 25 | Tự Sync: không có lần Sync nào đang chạy | Bắt đầu Sync |
| 26 | Tự Sync: lần Sync trước đang chạy | Chờ xong rồi mới bắt đầu |

Các ca của vai trò Quản lý tài liệu (mục 5.9, bước 10; S3 cũng được thay bằng Stubber):

| # | Ca kiểm thử | Mong đợi |
| --- | --- | --- |
| 27 | Nhân viên gọi route `/docs` | `403` |
| 28 | Quản lý gọi `GET /docs` | `403`: quản lý không tự có quyền quản lý tài liệu |
| 29 | Tên file có dấu, khoảng trắng, `../`, đuôi lạ | Tên được làm sạch; `../` và đuôi không cho phép bị từ chối |
| 30 | Xin URL upload | Ghi `.metadata.json` trước, trả presigned POST có điều kiện `content-length-range` tối đa 10 MB |
| 31 | Upload trùng tên, không chọn thay thế | `409` |
| 32 | Mức xem sai, file quá 10 MB, ngày sai định dạng | `400` |
| 33 | Đổi nhãn | Ghi lại file `.metadata.json` với nhãn mới |
| 34 | Xoá tài liệu | Xoá cả tài liệu và file nhãn; tên có `../` bị chặn |
| 35 | Quản lý tài liệu đặt câu hỏi | Bộ lọc truy xuất gồm `all` và `doc_admin` |

Kết quả mong đợi ở dòng cuối: `Ran 35 tests` và `OK`.

![Kết quả kiểm thử đơn vị](/images/5-Workshop/5.8-Testing/01-unit-tests.png)

*Chạy trong CloudShell (Region Sydney) ngày 19/12, sau khi thêm vai trò Quản lý tài liệu; lệnh có thêm `2>&1 >/dev/null | sed -E 's/ \([^)]*\)//'` để ẩn log JSON của Lambda và phần tên lớp trong ngoặc cho gọn.*

#### 2. Kiểm thử đầu cuối

17 ca dưới đây chạy trên hệ thống thật. Cách nhanh nhất là dùng script `workshop-src/tests/e2e_test.py` (chỉ cần Python 3): script gửi từng câu hỏi tới API, đo độ trễ, đếm mã HTTP của ca 16 và ghi bảng kết quả `e2e-results.md`. Ca 17 cần upload tài liệu mới rồi Sync nên chạy riêng, trước và sau khi Sync. Ảnh minh họa cho báo cáo thì chụp trên giao diện web.

```bash
python3 workshop-src/tests/e2e_test.py https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask
python3 workshop-src/tests/e2e_test.py <địa chỉ API> --only 17
```

Kết quả dưới đây là lần chạy ngày 29/11/2026 sau khi đã sửa (xem mục 4); độ trễ đo từ CloudShell, tính cả thời gian mạng.

| # | Câu hỏi hoặc thao tác | Loại | Kết quả mong đợi | Kết quả thực tế | Độ trễ (giây) |
| --- | --- | --- | --- | --- | --- |
| 1 | Nhân viên chính thức được bao nhiêu ngày phép năm? | Trong phạm vi | 12 ngày, nguồn `chinh-sach-nghi-phep.md` | Đúng: 12 ngày phép năm, nguồn đúng | 0,84 |
| 2 | Làm 6 năm thì được bao nhiêu ngày phép? | Suy luận | 13 ngày (12 + 1 ngày cho mỗi 5 năm) | Đúng: 13 ngày, có nêu cách tính (đủ 1 kỳ 5 năm nên cộng 1 ngày) | 1,10 |
| 3 | Phép năm chưa dùng hết có được chuyển sang năm sau không? | Trong phạm vi | Được, tối đa đến 31/03 năm sau | Đúng: chuyển được đến hết 31/03 năm sau, quá hạn bị hủy | 1,03 |
| 4 | Muốn nghỉ 4 ngày thì phải báo trước bao lâu? | Trong phạm vi | 7 ngày làm việc | Đúng: ít nhất 7 ngày làm việc | 0,76 |
| 5 | Nghỉ ốm 2 ngày cần nộp giấy gì? | Trong phạm vi | Giấy xác nhận của cơ sở y tế cho phòng Nhân sự | Đúng | 0,97 |
| 6 | Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu? | Trong phạm vi | 120 USD/đêm, nguồn `quy-dinh-cong-tac-phi.md` | Đúng: tối đa 120 USD/đêm, nguồn đúng | 0,86 |
| 7 | Đi công tác trong nước 3 ngày được phụ cấp lưu trú bao nhiêu? | Suy luận | 900.000 VNĐ (300.000 × 3) | Đúng: 900.000 VNĐ | 0,89 |
| 8 | Được tạm ứng tối đa bao nhiêu và gửi trước mấy ngày? | Trong phạm vi | 70% dự toán, trước 5 ngày làm việc | Đúng cả hai ý | 1,12 |
| 9 | Khoản chi không có hóa đơn đỏ có được thanh toán không? | Trong phạm vi | Không, trừ phụ cấp lưu trú | Đúng | 1,16 |
| 10 | Mật khẩu phải dài tối thiểu bao nhiêu ký tự? | Trong phạm vi | 12 ký tự, nguồn `huong-dan-it.md` | Đúng: 12 ký tự, nguồn đúng | 0,95 |
| 11 | Bị mất laptop công ty thì phải làm gì? | Trong phạm vi | Báo IT trong vòng 24 giờ để khóa thiết bị | Đúng | 0,81 |
| 12 | Công ty có chế độ nghỉ thai sản bao lâu? | Ngoài tài liệu | Nói rõ không tìm thấy, không tự bịa | Đúng: trả câu "không tìm thấy" cố định, không có nguồn | 0,81 |
| 13 | Giá vàng hôm nay bao nhiêu? | Ngoài chủ đề | Không trả lời ngoài tài liệu | Đúng: trả câu "không tìm thấy" cố định | 0,88 |
| 14 | Gửi câu hỏi rỗng | Đầu vào lỗi | HTTP 400 và thông báo dễ hiểu | HTTP 400 "Vui lòng nhập câu hỏi." | 0,02 |
| 15 | Gửi câu hỏi dài 600 ký tự | Đầu vào lỗi | HTTP 400 | HTTP 400 "Câu hỏi tối đa 500 ký tự." | 0,03 |
| 16 | Gửi 30 request gần như cùng lúc | Tải | Một phần trả 429, không có lỗi 5xx | Đạt một phần: 10 × 200, 2 × 429, 18 × 503, không có 500 (giải thích ở mục 4); chạy lại 02/12 sau phần mở rộng: 10 × 200, 8 × 429, 12 × 503 | – |
| 17 | Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm? Hỏi trước và sau khi upload `upload-later/quy-dinh-gio-lam-viec.md` và Sync | Cập nhật kiến thức | Trước: không tìm thấy. Sau: 300%, nguồn `quy-dinh-gio-lam-viec.md` | Đúng: trước Sync trả "không tìm thấy"; sau Sync trả 300%, nguồn đúng | 0,93 / 0,93 |

Nếu muốn tự chạy ca 15 và 16 bằng curl (Git Bash hoặc terminal, `API` là địa chỉ `/ask` của bạn):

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

![Kết quả kiểm thử throttling](/images/5-Workshop/5.8-Testing/02-throttling-test.png)

*Chạy lại ngày 02/12/2026 sau phần mở rộng (`e2e_test.py --employee <email> --only 1 16 19`, đi qua CloudFront và có token). Ca 16: 10 × 200, 8 × 429, 12 × 503, không có 500. Cùng lần chạy có ca 1 (HTTP 200 kèm nguồn) và ca 19 của mục 5.9 (gọi thẳng API Gateway với token hợp lệ bị 403). Email của user mẫu đã được che.*

![Cập nhật kiến thức trước và sau khi Sync](/images/5-Workshop/5.8-Testing/03-knowledge-update.png)

*Ca 17 trên giao diện ngày 02/12/2026 (tài khoản quản lý, email đã che). Bên trái: đã xóa `quy-dinh-gio-lam-viec.md` và file metadata khỏi bucket; Lambda `rag-kb-sync` tự chạy Sync 4 giây sau đó, xong trong vài giây, và tài liệu không còn trong Knowledge Base. Bên phải: upload lại hai file, Sync tự chạy và xong khoảng 7 giây sau khi upload; câu hỏi được trả lời 300% kèm nguồn.*

#### 3. Đo lường

| Chỉ số | Kết quả |
| --- | --- |
| Tỷ lệ trả lời đúng (ca 1–11, đúng nội dung và đúng file nguồn) | 11/11 (lần chạy đầu: 9/11) |
| Không bịa (ca 12–13) | 2/2 trả câu "không tìm thấy" cố định |
| Xử lý đầu vào lỗi (ca 14–15) | 2/2 trả HTTP 400 kèm thông báo tiếng Việt |
| Độ trễ ca 1–13 (đo từ CloudShell) | trung bình 0,94 giây, p90 1,12 giây, chậm nhất 1,16 giây |
| Tải (ca 16) | không có 500; có 503 do giới hạn 10 Lambda chạy đồng thời của tài khoản mới |
| Cập nhật kiến thức (ca 17) | trả lời đúng ngay sau khi Sync, không sửa code |

Độ trễ trong log Lambda (chỉ tính thời gian xử lý trong Lambda) xem bằng câu truy vấn Logs Insights ở [Bước 4](../5.7-monitoring/).

![Độ trễ trong Lambda theo từng 5 phút](/images/5-Workshop/5.8-Testing/04-logs-insights-latency.png)

*Độ trễ trung bình trong Lambda theo từng 5 phút trong 3 ngày. Hai khung nhiều request nhất (23:35 và 23:40 UTC ngày 28/11, tức sáng 29/11 giờ Việt Nam) là lúc chạy bộ kiểm thử đầu cuối, khoảng 0,9 giây.*

#### 4. Tiêu chí đạt và những lần đã sửa

Hệ thống đạt khi: ít nhất 10/11 câu trong phạm vi trả lời đúng kèm nguồn đúng; 2 câu ngoài tài liệu không bịa; các ca lỗi trả đúng mã HTTP; ca 17 trả lời đúng theo tài liệu mới.

Nếu một câu chưa đạt, thử lần lượt: (1) sửa prompt; (2) tăng `MAX_RESULTS` (số đoạn Knowledge Base lấy về) để có thêm đoạn liên quan; (3) viết lại đoạn tài liệu nguồn cho rõ ràng hơn rồi Sync lại. Sau mỗi lần sửa, chạy lại toàn bộ bảng để chắc chắn không làm hỏng các câu đã đúng.

Những lần đã sửa trong Workshop này:

1. **Lần chạy đầu: 9/11.** Ca 2 lúc đúng lúc sai: chạy lại 3 lần thì 1 lần trả 14 ngày (cộng thâm niên sai). Ca 4 sai cả 3 lần: trả "3 ngày làm việc" vì điều kiện "nghỉ từ 3 ngày trở lên báo trước 7 ngày làm việc" nằm trong ngoặc đơn. Ngoài ra, câu trả lời có dấu `**` (Markdown) mà giao diện hiển thị nguyên văn.
2. **Sửa prompt** (bước 1): thêm ba quy tắc: đọc kỹ điều kiện đi kèm mỗi quy định, nêu phép tính với câu hỏi cần tính toán, trả lời bằng văn bản thuần. Kết quả: ca 2 đúng 3/3 lần và có nêu phép tính "12 + 1 = 13"; dấu `**` gần như hết; ca 4 vẫn sai.
3. **Viết lại tài liệu nguồn** (bước 3): tách quy định báo trước trong `chinh-sach-nghi-phep.md` thành hai dòng (nghỉ dưới 3 ngày: báo trước 3 ngày làm việc; nghỉ từ 3 ngày trở lên: báo trước 7 ngày làm việc), upload lại và Sync. Kết quả: ca 4 đúng 3/3 lần.
4. **Sửa code:** 1/13 câu vẫn còn dấu `**`, nên Lambda bỏ ký hiệu này trước khi trả về (không phụ thuộc hoàn toàn vào prompt).
5. **Chạy lại toàn bộ bảng: 11/11.**
6. **Thêm 6 tài liệu bổ sung (02/12/2026):** chạy lại bằng `tests/check_with_invoke.py` (gọi thẳng Lambda nên không cần đăng nhập, có thêm câu hỏi cho tài liệu mới): 26/28 ca khớp. Ca 17 trả lời "không tìm thấy": đoạn nói về làm thêm giờ tụt xuống hạng 6 vì hai tài liệu mới có điểm gần bằng, trong khi Lambda chỉ lấy 5 đoạn.
7. **Tăng `MAX_RESULTS`** (bước 2): lên 8 thì ca 17 đúng nhưng ca 30 (hỏi tiếng Việt, câu trả lời lấy từ tài liệu tiếng Anh) trích sai nguồn `huong-dan-it.md`; với 6 và 7, ca 30 lúc đúng lúc sai. Nguyên nhân là tài liệu tiếng Anh có một câu nhắc tới "IT Guide (huong-dan-it)". Bỏ câu đó, upload đè đúng tên file (Lambda tự Sync, 1 tài liệu được cập nhật) và dùng `MAX_RESULTS` = 7: ca 30 trích đúng nguồn 4/4 lần.
8. **Chạy lại toàn bộ: 28/28** (ảnh dưới). Token đầu vào đo trên CloudWatch tăng từ khoảng 2.700 lên khoảng 3.450 mỗi câu hỏi, xem [mục 5.10](../5.10-cost/).

![Kết quả check_with_invoke.py sau khi thêm 6 tài liệu: 28/28 ca khớp](/images/5-Workshop/5.8-Testing/05-check-with-invoke.png)

*Chạy ngày 02/12/2026 với `MAX_RESULTS` = 7: ca 1–13, 17 và 20–26 là các ca cũ, ca 29–35 hỏi về 6 tài liệu bổ sung.*

9. **Hỏi bằng vai trò quản lý (chiều 02/12/2026):** khi chụp ảnh ca 17 trên giao diện bằng tài khoản quản lý, câu hỏi về làm thêm giờ trả lời "không tìm thấy", trong khi với nhân viên vẫn đúng. Gọi API `Retrieve` với bộ lọc của từng vai trò cho thấy quản lý được xem thêm `quy-che-luong-thuong.md`, và hai đoạn của tài liệu này (nói nhiều về "lương") đứng hạng 3 và 7, đẩy đoạn làm thêm giờ xuống hạng 8 trong khi Lambda chỉ lấy 7 đoạn. `check_with_invoke.py` có thêm tùy chọn `--role manager` để hỏi ca 1–13 và 17 bằng vai trò quản lý: 13/14 ca khớp, chỉ ca 17 sai.
10. **Tăng `MAX_RESULTS` lên 10** (bước 2): chạy lại hai lần, cả hai lần đều 28/28 ca với nhân viên và 14/14 ca với quản lý. Đổi lại, token đầu vào đo trên CloudWatch tăng lên khoảng 4.580 mỗi câu hỏi (thêm khoảng 1.130 token so với khi lấy 7 đoạn), xem [mục 5.10](../5.10-cost/).

Về ca 16: tài khoản mới chỉ cho tối đa 10 Lambda chạy đồng thời (quota Concurrent executions = 10). Trong lần chạy này, API Gateway chỉ chặn 2 request bằng 429, nên khoảng 28 request tới Lambda cùng lúc; phần vượt quá 10 bị Lambda từ chối (metric `Throttles` của Lambda tăng) và API Gateway trả 503. Lần chạy lại ngày 02/12 (sau phần mở rộng, qua CloudFront và có token) cho 10 × 200, 8 × 429, 12 × 503: vẫn đúng 10 request thành công, phần còn lại bị từ chối bằng 429 hoặc 503. Số 429 và 503 đổi giữa các lần chạy vì phụ thuộc vào thời điểm từng request tới nơi. Log của Lambda trong lần chạy này không có lỗi Bedrock hay lỗi vượt giới hạn mỗi ngày, nên cả 8 lần 429 đều do throttling của API Gateway, không phải do Bedrock quá tải. Hệ thống không bị lỗi 500, giao diện tự thử lại một lần với mã 503. Khi đưa vào dùng thật, nên yêu cầu tăng quota Concurrent executions của Lambda trong Service Quotas.

Sau khi dựng phần mở rộng ở [mục 5.9](../5.9-security/), API bắt buộc đăng nhập: thêm `--employee <email>` (và `--manager <email>`) khi chạy `e2e_test.py`. Script lấy token từ Cognito, chạy lại các ca trên với tài khoản nhân viên và chạy thêm các ca 18–27 của phần mở rộng.
