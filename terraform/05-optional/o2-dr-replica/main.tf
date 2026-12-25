# Optional chapter O2 - DR drill (data) for orders-db-prd-cell-2 into us-west-2
# (allowed by the region-guard SCP). Two modes, same as the manual guide:
#
#   dr_mode = "replica"            Option A: cross-region read replica -> promote.
#       RDS can't replicate an instance whose master password is managed by
#       Secrets Manager, so FIRST re-apply 03-cells/live/prd-cell-2 with
#       db_self_managed_password = true (secret shopfast-lab/orders-db-prd-cell-2)
#       and point the overlay's DB_SECRET_ARN at it.
#   dr_mode = "backup_replication" Option B: replicate automated backups to
#       us-west-2, restore (CLI) when needed. Primary untouched; slower RTO.
#
# This only protects DATA; real regional DR needs a whole prd-cell-2 cell
# (VPC+EKS+ALB) in us-west-2 too.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
  }

  backend "s3" {
    key = "05-optional/o2-dr-replica.tfstate"
  }
}

variable "state_bucket" {
  type = string
}

variable "dr_mode" {
  type    = string
  default = "replica"
  validation {
    condition     = contains(["replica", "backup_replication"], var.dr_mode)
    error_message = "dr_mode must be \"replica\" or \"backup_replication\"."
  }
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
  account_id = data.terraform_remote_state.org.outputs.account_ids["prd-cell-2"]
  role_arn   = "arn:aws:iam::${local.account_id}:role/OrganizationAccountAccessRole"
  tags       = { project = "shopfast-lab", cell = "prd-cell-2", env = "prd", owner = "platform" }
}

provider "aws" {
  region = "us-east-1"
  assume_role {
    role_arn = local.role_arn
  }
  default_tags {
    tags = local.tags
  }
}

# Same account, DR region.
provider "aws" {
  alias  = "dr"
  region = "us-west-2"
  assume_role {
    role_arn = local.role_arn
  }
  default_tags {
    tags = local.tags
  }
}

data "aws_db_instance" "primary" {
  db_instance_identifier = "orders-db-prd-cell-2"
}

# --- DR network: 10.122.0.0/16, two private subnets, NO NAT ------------------
module "dr_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"
  providers = {
    aws = aws.dr
  }

  name               = "shopfast-lab-prd-cell-2-dr"
  cidr               = "10.122.0.0/16"
  azs                = ["us-west-2a", "us-west-2b"]
  private_subnets    = ["10.122.32.0/20", "10.122.48.0/20"]
  enable_nat_gateway = false
}

resource "aws_db_subnet_group" "dr" {
  provider   = aws.dr
  name       = "orders-db-prd-cell-2-dr-subnets"
  subnet_ids = module.dr_vpc.private_subnets
}

# The primary is encrypted, so DR copies need a key in us-west-2.
data "aws_kms_alias" "rds_dr" {
  provider = aws.dr
  name     = "alias/aws/rds"
}

# --- Option A: cross-region read replica -------------------------------------
resource "aws_db_instance" "replica" {
  count    = var.dr_mode == "replica" ? 1 : 0
  provider = aws.dr

  identifier           = "orders-db-prd-cell-2-dr"
  replicate_source_db  = data.aws_db_instance.primary.db_instance_arn # cross-region => ARN
  instance_class       = "db.t4g.micro"
  storage_type         = "gp3"
  kms_key_id           = data.aws_kms_alias.rds_dr.target_key_arn
  db_subnet_group_name = aws_db_subnet_group.dr.name
  publicly_accessible  = false
  skip_final_snapshot  = true

  # Promotion is a CLI/console action (aws rds promote-read-replica). After
  # promoting, don't re-apply: destroy this root (or switch dr_mode).
  lifecycle {
    ignore_changes = [replicate_source_db]

    precondition {
      condition     = length(data.aws_db_instance.primary.master_user_secret) == 0
      error_message = "orders-db-prd-cell-2 still uses an RDS-managed master password. Re-apply 03-cells/live/prd-cell-2 with db_self_managed_password = true first (or use dr_mode = \"backup_replication\")."
    }
  }
}

# --- Option B: cross-region automated backups --------------------------------
resource "aws_db_instance_automated_backups_replication" "this" {
  count    = var.dr_mode == "backup_replication" ? 1 : 0
  provider = aws.dr

  source_db_instance_arn = data.aws_db_instance.primary.db_instance_arn
  kms_key_id             = data.aws_kms_alias.rds_dr.target_key_arn
  retention_period       = 7
}

output "dr_subnet_group" {
  value = aws_db_subnet_group.dr.name
}

output "replica_endpoint" {
  value = try(aws_db_instance.replica[0].address, null)
}

# Option B: pass to `aws rds restore-db-instance-to-point-in-time
# --source-db-instance-automated-backups-arn ...` (see guide O2).
output "replicated_backups_arn" {
  value = try(aws_db_instance_automated_backups_replication.this[0].id, null)
}
