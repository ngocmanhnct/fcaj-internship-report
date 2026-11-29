"""
rag-kb-sync
===========
Lambda tự Sync Knowledge Base khi tài liệu trong bucket thay đổi (phần mở rộng, mục 5.9).

  Amazon S3 (ObjectCreated / ObjectRemoved trong bucket tài liệu)
    -> AWS Lambda (file này)
    -> Amazon Bedrock Knowledge Bases: StartIngestionJob

Vì sao cần chờ: mỗi data source chỉ chạy được MỘT lần Sync tại một thời điểm. Upload nhiều
file cùng lúc sẽ sinh nhiều sự kiện, nên hàm này:
  1. bỏ qua nếu đã có lần Sync bắt đầu SAU lúc file thay đổi (lần đó sẽ quét cả file này);
  2. nếu đang có lần Sync chạy dở, chờ nó xong rồi mới bắt đầu lần mới;
  3. chờ quá lâu thì báo lỗi để Lambda tự chạy lại (gọi bất đồng bộ được thử lại tối đa 2 lần).

Biến môi trường:
  KB_ID           ID của Knowledge Base
  DATA_SOURCE_ID  ID của data source trỏ tới bucket tài liệu
"""

import json
import os
import time
from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

KB_ID = os.environ.get("KB_ID", "")
DATA_SOURCE_ID = os.environ.get("DATA_SOURCE_ID", "")
WAIT_SECONDS = 15
MAX_WAIT_SECONDS = 240  # Nhỏ hơn timeout 300 giây của Lambda
RUNNING = ("STARTING", "IN_PROGRESS", "STOPPING")

_agent = boto3.client("bedrock-agent")


def lambda_handler(event, context):
    records = [r for r in event.get("Records") or [] if "s3" in r]
    keys = [r["s3"]["object"]["key"] for r in records]
    changed_at = min((_event_time(r) for r in records), default=datetime.now(timezone.utc))
    deadline = time.monotonic() + MAX_WAIT_SECONDS

    while True:
        jobs = _agent.list_ingestion_jobs(
            knowledgeBaseId=KB_ID,
            dataSourceId=DATA_SOURCE_ID,
            sortBy={"attribute": "STARTED_AT", "order": "DESCENDING"},
            maxResults=5,
        ).get("ingestionJobSummaries", [])

        if any(job["startedAt"] >= changed_at for job in jobs):
            _log("covered", keys)  # Lần Sync mới hơn thay đổi này sẽ quét cả các file trên
            return {"status": "covered"}

        if not any(job["status"] in RUNNING for job in jobs):
            try:
                job = _agent.start_ingestion_job(
                    knowledgeBaseId=KB_ID,
                    dataSourceId=DATA_SOURCE_ID,
                    description="Tự Sync khi tài liệu thay đổi",
                )["ingestionJob"]
                _log("started", keys, jobId=job["ingestionJobId"])
                return {"status": "started", "jobId": job["ingestionJobId"]}
            except ClientError as exc:
                # Một Lambda khác vừa bắt đầu Sync trước: quay lại vòng lặp để kiểm tra.
                if exc.response.get("Error", {}).get("Code") not in ("ConflictException", "ValidationException"):
                    raise

        if time.monotonic() > deadline:
            raise TimeoutError("Lần Sync trước chạy quá lâu, Lambda sẽ tự thử lại sau")
        time.sleep(WAIT_SECONDS)


def _event_time(record):
    """eventTime của S3 có dạng 2026-11-30T03:10:00.123Z."""
    text = record.get("eventTime", "")
    try:
        return datetime.fromisoformat(text.replace("Z", "+00:00"))
    except ValueError:
        return datetime.now(timezone.utc)


def _log(event_name, keys, **fields):
    record = {"event": event_name, "files": keys[:10], "fileCount": len(keys)}
    record.update(fields)
    print(json.dumps(record, ensure_ascii=False))
