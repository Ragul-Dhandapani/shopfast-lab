# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 1/10
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins versions and stores state as 02-shared.tfstate
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  backend "s3" {
    key = "02-shared.tfstate"
  }
}

# ▶ input var.state_bucket (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.org, data.terraform_remote_state.cell
variable "state_bucket" {
  description = "State bucket from 00-bootstrap (export TF_VAR_state_bucket=...)."
  type        = string
}

# ▶ 1/26 no deps -> ★ data.terraform_remote_state.org (reads 01-organization outputs) -> next 2: locals(org_id, shared_account_id)  | feeds: locals(org_id, shared_account_id)
#   ↳ reads 01-organization's outputs (org id, account ids) from its state file
data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

# ▶ 2/26 data.terraform_remote_state.org -> ★ locals(org_id, shared_account_id) -> next 3: ecr_repository.orders_api (ecr.tf)  | feeds: data.iam_policy_document.ecr_org_pull, oam_sink_policy.this, cloudwatch_event_bus_policy.central +1 more  | output: account_id
#   ↳ short names for the org id and the shared account id
locals {
  org_id            = data.terraform_remote_state.org.outputs.organization_id
  shared_account_id = data.terraform_remote_state.org.outputs.account_ids["shared"]
}

# Your management-account credentials assume the role Organizations created
# in shopfast-lab-shared.
# ▶ setup: provider.aws <- locals(org_id, shared_account_id) -> every block in this folder uses it
#   ↳ steps into the shared account via OrganizationAccountAccessRole; everything here is created THERE
provider "aws" {
  region = "us-east-1"

  assume_role {
    role_arn     = "arn:aws:iam::${local.shared_account_id}:role/OrganizationAccountAccessRole"
    session_name = "terraform-02-shared"
  }

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
