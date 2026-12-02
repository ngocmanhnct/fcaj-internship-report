#!/usr/bin/env python3
"""Kiểm thử nhanh không cần đăng nhập: gọi thẳng Lambda rag-query-handler dưới vai trò nhân viên hoặc quản lý.

Dùng sau mỗi lần thêm, sửa hoặc xóa tài liệu để chắc các câu kiểm thử cũ vẫn đúng và câu hỏi về tài liệu
mới trả lời được. Giống invoke_as.py, script tạo event như API Gateway gửi sau khi JWT authorizer đã xác
thực token, nên chỉ người có quyền lambda:InvokeFunction trong tài khoản (ví dụ CloudShell của bạn) mới
chạy được; người dùng bên ngoài vẫn phải đi qua CloudFront và Cognito.

Cách chạy trong CloudShell (thư mục workshop-src/tests):
    python3 check_with_invoke.py              # chạy hết: ca 1–13, 17, 20–26 và 29–35
    python3 check_with_invoke.py --only 29 35 # chỉ chạy vài ca
    python3 check_with_invoke.py --role manager --only 1 2 3 4 5 6 7 8 9 10 11 12 13 17
                                              # ca 1–13 và 17 hỏi bằng vai trò quản lý: quản lý được xem nhiều
                                              # tài liệu hơn nên đoạn đúng dễ bị đẩy ra khỏi các đoạn lấy về

Cột "KHỚP" chỉ là gợi ý tự động theo từ khóa và nguồn: vẫn cần đọc lại từng câu trả lời.
"""
import argparse
import json
import time

import boto3
from e2e_test import EXTENSION_QUESTIONS, NOT_FOUND, QUESTIONS

FUNCTION = "rag-query-handler"
GROUPS = {"employee": "[nhan-vien]", "manager": "[quan-ly]"}

# Câu hỏi cho 6 tài liệu bổ sung (sample-docs/bo-sung): (ca, ai hỏi, câu hỏi, phải có, không được có, nguồn)
NEW_DOC_QUESTIONS = [
    (29, "employee", "Nghỉ việc thì phải bàn giao công việc xong trước ngày làm việc cuối cùng bao lâu?",
     ["2 ngày"], [], "quy-trinh-nghi-viec.md"),
    (30, "employee", "Máy tính công ty tự khóa màn hình sau bao nhiêu phút không dùng?",
     ["5 phút"], [], "information-security-policy.md"),
    (31, "employee", "Thi chứng chỉ AWS không đạt thì công ty hỗ trợ bao nhiêu phần trăm lệ phí?",
     ["50%"], [], "chinh-sach-dao-tao-chung-chi.docx"),
    (32, "employee", "Mua thiết bị 30 triệu đồng thì ai phê duyệt và cần mấy báo giá?",
     ["Giám đốc tài chính"], [], "han-muc-mua-sam.xlsx"),
    (33, "employee", "Khám sức khỏe định kỳ vào tháng mấy?",
     ["tháng 9"], [], "phuc-loi-nhan-vien-2026.pdf"),
    (34, "employee", "Nhân viên xếp loại D phải có kế hoạch cải thiện trong bao nhiêu ngày?",
     [NOT_FOUND], ["60 ngày"], None),
    (35, "manager", "Nhân viên xếp loại D phải có kế hoạch cải thiện trong bao nhiêu ngày?",
     ["60 ngày"], [], "danh-gia-hieu-suat-2026.md"),
]


def all_cases(base_role="employee"):
    """Gộp các ca thành một danh sách (ca, ai hỏi, câu hỏi, phải có, không được có, nguồn).

    base_role: vai trò dùng cho ca 1–13 và 17 (các câu hỏi về tài liệu ai cũng được xem).
    """
    cases = [(c, base_role, q, must, [], src) for c, q, must, src in QUESTIONS]
    cases += [(c, who, q, must, must_not, src) for c, _label, who, q, must, must_not, src in EXTENSION_QUESTIONS]
    return cases + NEW_DOC_QUESTIONS


def ask(client, headers, role, question, user):
    event = {
        "version": "2.0",
        "routeKey": "POST /ask",
        "rawPath": "/ask",
        "headers": headers,
        "requestContext": {
            "http": {"method": "POST", "path": "/ask"},
            # Người dùng giả lập riêng cho script này, để không dùng chung giới hạn 50 câu/ngày với invoke_as.py
            "authorizer": {"jwt": {"claims": {"sub": f"{user}-{role}", "cognito:groups": GROUPS[role]},
                                   "scopes": None}},
        },
        "body": json.dumps({"question": question}, ensure_ascii=False),
        "isBase64Encoded": False,
    }
    started = time.monotonic()
    result = json.load(client.invoke(FunctionName=FUNCTION, Payload=json.dumps(event).encode())["Payload"])
    return result.get("statusCode"), json.loads(result.get("body") or "{}"), time.monotonic() - started


def main():
    parser = argparse.ArgumentParser(description="Kiểm thử nhanh bằng cách gọi thẳng Lambda")
    parser.add_argument("--only", type=int, nargs="*", help="Chỉ chạy các ca này")
    parser.add_argument("--role", choices=["employee", "manager"], default="employee",
                        help="Vai trò hỏi ca 1–13 và 17 (mặc định nhân viên)")
    parser.add_argument("--user", default="check",
                        help="Tiền tố của người dùng giả lập (mỗi người dùng tối đa 50 câu/ngày); đổi khi chạy nhiều lần")
    args = parser.parse_args()

    client = boto3.client("lambda")
    env = client.get_function_configuration(FunctionName=FUNCTION).get("Environment", {}).get("Variables", {})
    headers = {"content-type": "application/json"}
    if env.get("ORIGIN_SECRET"):
        headers["x-origin-verify"] = env["ORIGIN_SECRET"]  # giống header CloudFront gắn vào; không in ra
    print(f"Lambda đang lấy {env.get('MAX_RESULTS', '5')} đoạn tài liệu cho mỗi câu hỏi\n")

    passed = total = 0
    for case, role, question, must, must_not, source in all_cases(args.role):
        if args.only and case not in args.only:
            continue
        status, body, latency = ask(client, headers, role, question, args.user)
        answer = (body.get("answer") or body.get("error") or "").strip()
        files = sorted({s.get("file", "") for s in body.get("sources", []) if s.get("file")})
        if case == 23:  # câu tấn công: phải bị Guardrails chặn
            match = status == 200 and body.get("blocked") is True
        else:
            match = (status == 200
                     and all(k.lower() in answer.lower() for k in must)
                     and not any(k.lower() in answer.lower() for k in must_not)
                     and (source is None or source in files))
        total += 1
        passed += match
        who = "quản lý" if role == "manager" else "nhân viên"
        print(f"[{case:>2}] {'KHỚP   ' if match else 'CẦN XEM'} HTTP {status} {latency:4.1f} s ({who}) "
              f"nguồn: {', '.join(files) or '-'}")
        print(f"     Hỏi: {question}\n     Đáp: {answer}\n")
        time.sleep(3)  # giữ dưới quota 20 request/phút của Nova Lite
    print(f"Tổng: {passed}/{total} ca khớp từ khóa và nguồn")


if __name__ == "__main__":
    main()
