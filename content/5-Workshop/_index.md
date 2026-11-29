---
title: "Workshop"
date: 2026-11-28
weight: 5
chapter: false
pre: " <b> 5. </b> "
---

# Internal Document Q&A Assistant on AWS

#### Overview

This workshop builds a chat assistant that answers employees' questions about internal policies. Employees ask in Vietnamese about annual leave, business travel expenses, IT rules and so on; the system finds the most relevant document passages and generates an answer **with source citations**. The technique is RAG (Retrieval-Augmented Generation) on AWS serverless services, with no servers running all the time.

Main services: Amazon S3, Amazon Bedrock Knowledge Bases, Amazon S3 Vectors, AWS Lambda, Amazon API Gateway (HTTP API), Amazon CloudFront, Amazon CloudWatch, Amazon SNS and AWS IAM. The extension (section 5.9) adds Amazon Cognito, Amazon DynamoDB, Amazon Bedrock Guardrails and AWS WAF. Everything runs in the Asia Pacific (Sydney) Region `ap-southeast-2`, except the WAF web ACL for CloudFront, which AWS requires in `us-east-1`.

All data in this workshop is **simulated**: an employee handbook of a fictional company, AnyCompany Vietnam.

#### Content

1. [Workshop overview](5.1-workshop-overview/)
2. [Prerequisites](5.2-prerequisite/)
3. [Architecture and data flow](5.3-architecture/)
4. [Step 1: Create the Knowledge Base](5.4-knowledge-base/)
5. [Step 2: Backend with Lambda and HTTP API](5.5-backend/)
6. [Step 3: Web interface with S3 and CloudFront](5.6-frontend/)
7. [Step 4: Monitoring with CloudWatch and SNS](5.7-monitoring/)
8. [Testing and measurement](5.8-testing/)
9. [Extension: security and operations](5.9-security/)
10. [Cost and cost optimization](5.10-cost/)
11. [Clean up](5.11-cleanup/)
