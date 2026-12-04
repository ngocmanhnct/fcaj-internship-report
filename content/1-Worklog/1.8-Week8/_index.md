---
title: "Week 8 Worklog"
date: 2026-11-30
weight: 8
chapter: false
pre: " <b> 1.8. </b> "
---

### Week 8 objectives

- Test the alarms with real failures and finish the monitoring part.
- Build the security and operations extension: sign-in, document access control, Guardrails, WAF.
- Test on the live system, fix what turns up and take every screenshot the Workshop needs.
- Post Blog 1 and Blog 2; finish the proposal and the worklog.

### Tasks this week

| Day | Tasks | Results | References |
|---|---|---|---|
| Mon, 30/11/2026 | - Tested both alarms with real failures: removed the Lambda `KB_ID` environment variable, then set a wrong `KB_ID`; restored it afterwards.<br>- Deployed the extension with `deploy-security.sh`: Amazon Cognito (sign-in, employee and manager groups, document filtering by `access_level`), Amazon DynamoDB (daily question limit, 👍/👎 feedback), Amazon Bedrock Guardrails (blocking prompt attacks, masking ID card and phone numbers), automatic sync for new documents, scanned PDF parsing with the Nova Lite parser, and AWS WAF on CloudFront.<br>- Took console screenshots for sections 5.4–5.9.<br>- Posted Blog 1 in the AWS Study Group. | - Without `KB_ID`, Lambda returned 500 and both alarms sent email; with a wrong `KB_ID`, the API returned 502 and only `rag-api-5xx` fired; both alarms went back to OK after the fix.<br>- The extension test cases (18, 20–28) passed; unit tests passed 25/25.<br>- Turned off the Guardrails contextual grounding check because it blocked valid Vietnamese answers (only 10/11 got through with it on).<br>- The estimated running cost rose to 16.55 USD/month, mostly from WAF (7.03 USD) and Guardrails (3.30 USD).<br>- Blog 1, "Bedrock reported an IAM permission error, but the real culprit was a quota of zero", was approved. | [CloudWatch alarms that send email](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html)<br>[Amazon Cognito user pools](https://docs.aws.amazon.com/cognito/latest/developerguide/cognito-user-pools.html)<br>[Bedrock Guardrails](https://docs.aws.amazon.com/bedrock/latest/userguide/guardrails.html)<br>[AWS WAF](https://docs.aws.amazon.com/waf/latest/developerguide/waf-chapter.html)<br>[Workshop section 5.9](../../5-workshop/5.9-security/) |
| Wed, 2/12/2026 | - Office session.<br>- Added 6 supplementary sample documents (Word, Excel, PDF, an English document and a manager-only document) and retested every question.<br>- Drew the extended architecture diagram in draw.io.<br>- Set passwords for the 2 sample users and ran the signed-in tests.<br>- Tested failures on the live system: Lambda timeout, CORS, CloudFront caching, a wrong path, direct bucket access.<br>- Fixed the 2 bugs found and took the missing screenshots for sections 5.5, 5.8 and 5.9.<br>- Updated section 3.1 for Blog 1 and drafted Blog 2. | - One sync loaded all 6 documents. The first test run passed 26/28 because the passage case 17 needs was pushed out of the 5 retrieved; retrieving 7 passages and fixing the English document brought it to 28/28.<br>- Case 19 (calling API Gateway directly, bypassing CloudFront): 401 without a token, 403 with a token, as designed. Case 16 rerun: 10 × 200, 8 × 429, 12 × 503.<br>- Bug 1: Guardrails did not mask ID card and phone numbers in the source excerpts. Lambda now masks the excerpts itself; unit tests passed 26/26.<br>- Bug 2: the manager account got "not found" for the case 17 question because the passage it needed was pushed out of the retrieval results. Raising retrieval from 7 to 10 passages fixed it: 28/28 (employee) and 14/14 (manager), at about 4,580 input tokens per question.<br>- Only 3 Workshop placeholders remain: the demo video, the actual cost screenshot and the Billing screenshot after clean-up. | [Bedrock KB – query configuration](https://docs.aws.amazon.com/bedrock/latest/userguide/kb-test-config.html)<br>[Lambda timeout](https://docs.aws.amazon.com/lambda/latest/dg/configuration-timeout.html)<br>[CORS for HTTP APIs](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-cors.html)<br>[CloudFront invalidation](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/Invalidation.html)<br>[Workshop section 5.8](../../5-workshop/5.8-testing/) |
| Thu, 3/12/2026 | - Updated section 3.2 with the Blog 2 title and summary. | - Blog 2, "Private S3 + CloudFront OAC: edited files still show the old version, and missing files return 403", was approved in the AWS Study Group. | [Updating content on CloudFront](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/UpdatingExistingObjects.html)<br>[403 without s3:ListBucket](https://repost.aws/knowledge-center/cloudfront-single-page-application) |
| Fri, 4/12/2026 | - Office session.<br>- Read the FCAJ rules pages: check-in and check-out, attendance, required report content.<br>- Completed the proposal with objectives and scope, as the required content asks.<br>- Wrote the weekly worklog.<br>- Prepared for the Build Time contest on 5/12: the brief, the scoring, the AgentWorks workflow and the tool setup. | - Attendance rule: an office session counts only with both a check-in and a check-out on the Portal.<br>- The proposal covers every required part.<br>- A contest plan and a setup checklist are ready. | [Check-in and check-out](https://hcm-rules.awsfcaj.com/instructions/attendance)<br>[Attendance rules](https://hcm-rules.awsfcaj.com/regulations/diligence)<br>[Report content](https://hcm-rules.awsfcaj.com/project/content)<br>[Build Time brief](https://github.com/kenzy-tran/take-ownership-challenge) |
| Sat, 5/12/2026 (planned) | - Attend the AWS re:Invent 2026 Watch & Build Party at Bitexco: the Kiro watch party, the talk on Kiro and AI-SDLC, and the 90-minute Build Time contest. | (To be updated after the event) | [Event page](https://luma.com/2ji5zv18) |
| Sun, 6/12/2026 (planned) | - Book office sessions for the week of 7–11/12 before 17:00. | (To be updated) | [Booking office sessions](https://hcm-rules.awsfcaj.com/instructions/register) |

### Week 8 achievements

- The extension runs on the live system: sign-in, role-based document access, Guardrails, the daily question limit, 👍/👎 feedback, automatic sync, scanned PDF parsing and WAF.
- Testing on the live system found and fixed 2 bugs; the test suite passes 28/28 (employee) and 14/14 (manager).
- 2 of the 3 blogs are posted.
- Only 3 Workshop placeholders remain.

### Challenges and solutions

- The Guardrails contextual grounding check blocked valid Vietnamese answers. Solution: turned it off and recorded the measurements in section 5.9 and the cost section.
- Guardrails masks only the answer, not the source excerpts. Solution: Lambda masks ID card and phone numbers in the excerpts with the same two regular expressions set for the Guardrail.
- Adding a manager-only document made the manager account lose the answer to a shared question. Solution: raised retrieval to 10 passages and accepted about 1.7 USD/month of extra cost.

Note: this week I used an AI assistant (Claude) to help write code, sample documents and the diagram, run tests and draft the blogs.
