---
title: "Blog 2"
date: 2026-11-28
weight: 2
chapter: false
pre: " <b> 3.2. </b> "
---

# Private S3 + CloudFront OAC: edited files still show the old version, and missing files return 403

+ **Post link:** [https://www.facebook.com/groups/awsstudygroupfcj/posts/2357006768397615/](https://www.facebook.com/groups/awsstudygroupfcj/posts/2357006768397615/)
+ **Published on:** 03/12/2026 (AWS Study Group VN, written in Vietnamese)

### Summary

The post covers two problems hit while hosting a static web front end from a private S3 bucket behind Amazon CloudFront with Origin Access Control (OAC), both reproduced in CloudShell. First, after a file was overwritten, CloudFront still served the old version (`x-cache: Hit`), because the CachingOptimized cache policy keeps files for up to 24 hours when they have no `Cache-Control` header. The post shows how to create an invalidation (the first 1,000 paths each month are free) and recommends versioned file names for the long term, noting that adding `?v=2` to a link does not help because this policy leaves query strings out of the cache key. Second, a missing file returned 403 AccessDenied instead of 404, because S3 returns 404 only to callers with `s3:ListBucket`, while CloudFront is granted only `s3:GetObject`. The post gives the two fixes from the AWS documentation, granting `s3:ListBucket` (while keeping a default root object) or a custom error response (which applies to the whole distribution), and ends with a `curl` command that shows a file's status code and cache state.

### Screenshot

{{% notice note %}}
**Screenshot to add:** the post in the group, saved as `static/images/3-BlogsPosted/3.2-Blog2/post.png`; then remove `<!--` and `-->` from the image line below.
{{% /notice %}}
<!-- ![Blog 2 post in AWS Study Group](/images/3-BlogsPosted/3.2-Blog2/post.png) -->
