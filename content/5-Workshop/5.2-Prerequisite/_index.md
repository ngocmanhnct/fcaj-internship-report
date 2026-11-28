---
title : "Prerequisites"
date : 2026-11-28
weight : 2
chapter : false
pre : " <b> 5.2. </b> "
---

#### AWS account and Region

+ An AWS account with administrator access, or at least enough permissions for S3, Bedrock, Lambda, API Gateway, CloudFront, CloudWatch, SNS and IAM.
+ The whole workshop runs in the **Asia Pacific (Sydney) `ap-southeast-2`** Region. Check the Region in the top-right corner of the console before every step: resources created in different Regions cannot see each other, for example a Lambda function in another Region cannot call a Knowledge Base in Sydney.
+ Create an **AWS Budgets** cost alert (for example 10 USD per month) before you start, so you get an email as soon as spending looks unusual.

#### Models on Amazon Bedrock

The workshop uses two models, both available in Sydney:

| Model | Used for | Model ID |
| --- | --- | --- |
| Cohere Embed Multilingual v3 | Turns documents and questions into 1024-dimension vectors; good Vietnamese support | `cohere.embed-multilingual-v3` |
| Amazon Nova Lite | Generates answers from the retrieved passages | `amazon.nova-lite-v1:0` |

Open **Amazon Bedrock → Model catalog**, find both models and make sure your account can use them in the Sydney Region. If syncing or testing later fails with a model access error, see Common issues in [Step 1](../5.4-knowledge-base/).

#### Tools on your computer

+ A web browser (Chrome, Edge or Firefox).
+ **curl** or **Postman** to call the API. On Windows, run the curl commands in **Git Bash** (installed with Git for Windows) so the syntax in this guide works as written.
+ (Optional) **Python 3.10 or later** with `boto3` to run the Lambda unit tests locally.

#### Source code and sample documents

Download the [workshop-src](https://github.com/ngocmanhnct/fcaj-internship-report/tree/main/workshop-src) folder:

| Folder | Content |
| --- | --- |
| `sample-docs/` | 4 sample documents to load into the Knowledge Base |
| `sample-docs/upload-later/` | 1 document used to test knowledge updates in the [testing section](../5.8-testing/) |
| `backend/` | Lambda code, unit tests, test events, IAM policy |
| `frontend/` | Chat interface: `index.html`, `app.js`, `style.css` |
| `monitoring/` | CloudWatch Logs Insights queries |

The sample documents are the employee handbook of the fictional company **AnyCompany Vietnam** (written in Vietnamese):

| File | Main topics |
| --- | --- |
| `chinh-sach-nghi-phep.md` | Leave policy: annual leave, how to request leave, sick leave, special paid leave, unpaid leave |
| `quy-dinh-cong-tac-phi.md` | Business travel: hotel limits, daily allowance, cash advance, expense settlement |
| `huong-dan-it.md` | IT rules: passwords, MFA, password reset, VPN, devices, security incidents |
| `quy-trinh-nhan-viec-moi.md` | Onboarding: first day, first week, probation |
| `upload-later/quy-dinh-gio-lam-viec.md` | Working hours, remote work, lateness, overtime |

#### Naming convention

Every resource uses the `rag-` prefix so it is easy to find and to clean up:

| Resource | Name used in this guide |
| --- | --- |
| S3 bucket for documents | `rag-docs-<name>-<number>` |
| Knowledge Base | `rag-company-kb` |
| Lambda function | `rag-query-handler` |
| HTTP API | `rag-api` |
| S3 bucket for the interface | `rag-frontend-<name>-<number>` |
| SNS topic | `rag-alerts` |
| CloudWatch alarms | `rag-lambda-errors`, `rag-lambda-slow`, `rag-api-5xx` |
| CloudWatch dashboard | `rag-dashboard` |

S3 bucket names must be globally unique, so replace `<name>-<number>` with your own name and a few digits, for example `rag-docs-manh-2026`.

{{% notice tip %}}
The AWS console changes over time. If a button in this guide is labelled slightly differently on your screen, look for the option with the same meaning; the configuration values stay the same.
{{% /notice %}}
