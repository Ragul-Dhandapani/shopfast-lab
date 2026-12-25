# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 6/7
# Source lives with the app repo, not in Terraform:
#   enable_cell_directory = false (chapter 3)   -> repo/router/cell-router.js
#   enable_cell_directory = true  (chapter 8.2) -> repo/router/cell-router-directory.js
#     (override first, then hash bucket when config#placement = buckets;
#      with placement off it behaves exactly like cell-router.js)
# Both call cf.kvs() (no id -> the associated store) and
# cf.selectRequestOriginById(<cell>), so origin ids MUST equal cell names.
# ▶ 11/14 cloudfront_key_value_store.cell_map, cloudfrontkeyvaluestore_key.cell_map -> ★ cloudfront_function.cell_router -> next 12: locals(bucket_count, directory_buckets +1 more) (directory.tf)  | feeds: cloudfront_distribution.router  | output: function_arn
#   ↳ the edge JS that reads customer_id, looks up the cell in KVS and picks that cell's origin
resource "aws_cloudfront_function" "cell_router" {
  name    = "cell-router"
  runtime = "cloudfront-js-2.0"
  comment = "customer_id -> cell origin via KVS cell-map"
  publish = true # LIVE stage
  code = file(var.enable_cell_directory
    ? "${path.module}/../../router/cell-router-directory.js"
    : "${path.module}/../../router/cell-router.js"
  )

  key_value_store_associations = [aws_cloudfront_key_value_store.cell_map.arn]

  # Publish new code only after the keys it reads exist.
  depends_on = [aws_cloudfrontkeyvaluestore_key.cell_map]
}
