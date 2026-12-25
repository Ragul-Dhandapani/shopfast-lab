output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "cell_name" {
  value = var.cell_name
}

output "env" {
  value = var.env
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

# -> deploy/overlays/<cell> DB_HOST
output "db_endpoint" {
  value = aws_db_instance.orders.address
}

# -> deploy/overlays/<cell> DB_SECRET_ARN
output "db_secret_arn" {
  value = local.db_secret_arn
}

output "orders_api_role_arn" {
  value = aws_iam_role.orders_api.arn
}

# "ALB hints": null until Argo CD synced the Ingress and you re-applied.

output "alb_dns_name" {
  value = try(data.aws_lb.ingress[0].dns_name, null)
}

output "alb_arn_suffix" {
  value = try(data.aws_lb.ingress[0].arn_suffix, null)
}

output "oam_link_arn" {
  value = aws_oam_link.shared.arn
}
