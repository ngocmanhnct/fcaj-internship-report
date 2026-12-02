#!/usr/bin/env bash
# Triển khai bằng AWS CLI các phần không phụ thuộc quota model của Bedrock:
#   - Lambda rag-query-handler + IAM role quyền tối thiểu + log group giữ 14 ngày
#   - HTTP API rag-api (POST /ask, CORS, throttling)
#   - Giao diện: S3 bucket private + CloudFront với Origin Access Control
#   - Giám sát: SNS rag-alerts (email), 3 CloudWatch alarm, dashboard rag-dashboard
# Knowledge Base tạo trước trên console (mục 5.4), truyền ID qua biến KB_ID.
#
# Chạy trong AWS CloudShell, Region ap-southeast-2. Chạy lại nhiều lần vẫn an toàn.
#   KB_ID=<id> FE_BUCKET=rag-frontend-<tên>-<số> ALERT_EMAIL=<email> bash deploy-aws-cli.sh
set -euo pipefail

: "${KB_ID:?Thiếu KB_ID (ID của Knowledge Base)}"
: "${FE_BUCKET:?Thiếu FE_BUCKET (tên bucket giao diện)}"
: "${ALERT_EMAIL:?Thiếu ALERT_EMAIL (email nhận cảnh báo)}"

export AWS_DEFAULT_REGION=ap-southeast-2
export AWS_PAGER=""
REGION=ap-southeast-2
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
MODEL_ARN="arn:aws:bedrock:${REGION}::foundation-model/amazon.nova-lite-v1:0"
FN=rag-query-handler
ROLE=rag-query-handler-role
API_NAME=rag-api
SRC="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$HOME/rag-outputs.txt"
WORK=$(mktemp -d)

log() { printf '\n=== %s\n' "$*"; }
none() { [ -z "$1" ] || [ "$1" = "None" ] || [ "$1" = "null" ]; }

# Đã chạy phần mở rộng (deploy-security.sh) thì chạy lại script này sẽ ghi đè cấu hình bảo mật
# (biến môi trường của Lambda, giao diện có đăng nhập). Dừng lại, trừ khi chủ động đặt ALLOW_RESET=1.
SECURED=$(aws lambda get-function-configuration --function-name "$FN" \
  --query 'Environment.Variables.REQUIRE_AUTH' --output text 2>/dev/null || true)
if [ "$SECURED" = "true" ] && [ "${ALLOW_RESET:-0}" != "1" ]; then
  echo "Hệ thống đã bật phần mở rộng (mục 5.9). Chạy deploy-security.sh để cập nhật, đừng chạy lại script này."
  echo "Nếu thật sự muốn quay về bản cơ bản, chạy lại với ALLOW_RESET=1."
  exit 1
fi

log "1. IAM role cho Lambda: $ROLE"
if ! aws iam get-role --role-name "$ROLE" >/dev/null 2>&1; then
  cat > "$WORK/trust.json" <<'EOF'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}
EOF
  aws iam create-role --role-name "$ROLE" --assume-role-policy-document "file://$WORK/trust.json" >/dev/null
fi
aws iam attach-role-policy --role-name "$ROLE" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole
sed -e "s/<ACCOUNT_ID>/$ACCOUNT/g" -e "s/<KB_ID>/$KB_ID/g" "$SRC/backend/iam-policy.json" > "$WORK/policy.json"
aws iam put-role-policy --role-name "$ROLE" --policy-name rag-bedrock-query \
  --policy-document "file://$WORK/policy.json"
ROLE_ARN="arn:aws:iam::$ACCOUNT:role/$ROLE"

log "2. Log group /aws/lambda/$FN (giữ 14 ngày)"
aws logs create-log-group --log-group-name "/aws/lambda/$FN" 2>/dev/null || true
aws logs put-retention-policy --log-group-name "/aws/lambda/$FN" --retention-in-days 14

log "3. Lambda $FN (Python 3.13, arm64, 512 MB, timeout 25 giây)"
(cd "$SRC/backend" && python3 -m zipfile -c "$WORK/fn.zip" lambda_function.py)
# MAX_RESULTS = 10: kho tài liệu lớn hơn thì 5 đoạn không còn đủ, và quản lý được xem nhiều tài liệu hơn
# nên cần lấy nhiều đoạn hơn để đoạn đúng không bị đẩy ra ngoài (xem mục 5.8 của Workshop)
ENV_JSON="{\"Variables\":{\"KB_ID\":\"$KB_ID\",\"MODEL_ARN\":\"$MODEL_ARN\",\"MAX_RESULTS\":\"10\"}}"
if aws lambda get-function --function-name "$FN" >/dev/null 2>&1; then
  aws lambda update-function-code --function-name "$FN" --zip-file "fileb://$WORK/fn.zip" >/dev/null
  aws lambda wait function-updated-v2 --function-name "$FN"
  aws lambda update-function-configuration --function-name "$FN" --timeout 25 --memory-size 512 \
    --environment "$ENV_JSON" >/dev/null
else
  for i in 1 2 3 4 5 6; do
    if aws lambda create-function --function-name "$FN" --runtime python3.13 --architectures arm64 \
        --handler lambda_function.lambda_handler --role "$ROLE_ARN" --zip-file "fileb://$WORK/fn.zip" \
        --timeout 25 --memory-size 512 --environment "$ENV_JSON" >/dev/null 2>"$WORK/err.txt"; then
      break
    fi
    echo "   Role chưa sẵn sàng, thử lại sau 10 giây (lần $i): $(grep -m1 -o 'An error occurred.*' "$WORK/err.txt" || tail -1 "$WORK/err.txt")"
    [ "$i" = 6 ] && exit 1
    sleep 10
  done
fi
aws lambda wait function-active-v2 --function-name "$FN"
aws lambda wait function-updated-v2 --function-name "$FN"
FN_ARN=$(aws lambda get-function --function-name "$FN" --query Configuration.FunctionArn --output text)

log "4. HTTP API $API_NAME: POST /ask, CORS, throttling 5 request/giây (burst 10)"
API_ID=$(aws apigatewayv2 get-apis --query "Items[?Name=='$API_NAME'].ApiId | [0]" --output text)
CORS_ANY='{"AllowOrigins":["*"],"AllowMethods":["POST","OPTIONS"],"AllowHeaders":["content-type"],"MaxAge":300}'
if none "$API_ID"; then
  API_ID=$(aws apigatewayv2 create-api --name "$API_NAME" --protocol-type HTTP --target "$FN_ARN" \
    --route-key "POST /ask" --cors-configuration "$CORS_ANY" --query ApiId --output text)
fi
aws lambda add-permission --function-name "$FN" --statement-id apigw-rag-api \
  --action lambda:InvokeFunction --principal apigateway.amazonaws.com \
  --source-arn "arn:aws:execute-api:$REGION:$ACCOUNT:$API_ID/*/*/ask" >/dev/null 2>&1 || true
aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name '$default' \
  --default-route-settings '{"ThrottlingBurstLimit":10,"ThrottlingRateLimit":5}' >/dev/null
API_URL="https://$API_ID.execute-api.$REGION.amazonaws.com/ask"
echo "   API: $API_URL"

log "5. Bucket giao diện $FE_BUCKET (private) và tải giao diện lên"
if ! aws s3api head-bucket --bucket "$FE_BUCKET" 2>/dev/null; then
  aws s3api create-bucket --bucket "$FE_BUCKET" \
    --create-bucket-configuration LocationConstraint=$REGION >/dev/null
fi
aws s3api put-public-access-block --bucket "$FE_BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
mkdir -p "$WORK/fe" && cp "$SRC/frontend/"* "$WORK/fe/"
sed -i "s#https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask#$API_URL#" "$WORK/fe/app.js"
grep -q "$API_URL" "$WORK/fe/app.js" || { echo "Không thay được API_URL trong app.js"; exit 1; }
aws s3 cp "$WORK/fe/" "s3://$FE_BUCKET/" --recursive >/dev/null

log "6. CloudFront với Origin Access Control"
OAC_ID=$(aws cloudfront list-origin-access-controls \
  --query "OriginAccessControlList.Items[?Name=='rag-frontend-oac'].Id | [0]" --output text)
if none "$OAC_ID"; then
  OAC_ID=$(aws cloudfront create-origin-access-control --origin-access-control-config \
    Name=rag-frontend-oac,SigningProtocol=sigv4,SigningBehavior=always,OriginAccessControlOriginType=s3 \
    --query OriginAccessControl.Id --output text)
fi
DIST_ID=$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Comment=='rag-frontend'].Id | [0]" --output text)
if none "$DIST_ID"; then
  cat > "$WORK/dist.json" <<EOF
{
  "CallerReference": "rag-frontend-$(date +%s)",
  "Comment": "rag-frontend",
  "Enabled": true,
  "DefaultRootObject": "index.html",
  "HttpVersion": "http2",
  "Origins": {"Quantity": 1, "Items": [{
    "Id": "s3-rag-frontend",
    "DomainName": "$FE_BUCKET.s3.$REGION.amazonaws.com",
    "S3OriginConfig": {"OriginAccessIdentity": ""},
    "OriginAccessControlId": "$OAC_ID"
  }]},
  "DefaultCacheBehavior": {
    "TargetOriginId": "s3-rag-frontend",
    "ViewerProtocolPolicy": "redirect-to-https",
    "CachePolicyId": "658327ea-f89d-4fab-a63d-7e88639e58f6",
    "Compress": true,
    "AllowedMethods": {"Quantity": 2, "Items": ["GET", "HEAD"],
      "CachedMethods": {"Quantity": 2, "Items": ["GET", "HEAD"]}}
  }
}
EOF
  DIST_ID=$(aws cloudfront create-distribution --distribution-config "file://$WORK/dist.json" \
    --query Distribution.Id --output text)
fi
DIST_ARN="arn:aws:cloudfront::$ACCOUNT:distribution/$DIST_ID"
CF_DOMAIN=$(aws cloudfront get-distribution --id "$DIST_ID" --query Distribution.DomainName --output text)
cat > "$WORK/bucket-policy.json" <<EOF
{"Version":"2012-10-17","Statement":[{"Sid":"AllowCloudFrontServicePrincipalReadOnly","Effect":"Allow",
"Principal":{"Service":"cloudfront.amazonaws.com"},"Action":"s3:GetObject","Resource":"arn:aws:s3:::$FE_BUCKET/*",
"Condition":{"StringEquals":{"AWS:SourceArn":"$DIST_ARN"}}}]}
EOF
aws s3api put-bucket-policy --bucket "$FE_BUCKET" --policy "file://$WORK/bucket-policy.json"
echo "   CloudFront: https://$CF_DOMAIN"

log "7. Giới hạn CORS của API về đúng domain CloudFront"
aws apigatewayv2 update-api --api-id "$API_ID" --cors-configuration \
  "{\"AllowOrigins\":[\"https://$CF_DOMAIN\"],\"AllowMethods\":[\"POST\",\"OPTIONS\"],\"AllowHeaders\":[\"content-type\"],\"MaxAge\":300}" >/dev/null

log "8. Giám sát: SNS rag-alerts, 3 alarm, dashboard rag-dashboard"
TOPIC_ARN=$(aws sns create-topic --name rag-alerts --query TopicArn --output text)
SUBS=$(aws sns list-subscriptions-by-topic --topic-arn "$TOPIC_ARN" \
  --query "length(Subscriptions[?Endpoint=='$ALERT_EMAIL'])" --output text)
if [ "$SUBS" = "0" ]; then
  aws sns subscribe --topic-arn "$TOPIC_ARN" --protocol email --notification-endpoint "$ALERT_EMAIL" >/dev/null
  echo "   Đã gửi email xác nhận tới $ALERT_EMAIL: mở email và bấm Confirm subscription"
fi
alarm() {
  aws cloudwatch put-metric-alarm --treat-missing-data notBreaching --evaluation-periods 1 --period 300 \
    --alarm-actions "$TOPIC_ARN" --ok-actions "$TOPIC_ARN" "$@"
}
alarm --alarm-name rag-lambda-errors --namespace AWS/Lambda --metric-name Errors \
  --dimensions Name=FunctionName,Value=$FN --statistic Sum \
  --threshold 1 --comparison-operator GreaterThanOrEqualToThreshold
alarm --alarm-name rag-lambda-slow --namespace AWS/Lambda --metric-name Duration \
  --dimensions Name=FunctionName,Value=$FN --statistic Average \
  --threshold 15000 --comparison-operator GreaterThanThreshold
alarm --alarm-name rag-api-5xx --namespace AWS/ApiGateway --metric-name 5xx \
  --dimensions Name=ApiId,Value=$API_ID 'Name=Stage,Value=$default' --statistic Sum \
  --threshold 1 --comparison-operator GreaterThanOrEqualToThreshold
cat > "$WORK/dash.json" <<EOF
{"widgets":[
 {"type":"metric","x":0,"y":0,"width":12,"height":6,"properties":{"title":"Lambda $FN","region":"$REGION",
  "view":"timeSeries","stat":"Sum","period":300,"metrics":[
   ["AWS/Lambda","Invocations","FunctionName","$FN"],[".","Errors",".","."],[".","Throttles",".","."],
   [".","Duration",".",".",{"stat":"Average","yAxis":"right"}]]}},
 {"type":"metric","x":12,"y":0,"width":12,"height":6,"properties":{"title":"HTTP API $API_NAME","region":"$REGION",
  "view":"timeSeries","stat":"Sum","period":300,"metrics":[
   ["AWS/ApiGateway","Count","ApiId","$API_ID","Stage","\$default"],[".","4xx",".",".",".","."],
   [".","5xx",".",".",".","."],[".","Latency",".",".",".",".",{"stat":"Average","yAxis":"right"}]]}}
]}
EOF
aws cloudwatch put-dashboard --dashboard-name rag-dashboard --dashboard-body "file://$WORK/dash.json" >/dev/null

cat > "$OUT" <<EOF
API_URL=$API_URL
API_ID=$API_ID
CLOUDFRONT_URL=https://$CF_DOMAIN
DISTRIBUTION_ID=$DIST_ID
FRONTEND_BUCKET=$FE_BUCKET
SNS_TOPIC=$TOPIC_ARN
LAMBDA=$FN_ARN
EOF
log "Thông tin tài nguyên (lưu ở $OUT)"
cat "$OUT"

log "9. Kiểm thử nhanh API"
code() { curl -s -o /dev/null -w "%{http_code}\n" -X POST "$API_URL" -H "content-type: application/json" -d "$1"; }
sleep 5
echo "Câu hỏi rỗng, mong đợi 400: $(code '{"question":""}')"
LONG=$(python3 -c 'print("a" * 600)')
echo "Câu hỏi 600 ký tự, mong đợi 400: $(code "{\"question\":\"$LONG\"}")"
echo "Câu hỏi thật (cần Knowledge Base đã Sync xong và quota Bedrock):"
curl -s -X POST "$API_URL" -H "content-type: application/json" \
  -d '{"question":"Nhân viên chính thức được bao nhiêu ngày phép năm?"}'
echo
echo "Gửi dồn 30 request, mong đợi có 429 và không có 500 (số lần, mã HTTP)."
echo "Tài khoản mới chỉ cho 10 Lambda chạy cùng lúc nên có thể thấy thêm 503:"
for i in $(seq 1 30); do code '{"question":"Phép năm có bao nhiêu ngày?"}' & done | sort | uniq -c

log "10. Chờ CloudFront triển khai xong (thường 3–10 phút)"
aws cloudfront wait distribution-deployed --id "$DIST_ID"
echo "Trang chủ qua CloudFront, mong đợi 200: $(curl -s -o /dev/null -w '%{http_code}' "https://$CF_DOMAIN/")"
echo "Mở thẳng S3, mong đợi 403: $(curl -s -o /dev/null -w '%{http_code}' "https://$FE_BUCKET.s3.$REGION.amazonaws.com/index.html")"
log "XONG"
