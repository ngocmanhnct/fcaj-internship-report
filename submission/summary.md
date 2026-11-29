# Internal Document Q&A Assistant on AWS

Serverless RAG chat assistant that answers employees' questions from company documents, with source citations.

- Workshop site: https://ngocmanhnct.github.io/fcaj-internship-report/
- Source code: https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src
- Demo video: [TO FILL: video link]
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

A serverless Retrieval-Augmented Generation (RAG) application on AWS:

- **Amazon S3 (documents bucket)**: stores the source documents; private, Versioning enabled, encrypted with SSE-S3.
- **Amazon Bedrock Knowledge Bases**: managed RAG pipeline that chunks documents (default chunking, about 300 tokens), creates embeddings, retrieves relevant chunks and generates answers with citations through the `RetrieveAndGenerate` API.
- **Amazon S3 Vectors**: vector store for the chunk embeddings. Chosen over Amazon OpenSearch Serverless because it has no baseline cost; it is charged only for storage and queries.
- **Amazon Bedrock models**: Cohere Embed Multilingual v3 (1024-dimension embeddings with Vietnamese support) and Amazon Nova Lite (small, inexpensive generation model available in-Region in Sydney).
- **AWS Lambda (`rag-query-handler`, Python 3.13, arm64, 512 MB, 25 s timeout)**: validates the question (non-empty, at most 500 characters), calls `RetrieveAndGenerate` with a Vietnamese prompt that restricts the model to the retrieved passages, limits answers to 400 tokens at temperature 0.2, merges citations into a source list, maps errors to clear HTTP codes (400, 429, 502, 504) and writes one JSON log line per request.
- **Amazon API Gateway (HTTP API `rag-api`, route `POST /ask`)**: exposes the Lambda function with CORS restricted to the CloudFront domain and throttling of 5 requests per second (burst 10).
- **Amazon CloudFront + Amazon S3 (frontend bucket)**: serves the static chat interface (HTML, CSS, JavaScript) over HTTPS; the bucket stays private through Origin Access Control (OAC).
- **Amazon CloudWatch + Amazon SNS**: log retention of 14 days, Logs Insights queries, a dashboard, and three alarms (Lambda errors, Lambda duration, API 5xx) that email the administrator through SNS. AWS Budgets adds a cost alert.
- **AWS IAM**: least-privilege roles. The Lambda role may only retrieve from this one Knowledge Base and invoke only Nova Lite (`bedrock:RetrieveAndGenerate` requires `Resource: "*"`); the Knowledge Base service role is created by Bedrock and scoped to the documents bucket and the vector store. No access keys exist in the code.

## End-to-End Workflow

Question and answer (numbers match the architecture diagram):

1. The user opens the chat interface through CloudFront (HTTPS). CloudFront reads the static files from the private frontend bucket using OAC.
2. The browser sends `POST /ask` with `{"question": "..."}` to the HTTP API. API Gateway enforces CORS and throttling.
3. API Gateway invokes the Lambda function.
4. Lambda validates the question and calls `RetrieveAndGenerate` on the Knowledge Base.
5. The Knowledge Base embeds the question with Cohere Embed Multilingual v3 and finds the 5 most similar chunks in S3 Vectors.
6. The Knowledge Base sends the chunks and the prompt to Amazon Nova Lite, which generates the answer with citations.

Lambda returns `{"answer": "...", "sources": [{"file": "...", "excerpt": "..."}]}`, and the interface shows the answer, the expandable source list and the response time. Questions outside the documents get a fixed "not found" answer.

Document ingestion: an administrator uploads documents to the documents bucket and starts a Sync on the Knowledge Base. The Knowledge Base chunks the files, creates embeddings and writes the vectors to S3 Vectors; the next question can already use the new content.

Monitoring: Lambda and API Gateway metrics and the Lambda JSON logs go to CloudWatch. Handled Bedrock failures return 502 and are caught by the API 5xx alarm; unhandled failures (missing configuration, timeouts) are caught by the Lambda errors alarm. Alarms notify the SNS topic, which emails the administrator.

## Additional (Optional)

- **Testing**: 10 unit tests for the Lambda function using botocore Stubber (no AWS account needed), and 17 end-to-end cases: 11 in-scope questions (including 2 that need simple reasoning), 2 out-of-scope questions, invalid inputs, a 30-request burst to verify throttling, and a knowledge update test (upload a new document, sync, ask about it). Results on 29 November 2026: 11 of 11 in-scope questions answered correctly with the right source (9 of 11 on the first run, fixed by tightening the prompt and rewriting one document passage); 2 of 2 out-of-scope questions with no invented answer; average latency 0.94 s, maximum 1.16 s; a 30-request burst gave 10 successes, 2 × 429 from API Gateway and 18 × 503 because a new account allows only 10 concurrent Lambda executions, with no 500; the knowledge update case answered correctly right after the sync.
- **Well-Architected**: Security (private buckets, OAC, HTTPS, least-privilege IAM, CORS, input validation, encryption at rest); Reliability (managed multi-AZ services, SDK retries, Versioning, alarms tested with real failures); Performance Efficiency (serverless scaling, CloudFront caching, bounded retrieval and answer size); Cost Optimization (S3 Vectors, Nova Lite, HTTP API, arm64, log retention, Budgets); Operational Excellence (structured logs, dashboard, alarms, documented clean-up).
- **Known limitation**: the MVP API has no sign-in. Mitigations: throttling, input and output limits, CORS restricted to the CloudFront domain, and AWS Budgets alerts.
- **Future work**: Amazon Cognito for sign-in, Amazon DynamoDB for conversation history, automatic Knowledge Base sync when documents change.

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

The generation model is about 76% of the total. When the system is idle, only storage and alarms remain (under 1 USD per month). Cost optimizations: S3 Vectors instead of OpenSearch Serverless (which has a baseline of a few hundred USD per month), a small generation model, bounded tokens per request, HTTP API instead of REST API, arm64 Lambda, 14-day log retention, throttling and AWS Budgets.
