# Discover the Identity Center admin role that 01-organization assigned to this
# account. EKS access entries need the ARN WITHOUT the
# /aws-reserved/sso.amazonaws.com/ path, so rebuild it from the name.
data "aws_iam_roles" "sso_admin" {
  name_regex  = "AWSReservedSSO_AdministratorAccess_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

locals {
  # full ARNs incl. the /aws-reserved/sso.amazonaws.com/ path - access entries need the real ARN
  sso_admin_arns = tolist(data.aws_iam_roles.sso_admin.arns)
  cluster_admins = toset(concat(local.sso_admin_arns, var.admin_principal_arns))
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.29.0"

  name               = var.cell_name
  kubernetes_version = var.kubernetes_version
  # Fail upgrades into paid extended support instead of silently paying for it.
  upgrade_policy = { support_type = "STANDARD" }

  # Lab: public endpoint, restricted to your IP. Nodes use the private one.
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  # Access entries only (no aws-auth ConfigMap).
  authentication_mode = "API"
  # The identity running Terraform (OrganizationAccountAccessRole session) gets
  # cluster-admin so the kubernetes/helm providers below can work.
  enable_cluster_creator_admin_permissions = true

  access_entries = {
    for arn in local.cluster_admins : element(split("/", arn), length(split("/", arn)) - 1) => {
      principal_arn = arn
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    }
  }

  # EKS Auto Mode: AWS-managed compute (Karpenter-based), ALB/NLB controller,
  # EBS CSI, CoreDNS, kube-proxy, VPC CNI and Pod Identity agent are built in.
  # The module creates the cluster role policies and the Auto Mode node role.
  compute_config = {
    enabled    = true
    node_pools = ["general-purpose", "system"]
  }

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  addons = {
    # Container Insights + Fluent Bit -> CloudWatch (namespace amazon-cloudwatch).
    amazon-cloudwatch-observability = {
      pod_identity_association = [{
        role_arn        = aws_iam_role.cloudwatch_agent.arn
        service_account = "cloudwatch-agent"
      }]
    }
  }
}
