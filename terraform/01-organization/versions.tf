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
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
