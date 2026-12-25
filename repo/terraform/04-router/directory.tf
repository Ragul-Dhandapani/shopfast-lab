# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 4/7
# Chapter 8.2 — cell directory (source of truth) for the KVS cell-map (edge copy).
#
#   DynamoDB shopfast-lab-cell-directory  --scripts/directory-sync.sh-->  KVS cell-map  -->  cell-router function
#
# Every item is { pk = "<KVS key>", value = "<KVS value>" }, so table and KVS map 1:1:
#   customer#<id>    -> <cell>                  overrides (from cell-map.json)
#   cell#<cell>      -> active | failing-over   (from cell-map.json)
#   bucket#0..63     -> prd-cell-1 (even) / prd-cell-2 (odd)   long-tail placement
#   config#placement -> off | buckets           "off" = unknown customer -> 404 (chapter 8/11 checks)
#
# Same design as the manual guide's Optional O5; here it is part of the core router.

# ▶ 12/14 locals(cell_map, kvs_seed) -> ★ locals(bucket_count, directory_buckets +1 more) -> next 13: dynamodb_table_item.cell_directory  | feeds: locals(cell_map, kvs_seed), dynamodb_table_item.cell_directory
#   ↳ 64 hash buckets alternating prd-cell-1/prd-cell-2 for automatic placement (cell directory)
locals {
  # MUST equal BUCKETS in repo/router/cell-router-directory.js and bucket_of() in scripts/onboard-customer.sh.
  bucket_count = 64

  # dev-cell-1 gets no buckets on purpose: only pinned test customers (900) land in dev.
  directory_buckets = {
    for n in range(local.bucket_count) : "bucket#${n}" => (n % 2 == 0 ? "prd-cell-1" : "prd-cell-2")
  }

  directory_seed = merge(
    local.cell_map,
    local.directory_buckets,
    { "config#placement" = "off" },
  )
}

# ▶ 5/14 no deps -> ★ dynamodb_table.cell_directory -> next 6: data.terraform_remote_state.cell (distribution.tf)  | feeds: dynamodb_table_item.cell_directory  | output: cell_directory_table
#   ↳ optional: DynamoDB source of truth for customer -> cell (KVS is the edge copy)
resource "aws_dynamodb_table" "cell_directory" {
  count = var.enable_cell_directory ? 1 : 0

  name         = "shopfast-lab-cell-directory"
  billing_mode = "PAY_PER_REQUEST" # on-demand
  hash_key     = "pk"

  attribute {
    name = "pk"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  # Lab: allow `terraform destroy` in chapter 12. Production: true.
  deletion_protection_enabled = false

  # Tags project=shopfast-lab, owner=platform come from the provider default_tags (versions.tf).
}

# Seed rows. Terraform owns that a seed row EXISTS; the operator tools
# (onboard-customer.sh, put-item, a placement service) own its VALUE after creation.
# Without ignore_changes, the next apply would silently undo a customer move,
# a cell fail-over or `config#placement = buckets`.
# Rows that operators add (customer#9999 pins) are unknown to Terraform and never touched.
# A seed row that an operator DELETES is re-created by the next apply (remove it from
# cell-map.json too if the delete is meant to stick).
# ▶ 13/14 dynamodb_table.cell_directory, locals(bucket_count, directory_buckets +1 more) -> ★ dynamodb_table_item.cell_directory -> next 14: cloudfront_distribution.router (distribution.tf)
#   ↳ optional: seeds the directory table with the cell map + bucket rows
resource "aws_dynamodb_table_item" "cell_directory" {
  for_each = var.enable_cell_directory ? local.directory_seed : {}

  table_name = aws_dynamodb_table.cell_directory[0].name
  hash_key   = aws_dynamodb_table.cell_directory[0].hash_key
  item = jsonencode({
    pk    = { S = each.key }
    value = { S = each.value }
  })

  lifecycle {
    ignore_changes = [item]
  }
}
