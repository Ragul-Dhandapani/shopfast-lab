# 📂 Folder step 5b of 6: 03-cells/live/prd-cell-1 = prd-cell-1 account (canary, apply second) · read files: backend.tf -> providers.tf -> variables.tf -> cell.tf -> main.tf -> outputs.tf · this is file 5/6
# ▶ 5/5 data.terraform_remote_state.shared, locals(cell, env +1 more) -> ★ module.cell -> last block, then outputs.tf  | feeds: provider.kubernetes, provider.helm  | output: kubeconfig_command, fill_overlay_command
#   ↳ builds the WHOLE cell from modules/cell: VPC, EKS Auto Mode, RDS, IAM, Argo CD + Application
module "cell" {
  source = "../../../modules/cell"

  cell_name = local.cell
  env       = local.env
  vpc_cidr  = local.vpc_cidr

  endpoint_public_access_cidrs = var.api_allowed_cidrs

  oam_sink_arn         = data.terraform_remote_state.shared.outputs.oam_sink_arn
  origin_verify_secret = data.terraform_remote_state.shared.outputs.origin_verify_secret

  gitops_repo_url   = "https://github.com/${var.github_owner}/shopfast-lab.git"
  gitops_repo_token = var.gitops_repo_token

  db_self_managed_password = var.db_self_managed_password

  enable_events        = var.enable_events
  enable_argo_rollouts = var.enable_argo_rollouts
}
