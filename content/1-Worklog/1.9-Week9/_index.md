---
title: "Week 9 Worklog"
date: 2026-11-26
weight: 9
chapter: false
pre: " <b> 1.9. </b> "
---

### Week 9 (26/11–2/12/2026)

### Objectives

- Finalize the Proposal and deploy the Workshop's core.
- Add security, test the system and document implementation lessons.

### Work completed

- Finalized the bilingual Proposal, architecture diagram and cost estimate.
- Deployed S3, a Bedrock Knowledge Base with S3 Vectors, Lambda, HTTP API, a CloudFront OAC interface, CloudWatch and SNS.
- Resolved a zero model quota by checking Service Quotas, opening an AWS Support case and syncing the documents again.
- Added Cognito, DynamoDB, Guardrails, automatic document sync, a scanned-PDF parser and AWS WAF.
- Added six Word, Excel, PDF, English and manager-only sample documents; retested both user roles.
- Tested alarms with real failures and published Blog 1 and Blog 2.

### Results

- All four documents synced after the quota increase; the core application returned Vietnamese answers with sources.
- Passed 11/11 core questions, 28/28 employee cases and 14/14 manager cases; unit tests passed 26/26.
- Both alarms worked during failure tests; tested document permissions, access limits, Guardrails and WAF.
- Published Blog 1 and Blog 2. The extended design is estimated at about $16.55/month.
- Recorded a limitation: contextual grounding incorrectly blocked some Vietnamese answers, so it was disabled.

### Learning resources

- [Serverless with Lambda and API Gateway 000066](https://000066.awsfcaj.com/)
- [Request a quota increase 000063](https://000063.awsfcaj.com/)
- [AWS Support 000009](https://000009.awsfcaj.com/)
- [CloudWatch 000008](https://000008.awsfcaj.com/)
- [Amazon Cognito 000141](https://000141.awsfcaj.com/)
- [Amazon DynamoDB 000060](https://000060.awsfcaj.com/)
- [AWS WAF 000026](https://000026.awsfcaj.com/)
