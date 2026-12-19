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
+ An administrator only needs to upload new documents to S3 and sync; the assistant can use the new knowledge without any code change. In the extension, the people who own the documents (the document manager role) upload, change who can see, and withdraw documents on the web page themselves, with no AWS account.

The technique is **RAG (Retrieval-Augmented Generation)**: before generating an answer, the system retrieves relevant passages and puts them into the prompt, so the model answers from the company's own data rather than from its general knowledge.

[![Architecture of the internal document Q&A assistant, full version with the extension](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

*The full architecture after the extension (click the image to view it full size). The base version is explained in [section 5.3](../5.3-architecture/), and the extension components (dashed orange frames) in [section 5.9](../5.9-security/). Diagram labels are in Vietnamese.*

#### Results

| Criterion | Result | Details |
| --- | --- | --- |
| Correct answers with the right sources | 28/28 test questions with the employee account, 14/14 with the manager account | [Section&nbsp;5.8](../5.8-testing/) |
| Unit tests | 35/35 pass, run locally without an AWS account | [Section&nbsp;5.8](../5.8-testing/) |
| Latency | 0.94 seconds on average, 1.12 seconds at p90, covering both retrieval and answer generation (measured from CloudShell on 29 November) | [Section&nbsp;5.8](../5.8-testing/) |
| Security | Cognito sign-in, documents filtered by group at retrieval time, Guardrails blocking prompt attacks and masking ID card and phone numbers, WAF rate limiting | [Section&nbsp;5.9](../5.9-security/) |
| Knowledge updates | Upload a document to S3 and the Knowledge Base syncs by itself, with no code changes; the document manager role uploads, relabels and deletes documents on the web page (7/7 test cases pass) | [Section&nbsp;5.9](../5.9-security/) |
| Running cost for 200 employees | About 8.5 USD per month for the base system based on measured tokens; the extension adds about 10.35 USD per month | [Section&nbsp;5.10](../5.10-cost/) |
| Clean-up | A step-by-step deletion guide in the right order, with a final checklist | [Section&nbsp;5.11](../5.11-cleanup/) |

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
| Amazon Cognito (extension) | Sign-in, with users split into employee, manager and document manager groups |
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
+ (Extension) Prepare it for real use: sign-in, document access by group, Guardrails, usage limits, WAF, automatic sync when documents change, reading scanned PDFs, and a document management page for people without an AWS account.

#### Workshop roadmap

| Section | What you do | Time (estimate) |
| --- | --- | --- |
| [5.2 Prerequisites](../5.2-prerequisite/) | Check the account, the Sydney Region, Bedrock models, tools and sample code | 15 minutes |
| [5.3 Architecture](../5.3-architecture/) | Understand the question-answering flow and why each service was chosen | 10 minutes |
| [5.4 Knowledge Base](../5.4-knowledge-base/) | Create the document bucket and a Knowledge Base on S3 Vectors, sync and test | 45 minutes |
| [5.5 Backend](../5.5-backend/) | A Lambda function calling `RetrieveAndGenerate` behind the HTTP API `POST /ask` | 60 minutes |
| [5.6 Web interface](../5.6-frontend/) | The chat interface on private S3 with CloudFront OAC | 30 minutes |
| [5.7 Monitoring](../5.7-monitoring/) | Dashboard, alarms and email alerts through SNS | 30 minutes |
| [5.8 Testing](../5.8-testing/) | Unit tests, end-to-end tests and latency measurement | 30 minutes |
| [5.9 Extension](../5.9-security/) | Sign-in, document access control, Guardrails, WAF, automatic sync, scanned PDFs, document manager role | 60 minutes |
| [5.10 Cost](../5.10-cost/) | Estimate, measured figures and optimizations | 10 minutes |
| [5.11 Clean up](../5.11-cleanup/) | Delete resources in the right order | 20 minutes |

#### Quick facts

+ **Region:** Asia Pacific (Sydney) `ap-southeast-2`.
+ **Time required:** about 4 hours for the base version, plus about 1 hour for the extension (the total of the roadmap above).
+ **Cost of doing the workshop:** estimated under 1 USD if you clean up right after finishing; the extension adds about 0.23 USD for each day you keep WAF. The actual cost up to 13 December was 3.09 USD, of which WAF was 2.93 USD, because the system is kept running until the review (details in [section 5.10](../5.10-cost/)).
+ **Data:** a simulated employee handbook of the fictional company AnyCompany Vietnam.
+ **Source code:** the [workshop-src folder on GitHub](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src).

#### Demo

Running interface: <https://d1bq1lk7wg4hpm.cloudfront.net>. The page requires signing in with a Cognito account (three test accounts, employee, manager and document manager, not public). After the workshop is approved, the system will be deleted as described in section 5.11 and this link will stop working.

Demo video (4:46, in Vietnamese with Vietnamese subtitles): <https://youtu.be/RjkagTCufV0>. It is recorded on the live system: answers with sources, role-based access, Guardrails, API protection, automatic sync on upload, the document manager role, monitoring, testing and cost. The voice-over is generated with ElevenLabs (elevenlabs.io); emails and resource IDs in the video are masked.

{{< youtube RjkagTCufV0 >}}
