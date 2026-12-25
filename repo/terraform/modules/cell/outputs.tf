# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 9/9
# ▶ output account_id <- data.caller_identity.current -> read by: you (terraform output) / the guide
#   ↳ cell account id
output "account_id" {
  value = data.aws_caller_identity.current.account_id
}

# ▶ output cell_name <- inputs -> read by: you (terraform output) / the guide
#   ↳ cell name (passed through)
output "cell_name" {
  value = var.cell_name
}

# ▶ output env <- inputs -> read by: you (terraform output) / the guide
#   ↳ env (passed through)
output "env" {
  value = var.env
}

# ▶ output vpc_id <- module.vpc -> read by: you (terraform output) / the guide
#   ↳ VPC id
output "vpc_id" {
  value = module.vpc.vpc_id
}

# ▶ output cluster_name <- module.eks -> read by: you (terraform output) / the guide
#   ↳ EKS cluster name
output "cluster_name" {
  value = module.eks.cluster_name
}

# ▶ output cluster_endpoint <- module.eks -> read by: you (terraform output) / the guide
#   ↳ EKS API URL; the live root's kubernetes/helm providers connect to it
output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

# ▶ output cluster_certificate_authority_data <- module.eks -> read by: you (terraform output) / the guide
#   ↳ EKS CA certificate for those providers
output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

# -> deploy/overlays/<cell> DB_HOST
# ▶ output db_endpoint <- db_instance.orders -> read by: you (terraform output) / the guide
#   ↳ RDS hostname
output "db_endpoint" {
  value = aws_db_instance.orders.address
}

# -> deploy/overlays/<cell> DB_SECRET_ARN
# ▶ output db_secret_arn <- locals(db_secret_arn) -> read by: you (terraform output) / the guide
#   ↳ DB secret ARN
output "db_secret_arn" {
  value = local.db_secret_arn
}

# ▶ output orders_api_role_arn <- iam_role.orders_api -> read by: you (terraform output) / the guide
#   ↳ pod IAM role ARN
output "orders_api_role_arn" {
  value = aws_iam_role.orders_api.arn
}

# "ALB hints": null until Argo CD synced the Ingress and you re-applied.

# ▶ output alb_dns_name <- data.lb.ingress -> read by: you (terraform output) / the guide
#   ↳ ALB hostname (null before the Ingress has created it)
output "alb_dns_name" {
  value = try(data.aws_lb.ingress[0].dns_name, null)
}

# ▶ output alb_arn_suffix <- data.lb.ingress -> read by: you (terraform output) / the guide
#   ↳ ALB metric dimension
output "alb_arn_suffix" {
  value = try(data.aws_lb.ingress[0].arn_suffix, null)
}

# ▶ output oam_link_arn <- oam_link.shared -> read by: you (terraform output) / the guide
#   ↳ OAM link ARN
output "oam_link_arn" {
  value = aws_oam_link.shared.arn
}
