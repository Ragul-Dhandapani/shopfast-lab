data "aws_caller_identity" "current" {}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  name = "shopfast-lab-${var.cell_name}"
  cidr = var.vpc_cidr
  azs  = var.azs

  # /16 split into /20s, same layout as the manual guide:
  # public 10.x.0.0/20, 10.x.16.0/20 | private 10.x.32.0/20, 10.x.48.0/20
  public_subnets  = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 4, i)]
  private_subnets = [for i, _ in var.azs : cidrsubnet(var.vpc_cidr, 4, i + 2)]

  # ONE NAT gateway for the whole cell (lab cost). Prod: one_nat_gateway_per_az.
  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dns_hostnames = true

  # EKS Auto Mode picks ALB subnets by these tags.
  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}
