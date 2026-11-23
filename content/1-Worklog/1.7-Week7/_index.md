---
title: "Week 7 Worklog"
date: 2026-11-23
weight: 1
chapter: false
pre: " <b> 1.7. </b> "
---

### Week 7 objectives

- Review the internship stamp requirements (updated 21/11/2026) and plan how to complete them.
- Finalize the Workshop proposal: architecture, services and cost estimate.
- Start learning Lambda and API Gateway to prepare for implementation.

### Tasks this week

| Day | Tasks | Results | References |
|---|---|---|---|
| Mon, 23/11/2026 | - Re-read the Workshop requirements and Workshop standards pages (updated 21/11/2026) and compared them with current progress.<br>- Planned weekly milestones up to the submission deadline and narrowed the Workshop scope to its core.<br>- Checked feasibility in the Sydney Region: S3 Vectors and embedding models for Bedrock Knowledge Bases.<br>- Wrote the 8-section proposal in Vietnamese and English.<br>- Drew the architecture diagram myself in draw.io with the AWS Architecture Icons.<br>- Built a cost estimate in AWS Pricing Calculator for a scenario of 200 employees and about 22,000 questions per month. | - Confirmed that S3 Vectors and Cohere Embed Multilingual are available in Asia Pacific (Sydney).<br>- Completed the bilingual proposal: problem, architecture, service rationale, Well-Architected alignment, timeline and risks.<br>- Architecture diagram covering CloudFront, S3, API Gateway (HTTP API), Lambda, Bedrock Knowledge Bases, S3 Vectors, CloudWatch and SNS.<br>- Estimated cost of about 6.20 USD/month (74.40 USD/12 months); the generation model (Nova Lite) accounts for about 76%.<br>- Proposed 6 cost optimizations (S3 Vectors instead of OpenSearch Serverless, HTTP API, Arm Lambda, token limits, log retention, AWS Budgets). | [Workshop requirements](https://hcm-rules.awsfcaj.com/project/requirement)<br>[Workshop standards](https://hcm-rules.awsfcaj.com/project/standard)<br>[S3 Vectors Regions](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors-regions-quotas.html)<br>[Bedrock Knowledge Bases – Regions & models](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-supported.html)<br>[Cost estimate](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd) |
| | | | |
| | | | |

### Week 7 achievements

- (To be filled at the end of the week)

### Challenges and solutions

- The "Average requests per minute" field in Pricing Calculator only accepts integers. Solution: converted 22,000 requests/month into 1 request/minute over 12 hours/day, keeping the total load unchanged.
- S3 Vectors is not a separate service in Pricing Calculator. Solution: found and configured it under Amazon S3 (S3 Vectors feature).
- Entering API Gateway requests in the wrong unit (millions) produced a hugely inflated estimate. Solution: reviewed every line on the summary page and corrected the unit.
