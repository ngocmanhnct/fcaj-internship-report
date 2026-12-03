---
title: "Blogs Posted"
date: 2026-11-28
weight: 3
chapter: false
pre: " <b> 3. </b> "
---

The blog posts below were published in the [AWS Study Group](https://www.facebook.com/groups/awsstudygroupfcj) community.

{{% notice note %}}
**To add:** the link and publication date of Blog 2; the link and a summary for Blog 3 after publishing. The Blog 3 title is a working title; change it to the title you actually publish.
{{% /notice %}}

### [Blog 1 – Bedrock reported an IAM permission error, but the real culprit was a quota of zero](3.1-blog1/)

Three different errors while ingesting documents into Bedrock Knowledge Bases on a new AWS account (Marketplace, IAM and throttling) turned out to share one cause: on-demand model quotas of zero. The post shows how to spot this in Service Quotas, get the quotas through an AWS Support case, and recover a file stuck in FAILED after syncing again. Published on 30/11/2026 (in Vietnamese).

### [Blog 2 – Private S3 + CloudFront OAC: edited files still show the old version, and missing files return 403](3.2-blog2/)

Two problems when hosting a static site from a private S3 bucket behind CloudFront OAC, both reproduced in CloudShell: an edited file still showing the old version because the CachingOptimized cache policy keeps files for up to 24 hours (fixed with an invalidation or versioned file names), and a missing file returning 403 instead of 404 because CloudFront has no `s3:ListBucket` permission. The post lists the two fixes from the AWS documentation and the caveat of each.

### [Blog 3 – A document Q&A chatbot for about 6 USD a month with Bedrock Knowledge Bases and S3 Vectors](3.3-blog3/)

[To add: a 2–3 sentence summary after posting]
