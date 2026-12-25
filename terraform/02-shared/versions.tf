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

variable "state_bucket" {
  description = "State bucket from 00-bootstrap (export TF_VAR_state_bucket=...)."
  type        = string
}

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

locals {
  org_id            = data.terraform_remote_state.org.outputs.organization_id
  shared_account_id = data.terraform_remote_state.org.outputs.account_ids["shared"]
}

# Your management-account credentials assume the role Organizations created
# in shopfast-lab-shared.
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
