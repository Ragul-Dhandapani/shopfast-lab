"""orders-api: tiny FastAPI service used by the ShopFast cell platform lab.

Every cell runs the same image; only environment variables differ:
  CELL_NAME, AWS_REGION, APP_VERSION   -> reported by /whoami
  DB_HOST, DB_NAME, DB_PORT, DB_SSLMODE -> Postgres connection
  DB_SECRET_ARN                        -> Secrets Manager secret with {"username","password"}
                                          (RDS managed master secret). If unset, DB_USER/DB_PASSWORD are used
                                          (local docker compose only).
  ORIGIN_VERIFY                        -> if set, every request except /health must carry
                                          header X-Origin-Verify with this exact value (403 otherwise)
  FAIL_RATE                            -> 0.0-1.0 fraction of /orders requests answered with HTTP 500
  EVENTS_ENABLED                       -> "true" publishes OrderPlaced to the default EventBridge bus (chapter O1)
"""

import hmac
import json
import logging
import os
import random
import socket
from contextlib import asynccontextmanager
from decimal import Decimal

import psycopg
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from psycopg.rows import dict_row
from pydantic import BaseModel, Field

log = logging.getLogger("orders-api")
logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")

CELL_NAME = os.getenv("CELL_NAME", "local")
AWS_REGION = os.getenv("AWS_REGION", "us-east-1")
APP_VERSION = os.getenv("APP_VERSION", "dev")

_creds_cache: dict | None = None


def _fail_rate() -> float:
    # Read on every request so a config change + pod restart is all that's needed.
    try:
        return min(max(float(os.getenv("FAIL_RATE", "0")), 0.0), 1.0)
    except ValueError:
        return 0.0


def _db_credentials(refresh: bool = False) -> dict:
    """Return {"username","password"}; cached, re-fetched after an auth failure (secret rotation)."""
    global _creds_cache
    if _creds_cache and not refresh:
        return _creds_cache
    secret_arn = os.getenv("DB_SECRET_ARN")
    if secret_arn:
        import boto3  # imported lazily so tests/local runs don't need AWS config

        sm = boto3.client("secretsmanager", region_name=AWS_REGION)
        secret = json.loads(sm.get_secret_value(SecretId=secret_arn)["SecretString"])
        _creds_cache = {"username": secret["username"], "password": secret["password"]}
    else:
        _creds_cache = {
            "username": os.getenv("DB_USER", "postgres"),
            "password": os.getenv("DB_PASSWORD", "postgres"),
        }
    return _creds_cache


def _connect(refresh: bool = False) -> psycopg.Connection:
    creds = _db_credentials(refresh)
    return psycopg.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "orders"),
        user=creds["username"],
        password=creds["password"],
        sslmode=os.getenv("DB_SSLMODE", "require"),  # RDS PostgreSQL 16 enforces TLS by default
        connect_timeout=5,
        row_factory=dict_row,
    )


def get_conn() -> psycopg.Connection:
    """One short-lived connection per request (fine for a lab). Retries once with fresh credentials."""
    try:
        return _connect()
    except psycopg.OperationalError as exc:
        if "password authentication failed" in str(exc):
            return _connect(refresh=True)
        raise


def ensure_table() -> None:
    with get_conn() as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS orders (
                id          serial PRIMARY KEY,
                customer_id int,
                item        text,
                amount      numeric,
                cell        text,
                created_at  timestamptz DEFAULT now()
            )
            """
        )


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Don't crash if the DB is unreachable: /health and /whoami must still work,
    # and the table is (re)checked lazily on the first /orders call.
    try:
        ensure_table()
        app.state.table_ready = True
        log.info("orders table ready")
    except Exception as exc:  # noqa: BLE001
        app.state.table_ready = False
        log.warning("could not create orders table at startup: %s", exc)
    yield


app = FastAPI(title="orders-api", lifespan=lifespan)
app.state.table_ready = False


@app.middleware("http")
async def origin_verify(request: Request, call_next):
    """Lab-grade origin protection: only CloudFront knows the X-Origin-Verify secret.
    Production alternative: CloudFront VPC origins + internal ALB (no public ALB at all)."""
    expected = os.getenv("ORIGIN_VERIFY")
    if expected and request.url.path != "/health":
        got = request.headers.get("x-origin-verify", "")
        if not hmac.compare_digest(got.encode(), expected.encode()):
            return JSONResponse(status_code=403, content={"error": "forbidden"})
    return await call_next(request)


def _maybe_fail() -> None:
    if random.random() < _fail_rate():
        raise HTTPException(status_code=500, detail="injected failure (FAIL_RATE)")


def _ensure_table_lazy() -> None:
    if not app.state.table_ready:
        ensure_table()
        app.state.table_ready = True


def _jsonable(row: dict) -> dict:
    out = dict(row)
    if isinstance(out.get("amount"), Decimal):
        out["amount"] = float(out["amount"])
    if out.get("created_at") is not None:
        out["created_at"] = out["created_at"].isoformat()
    return out


def _publish_order_placed(order: dict) -> None:
    """Optional chapter O1: send OrderPlaced to this cell's default EventBridge bus."""
    if os.getenv("EVENTS_ENABLED", "false").lower() != "true":
        return
    try:
        import boto3

        boto3.client("events", region_name=AWS_REGION).put_events(
            Entries=[
                {
                    "Source": "shopfast.orders",
                    "DetailType": "OrderPlaced",
                    "Detail": json.dumps(order),
                    "EventBusName": "default",
                }
            ]
        )
    except Exception as exc:  # noqa: BLE001 - never fail the order because of the event
        log.warning("OrderPlaced publish failed: %s", exc)


class OrderIn(BaseModel):
    customer_id: int
    item: str = Field(min_length=1, max_length=200)
    amount: float = Field(ge=0)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/whoami")
def whoami():
    return {
        "cell": CELL_NAME,
        "region": AWS_REGION,
        "version": APP_VERSION,
        "pod": os.getenv("HOSTNAME", socket.gethostname()),
    }


@app.get("/orders")
def list_orders(customer_id: int):
    _maybe_fail()
    _ensure_table_lazy()
    with get_conn() as conn:
        rows = conn.execute(
            "SELECT id, customer_id, item, amount, cell, created_at FROM orders "
            "WHERE customer_id = %s ORDER BY id DESC LIMIT 100",
            (customer_id,),
        ).fetchall()
    return {"cell": CELL_NAME, "customer_id": customer_id, "orders": [_jsonable(r) for r in rows]}


@app.post("/orders", status_code=201)
def create_order(order: OrderIn):
    _maybe_fail()
    _ensure_table_lazy()
    with get_conn() as conn:
        row = conn.execute(
            "INSERT INTO orders (customer_id, item, amount, cell) VALUES (%s, %s, %s, %s) "
            "RETURNING id, customer_id, item, amount, cell, created_at",
            (order.customer_id, order.item, order.amount, CELL_NAME),
        ).fetchone()
    result = _jsonable(row)
    _publish_order_placed(result)
    return result
