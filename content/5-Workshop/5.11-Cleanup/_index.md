---
title : "Clean up"
date : 2026-11-28
weight : 11
chapter : false
pre : " <b> 5.11. </b> "
---

Congratulations on completing the workshop! You have built a fully serverless internal document Q&A assistant: a Knowledge Base on S3 Vectors, a Lambda function behind an HTTP API, an interface served through CloudFront OAC, and monitoring with CloudWatch and SNS. If you also did section 5.9, it adds Cognito sign-in, document access control, Guardrails, usage limits, WAF and the document manager role.

Delete the resources in the order below to avoid further charges. The order goes from the user-facing side inwards, so no remaining resource points to one that has already been deleted.

{{% notice warning %}}
Deletion cannot be undone. Check each resource name (the `rag-` prefix) before deleting, especially if the account holds resources from other projects.
{{% /notice %}}

#### 0. Extension (if you did section 5.9)

Delete the extension first, starting with AWS WAF because it has a fixed hourly charge.

1. **Remove WAF from CloudFront:** **CloudFront** → select the distribution → **Security** tab → **Edit** → in **Web Application Firewall (WAF)**, turn protection off (**Disable AWS WAF protection**) → **Save changes**. This only detaches the web ACL from the distribution; it does not delete it.
2. **Delete the web ACL:** **WAF & Shield** → **Web ACLs** → choose the **Global (CloudFront)** list → select `rag-web-acl` → **Delete**.
3. **Cognito:** **Cognito** → **User pools** → select `rag-users` → **Delete**. If the console says the user pool still has a domain, open `rag-users` → **Branding** → **Domain**, delete the domain first, then delete the user pool again.
4. **DynamoDB:** **DynamoDB** → **Tables** → select `rag-usage` and `rag-feedback` → **Delete**.
5. **Guardrail:** **Bedrock** → **Guardrails** → select `rag-guardrail` → **Delete** (its published versions go with it).
6. **Automatic sync Lambda:** **S3** → documents bucket → **Properties** tab → **Event notifications** → select `rag-kb-sync` → **Delete**. Then **Lambda** → `rag-kb-sync` → **Actions** → **Delete**, and **CloudWatch** → **Log groups** → delete `/aws/lambda/rag-kb-sync`.
7. **IAM:** **IAM** → **Roles** → delete `rag-kb-sync-role`.

The rest of the extension goes with the resources that contain it in the steps below: the `rag-api` origin and the `/ask`, `/feedback`, `/docs`, `/docs/*` behaviors with the distribution (step 1); the JWT authorizer, the `/feedback` route and the 4 `/docs` routes with the HTTP API (step 3); the `quan-ly-tai-lieu` group with the `rag-users` user pool (item 3 of the list above); the `rag-docs-nova` data source with the Knowledge Base (step 6); the metadata files and the CORS configuration with the documents bucket (step 8); the inline policies `rag-extension`, `rag-doc-admin` and `rag-kb-parsing` with their roles (step 9).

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

1. **IAM** → **Roles** → search for `rag-query-handler` → delete the Lambda role (its inline policy `rag-bedrock-query`, and `rag-extension` and `rag-doc-admin` if you did the extension, go with it).
2. Search for `AmazonBedrockExecutionRoleForKnowledgeBase` → delete the Knowledge Base service role (with the inline policy `rag-kb-parsing` if you did the extension).
3. **IAM** → **Policies** → filter by **Customer managed**, find the policies containing `KnowledgeBase` that Bedrock created with the service role → **Delete**.

#### 10. Final check

| Where to check | What you should see |
| --- | --- |
| CloudFront | No workshop distribution or OAC left |
| WAF & Shield (Global (CloudFront)) | No `rag-web-acl` |
| Cognito, DynamoDB, Bedrock Guardrails | No `rag-users`, `rag-usage`, `rag-feedback` or `rag-guardrail` |
| S3 (General purpose buckets and Vector buckets) | No bucket starting with `rag-` and no Knowledge Base vector bucket |
| Lambda, API Gateway, Bedrock Knowledge Bases | No `rag-query-handler`, `rag-kb-sync`, `rag-api` or `rag-company-kb` |
| CloudWatch, SNS | No workshop alarms, dashboard, log group or topic |
| IAM | No workshop roles or policies |
| Billing and Cost Management | After 1–2 days, no new charges from these services |

{{% notice note %}}
**Screenshot to add:** the Billing page after clean-up with no new charges (`01-billing-after-cleanup.png`).
{{% /notice %}}
<!-- ![Billing after clean-up](/images/5-Workshop/5.11-Cleanup/01-billing-after-cleanup.png) -->
