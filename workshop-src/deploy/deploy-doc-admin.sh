#!/usr/bin/env bash
# =============================================================================
# Vai trò "Quản lý tài liệu" (mục 5.9, phần 10): upload, đổi nhãn, xoá tài liệu ngay trên web
#   1. Amazon Cognito: nhóm quan-ly-tai-lieu (và user mẫu nếu muốn)
#   2. IAM: Lambda rag-query-handler được đọc/ghi/xoá file trong bucket tài liệu, xem trạng thái Sync
#   3. Lambda rag-query-handler: code mới và biến môi trường DOCS_BUCKET, DATA_SOURCE_ID, DOC_ADMIN_GROUP
#   4. API Gateway: route GET /docs, POST /docs/upload-url, /docs/label, /docs/delete (bắt buộc JWT)
#   5. Amazon S3: CORS cho bucket tài liệu, để trình duyệt upload thẳng bằng URL ký trước
#   6. CloudFront: /docs và /docs/* đi tới API Gateway như /ask
#   7. Giao diện mới có trang Quản lý tài liệu
#   8. Tài liệu mẫu chỉ nhóm quản lý tài liệu được xem
#
# Chạy SAU deploy-security.sh, trong AWS CloudShell ở Region Sydney:
#   KB_ID=<ID Knowledge Base> DOCS_BUCKET=<bucket tài liệu> bash deploy-doc-admin.sh
# Tùy chọn:
#   TEST_USERS_EMAIL=<email của bạn>  tạo user mẫu <tên>+tailieu@... thuộc nhóm nhan-vien và quan-ly-tai-lieu
# Chạy lại nhiều lần vẫn an toàn.
# =============================================================================
set -euo pipefail
export AWS_REGION=ap-southeast-2 AWS_DEFAULT_REGION=ap-southeast-2 AWS_PAGER=""

: "${KB_ID:?Thiếu KB_ID (ID Knowledge Base)}"
: "${DOCS_BUCKET:?Thiếu DOCS_BUCKET (bucket chứa tài liệu)}"
GROUP=quan-ly-tai-lieu

OUT=~/rag-outputs.txt
[ -f "$OUT" ] || { echo "Chưa có $OUT: hãy chạy deploy-aws-cli.sh và deploy-security.sh trước."; exit 1; }
get() { grep -m1 "^$1=" "$OUT" | cut -d= -f2-; }
step() { echo; echo "=== $*"; }

API_ID=$(get API_ID); DIST_ID=$(get DISTRIBUTION_ID); FE_BUCKET=$(get FRONTEND_BUCKET)
POOL_ID=$(get USER_POOL_ID); CLIENT_ID=$(get COGNITO_CLIENT_ID); COGNITO_DOMAIN=$(get COGNITO_DOMAIN)
CF_DOMAIN=$(get CLOUDFRONT_URL); CF_DOMAIN=${CF_DOMAIN#https://}
[ -n "$POOL_ID" ] || { echo "Chưa có USER_POOL_ID trong $OUT: hãy chạy deploy-security.sh trước."; exit 1; }
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
SRC="$(cd "$(dirname "$0")/.." && pwd)"
WORK=$(mktemp -d)
FN=rag-query-handler
DS_ID=$(aws bedrock-agent list-data-sources --knowledge-base-id "$KB_ID" --query 'dataSourceSummaries[0].dataSourceId' --output text)

# -----------------------------------------------------------------------------
step "1. Amazon Cognito: nhóm $GROUP"
aws cognito-idp get-group --user-pool-id "$POOL_ID" --group-name "$GROUP" >/dev/null 2>&1 || \
  aws cognito-idp create-group --user-pool-id "$POOL_ID" --group-name "$GROUP" \
    --description "Quản lý tài liệu: upload, đổi nhãn, xoá tài liệu của trợ lý" >/dev/null
if [ -n "${TEST_USERS_EMAIL:-}" ]; then
  email="${TEST_USERS_EMAIL%@*}+tailieu@${TEST_USERS_EMAIL#*@}"
  if ! aws cognito-idp admin-get-user --user-pool-id "$POOL_ID" --username "$email" >/dev/null 2>&1; then
    # Cognito tự gửi mật khẩu tạm qua email; người dùng tự đặt mật khẩu mới ở lần đăng nhập đầu.
    aws cognito-idp admin-create-user --user-pool-id "$POOL_ID" --username "$email" \
      --user-attributes Name=email,Value="$email" Name=email_verified,Value=true \
      --desired-delivery-mediums EMAIL >/dev/null
    echo "   Đã tạo user mẫu $email, Cognito đã gửi mật khẩu tạm tới email này"
  fi
  # Quản lý tài liệu vẫn là nhân viên khi hỏi đáp: thuộc cả hai nhóm.
  for group in nhan-vien "$GROUP"; do
    aws cognito-idp admin-add-user-to-group --user-pool-id "$POOL_ID" --username "$email" --group-name "$group"
  done
fi

# -----------------------------------------------------------------------------
step "2. IAM: quyền quản lý file trong s3://$DOCS_BUCKET cho Lambda $FN"
sed -e "s/<DOCS_BUCKET>/$DOCS_BUCKET/g" -e "s/<ACCOUNT_ID>/$ACCOUNT/g" -e "s/<KB_ID>/$KB_ID/g" \
  "$SRC/backend/iam-policy-doc-admin.json" > "$WORK/policy.json"
aws iam put-role-policy --role-name rag-query-handler-role --policy-name rag-doc-admin \
  --policy-document "file://$WORK/policy.json"

# -----------------------------------------------------------------------------
step "3. Lambda $FN: code mới, thêm biến môi trường (giữ nguyên các biến đang có)"
aws lambda get-function-configuration --function-name "$FN" --query 'Environment.Variables' --output json > "$WORK/env-old.json"
DOCS_BUCKET="$DOCS_BUCKET" DS_ID="$DS_ID" GROUP="$GROUP" python3 - "$WORK/env-old.json" > "$WORK/env.json" <<'PY'
import json, os, sys
variables = json.load(open(sys.argv[1])) or {}
variables.update({"DOCS_BUCKET": os.environ["DOCS_BUCKET"], "DATA_SOURCE_ID": os.environ["DS_ID"],
                  "DOC_ADMIN_GROUP": os.environ["GROUP"]})
print(json.dumps({"Variables": variables}))
PY
aws lambda update-function-configuration --function-name "$FN" --environment "file://$WORK/env.json" >/dev/null
aws lambda wait function-updated --function-name "$FN"
(cd "$SRC/backend" && zip -q "$WORK/fn.zip" lambda_function.py)
aws lambda update-function-code --function-name "$FN" --zip-file "fileb://$WORK/fn.zip" >/dev/null
aws lambda wait function-updated --function-name "$FN"

# -----------------------------------------------------------------------------
step "4. API Gateway: route /docs, bắt buộc đăng nhập (JWT authorizer cognito-jwt)"
AUTH_ID=$(aws apigatewayv2 get-authorizers --api-id "$API_ID" --query "Items[?Name=='cognito-jwt'].AuthorizerId | [0]" --output text)
ASK_ROUTE=$(aws apigatewayv2 get-routes --api-id "$API_ID" --query "Items[?RouteKey=='POST /ask'].RouteId | [0]" --output text)
TARGET=$(aws apigatewayv2 get-route --api-id "$API_ID" --route-id "$ASK_ROUTE" --query Target --output text)
for key in "GET /docs" "POST /docs/upload-url" "POST /docs/label" "POST /docs/delete"; do
  ROUTE=$(aws apigatewayv2 get-routes --api-id "$API_ID" --query "Items[?RouteKey=='$key'].RouteId | [0]" --output text)
  if [ "$ROUTE" = "None" ]; then
    ROUTE=$(aws apigatewayv2 create-route --api-id "$API_ID" --route-key "$key" --target "$TARGET" --query RouteId --output text)
  fi
  aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$ROUTE" \
    --authorization-type JWT --authorizer-id "$AUTH_ID" >/dev/null
done
aws lambda add-permission --function-name "$FN" --statement-id apigw-docs --action lambda:InvokeFunction \
  --principal apigateway.amazonaws.com \
  --source-arn "arn:aws:execute-api:ap-southeast-2:$ACCOUNT:$API_ID/*/*/docs*" >/dev/null 2>&1 || true
aws apigatewayv2 update-api --api-id "$API_ID" --cors-configuration \
  "{\"AllowOrigins\":[\"https://$CF_DOMAIN\"],\"AllowMethods\":[\"GET\",\"POST\",\"OPTIONS\"],\"AllowHeaders\":[\"content-type\",\"authorization\"],\"MaxAge\":300}" >/dev/null

# -----------------------------------------------------------------------------
step "5. Amazon S3: CORS cho s3://$DOCS_BUCKET (trình duyệt upload thẳng, chỉ từ trang web của công ty)"
aws s3api put-bucket-cors --bucket "$DOCS_BUCKET" --cors-configuration \
  "{\"CORSRules\":[{\"AllowedOrigins\":[\"https://$CF_DOMAIN\"],\"AllowedMethods\":[\"POST\"],\"AllowedHeaders\":[\"*\"],\"ExposeHeaders\":[\"ETag\"],\"MaxAgeSeconds\":300}]}"

# -----------------------------------------------------------------------------
step "6. CloudFront: /docs và /docs/* đi tới API Gateway (giống /ask)"
aws cloudfront get-distribution-config --id "$DIST_ID" > "$WORK/dist.json"
ETAG=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ETag"])' "$WORK/dist.json")
python3 - "$WORK/dist.json" > "$WORK/dist-new.json" <<'PY'
import copy, json, sys
config = json.load(open(sys.argv[1]))["DistributionConfig"]
items = (config.get("CacheBehaviors") or {}).get("Items", [])
template = next(b for b in items if b["PathPattern"] == "/ask")   # dùng lại đúng cấu hình của /ask
items = [b for b in items if b["PathPattern"] not in ("/docs", "/docs/*")]
for pattern in ("/docs", "/docs/*"):
    behavior = copy.deepcopy(template)
    behavior["PathPattern"] = pattern
    items.append(behavior)
config["CacheBehaviors"] = {"Quantity": len(items), "Items": items}
print(json.dumps(config))
PY
aws cloudfront update-distribution --id "$DIST_ID" --if-match "$ETAG" \
  --distribution-config "file://$WORK/dist-new.json" >/dev/null

# -----------------------------------------------------------------------------
step "7. Giao diện có trang Quản lý tài liệu"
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

# -----------------------------------------------------------------------------
step "8. Tài liệu mẫu chỉ nhóm quản lý tài liệu được xem (upload nhãn trước, việc upload tự kích hoạt Sync)"
aws s3 cp "$SRC/sample-docs/quan-ly-tai-lieu/metadata/" "s3://$DOCS_BUCKET/" --recursive --only-show-errors
aws s3 cp "$SRC/sample-docs/quan-ly-tai-lieu/quy-trinh-quan-ly-tai-lieu.md" "s3://$DOCS_BUCKET/" --only-show-errors

# -----------------------------------------------------------------------------
step "9. Chờ CloudFront cập nhật rồi kiểm tra nhanh (thường 3–10 phút)"
aws cloudfront wait distribution-deployed --id "$DIST_ID"
code() { curl -s -o /dev/null -w "%{http_code}" "$@"; }
echo "Xem danh sách tài liệu khi chưa đăng nhập, mong đợi 401: $(code "https://$CF_DOMAIN/docs")"
echo "Xoá tài liệu khi chưa đăng nhập, mong đợi 401: $(code -X POST "https://$CF_DOMAIN/docs/delete" -H 'content-type: application/json' -d '{"key":"chinh-sach-nghi-phep.md"}')"
echo
echo "=== XONG. Đăng nhập bằng tài khoản thuộc nhóm $GROUP rồi bấm \"Quản lý tài liệu\" trên thanh tài khoản."
