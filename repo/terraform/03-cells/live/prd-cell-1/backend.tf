# 📂 Folder step 5b of 6: 03-cells/live/prd-cell-1 = prd-cell-1 account (canary, apply second) · read files: backend.tf -> providers.tf -> variables.tf -> cell.tf -> main.tf -> outputs.tf · this is file 1/6
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins Terraform/provider versions, or (backend.tf) sets this cell's own state key cells/<cell>.tfstate
terraform {
  # One state file per cell: a bad plan/apply/lock can only ever touch this
  # cell (blast radius = 1 cell), and cells can be applied canary-first.
  # bucket/region/use_lockfile come from backend.hcl (terraform init
  # -backend-config=../../../backend.hcl). Keep key == "cells/<cell>.tfstate":
  # 02-shared and 04-router read it by that name.
  backend "s3" {
    key = "cells/prd-cell-1.tfstate"
  }
}
