# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 7/7
# ▶ output kvs_arn <- cloudfront_key_value_store.cell_map -> read by: you (terraform output) / the guide
#   ↳ KVS ARN (for put-key commands)
output "kvs_arn" {
  value = aws_cloudfront_key_value_store.cell_map.arn
}

# ▶ output function_arn <- cloudfront_function.cell_router -> read by: you (terraform output) / the guide
#   ↳ function ARN
output "function_arn" {
  value = aws_cloudfront_function.cell_router.arn
}

# Bare domain -> GitHub repo variable CLOUDFRONT_DOMAIN.
# ▶ output cloudfront_domain <- cloudfront_distribution.router -> read by: you (terraform output) / the guide
#   ↳ dxxxx.cloudfront.net: set it in lab.env and the GitHub CLOUDFRONT_DOMAIN variable
output "cloudfront_domain" {
  value = try(aws_cloudfront_distribution.router[0].domain_name, null)
}

# ▶ output cell_directory_table <- dynamodb_table.cell_directory -> read by: you (terraform output) / the guide
#   ↳ directory table name (null when disabled)
output "cell_directory_table" {
  value = try(aws_dynamodb_table.cell_directory[0].name, null)
}

# ▶ output router_function_code <- inputs -> read by: you (terraform output) / the guide
#   ↳ which JS file is live
output "router_function_code" {
  value = var.enable_cell_directory ? "repo/router/cell-router-directory.js" : "repo/router/cell-router.js"
}
