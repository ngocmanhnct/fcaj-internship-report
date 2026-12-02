---
title: "Blog 1"
date: 2026-11-28
weight: 1
chapter: false
pre: " <b> 3.1. </b> "
---

# Bedrock reported an IAM permission error, but the real culprit was a quota of zero

+ **Post link:** [https://www.facebook.com/groups/awsstudygroupfcj/posts/2354908918607400/](https://www.facebook.com/groups/awsstudygroupfcj/posts/2354908918607400/)
+ **Published on:** 30/11/2026 (AWS Study Group VN, written in Vietnamese)

### Summary

The post describes building an internal document Q&A chatbot with Amazon Bedrock Knowledge Bases in the Sydney Region on a new AWS account, where the document ingestion step hit three errors that pointed in three different directions: an AWS Marketplace subscription error, an IAM role not authorized to invoke the embedding model, and a `ThrottlingException`. Checking the policy showed that the role already had the permissions, and the throttling error led to the real cause: the on-demand model invocation quotas for Nova Lite and Cohere Embed Multilingual in the account were 0 and marked Not adjustable. The fix was to open an AWS Support case naming the Region and each exact quota; a little over an hour later the quotas had values and a new sync ran without errors, except for one file stuck in FAILED that had to be uploaded again before it could be synced. The post includes two AWS CLI commands for checking the quotas and the status of each file, and its lesson is that when a new account shows several different errors at once, check Service Quotas before changing IAM.

### Screenshot

![Blog 1 post in AWS Study Group](/images/3-BlogsPosted/3.1-Blog1/post.png)
