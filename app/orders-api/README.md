# orders-api

Small FastAPI service (Python 3.12, port 8080) deployed identically to every ShopFast cell.

| Endpoint | Description |
|---|---|
| `GET /health` | `{"status":"ok"}` — never needs the DB or the origin header |
| `GET /whoami` | `{"cell","region","version","pod"}` from `CELL_NAME`, `AWS_REGION`, `APP_VERSION`, `HOSTNAME` |
| `GET /orders?customer_id=123` | Orders of that customer stored in this cell's Postgres |
| `POST /orders` | Body `{"customer_id":123,"item":"book","amount":12.5}` → returns the stored order (201) |

## Environment variables

| Variable | Default | Purpose |
|---|---|---|
| `CELL_NAME` | `local` | Cell this pod belongs to |
| `AWS_REGION` | `us-east-1` | Reported by `/whoami`; region for AWS SDK calls |
| `APP_VERSION` | `dev` | Image tag (git short SHA) |
| `DB_HOST` / `DB_PORT` / `DB_NAME` | `localhost` / `5432` / `orders` | Postgres location |
| `DB_SECRET_ARN` | — | Secrets Manager secret (RDS-managed master secret, JSON with `username`/`password`). Read via EKS Pod Identity. |
| `DB_USER` / `DB_PASSWORD` | `postgres` / `postgres` | Used **only** when `DB_SECRET_ARN` is unset (local) |
| `DB_SSLMODE` | `require` | RDS PostgreSQL 16 enforces TLS; set `disable` locally |
| `ORIGIN_VERIFY` | — | If set, requests (except `/health`) need header `X-Origin-Verify: <value>` else 403 |
| `FAIL_RATE` | `0` | 0.0–1.0 fraction of `/orders` calls that return 500 (rollback drill) |
| `EVENTS_ENABLED` | `false` | `true` publishes `OrderPlaced` (source `shopfast.orders`) to the cell's default EventBridge bus (optional chapter O1; pod role needs `events:PutEvents`) |

The `orders` table is created on startup if missing (and lazily on first `/orders` call if the DB was not reachable at startup).

## Run locally (Docker Compose + Postgres)

```bash
cd app/orders-api
docker compose up --build -d
curl localhost:8080/health
curl localhost:8080/whoami
curl -X POST localhost:8080/orders -H 'content-type: application/json' \
     -d '{"customer_id":123,"item":"book","amount":12.5}'
curl "localhost:8080/orders?customer_id=123"
docker compose down -v
```

## Unit tests (no DB or AWS needed)

```bash
cd app/orders-api
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt
ruff check . && pytest -q
```

<!-- ch9 build-flow test 2026-12-21 -->

