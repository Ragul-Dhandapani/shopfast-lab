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

provider "kubernetes" {
  host                   = module.cell.cluster_endpoint
  cluster_ca_certificate = base64decode(module.cell.cluster_certificate_authority_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.eks_token_args
  }
}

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
