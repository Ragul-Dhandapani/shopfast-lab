terraform {
  # One state file per cell: a bad plan/apply/lock can only ever touch this
  # cell (blast radius = 1 cell), and cells can be applied canary-first.
  # bucket/region/use_lockfile come from backend.hcl (terraform init
  # -backend-config=../../../backend.hcl). Keep key == "cells/<cell>.tfstate":
  # 02-shared and 04-router read it by that name.
  backend "s3" {
    key = "cells/dev-cell-1.tfstate"
  }
}
