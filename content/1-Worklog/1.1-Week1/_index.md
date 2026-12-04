---
title: "Week 1 Worklog"
date: 2026-10-12
weight: 1
chapter: false
pre: " <b> 1.1. </b> "
---

### Week 1 objectives

- Understand the FCAJ program rules and evaluation criteria.
- Choose the individual Workshop topic.
- Set up a secure AWS account (Budgets, MFA) and start learning IAM fundamentals.

### Tasks this week

| Day | Tasks | Results | References |
|---|---|---|---|
| Fri, 16/10/2026 | - Read the FCAJ office rules, Workshop requirements, scoring criteria and attendance policy.<br>- Reviewed the First Cloud Journey lab catalog.<br>- Compared three topic options (serverless order processing, monitoring system, document Q&A assistant).<br>- Researched vector store costs for Amazon Bedrock Knowledge Bases (OpenSearch Serverless vs. Amazon S3 Vectors).<br>- Planned the foundational lab learning path.<br>- Created an AWS account through the new sign-up experience (AWS Builder ID, project-based).<br>- Resolved the default project being in "Closed" status by creating a new project in AWS Settings.<br>- Created an AWS Budget to track monthly credit usage.<br>- Lab 000002 (IAM): studied IAM users, groups, roles, policies and the policy JSON structure (Effect, Action, Resource).<br>- Lab 000057 (S3 Static Website): created an S3 bucket, enabled Static website hosting and granted public read access with a bucket policy; then made the bucket private again and served the site through Amazon CloudFront with Origin Access Control (OAC).<br>- Set up the internship report website: forked the FCAJ template, installed Hugo v0.134.3, ran it locally, and filled in student information and the week 1 worklog. | - Identified mandatory requirements: 10 office sessions, 3 events, 3 blog posts, an individual Workshop and a bilingual report.<br>- Selected topic: **Internal Document Q&A Assistant on AWS** (S3, Bedrock Knowledge Bases, S3 Vectors, Lambda, API Gateway, Cognito, DynamoDB, CloudWatch).<br>- Chose S3 Vectors over OpenSearch Serverless to avoid fixed baseline costs.<br>- Account runs on the Free plan ($100 credits, 6 months) in the fixed Region Asia Pacific (Sydney) `ap-southeast-2`.<br>- Found that the new account type does not support console sign-in for IAM users, so the lab's Switch Role section could not be completed; replaced it with an exercise creating the policy `lab02-ReadCompanyDocs` (only `s3:GetObject`) and the Lambda role `lab02-LambdaReadDocsRole`.<br>- Understood the two sides of a role: the trust policy (who can assume it) and the permission policy (what it can do).<br>- Cleaned up the role and policy after the lab.<br>- Successfully hosted a static website on S3 (website endpoint with index and error documents).<br>- Served the website over HTTPS through CloudFront while keeping the bucket private; only the CloudFront distribution can read objects, via OAC and a bucket policy with an `AWS:SourceArn` condition.<br>- Cleaned up: disabled and deleted the CloudFront distribution, deleted the OAC, emptied and deleted the S3 bucket.<br>- Report website runs locally (localhost:1313) in both Vietnamese and English. | [Workshop rules](https://hcm-rules.awsfcaj.com/3-project/)<br>[Scoring criteria](https://hcm-rules.awsfcaj.com/5-scoring/)<br>[First Cloud Journey](https://cloudjourney.awsstudygroup.com/)<br>[S3 Vectors GA](https://aws.amazon.com/blogs/aws/amazon-s3-vectors-now-generally-available-with-increased-scale-and-performance)<br>[Sign up for AWS (new)](https://docs.aws.amazon.com/accounts/latest/reference/sign-in-new.html)<br>[Compare sign-up options](https://docs.aws.amazon.com/accounts/latest/reference/sign-up-for-aws.html)<br>[Lab 000002 – IAM](https://000002.awsstudygroup.com)<br>[Lab 000057 – S3 Static Website](https://000057.awsstudygroup.com)<br>[FCAJ workshop template](https://github.com/thienluhoan/fcj-workshop-template) |

### Week 1 achievements

- Learned the internship stamp requirements and settled the Workshop topic: an internal document Q&A assistant on AWS.
- An AWS account in the Sydney Region with an AWS Budget tracking spend.
- Completed 2 foundation labs: IAM (a policy and a role for Lambda) and S3 Static Website (a private bucket served through CloudFront OAC); cleaned up the lab resources.
- The report website runs locally in Vietnamese and English.

### Challenges and solutions

- The default project created at sign-up was in "Closed" status and the console showed "This project is currently inaccessible". Solution: checked AWS Settings and created a new project.
- The new sign-up experience does not support console sign-in for IAM users, so the IAM lab's Switch Role section could not be followed as written. Solution: checked the AWS documentation and switched to an exercise creating a policy and a role for the Lambda service, covering the same concepts.
