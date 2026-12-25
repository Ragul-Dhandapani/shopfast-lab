# AFT sample content (optional chapter 1b of 02-TERRAFORM-SETUP.md)

AWS Control Tower **Account Factory for Terraform (AFT)**: accounts are requested by a pull request,
AFT's pipelines in the AFT management account create them through Control Tower and then run
Terraform *inside* each new account. The lab vends exactly **one** throw-away account,
`shopfast-lab-sbx-1` (OU `Sandbox`). The 5 primary lab accounts stay in `../terraform/01-organization`.

```
aft/
├── aft-deploy/                                 YOU run this (terraform apply, mgmt creds) -> installs AFT
├── aft-account-request/terraform/sbx-1.tf      -> GitHub repo aft-account-request          (WHICH accounts)
├── aft-global-customizations/terraform/        -> GitHub repo aft-global-customizations    (baseline for ALL)
├── aft-account-customizations/sandbox/         -> GitHub repo aft-account-customizations   (extras per account type)
└── aft-account-provisioning-customizations/    -> GitHub repo aft-account-provisioning-customizations (Step Functions hook)
```

| Repo | One line | GCP lab equivalent |
|---|---|---|
| `aft-account-request` | one Terraform module block per account (email, name, OU, tags, customization name) | `vending/requests/*.yaml` |
| `aft-global-customizations` | Terraform applied to every vended account (budget, EBS encryption) | project-factory base + folder org policies |
| `aft-account-customizations` | folder per account type; an account opts in with `account_customizations_name` | per-YAML extras |
| `aft-account-provisioning-customizations` | Step Functions state machine run before the customizations | post-apply pipeline step |

## Only the lab-specific files are here

AFT expects each repo to follow the layout of the official templates, including `.jinja` files that AFT
renders into `backend.tf` / `providers.tf` at run time and the `api_helpers/` scripts. They are **not**
copied here; take them from the official AFT repository (same version as `aft-deploy`, 1.25.0):
https://github.com/aws-ia/terraform-aws-control_tower_account_factory/tree/1.25.0/sources/aft-customizations-repos

- `aft-account-request` additionally needs `terraform/modules/aft-account-request/` (the request module,
  it writes the request into DynamoDB table `aft-request`).
- `aft-account-customizations`: the folder `sandbox/` is a copy of `ACCOUNT_TEMPLATE/` plus our `main.tf`.
  The folder name must equal `account_customizations_name` in the request.
- Do **not** write `provider` or `backend` blocks in the customization repos: AFT generates them and
  points the provider at `AWSAFTExecution` in the vended account.

## Push the 4 repos (after `aft-deploy` is applied and the GitHub connection is Available)

Create 4 **private, empty** GitHub repos first (names exactly as below, owner = `github_owner` in
`aft-deploy/terraform.tfvars`). Then:

```bash
OWNER=REPLACE_GITHUB_USER
LAB=~/shopfast-lab/aft
WORK=$(mktemp -d)
git clone --depth 1 --branch 1.25.0 https://github.com/aws-ia/terraform-aws-control_tower_account_factory.git $WORK/upstream
UP=$WORK/upstream/sources/aft-customizations-repos

for R in aft-account-provisioning-customizations aft-global-customizations aft-account-customizations aft-account-request; do
  mkdir -p $WORK/$R && cp -R $UP/$R/. $WORK/$R/          # official layout + .jinja + modules
done
cp -R $UP/aft-account-customizations/ACCOUNT_TEMPLATE/. $WORK/aft-account-customizations/sandbox/
cp -R $LAB/aft-global-customizations/terraform/.           $WORK/aft-global-customizations/terraform/
cp -R $LAB/aft-account-customizations/sandbox/terraform/.  $WORK/aft-account-customizations/sandbox/terraform/
# the account request (sbx-1.tf) is added later by a pull request (guide step 1b.5)

# order matters: provisioning customizations first (its pipeline creates the state machine AFT calls)
for R in aft-account-provisioning-customizations aft-global-customizations aft-account-customizations aft-account-request; do
  (cd $WORK/$R && git init -q -b main && git add . && git commit -qm "AFT ${R} from upstream 1.25.0 + lab files" \
     && git remote add origin https://github.com/$OWNER/$R.git && git push -u origin main)
done
```

Step-by-step with checks: `02-TERRAFORM-SETUP.md` → chapter **1b**.
