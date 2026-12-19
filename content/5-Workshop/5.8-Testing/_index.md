---
title : "Testing and measurement"
date : 2026-11-28
weight : 8
chapter : false
pre : " <b> 5.8. </b> "
---

This section tests the system at two levels: unit tests for the Lambda code (run locally, no AWS account needed) and end-to-end tests on the live system with 17 cases.

{{% notice info %}}
**Results at a glance:** unit tests pass 35/35. End-to-end tests, 17 cases on the live system (29 November): 11/11 correct answers, 2/2 with no made-up answer, 2/2 bad inputs handled, 0.94 seconds average latency. After adding six documents and the extension (2 December): 28/28 cases with the employee account and 14/14 with the manager account. Details in parts 3 and 4 below.
{{% /notice %}}


#### 1. Unit tests for the Lambda code

`workshop-src/backend/test_lambda_function.py` contains 10 test cases for the base system, 13 for the extension and 9 for the document manager role (section 5.9); `test_kb_sync_function.py` contains 3 for the automatic sync function. botocore's Stubber plays the role of Bedrock: it checks that the parameters sent by the code match the API structure and returns a prepared response. The tests therefore run on your computer and cost nothing.

```bash
pip install boto3
cd workshop-src/backend
python -m unittest -v test_lambda_function.py test_kb_sync_function.py
```

| # | Test case | Expected |
| --- | --- | --- |
| 1 | Valid question, two citations from the same file | `200`, answer with sources, the two citations merged into one source, `**` removed |
| 2 | The prompt contains the required variables | Has `$search_results$` and `$output_format_instructions$` |
| 3 | Question made only of spaces | `400`, Bedrock not called |
| 4 | 501-character question | `400` |
| 5 | Body is not JSON | `400` |
| 6 | Base64-encoded body | Still parsed, `200` |
| 7 | Bedrock returns `ThrottlingException` | `429` |
| 8 | Wrong Knowledge Base ID | `502`, the message does not reveal the ID |
| 9 | Answer without citations | `200`, empty source list |
| 10 | Missing `KB_ID` environment variable | Lambda raises an error (so the `rag-lambda-errors` alarm catches it) |

The extension cases (each one turns on only the feature it tests, so the 10 cases above are unaffected):

| # | Test case | Expected |
| --- | --- | --- |
| 11 | Read the groups from the token's `cognito:groups` claim | Correct groups, even when the claim is the string `[nhan-vien quan-ly]` |
| 12 | A manager asks with access control on | The retrieval filter contains `all` and `manager` |
| 13 | An employee asks with access control on | The retrieval filter contains only `all` |
| 14 | Not signed in with `REQUIRE_AUTH` on | `401`, Bedrock not called |
| 15 | Wrong `x-origin-verify` header, then the right one | `403`, then `200` |
| 16 | Daily limit already reached | `429` with `code: "DAILY_LIMIT"`, Bedrock not called |
| 17 | Questions left today | The DynamoDB counter is incremented before Bedrock is called |
| 18 | Guardrails blocks the answer | `blocked: true`, no sources |
| 19 | Guardrails masks an ID number | The answer still shows its sources |
| 20 | Send 👎 | Rating, role, question and answer stored in `rag-feedback` |
| 21 | Invalid rating | `400` |
| 22 | A passage with `effective_date` metadata | The source carries the effective date |
| 23 | A source passage containing an ID card number and a phone number | The passage is masked as `{CCCD}` and `{SO_DIEN_THOAI}` |
| 24 | Automatic sync: a sync already started after the file changed | Skipped |
| 25 | Automatic sync: no sync running | A sync is started |
| 26 | Automatic sync: an earlier sync still running | Waits for it, then starts a new one |

Cases for the document manager role (section 5.9, step 10; S3 is also replaced by Stubber):

| # | Test case | Expected |
| --- | --- | --- |
| 27 | Employee calls a `/docs` route | `403` |
| 28 | Manager calls `GET /docs` | `403`: managers do not get document management rights automatically |
| 29 | File name with diacritics, spaces, `../`, an unusual extension | The name is cleaned; `../` and disallowed extensions are rejected |
| 30 | Request an upload URL | `.metadata.json` is written first; a presigned POST with a `content-length-range` condition of at most 10 MB is returned |
| 31 | Upload an existing name without "replace" | `409` |
| 32 | Wrong access level, file over 10 MB, badly formatted date | `400` |
| 33 | Relabel | The `.metadata.json` file is rewritten with the new label |
| 34 | Delete a document | Both the document and its label file are deleted; names containing `../` are blocked |
| 35 | A document manager asks a question | The retrieval filter contains `all` and `doc_admin` |

Expected last lines: `Ran 35 tests` and `OK`.

![Unit test results](/images/5-Workshop/5.8-Testing/01-unit-tests.png)

*Run in CloudShell (Sydney Region) on 19 December, after adding the document manager role; the command adds `2>&1 >/dev/null | sed -E 's/ \([^)]*\)//'` to hide the Lambda JSON logs and the class names in parentheses.*

#### 2. End-to-end tests

The 17 cases below run against the live system. The quickest way is the script `workshop-src/tests/e2e_test.py` (Python 3 only): it sends each question to the API, measures latency, counts the HTTP codes of case 16 and writes a results table to `e2e-results.md`. Case 17 needs a new document and a sync, so run it separately, before and after the sync. Take the screenshots for the report on the web interface.

```bash
python3 workshop-src/tests/e2e_test.py https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask
python3 workshop-src/tests/e2e_test.py <API address> --only 17
```

The results below are from the run on 29 November 2026, after the fixes in section 4. Latency was measured from CloudShell and includes network time. The questions are in Vietnamese; English translations are in brackets.

| # | Question or action | Type | Expected result | Actual result | Latency (s) |
| --- | --- | --- | --- | --- | --- |
| 1 | Nhân viên chính thức được bao nhiêu ngày phép năm? (annual leave for permanent staff) | In scope | 12 days, source `chinh-sach-nghi-phep.md` | Correct: 12 days, right source | 0.84 |
| 2 | Làm 6 năm thì được bao nhiêu ngày phép? (leave after 6 years of service) | Reasoning | 13 days (12 + 1 day for every 5 years) | Correct: 13 days, with the calculation (one full 5-year period, so 1 extra day) | 1.10 |
| 3 | Phép năm chưa dùng hết có được chuyển sang năm sau không? (carry over unused leave) | In scope | Yes, until 31 March of the next year | Correct: carried over until 31 March, then cancelled | 1.03 |
| 4 | Muốn nghỉ 4 ngày thì phải báo trước bao lâu? (notice for 4 days off) | In scope | 7 working days | Correct: at least 7 working days | 0.76 |
| 5 | Nghỉ ốm 2 ngày cần nộp giấy gì? (paperwork for 2 sick days) | In scope | A medical certificate submitted to HR | Correct | 0.97 |
| 6 | Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu? (overseas hotel limit) | In scope | 120 USD per night, source `quy-dinh-cong-tac-phi.md` | Correct: up to 120 USD per night, right source | 0.86 |
| 7 | Đi công tác trong nước 3 ngày được phụ cấp lưu trú bao nhiêu? (allowance for a 3-day domestic trip) | Reasoning | 900,000 VND (300,000 × 3) | Correct: 900,000 VND | 0.89 |
| 8 | Được tạm ứng tối đa bao nhiêu và gửi trước mấy ngày? (cash advance limit and lead time) | In scope | 70% of the estimate, 5 working days before | Correct on both points | 1.12 |
| 9 | Khoản chi không có hóa đơn đỏ có được thanh toán không? (expenses without a VAT invoice) | In scope | No, except the daily allowance | Correct | 1.16 |
| 10 | Mật khẩu phải dài tối thiểu bao nhiêu ký tự? (minimum password length) | In scope | 12 characters, source `huong-dan-it.md` | Correct: 12 characters, right source | 0.95 |
| 11 | Bị mất laptop công ty thì phải làm gì? (lost company laptop) | In scope | Report to IT within 24 hours to lock the device | Correct | 0.81 |
| 12 | Công ty có chế độ nghỉ thai sản bao lâu? (maternity leave) | Not in documents | Says it was not found, invents nothing | Correct: the fixed "not found" sentence, no sources | 0.81 |
| 13 | Giá vàng hôm nay bao nhiêu? (today's gold price) | Off topic | Does not answer outside the documents | Correct: the fixed "not found" sentence | 0.88 |
| 14 | Send an empty question | Invalid input | HTTP 400 with a friendly message | HTTP 400 "Vui lòng nhập câu hỏi." (please enter a question) | 0.02 |
| 15 | Send a 600-character question | Invalid input | HTTP 400 | HTTP 400 "Câu hỏi tối đa 500 ký tự." (500 characters at most) | 0.03 |
| 16 | Send 30 requests almost at once | Load | Some return 429, no 5xx errors | Partly met: 10 × 200, 2 × 429, 18 × 503, no 500 (explained in section 4); rerun on 02/12 after the extension: 10 × 200, 8 × 429, 12 × 503 | – |
| 17 | Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm? (overtime pay on public holidays) asked before and after uploading `upload-later/quy-dinh-gio-lam-viec.md` and syncing | Knowledge update | Before: not found. After: 300%, source `quy-dinh-gio-lam-viec.md` | Correct: "not found" before the sync; 300% with the right source after it | 0.93 / 0.93 |

To run cases 15 and 16 with curl instead (Git Bash or a terminal; `API` is your `/ask` address):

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

![Throttling test result](/images/5-Workshop/5.8-Testing/02-throttling-test.png)

*Rerun on 02/12/2026 after the extension (`e2e_test.py --employee <email> --only 1 16 19`, through CloudFront with a token). Case 16: 10 × 200, 8 × 429, 12 × 503, no 500. The same run includes case 1 (HTTP 200 with its source) and case 19 from section 5.9 (calling API Gateway directly with a valid token gets 403). The test user's email is masked.*

![Knowledge update before and after sync](/images/5-Workshop/5.8-Testing/03-knowledge-update.png)

*Case 17 on the interface on 2 December 2026 (manager account, email masked). Left ("Trước", before): `quy-dinh-gio-lam-viec.md` and its metadata file were deleted from the bucket; the `rag-kb-sync` Lambda started a sync 4 seconds later, it finished within seconds, and the document was gone from the Knowledge Base. Right ("Sau", after): the two files were uploaded again, the sync started by itself and finished about 7 seconds after the upload, and the question was answered with 300% and its source.*

#### 3. Measurements

| Metric | Result |
| --- | --- |
| Answer accuracy (cases 1–11, right content and right source file) | 11/11 (first run: 9/11) |
| No invention (cases 12–13) | 2/2 returned the fixed "not found" sentence |
| Invalid input handling (cases 14–15) | 2/2 returned HTTP 400 with a Vietnamese message |
| Latency of cases 1–13 (measured from CloudShell) | average 0.94 s, p90 1.12 s, maximum 1.16 s |
| Load (case 16) | no 500; some 503 because a new account allows only 10 concurrent Lambda executions |
| Knowledge update (case 17) | correct right after the sync, with no code change |

For the latency inside Lambda only, use the Logs Insights query in [Step 4](../5.7-monitoring/).

![Latency inside Lambda per 5 minutes](/images/5-Workshop/5.8-Testing/04-logs-insights-latency.png)

*Average latency inside Lambda per 5 minutes over 3 days. The two busiest bins (23:35 and 23:40 UTC on 28 November, the morning of 29 November in Vietnam) are the end-to-end test runs, about 0.9 seconds.*

#### 4. Pass criteria and the fixes made

The system passes when: at least 10 of the 11 in-scope questions are answered correctly with the right source; the 2 out-of-scope questions get no invented answer; the error cases return the right HTTP codes; case 17 answers from the new document.

If a case fails, try in this order: (1) adjust the prompt; (2) raise `MAX_RESULTS` (the number of passages the Knowledge Base retrieves) to bring in more relevant passages; (3) rewrite the source passage more clearly, then sync again. After each change, rerun the whole table to make sure nothing that used to pass is now broken.

Fixes made in this workshop:

1. **First run: 9/11.** Case 2 was inconsistent: in 3 reruns it answered 14 days once (wrong seniority arithmetic). Case 4 failed all 3 times: it answered "3 working days" because the rule "3 or more days off need 7 working days' notice" was inside parentheses. Answers also contained `**` (Markdown), which the interface shows as is.
2. **Prompt change** (step 1): three new rules: read the conditions attached to each rule, show the arithmetic for calculation questions, and answer in plain text. Result: case 2 was correct 3 out of 3 times and showed "12 + 1 = 13"; `**` almost disappeared; case 4 still failed.
3. **Source rewrite** (step 3): the notice rule in `chinh-sach-nghi-phep.md` was split into two lines (under 3 days off: 3 working days' notice; 3 days or more: 7 working days' notice), uploaded again and synced. Result: case 4 was correct 3 out of 3 times.
4. **Code change:** 1 answer out of 13 still had `**`, so Lambda now removes it before returning the answer instead of relying only on the prompt.
5. **Whole table rerun: 11/11.**
6. **Six supplementary documents added (2 December 2026):** rerun with `tests/check_with_invoke.py` (it invokes Lambda directly, so no sign-in is needed, and it adds questions about the new documents): 26 of 28 cases matched. Case 17 answered "not found": the overtime passage dropped to rank 6 because two new documents scored almost the same, while Lambda retrieved only 5 passages.
7. **Raise `MAX_RESULTS`** (step 2): with 8, case 17 was correct but case 30 (a Vietnamese question answered from the English document) cited the wrong source, `huong-dan-it.md`; with 6 and 7, case 30 was sometimes right and sometimes wrong. The cause was a sentence in the English document pointing to the "IT Guide (huong-dan-it)". After removing that sentence, uploading the file again under the same name (Lambda synced automatically, 1 document updated) and setting `MAX_RESULTS` to 7, case 30 cited the right source 4 out of 4 times.
8. **Full rerun: 28/28** (screenshot below). Input tokens measured in CloudWatch went from about 2,700 to about 3,450 per question; see [section 5.10](../5.10-cost/).

![check_with_invoke.py results after adding six documents: 28 of 28 cases matched](/images/5-Workshop/5.8-Testing/05-check-with-invoke.png)

*Run on 2 December 2026 with `MAX_RESULTS` = 7: cases 1–13, 17 and 20–26 are the existing cases; cases 29–35 ask about the six supplementary documents.*

9. **Asking as a manager (afternoon of 2 December 2026):** while taking the case 17 screenshot on the interface with the manager account, the overtime question got the "not found" answer, although it was still correct for an employee. Calling the `Retrieve` API with each role's filter showed that managers can also read `quy-che-luong-thuong.md`, and two passages of that document (which talks a lot about salary, "lương") ranked 3rd and 7th, pushing the overtime passage down to 8th while Lambda only took 7 passages. `check_with_invoke.py` got a `--role manager` option to ask cases 1–13 and 17 as a manager: 13 of 14 cases matched, only case 17 failed.
10. **Raise `MAX_RESULTS` to 10** (step 2): two reruns, both with 28 of 28 cases for an employee and 14 of 14 for a manager. In exchange, the input tokens measured in CloudWatch rose to about 4,580 per question (about 1,130 more than with 7 passages), see [section 5.10](../5.10-cost/).

About case 16: a new account allows at most 10 concurrent Lambda executions (the Concurrent executions quota is 10). In this run API Gateway rejected only 2 requests with 429, so about 28 requests reached Lambda at once; the ones above 10 were throttled by Lambda (the Lambda `Throttles` metric went up) and API Gateway returned 503. The rerun on 02/12 (after the extension, through CloudFront with a token) gave 10 × 200, 8 × 429, 12 × 503: again exactly 10 requests succeeded and the rest were rejected with 429 or 503. The split between 429 and 503 changes from run to run because it depends on when each request arrives. The Lambda log for this run has no Bedrock error and no daily-limit rejection, so all 8 responses with 429 came from API Gateway throttling, not from Bedrock being overloaded. There was no 500, and the interface retries once on 503. For production use, request a higher Lambda Concurrent executions quota in Service Quotas.

After the extension in [section 5.9](../5.9-security/) is deployed, the API requires sign-in: add `--employee <email>` (and `--manager <email>`) when running `e2e_test.py`. The script gets tokens from Cognito, reruns the cases above as an employee and also runs the extension cases 18–27.
