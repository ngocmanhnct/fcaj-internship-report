---
title : "Cost and cost optimization"
date : 2026-11-28
weight : 9
chapter : false
pre : " <b> 5.9. </b> "
---

#### 1. Cost of doing the workshop

Almost every service in this workshop is billed by usage, so doing the workshop costs very little:

+ **Amazon Bedrock:** each question costs about 0.0002 USD (about 2,000 input tokens and 300 output tokens with Nova Lite). Around 100 test questions cost a few cents. Syncing a few small documents is close to zero.
+ **Lambda, API Gateway, CloudFront, S3, S3 Vectors:** with a few hundred requests and a few MB of data, the cost is close to zero.
+ **CloudWatch:** 3 alarms and 1 dashboard; free within the Free Tier, otherwise about 0.10 USD per alarm per month.

The estimated total is **under 1 USD** if you clean up right after finishing.

{{% notice note %}}
**To add:** the actual cost after the workshop: a screenshot of **Billing and Cost Management → Bills** or **Cost Explorer** grouped by service (`01-actual-cost.png`).
{{% /notice %}}
<!-- ![Actual cost](/images/5-Workshop/5.9-Cost/01-actual-cost.png) -->

#### 2. Estimate for production use

The estimate was made with the AWS Pricing Calculator for the Asia Pacific (Sydney) Region: [view the estimate](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd).

Load assumptions:

+ 200 employees, each asking about 5 questions per working day, which is about 22,000 questions per month.
+ Each question uses about 2,000 input tokens (prompt, question and retrieved passages) and 300 output tokens.
+ About 50 documents, about 1,500 vectors of 1024 dimensions, updated a few times a month.

| Service | Main configuration | Cost per month |
| --- | --- | --- |
| Amazon Bedrock – Amazon Nova Lite | 22,000 requests, 2,000 input / 300 output tokens each | 4.72 USD |
| Amazon Bedrock – Cohere Embed Multilingual | Embeddings for questions and documents | 0.14 USD |
| AWS Lambda | Arm, 512 MB, 22,000 requests × 5 seconds | 0.00 USD (within the Free Tier) |
| Amazon API Gateway (HTTP API) | 22,000 requests | 0.08 USD |
| Amazon S3 Standard | 1 GB of documents and frontend files | 0.05 USD |
| Amazon S3 Vectors | 1 index, 1,500 vectors, 22,000 queries | 0.06 USD |
| Amazon CloudFront | 1 GB of data transfer | 0.18 USD |
| Amazon CloudWatch | 1 GB of logs, 3 alarms | 0.97 USD |
| **Total** | | **6.20 USD per month (74.40 USD per 12 months)** |

Observation: the answer generation model accounts for about 76% of the total, so it is the main target for optimization. Without the Free Tier, Lambda would still cost less than 1 USD per month.

#### 3. Cost when the system is idle

When nobody asks anything, Bedrock, Lambda, API Gateway and CloudFront cost nothing. Only storage (a few MB on S3 and S3 Vectors) and the alarms remain, under 1 USD per month in total. This is a major advantage of a serverless architecture over servers that run all the time.

#### 4. Cost optimizations applied

| Optimization | Effect |
| --- | --- |
| Amazon S3 Vectors instead of Amazon OpenSearch Serverless | OpenSearch Serverless has a minimum baseline of a few hundred USD per month even with no queries; S3 Vectors costs about 0.06 USD per month at this project's load |
| A small generation model (Nova Lite) | Many times cheaper than large models; Nova Micro is an option if quality stays acceptable |
| Token limits per request | Questions up to 500 characters, 5 retrieved chunks, answers up to 400 tokens |
| HTTP API instead of REST API, arm64 Lambda | Lower price per request and per Lambda GB-second |
| 14-day log retention | Logs are not stored and billed forever |
| AWS Budgets and throttling | Early warning when spending looks unusual; blocks bursts of calls that would run up the Bedrock bill |

Further options if usage grows: cache answers to frequent questions, try Nova Micro, or retrieve fewer chunks while quality stays acceptable.
