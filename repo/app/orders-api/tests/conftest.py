"""Shared test setup: make every test independent of the developer's shell environment."""
import pytest


@pytest.fixture(autouse=True)
def _no_origin_verify(monkeypatch):
    # The app returns 403 for every route except /health when ORIGIN_VERIFY is set
    # (e.g. exported while doing chapter 3.2), so unset it unless a test sets it itself.
    monkeypatch.delenv("ORIGIN_VERIFY", raising=False)
