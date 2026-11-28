# CloudWatch Logs Insights – câu truy vấn cho `/aws/lambda/rag-query-handler`

Lambda in mỗi request thành một dòng JSON (`event`, `requestId`, `latencyMs`, `errorCode`, `sourceCount`...),
nên Logs Insights tự nhận ra các trường. Vào **CloudWatch → Logs Insights**, chọn log group trên,
chọn khoảng thời gian, dán từng câu truy vấn rồi bấm **Run query**.

## 1. Số request, độ trễ trung bình, p90 và chậm nhất

```
fields @timestamp, latencyMs
| filter event = "answered"
| stats count() as requests, avg(latencyMs) as avgMs, pct(latencyMs, 90) as p90Ms, max(latencyMs) as maxMs
```

## 2. Đếm lỗi theo loại

```
fields @timestamp, event, errorCode, reason
| filter event in ["bedrock_error", "config_error", "rejected"]
| stats count() as total by event, errorCode
```

## 3. Các câu trả lời không có nguồn (thường là câu hỏi ngoài tài liệu)

```
fields @timestamp, requestId, latencyMs
| filter event = "answered" and sourceCount = 0
| sort @timestamp desc
| limit 20
```

## 4. Độ trễ theo từng 5 phút (để vẽ biểu đồ hoặc đưa lên dashboard)

```
filter event = "answered"
| stats avg(latencyMs) as avgMs, count() as requests by bin(5m)
```
