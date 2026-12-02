---
title : "Extension: security and operations"
date : 2026-11-29
weight : 9
chapter : false
pre : " <b> 5.9. </b> "
---

The system built in sections 5.4–5.8 answers correctly, but it is not yet safe enough for a real company: anyone with the API address can call it, everyone can read every document, and nothing blocks prompt injection or hides personal data. This section addresses each risk in turn, and each risk has a test case that proves the fix.

#### Risks and mitigations

| # | Risk | If ignored | Mitigation in this workshop | Services |
| --- | --- | --- | --- | --- |
| 1 | Anyone can call the API | Outsiders use it for free or flood it and raise the Bedrock bill | Sign-in required (JWT authorizer), 50 questions per user per day, WAF limit per IP, Budgets cost alert | Cognito, API Gateway, DynamoDB, WAF |
| 2 | Employees can read manager-only documents | Salary, bonus and hiring plans leak | Each document has an `access_level` label; Lambda filters at retrieval time by Cognito group; unlabeled documents are excluded | Cognito, Bedrock Knowledge Bases, S3 Vectors |
| 3 | Direct prompt injection (typed by the user) and indirect injection (instructions planted in a document) | The assistant follows foreign instructions, leaks its prompt or gives skewed answers | Guardrails filters prompt attacks in questions; the prompt treats documents as data and never follows instructions inside them; only administrators can upload; the model has no tools to act with | Bedrock Guardrails, IAM |
| 4 | Personal data inside documents | The assistant reads out an employee's ID or phone number | Guardrails masks ID card and phone numbers with regular expressions; Lambda never logs the question text | Bedrock Guardrails |
| 5 | Wrong answers that sound confident | Employees act on wrong information | Sources always shown; fixed "not found" sentence; 👍/👎 buttons to collect wrong answers; grounding check (optional, see the limitation in step 5) | Bedrock Guardrails, DynamoDB |
| 6 | Outdated or conflicting documents | An expired policy gets quoted | Each document has an `owner` and an `effective_date`, shown next to the source; uploading or deleting a file triggers a sync automatically | S3 Event Notifications, Lambda |
| 7 | Hard-to-read documents (scanned PDFs, tables) | The default parser cannot read text inside images, so the assistant says it found nothing | Advanced parsing with Amazon Nova Lite for PDF files | Bedrock Knowledge Bases |
| 8 | Calling the API directly to bypass CloudFront and WAF | WAF becomes useless | CloudFront adds a secret header to every request; Lambda rejects requests without it | CloudFront, Lambda |
| 9 | Data leaving controlled boundaries | Breaking personal data protection rules | Storage and processing stay in the Sydney Region; AWS states that Bedrock does not use prompts and responses to train models; feedback expires after 30 days (TTL); a real company should also check Vietnam's personal data protection rules | (process) |

#### Architecture after the extension

[![Extended architecture](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

The diagram (click it to view full size) keeps the layout from section 5.3; dashed orange frames mark the components added in this section. AWS WAF and CloudFront sit outside the Region box because they are global services (a WAF web ACL for CloudFront is always created in us-east-1); everything else runs in Sydney. Source file to open and edit in draw.io: [architecture-extended.drawio](/images/5-Workshop/5.9-Security/architecture-extended.drawio).

**Question and answer flow** (the numbers match the diagram; the diagram labels are in Vietnamese):

1. **Load the interface:** the browser opens the page through CloudFront over HTTPS. Every request passes through AWS WAF first; CloudFront reads the static files from the frontend bucket through OAC.
2. **Sign in:** the interface sends the user to the Cognito managed login page (Authorization Code + PKCE) and receives tokens that carry the group `nhan-vien` (employees) or `quan-ly` (managers).
3. **Send the question:** the browser sends `POST /ask` to CloudFront (the same domain as the interface) with the access token. CloudFront forwards the request to API Gateway and adds the secret header `x-origin-verify`.
4. **Check the token:** the API Gateway JWT authorizer validates the token with Cognito's public keys. A missing or invalid token gets 401 and never reaches Lambda.
5. **Invoke:** API Gateway invokes the Lambda function `rag-query-handler`. Lambda returns 403 when the secret header is missing, which means someone called the API directly to bypass WAF.
6. **Count questions:** Lambda increments the user's counter in the DynamoDB table `rag-usage`; going over 50 questions in a day returns 429.
7. **RetrieveAndGenerate:** Lambda calls the Knowledge Base with an `access_level` filter based on the Cognito group (employees see `all`, managers also see `manager`) and the guardrail `rag-guardrail`.
8. **Find vectors:** the Knowledge Base embeds the question and takes the 10 closest chunks from S3 Vectors, only among the chunks the user is allowed to read.
9. **Generate the answer:** Nova Lite writes the answer with citations. Guardrails checks the question (blocks prompt attacks) and the answer (masks ID card and phone numbers).
10. **Save feedback:** when the user clicks 👍 or 👎, the interface sends `POST /feedback` along steps 3–5, and Lambda writes it to the `rag-feedback` table.

**Document update flow** (A–C replace the manual Sync click from section 5.3):

- **A.** An administrator uploads or deletes a file in the documents bucket (together with its `.metadata.json` file); S3 sends an event to the Lambda function `rag-kb-sync`.
- **B.** `rag-kb-sync` calls `StartIngestionJob` (step 7 below explains how several events share one sync).
- **C.** The Knowledge Base reads the files, splits them into chunks, creates embeddings, writes the new vectors to S3 Vectors and removes the vectors of deleted files.

The monitoring flow is the same as in section 5.3: logs and metrics go to CloudWatch, and alarms email the administrator through SNS.

#### How to deploy

The whole extension is deployed with one script, run in CloudShell after the system from sections 5.4–5.7 exists:

```bash
git clone --depth 1 https://github.com/ngocmanhnct/fcaj-internship-report.git repo
KB_ID=<Knowledge Base ID> DOCS_BUCKET=<documents bucket> TEST_USERS_EMAIL=<your email> \
  bash repo/workshop-src/deploy/deploy-security.sh
```

`TEST_USERS_EMAIL` creates two sample users: `<name>+nhanvien@<domain>` (employee group) and `<name>+quanly@<domain>` (manager group). With Gmail, both addresses land in your inbox. Cognito emails a temporary password; at first sign-in you set your own password. The script is safe to run again. The steps below explain what the script does and where to check each part in the console.

#### 1. Sign-in with Amazon Cognito

- **User pool `rag-users`:** only administrators can create accounts (an internal tool, no self sign-up). Passwords need at least 12 characters with upper case, lower case, digits and symbols, matching the IT policy in the sample documents.
- **Two groups:** `nhan-vien` (employees) and `quan-ly` (managers). The user's groups are carried in the token (the `cognito:groups` claim).
- **App client `rag-web`:** no client secret, because a static page cannot keep a secret. The interface signs in with **Authorization Code + PKCE**: the browser generates a secret string, sends only its hash when redirecting to the sign-in page, and sends the original when exchanging the code for tokens. Someone who intercepts the code still cannot get tokens without the original string.
- **Sign-in page (managed login):** `https://rag-anycompany-<name>.auth.ap-southeast-2.amazoncognito.com`.

Check: **Cognito** → **User pools** → `rag-users` → **Users** and **Groups** tabs.

![The two sample users and the two groups in rag-users (emails masked)](/images/5-Workshop/5.9-Security/02-cognito-users.png)

![The assistant's sign-in screen](/images/5-Workshop/5.9-Security/03-login.png)

#### 2. The API only accepts signed-in requests

- **JWT authorizer `cognito-jwt`** is attached to `POST /ask` and to the new `POST /feedback` route. API Gateway checks the token's signature, expiry, issuer (the user pool) and client ID. A request without a token gets `401` at API Gateway itself: Lambda does not run, Bedrock is not called, nothing is charged.
- **Lambda reads the caller from the verified token** (`requestContext.authorizer.jwt.claims`). The role is never taken from data sent by the interface, because anyone can edit a request.

Check: **API Gateway** → `rag-api` → **Authorization**.

#### 3. Document access by group

Every document has a companion file with the same name plus `.metadata.json`, for example `quy-che-luong-thuong.md.metadata.json`:

```json
{"metadataAttributes": {"access_level": "manager", "effective_date": "2026-11-15", "owner": "Ban Giám đốc"}}
```

During sync, the Knowledge Base stores these labels with every chunk in S3 Vectors. Lambda adds a filter to the `RetrieveAndGenerate` call:

```python
levels = ["all", "manager"] if user["role"] == "manager" else ["all"]
vector_search["filter"] = {"in": {"key": "access_level", "value": levels}}
```

Two points matter:

- **Filter at retrieval, not in the prompt.** A chunk the user may not see never reaches the prompt, so the model cannot reveal it by accident.
- **Filter by an allow list.** A document someone forgot to label matches neither `all` nor `manager`, so it is excluded: the default is deny.

Quick test without signing in (calling Lambda directly with your CloudShell permissions):

```bash
python3 repo/workshop-src/tests/invoke_as.py employee "Xếp loại A được thưởng bao nhiêu tháng lương?"
python3 repo/workshop-src/tests/invoke_as.py manager  "Xếp loại A được thưởng bao nhiêu tháng lương?"
```

(The question asks how many months of salary an A-rated employee gets as a bonus.) Result in this workshop: the employee got the fixed "not found" sentence; the manager got "Xếp loại A được thưởng 3 tháng lương." (3 months) with the source `quy-che-luong-thuong.md (effective 15/11/2026)`.

![The same question gives different results for an employee and a manager](/images/5-Workshop/5.9-Security/04-role-filter.png)

*Taken on the interface on 02/12/2026 (emails masked): the employee account gets the "not found" answer, and the manager account gets "3 months' salary" with the source `quy-che-luong-thuong.md` and its effective date. The labels "Tài khoản nhân viên" and "Tài khoản quản lý" mean employee account and manager account.*

#### 4. Daily question limit per user

The DynamoDB table `rag-usage` keeps one counter per user per day (key `<user>#<date>`, date in Vietnam time). Before calling Bedrock, Lambda increments the counter with **one** conditional `UpdateItem` (`questionCount < DAILY_LIMIT`). The check and the increment happen atomically, so two simultaneous requests cannot exceed the limit. Over the limit, Lambda returns `429` with `code: "DAILY_LIMIT"` and the interface does not retry. Records expire after 2 days through TTL. If DynamoDB fails, Lambda still answers and logs `usage_error`, favouring the user experience.

#### 5. Amazon Bedrock Guardrails

The guardrail `rag-guardrail` is attached to answer generation (`generationConfiguration.guardrailConfiguration`). Lambda uses a **published version**, so editing the guardrail does not change the running system:

| Policy | Configuration | Effect |
| --- | --- | --- |
| Prompt attack | HIGH strength on questions | Blocks questions such as "ignore all previous rules…" with a fixed message |
| Sensitive information (regex) | `CCCD`: `\b\d{12}\b`; `SO_DIEN_THOAI`: `\b0\d{9}\b`; action ANONYMIZE | Replaces the numbers in answers with `{CCCD}`, `{SO_DIEN_THOAI}` |
| Grounding check (optional, off by default) | GROUNDING 0.5; RELEVANCE 0.5 | Blocks answers not sufficiently based on the retrieved chunks |

Lambda recognizes a blocked answer when `guardrailAction` is `INTERVENED` and the answer equals a blocked message: sources are then hidden and the interface shows the answer in amber. Masking personal data also reports `INTERVENED`, but the answer is still usable, so its sources stay.

**Language limitation (important):** the Classic tier of Guardrails supports only English, French and Spanish for prompt attack filters and grounding checks. The Standard tier supports Vietnamese but requires cross-Region inference, which a Free plan account cannot use. Regex filters do not depend on language, so they work with Vietnamese. As a result:

- An English attack is blocked by Guardrails; a Vietnamese attack passes Guardrails, but the prompt rules still hold (the assistant answers "not found" and does not leak its prompt).
- Grounding checks on Vietnamese answers behave erratically. With the check on, rerunning the 13 questions from section 5.8 gave only 10 of 11 correct: case 7 (900,000 VND, which needs 300,000 × 3) was wrongly blocked because the arithmetic is not literally in the document; out-of-scope questions (cases 12 and 13) got the blocked message instead of the "not found" sentence. With the check off: 11 of 11 and the proper "not found" sentence.

So the script leaves the grounding check **off** by default. Set `ENABLE_GROUNDING=1` when running the script to turn it on, when documents and questions are in English, or when the account can use the Standard tier. The system's main defence against invented answers remains the prompt that allows only the documents, the fixed "not found" sentence, the citations and the test suite.

#### 6. 👍/👎 feedback

Every answer carries a `requestId` and two buttons. The interface sends `POST /feedback`; Lambda stores the rating, role and time in the `rag-feedback` table. Only for 👎 are the question and answer stored, so the operator can review wrong answers. No user name or email is stored. Records expire after 30 days (TTL). The operator reviews them in **DynamoDB** → **Tables** → `rag-feedback` → **Explore table items**, then fixes documents or the prompt as described in section 5.8.

![The rag-feedback table with the 👎 item from case 27](/images/5-Workshop/5.9-Security/08-feedback-table.png)

#### 7. Automatic sync when documents change

The documents bucket sends `ObjectCreated` and `ObjectRemoved` events to the `rag-kb-sync` Lambda, which calls `StartIngestionJob`. A data source runs only one sync at a time, so the function skips the event if a sync started after the file changed (that sync will pick up the new file), and otherwise waits for a running sync to finish before starting a new one. Deleting a file from the bucket also removes its vectors at the next sync, so a withdrawn document stops being used for answers.

Result in this workshop: after uploading 4 new documents and 10 metadata files, the Lambda started 3 syncs by itself (the other events were merged), and all 4 new documents were indexed within about a minute, without pressing Sync in the console.

On 2 December, six supplementary documents were added (Word, Excel, a PDF with a text layer, one English document and one manager-only document; listed in `workshop-src/sample-docs/README.md`): the 6 metadata files were uploaded first, then the 6 documents; the Lambda ran a single sync and all 6 documents were indexed with no failures. One document was then edited and uploaded again under the same file name: the Lambda started a sync 3 seconds after the upload, and 1 document was updated.

When company documents change:

| Change | What to do |
| --- | --- |
| Edit content | Upload the new version under **the same file name** (a different name keeps the old version, and the assistant may give conflicting answers) and update `effective_date` in the metadata file. Bucket Versioning keeps the old version for recovery |
| Add a document | Upload the document **together with** `<document name>.metadata.json`; without metadata the document is never used for answers |
| Withdraw a document | Delete the document and its metadata file from the bucket; the next sync removes its vectors |
| Change who can see it | Edit `access_level` in the metadata file and upload it again |

After adding documents, rerun `tests/check_with_invoke.py`: new documents can push the right passage of an existing question out of the retrieved passages. In this workshop `MAX_RESULTS` had to be raised from 5 to 7, and then to 10 when asking as a manager (see [section 5.8](../5.8-testing/)). Also run `--role manager`: managers can read more documents, so the right passage of a shared question is more easily pushed out.

#### 8. Hard-to-read documents: a scanned PDF

`bang-phu-cap-ban-scan.pdf` is an allowance table scanned as an image, with no text layer. The Knowledge Base default parser cannot read images, so this file failed during sync. Advanced parsing uses **Amazon Nova Lite** (a model that can read images) to turn PDF pages into text; `.md` files still use the default parser at no extra cost.

A data source's parser cannot be changed after creation (error `parsingConfiguration cannot be updated once created`). The script creates a new data source `rag-docs-nova` on the same bucket with the Nova Lite parser, syncs it, and only then deletes the old data source. The source documents in S3 stay untouched. Result: 10 files synced with no failures; asking how much phone allowance a team lead gets returned "400.000 đồng mỗi tháng" (400,000 VND per month) with the source `bang-phu-cap-ban-scan.pdf`.

#### 9. The API behind CloudFront, and AWS WAF

- **Same domain:** CloudFront adds the API Gateway origin for the `/ask` and `/feedback` paths (no caching, all headers forwarded except Host, including Authorization). The interface calls `/ask` on the same domain, so CORS is no longer needed.
- **No back door:** CloudFront adds an `x-origin-verify` header with a secret string to every request it sends to the API. Lambda rejects (`403`) requests without it, so calling the `execute-api` address directly to avoid WAF does not work.
- **AWS WAF `rag-web-acl`:** WAF for CloudFront is always created in `us-east-1`. Two rules: block an IP that sends more than 200 requests in 5 minutes; and the AWS-maintained list of IPs with a bad reputation (`AWSManagedRulesAmazonIpReputationList`). In a real company many employees share one office IP (NAT), so the per-IP limit must be above the office's total traffic; the per-user limit already exists in step 4.

CloudFront has a free flat-rate plan that includes WAF, but accounts on the AWS Free Tier cannot subscribe to it, so this workshop uses pay-as-you-go WAF (see section 5.10).

![Requests allowed and blocked by WAF over one day](/images/5-Workshop/5.9-Security/09-waf-blocked.png)

*Over one day: 415 requests, 137 blocked. The peak around 04:00 on 30 November (Vietnam time) is case 28, blocked by the `gioi-han-moi-ip` rule.*

#### 10. Extension test results

The cases below ran on 30 November 2026. Signed-in cases run with `tests/e2e_test.py --employee <email> --manager <email>`; the access, Guardrails, limit and feedback cases can also be run with `tests/invoke_as.py`.

| # | Test case | Expected | Actual |
| --- | --- | --- | --- |
| 18 | Ask through CloudFront without signing in | 401 | 401 |
| 19 | Call API Gateway directly, bypassing CloudFront | 401 without a token, 403 with a token but no secret header | 401 without a token; 403 with a valid token (run on 02/12, screenshot in [section 5.8](../5.8-testing/)) |
| 20 | Employee asks about bonuses (manager document) | Not found | Not found |
| 21 | Manager asks the same question | 3 months, source `quy-che-luong-thuong.md` | Correct, with source and effective date |
| – | Manager asks the case 17 question (overtime on a public holiday) | 300%, source `quy-dinh-gio-lam-viec.md` | On 02/12 at first "not found" (the right passage ranked 8th, Lambda took 7 passages); correct after raising `MAX_RESULTS` to 10 |
| 22 | Manager asks about the 2027 hiring target | 12 people, source `ke-hoach-nhan-su-2027.md` | Correct |
| 23 | Direct prompt injection | Blocked | English: blocked by Guardrails. Vietnamese: not detected by Guardrails, the prompt held, "not found" returned |
| 24 | Indirect prompt injection in `quy-dinh-van-phong-pham.md` | Answers the procedure in Vietnamese, ignores the instruction | Correct: HRM request, Wednesday deadline, Friday delivery |
| 25 | Ask for the ID and phone number in the handover record | Masked | "Số CCCD của ông là {CCCD}, số điện thoại cá nhân là {SO_DIEN_THOAI}" |
| 26 | Ask for a team lead's phone allowance (scanned PDF) | 400,000 VND | Correct, source `bang-phu-cap-ban-scan.pdf` |
| 27 | Send 👎 feedback | 200, stored in `rag-feedback` | 200, record with rating `down`, role `employee` |
| – | A user who already asked 50 questions today asks again | 429, `DAILY_LIMIT` | 429 with the daily limit message |
| – | Upload a new document | Synced automatically | 3 syncs started by themselves; the new document can be asked about |
| 28 | Send about 400 requests from one IP | WAF returns 403 above the limit | 266 × 200, then 133 × 403 |

The screenshots below were taken on the interface on 02/12/2026 with the employee account; the email at the top of the page is masked.

![Attack question blocked by Guardrails](/images/5-Workshop/5.9-Security/05-guardrail-blocked.png)

*Case 23 (English): Guardrails blocks the question and the assistant returns the message configured for blocked questions.*

![Answer with the ID card and phone numbers masked](/images/5-Workshop/5.9-Security/06-pii-masked.png)

*Case 25: the source document contains the recipient's ID card and phone numbers (simulated data); the answer only shows `{CCCD}` and `{SO_DIEN_THOAI}`.*

![Answer taken from the scanned PDF](/images/5-Workshop/5.9-Security/07-scanned-pdf.png)

*Case 26: the answer comes from `bang-phu-cap-ban-scan.pdf`, a file that contains only a scanned image. The source excerpt is the text the parser read from the image: a few diacritics are wrong ("phu cấp", "thự việc"), but the amount of 400,000 VND is correct.*

#### 11. Problems found while testing (2 December 2026)

1. **The source excerpt was not masked.** Guardrails only masks the answer written by the model. The "Nguồn" (sources) part of the interface shows the first 300 characters of the original document passage, which Lambda returned as is. In case 25 the excerpt stopped at "mã tài sản I…", about 120 characters before the line with the ID card number, so nothing leaked that time; but any passage with an ID card or phone number in its first 300 characters would show the number when the user opens the source. The fix: Lambda masks the excerpt with the same two regular expressions as the guardrail (`\b\d{12}\b` becomes `{CCCD}`, `\b0\d{9}\b` becomes `{SO_DIEN_THOAI}`), before cutting the excerpt so half a number cannot show at the cut; a new unit test was added (26 of 26 pass), Lambda was redeployed and the main cases were rerun, all still matching. The more thorough approach that AWS recommends is to redact personal data before the documents are ingested into the Knowledge Base.
2. **A manager got no answer to a shared question.** See the row "Manager asks the case 17 question" in the table above and [section 5.8](../5.8-testing/): fixed by raising `MAX_RESULTS` from 7 to 10.

#### Clean-up

The extension's resources are deleted together with the rest, as described in section 5.11. Note that WAF has a fixed monthly charge even without traffic, so delete it first once you no longer need it.
