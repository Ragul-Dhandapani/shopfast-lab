"""Unit tests that run without a database or AWS credentials.

TestClient is used *without* a `with` block, so the startup hook (table creation) is not run.
"""
from fastapi.testclient import TestClient

import main

client = TestClient(main.app)


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_whoami(monkeypatch):
    monkeypatch.setattr(main, "CELL_NAME", "test-cell")
    monkeypatch.setattr(main, "APP_VERSION", "abc1234")
    monkeypatch.setenv("HOSTNAME", "pod-1")
    r = client.get("/whoami")
    assert r.status_code == 200
    assert r.json() == {"cell": "test-cell", "region": main.AWS_REGION, "version": "abc1234", "pod": "pod-1"}


def test_origin_verify_blocks_without_header(monkeypatch):
    monkeypatch.setenv("ORIGIN_VERIFY", "s3cret")
    assert client.get("/whoami").status_code == 403
    assert client.get("/whoami", headers={"X-Origin-Verify": "wrong"}).status_code == 403
    assert client.get("/whoami", headers={"X-Origin-Verify": "s3cret"}).status_code == 200
    # /health is always allowed so ALB health checks work
    assert client.get("/health").status_code == 200


def test_fail_rate_one_always_fails(monkeypatch):
    monkeypatch.setenv("FAIL_RATE", "1.0")
    # Fails before touching the database
    assert client.get("/orders", params={"customer_id": 123}).status_code == 500
