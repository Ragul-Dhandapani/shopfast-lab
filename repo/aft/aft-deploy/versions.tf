# 📂 Folder step 1 of 4: aft-deploy = run once from your laptop: deploys AFT (pipelines, DynamoDB, Lambda, Step Functions) into the AFT management account · read files: versions.tf -> variables.tf -> main.tf -> outputs.tf · this is file 1/4
# ▶ setup: Terraform/provider versions + S3 state key -> read first, then the numbered blocks
#   ↳ pins Terraform/AWS provider versions and stores this folder's state in the lab S3 bucket as aft-deploy.tfstate
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60" # the AFT module accepts >= 6.0.0, < 7.0.0
    }
  }

  # Same lab state bucket as every other root (bucket/region/use_lockfile come from
  # ~/shopfast-lab/terraform/backend.hcl). AFT's state is large and losing it means
  # a manual clean-up of hundreds of resources in 4 accounts, so it is NOT kept locally.
  backend "s3" {
    key = "aft-deploy.tfstate"
  }
}

# No provider block here on purpose: the AFT module declares its own five AWS
# providers (ct_management = your management credentials; log_archive, audit,
# aft_management and the secondary region assume AWSControlTowerExecution).
