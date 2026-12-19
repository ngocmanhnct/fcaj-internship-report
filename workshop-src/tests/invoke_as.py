#!/usr/bin/env python3
"""Gọi thẳng Lambda rag-query-handler dưới vai trò nhân viên, quản lý hoặc quản lý tài liệu (mục 5.9).

Dùng để thử phân quyền, Guardrails và giới hạn mỗi ngày mà không cần đăng nhập trên web: script tạo
một event giống hệt event API Gateway gửi sau khi JWT authorizer đã xác thực token, rồi gọi Lambda
bằng AWS CLI. Chỉ người có quyền lambda:InvokeFunction trong tài khoản (ví dụ CloudShell của bạn)
mới chạy được, nên đây không phải lỗ hổng: người dùng bên ngoài vẫn phải đi qua CloudFront và Cognito.

Cách chạy trong CloudShell:
    python3 invoke_as.py employee "Xếp loại A được thưởng bao nhiêu tháng lương?"
    python3 invoke_as.py manager  "Xếp loại A được thưởng bao nhiêu tháng lương?"
    python3 invoke_as.py employee "..." --user-id test-quota   # đổi người dùng (đếm giới hạn riêng)
    python3 invoke_as.py doc_admin "Văn bản hết hiệu lực phải được xoá trong bao lâu?"
    python3 invoke_as.py employee --docs   # GET /docs: chỉ quản lý tài liệu được xem, vai trò khác nhận 403
"""
import argparse
import json
import subprocess
import tempfile

FUNCTION = "rag-query-handler"
GROUPS = {"employee": "[nhan-vien]", "manager": "[quan-ly]", "doc_admin": "[nhan-vien quan-ly-tai-lieu]"}


def aws(*args):
    return subprocess.run(["aws", *args], check=True, capture_output=True, text=True).stdout


def main():
    parser = argparse.ArgumentParser(description="Gọi Lambda rag-query-handler dưới một vai trò")
    parser.add_argument("role", choices=sorted(GROUPS))
    parser.add_argument("question", nargs="?", default="")
    parser.add_argument("--docs", action="store_true", help="Gọi GET /docs thay cho POST /ask")
    parser.add_argument("--user-id", help="Giá trị sub giả lập (mặc định test-<vai trò>)")
    args = parser.parse_args()

    env = json.loads(aws("lambda", "get-function-configuration", "--function-name", FUNCTION,
                         "--query", "Environment.Variables", "--output", "json")) or {}
    if not args.docs and not args.question:
        parser.error("cần câu hỏi, hoặc dùng --docs")
    method, path = ("GET", "/docs") if args.docs else ("POST", "/ask")
    headers = {"content-type": "application/json"}
    if env.get("ORIGIN_SECRET"):
        headers["x-origin-verify"] = env["ORIGIN_SECRET"]  # giống header CloudFront gắn vào
    event = {
        "version": "2.0",
        "routeKey": f"{method} {path}",
        "rawPath": path,
        "headers": headers,
        "requestContext": {
            "http": {"method": method, "path": path},
            "authorizer": {"jwt": {"claims": {"sub": args.user_id or f"test-{args.role}",
                                              "cognito:groups": GROUPS[args.role]}, "scopes": None}},
        },
        "body": None if args.docs else json.dumps({"question": args.question}, ensure_ascii=False),
        "isBase64Encoded": False,
    }
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(event, f, ensure_ascii=False)
        event_path = f.name
    out_path = event_path + ".out"
    aws("lambda", "invoke", "--function-name", FUNCTION, "--cli-binary-format", "raw-in-base64-out",
        "--payload", f"file://{event_path}", out_path)
    result = json.load(open(out_path, encoding="utf-8"))
    body = json.loads(result.get("body") or "{}")
    print(f"HTTP {result.get('statusCode')} · vai trò {args.role} · {method} {path}" + (" · BỊ CHẶN" if body.get("blocked") else ""))
    if args.docs:
        if "documents" in body:
            print(f"{len(body['documents'])} tài liệu; đồng bộ gần nhất: {(body.get('lastSync') or {}).get('status')}")
        else:
            print("Lỗi:", body.get("error"))
        return
    print("Đáp:", body.get("answer") or body.get("error"))
    for source in body.get("sources", []):
        date = f" (hiệu lực {source['effectiveDate']})" if source.get("effectiveDate") else ""
        print(f"  - {source.get('file')}{date}")


if __name__ == "__main__":
    main()
