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

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      project = "shopfast-lab"
      owner   = "platform"
    }
  }
}
