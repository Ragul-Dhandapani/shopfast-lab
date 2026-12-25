# 📂 Folder step 6 of 6 (optional): 05-optional/o1-events = O1: cell default bus -> shopfast-lab-central · read files: main.tf · this is file 1/1
# Optional chapter O1. Prereqs: 02-shared applied with enable_central_bus=true,
# cells applied with enable_events=true (adds events:PutEvents to orders-api).
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins versions for O1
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

# ▶ input var.state_bucket (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.org, data.terraform_remote_state.shared
variable "state_bucket" {
  type = string
}

# ▶ 1/6 no deps -> ★ data.terraform_remote_state.org (reads 01-organization outputs) -> next 2: data.terraform_remote_state.shared  | feeds: locals(ids, central_bus_arn +1 more)
#   ↳ reads account ids of the 3 cells
data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

# ▶ 2/6 no deps -> ★ data.terraform_remote_state.shared (reads 02-shared outputs) -> next 3: locals(ids, central_bus_arn +1 more)  | feeds: locals(ids, central_bus_arn +1 more)
#   ↳ reads the central bus ARN from 02-shared (enable_central_bus must be true there)
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "02-shared.tfstate"
    region = "us-east-1"
  }
}

# ▶ 3/6 data.terraform_remote_state.org, data.terraform_remote_state.shared -> ★ locals(ids, central_bus_arn +1 more) -> next 4: module.dev_cell_1  | feeds: module.dev_cell_1, module.prd_cell_1, module.prd_cell_2 +3 more
#   ↳ short names for account ids, bus ARN and tags
locals {
  ids             = data.terraform_remote_state.org.outputs.account_ids
  central_bus_arn = data.terraform_remote_state.shared.outputs.central_bus_arn
  tags            = { project = "shopfast-lab", owner = "platform" }
}

# Terraform can't for_each over providers, hence one alias per cell account.
# ▶ setup: provider.aws.dev_cell_1 <- locals(ids, central_bus_arn +1 more) -> every block in this folder uses it
#   ↳ provider alias that steps into dev-cell-1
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

# ▶ setup: provider.aws.prd_cell_1 <- locals(ids, central_bus_arn +1 more) -> every block in this folder uses it
#   ↳ provider alias that steps into prd-cell-1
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

# ▶ setup: provider.aws.prd_cell_2 <- locals(ids, central_bus_arn +1 more) -> every block in this folder uses it
#   ↳ provider alias that steps into prd-cell-2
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

# ▶ 4/6 locals(ids, central_bus_arn +1 more) -> ★ module.dev_cell_1 -> next 5: module.prd_cell_1
#   ↳ forwarder in dev-cell-1: its default bus -> central bus
module "dev_cell_1" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.dev_cell_1 }
  cell            = "dev-cell-1"
  central_bus_arn = local.central_bus_arn
}

# ▶ 5/6 locals(ids, central_bus_arn +1 more) -> ★ module.prd_cell_1 -> next 6: module.prd_cell_2
#   ↳ forwarder in prd-cell-1: its default bus -> central bus
module "prd_cell_1" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.prd_cell_1 }
  cell            = "prd-cell-1"
  central_bus_arn = local.central_bus_arn
}

# ▶ 6/6 locals(ids, central_bus_arn +1 more) -> ★ module.prd_cell_2 -> last block, then outputs.tf
#   ↳ forwarder in prd-cell-2: its default bus -> central bus
module "prd_cell_2" {
  source          = "./modules/forwarder"
  providers       = { aws = aws.prd_cell_2 }
  cell            = "prd-cell-2"
  central_bus_arn = local.central_bus_arn
}
