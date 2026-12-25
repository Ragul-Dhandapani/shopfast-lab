# 📂 Folder step 1 of 4: aft-deploy = run once from your laptop: deploys AFT (pipelines, DynamoDB, Lambda, Step Functions) into the AFT management account · read files: versions.tf -> variables.tf -> main.tf -> outputs.tf · this is file 3/4
# AWS Control Tower Account Factory for Terraform (AFT) — deployed into the
# AFT management account (shopfast-lab-aft-mgmt), run with management-account
# admin credentials from the Control Tower home region.
# ▶ 1/1 no deps -> ★ module.aft -> last block, then outputs.tf  | output: aft_management_account_id, account_request_repo_name +4 more
#   ↳ installs AFT 1.25.0 into the AFT mgmt account: pipelines, Lambdas, Step Functions, DynamoDB, state buckets, roles in 4 accounts
module "aft" {
  source  = "aws-ia/control_tower_account_factory/aws"
  version = "1.25.0"

  # Accounts created by the Control Tower landing zone (manual guide 1b.2) and
  # the AFT management account vended into OU AFT (manual guide 1b.4).
  ct_management_account_id  = var.ct_management_account_id
  log_archive_account_id    = var.log_archive_account_id
  audit_account_id          = var.audit_account_id
  aft_management_account_id = var.aft_management_account_id

  ct_home_region              = "us-east-1"
  tf_backend_secondary_region = "us-west-2" # AFT replicates its own state bucket here

  # GitHub via AWS CodeConnections (approved by hand after apply, step 1b.3).
  vcs_provider                                  = "github"
  account_request_repo_name                     = "${var.github_owner}/aft-account-request"
  global_customizations_repo_name               = "${var.github_owner}/aft-global-customizations"
  account_customizations_repo_name              = "${var.github_owner}/aft-account-customizations"
  account_provisioning_customizations_repo_name = "${var.github_owner}/aft-account-provisioning-customizations"

  # AFT's pipelines run open-source Terraform inside CodeBuild and keep their
  # state in an S3 backend that AFT creates in the AFT management account.
  terraform_distribution = "oss"

  # Lab cost switch. true (default) = AFT VPC with 2 NAT gateways + 17 VPC
  # endpoints (~$9/day). false = CodeBuild/Lambda run without a VPC, using
  # AWS public endpoints over TLS. See the guide, step 1b.2.
  aft_enable_vpc    = var.aft_enable_vpc
  aft_vpc_endpoints = var.aft_enable_vpc

  # Short retention so the lab leaves little behind (defaults: never / 365 days).
  backup_recovery_point_retention                       = 1
  cloudwatch_log_group_retention                        = "7"
  log_archive_bucket_object_expiration_days             = 7
  aft_backend_bucket_access_logs_object_expiration_days = 7

  aft_metrics_reporting = false

  tags = {
    project = "shopfast-lab"
    owner   = "platform"
  }
}
