---
title : "Testing and measurement"
date : 2026-11-28
weight : 8
chapter : false
pre : " <b> 5.8. </b> "
---

This section tests the system at two levels: unit tests for the Lambda code (run locally, no AWS account needed) and end-to-end tests on the live system with 17 cases.

#### 1. Unit tests for the Lambda code

`workshop-src/backend/test_lambda_function.py` contains 10 test cases. botocore's Stubber plays the role of Bedrock: it checks that the parameters sent by the code match the API structure and returns a prepared response. The tests therefore run on your computer and cost nothing.

```bash
pip install boto3
cd workshop-src/backend
python -m unittest -v test_lambda_function.py
```

| # | Test case | Expected |
| --- | --- | --- |
| 1 | Valid question, two citations from the same file | `200`, answer with sources, the two citations merged into one source |
| 2 | The prompt contains the required variables | Has `$search_results$` and `$output_format_instructions$` |
| 3 | Question made only of spaces | `400`, Bedrock not called |
| 4 | 501-character question | `400` |
| 5 | Body is not JSON | `400` |
| 6 | Base64-encoded body | Still parsed, `200` |
| 7 | Bedrock returns `ThrottlingException` | `429` |
| 8 | Wrong Knowledge Base ID | `502`, the message does not reveal the ID |
| 9 | Answer without citations | `200`, empty source list |
| 10 | Missing `KB_ID` environment variable | Lambda raises an error (so the `rag-lambda-errors` alarm catches it) |

Expected last lines: `Ran 10 tests` and `OK`.

{{% notice note %}}
**Screenshot to add:** the unit test run on your computer (`01-unit-tests.png`).
{{% /notice %}}
<!-- ![Unit test results](/images/5-Workshop/5.8-Testing/01-unit-tests.png) -->

#### 2. End-to-end tests

Run the 17 cases on the live interface (cases 14–16 use curl because the interface already blocks empty and overly long questions). Record the actual result and the latency of each case. The questions are in Vietnamese; English translations are in brackets.

| # | Question or action | Type | Expected result | Actual result | Latency (s) |
| --- | --- | --- | --- | --- | --- |
| 1 | Nhân viên chính thức được bao nhiêu ngày phép năm? (annual leave for permanent staff) | In scope | 12 days, source `chinh-sach-nghi-phep.md` | Not run yet | – |
| 2 | Làm 6 năm thì được bao nhiêu ngày phép? (leave after 6 years of service) | Reasoning | 13 days (12 + 1 day for every 5 years) | Not run yet | – |
| 3 | Phép năm chưa dùng hết có được chuyển sang năm sau không? (carry over unused leave) | In scope | Yes, until 31 March of the next year | Not run yet | – |
| 4 | Muốn nghỉ 4 ngày thì phải báo trước bao lâu? (notice for 4 days off) | In scope | 7 working days | Not run yet | – |
| 5 | Nghỉ ốm 2 ngày cần nộp giấy gì? (paperwork for 2 sick days) | In scope | A medical certificate submitted to HR | Not run yet | – |
| 6 | Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu? (overseas hotel limit) | In scope | 120 USD per night, source `quy-dinh-cong-tac-phi.md` | Not run yet | – |
| 7 | Đi công tác trong nước 3 ngày được phụ cấp lưu trú bao nhiêu? (allowance for a 3-day domestic trip) | Reasoning | 900,000 VND (300,000 × 3) | Not run yet | – |
| 8 | Được tạm ứng tối đa bao nhiêu và gửi trước mấy ngày? (cash advance limit and lead time) | In scope | 70% of the estimate, 5 working days before | Not run yet | – |
| 9 | Khoản chi không có hóa đơn đỏ có được thanh toán không? (expenses without a VAT invoice) | In scope | No, except the daily allowance | Not run yet | – |
| 10 | Mật khẩu phải dài tối thiểu bao nhiêu ký tự? (minimum password length) | In scope | 12 characters, changed every 90 days, source `huong-dan-it.md` | Not run yet | – |
| 11 | Bị mất laptop công ty thì phải làm gì? (lost company laptop) | In scope | Report to IT within 24 hours to lock the device | Not run yet | – |
| 12 | Công ty có chế độ nghỉ thai sản bao lâu? (maternity leave) | Not in documents | Says it was not found, invents nothing | Not run yet | – |
| 13 | Giá vàng hôm nay bao nhiêu? (today's gold price) | Off topic | Does not answer outside the documents | Not run yet | – |
| 14 | Send an empty question (curl) | Invalid input | HTTP 400 with a friendly message | Not run yet | – |
| 15 | Send a 600-character question (curl) | Invalid input | HTTP 400 | Not run yet | – |
| 16 | Send 30 requests almost at once (curl) | Load | Some return 429, no 5xx errors | Not run yet | – |
| 17 | Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm? (overtime pay on public holidays) asked before and after uploading `upload-later/quy-dinh-gio-lam-viec.md` and syncing | Knowledge update | Before: not found. After: 300%, source `quy-dinh-gio-lam-viec.md` | Not run yet | – |

Commands for cases 15 and 16 (Git Bash or a terminal; `API` is your `/ask` address):

```bash
API="https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask"

# Case 15: 600-character question, expect HTTP 400
Q=$(printf 'a%.0s' $(seq 1 600))
curl -s -i -X POST "$API" -H "Content-Type: application/json" -d "{\"question\": \"$Q\"}"

# Case 16: 30 requests almost at once, count how often each HTTP code appears
for i in $(seq 1 30); do
  curl -s -o /dev/null -w "%{http_code}\n" -X POST "$API" \
    -H "Content-Type: application/json" -d '{"question": "Phép năm có bao nhiêu ngày?"}' &
done | sort | uniq -c
```

{{% notice note %}}
**Screenshots to add:** the result of case 16 (counts of 200 and 429) (`02-throttling-test.png`); the two answers before and after the document update in case 17 (`03-knowledge-update.png`).
{{% /notice %}}
<!-- ![Throttling test result](/images/5-Workshop/5.8-Testing/02-throttling-test.png) -->
<!-- ![Knowledge update before and after sync](/images/5-Workshop/5.8-Testing/03-knowledge-update.png) -->

#### 3. Measurements

+ **Latency:** from the Lambda JSON logs with the Logs Insights query in [Step 4](../5.7-monitoring/): average, p90 and maximum.
+ **Answer accuracy:** how many of cases 1–11 are answered correctly with the right source file, out of 11.
+ **No invention:** cases 12–13 give no information beyond the documents.
+ **Error handling:** cases 14–16 return the right HTTP codes.

{{% notice note %}}
**To add:** the measured results: correct answers out of 11, average, p90 and maximum latency (seconds), the counts of 200 and 429 in case 16, with a screenshot of the Logs Insights result.
{{% /notice %}}

#### 4. Pass criteria and what to do if a case fails

The system passes when: at least 10 of the 11 in-scope questions are answered correctly with the right source; the 2 out-of-scope questions get no invented answer; the error cases return the right HTTP codes; case 17 answers from the new document.

If a case fails, try in this order:

1. Adjust the prompt to stress that only the documents may be used.
2. Raise `MAX_RESULTS` from 5 to 8 so the Knowledge Base retrieves more passages.
3. Rewrite the source passage more clearly, then sync again.

After each change, rerun the whole table to make sure nothing that used to pass is now broken.

{{% notice note %}}
**To add:** any fixes you made: which case failed, what you changed, and the result afterwards.
{{% /notice %}}
