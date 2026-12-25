resource "aws_cloudfront_key_value_store" "cell_map" {
  name    = "cell-map"
  comment = "customer#<id> -> cell, cell#<cell> -> active|failing-over"
}

# Initial data = repo/router/cell-map.json (same file the manual guide imports).
# After this, day-2 routing changes (move a customer, fail a cell over) are
# usually done with `aws cloudfront-keyvaluestore put-key`; if you do that,
# also edit cell-map.json or Terraform will put the old value back.
locals {
  cell_map = {
    for e in jsondecode(file("${path.module}/../../router/cell-map.json")).data : e.key => e.value
  }
}

resource "aws_cloudfrontkeyvaluestore_key" "cell_map" {
  for_each = local.cell_map

  key_value_store_arn = aws_cloudfront_key_value_store.cell_map.arn
  key                 = each.key
  value               = each.value
}
