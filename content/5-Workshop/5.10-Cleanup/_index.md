---
title : "Clean up"
date : 2026-11-28
weight : 10
chapter : false
pre : " <b> 5.10. </b> "
---

Congratulations on completing the workshop! You have built a fully serverless internal document Q&A assistant: a Knowledge Base on S3 Vectors, a Lambda function behind an HTTP API, an interface served through CloudFront OAC, and monitoring with CloudWatch and SNS.

Delete the resources in the order below to avoid further charges. The order goes from the user-facing side inwards, so no remaining resource points to one that has already been deleted.

{{% notice warning %}}
Deletion cannot be undone. Check each resource name (the `rag-` prefix) before deleting, especially if the account holds resources from other projects.
{{% /notice %}}

#### 1. CloudFront

1. **CloudFront** → select the workshop distribution → **Disable**. Wait until **Last modified** shows a timestamp (no longer Deploying), which can take a few minutes.
2. Select the distribution again → **Delete**.
3. **Origin access** (left menu, under Security) → select the OAC you created → **Delete**.

#### 2. Interface bucket

**S3** → select `rag-frontend-<name>-<number>` → **Empty** (type `permanently delete` to confirm) → **Delete** (type the bucket name to confirm).

#### 3. HTTP API

**API Gateway** → select `rag-api` → **Delete**.

#### 4. Lambda and logs

1. **Lambda** → select `rag-query-handler` → **Actions** → **Delete**.
2. **CloudWatch** → **Log groups** → select `/aws/lambda/rag-query-handler` → **Actions** → **Delete log group(s)**. Deleting the function does not delete its log group.

#### 5. Monitoring

1. **CloudWatch** → **Alarms** → select `rag-lambda-errors`, `rag-lambda-slow`, `rag-api-5xx` → **Actions** → **Delete**.
2. **CloudWatch** → **Dashboards** → select `rag-dashboard` → **Delete**.
3. **SNS** → **Topics** → select `rag-alerts` → **Delete**; under **Subscriptions**, delete the email subscription if it is still listed.

#### 6. Knowledge Base

**Bedrock** → **Knowledge Bases** → select `rag-company-kb` → **Delete**.

#### 7. S3 Vectors

Deleting the Knowledge Base does not delete the vector store created with Quick create.

1. **S3** → **Vector buckets** → open the Knowledge Base's vector bucket (the name you noted in Step 1).
2. Select the vector index → **Delete**.
3. Back in the list, select the vector bucket → **Delete**.

#### 8. Documents bucket

**S3** → select `rag-docs-<name>-<number>` → **Empty** → **Delete**. Because Versioning is on, the console's **Empty** action also removes older versions; if any version is left, the bucket cannot be deleted.

#### 9. IAM

1. **IAM** → **Roles** → search for `rag-query-handler` → delete the Lambda role (its inline policy `rag-bedrock-query` goes with it).
2. Search for `AmazonBedrockExecutionRoleForKnowledgeBase` → delete the Knowledge Base service role.
3. **IAM** → **Policies** → filter by **Customer managed**, find the policies containing `KnowledgeBase` that Bedrock created with the service role → **Delete**.

#### 10. Final check

| Where to check | What you should see |
| --- | --- |
| CloudFront | No workshop distribution or OAC left |
| S3 (General purpose buckets and Vector buckets) | No bucket starting with `rag-` and no Knowledge Base vector bucket |
| Lambda, API Gateway, Bedrock Knowledge Bases | No `rag-query-handler`, `rag-api` or `rag-company-kb` |
| CloudWatch, SNS | No workshop alarms, dashboard, log group or topic |
| IAM | No workshop roles or policies |
| Billing and Cost Management | After 1–2 days, no new charges from these services |

{{% notice note %}}
**Screenshot to add:** the Billing page after clean-up with no new charges (`01-billing-after-cleanup.png`).
{{% /notice %}}
<!-- ![Billing after clean-up](/images/5-Workshop/5.10-Cleanup/01-billing-after-cleanup.png) -->
