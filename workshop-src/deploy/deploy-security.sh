#!/usr/bin/env bash
# =============================================================================
# Phần mở rộng (mục 5.9): bảo mật và vận hành cho dùng thật
#   1. Amazon Cognito: đăng nhập, nhóm nhan-vien / quan-ly
#   2. API Gateway: JWT authorizer, route POST /feedback
#   3. Amazon DynamoDB: giới hạn câu hỏi mỗi người mỗi ngày, lưu phản hồi 👍/👎
#   4. Amazon Bedrock Guardrails: chặn prompt injection, che CCCD và số điện thoại, kiểm tra bám nguồn
#   5. Lambda rag-query-handler: code mới, biến môi trường, quyền mới
#   6. Parser nâng cao (Amazon Nova Lite) cho PDF scan
#   7. Lambda rag-kb-sync: tự Sync khi tài liệu trong bucket thay đổi
#   8. Tài liệu mẫu của phần mở rộng và metadata phân quyền
#   9. AWS WAF: giới hạn số request mỗi IP, chặn IP có tiếng xấu
#  10. CloudFront: API đi chung domain với giao diện, gắn WAF
#  11. Giao diện có đăng nhập
#
# Chạy SAU deploy-aws-cli.sh (cần ~/rag-outputs.txt), trong AWS CloudShell ở Region Sydney:
#   KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> bash deploy-security.sh
# Tùy chọn:
#   TEST_USERS_EMAIL=<email của bạn>  tạo 2 user mẫu <tên>+nhanvien@... và <tên>+quanly@...
#   DAILY_LIMIT=50                    số câu hỏi tối đa mỗi người mỗi ngày
#   ENABLE_GROUNDING=0                đặt 1 để bật kiểm tra bám nguồn của Guardrails (tier Classic chưa hỗ trợ
#                                     tiếng Việt, chặn nhầm câu đúng: xem mục 5.9)
#   ENABLE_FM_PARSING=1               bật parser nâng cao cho PDF (đặt 0 để bỏ qua)
#   ENABLE_WAF=1                      tạo và gắn AWS WAF (đặt 0 để bỏ qua)
# Chạy lại nhiều lần vẫn an toàn: tài nguyên đã có thì được cập nhật, không tạo trùng.
# =============================================================================
set -euo pipefail
export AWS_REGION=ap-southeast-2 AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""

: "${KB_ID:?Thiếu KB_ID (ID Knowledge Base)}"
: "${DOCS_BUCKET:?Thiếu DOCS_BUCKET (bucket chứa tài liệu)}"
DAILY_LIMIT=${DAILY_LIMIT:-50}
ENABLE_GROUNDING=${ENABLE_GROUNDING:-0}
ENABLE_FM_PARSING=${ENABLE_FM_PARSING:-1}
ENABLE_WAF=${ENABLE_WAF:-1}
GROUNDING_THRESHOLD=${GROUNDING_THRESHOLD:-0.5}
RELEVANCE_THRESHOLD=${RELEVANCE_THRESHOLD:-0.5}
WAF_RATE_LIMIT=${WAF_RATE_LIMIT:-200}

OUT=~/rag-outputs.txt
[ -f "$OUT" ] || { echo "Chưa có $OUT: hãy chạy deploy-aws-cli.sh trước."; exit 1; }
get() { grep -m1 "^$1=" "$OUT" | cut -d= -f2-; }
put() { { grep -v "^$1=" "$OUT" || true; echo "$1=$2"; } > "$OUT.tmp" && mv "$OUT.tmp" "$OUT"; }
step() { echo; echo "=== $*"; }

API_ID=$(get API_ID); DIST_ID=$(get DISTRIBUTION_ID); FE_BUCKET=$(get FRONTEND_BUCKET)
CF_DOMAIN=$(get CLOUDFRONT_URL); CF_DOMAIN=${CF_DOMAIN#https://}
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
SRC="$(cd "$(dirname "$0")/.." && pwd)"
WORK=$(mktemp -d)
FN=rag-query-handler
SYNC_FN=rag-kb-sync
NOVA_LITE=arn:aws:bedrock:ap-southeast-2::foundation-model/amazon.nova-lite-v1:0
KB_ARN="arn:aws:bedrock:ap-southeast-2:$ACCOUNT:knowledge-base/$KB_ID"
# Hai câu này phải trùng với BLOCKED_INPUT_MESSAGE / BLOCKED_OUTPUT_MESSAGE trong lambda_function.py
BLOCKED_IN="Câu hỏi này không được xử lý vì vi phạm chính sách an toàn của công ty."
BLOCKED_OUT="Không đưa ra câu trả lời vì nội dung không dựa đủ trên tài liệu của công ty hoặc vi phạm chính sách an toàn."

ensure_role() {  # ensure_role <tên role>: role cho Lambda, có quyền ghi log cơ bản
  if ! aws iam get-role --role-name "$1" >/dev/null 2>&1; then
    aws iam create-role --role-name "$1" --assume-role-policy-document \
      '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null
    aws iam attach-role-policy --role-name "$1" \
      --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole
    sleep 10  # role mới cần vài giây để Lambda nhận ra
  fi
}

# -----------------------------------------------------------------------------
step "1. Amazon Cognito: user pool rag-users, nhóm nhan-vien và quan-ly, app client rag-web"
POOL_ID=$(aws cognito-idp list-user-pools --max-results 60 --query "UserPools[?Name=='rag-users'].Id | [0]" --output text)
if [ "$POOL_ID" = "None" ]; then
  # Công cụ nội bộ: chỉ quản trị viên tạo tài khoản. Mật khẩu theo đúng quy định IT trong tài liệu mẫu.
  POOL_ID=$(aws cognito-idp create-user-pool --pool-name rag-users \
    --username-attributes email --auto-verified-attributes email \
    --admin-create-user-config AllowAdminCreateUserOnly=true \
    --policies 'PasswordPolicy={MinimumLength=12,RequireUppercase=true,RequireLowercase=true,RequireNumbers=true,RequireSymbols=true,TemporaryPasswordValidityDays=7}' \
    --account-recovery-setting 'RecoveryMechanisms=[{Priority=1,Name=verified_email}]' \
    --query UserPool.Id --output text)
fi
for group in nhan-vien quan-ly; do
  aws cognito-idp get-group --user-pool-id "$POOL_ID" --group-name "$group" >/dev/null 2>&1 || \
    aws cognito-idp create-group --user-pool-id "$POOL_ID" --group-name "$group" >/dev/null
done

CLIENT_ID=$(aws cognito-idp list-user-pool-clients --user-pool-id "$POOL_ID" --max-results 60 \
  --query "UserPoolClients[?ClientName=='rag-web'].ClientId | [0]" --output text)
# Trang tĩnh không giữ được secret: client không có secret, đăng nhập bằng Authorization Code + PKCE.
# ALLOW_USER_PASSWORD_AUTH chỉ để script kiểm thử tests/e2e_test.py lấy token.
# shellcheck disable=SC2054  # dấu phẩy trong --token-validity-units là cú pháp rút gọn của AWS CLI
CLIENT_ARGS=(--client-name rag-web
  --allowed-o-auth-flows code --allowed-o-auth-scopes openid email profile
  --allowed-o-auth-flows-user-pool-client --supported-identity-providers COGNITO
  --callback-urls "https://$CF_DOMAIN/" --logout-urls "https://$CF_DOMAIN/"
  --explicit-auth-flows ALLOW_USER_PASSWORD_AUTH ALLOW_REFRESH_TOKEN_AUTH
  --prevent-user-existence-errors ENABLED
  --access-token-validity 60 --id-token-validity 60 --refresh-token-validity 1
  --token-validity-units AccessToken=minutes,IdToken=minutes,RefreshToken=days)
if [ "$CLIENT_ID" = "None" ]; then
  CLIENT_ID=$(aws cognito-idp create-user-pool-client --user-pool-id "$POOL_ID" --no-generate-secret \
    "${CLIENT_ARGS[@]}" --query UserPoolClient.ClientId --output text)
else
  aws cognito-idp update-user-pool-client --user-pool-id "$POOL_ID" --client-id "$CLIENT_ID" "${CLIENT_ARGS[@]}" >/dev/null
fi

DOMAIN_PREFIX=$(aws cognito-idp describe-user-pool --user-pool-id "$POOL_ID" --query UserPool.Domain --output text)
if [ "$DOMAIN_PREFIX" = "None" ]; then
  DOMAIN_PREFIX=${COGNITO_DOMAIN_PREFIX:-rag-anycompany-${FE_BUCKET#rag-frontend-}}
  aws cognito-idp create-user-pool-domain --domain "$DOMAIN_PREFIX" --user-pool-id "$POOL_ID" \
    --managed-login-version 2 >/dev/null
  aws cognito-idp create-managed-login-branding --user-pool-id "$POOL_ID" --client-id "$CLIENT_ID" \
    --use-cognito-provided-values >/dev/null
fi
COGNITO_DOMAIN="https://$DOMAIN_PREFIX.auth.ap-southeast-2.amazoncognito.com"
echo "   User pool: $POOL_ID · App client: $CLIENT_ID · Trang đăng nhập: $COGNITO_DOMAIN"

if [ -n "${TEST_USERS_EMAIL:-}" ]; then
  LOCAL_PART=${TEST_USERS_EMAIL%@*}; MAIL_DOMAIN=${TEST_USERS_EMAIL#*@}
  for pair in nhanvien:nhan-vien quanly:quan-ly; do
    email="$LOCAL_PART+${pair%%:*}@$MAIL_DOMAIN"; group=${pair#*:}
    if ! aws cognito-idp admin-get-user --user-pool-id "$POOL_ID" --username "$email" >/dev/null 2>&1; then
      # Cognito tự gửi mật khẩu tạm qua email; người dùng tự đặt mật khẩu mới ở lần đăng nhập đầu.
      aws cognito-idp admin-create-user --user-pool-id "$POOL_ID" --username "$email" \
        --user-attributes Name=email,Value="$email" Name=email_verified,Value=true \
        --desired-delivery-mediums EMAIL >/dev/null
      echo "   Đã tạo user mẫu $email, Cognito đã gửi mật khẩu tạm tới email này"
    fi
    aws cognito-idp admin-add-user-to-group --user-pool-id "$POOL_ID" --username "$email" --group-name "$group"
  done
fi

# -----------------------------------------------------------------------------
step "2. API Gateway: JWT authorizer cho POST /ask, thêm route POST /feedback"
ISSUER="https://cognito-idp.ap-southeast-2.amazonaws.com/$POOL_ID"
AUTH_ID=$(aws apigatewayv2 get-authorizers --api-id "$API_ID" --query "Items[?Name=='cognito-jwt'].AuthorizerId | [0]" --output text)
if [ "$AUTH_ID" = "None" ]; then
  AUTH_ID=$(aws apigatewayv2 create-authorizer --api-id "$API_ID" --name cognito-jwt --authorizer-type JWT \
    --identity-source '$request.header.Authorization' \
    --jwt-configuration "Audience=$CLIENT_ID,Issuer=$ISSUER" --query AuthorizerId --output text)
fi
ASK_ROUTE=$(aws apigatewayv2 get-routes --api-id "$API_ID" --query "Items[?RouteKey=='POST /ask'].RouteId | [0]" --output text)
TARGET=$(aws apigatewayv2 get-route --api-id "$API_ID" --route-id "$ASK_ROUTE" --query Target --output text)
FEEDBACK_ROUTE=$(aws apigatewayv2 get-routes --api-id "$API_ID" --query "Items[?RouteKey=='POST /feedback'].RouteId | [0]" --output text)
if [ "$FEEDBACK_ROUTE" = "None" ]; then
  FEEDBACK_ROUTE=$(aws apigatewayv2 create-route --api-id "$API_ID" --route-key "POST /feedback" \
    --target "$TARGET" --query RouteId --output text)
fi
for route in "$ASK_ROUTE" "$FEEDBACK_ROUTE"; do
  aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$route" \
    --authorization-type JWT --authorizer-id "$AUTH_ID" >/dev/null
done
aws lambda add-permission --function-name "$FN" --statement-id apigw-feedback --action lambda:InvokeFunction \
  --principal apigateway.amazonaws.com \
  --source-arn "arn:aws:execute-api:ap-southeast-2:$ACCOUNT:$API_ID/*/*/feedback" >/dev/null 2>&1 || true
# Giao diện gọi API qua CloudFront (cùng domain) nên không cần CORS; vẫn cho phép header Authorization
# để ai gọi thẳng API từ trình duyệt cũng nhận thông báo lỗi rõ ràng.
aws apigatewayv2 update-api --api-id "$API_ID" --cors-configuration \
  "{\"AllowOrigins\":[\"https://$CF_DOMAIN\"],\"AllowMethods\":[\"POST\",\"OPTIONS\"],\"AllowHeaders\":[\"content-type\",\"authorization\"],\"MaxAge\":300}" >/dev/null

# -----------------------------------------------------------------------------
step "3. Amazon DynamoDB: bảng rag-usage (đếm câu hỏi) và rag-feedback (phản hồi), tự xóa bằng TTL"
for table in rag-usage rag-feedback; do
  if ! aws dynamodb describe-table --table-name "$table" >/dev/null 2>&1; then
    aws dynamodb create-table --table-name "$table" \
      --attribute-definitions AttributeName=pk,AttributeType=S --key-schema AttributeName=pk,KeyType=HASH \
      --billing-mode PAY_PER_REQUEST >/dev/null
    aws dynamodb wait table-exists --table-name "$table"
    aws dynamodb update-time-to-live --table-name "$table" \
      --time-to-live-specification Enabled=true,AttributeName=expiresAt >/dev/null
  fi
done

# -----------------------------------------------------------------------------
step "4. Amazon Bedrock Guardrails: rag-guardrail"
GUARDRAIL_NAME=rag-guardrail BLOCKED_IN="$BLOCKED_IN" BLOCKED_OUT="$BLOCKED_OUT" \
ENABLE_GROUNDING="$ENABLE_GROUNDING" GROUNDING="$GROUNDING_THRESHOLD" RELEVANCE="$RELEVANCE_THRESHOLD" \
python3 - > "$WORK/guardrail.json" <<'PY'
import json, os
config = {
    "name": os.environ["GUARDRAIL_NAME"],
    "description": "Guardrail cho tro ly hoi dap tai lieu noi bo",
    "blockedInputMessaging": os.environ["BLOCKED_IN"],
    "blockedOutputsMessaging": os.environ["BLOCKED_OUT"],
    # Lọc tấn công prompt (prompt injection, jailbreak) trong câu hỏi của người dùng.
    "contentPolicyConfig": {"filtersConfig": [{"type": "PROMPT_ATTACK", "inputStrength": "HIGH", "outputStrength": "NONE"}]},
    # Che dữ liệu cá nhân trong câu trả lời bằng biểu thức chính quy (không phụ thuộc ngôn ngữ).
    "sensitiveInformationPolicyConfig": {"regexesConfig": [
        {"name": "CCCD", "description": "So can cuoc cong dan 12 chu so", "pattern": r"\b\d{12}\b", "action": "ANONYMIZE"},
        {"name": "SO_DIEN_THOAI", "description": "So dien thoai di dong Viet Nam", "pattern": r"\b0\d{9}\b", "action": "ANONYMIZE"},
    ]},
}
if os.environ["ENABLE_GROUNDING"] == "1":
    # Chặn câu trả lời không dựa đủ trên đoạn tài liệu tìm được (GROUNDING) hoặc lạc đề (RELEVANCE).
    config["contextualGroundingPolicyConfig"] = {"filtersConfig": [
        {"type": "GROUNDING", "threshold": float(os.environ["GROUNDING"])},
        {"type": "RELEVANCE", "threshold": float(os.environ["RELEVANCE"])},
    ]}
print(json.dumps(config, ensure_ascii=False))
PY
GUARDRAIL_ID=$(aws bedrock list-guardrails --query "guardrails[?name=='rag-guardrail'].id | [0]" --output text)
if [ "$GUARDRAIL_ID" = "None" ]; then
  GUARDRAIL_ID=$(aws bedrock create-guardrail --cli-input-json "file://$WORK/guardrail.json" --query guardrailId --output text)
else
  aws bedrock update-guardrail --guardrail-identifier "$GUARDRAIL_ID" --cli-input-json "file://$WORK/guardrail.json" >/dev/null
fi
# Lambda dùng một phiên bản cố định (không dùng DRAFT) để sửa Guardrail không làm thay đổi hệ thống đang chạy.
GUARDRAIL_VERSION=$(aws bedrock create-guardrail-version --guardrail-identifier "$GUARDRAIL_ID" \
  --description "Ban phat hanh $(date -u +%F)" --query version --output text)
echo "   Guardrail $GUARDRAIL_ID phiên bản $GUARDRAIL_VERSION (kiểm tra bám nguồn: $ENABLE_GROUNDING)"

# -----------------------------------------------------------------------------
step "5. Lambda $FN: quyền mới, biến môi trường, code mới"
sed -e "s/<ACCOUNT_ID>/$ACCOUNT/g" -e "s/<GUARDRAIL_ID>/$GUARDRAIL_ID/g" \
  "$SRC/backend/iam-policy-extension.json" > "$WORK/policy-extension.json"
aws iam put-role-policy --role-name rag-query-handler-role --policy-name rag-extension \
  --policy-document "file://$WORK/policy-extension.json"

# Chuỗi bí mật CloudFront gắn vào mỗi request tới API: giữ nguyên giá trị cũ nếu đã có.
ORIGIN_SECRET=$(aws lambda get-function-configuration --function-name "$FN" \
  --query 'Environment.Variables.ORIGIN_SECRET' --output text)
[ "$ORIGIN_SECRET" = "None" ] && ORIGIN_SECRET=$(openssl rand -hex 24)

aws lambda get-function-configuration --function-name "$FN" --query 'Environment.Variables' --output json > "$WORK/env-old.json"
ORIGIN_SECRET="$ORIGIN_SECRET" GUARDRAIL_ID="$GUARDRAIL_ID" GUARDRAIL_VERSION="$GUARDRAIL_VERSION" DAILY_LIMIT="$DAILY_LIMIT" \
python3 - "$WORK/env-old.json" > "$WORK/env.json" <<'PY'
import json, os, sys
variables = json.load(open(sys.argv[1])) or {}
variables.update({
    "REQUIRE_AUTH": "true",
    "ENABLE_ACCESS_FILTER": "true",
    "MANAGER_GROUP": "quan-ly",
    "USAGE_TABLE": "rag-usage",
    "DAILY_LIMIT": os.environ["DAILY_LIMIT"],
    "GUARDRAIL_ID": os.environ["GUARDRAIL_ID"],
    "GUARDRAIL_VERSION": os.environ["GUARDRAIL_VERSION"],
    "FEEDBACK_TABLE": "rag-feedback",
    "ORIGIN_SECRET": os.environ["ORIGIN_SECRET"],
})
print(json.dumps({"Variables": variables}))
PY
sleep 10  # chờ quyền IAM mới có hiệu lực trước khi Lambda dùng tới
aws lambda update-function-configuration --function-name "$FN" --environment "file://$WORK/env.json" >/dev/null
aws lambda wait function-updated-v2 --function-name "$FN"
(cd "$SRC/backend" && python3 -m zipfile -c "$WORK/query.zip" lambda_function.py)
aws lambda update-function-code --function-name "$FN" --zip-file "fileb://$WORK/query.zip" >/dev/null
aws lambda wait function-updated-v2 --function-name "$FN"

# -----------------------------------------------------------------------------
# Data source đang dùng: ưu tiên rag-docs-nova (có parser nâng cao) nếu đã tạo ở lần chạy trước.
DS_ID=$(aws bedrock-agent list-data-sources --knowledge-base-id "$KB_ID" \
  --query "dataSourceSummaries[?name=='rag-docs-nova'].dataSourceId | [0]" --output text)
[ "$DS_ID" = "None" ] && DS_ID=$(aws bedrock-agent list-data-sources --knowledge-base-id "$KB_ID" \
  --query "dataSourceSummaries[?status=='AVAILABLE'].dataSourceId | [0]" --output text)

wait_ingestion() {  # wait_ingestion <data source> <job>: chờ một lần Sync xong, in kết quả
  local status=STARTING
  while [ "$status" = STARTING ] || [ "$status" = IN_PROGRESS ]; do
    sleep 10
    status=$(aws bedrock-agent get-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$1" \
      --ingestion-job-id "$2" --query ingestionJob.status --output text)
  done
  aws bedrock-agent get-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$1" --ingestion-job-id "$2" \
    --query 'ingestionJob.statistics.[numberOfDocumentsScanned,numberOfNewDocumentsIndexed,numberOfDocumentsFailed]' \
    --output text | awk -v s="$status" '{print "   Sync " s ": quét " $1 " file, nạp mới " $2 ", lỗi " $3}'
}

if [ "$ENABLE_FM_PARSING" = "1" ]; then
  step "6. Parser nâng cao: Amazon Nova Lite đọc PDF scan (file .md vẫn dùng parser mặc định, không tốn thêm)"
  KB_ROLE=$(aws bedrock-agent get-knowledge-base --knowledge-base-id "$KB_ID" --query knowledgeBase.roleArn --output text)
  aws iam put-role-policy --role-name "${KB_ROLE##*/}" --policy-name rag-kb-parsing --policy-document \
    "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"bedrock:InvokeModel\",\"Resource\":\"$NOVA_LITE\"}]}"
  aws bedrock-agent get-data-source --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" \
    --query dataSource --output json > "$WORK/ds.json"
  PARSING=$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(((d.get("vectorIngestionConfiguration") or {}).get("parsingConfiguration") or {}).get("parsingStrategy","DEFAULT"))' "$WORK/ds.json")
  if [ "$PARSING" = "BEDROCK_FOUNDATION_MODEL" ]; then
    echo "   Data source $DS_ID đã dùng parser Nova Lite"
  else
    # Parser của một data source không sửa được sau khi tạo. Tạo data source mới trỏ vào cùng bucket, bật parser
    # Nova Lite, Sync xong mới xóa data source cũ (xóa vector của nó; tài liệu gốc trong S3 vẫn giữ nguyên).
    OLD_DS=$DS_ID
    NOVA_LITE="$NOVA_LITE" python3 - "$WORK/ds.json" > "$WORK/ds-new.json" <<'PY'
import json, os, sys
old = json.load(open(sys.argv[1]))
chunking = (old.get("vectorIngestionConfiguration") or {}).get("chunkingConfiguration")
ingestion = {"parsingConfiguration": {
    "parsingStrategy": "BEDROCK_FOUNDATION_MODEL",
    "bedrockFoundationModelConfiguration": {"modelArn": os.environ["NOVA_LITE"]},
}}
if chunking:
    ingestion["chunkingConfiguration"] = chunking
print(json.dumps({
    "knowledgeBaseId": old["knowledgeBaseId"], "name": "rag-docs-nova",
    "description": "Tai lieu noi bo, PDF doc bang Amazon Nova Lite",
    "dataSourceConfiguration": old["dataSourceConfiguration"],
    "vectorIngestionConfiguration": ingestion, "dataDeletionPolicy": "DELETE",
}))
PY
    DS_ID=$(aws bedrock-agent create-data-source --cli-input-json "file://$WORK/ds-new.json" \
      --query dataSource.dataSourceId --output text)
    echo "   Đã tạo data source rag-docs-nova ($DS_ID), Sync lần đầu…"
    JOB=$(aws bedrock-agent start-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" \
      --query ingestionJob.ingestionJobId --output text)
    wait_ingestion "$DS_ID" "$JOB"
    aws bedrock-agent delete-data-source --knowledge-base-id "$KB_ID" --data-source-id "$OLD_DS" >/dev/null
    echo "   Đã xóa data source cũ $OLD_DS"
  fi
fi

# -----------------------------------------------------------------------------
step "7. Lambda $SYNC_FN: tự Sync khi tài liệu trong bucket $DOCS_BUCKET thay đổi"
ensure_role rag-kb-sync-role
aws iam put-role-policy --role-name rag-kb-sync-role --policy-name rag-kb-sync --policy-document \
  "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":[\"bedrock:StartIngestionJob\",\"bedrock:ListIngestionJobs\",\"bedrock:GetIngestionJob\"],\"Resource\":\"$KB_ARN\"}]}"
aws logs create-log-group --log-group-name "/aws/lambda/$SYNC_FN" 2>/dev/null || true
aws logs put-retention-policy --log-group-name "/aws/lambda/$SYNC_FN" --retention-in-days 14
(cd "$SRC/backend" && python3 -m zipfile -c "$WORK/sync.zip" kb_sync_function.py)
SYNC_ENV="{\"Variables\":{\"KB_ID\":\"$KB_ID\",\"DATA_SOURCE_ID\":\"$DS_ID\"}}"
if aws lambda get-function --function-name "$SYNC_FN" >/dev/null 2>&1; then
  aws lambda update-function-code --function-name "$SYNC_FN" --zip-file "fileb://$WORK/sync.zip" >/dev/null
  aws lambda wait function-updated-v2 --function-name "$SYNC_FN"
  aws lambda update-function-configuration --function-name "$SYNC_FN" --environment "$SYNC_ENV" >/dev/null
else
  for attempt in 1 2 3 4 5 6; do
    if aws lambda create-function --function-name "$SYNC_FN" --runtime python3.13 --architectures arm64 \
        --handler kb_sync_function.lambda_handler --memory-size 128 --timeout 300 \
        --role "arn:aws:iam::$ACCOUNT:role/rag-kb-sync-role" --zip-file "fileb://$WORK/sync.zip" \
        --environment "$SYNC_ENV" >/dev/null 2>"$WORK/err.txt"; then
      break
    fi
    echo "   Role chưa sẵn sàng, thử lại sau 10 giây (lần $attempt): $(grep -m1 -o 'An error occurred.*' "$WORK/err.txt" || tail -1 "$WORK/err.txt")"
    sleep 10
  done
fi
aws lambda wait function-active-v2 --function-name "$SYNC_FN"
aws lambda put-function-event-invoke-config --function-name "$SYNC_FN" \
  --maximum-retry-attempts 2 --maximum-event-age-in-seconds 3600 >/dev/null
SYNC_ARN=$(aws lambda get-function --function-name "$SYNC_FN" --query Configuration.FunctionArn --output text)
aws lambda add-permission --function-name "$SYNC_FN" --statement-id s3-docs-bucket --action lambda:InvokeFunction \
  --principal s3.amazonaws.com --source-arn "arn:aws:s3:::$DOCS_BUCKET" --source-account "$ACCOUNT" >/dev/null 2>&1 || true
aws s3api put-bucket-notification-configuration --bucket "$DOCS_BUCKET" --notification-configuration \
  "{\"LambdaFunctionConfigurations\":[{\"Id\":\"rag-kb-sync\",\"LambdaFunctionArn\":\"$SYNC_ARN\",\"Events\":[\"s3:ObjectCreated:*\",\"s3:ObjectRemoved:*\"]}]}"

# -----------------------------------------------------------------------------
step "8. Upload metadata phân quyền rồi tới tài liệu của phần mở rộng (việc upload tự kích hoạt Sync)"
# Gắn nhãn TRƯỚC, đưa tài liệu lên SAU. Chỉ upload metadata của tài liệu sắp có hoặc đang có trong bucket
# (quy-dinh-gio-lam-viec.md chỉ được upload ở ca kiểm thử 17).
for meta in "$SRC"/sample-docs/mo-rong/metadata/*.metadata.json; do
  doc=$(basename "$meta" .metadata.json)
  if [ -f "$SRC/sample-docs/mo-rong/$doc" ] || aws s3api head-object --bucket "$DOCS_BUCKET" --key "$doc" >/dev/null 2>&1; then
    aws s3 cp "$meta" "s3://$DOCS_BUCKET/$(basename "$meta")" --content-type application/json --only-show-errors
  fi
done
for file in "$SRC"/sample-docs/mo-rong/*.md "$SRC"/sample-docs/mo-rong/*.pdf; do
  aws s3 cp "$file" "s3://$DOCS_BUCKET/$(basename "$file")" --only-show-errors
done
aws s3 ls "s3://$DOCS_BUCKET/" | awk '{print "   " $4}'

# -----------------------------------------------------------------------------
WEB_ACL_ARN=""
if [ "$ENABLE_WAF" = "1" ]; then
  step "9. AWS WAF: tối đa $WAF_RATE_LIMIT request/5 phút mỗi IP, chặn IP có tiếng xấu theo danh sách của AWS"
  WAF_RATE_LIMIT="$WAF_RATE_LIMIT" python3 - > "$WORK/waf-rules.json" <<'PY'
import json, os
visibility = lambda name: {"SampledRequestsEnabled": True, "CloudWatchMetricsEnabled": True, "MetricName": name}
print(json.dumps([
    {"Name": "gioi-han-moi-ip", "Priority": 0,
     "Statement": {"RateBasedStatement": {"Limit": int(os.environ["WAF_RATE_LIMIT"]), "EvaluationWindowSec": 300, "AggregateKeyType": "IP"}},
     "Action": {"Block": {}}, "VisibilityConfig": visibility("gioi-han-moi-ip")},
    {"Name": "aws-ip-xau", "Priority": 1,
     "Statement": {"ManagedRuleGroupStatement": {"VendorName": "AWS", "Name": "AWSManagedRulesAmazonIpReputationList"}},
     "OverrideAction": {"None": {}}, "VisibilityConfig": visibility("aws-ip-xau")},
]))
PY
  # WAF cho CloudFront luôn tạo ở us-east-1 (scope CLOUDFRONT), dù hệ thống chạy ở Sydney.
  WEB_ACL_ARN=$(aws wafv2 list-web-acls --scope CLOUDFRONT --region us-east-1 \
    --query "WebACLs[?Name=='rag-web-acl'].ARN | [0]" --output text)
  if [ "$WEB_ACL_ARN" = "None" ]; then
    if ! WEB_ACL_ARN=$(aws wafv2 create-web-acl --scope CLOUDFRONT --region us-east-1 --name rag-web-acl \
        --default-action Allow={} --rules "file://$WORK/waf-rules.json" \
        --visibility-config SampledRequestsEnabled=true,CloudWatchMetricsEnabled=true,MetricName=rag-web-acl \
        --query Summary.ARN --output text 2>"$WORK/waf-err.txt"); then
      echo "   Không tạo được WAF: $(grep -m1 -o 'An error occurred.*' "$WORK/waf-err.txt" || tail -1 "$WORK/waf-err.txt")"
      WEB_ACL_ARN=""
    fi
  else
    LOCK=$(aws wafv2 get-web-acl --scope CLOUDFRONT --region us-east-1 --name rag-web-acl \
      --id "$(echo "$WEB_ACL_ARN" | awk -F/ '{print $NF}')" --query LockToken --output text)
    aws wafv2 update-web-acl --scope CLOUDFRONT --region us-east-1 --name rag-web-acl \
      --id "$(echo "$WEB_ACL_ARN" | awk -F/ '{print $NF}')" --lock-token "$LOCK" \
      --default-action Allow={} --rules "file://$WORK/waf-rules.json" \
      --visibility-config SampledRequestsEnabled=true,CloudWatchMetricsEnabled=true,MetricName=rag-web-acl >/dev/null
  fi
  [ -n "$WEB_ACL_ARN" ] && echo "   Web ACL: $WEB_ACL_ARN"
fi

# -----------------------------------------------------------------------------
step "10. CloudFront: /ask và /feedback đi tới API Gateway (kèm header bí mật), gắn WAF"
aws cloudfront get-distribution-config --id "$DIST_ID" > "$WORK/dist.json"
ETAG=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ETag"])' "$WORK/dist.json")
python3 - "$WORK/dist.json" "$API_ID" "$ORIGIN_SECRET" "$WEB_ACL_ARN" > "$WORK/dist-new.json" <<'PY'
import json, sys
path, api_id, secret, web_acl = sys.argv[1:5]
config = json.load(open(path))["DistributionConfig"]
origins = [o for o in config["Origins"]["Items"] if o["Id"] != "rag-api"]
origins.append({
    "Id": "rag-api", "DomainName": f"{api_id}.execute-api.ap-southeast-2.amazonaws.com", "OriginPath": "",
    "CustomHeaders": {"Quantity": 1, "Items": [{"HeaderName": "x-origin-verify", "HeaderValue": secret}]},
    "CustomOriginConfig": {
        "HTTPPort": 80, "HTTPSPort": 443, "OriginProtocolPolicy": "https-only",
        "OriginSslProtocols": {"Quantity": 1, "Items": ["TLSv1.2"]},
        "OriginReadTimeout": 30, "OriginKeepaliveTimeout": 5,
    },
    "ConnectionAttempts": 3, "ConnectionTimeout": 10, "OriginShield": {"Enabled": False},
})
config["Origins"] = {"Quantity": len(origins), "Items": origins}
behaviors = [b for b in (config.get("CacheBehaviors") or {}).get("Items", []) if b["PathPattern"] not in ("/ask", "/feedback")]
for pattern in ("/ask", "/feedback"):
    behaviors.append({
        "PathPattern": pattern, "TargetOriginId": "rag-api", "ViewerProtocolPolicy": "https-only",
        "AllowedMethods": {"Quantity": 7, "Items": ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"],
                           "CachedMethods": {"Quantity": 2, "Items": ["GET", "HEAD"]}},
        # Không cache câu trả lời; chuyển mọi header của người dùng (gồm Authorization) trừ Host tới API.
        "CachePolicyId": "4135ea2d-6df8-44a3-9df3-4b5a84be39ad",          # Managed-CachingDisabled
        "OriginRequestPolicyId": "b689b0a8-53d0-40ab-baf2-68738e2966ac",  # Managed-AllViewerExceptHostHeader
        "Compress": True, "SmoothStreaming": False, "FieldLevelEncryptionId": "",
        "LambdaFunctionAssociations": {"Quantity": 0}, "FunctionAssociations": {"Quantity": 0},
    })
config["CacheBehaviors"] = {"Quantity": len(behaviors), "Items": behaviors}
if web_acl:
    config["WebACLId"] = web_acl
print(json.dumps(config))
PY
aws cloudfront update-distribution --id "$DIST_ID" --if-match "$ETAG" \
  --distribution-config "file://$WORK/dist-new.json" >/dev/null

# -----------------------------------------------------------------------------
step "11. Giao diện có đăng nhập: gọi /ask cùng domain, cấu hình Cognito"
mkdir -p "$WORK/fe"
cp "$SRC/frontend/"* "$WORK/fe/"
sed -i \
  -e 's#window.RAG_API_URL || "https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask"#window.RAG_API_URL || "/ask"#' \
  -e "s#^const COGNITO_DOMAIN = \"\";#const COGNITO_DOMAIN = \"$COGNITO_DOMAIN\";#" \
  -e "s#^const COGNITO_CLIENT_ID = \"\";#const COGNITO_CLIENT_ID = \"$CLIENT_ID\";#" \
  "$WORK/fe/app.js"
grep -q "COGNITO_CLIENT_ID = \"$CLIENT_ID\"" "$WORK/fe/app.js" || { echo "Không cấu hình được app.js"; exit 1; }
aws s3 cp "$WORK/fe/" "s3://$FE_BUCKET/" --recursive --only-show-errors
aws cloudfront create-invalidation --distribution-id "$DIST_ID" --paths "/*" >/dev/null

put USER_POOL_ID "$POOL_ID"
put COGNITO_CLIENT_ID "$CLIENT_ID"
put COGNITO_DOMAIN "$COGNITO_DOMAIN"
put GUARDRAIL_ID "$GUARDRAIL_ID"
put GUARDRAIL_VERSION "$GUARDRAIL_VERSION"
put SYNC_FUNCTION "$SYNC_FN"
[ -n "$WEB_ACL_ARN" ] && put WEB_ACL_ARN "$WEB_ACL_ARN"

# -----------------------------------------------------------------------------
step "12. Chờ CloudFront cập nhật rồi kiểm tra nhanh (thường 3–10 phút)"
aws cloudfront wait distribution-deployed --id "$DIST_ID"
code() { curl -s -o /dev/null -w "%{http_code}" "$@"; }
echo "Hỏi qua CloudFront khi chưa đăng nhập, mong đợi 401: $(code -X POST "https://$CF_DOMAIN/ask" -H 'content-type: application/json' -d '{"question":"Phép năm?"}')"
echo "Gọi thẳng API Gateway khi chưa đăng nhập, mong đợi 401: $(code -X POST "https://$API_ID.execute-api.ap-southeast-2.amazonaws.com/ask" -H 'content-type: application/json' -d '{"question":"Phép năm?"}')"
echo "Trang chủ qua CloudFront, mong đợi 200: $(code "https://$CF_DOMAIN/")"
echo
echo "=== XONG. Mở https://$CF_DOMAIN rồi đăng nhập bằng user mẫu."
echo "    Kiểm thử đầu cuối có đăng nhập: python3 $SRC/tests/e2e_test.py --employee <email> --manager <email>"
