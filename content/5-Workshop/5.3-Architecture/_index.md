---
title : "Architecture and data flow"
date : 2026-11-28
weight : 3
chapter : false
pre : " <b> 5.3. </b> "
---

![Architecture of the internal document Q&A assistant](/images/2-Proposal/architecture.drawio.png)

#### Question and answer flow

The numbers below match the numbers on the diagram (the diagram labels are in Vietnamese).

1. **Load the interface (HTTPS):** the user opens the web page through Amazon CloudFront. CloudFront fetches `index.html`, `app.js` and `style.css` from the frontend S3 bucket. The bucket is private; only CloudFront can read it, thanks to Origin Access Control (OAC).
2. **Send the question:** the browser sends `POST /ask` with the body `{"question": "..."}` to Amazon API Gateway (HTTP API). API Gateway enforces CORS and throttling.
3. **Invoke:** API Gateway invokes the Lambda function `rag-query-handler`.
4. **RetrieveAndGenerate:** Lambda validates the question (not empty, at most 500 characters) and calls the Bedrock Knowledge Bases `RetrieveAndGenerate` API with a Vietnamese prompt.
5. **Find related vectors:** the Knowledge Base turns the question into a vector with Cohere Embed Multilingual v3 and finds the 10 closest document chunks in Amazon S3 Vectors.
6. **Generate the answer:** the Knowledge Base puts those chunks into the prompt, calls Amazon Nova Lite to generate the answer, and marks which part of the answer comes from which chunk (citations).

Lambda receives the result, merges citations from the same file into a source list, and returns the JSON `{"answer": "...", "sources": [...]}` to the browser through API Gateway.

#### Document ingestion flow (the Sync line on the diagram)

1. An administrator uploads documents (`.md`, `.txt`, `.pdf`, `.docx`, …) to the documents S3 bucket.
2. The administrator clicks **Sync** on the Knowledge Base. The Knowledge Base reads each file, splits it into chunks of about 300 tokens (default chunking), creates an embedding for each chunk and writes the vectors to S3 Vectors.
3. From the next question on, the assistant can use the new content. No code change or redeployment is needed.

#### Monitoring flow

+ Lambda writes one JSON log line per request (latency, number of sources, error code) to Amazon CloudWatch Logs. Lambda and API Gateway send their metrics (requests, errors, duration) to CloudWatch automatically.
+ Three CloudWatch alarms watch Lambda errors, Lambda duration and API 5xx errors. When a threshold is crossed, the alarm notifies Amazon SNS, and SNS emails the administrator.

#### Why these services

| Service | Why it was chosen | Alternative considered |
| --- | --- | --- |
| Amazon Bedrock Knowledge Bases | Fully managed RAG: chunking, embeddings, retrieval and citations, no custom pipeline to build | A custom LangChain pipeline: more code and more to operate |
| Amazon S3 Vectors | Charged by storage and queries, with no capacity to provision | Amazon OpenSearch Serverless: charged by the OCUs provisioned per hour, with minimum and maximum capacity to configure |
| Cohere Embed Multilingual v3 | Multilingual, including Vietnamese | Amazon Titan Text Embeddings V2 as a fallback |
| Amazon Nova Lite | Small, inexpensive, available in Sydney, good enough to summarize from documents | Larger models: better quality but many times more expensive |
| AWS Lambda | Pay only per request, scales automatically | EC2 or containers: cost money even when idle |
| Amazon API Gateway (HTTP API) | Cheaper and lower latency than REST API, with CORS and throttling | REST API: more features, none needed here |
| Amazon CloudFront + S3 | HTTPS, caching close to users, bucket stays private | S3 static website hosting: HTTP only and the bucket must be public |

#### Mapping to the AWS Well-Architected Framework

| Pillar | How the workshop addresses it |
| --- | --- |
| Operational Excellence | JSON logs for every request, Logs Insights queries, a dashboard, 3 alarms emailing through SNS, 14-day log retention, a complete clean-up guide |
| Security | Private buckets, CloudFront OAC, HTTPS; least-privilege IAM roles (Lambda can read only one Knowledge Base and call only Nova Lite); no access keys in code; CORS limited to the CloudFront domain; input validation; S3 data encrypted with SSE-S3 |
| Reliability | Managed services running across multiple Availability Zones; document Versioning; boto3 retries when Bedrock is busy; clear error codes (400, 429, 502, 504); alarms tested with a real failure |
| Performance Efficiency | Serverless scaling with traffic; CloudFront caching; a deliberate number of retrieved chunks (5) and answer length limit (400 tokens); arm64 Lambda |
| Cost Optimization | S3 Vectors instead of OpenSearch Serverless; Nova Lite; HTTP API; arm64 Lambda; 14-day log retention; AWS Budgets; an estimate of about 6.20 USD per month for 200 employees (about 8.5 USD measured, see section 5.10) |

#### Known limitations

The MVP API has no sign-in: anyone who knows the API address can call it. Mitigations in place:

+ API Gateway throttling at 5 requests per second (bursts up to 10); extra requests get `429` without reaching Bedrock.
+ Questions are limited to 500 characters and answers to 400 tokens, which caps the cost of each request.
+ CORS allows only the CloudFront domain, so other websites cannot embed this API.
+ AWS Budgets sends an email when spending crosses the threshold.

The extension in [section 5.9](../5.9-security/) removes this limitation: sign-in with Amazon Cognito, document access by group, a per-user daily question limit in Amazon DynamoDB, Amazon Bedrock Guardrails, AWS WAF, automatic sync when documents change, and a document manager role so document owners can update documents on the web page. Storing conversation history remains a further extension.
