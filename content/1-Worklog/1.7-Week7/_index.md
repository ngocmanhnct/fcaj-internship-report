---
title: "Week 7 Worklog"
date: 2026-11-23
weight: 7
chapter: false
pre: " <b> 1.7. </b> "
---

### Week 7 objectives

- Review the internship stamp requirements (updated 21/11/2026) and plan how to complete them.
- Finalize the Workshop proposal: architecture, services and cost estimate.
- Start learning Lambda and API Gateway to prepare for implementation.
- Deploy the core of the Workshop on AWS and test it end to end.

### Tasks this week

- Office session (session 3).
- Re-read the Workshop requirements and Workshop standards pages (updated 21/11/2026) and compared them with current progress.
- Planned weekly milestones up to the submission deadline and narrowed the Workshop scope to its core.
- Checked feasibility in the Sydney Region: S3 Vectors and embedding models for Bedrock Knowledge Bases.
- Wrote the 8-section proposal in Vietnamese and English.
- Drew the architecture diagram myself in draw.io with the AWS Architecture Icons.
- Built a cost estimate in AWS Pricing Calculator for a scenario of 200 employees and about 22,000 questions per month.
- Wrote the Workshop source code with help from an AI assistant (Claude): a Python Lambda function that calls the Bedrock Knowledge Bases `RetrieveAndGenerate` API and returns the answer with its sources, an HTML/JavaScript chat interface, and 4 sample documents (leave policy, travel expense rules, IT guide, new employee onboarding).
- Read through the code and ran the unit tests.
- Set up the bilingual Workshop sections on the website and drafts of `summary.md` and `architecture.xml`.
- Wrote an AWS CLI deployment script and an end-to-end test script.
- Deployed the core in the Sydney Region with the script: a document bucket (Versioning on, SSE-S3 encryption), a Knowledge Base with Cohere Embed Multilingual v3 and S3 Vectors, Lambda (Python 3.13, arm64, 512 MB) with an HTTP API, the interface on a private S3 bucket behind CloudFront OAC, and CloudWatch alarms that email through SNS.
- The document sync hit an AWS Marketplace error, an IAM permission error and a `ThrottlingException` in turn; Service Quotas showed on-demand model invocation quotas of 0 for Nova Lite and Cohere Embed Multilingual, so I opened an AWS Support case to request them.
- Ran the end-to-end test suite through the API and measured latency with CloudWatch Logs Insights.
- Turned on GitHub Pages for the report website.
- Booked office sessions for the week of 30/11–4/12 on the Portal.

### Week 7 achievements

- Confirmed that S3 Vectors and Cohere Embed Multilingual are available in Asia Pacific (Sydney).
- Completed the bilingual proposal: problem, architecture, service rationale, Well-Architected alignment, timeline and risks.
- Architecture diagram covering CloudFront, S3, API Gateway (HTTP API), Lambda, Bedrock Knowledge Bases, S3 Vectors, CloudWatch and SNS.
- Estimated cost of about 6.20 USD/month (74.40 USD/12 months); the generation model (Nova Lite) accounts for about 76%.
- Proposed 6 cost optimizations (S3 Vectors instead of OpenSearch Serverless, HTTP API, Arm Lambda, token limits, log retention, AWS Budgets).
- The source code and sample documents live in the `workshop-src/` folder of the report repo.
- The Lambda unit tests passed.
- `deploy/deploy-aws-cli.sh` builds the whole core in one command.
- The Workshop skeleton has placeholders for results and screenshots.
- About an hour after the case was opened, the quotas had values (Nova Lite 20 requests/minute, Cohere 200 requests/minute); a new sync loaded 4/4 documents, and one file stuck in FAILED had to be uploaded again.
- The API returned Vietnamese answers with sources; 11/11 questions were correct with sources after a prompt fix (9/11 on the first run); average latency inside Lambda was 0.94 seconds.
- Throttling test: 10 requests succeeded, 2 got 429 and 18 got 503.
- The interface works on the CloudFront link; opening the S3 link directly returns 403, as designed.
- The report website is public on GitHub Pages.
- Booked Tuesday (1/12), Wednesday (2/12) and Friday (4/12).

### Challenges and solutions

- The "Average requests per minute" field in Pricing Calculator only accepts integers. Solution: converted 22,000 requests/month into 1 request/minute over 12 hours/day, keeping the total load unchanged.
- S3 Vectors is not a separate service in Pricing Calculator. Solution: found and configured it under Amazon S3 (S3 Vectors feature).
- Entering the wrong request unit for API Gateway (millions of requests) skewed the estimate badly. Solution: checked every line on the summary page and corrected the unit.
- The Knowledge Base sync reported three different errors although the role had the permissions it needed. The cause was a new account with on-demand model invocation quotas of 0. Solution: opened an AWS Support case naming the Region and each quota (details in Blog 1).
- The first test run got only 9/11 questions right. Solution: tightened the answer prompt and reran it to 11/11.

### References

- [Workshop requirements](https://hcm-rules.awsfcaj.com/project/requirement)
- [Workshop standards](https://hcm-rules.awsfcaj.com/project/standard)
- [S3 Vectors Regions](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors-regions-quotas.html)
- [Bedrock Knowledge Bases – Regions & models](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base-supported.html)
- [Cost estimate](https://calculator.aws/#/estimate?id=ab348f8ed6510ef82eb36e600d19a17de452e1fd)
- [Bedrock Knowledge Bases](https://docs.aws.amazon.com/bedrock/latest/userguide/knowledge-base.html)
- [RetrieveAndGenerate API](https://docs.aws.amazon.com/bedrock/latest/APIReference/API_agent-runtime_RetrieveAndGenerate.html)
- [Lambda with Python](https://docs.aws.amazon.com/lambda/latest/dg/lambda-python.html)
- [Amazon Bedrock quotas](https://docs.aws.amazon.com/bedrock/latest/userguide/quotas.html)
- [Amazon S3 Vectors](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-vectors.html)
- [HTTP API](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api.html)
- [CloudFront OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)
- [Workshop section 5.4](../../5-workshop/5.4-knowledge-base/)

Note: this week I used an AI assistant (Claude) to help write code, run the deployment script and run tests.
