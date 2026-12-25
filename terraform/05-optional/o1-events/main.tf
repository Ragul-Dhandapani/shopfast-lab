# Optional chapter O1. Prereqs: 02-shared applied with enable_central_bus=true,
# cells applied with enable_events=true (adds events:PutEvents to orders-api).
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
  }

  backend "s3" {
    key = "05-optional/o1-events.tfstate"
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
  ids             = data.terraform_remote_state.org.outputs.account_ids
  central_bus_arn = data.terraform_remote_state.shared.outputs.central_bus_arn
  tags            = { project = "shopfast-lab", owner = "platform" }
}

# Terraform can't for_each over providers, hence one alias per cell account.
provider "aws" {
  alias  = "dev_cell_1"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["dev-cell-1"]}:role/OrganizationAccountAccessRole"
  }
  default_tags {
    tags = merge(local.tags, { cell = "dev-cell-1", env = "dev" })
  }
}

provider "aws" {
  alias  = "prd_cell_1"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["prd-cell-1"]}:role/OrganizationAccountAccessRole"
  }
  default_tags {
    tags = merge(local.tags, { cell = "prd-cell-1", env = "prd" })
  }
}

provider "aws" {
  alias  = "prd_cell_2"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::${local.ids["prd-cell-2"]}:role/OrganizationAccountAccessRole"
  }
  default_tags {
    tags = merge(local.tags, { cell = "prd-cell-2", env = "prd" })
  }
}

module "dev_cell_1" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.dev_cell_1 }
  cell            = "dev-cell-1"
  central_bus_arn = local.central_bus_arn
}

module "prd_cell_1" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.prd_cell_1 }
  cell            = "prd-cell-1"
  central_bus_arn = local.central_bus_arn
}

module "prd_cell_2" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.prd_cell_2 }
  cell            = "prd-cell-2"
  central_bus_arn = local.central_bus_arn
}
