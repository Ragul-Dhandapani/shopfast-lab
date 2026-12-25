# ---------------------------------------------------------------------------
# THE ONLY FILE THAT DIFFERS BETWEEN CELLS (plus the state key in backend.tf).
# New cell = copy this folder, change these three values + the backend key,
# add the account in 01-organization, add the cell to 04-router.
# ---------------------------------------------------------------------------
locals {
  cell     = "dev-cell-1"
  env      = "dev"
  vpc_cidr = "10.10.0.0/16"
}
