# shopfast-lab Terraform

Builds the lab described in `../../00-LAB-SPEC.md`. Step-by-step walkthrough:
`../../02-TERRAFORM-SETUP.md`.

```
terraform/
├── 00-bootstrap/          mgmt account   S3 state bucket (S3-native lock, no DynamoDB), local state
├── 01-organization/       mgmt account   Organization, OUs, 5 accounts, SCP region guard, Budget, (Identity Center)
├── 02-shared/             shared         ECR + org pull policy, GitHub OIDC + CI role, SNS, OAM sink, dashboard/alarms, (central bus)
├── modules/cell/          (module)       VPC, EKS Auto Mode, RDS, Pod Identity, OAM link, CW add-on, Argo CD + Application
├── 03-cells/live/
│   ├── dev-cell-1/        dev-cell-1     state key cells/dev-cell-1.tfstate
│   ├── prd-cell-1/        prd-cell-1     state key cells/prd-cell-1.tfstate  (canary)
│   └── prd-cell-2/        prd-cell-2     state key cells/prd-cell-2.tfstate
├── 04-router/             router         CloudFront + KVS cell-map + function cell-router (code: ../router/cell-router.js)
└── 05-optional/
    ├── o1-events/         3 cell accts   default bus -> shopfast-lab-central
    └── o2-dr-replica/     prd-cell-2     us-west-2 DR VPC + replica (dr_mode=replica) or backup replication
```

## Conventions

- Terraform `>= 1.10`, AWS provider `~> 6.60` (6.72.0 locked), kubernetes `~> 3.0`, helm `~> 3.0`.
- Community modules pinned: `terraform-aws-modules/vpc/aws 6.7.3`, `terraform-aws-modules/eks/aws 21.29.0`.
- You run everything with **management-account** admin credentials. Every root except
  00/01 assumes `arn:aws:iam::<account>:role/OrganizationAccountAccessRole` in its target account.
- One state per root, all in one bucket. Backend settings are shared via `backend.hcl`:

  ```bash
  terraform -chdir=00-bootstrap output -raw backend_hcl > backend.hcl
  export TF_VAR_state_bucket=$(terraform -chdir=00-bootstrap output -raw state_bucket)
  terraform -chdir=<root> init -backend-config=$PWD/backend.hcl
  ```
- Roots talk to each other only through `terraform_remote_state` outputs
  (`01-organization` account ids -> everyone; `02-shared` sink/secret -> cells, router;
  cell ALB -> `04-router` and `02-shared` dashboard).

## Why one root per cell?

Each cell is its own state file and its own `terraform apply`. A broken plan, a stuck lock or a
bad module change can only ever hit one cell, and you can roll a module change out the same way
you roll out the app: `dev-cell-1` -> `prd-cell-1` (canary) -> `prd-cell-2`. A single root with
`for_each` over cells would make every apply touch all cells at once - exactly the shared blast
radius the cell architecture is trying to remove.

**Add a cell** = add the account in `01-organization`, `cp -r 03-cells/live/prd-cell-2 03-cells/live/prd-cell-3`,
edit `cell.tf` (name, env, CIDR) and the key in `backend.tf`, add it to `04-router` `cells`
and to `router/cell-map.json`.

## Apply order

`00 -> 01 -> 02 -> 04 (KVS+function only) -> 03 dev-cell-1 -> prd-cell-1 -> prd-cell-2 -> (re-apply cells once ALBs exist) -> 04 (distribution) -> 02 (observed_cells)`.
Destroy in reverse; see the guide's Teardown chapter (delete Argo CD Applications first so the ALBs go away).
