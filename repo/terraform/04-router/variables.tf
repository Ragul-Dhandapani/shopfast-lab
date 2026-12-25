# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 2/7
# Chapter 3: false -> only KVS + function (cells don't exist yet).
# Chapter 8: true  -> distribution with one origin per cell in var.cells.
# ▶ input var.create_distribution (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.cell, cloudfront_distribution.router
variable "create_distribution" {
  type    = bool
  default = false
}

# Cells that get an origin. Each needs an applied cell root whose
# alb_dns_name output is not null. Order = default origin first.
# ▶ input var.cells (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.cell, cloudfront_distribution.router
variable "cells" {
  type    = list(string)
  default = ["prd-cell-2", "prd-cell-1", "dev-cell-1"]
}

# Chapter 8.2: true -> DynamoDB cell directory + seed rows, bucket#/config# KVS keys,
# and the directory-aware function code (cell-router-directory.js).
# ▶ input var.enable_cell_directory (tfvars/-var/TF_VAR_) -> used by: locals(cell_map, kvs_seed), cloudfront_function.cell_router, dynamodb_table.cell_directory +2 more
variable "enable_cell_directory" {
  type    = bool
  default = false
}
