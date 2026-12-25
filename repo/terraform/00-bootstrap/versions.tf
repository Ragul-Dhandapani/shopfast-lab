# 📂 Folder step 1 of 6: 00-bootstrap = mgmt account: S3 state bucket · read files: versions.tf -> main.tf -> github-terraform-role.tf -> outputs.tf · this is file 1/4
# ▶ setup: Terraform/provider versions -> read first, then the numbered blocks
#   ↳ pins Terraform >= 1.10 and the AWS provider version; state for this folder stays LOCAL (the bucket doesn't exist yet)
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
  }

  # Chicken-and-egg: this root creates the state bucket, so its own state stays
  # local (terraform.tfstate in this folder). Keep that file; it is tiny.
}

# ▶ setup: provider.aws -> every block in this folder uses it
#   ↳ talks to the management account in us-east-1 and stamps project/owner tags on everything it creates
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
