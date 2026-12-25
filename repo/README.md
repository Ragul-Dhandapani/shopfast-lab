# shopfast-lab

Sample repository for the **ShopFast cell platform lab** (see `../00-LAB-SPEC.md`).
Push the contents of this folder to a new GitHub repo named `shopfast-lab` under your own account.

## What is where

| Path | What it is |
|---|---|
| `app/orders-api/` | FastAPI service (`main.py`), pinned `requirements.txt` (+ `requirements-dev.txt` for tests), `Dockerfile` (python:3.12-slim, non-root, port 8080), unit tests (`tests/`, no DB needed), `docker-compose.yml` for local runs with Postgres |
| `deploy/base/` | Kustomize base: namespace `orders`, service account `orders-api`, Deployment (2 replicas, probes on `/health`), Service, Ingress, and the EKS Auto Mode `IngressClass` + `IngressClassParams` (`alb`, internet-facing) |
| `deploy/overlays/<cell>/` | One overlay per cell (`dev-cell-1`, `prd-cell-1`, `prd-cell-2`): image + tag, `CELL_NAME`, `DB_HOST`, `DB_SECRET_ARN`, `FAIL_RATE`, `EVENTS_ENABLED`. `APP_VERSION` is copied from the image tag automatically |
| `argocd/application-<cell>.yaml` | Argo CD `Application` — apply each file **only in its own cell's cluster** (pull model) |
| `router/cell-router.js` | CloudFront Function (cloudfront-js-2.0, viewer-request): customer → cell lookup in KeyValueStore, origin selection, 404 / 503 |
| `router/cell-map.json` | Initial KeyValueStore data (`cell-map`) in the CloudFront KVS import format |
| `.github/workflows/build.yml` | PR: lint, test, build, Trivy. `main`: build multi-arch once, push to shared ECR, bump `dev-cell-1` tag |
| `.github/workflows/promote.yml` | Manual: tag → `prd-cell-1` (canary) → wait + 5 min bake via CloudFront → `prd-cell-2` |
| `terraform/` | Only used by the Terraform guide |

## Placeholders to replace before the first push

| Placeholder | Where | Replace with |
|---|---|---|
| `REPLACE_SHARED_ACCOUNT_ID` | `deploy/overlays/*/kustomization.yaml` (`images.newName`) | 12-digit account id of `shopfast-lab-shared` |
| `REPLACE_TAG` | `deploy/overlays/*/kustomization.yaml` (`images.newTag`) | Leave as is — CI writes the real tag (7-char git SHA). Until then the pods show `ImagePullBackOff`, which is expected. (Also used as the dummy `APP_VERSION` in `deploy/base/deployment.yaml`; it is overwritten automatically — don't edit it.) |
| `REPLACE_DB_HOST` | each overlay | That cell's RDS endpoint address, e.g. `orders-db-prd-cell-2.xxxx.us-east-1.rds.amazonaws.com` (no port) |
| `REPLACE_DB_SECRET_ARN` | each overlay | ARN of that cell's RDS-managed master user secret (`arn:aws:secretsmanager:us-east-1:<cell-account>:secret:rds!db-...`) |
| `REPLACE_GITHUB_USER` | `argocd/application-*.yaml` | Your GitHub user/org name |

GitHub repository **variables** (Settings → Secrets and variables → Actions → Variables), not files:

| Variable | Value |
|---|---|
| `SHARED_ACCOUNT_ID` | account id of `shopfast-lab-shared` |
| `CLOUDFRONT_DOMAIN` | e.g. `d1234abcd.cloudfront.net` (no `https://`) |

Also create the GitHub **Environment** `production` with yourself as required reviewer.

## Created by hand in every cell (never committed)

The ALB origin secret — the same value CloudFront sends as the `X-Origin-Verify` custom header:

```bash
kubectl create namespace orders --dry-run=client -o yaml | kubectl apply -f -
kubectl -n orders create secret generic orders-api-origin-verify \
  --from-literal=ORIGIN_VERIFY='<same-random-string-as-cloudfront-header>'
```

Pods stay in `CreateContainerConfigError` until this secret exists, then start automatically.

## Quick local check

```bash
cd app/orders-api && docker compose up --build -d && curl localhost:8080/whoami
```
