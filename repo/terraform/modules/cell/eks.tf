# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 4/9
# Discover the Identity Center admin role that 01-organization assigned to this
# account. EKS access entries need the ARN WITHOUT the
# /aws-reserved/sso.amazonaws.com/ path, so rebuild it from the name.
# ▶ 3/28 no deps -> ★ data.iam_roles.sso_admin -> next 4: locals(sso_admin_arns, cluster_admins)  | feeds: locals(sso_admin_arns, cluster_admins)
#   ↳ finds your AWSReservedSSO_AdministratorAccess role in this account
data "aws_iam_roles" "sso_admin" {
  name_regex  = "AWSReservedSSO_AdministratorAccess_.*"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

# ▶ 4/28 data.caller_identity.current, data.iam_roles.sso_admin -> ★ locals(sso_admin_arns, cluster_admins) -> next 5: data.iam_policy_document.pod_identity_trust (iam.tf)  | feeds: module.eks
#   ↳ list of principals that become EKS cluster-admin (SSO role + any extra ARNs)
locals {
  sso_admin_arns = [
    for n in data.aws_iam_roles.sso_admin.names :
    "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${n}"
  ]
  cluster_admins = toset(concat(local.sso_admin_arns, var.admin_principal_arns))
}

# ▶ 8/28 module.vpc, locals(sso_admin_arns, cluster_admins), iam_role.cloudwatch_agent -> ★ module.eks -> next 9: eks_pod_identity_association.orders_api (iam.tf)  | feeds: eks_pod_identity_association.orders_api, vpc_security_group_ingress_rule.db_from_eks, kubernetes_namespace_v1.orders +2 more  | output: cluster_name, cluster_endpoint +1 more
#   ↳ community EKS module: Auto Mode cluster (nodes, ALB controller, Pod Identity built in) + access entries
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
    for arn in local.cluster_admins : replace(arn, "/.*role\\//", "") => {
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
