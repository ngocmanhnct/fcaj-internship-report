---
title : "Cost and cost optimization"
date : 2026-11-28
weight : 10
chapter : false
pre : " <b> 5.10. </b> "
---

#### 1. Cost of doing the workshop

Almost every service in this workshop is billed by usage, so doing the workshop costs very little:

+ **Amazon Bedrock:** each question costs about 0.0003 USD (measured at about 4,580 input tokens and 50 output tokens with Nova Lite when retrieving 10 chunks). Around 100 test questions cost a few cents. Syncing a few small documents is close to zero.
+ **Lambda, API Gateway, CloudFront, S3, S3 Vectors:** with a few hundred requests and a few MB of data, the cost is close to zero.
+ **CloudWatch:** 3 alarms and 1 dashboard; free within the Free Tier, otherwise about 0.10 USD per alarm per month.
+ **Extension (section 5.9):** Cognito, DynamoDB and Guardrails with a few dozen test questions cost a few cents. AWS WAF, however, has a fixed hourly charge (5 USD per month for the web ACL, 1 USD per month per rule), about 0.23 USD for each day you keep the web ACL.

The estimated total is **under 1 USD** if you clean up right after finishing; with the extension, add about 0.23 USD for each day you keep WAF.

![Actual cost from 1 November to 13 December 2026 in Cost Explorer](/images/5-Workshop/5.10-Cost/01-actual-cost.png)

*Cost Explorer from 1 November to 13 December 2026, grouped by service, with the Credit charge type excluded to show the real usage cost (the December figures are estimates up to the day of the screenshot). Without the filter the total is 0 USD, because the Free plan credits covered all of it.*

The actual figures match the estimate above:

+ 3.09 USD in total for building, testing and keeping the system running while it waits for review.
+ AWS WAF accounts for 2.93 USD (about 95%), in line with about 0.23 USD for each day the web ACL is kept.
+ Bedrock is only 0.15 USD for all the test questions. Cohere Embed, S3, Lambda, API Gateway, CloudFront, DynamoDB, Cognito and CloudWatch are each under 0.01 USD.
+ Without WAF, the rest comes to about 0.16 USD, under the 1 USD estimate.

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

Measured with the Amazon Bedrock `InputTokenCount` and `OutputTokenCount` metrics in CloudWatch (2 December): with 5 retrieved passages each question used about 2,700 input tokens; with 7 passages about 3,450; with 10 passages (the current setting, so managers still get the right passage, see [section 5.8](../5.8-testing/)) about 4,580. Real answers used only about 45–50 output tokens, far fewer than the 300 assumed. Nova Lite output tokens cost 4 times as much as input tokens, so with the 10-passage measurements Nova Lite comes to about 7.0 USD per month and the base total to about 8.5 USD per month (the table above keeps the AWS Pricing Calculator figures). Compared with 7 passages, that is about 1.7 USD more per month.

##### Extension (section 5.9)

The items below are calculated from the public price lists of [Amazon Bedrock](https://aws.amazon.com/bedrock/pricing/), [AWS WAF](https://aws.amazon.com/waf/pricing/), [Amazon Cognito](https://aws.amazon.com/cognito/pricing/) and [Amazon DynamoDB](https://aws.amazon.com/dynamodb/pricing/on-demand/), with the same load assumptions:

| Service | Main configuration | Cost per month |
| --- | --- | --- |
| Amazon Cognito (Essentials) | 200 monthly active users | 0.00 USD (the first 10,000 MAUs are free and do not expire after 12 months) |
| Amazon DynamoDB (on-demand) | 22,000 counter updates, about 2,000 feedback items; items expire through TTL | 0.02 USD |
| Bedrock Guardrails – prompt attack | 22,000 questions × 1 text unit (up to 1,000 characters), 0.15 USD per 1,000 text units | 3.30 USD |
| Bedrock Guardrails – regex for ID and phone numbers | Applied to answers | 0.00 USD (regex filters are free) |
| AWS WAF | 1 web ACL (5 USD), 2 rules (1 USD each), about 50,000 requests (0.60 USD per million) | 7.03 USD |
| Lambda `rag-kb-sync`, S3 Event Notifications | A few dozen runs per month | 0.00 USD (within the Free Tier) |
| Document manager role (`/docs`, presigned upload URLs) | A few dozen actions per month, files go straight to S3 | 0.00 USD (within the Free Tier) |
| Nova Lite parser | PDF files only, a few pages per update | under 0.01 USD |
| **Extension subtotal** | | **10.35 USD per month** |
| Grounding check (if enabled) | 22,000 questions × about 8 text units (retrieved passages, question and answer all count), 0.10 USD per 1,000 text units | 17.60 USD |

| Option | AWS Pricing Calculator | Measured tokens (10 chunks) | 12 months (measured) |
| --- | --- | --- | --- |
| Base system (sections 5.4–5.7) | 6.20 USD/month | 8.50 USD/month | 102.00 USD |
| Base + extension (default, grounding check off) | 16.55 USD/month | 18.85 USD/month | 226.20 USD |
| Base + extension + grounding check | 34.15 USD/month | 36.45 USD/month | 437.40 USD |

Observations:

+ The extension raises the cost about 2.2 to 2.7 times, which is still under 0.10 USD per employee per month.
+ WAF is the largest item and a fixed one: about 7 USD per month even when nobody asks anything. From 1 February 2027, AWS changes how WAF is billed: the web ACL and rule fees are removed and replaced by 0.01 USD per hour for each protected resource (about 7.30 USD per month). For this project the WAF total stays almost the same, about 7.33 USD per month.
+ The grounding check is billed on the retrieved passages as well, so on its own it costs more than twice the whole base system. Together with the Classic tier not supporting Vietnamese, this is the second reason it is off by default.

#### 3. Cost when the system is idle

When nobody asks anything, Bedrock, Lambda, API Gateway and CloudFront cost nothing. Only storage (a few MB on S3 and S3 Vectors) and the alarms remain, under 1 USD per month in total. This is a major advantage of a serverless architecture over servers that run all the time.

The exception is the extension's AWS WAF: about 7 USD per month even with no requests. Cognito, DynamoDB and Guardrails cost nothing when unused.

#### 4. Cost optimizations applied

| Optimization | Effect |
| --- | --- |
| Amazon S3 Vectors instead of Amazon OpenSearch Serverless | OpenSearch Serverless charges by the OCUs provisioned per hour (per AWS's 2024 announcement, at least 2 OCUs for production and 1 OCU for dev/test; newer collection groups allow a minimum of 0 OCUs); S3 Vectors needs no provisioned capacity and costs about 0.06 USD per month at this project's load |
| A small generation model (Nova Lite) | Many times cheaper than large models; Nova Micro is an option if quality stays acceptable |
| Token limits per request | Questions up to 500 characters, 10 retrieved chunks, answers up to 400 tokens |
| HTTP API instead of REST API, arm64 Lambda | Lower price per request and per Lambda GB-second |
| 14-day log retention | Logs are not stored and billed forever |
| AWS Budgets and throttling | Early warning when spending looks unusual; blocks bursts of calls that would run up the Bedrock bill |
| JWT authorizer on API Gateway (extension) | Requests without sign-in are rejected before reaching Lambda, so they cost nothing in Lambda or Bedrock |
| 50 questions per user per day (extension) | Caps the Bedrock cost of each account, even a leaked one |
| Regex filters instead of the built-in PII filter (extension) | Regex filters are free and recognize 12-digit Vietnamese ID numbers; the built-in PII filter costs 0.10 USD per 1,000 text units and has no Vietnamese ID type |
| Grounding check off by default (extension) | Saves about 17.60 USD per month while the feature does not support Vietnamese |
| DynamoDB on-demand with TTL (extension) | No charge for idle read/write capacity; old items expire without delete charges |
| Advanced parser for PDF only (extension) | `.md` files use the default parser, with no model tokens |

Further options if usage grows: cache answers to frequent questions, try Nova Micro, or retrieve fewer chunks while quality stays acceptable. Once the account is no longer on the Free plan, consider a CloudFront flat-rate pricing plan: the lowest plan costs 0 USD per month and includes WAF, which fits if traffic stays within the plan's allowance.
