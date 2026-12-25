# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 3/7
# ▶ 4/14 no deps -> ★ cloudfront_key_value_store.cell_map -> next 5: dynamodb_table.cell_directory (directory.tf)  | feeds: cloudfrontkeyvaluestore_key.cell_map, cloudfront_function.cell_router  | output: kvs_arn
#   ↳ the edge 'phone book' KVS cell-map: customer#<id> -> cell, cell#<cell> -> active/failing-over
resource "aws_cloudfront_key_value_store" "cell_map" {
  name    = "cell-map"
  comment = "customer#<id> -> cell, cell#<cell> -> active|failing-over"
}

# Seed data = repo/router/cell-map.json (same file the manual guide imports).
# Chapter 3: only these 8 keys. Chapter 8.2 (enable_cell_directory = true) adds
# bucket#0..63 and config#placement from directory.tf (local.directory_seed).
# ▶ 9/14 locals(bucket_count, directory_buckets +1 more) -> ★ locals(cell_map, kvs_seed) -> next 10: cloudfrontkeyvaluestore_key.cell_map  | feeds: cloudfrontkeyvaluestore_key.cell_map, locals(bucket_count, directory_buckets +1 more)
#   ↳ reads router/cell-map.json; chooses what to seed into KVS (plain map, or the directory buckets)
locals {
  cell_map = {
    for e in jsondecode(file("${path.module}/../../router/cell-map.json")).data : e.key => e.value
  }

  kvs_seed = var.enable_cell_directory ? local.directory_seed : local.cell_map
}

# One resource per key. The provider serialises writes per store (mutex on the
# KVS ARN), so the ETag handling is safe even with 73 keys.
#
# Ownership: Terraform creates each seed key once. After that the VALUE belongs
# to the cell directory (DynamoDB) and scripts/directory-sync.sh, so a day-2
# move or fail-over is not reverted by the next `terraform apply`.
# - Add a key to cell-map.json      -> apply creates it (table row + KVS key).
# - Remove a key from cell-map.json -> apply deletes it (table row + KVS key).
# - Change a value                  -> do it in DynamoDB + directory-sync.sh,
#                                      not in cell-map.json (ignored here).
# Not aws_cloudfrontkeyvaluestore_keys_exclusive: "exclusive" would delete every
# key Terraform does not know, e.g. customer pins written by onboard-customer.sh.
# ▶ 10/14 cloudfront_key_value_store.cell_map, locals(cell_map, kvs_seed) -> ★ cloudfrontkeyvaluestore_key.cell_map -> next 11: cloudfront_function.cell_router (function.tf)  | feeds: cloudfront_function.cell_router
#   ↳ writes each seed key into the KVS once; later changes are done by API (ignore_changes)
resource "aws_cloudfrontkeyvaluestore_key" "cell_map" {
  for_each = local.kvs_seed

  key_value_store_arn = aws_cloudfront_key_value_store.cell_map.arn
  key                 = each.key
  value               = each.value

  lifecycle {
    ignore_changes = [value]
  }
}
