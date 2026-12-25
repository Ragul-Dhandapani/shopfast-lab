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
