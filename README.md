# shopfast-lab

Sample repository for the **ShopFast cell platform lab** (see `../00-LAB-SPEC.md`).
Push the contents of this folder to a new GitHub repo named `shopfast-lab` under your own account.

## Architecture

### Runtime: one request, end to end

```mermaid
flowchart LR
    user(["Customer / curl<br/>?customer_id=123"])

    subgraph ORG["AWS Organization (management account: Organizations, Identity Center, Budget, SCP)"]
        direction LR

        subgraph ROUTER["shopfast-lab-router"]
            CF["CloudFront distribution<br/>CachingDisabled"]
            FN["CloudFront Function<br/>cell-router (viewer-request)"]
            KVS[("KeyValueStore cell-map<br/>customer#35;123 = prd-cell-2<br/>cell#35;prd-cell-2 = active")]
            CF --- FN
            FN -. "get()" .-> KVS
        end

        subgraph SHARED["shopfast-lab-shared"]
            ECR[("ECR shopfast-lab/orders-api<br/>tag = git sha7")]
            CIROLE["IAM role shopfast-lab-github-ci<br/>(GitHub OIDC)"]
            SINK["CloudWatch OAM sink<br/>dashboard shopfast-lab-cells<br/>alarms"]
            SNS["SNS shopfast-lab-alerts"]
            SINK --> SNS
        end

        subgraph DEV["shopfast-lab-dev-cell-1 (10.10.0.0/16)"]
            ALB0["ALB"] --> EKS0["EKS Auto Mode dev-cell-1<br/>orders-api + Argo CD"] --> DB0[("RDS orders-db-dev-cell-1")]
        end
        subgraph P1["shopfast-lab-prd-cell-1 CANARY (10.21.0.0/16)"]
            ALB1["ALB"] --> EKS1["EKS Auto Mode prd-cell-1<br/>orders-api + Argo CD"] --> DB1[("RDS orders-db-prd-cell-1")]
        end
        subgraph P2["shopfast-lab-prd-cell-2 (10.22.0.0/16)"]
            ALB2["ALB"] --> EKS2["EKS Auto Mode prd-cell-2<br/>orders-api + Argo CD"] --> DB2[("RDS orders-db-prd-cell-2")]
        end
    end

    GH["GitHub repo shopfast-lab<br/>Actions: build.yml / promote.yml"]

    user -->|HTTPS| CF
    CF -->|"origin dev-cell-1<br/>+ X-Origin-Verify"| ALB0
    CF -->|"origin prd-cell-1<br/>+ X-Origin-Verify"| ALB1
    CF -->|"origin prd-cell-2<br/>+ X-Origin-Verify"| ALB2

    GH -->|"OIDC AssumeRoleWithWebIdentity"| CIROLE
    CIROLE -->|"push once"| ECR
    EKS0 & EKS1 & EKS2 -->|"pull (aws:PrincipalOrgID)"| ECR
    EKS0 & EKS1 & EKS2 -.->|"Argo CD pulls overlays (pull model)"| GH
    EKS0 & EKS1 & EKS2 -.->|"OAM link: metrics, logs, traces"| SINK
```

**The cell idea in one paragraph.** Each *cell* is a complete, independent copy of the stack (VPC → EKS → RDS) in **its own AWS account**,
serving a fixed subset of customers. A bad deploy, a noisy customer, a runaway IAM change or a quota exhaustion is contained to one cell —
that is the **blast radius**. A thin **router** (CloudFront + a KeyValueStore lookup) is the only thing that knows which customer lives where.
CI **builds once** into a shared ECR and **promotes the same image** cell by cell (canary `prd-cell-1` first), and each cell **pulls** its desired
state from Git with its own Argo CD, so no account ever needs inbound access to another.

### Delivery: build once, promote canary-first

```mermaid
flowchart LR
    PR["PR to main"] -->|"build.yml: test + build + Trivy (no push)"| M["merge"]
    M -->|"build once, push orders-api:&lt;sha7&gt;"| ECR[("ECR (shared)")]
    M -->|"bot commit deploy/overlays/dev-cell-1"| DEV["dev-cell-1<br/>(Argo CD syncs)"]
    DEV --> P["promote.yml (tag)<br/>approval: environment production"]
    P -->|"commit overlay prd-cell-1"| C1["prd-cell-1 CANARY<br/>wait for new version + 5 min bake<br/>/health · /whoami · /orders"]
    C1 -->|"commit overlay prd-cell-2"| C2["prd-cell-2"]
    C1 -. "rollback = git revert of the overlay commit" .-> C1
```

Infrastructure follows the same rule: apply `terraform/03-cells/live/dev-cell-1` → `prd-cell-1` → `prd-cell-2`, one cell (one state file) at a time.

### Terraform: roots, accounts and how they read each other

```mermaid
flowchart LR
    user(["Customer / curl<br/>?customer_id=123"])
    you(["You: management-account credentials<br/>terraform apply per root"])

    subgraph STATE["management account"]
        S3[("S3 shopfast-lab-tfstate-&lt;id&gt;<br/>one state file per root<br/>use_lockfile=true")]
        ORGR["01-organization<br/>Org, OUs, 5 accounts,<br/>SCP region-guard, Budget, Identity Center"]
    end

    subgraph ROUTER["shopfast-lab-router  (04-router)"]
        CF["CloudFront<br/>CachingDisabled + ORP"]
        FN["Function cell-router<br/>router/cell-router.js<br/>(cell-router-directory.js with optional 8.2)"]
        KVS[("KVS cell-map (edge copy)<br/>seed: router/cell-map.json")]
        DDB[("DynamoDB shopfast-lab-cell-directory<br/>source of truth (optional 8.2)")]
        CF --- FN -. get .-> KVS
        DDB -. "scripts/directory-sync.sh" .-> KVS
    end

    subgraph SHARED["shopfast-lab-shared  (02-shared)"]
        ECR[("ECR shopfast-lab/orders-api")]
        CI["role shopfast-lab-github-ci (OIDC)"]
        SINK["OAM sink + dashboard + alarms"] --> SNS["SNS shopfast-lab-alerts"]
        SEC["random_password<br/>X-Origin-Verify"]
    end

    subgraph CELLS["3 cell accounts  (03-cells/live/&lt;cell&gt; → modules/cell)"]
        direction TB
        C0["dev-cell-1 10.10.0.0/16<br/>VPC · EKS Auto Mode · RDS · Argo CD"]
        C1["prd-cell-1 10.21.0.0/16 (canary)"]
        C2["prd-cell-2 10.22.0.0/16"]
    end

    GH["GitHub shopfast-lab<br/>build.yml · promote.yml<br/>(+ terraform-cells.yml, optional 9b)"]

    you -->|"assume OrganizationAccountAccessRole"| SHARED & ROUTER & CELLS
    you --> ORGR
    ORGR -. "remote_state: account_ids, org_id" .-> SHARED & ROUTER & CELLS
    SHARED -. "remote_state: sink ARN, origin secret" .-> CELLS & ROUTER
    CELLS -. "remote_state: ALB DNS / ARN suffix" .-> ROUTER & SINK

    user -->|HTTPS| CF -->|"origin = cell name<br/>+ X-Origin-Verify"| C0 & C1 & C2
    GH -->|OIDC| CI -->|push once| ECR
    C0 & C1 & C2 -->|"pull (aws:PrincipalOrgID)"| ECR
    C0 & C1 & C2 -.->|"Argo CD pulls deploy/overlays/&lt;cell&gt;"| GH
    C0 & C1 & C2 -.->|"OAM link"| SINK
```

| Root (`terraform/…`) | Target account | State key |
|---|---|---|
| `00-bootstrap` | management (your credentials) | local `terraform.tfstate` |
| `01-organization` | management | `01-organization.tfstate` |
| `02-shared` | `shopfast-lab-shared` via `OrganizationAccountAccessRole` | `02-shared.tfstate` |
| `04-router` | `shopfast-lab-router` (KVS + function first, CloudFront after the cells have ALBs) | `04-router.tfstate` |
| `03-cells/live/<cell>` → `modules/cell` | each cell account | `cells/<cell>.tfstate` |

Optional, when you need them: chapter **8.2** cell directory (`enable_cell_directory = true` in `04-router`, adds DynamoDB + directory-aware function; needs the lab's newer `04-router` with `directory.tf`) and chapter **9b** `terraform-cells.yml` (canary-first Terraform pipeline for the cell roots).

Apply order: `00 → 01 → 02 → 04 (create_distribution=false) → 03 dev-cell-1 → prd-cell-1 → prd-cell-2 → (re-apply cells once ALBs exist) → 04 (create_distribution=true)`.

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
| `tools/tfdoc/` | `tfdoc` helper: lists a Terraform resource's arguments from the provider schema (Mac/Linux + Windows), see its README |

## Placeholders to replace before the first push

| Placeholder | Where | Replace with |
|---|---|---|
| `REPLACE_SHARED_ACCOUNT_ID` | `deploy/overlays/*/kustomization.yaml` (`images.newName`) | 12-digit account id of `shopfast-lab-shared` |
| `REPLACE_TAG` | `deploy/overlays/*/kustomization.yaml` (`images.newTag`) | Leave as is — CI writes the real tag (7-char git SHA). Until then the pods show `ImagePullBackOff`, which is expected. (Also used as the dummy `APP_VERSION` in `deploy/base/deployment.yaml`; it is overwritten automatically — don't edit it.) |
| `REPLACE_DB_HOST` | each overlay | That cell's RDS endpoint address, e.g. `orders-db-prd-cell-2.xxxx.us-east-1.rds.amazonaws.com` (no port) |
| `REPLACE_DB_SECRET_ARN` | each overlay | ARN of that cell's RDS-managed master user secret (`arn:aws:secretsmanager:us-east-1:<cell-account>:secret:rds!db-...`) |
| `Ragul-Dhandapani` | `argocd/application-*.yaml` | Your GitHub user/org name |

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
