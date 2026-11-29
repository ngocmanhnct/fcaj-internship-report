---
title : "Step 4: Monitoring with CloudWatch and SNS"
date : 2026-11-28
weight : 7
chapter : false
pre : " <b> 5.7. </b> "
---

This step tells the administrator how the system is doing and raises an alert as soon as something breaks, through three layers: **logs** (every request), **metrics** (aggregated numbers on a dashboard) and **alarms** (an email when a threshold is crossed).

**Goal:** receive a real alert email from the alarm test, see the alarm return to OK after the fix, and see data on the dashboard from your API calls.

#### 1. Create the SNS topic for alerts

1. Open **Amazon SNS** → **Topics** → **Create topic** → **Type**: **Standard** → **Name**: `rag-alerts` → **Create topic**.
2. **Create subscription** → **Protocol**: **Email** → **Endpoint**: your email → **Create subscription**.
3. Open your inbox and click **Confirm subscription**. The subscription must show **Confirmed** before any alert can arrive.

{{% notice note %}}
**Screenshot to add:** the email subscription in Confirmed state (`01-sns-confirmed.png`).
{{% /notice %}}
<!-- ![Confirmed email subscription](/images/5-Workshop/5.7-Monitoring/01-sns-confirmed.png) -->

#### 2. Create 3 alarms

For each alarm: **CloudWatch** → **Alarms** → **Create alarm** → **Select metric**, pick the metric from the table → set the condition → **Notification**: send the **In alarm** state to `rag-alerts` (adding a notification for the **OK** state as well tells you when the system recovers) → name it → **Create alarm**.

| Alarm | Metric | Statistic, period | Condition | Detects |
| --- | --- | --- | --- | --- |
| `rag-lambda-errors` | Lambda → By Function Name → `rag-query-handler` → **Errors** | Sum, 5 minutes | ≥ 1 | Unhandled Lambda failures: missing configuration, code errors, timeouts |
| `rag-lambda-slow` | Lambda → `rag-query-handler` → **Duration** | Average, 5 minutes | > 15000 ms | Bedrock unusually slow, users waiting too long |
| `rag-api-5xx` | ApiGateway → By Api Id → the `rag-api` API (stage `$default`) → **5xx** | Sum, 5 minutes | ≥ 1 | Any server-side error users receive, including Bedrock errors that the code catches and returns as `502` |

Under **Additional configuration**, set **Missing data treatment** to **Treat missing data as good (not breaching threshold)**. No requests means no errors, so the alarm should be OK rather than Insufficient data.

Why both error alarms are needed: the code catches Bedrock errors and returns `502` with a friendly message, so for Lambda that is a successful run and the Errors metric does not move. Only the API's 5xx metric sees it. When Lambda is misconfigured or times out, both alarms fire.

{{% notice note %}}
**Screenshot to add:** the list of 3 alarms (`02-alarms.png`).
{{% /notice %}}
<!-- ![The three alarms](/images/5-Workshop/5.7-Monitoring/02-alarms.png) -->

#### 3. Create the dashboard

1. **CloudWatch** → **Dashboards** → **Create dashboard** → **Name**: `rag-dashboard`.
2. Add **Line** widgets:
   + Lambda `rag-query-handler`: **Invocations**, **Errors**, **Duration**, **Throttles**.
   + API `rag-api`: **Count**, **4xx**, **5xx**, **Latency**.
3. **Save dashboard**.

The dashboard is covered by the CloudWatch Free Tier (the first 3 dashboards are free).

{{% notice note %}}
**Screenshot to add:** `rag-dashboard` with data from your API calls (`03-dashboard.png`).
{{% /notice %}}
<!-- ![rag-dashboard](/images/5-Workshop/5.7-Monitoring/03-dashboard.png) -->

#### 4. Analyse logs with Logs Insights

Because every request is logged as one JSON line, CloudWatch Logs Insights discovers fields such as `event`, `latencyMs` and `sourceCount` automatically. Go to **CloudWatch** → **Logs Insights**, select the `/aws/lambda/rag-query-handler` log group, paste a query and click **Run query**.

Request count, average, p90 and maximum latency:

```
fields @timestamp, latencyMs
| filter event = "answered"
| stats count() as requests, avg(latencyMs) as avgMs, pct(latencyMs, 90) as p90Ms, max(latencyMs) as maxMs
```

Errors by type:

```
fields @timestamp, event, errorCode, reason
| filter event in ["bedrock_error", "config_error", "rejected"]
| stats count() as total by event, errorCode
```

Two more queries (answers without sources, latency per 5 minutes) are in `workshop-src/monitoring/logs-insights-queries.md`.

{{% notice note %}}
**Screenshot to add:** the result of the latency query (`04-logs-insights.png`).
{{% /notice %}}
<!-- ![Logs Insights result](/images/5-Workshop/5.7-Monitoring/04-logs-insights.png) -->

#### 5. Test the alarms with real failures

The two tests below show that each kind of failure is caught by a different alarm.

**Test 1: a real Lambda failure**

1. Lambda → **Configuration** → **Environment variables** → **Edit**, clear the value of `KB_ID` (or remove the variable) → **Save**.
2. Call the API 2–3 times (from the interface or with curl). The API returns `500 Internal Server Error` because the code stops when its configuration is missing.
3. Wait a few minutes: `rag-lambda-errors` goes to **In alarm** and the alert email arrives. `rag-api-5xx` fires too, because users received 500 errors.

**Test 2: a handled Bedrock error**

1. Set `KB_ID` to a wrong value, for example `WRONGKB123` → **Save**.
2. Call the API 2–3 times. The API returns `502` with a friendly message: the code caught the error from Bedrock.
3. This time only `rag-api-5xx` fires; `rag-lambda-errors` stays unchanged because Lambda still finished normally.

**Recovery:** set the correct `KB_ID` again, call the API once to confirm it answers, and wait about 5–10 minutes for the alarms to return to **OK**.

Results from this workshop (30 November 2026, Vietnam time):

- **Test 1:** at 02:55 `KB_ID` was removed and 3 API calls all returned `500`. Within a minute both `rag-lambda-errors` and `rag-api-5xx` went to **In alarm** and the alert emails arrived.
- **Test 2:** at 03:11 `KB_ID` was set to a wrong value and 3 API calls all returned `502`. About a minute later only `rag-api-5xx` went to **In alarm**; `rag-lambda-errors` stayed **OK** because Lambda still finished normally.
- **Recovery:** with the right `KB_ID` back, the API returned `200`, and about 6 minutes later `rag-api-5xx` went back to **OK** and sent the recovery email.

{{% notice note %}}
**Screenshot to add:** the alarm history going from ALARM back to OK (`06-alarm-history.png`).
{{% /notice %}}
![SNS alert email sent when rag-api-5xx entered ALARM (account ID and API ID hidden)](/images/5-Workshop/5.7-Monitoring/05-alarm-email.png)
<!-- ![Alarm history from ALARM to OK](/images/5-Workshop/5.7-Monitoring/06-alarm-history.png) -->

#### 6. Cost alerts

AWS Budgets is the fourth monitoring layer: it emails you when actual or forecast spending crosses your threshold (for example 10 USD per month). For an application that calls AI models, it is the early warning if someone calls the API far too often.

#### Common issues

| Symptom | Cause and fix |
| --- | --- |
| No email arrives | The subscription is not Confirmed yet, or the email went to Spam. |
| The alarm stays in Insufficient data | No requests yet, or missing data is not treated as good. Call the API a few times. |
| The API metrics are missing | Choose **ApiGateway** → **By Api Id** (or by Api Id and Stage) with the ID of `rag-api`. |
| The errors have stopped but the alarm stays **In alarm** for a long time | With no new requests, the old error data point is still the latest one, so the alarm keeps its state (the first test in this workshop stayed in alarm for over 10 minutes). Send a few normal questions; once the 5-minute window with the errors has passed, the alarm goes back to **OK**. |

