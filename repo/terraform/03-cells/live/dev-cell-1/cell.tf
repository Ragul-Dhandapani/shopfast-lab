# 📂 Folder step 5a of 6: 03-cells/live/dev-cell-1 = dev-cell-1 account (apply first) · read files: backend.tf -> providers.tf -> variables.tf -> cell.tf -> main.tf -> outputs.tf · this is file 4/6
# ---------------------------------------------------------------------------
# THE ONLY FILE THAT DIFFERS BETWEEN CELLS (plus the state key in backend.tf).
# New cell = copy this folder, change these three values + the backend key,
# add the account in 01-organization, add the cell to 04-router.
# ---------------------------------------------------------------------------
# ▶ 3/5 no deps -> ★ locals(cell, env +1 more) -> next 4: locals(account_id, role_arn +1 more) (providers.tf)  | feeds: locals(account_id, role_arn +1 more), module.cell, provider.aws  | output: fill_overlay_command
#   ↳ THE only cell-specific values: name, env (dev/prd) and VPC CIDR; everything else comes from the module
locals {
  cell     = "dev-cell-1"
  env      = "dev"
  vpc_cidr = "10.10.0.0/16"
}
