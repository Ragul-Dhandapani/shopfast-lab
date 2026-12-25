# 📂 Folder step 5b of 6: 03-cells/live/prd-cell-1 = prd-cell-1 account (canary, apply second) · read files: backend.tf -> providers.tf -> variables.tf -> cell.tf -> main.tf -> outputs.tf · this is file 2/6
# ▶ setup: Terraform/provider versions -> read first, then the numbered blocks
#   ↳ pins Terraform/provider versions, or (backend.tf) sets this cell's own state key cells/<cell>.tfstate
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

# ▶ 1/5 no deps -> ★ data.terraform_remote_state.org (reads 01-organization outputs) -> next 2: data.terraform_remote_state.shared  | feeds: locals(account_id, role_arn +1 more)
#   ↳ reads 01-organization's account ids to find this cell's account
data "terraform_remote_state" "org" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "01-organization.tfstate"
    region = "us-east-1"
  }
}

# ▶ 2/5 no deps -> ★ data.terraform_remote_state.shared (reads 02-shared outputs) -> next 3: locals(cell, env +1 more) (cell.tf)  | feeds: module.cell  | output: fill_overlay_command
#   ↳ reads 02-shared's outputs: OAM sink ARN, origin secret, shared account id
data "terraform_remote_state" "shared" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "02-shared.tfstate"
    region = "us-east-1"
  }
}

# ▶ 4/5 data.terraform_remote_state.org, locals(cell, env +1 more) -> ★ locals(account_id, role_arn +1 more) -> next 5: module.cell (main.tf)  | feeds: provider.aws, provider.kubernetes, provider.helm  | output: kubeconfig_command
#   ↳ builds the role to assume into this cell's account + the 'aws eks get-token' args for kubectl/helm
locals {
  account_id = data.terraform_remote_state.org.outputs.account_ids[local.cell]
  role_arn   = "arn:aws:iam::${local.account_id}:role/OrganizationAccountAccessRole"

  # `aws eks get-token` runs with YOUR management-account credentials, so it
  # must assume the same role Terraform uses (that role is the cluster creator
  # => cluster-admin access entry).
  eks_token_args = [
    "eks", "get-token",
    "--cluster-name", local.cell,
    "--region", "us-east-1",
    "--role-arn", local.role_arn,
  ]
}

# ▶ setup: provider.aws <- locals(cell, env +1 more), locals(account_id, role_arn +1 more) -> every block in this folder uses it
#   ↳ steps into THIS cell's account (OrganizationAccountAccessRole); all AWS resources land there
provider "aws" {
  region = "us-east-1"

  assume_role {
    role_arn     = local.role_arn
    session_name = "terraform-${local.cell}"
  }

  default_tags {
    tags = {
      project = "shopfast-lab"
      cell    = local.cell
      env     = local.env
      owner   = "platform"
    }
  }
}

# ▶ setup: provider.kubernetes <- locals(account_id, role_arn +1 more), module.cell -> every block in this folder uses it
#   ↳ talks to this cell's EKS API (endpoint + CA from module.cell) using an EKS token
provider "kubernetes" {
  host                   = module.cell.cluster_endpoint
  cluster_ca_certificate = base64decode(module.cell.cluster_certificate_authority_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.eks_token_args
  }
}

# ▶ setup: provider.helm <- locals(account_id, role_arn +1 more), module.cell -> every block in this folder uses it
#   ↳ installs Helm charts (Argo CD, bootstrap) into this cell's EKS cluster
provider "helm" {
  kubernetes = {
    host                   = module.cell.cluster_endpoint
    cluster_ca_certificate = base64decode(module.cell.cluster_certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = local.eks_token_args
    }
  }
}
