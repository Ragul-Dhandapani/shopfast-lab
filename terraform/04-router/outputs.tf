output "kvs_arn" {
  value = aws_cloudfront_key_value_store.cell_map.arn
}

output "function_arn" {
  value = aws_cloudfront_function.cell_router.arn
}

# Bare domain -> GitHub repo variable CLOUDFRONT_DOMAIN.
output "cloudfront_domain" {
  value = try(aws_cloudfront_distribution.router[0].domain_name, null)
}
