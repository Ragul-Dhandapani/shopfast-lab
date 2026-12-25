# Source lives with the app repo, not in Terraform: repo/router/cell-router.js.
# It calls cf.kvs() (no id -> the associated store) and
# cf.selectRequestOriginById(<cell>), so origin ids below MUST equal cell names.
resource "aws_cloudfront_function" "cell_router" {
  name    = "cell-router"
  runtime = "cloudfront-js-2.0"
  comment = "customer_id -> cell origin via KVS cell-map"
  publish = true
  code    = file("${path.module}/../../router/cell-router.js")

  key_value_store_associations = [aws_cloudfront_key_value_store.cell_map.arn]
}
