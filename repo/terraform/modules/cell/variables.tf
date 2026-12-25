# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 2/9
# ▶ input var.cell_name (tfvars/-var/TF_VAR_) -> used by: module.vpc, module.eks, iam_role.orders_api +8 more
variable "cell_name" {
  description = "Cell name, e.g. prd-cell-2. Used for the EKS cluster, DB id and ALB."
  type        = string
}

# ▶ input var.env (tfvars/-var/TF_VAR_) -> used by: var.env, output.env
variable "env" {
  description = "dev | prd"
  type        = string
  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be dev or prd."
  }
}

# ▶ input var.vpc_cidr (tfvars/-var/TF_VAR_) -> used by: module.vpc
variable "vpc_cidr" {
  description = "/16 for this cell. Cells never peer, but unique CIDRs keep the door open."
  type        = string
}

# ▶ input var.azs (tfvars/-var/TF_VAR_) -> used by: module.vpc
variable "azs" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}

# ▶ input var.kubernetes_version (tfvars/-var/TF_VAR_) -> used by: module.eks
variable "kubernetes_version" {
  # Spec says 1.33 "or latest supported if newer". 1.33 left EKS standard
  # support on 2026-07-29 (extended support costs 6x per cluster-hour), so the
  # default is the newest standard-support version at time of writing.
  type    = string
  default = "1.37"
}

# ▶ input var.endpoint_public_access_cidrs (tfvars/-var/TF_VAR_) -> used by: module.eks
variable "endpoint_public_access_cidrs" {
  description = "Who may reach the public EKS API endpoint. Use [\"<your-ip>/32\"]."
  type        = list(string)
}

# ▶ input var.admin_principal_arns (tfvars/-var/TF_VAR_) -> used by: locals(sso_admin_arns, cluster_admins)
variable "admin_principal_arns" {
  description = "Extra IAM role ARNs (path stripped) that get cluster-admin. The Identity Center admin role is discovered automatically."
  type        = list(string)
  default     = []
}

# ▶ input var.oam_sink_arn (tfvars/-var/TF_VAR_) -> used by: oam_link.shared
variable "oam_sink_arn" {
  description = "CloudWatch OAM sink in shopfast-lab-shared."
  type        = string
}

# ▶ input var.origin_verify_secret (tfvars/-var/TF_VAR_) -> used by: kubernetes_secret_v1.origin_verify
variable "origin_verify_secret" {
  description = "Value CloudFront sends as X-Origin-Verify; stored as k8s Secret orders/origin-verify."
  type        = string
  sensitive   = true
}

# ▶ input var.gitops_repo_url (tfvars/-var/TF_VAR_) -> used by: kubernetes_secret_v1.argocd_repo, helm_release.cell_bootstrap
variable "gitops_repo_url" {
  description = "HTTPS URL of your shopfast-lab GitHub repo."
  type        = string
}

# ▶ input var.gitops_revision (tfvars/-var/TF_VAR_) -> used by: helm_release.cell_bootstrap
variable "gitops_revision" {
  type    = string
  default = "main"
}

# ▶ input var.gitops_repo_token (tfvars/-var/TF_VAR_) -> used by: kubernetes_secret_v1.argocd_repo
variable "gitops_repo_token" {
  description = "The lab assumes a PUBLIC repo (null). Only for a private repo: GitHub fine-grained PAT (contents:read)."
  type        = string
  default     = null
  sensitive   = true
}

# ▶ input var.db_self_managed_password (tfvars/-var/TF_VAR_) -> used by: db_instance.orders, random_password.db, secretsmanager_secret.db +2 more
variable "db_self_managed_password" {
  description = <<-EOT
    false (default): RDS manages the master password in Secrets Manager (rds!db-... secret).
    true: Terraform generates it and stores it in secret shopfast-lab/orders-db-<cell>. Needed for
    optional chapter O2 "replica" mode: RDS can't create a read replica of an instance whose master
    password is managed by Secrets Manager.
  EOT
  type        = bool
  default     = false
}

# Pin latest: these match the manual guide (Argo CD v3.2.0 = chart 9.1.4,
# Argo Rollouts v1.8.3 = chart 2.40.5). Bump both guides together.
# ▶ input var.argocd_chart_version (tfvars/-var/TF_VAR_) -> used by: helm_release.argocd
variable "argocd_chart_version" {
  description = "argo-helm chart argo-cd version (9.1.4 ships Argo CD v3.2.0)."
  type        = string
  default     = "9.1.4"
}

# ▶ input var.enable_events (tfvars/-var/TF_VAR_) -> used by: iam_role_policy.orders_api
variable "enable_events" {
  description = "Optional chapter O1: allow orders-api to events:PutEvents on this account's default bus."
  type        = bool
  default     = false
}

# ▶ input var.enable_argo_rollouts (tfvars/-var/TF_VAR_) -> used by: helm_release.argo_rollouts
variable "enable_argo_rollouts" {
  description = "Optional chapter O4."
  type        = bool
  default     = false
}

# ▶ input var.argo_rollouts_chart_version (tfvars/-var/TF_VAR_) -> used by: helm_release.argo_rollouts
variable "argo_rollouts_chart_version" {
  description = "argo-helm chart argo-rollouts version (2.40.5 ships Argo Rollouts v1.8.3)."
  type        = string
  default     = "2.40.5"
}
