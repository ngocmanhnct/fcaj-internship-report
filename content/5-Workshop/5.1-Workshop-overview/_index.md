---
title : "Workshop overview"
date : 2026-11-28
weight : 1
chapter : false
pre : " <b> 5.1. </b> "
---

#### The problem

In many companies, the HR and IT teams spend a lot of time answering the same questions again and again: "How many days of annual leave do I get?", "What is the hotel limit on a business trip?", "What should I do if I forget my password?". The answers already exist in internal documents, but they are spread across many files, so employees rarely look them up and ask someone instead.

#### The solution

This workshop builds an **internal document Q&A assistant** with a chat interface:

+ Employees ask in Vietnamese, the same way they would ask a colleague.
+ The system finds the most relevant document passages and lets a large language model compose the answer.
+ Every answer comes **with source citations** (file name and excerpt) so users can verify it.
+ If a question is not covered by the documents, the assistant says so instead of making something up.
+ An administrator only needs to upload new documents to S3 and sync; the assistant can use the new knowledge without any code change.

The technique is **RAG (Retrieval-Augmented Generation)**: before generating an answer, the system retrieves relevant passages and puts them into the prompt, so the model answers from the company's own data rather than from its general knowledge.

#### AWS services used

| Service | Role in this workshop |
| --- | --- |
| Amazon S3 | Stores the source documents (private bucket with Versioning) and the web interface files |
| Amazon Bedrock Knowledge Bases | Chunks documents, creates embeddings, retrieves passages and generates answers with citations |
| Amazon S3 Vectors | Stores the vectors of document chunks at low cost |
| Amazon Bedrock (Cohere Embed Multilingual v3, Amazon Nova Lite) | Embedding model with good Vietnamese support, and the answer generation model |
| AWS Lambda | Validates the question, calls the Knowledge Base, formats the answer and the source list |
| Amazon API Gateway (HTTP API) | Exposes the `POST /ask` API with CORS and throttling |
| Amazon CloudFront | Serves the interface over HTTPS and keeps the bucket private with Origin Access Control |
| Amazon CloudWatch, Amazon SNS | Logs, metrics, dashboard, alarms and email notifications |
| AWS IAM | Least-privilege roles for Lambda and the Knowledge Base |
| Amazon Cognito (extension) | Sign-in, with users split into employee and manager groups |
| Amazon DynamoDB (extension) | Counts each user's questions per day, stores 👍/👎 feedback |
| Amazon Bedrock Guardrails (extension) | Blocks prompt attacks, masks ID and phone numbers |
| AWS WAF (extension) | Limits requests per IP, blocks IPs with a bad reputation |

#### What you will be able to do

+ Create a Knowledge Base backed by S3 Vectors and load Vietnamese documents into it.
+ Write a Python Lambda function that calls `RetrieveAndGenerate`, handles errors clearly and writes JSON logs.
+ Expose the function through an HTTP API with throttling and CORS.
+ Host a static web interface securely with a private S3 bucket and CloudFront OAC.
+ Monitor the system with CloudWatch alarms, a dashboard and email notifications through SNS.
+ Test answer quality, measure latency and estimate running costs.
+ (Extension) Prepare it for real use: sign-in, document access by group, Guardrails, usage limits, WAF, automatic sync when documents change, and reading scanned PDFs.

#### Quick facts

+ **Region:** Asia Pacific (Sydney) `ap-southeast-2`.
+ **Time required:** about 3–4 hours, plus about 1 hour for the extension.
+ **Cost of doing the workshop:** estimated under 1 USD if you clean up right after finishing; the extension adds about 0.23 USD for each day you keep WAF (details in [section 5.10](../5.10-cost/)).
+ **Data:** a simulated employee handbook of the fictional company AnyCompany Vietnam.
+ **Source code:** the [workshop-src folder on GitHub](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src).

#### Demo

Running interface: <https://d1bq1lk7wg4hpm.cloudfront.net>. The page requires signing in with a Cognito account (two test accounts, employee and manager, not public). After the workshop is approved, the system will be deleted as described in section 5.11 and this link will stop working.

{{% notice note %}}
**To add:** the link to a 3–5 minute demo video (unlisted YouTube or Google Drive).
{{% /notice %}}
