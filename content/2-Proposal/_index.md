---
title: "Proposal"
date: 2026-11-23
weight: 2
chapter: false
pre: " <b> 2. </b> "
---

# Internal Document Q&A Assistant on AWS
## A Serverless RAG Solution for Employees to Look Up Company Processes and Policies

### 1. Executive Summary
This project builds a question-answering assistant for a hypothetical company of about 200 employees. Employees ask questions in Vietnamese about internal processes and policies (leave, travel expenses, IT rules, etc.), and the system answers based on the company's document repository with **source citations**. Administrators only need to upload new documents for the system to update its knowledge.

The solution applies Retrieval-Augmented Generation (RAG) on AWS serverless services: Amazon Bedrock Knowledge Bases manages chunking, embedding and retrieval; Amazon S3 Vectors stores vectors at low cost; AWS Lambda and Amazon API Gateway provide the API; and a static web interface is delivered through Amazon CloudFront. The system has no always-on servers, and cost scales with usage.

### 2. Problem Statement
*Current problem*
The HR and IT teams spend a lot of time answering repetitive questions whose answers already exist in documents. Documents are scattered across many files, so employees struggle to find the right information and often ask directly instead of looking it up themselves.

*Solution*
A chat-style Q&A assistant: employees ask in natural language, the system finds the most relevant document passages and uses a large language model to compose an answer, together with the source document names so users can verify it. Answers are grounded only in company documents, reducing the risk of the model making up information.

*Objectives*
- Employees ask questions in Vietnamese and get answers grounded in company documents, with the source document names; when the documents do not cover a question, the system says it found nothing.
- Administrators update the knowledge by uploading new documents to S3 and syncing the Knowledge Base, with no code changes.
- No always-on servers; cost follows usage, estimated at about 6.20 USD/month for 200 employees (section 6).
- Monitoring with email alerts when Lambda fails or latency rises.
- A step-by-step bilingual guide so others can redeploy the solution and clean up its resources.

*Scope*
- In scope: the Q&A web interface, the API, a Knowledge Base on S3 Vectors with sample documents, CloudWatch and SNS monitoring, the cost estimate, and the deployment and clean-up guide.
- Out of the initial scope: sign-in and access control, conversation history, automatic sync (built only if time permits, see section 3), and real company data.

*Data scope*
The project uses **simulated data**: a sample employee handbook written by the student and some public documents. In a real deployment, the company only needs to replace them with its own documents in the S3 bucket.

*Benefits*
- Fewer repetitive questions sent to HR/IT.
- Employees can look up information 24/7 with clear source citations.
- Low operating cost thanks to the serverless architecture and an S3-based vector store.

### 3. Solution Architecture

[![Internal document Q&A assistant architecture](/images/5-Workshop/5.9-Security/01-architecture-extended.png)](/images/5-Workshop/5.9-Security/01-architecture-extended.png)

*The full architecture after the extension (click the image to view it full size). Dashed orange frames mark the extension components; the numbers 1–10, A–C and D–E are explained in [section 5.9](../5-workshop/5.9-security/), and the diagram labels are in Vietnamese. The basic architecture at proposal time is in [section 5.3](../5-workshop/5.3-architecture/).*

*Question-answering flow*
1. The user opens the web interface (S3 + CloudFront) and submits a question.
2. API Gateway receives the request and invokes Lambda.
3. Lambda calls Bedrock Knowledge Bases (`RetrieveAndGenerate`): the Knowledge Base retrieves relevant passages from S3 Vectors, then the model generates an answer with citations.
4. Lambda returns the answer and the list of sources to the interface.

*Document ingestion flow*
1. The administrator uploads documents (PDF, DOCX, TXT) to the source S3 bucket.
2. A Knowledge Base sync runs: documents are chunked, embedded and stored in S3 Vectors.

*AWS services used and rationale*
- *Amazon S3*: stores source documents and hosts the static web interface. Durable, low-cost, and a data source natively supported by Bedrock Knowledge Bases.
- *Amazon Bedrock Knowledge Bases*: a managed RAG service (chunking, embedding, retrieval), so no custom pipeline has to be operated.
- *Amazon S3 Vectors*: the vector store. Chosen over Amazon OpenSearch Serverless because OpenSearch Serverless charges for compute capacity (OCUs) provisioned per hour, which does not suit low traffic; S3 Vectors is billed only by storage and number of queries. Trade-off: higher query latency, which is acceptable for a chat application.
- *Amazon Bedrock (foundation models)*: Cohere Embed Multilingual for embeddings (good Vietnamese support) and Amazon Nova Lite for answer generation (a small, low-cost model). Pay per token, no GPU servers to run.
- *AWS Lambda*: handles Q&A requests, builds the Vietnamese prompt and formats citations. Billed only when it runs.
- *Amazon API Gateway (HTTP API)*: provides the API for the web interface, cheaper than REST API, with throttling to prevent abuse.
- *Amazon CloudFront*: delivers the interface over HTTPS; the S3 bucket stays private using Origin Access Control (OAC).
- *Amazon CloudWatch + Amazon SNS*: logs, metrics, and email alerts when Lambda fails or latency rises.
- *AWS IAM*: each component has its own role following the principle of least privilege.

*Extensions if time permits*: Amazon Cognito (sign-in), Amazon DynamoDB (conversation history), automatic Knowledge Base sync when new documents arrive.

*Extension result* ([section 5.9](../5-workshop/5.9-security/)): Cognito (sign-in, document access by employee and manager group) and automatic sync were built; DynamoDB is used for the daily question limit and 👍/👎 feedback instead of conversation history; AWS WAF and Amazon Bedrock Guardrails were added.

*Alignment with the AWS Well-Architected Framework*
- *Security*: private bucket, CloudFront OAC, least-privilege IAM role for Lambda (allowed to call only the required Knowledge Base), no hard-coded credentials.
- *Reliability*: all services are AWS-managed and scale automatically; Lambda retries and logs errors.
- *Performance Efficiency*: serverless scales with request volume; CloudFront caches the interface.
- *Cost Optimization*: S3 Vectors instead of OpenSearch Serverless, a small generation model, no always-on resources, AWS Budgets cost alerts.
- *Operational Excellence*: CloudWatch dashboard, alarms and a complete clean-up guide.

### 4. Technical Implementation
*Phases*
1. *Research and design*: learn Lambda, API Gateway and Bedrock; draw the architecture; write the proposal.
2. *Build the RAG core*: create the S3 bucket and the Knowledge Base with S3 Vectors, ingest sample documents, write the Lambda function and API.
3. *Interface and monitoring*: Q&A web interface, CloudFront, CloudWatch alarms, SNS.
4. *Evaluation, cost and documentation*: test with a set of sample questions, estimate cost, record a demo video, write the guide and clean-up steps.

*Technical requirements*
- Region: Asia Pacific (Sydney) `ap-southeast-2`.
- Lambda written in Python using the AWS SDK (boto3).
- Static HTML/JavaScript web interface calling the API via `fetch`.

### 5. Timeline & Milestones
- *Week of 23–29/11*: learn Lambda and API Gateway, draw the architecture, finalize the proposal.
- *Week of 30/11–06/12*: Knowledge Base + S3 Vectors + Lambda + API Gateway; Q&A working through the API.
- *Week of 07–13/12*: web interface, CloudFront, CloudWatch alarms, cost estimate.
- *Week of 14–20/12*: testing, demo video, bilingual workshop guide, clean-up.

### 6. Budget Estimation
The estimate was created with AWS Pricing Calculator for the Asia Pacific (Sydney) Region:
[View the estimate on AWS Pricing Calculator](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd)

*Load scenario*
- 200 employees, each asking about 5 questions per working day, roughly 22,000 questions per month.
- Per question: about 2,000 input tokens (question, prompt and retrieved passages) and 300 output tokens.
- About 50 documents, roughly 1,500 vectors with 1,024 dimensions, updated a few times per month.

*Monthly infrastructure cost*

| Service | Main configuration | Cost/month |
|---|---|---|
| Amazon Bedrock – Amazon Nova Lite | 22,000 requests, 2,000 input / 300 output tokens per request | 4.72 USD |
| Amazon Bedrock – Cohere Embed Multilingual | Embeddings for questions and documents (Vietnamese) | 0.14 USD |
| AWS Lambda | Arm, 512 MB, 22,000 requests × 5 seconds | 0.00 USD (within Free Tier) |
| Amazon API Gateway (HTTP API) | 22,000 requests | 0.08 USD |
| Amazon S3 Standard | 1 GB of documents and frontend | 0.05 USD |
| Amazon S3 Vectors | 1 index, 1,500 vectors, 22,000 queries | 0.06 USD |
| Amazon CloudFront | 1 GB data transfer | 0.18 USD |
| Amazon CloudWatch | 1 GB logs, 3 alarms | 0.97 USD |
| **Total** | | **6.20 USD/month (74.40 USD/12 months)** |

*Observation*: the text generation model accounts for about 76% of the total cost, so it is the main focus of optimization. Without the Free Tier, Lambda would cost an estimated less than 1 USD/month.

*Cost optimization*
- Use **Amazon S3 Vectors** instead of Amazon OpenSearch Serverless: OpenSearch Serverless charges by the OCUs provisioned per hour (per AWS's 2024 announcement, at least 2 OCUs for production and 1 OCU for dev/test), while S3 Vectors costs about 0.06 USD/month at this project's load.
- Choose a small generation model (Nova Lite); switch to Nova Micro if answer quality remains acceptable.
- Limit the number of retrieved passages and the answer length to reduce tokens per request.
- Use **HTTP API** instead of REST API and **Arm (Graviton)** Lambda to reduce cost.
- Set a CloudWatch log retention period instead of the default never-expire setting.
- Configure AWS Budgets alerts when spending exceeds a threshold.

### 7. Risk Assessment
*Risk matrix*
- Incorrect answers or answers not found in the documents: high impact, medium likelihood.
- Bedrock costs higher than expected: medium impact, low likelihood.
- A required model not available in the Sydney Region: medium impact, low likelihood.

*Mitigation strategies*
- The prompt instructs the model to answer only from documents and say "not found" when information is missing; sources are always shown.
- AWS Budgets cost alerts; API Gateway throttling; a small generation model.
- Check model availability in the Region before deployment, with an alternative model ready.

### 8. Expected Outcomes
- A working Q&A system that answers in Vietnamese with source citations.
- A step-by-step workshop guide that others can follow to redeploy the solution.
- A cost estimate and lessons learned on cost optimization for RAG applications on AWS.
