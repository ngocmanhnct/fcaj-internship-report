"""
Kiểm thử đơn vị cho kb_sync_function.py (Lambda tự Sync, mục 5.9), không cần tài khoản AWS.

Cách chạy:
    python -m unittest -v test_kb_sync_function.py
"""

import os
import unittest
from datetime import datetime, timedelta, timezone
from unittest import mock

os.environ.setdefault("AWS_DEFAULT_REGION", "ap-southeast-2")
os.environ.setdefault("AWS_ACCESS_KEY_ID", "testing")
os.environ.setdefault("AWS_SECRET_ACCESS_KEY", "testing")
os.environ["KB_ID"] = "TESTKB1234"
os.environ["DATA_SOURCE_ID"] = "TESTDS1234"

from botocore.stub import Stubber  # noqa: E402

import kb_sync_function as fn  # noqa: E402

CHANGED_AT = datetime(2026, 11, 30, 3, 10, tzinfo=timezone.utc)
LIST_PARAMS = {
    "knowledgeBaseId": "TESTKB1234",
    "dataSourceId": "TESTDS1234",
    "sortBy": {"attribute": "STARTED_AT", "order": "DESCENDING"},
    "maxResults": 5,
}


def s3_event(key="quy-che-luong-thuong.md"):
    return {"Records": [{
        "eventTime": "2026-11-30T03:10:00.000Z",
        "s3": {"bucket": {"name": "rag-docs-demo"}, "object": {"key": key}},
    }]}


def job(job_id, status, started_at):
    return {
        "knowledgeBaseId": "TESTKB1234", "dataSourceId": "TESTDS1234", "ingestionJobId": job_id,
        "status": status, "startedAt": started_at, "updatedAt": started_at,
    }


class KbSyncTests(unittest.TestCase):
    def setUp(self):
        self.stubber = Stubber(fn._agent)
        self.stubber.activate()

    def tearDown(self):
        self.stubber.deactivate()

    def test_khong_co_sync_nao_dang_chay_thi_bat_dau_sync(self):
        old = job("JOB0000001", "COMPLETE", CHANGED_AT - timedelta(hours=1))
        self.stubber.add_response("list_ingestion_jobs", {"ingestionJobSummaries": [old]}, LIST_PARAMS)
        self.stubber.add_response(
            "start_ingestion_job",
            {"ingestionJob": job("JOB0000002", "STARTING", CHANGED_AT)},
            {"knowledgeBaseId": "TESTKB1234", "dataSourceId": "TESTDS1234", "description": "Tự Sync khi tài liệu thay đổi"},
        )
        self.assertEqual(fn.lambda_handler(s3_event(), None), {"status": "started", "jobId": "JOB0000002"})
        self.stubber.assert_no_pending_responses()

    def test_da_co_sync_moi_hon_thi_bo_qua(self):
        newer = job("JOB0000003", "IN_PROGRESS", CHANGED_AT + timedelta(seconds=5))
        self.stubber.add_response("list_ingestion_jobs", {"ingestionJobSummaries": [newer]}, LIST_PARAMS)
        self.assertEqual(fn.lambda_handler(s3_event(), None), {"status": "covered"})

    @mock.patch.object(fn.time, "sleep")
    def test_sync_cu_dang_chay_thi_cho_roi_moi_bat_dau(self, sleep):
        running = job("JOB0000004", "IN_PROGRESS", CHANGED_AT - timedelta(seconds=30))
        finished = dict(running, status="COMPLETE")
        self.stubber.add_response("list_ingestion_jobs", {"ingestionJobSummaries": [running]}, LIST_PARAMS)
        self.stubber.add_response("list_ingestion_jobs", {"ingestionJobSummaries": [finished]}, LIST_PARAMS)
        self.stubber.add_response("start_ingestion_job", {"ingestionJob": job("JOB0000005", "STARTING", CHANGED_AT)}, None)
        self.assertEqual(fn.lambda_handler(s3_event(), None)["status"], "started")
        sleep.assert_called_once_with(fn.WAIT_SECONDS)


if __name__ == "__main__":
    unittest.main()
