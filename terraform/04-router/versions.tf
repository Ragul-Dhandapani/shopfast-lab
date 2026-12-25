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

variable "state_bucket" {
  type = string
}

data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "02-shared.tfstate"
    region = "us-east-1"
  }
}

locals {
  router_account_id = data.terraform_remote_state.org.outputs.account_ids["router"]
}

# CloudFront is global but its API lives in us-east-1.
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
