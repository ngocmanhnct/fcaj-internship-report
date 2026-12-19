# Internal Document Q&A Assistant on AWS

Serverless RAG chat assistant that answers employees' questions from company documents, with source citations.

- Workshop site: https://ngocmanhnct.github.io/fcaj-internship-report/
- Source code: https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src
- Demo video: https://youtu.be/RjkagTCufV0
- Region: Asia Pacific (Sydney) `ap-southeast-2`

## Problem Statement

HR and IT staff spend a lot of time answering the same questions again and again (annual leave, business travel expenses, password resets, onboarding steps). The answers already exist in internal documents, but the documents are spread across many files, so employees rarely look them up and ask someone instead.

The company needs an assistant that:

- answers questions asked in natural Vietnamese, at any time;
- answers only from the company's own documents and says clearly when the documents do not cover a question, instead of inventing an answer;
- shows the source document of every answer so employees can verify it;
- picks up new or updated documents without any code change;
- costs little to run for a company of about 200 employees and costs almost nothing when idle.

The project uses simulated data: an employee handbook written for a fictional company, AnyCompany Vietnam.

## Proposed Solution

A serverless Retrieval-Augmented Generation (RAG) chat assistant on AWS. Employees ask questions in Vietnamese on a web page; the system retrieves the most relevant passages from the company's documents in Amazon Bedrock Knowledge Bases (vectors stored in Amazon S3 Vectors) and lets Amazon Nova Lite write an answer grounded only in those passages, always with its sources and effective dates. Questions outside the documents get a fixed "not found" answer instead of a made-up one.

For real use, the extension adds sign-in with Amazon Cognito, document access by role (employee, manager, document manager), a daily question limit, Amazon Bedrock Guardrails, AWS WAF, automatic sync when documents change, and a web page where document owners upload, relabel and delete documents without an AWS account. Everything is serverless, so the cost follows usage and is close to zero when idle. Each service's responsibility is listed in "AWS Service Responsibilities" below.

## End-to-End Workflow

The numbers match the architecture diagram (`architecture.xml`, the full system including the extension).

Question and answer:

1. The user opens the chat interface through CloudFront over HTTPS. AWS WAF inspects every request first; CloudFront reads the static files from the private frontend bucket using OAC.
2. The user signs in on the Cognito managed login page (Authorization Code + PKCE); the tokens carry the group `nhan-vien` (employee) or `quan-ly` (manager).
3. The browser sends `POST /ask` with `{"question": "..."}` and the access token to CloudFront (same domain as the interface). CloudFront forwards the request to the HTTP API and adds a secret header.
4. The API Gateway JWT authorizer verifies the token; requests without a valid token get 401. API Gateway also applies throttling.
5. API Gateway invokes the Lambda function, which rejects requests without the secret header (403) and validates the question.
6. Lambda increments the user's daily counter in DynamoDB (`rag-usage`); more than 50 questions in a day returns 429.
7. Lambda calls `RetrieveAndGenerate` on the Knowledge Base with an `access_level` filter for the user's group and the guardrail.
8. The Knowledge Base embeds the question with Cohere Embed Multilingual v3 and finds the 10 most similar chunks in S3 Vectors, only among the chunks the user may read.
9. Amazon Nova Lite generates the answer with citations; Guardrails blocks prompt attacks in the question and masks ID card and phone numbers in the answer.
10. Feedback (👍/👎) goes through `POST /feedback` along steps 3–5, and Lambda stores it in DynamoDB (`rag-feedback`).

Lambda returns `{"answer": "...", "sources": [{"file": "...", "excerpt": "...", "effectiveDate": "..."}], "requestId": "..."}`, and the interface shows the answer, the expandable source list with each source's effective date, and the response time. Questions outside the documents get a fixed "not found" answer.

Document management on the web: (D) a member of the `quan-ly-tai-lieu` group calls `/docs` along path 3–5; Lambda checks the group in the token, then lists, relabels or deletes documents, or writes the label first and issues a presigned upload URL; (E) the browser sends the file straight to the documents bucket with that URL (10 MB maximum, valid for 5 minutes). Every change made in D–E then runs flow A–C.

Document updates: (A) uploading or deleting a document (with its `.metadata.json` file) sends an S3 event to the `rag-kb-sync` Lambda; (B) the function starts a Sync (`StartIngestionJob`) and merges events that arrive close together; (C) the Knowledge Base chunks the files, creates embeddings and writes the vectors to S3 Vectors. The next question can already use the new content.

Monitoring: Lambda and API Gateway metrics and the Lambda JSON logs go to CloudWatch. Handled Bedrock failures return 502 and are caught by the API 5xx alarm; unhandled failures (missing configuration, timeouts) are caught by the Lambda errors alarm. Alarms notify the SNS topic, which emails the administrator.

The base version (Workshop sections 5.4–5.8) has no WAF, Cognito, DynamoDB, Guardrails or `access_level` filter: the browser calls the HTTP API directly, and an administrator starts the Sync by hand instead of steps A–B.

## AWS Service Responsibilities

- **Amazon S3 (documents bucket)**: stores the source documents; private, Versioning enabled, encrypted with SSE-S3.
- **Amazon Bedrock Knowledge Bases**: managed RAG pipeline that chunks documents (default chunking, about 300 tokens), creates embeddings, retrieves relevant chunks and generates answers with citations through the `RetrieveAndGenerate` API.
- **Amazon S3 Vectors**: vector store for the chunk embeddings. Chosen over Amazon OpenSearch Serverless (billed by the OCUs provisioned each hour) because it needs no capacity provisioned up front; it is charged only for storage and queries.
- **Amazon Bedrock models**: Cohere Embed Multilingual v3 (1024-dimension embeddings with Vietnamese support) and Amazon Nova Lite (small, inexpensive generation model available in-Region in Sydney).
- **AWS Lambda (`rag-query-handler`, Python 3.13, arm64, 512 MB, 25 s timeout)**: validates the question (non-empty, at most 500 characters), calls `RetrieveAndGenerate` with a Vietnamese prompt that restricts the model to the retrieved passages, limits answers to 400 tokens at temperature 0.2, merges citations into a source list, maps errors to clear HTTP codes (400, 429, 502, 504) and writes one JSON log line per request.
- **Amazon API Gateway (HTTP API `rag-api`, route `POST /ask`)**: exposes the Lambda function with CORS restricted to the CloudFront domain and throttling of 5 requests per second (burst 10).
- **Amazon CloudFront + Amazon S3 (frontend bucket)**: serves the static chat interface (HTML, CSS, JavaScript) over HTTPS; the bucket stays private through Origin Access Control (OAC).
- **Amazon CloudWatch + Amazon SNS**: log retention of 14 days, Logs Insights queries, a dashboard, and three alarms (Lambda errors, Lambda duration, API 5xx) that email the administrator through SNS. AWS Budgets adds a cost alert.
- **AWS IAM**: least-privilege roles. The Lambda role may only retrieve from this one Knowledge Base and invoke only Nova Lite (`bedrock:RetrieveAndGenerate` requires `Resource: "*"`); the Knowledge Base service role is created by Bedrock and scoped to the documents bucket and the vector store. No access keys exist in the code.
- **Security and operations extension (deployed, Workshop section 5.9)**:
  - **Amazon Cognito** (user pool `rag-users`, groups `nhan-vien`, `quan-ly` and `quan-ly-tai-lieu`): sign-in through managed login with the Authorization Code + PKCE flow; only administrators create accounts.
  - **JWT authorizer** on `POST /ask` and `POST /feedback`: requests without a valid token get 401 at API Gateway, and Lambda does not run.
  - **Document access control**: every document has a `.metadata.json` file with `access_level`, `effective_date` and `owner`; Lambda filters retrieval by the caller's Cognito group (employees see `all`, managers also see `manager`); unlabeled documents are excluded.
  - **Amazon DynamoDB**: the `rag-usage` table limits each user to 50 questions per day with one conditional update; the `rag-feedback` table stores 👍/👎 feedback (no names or emails); both expire old items through TTL.
  - **Amazon Bedrock Guardrails** (`rag-guardrail`, a published version): blocks prompt attacks in questions and masks ID card and phone numbers with regular expressions; the grounding check is available but off by default (see the limitation). The prompt treats documents as reference data and never follows instructions planted in them.
  - **AWS WAF** (`rag-web-acl`, attached to CloudFront): at most 200 requests per 5 minutes per IP, plus the AWS-maintained list of IPs with a bad reputation. The API is served through CloudFront on the same domain as the interface; CloudFront adds a secret header and Lambda rejects requests that call the API directly.
  - **Lambda `rag-kb-sync`**: S3 events for added or deleted documents start a Sync automatically, merging events that arrive close together.
  - **Advanced parsing with Amazon Nova Lite** for PDF files: scanned PDFs without a text layer become readable.
  - **Document manager role** (group `quan-ly-tai-lieu`, added on 19/12/2026): document owners upload, change who can see, and delete documents on the web page, with no AWS account. Lambda checks the group in the token, writes the label file before issuing a presigned upload URL (10 MB maximum, valid for 5 minutes, the file goes straight to S3), cleans file names and logs every action; a new `doc_admin` access level covers this group's own documents.

## Additional (Optional)

- **Testing**: 35 unit tests using botocore Stubber, with no AWS account needed (10 for the base system, 13 for the Lambda extension features, 3 for `rag-kb-sync`, 9 for the document manager role), and 17 end-to-end cases: 11 in-scope questions (including 2 that need simple reasoning), 2 out-of-scope questions, invalid inputs, a 30-request burst to verify throttling, and a knowledge update test (upload a new document, sync, ask about it). Results on 29 November 2026: 11 of 11 in-scope questions answered correctly with the right source (9 of 11 on the first run, fixed by tightening the prompt and rewriting one document passage); 2 of 2 out-of-scope questions with no invented answer; average latency 0.94 s, maximum 1.16 s; a 30-request burst gave 10 successes, 2 × 429 from API Gateway and 18 × 503 because a new account allows only 10 concurrent Lambda executions, with no 500; the knowledge update case answered correctly right after the sync. Extension (30 November 2026): requests without sign-in got 401; calling API Gateway directly with a valid token got 403 because the secret header was missing (run on 02/12); an employee asking about a manager-only document got the "not found" answer while a manager got the correct answer with its source and effective date; an English prompt attack was blocked by Guardrails, and for a Vietnamese one the prompt rules held; instructions planted in a document were ignored; ID card and phone numbers were masked; a question about a scanned PDF was answered correctly; going over 50 questions in a day returned 429; uploading a document started a Sync automatically; about 400 requests from one IP gave 266 successes, then 133 requests blocked by WAF (403). Supplementary documents (2 December 2026): six more documents (Word, Excel, a PDF with a text layer, one English document, one manager-only document) were added; a regression check that invokes Lambda directly (no sign-in) found the overtime case broken because its passage fell to rank 6, so retrieval was raised from 5 to 7 passages; after that 28 of 28 cases matched, including a Vietnamese question answered from the English document with the right source. On the afternoon of 2 December, asking the shared questions as a manager broke the overtime case ("not found", because managers can also read the salary policy and the right passage fell to rank 8), so retrieval was raised to 10 passages; two reruns both gave 28 of 28 cases for an employee and 14 of 14 for a manager. The source excerpt shown on the interface turned out not to pass through Guardrails, so Lambda now masks ID card and phone numbers in the excerpt with the same regular expressions. Document manager role (19/12/2026): employees and managers calling `/docs` get 403; uploading a test document starts a sync by itself and it can be asked about about a minute later; uploading the same name again gets 409; relabelling it "managers only" leaves only managers able to get the answer; deleting it makes the sync remove its vectors so nobody gets the answer; a `doc_admin` document can only be asked about by this group (7/7 cases pass). The test also showed the delete button sliding away from the pointer while waiting for confirmation, fixed with a short confirmation label and a fixed button width.
- **Well-Architected**: Security (private buckets, OAC, HTTPS, least-privilege IAM, CORS, input validation, encryption at rest; the extension adds Cognito sign-in, a JWT authorizer, document access control at retrieval time, Guardrails, WAF and a secret header between CloudFront and the API); Reliability (managed multi-AZ services, SDK retries, Versioning, alarms tested with real failures); Performance Efficiency (serverless scaling, CloudFront caching, bounded retrieval and answer size); Cost Optimization (S3 Vectors, Nova Lite, HTTP API, arm64, log retention, Budgets); Operational Excellence (structured logs, dashboard, alarms, documented clean-up).
- **Known limitations**: the Classic tier of Guardrails does not support Vietnamese for the prompt attack filter and the grounding check. A Vietnamese prompt attack is stopped only by the prompt rules, and the grounding check is off by default because it blocked correct answers (10 of 11 correct with it on, 11 of 11 with it off). The Standard tier supports Vietnamese but needs cross-Region inference, which a Free plan account cannot use yet. A new account allows only 10 concurrent Lambda executions, so the quota must be raised for production use.
- **Future work**: conversation history in Amazon DynamoDB, moving Guardrails to the Standard tier, federating Cognito with the company's existing sign-in system (SAML or OIDC), and a higher Lambda concurrency quota.

## Cost

Estimate made with AWS Pricing Calculator for Asia Pacific (Sydney): https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd

Assumptions: 200 employees, about 5 questions per employee per working day (about 22,000 questions per month); about 2,000 input tokens and 300 output tokens per question; about 50 documents (about 1,500 vectors of 1024 dimensions).

| Service | Configuration | Monthly cost (USD) |
| --- | --- | --- |
| Amazon Bedrock – Amazon Nova Lite | 22,000 requests, 2,000 input / 300 output tokens each | 4.72 |
| Amazon Bedrock – Cohere Embed Multilingual | Question and document embeddings | 0.14 |
| AWS Lambda | arm64, 512 MB, 22,000 requests × 5 s | 0.00 (Free Tier) |
| Amazon API Gateway (HTTP API) | 22,000 requests | 0.08 |
| Amazon S3 Standard | 1 GB documents and frontend files | 0.05 |
| Amazon S3 Vectors | 1 index, 1,500 vectors, 22,000 queries | 0.06 |
| Amazon CloudFront | 1 GB data transfer | 0.18 |
| Amazon CloudWatch | 1 GB logs, 3 alarms | 0.97 |
| **Total** | | **6.20 per month (74.40 per year)** |

The generation model is about 76% of the total. When the system is idle, only storage and alarms remain (under 1 USD per month). Cost optimizations: S3 Vectors instead of OpenSearch Serverless (which is billed by the OCUs provisioned each hour), a small generation model, bounded tokens per request, HTTP API instead of REST API, arm64 Lambda, 14-day log retention, throttling and AWS Budgets.

Extension (details in Workshop section 5.10): Cognito 0 (under the 10,000 free MAUs), DynamoDB 0.02, Guardrails prompt attack filter 3.30, regex masking of personal data 0 (free), AWS WAF 7.03, the sync Lambda and the Nova Lite parser close to 0. That adds 10.35 USD per month, for a total of **16.55 USD per month (198.60 per year)**. With the Guardrails grounding check turned on: another 17.60 USD per month, 34.15 USD per month in total. Measured in CloudWatch on 2 December, each question uses about 4,580 input tokens with 10 passages and about 45 output tokens (the estimate assumed 2,000 and 300); recalculated with these figures, Nova Lite costs about 7.0 USD per month instead of 4.72, so the base system is about 8.5 USD per month and about 18.85 USD per month with the extension. The actual cost of doing the workshop (Cost Explorer, 1 November to 13 December 2026, before credits) was 3.09 USD, of which AWS WAF was 2.93 USD and Bedrock 0.15 USD; the Free plan credits covered all of it, so the amount paid was 0 USD.
