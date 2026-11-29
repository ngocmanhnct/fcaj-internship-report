---
title : "Step 1: Create the Knowledge Base"
date : 2026-11-28
weight : 4
chapter : false
pre : " <b> 5.4. </b> "
---

This step builds the assistant's "memory": an S3 bucket holding the documents, and a Knowledge Base that reads the bucket, splits the documents into chunks, creates embeddings and stores the vectors in Amazon S3 Vectors.

**Goal:** a test question in the console returns a correct answer whose citation points to the right source file.

#### 1. Create the documents bucket

1. Open **Amazon S3** → **Create bucket**.
2. **Bucket type**: General purpose. **Bucket name**: `rag-docs-<name>-<number>`.
3. **Block all public access**: keep it on.
4. **Bucket Versioning**: select **Enable**.
5. **Default encryption**: keep the default, **SSE-S3**.
6. Click **Create bucket**.

Why: the bucket is private, so only the Knowledge Base can read it through its IAM role and nobody can reach it directly from the Internet. Versioning keeps older versions when a document is overwritten or deleted by mistake. SSE-S3 encrypts data at rest at no extra cost.

{{% notice note %}}
**Screenshot to add:** the bucket's Properties tab showing Bucket Versioning Enabled and Default encryption SSE-S3 (`01-bucket-properties.png`).
{{% /notice %}}
<!-- ![Documents bucket with Versioning and SSE-S3 encryption](/images/5-Workshop/5.4-Knowledge-Base/01-bucket-properties.png) -->

#### 2. Upload the sample documents

1. Open the new bucket → **Upload** → **Add files**.
2. Select the 4 files in `workshop-src/sample-docs/`: `chinh-sach-nghi-phep.md`, `quy-dinh-cong-tac-phi.md`, `huong-dan-it.md`, `quy-trinh-nhan-viec-moi.md`.
3. Click **Upload**.

Do not upload the file in `upload-later/` yet. It is used to test knowledge updates in the [testing section](../5.8-testing/).

{{% notice note %}}
**Screenshot to add:** the 4 files listed in the bucket (`02-uploaded-docs.png`).
{{% /notice %}}
<!-- ![Four sample documents in the bucket](/images/5-Workshop/5.4-Knowledge-Base/02-uploaded-docs.png) -->

#### 3. Create the Knowledge Base

1. Open **Amazon Bedrock** → **Knowledge Bases** → open the **Create Managed KB** menu → select **Unstructured Vector Store KB** (a Knowledge Base with a vector store for text documents).
2. Details page: **Knowledge Base name** `rag-company-kb`; **IAM permissions**: select **Create and use a new service role** (Bedrock creates a role that can read the documents bucket and write to the vector store); **Data source**: select **Amazon S3** → **Next**.
3. Data source page: **S3 URI**: click **Browse S3** and select the `rag-docs-<name>-<number>` bucket; keep the default parser and **Default chunking** (about 300 tokens per chunk) → **Next**.
4. Embeddings and vector store page: under **Embeddings model**, click **Select model** and choose **Cohere** → **Embed Multilingual v3**, inference type **On-demand**.
5. **Vector store**: select **Quick create a new vector store** → **Amazon S3 Vectors** → **Next**.
6. **Review** page: check the settings → **Create Knowledge Base**. Creation takes a few minutes.

The Bedrock console changes often. If the button names in your console differ, choose: a Knowledge Base with a vector store, an Amazon S3 data source, the Cohere Embed Multilingual v3 embeddings model and the Amazon S3 Vectors vector store.

Why S3 Vectors: Amazon OpenSearch Serverless has a fixed baseline cost even when nobody asks anything, while S3 Vectors charges only for storage and queries. For a small document set and low traffic, S3 Vectors is far cheaper; the trade-off is slightly higher query latency, which is acceptable for a chat application.

Why Cohere Embed Multilingual v3: it supports many languages, including Vietnamese, so Vietnamese questions are matched to Vietnamese passages by meaning more accurately.

{{% notice note %}}
**Screenshot to add:** the Knowledge Base details page showing the Cohere Embed Multilingual v3 embeddings model and the Amazon S3 Vectors vector store (`03-kb-config.png`).
{{% /notice %}}
<!-- ![Knowledge Base configuration](/images/5-Workshop/5.4-Knowledge-Base/03-kb-config.png) -->

#### 4. Sync the data

1. In `rag-company-kb`, under **Data source**, select the data source you created → **Sync**.
2. Wait for the sync to finish, then open the sync history and check that all 4 documents were ingested with no failed files.

Sync is where the real work happens: reading files, chunking, calling Cohere to embed each chunk, and writing the vectors to S3 Vectors. Whenever you add, change or delete documents in the bucket, sync again so the Knowledge Base sees the change.

{{% notice note %}}
**Screenshot to add:** the completed sync history with the number of ingested documents (`04-sync-complete.png`).
{{% /notice %}}
<!-- ![Sync completed](/images/5-Workshop/5.4-Knowledge-Base/04-sync-complete.png) -->

#### 5. Test in the console

1. Click **Test Knowledge Base**.
2. **Select model**: choose **Amazon Nova Lite**.
3. Ask these three questions one by one:
   + `Nhân viên chính thức được bao nhiêu ngày phép năm?` (How many days of annual leave does a permanent employee get?)
   + `Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu?` (What is the hotel limit on an overseas business trip?)
   + `Mật khẩu phải dài tối thiểu bao nhiêu ký tự?` (What is the minimum password length?)
4. For each answer, open the source details (**Show source details**) to see the cited passage.

Expected result: the answers give the exact figures from the documents (12 days, 120 USD per night, 12 characters) and the sources point to the right files (`chinh-sach-nghi-phep.md`, `quy-dinh-cong-tac-phi.md`, `huong-dan-it.md`).

{{% notice note %}}
**Screenshot to add:** an answer in the console with the source details open (`05-kb-test.png`).
{{% /notice %}}
<!-- ![Testing the Knowledge Base in the console](/images/5-Workshop/5.4-Knowledge-Base/05-kb-test.png) -->

#### 6. Note down values for the next steps

| Value | Where to find it | Used in |
| --- | --- | --- |
| Knowledge Base ID | Knowledge Base details page | Lambda environment variable `KB_ID`, IAM policy |
| Account ID (12 digits) | Top-right corner of the console | IAM policy |
| S3 vector bucket and vector index names | Vector store section of the Knowledge Base | Clean up |
| Knowledge Base service role name | IAM permissions section | Clean up |

#### Common issues

| Symptom | Cause and fix |
| --- | --- |
| Amazon S3 Vectors is not in the vector store list | Check that the Region is Sydney and that **Quick create a new vector store** is selected. Do not pick OpenSearch Serverless because of its fixed baseline cost. |
| Model access error | Check the model pages in the **Model catalog**; the account must be able to use both Cohere Embed Multilingual v3 and Amazon Nova Lite. |
| Sync fails or skips files | Check that the file formats are supported and that the bucket is in the same Region as the Knowledge Base. |
| The test answer says nothing was found | The data has not been synced or the sync is not finished; check the sync history. |
| Sync fails with "AWS Marketplace subscription cannot be completed"; a test query fails with "The knowledge base IAM role is not authorized to invoke the embedding model" although the role has `bedrock:InvokeModel`; calling Nova Lite fails with `ThrottlingException` "Too many tokens per day" | The account's on-demand model quotas are 0. Open **Service Quotas** → **Amazon Bedrock** and look for "On-demand model inference requests per minute for Amazon Nova Lite" and "... for Cohere Embed Multilingual". If they are 0 and cannot be adjusted, open an AWS Support case (type Account, category Service Quotas) with the Region and quota names. This account hit exactly this problem during the workshop; a little over an hour after the case was opened, the quotas had values (Nova Lite 20 requests per minute, Cohere 200 requests per minute) even though the case had no reply yet. |
| One file shows **FAILED** "The server encountered an internal error while processing the request" and syncing again does not help | Upload the same file again (creating a new version), then sync. During the workshop, `huong-dan-it.md` failed this way after the syncs that ran while the quotas were 0; uploading it again fixed it. Check the status of each file with `aws bedrock-agent list-knowledge-base-documents`. |

#### Cost of this step

Syncing a few small files uses only a few thousand embedding tokens, which is close to zero. Each test question costs less than 1 cent. Keep these resources for the next steps.
