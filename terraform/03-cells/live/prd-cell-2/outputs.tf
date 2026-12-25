# Read by 02-shared (dashboard/alarms) and 04-router (origins) via remote state.
output "account_id" { value = module.cell.account_id }
output "cell_name" { value = module.cell.cell_name }
output "env" { value = module.cell.env }
output "cluster_name" { value = module.cell.cluster_name }
output "db_endpoint" { value = module.cell.db_endpoint }
output "db_secret_arn" { value = module.cell.db_secret_arn }
output "orders_api_role_arn" { value = module.cell.orders_api_role_arn }
output "alb_dns_name" { value = module.cell.alb_dns_name }
output "alb_arn_suffix" { value = module.cell.alb_arn_suffix }

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region us-east-1 --name ${module.cell.cluster_name} --alias ${module.cell.cluster_name} --role-arn ${local.role_arn}"
}

# Run from the repo root to fill this cell's overlay placeholders, then commit.
output "fill_overlay_command" {
  value = join(" ", [
    "sed -i.bak",
    "-e 's|REPLACE_SHARED_ACCOUNT_ID|${data.terraform_remote_state.shared.outputs.account_id}|'",
    "-e 's|DB_HOST=[^ ]*|DB_HOST=${module.cell.db_endpoint}|'",
    "-e 's|DB_SECRET_ARN=[^ ]*|DB_SECRET_ARN=${module.cell.db_secret_arn}|'",
    "deploy/overlays/${local.cell}/kustomization.yaml",
    "&& rm deploy/overlays/${local.cell}/kustomization.yaml.bak",
  ])
}
