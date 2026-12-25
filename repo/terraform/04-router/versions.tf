# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 1/7
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins versions and stores state as 04-router.tfstate
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
  }

  backend "s3" {
    key = "04-router.tfstate"
  }
}

# ▶ input var.state_bucket (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.org, data.terraform_remote_state.shared, data.terraform_remote_state.cell
variable "state_bucket" {
  type = string
}

# ▶ 1/14 no deps -> ★ data.terraform_remote_state.org (reads 01-organization outputs) -> next 2: data.terraform_remote_state.shared  | feeds: locals(router_account_id)
#   ↳ reads 01-organization's account ids to find the router account
data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

# ▶ 2/14 no deps -> ★ data.terraform_remote_state.shared (reads 02-shared outputs) -> next 3: locals(router_account_id)  | feeds: cloudfront_distribution.router
#   ↳ reads 02-shared's origin secret for the CloudFront origin header
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "02-shared.tfstate"
    region = "us-east-1"
  }
}

# ▶ 3/14 data.terraform_remote_state.org -> ★ locals(router_account_id) -> next 4: cloudfront_key_value_store.cell_map (kvs.tf)  | feeds: provider.aws
#   ↳ router account id, used by the provider below
locals {
  router_account_id = data.terraform_remote_state.org.outputs.account_ids["router"]
}

# CloudFront is global but its API lives in us-east-1.
# ▶ setup: provider.aws <- locals(router_account_id) -> every block in this folder uses it
#   ↳ steps into the router account; CloudFront, KVS, function and DynamoDB are created there
provider "aws" {
  region = "us-east-1"

  assume_role {
    role_arn     = "arn:aws:iam::${local.router_account_id}:role/OrganizationAccountAccessRole"
    session_name = "terraform-04-router"
  }

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
