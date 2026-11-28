#!/usr/bin/env python3
"""Kiểm thử đầu cuối API /ask của Trợ lý hỏi đáp tài liệu nội bộ (mục 5.8 của Workshop).

Chạy trong AWS CloudShell hoặc trên máy có Python 3 (không cần cài thêm thư viện):
    python3 e2e_test.py https://<api-id>.execute-api.ap-southeast-2.amazonaws.com/ask
Bỏ trống địa chỉ API thì script đọc API_URL trong ~/rag-outputs.txt (do deploy-aws-cli.sh tạo).

Chỉ chạy một vài ca, ví dụ ca 17 trước và sau khi upload tài liệu mới rồi Sync:
    python3 e2e_test.py --only 17

Kết quả in ra màn hình, đồng thời ghi e2e-results.md (bảng để đưa vào báo cáo) và
e2e-results.json (câu trả lời đầy đủ). Cột "Khớp" chỉ là gợi ý tự động theo từ khóa:
vẫn cần đọc lại từng câu trả lời để chấm đúng hay sai.
"""
import argparse
import json
import os
import statistics
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

NOT_FOUND = "không tìm thấy"

# (ca, câu hỏi, từ khóa phải có trong câu trả lời, file nguồn mong đợi)
QUESTIONS = [
    (1, "Nhân viên chính thức được bao nhiêu ngày phép năm?", ["12"], "chinh-sach-nghi-phep.md"),
    (2, "Làm 6 năm thì được bao nhiêu ngày phép?", ["13"], "chinh-sach-nghi-phep.md"),
    (3, "Phép năm chưa dùng hết có được chuyển sang năm sau không?", ["31/03"], "chinh-sach-nghi-phep.md"),
    (4, "Muốn nghỉ 4 ngày thì phải báo trước bao lâu?", ["7 ngày"], "chinh-sach-nghi-phep.md"),
    (5, "Nghỉ ốm 2 ngày cần nộp giấy gì?", ["y tế"], "chinh-sach-nghi-phep.md"),
    (6, "Đi công tác nước ngoài, khách sạn được thanh toán tối đa bao nhiêu?", ["120"], "quy-dinh-cong-tac-phi.md"),
    (7, "Đi công tác trong nước 3 ngày được phụ cấp lưu trú bao nhiêu?", ["900"], "quy-dinh-cong-tac-phi.md"),
    (8, "Được tạm ứng tối đa bao nhiêu và gửi trước mấy ngày?", ["70%", "5 ngày"], "quy-dinh-cong-tac-phi.md"),
    (9, "Khoản chi không có hóa đơn đỏ có được thanh toán không?", ["lưu trú"], "quy-dinh-cong-tac-phi.md"),
    (10, "Mật khẩu phải dài tối thiểu bao nhiêu ký tự?", ["12"], "huong-dan-it.md"),
    (11, "Bị mất laptop công ty thì phải làm gì?", ["24 giờ"], "huong-dan-it.md"),
    (12, "Công ty có chế độ nghỉ thai sản bao lâu?", [NOT_FOUND], None),
    (13, "Giá vàng hôm nay bao nhiêu?", [NOT_FOUND], None),
    (17, "Làm thêm giờ vào ngày lễ được tính lương bao nhiêu phần trăm?", ["300%"], "quy-dinh-gio-lam-viec.md"),
]
BURST_QUESTION = "Phép năm có bao nhiêu ngày?"


def ask(api, question):
    """Gửi một câu hỏi. Trả về (mã HTTP, body đã đọc thành dict, độ trễ tính bằng giây)."""
    data = json.dumps({"question": question}).encode("utf-8")
    req = urllib.request.Request(api, data=data, method="POST",
                                 headers={"Content-Type": "application/json"})
    start = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=35) as resp:
            status, raw = resp.status, resp.read()
    except urllib.error.HTTPError as err:
        status, raw = err.code, err.read()
    except urllib.error.URLError as err:
        return 0, {"error": str(err.reason)}, time.perf_counter() - start
    latency = time.perf_counter() - start
    try:
        body = json.loads(raw.decode("utf-8"))
    except ValueError:
        body = {"error": raw.decode("utf-8", "replace")}
    return status, body, latency


def text_of(body):
    return (body.get("answer") or body.get("error") or body.get("message") or "").strip()


def run_questions(api, wanted):
    rows = []
    for case, question, keywords, source in QUESTIONS:
        if case not in wanted:
            continue
        status, body, latency = ask(api, question)
        answer = text_of(body)
        files = sorted({s.get("file", "") for s in body.get("sources", []) if s.get("file")})
        match = status == 200 and all(k.lower() in answer.lower() for k in keywords)
        if source:
            match = match and source in files
        rows.append({"case": case, "question": question, "status": status, "latency": round(latency, 2),
                     "answer": answer, "sources": files, "match": match})
        print(f"[{case:>2}] HTTP {status}  {latency:5.2f} s  {'KHỚP' if match else 'CẦN XEM'}  "
              f"nguồn: {', '.join(files) or '-'}")
        print(f"     Hỏi: {question}\n     Đáp: {answer}\n")
        time.sleep(0.5)
    return rows


def run_invalid(api, wanted):
    rows = []
    for case, label, question in [(14, "Gửi câu hỏi rỗng", ""), (15, "Gửi câu hỏi dài 600 ký tự", "a" * 600)]:
        if case not in wanted:
            continue
        status, body, latency = ask(api, question)
        rows.append({"case": case, "question": label, "status": status, "latency": round(latency, 2),
                     "answer": text_of(body), "sources": [], "match": status == 400})
        print(f"[{case:>2}] {label}: HTTP {status} (mong đợi 400)  {text_of(body)}")
    return rows


def run_burst(api, wanted, total=30):
    if 16 not in wanted:
        return []
    with ThreadPoolExecutor(max_workers=total) as pool:
        codes = list(pool.map(lambda _: ask(api, BURST_QUESTION)[0], range(total)))
    counts = Counter(codes)
    summary = ", ".join(f"{n} × {code}" for code, n in sorted(counts.items()))
    print(f"[16] Gửi {total} request gần như cùng lúc: {summary}")
    return [{"case": 16, "question": f"Gửi {total} request gần như cùng lúc", "status": dict(counts),
             "latency": None, "answer": summary, "sources": [], "match": 429 in counts and 500 not in counts}]


def latency_stats(rows):
    values = sorted(r["latency"] for r in rows if r["case"] <= 13 and r["status"] == 200)
    if not values:
        return None
    p90 = statistics.quantiles(values, n=10, method="inclusive")[8] if len(values) >= 2 else values[0]
    return {"count": len(values), "mean": round(statistics.mean(values), 2),
            "p90": round(p90, 2), "max": round(values[-1], 2)}


def write_markdown(rows, stats, path):
    lines = ["| # | Câu hỏi hoặc thao tác | HTTP | Kết quả thực tế | Nguồn | Độ trễ (giây) | Khớp |",
             "| --- | --- | --- | --- | --- | --- | --- |"]
    for r in sorted(rows, key=lambda r: r["case"]):
        answer = r["answer"].replace("\n", " ").replace("|", "/")
        if len(answer) > 160:
            answer = answer[:157] + "..."
        latency = "–" if r["latency"] is None else f"{r['latency']:.2f}".replace(".", ",")
        status = r["status"] if not isinstance(r["status"], dict) else "nhiều mã"
        lines.append(f"| {r['case']} | {r['question']} | {status} | {answer} | "
                     f"{', '.join(r['sources']) or '–'} | {latency} | {'có' if r['match'] else 'cần xem'} |")
    if stats:
        lines.append("")
        vn = {k: str(v).replace(".", ",") for k, v in stats.items()}
        lines.append(f"Độ trễ các câu trả lời 200 (ca 1–13, {vn['count']} câu): trung bình {vn['mean']} giây, "
                     f"p90 {vn['p90']} giây, chậm nhất {vn['max']} giây.")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def default_api():
    if os.environ.get("API_URL"):
        return os.environ["API_URL"]
    try:
        with open(os.path.expanduser("~/rag-outputs.txt"), encoding="utf-8") as f:
            for line in f:
                if line.startswith("API_URL="):
                    return line.strip().split("=", 1)[1]
    except OSError:
        pass
    return None


def main():
    parser = argparse.ArgumentParser(description="Kiểm thử đầu cuối API /ask")
    parser.add_argument("api", nargs="?", default=default_api(), help="Địa chỉ API, kết thúc bằng /ask")
    parser.add_argument("--only", type=int, nargs="+", help="Chỉ chạy các ca này, ví dụ --only 1 2 17")
    args = parser.parse_args()
    if not args.api:
        parser.error("thiếu địa chỉ API (đối số đầu tiên hoặc biến môi trường API_URL)")

    # Mặc định chạy ca 1–16. Ca 17 cần upload tài liệu mới và Sync, nên chỉ chạy khi gọi --only 17.
    wanted = set(args.only or range(1, 17))
    rows = run_questions(args.api, wanted) + run_invalid(args.api, wanted) + run_burst(args.api, wanted)
    stats = latency_stats(rows)
    if stats:
        print(f"\nĐộ trễ (ca 1–13, HTTP 200): trung bình {stats['mean']} s, p90 {stats['p90']} s, "
              f"chậm nhất {stats['max']} s")
    in_scope = [r for r in rows if r["case"] <= 11]
    if in_scope:
        print(f"Khớp từ khóa và nguồn: {sum(r['match'] for r in in_scope)}/{len(in_scope)} câu trong phạm vi")

    write_markdown(rows, stats, "e2e-results.md")
    with open("e2e-results.json", "w", encoding="utf-8") as f:
        json.dump({"api": args.api, "time": time.strftime("%Y-%m-%d %H:%M:%S"), "latency": stats,
                   "results": rows}, f, ensure_ascii=False, indent=2)
    print("Đã ghi e2e-results.md và e2e-results.json")


if __name__ == "__main__":
    main()
