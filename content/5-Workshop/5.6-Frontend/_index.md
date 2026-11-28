---
title : "Step 3: Web interface with S3 and CloudFront"
date : 2026-11-28
weight : 6
chapter : false
pre : " <b> 5.6. </b> "
---

This step publishes the chat interface over HTTPS. The interface files live in a private S3 bucket, and Amazon CloudFront is the only thing allowed to read that bucket, thanks to Origin Access Control (OAC).

**Goal:** open `https://<id>.cloudfront.net`, ask a question and see the answer with its sources; opening the S3 address directly is denied (403).

#### 1. Prepare the interface files

The interface has 3 files in [`workshop-src/frontend/`](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src/frontend): `index.html`, `app.js`, `style.css`. Open `app.js` and replace the API address with the Invoke URL from Step 2, adding `/ask` at the end:

```javascript
const API_URL =
  window.RAG_API_URL || "https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask";
```

Main features of the interface (its text is in Vietnamese):

+ A question box with a character counter (500 maximum, matching the Lambda limit); **Enter** sends, **Shift + Enter** adds a new line.
+ Three sample questions users can click right away.
+ A "searching the documents…" state while waiting, and the response time after each answer.
+ An expandable source list showing each cited passage.
+ Friendly error messages for `400`, `429`, `5xx` and network failures; one automatic retry for temporary errors (`429`, `503`, `504`); requests are cancelled after 30 seconds.

Two small but important details in `app.js`:

```javascript
// While a Vietnamese input method (Telex/VNI) is composing, Enter must not send.
if (event.key === "Enter" && !event.shiftKey && !event.isComposing) { ... }

// Always set content with textContent, never innerHTML, so the returned text
// cannot inject HTML or JavaScript into the page (XSS protection).
answer.textContent = data.answer || "Chưa có câu trả lời.";
```

#### 2. Create the interface bucket and upload the files

1. **Amazon S3** → **Create bucket** → **Bucket name**: `rag-frontend-<name>-<number>`, Region Sydney.
2. Keep **Block all public access** on → **Create bucket**.
3. Do not enable **Static website hosting**. CloudFront reads the bucket through the REST endpoint with OAC-signed requests, so the website endpoint is not needed.
4. Open the bucket → **Upload** the 3 files `index.html`, `app.js`, `style.css` (at the root of the bucket).

#### 3. Create the CloudFront distribution

1. Open **Amazon CloudFront** → **Create distribution**.
2. **Origin domain**: select the `rag-frontend-<name>-<number>` bucket (like `rag-frontend-<name>-<number>.s3.ap-southeast-2.amazonaws.com`). Do not use an `s3-website` address, because OAC does not work with the website endpoint.
3. **Origin access**: select **Origin access control settings (recommended)** → **Create new OAC** (keep **Sign requests**).
4. **Viewer protocol policy**: **Redirect HTTP to HTTPS**.
5. **Web Application Firewall (WAF)**: do not enable it, to avoid extra charges.
6. **Default root object**: `index.html`.
7. Click **Create distribution** and wait until the status is **Deployed** (a few minutes).

{{% notice note %}}
**Screenshot to add:** the distribution's origin settings showing Origin access control (`01-cloudfront-oac.png`).
{{% /notice %}}
<!-- ![CloudFront origin access control](/images/5-Workshop/5.6-Frontend/01-cloudfront-oac.png) -->

#### 4. Allow CloudFront to read the bucket

After the distribution is created, the console shows a suggested policy (or offers to update the bucket policy for you). To paste it manually: open the `rag-frontend-<name>-<number>` bucket → **Permissions** → **Bucket policy** → **Edit**, and paste a policy like this:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCloudFrontServicePrincipalReadOnly",
      "Effect": "Allow",
      "Principal": { "Service": "cloudfront.amazonaws.com" },
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::rag-frontend-<name>-<number>/*",
      "Condition": {
        "StringEquals": {
          "AWS:SourceArn": "arn:aws:cloudfront::<ACCOUNT_ID>:distribution/<DISTRIBUTION_ID>"
        }
      }
    }
  ]
}
```

The policy lets only the CloudFront service read files (`s3:GetObject`), and the `AWS:SourceArn` condition narrows it to this one distribution. Other distributions, even in the same account, cannot read the bucket.

{{% notice note %}}
**Screenshot to add:** the bucket policy of the interface bucket (`02-bucket-policy.png`).
{{% /notice %}}
<!-- ![Bucket policy for CloudFront](/images/5-Workshop/5.6-Frontend/02-bucket-policy.png) -->

#### 5. Restrict CORS to the CloudFront domain

1. Go back to **API Gateway** → `rag-api` → **CORS** → **Configure**.
2. Change **Access-Control-Allow-Origin** from `*` to exactly `https://<id>.cloudfront.net` → **Save**.

The value must match character for character: with `https://` and without a trailing `/`. From now on, only your page can call the API from a browser.

{{% notice note %}}
**Screenshot to add:** the new CORS setting with the CloudFront domain (`03-cors-cloudfront.png`).
{{% /notice %}}
<!-- ![CORS limited to the CloudFront domain](/images/5-Workshop/5.6-Frontend/03-cors-cloudfront.png) -->

#### 6. Verify

1. Open `https://<id>.cloudfront.net` and click a sample question: you should see the answer, the source list and the response time.
2. Try the direct S3 address of a file, for example `https://rag-frontend-<name>-<number>.s3.ap-southeast-2.amazonaws.com/index.html`: you should get `403 AccessDenied`.

The second result proves the bucket is still private: users can only reach the interface through CloudFront over HTTPS.

{{% notice note %}}
**Screenshots to add:** the interface answering on the CloudFront link (`04-ui-answer.png`) and the 403 error on the direct S3 link (`05-s3-403.png`).
{{% /notice %}}
<!-- ![The interface answering a question](/images/5-Workshop/5.6-Frontend/04-ui-answer.png) -->
<!-- ![Direct S3 access denied](/images/5-Workshop/5.6-Frontend/05-s3-403.png) -->

#### 7. When you change the interface

Each time you change a file: upload it to the bucket again, then open the distribution → **Invalidations** → **Create invalidation** → enter `/*`. Otherwise CloudFront keeps serving the old cached version.

#### Common issues

| Symptom | Cause and fix |
| --- | --- |
| The browser reports a CORS error (DevTools → Console) | The allowed origin does not exactly match the CloudFront domain: it needs `https://` and no trailing `/`. |
| Changes do not show up | No `/*` invalidation was created. |
| CloudFront returns 403 for the home page | The bucket policy is missing, an `s3-website` origin was chosen, or the default root object `index.html` is not set. |
| A yellow "API address not configured" banner appears | `API_URL` in `app.js` is still the placeholder. |

{{% notice note %}}
**To add:** any real problem you hit in this step and how you solved it.
{{% /notice %}}
