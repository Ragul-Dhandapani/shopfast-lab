# 📂 Folder step 2 of 6: 01-organization = mgmt account: Org, OUs, 5 accounts, SCP, budget, Identity Center · read files: versions.tf -> variables.tf -> main.tf -> identity-center.tf -> outputs.tf · this is file 1/5
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins versions and stores this folder's state in the S3 bucket as 01-organization.tfstate
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
  }

  # bucket/region/use_lockfile come from ../backend.hcl (see 00-bootstrap).
  backend "s3" {
    key = "01-organization.tfstate"
  }
}

# Management account, your own credentials.
# ▶ setup: provider.aws -> every block in this folder uses it
#   ↳ runs in the management account (the Organization is always managed from there)
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
