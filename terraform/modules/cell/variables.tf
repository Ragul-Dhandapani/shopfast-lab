variable "cell_name" {
  description = "Cell name, e.g. prd-cell-2. Used for the EKS cluster, DB id and ALB."
  type        = string
}

variable "env" {
  description = "dev | prd"
  type        = string
  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be dev or prd."
  }
}

variable "vpc_cidr" {
  description = "/16 for this cell. Cells never peer, but unique CIDRs keep the door open."
  type        = string
}

variable "azs" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}

variable "kubernetes_version" {
  # Spec says 1.33 "or latest supported if newer". 1.33 left EKS standard
  # support on 2026-07-29 (extended support costs 6x per cluster-hour), so the
  # default is the newest standard-support version at time of writing.
  type    = string
  default = "1.37"
}

variable "endpoint_public_access_cidrs" {
  description = "Who may reach the public EKS API endpoint. Use [\"<your-ip>/32\"]."
  type        = list(string)
}

variable "admin_principal_arns" {
  description = "Extra IAM role ARNs (path stripped) that get cluster-admin. The Identity Center admin role is discovered automatically."
  type        = list(string)
  default     = []
}

variable "oam_sink_arn" {
  description = "CloudWatch OAM sink in shopfast-lab-shared."
  type        = string
}

variable "origin_verify_secret" {
  description = "Value CloudFront sends as X-Origin-Verify; stored as k8s Secret orders/origin-verify."
  type        = string
  sensitive   = true
}

variable "gitops_repo_url" {
  description = "HTTPS URL of your shopfast-lab GitHub repo."
  type        = string
}

variable "gitops_revision" {
  type    = string
  default = "main"
}

variable "gitops_repo_token" {
  description = "The lab assumes a PUBLIC repo (null). Only for a private repo: GitHub fine-grained PAT (contents:read)."
  type        = string
  default     = null
  sensitive   = true
}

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
variable "argocd_chart_version" {
  description = "argo-helm chart argo-cd version (9.1.4 ships Argo CD v3.2.0)."
  type        = string
  default     = "9.1.4"
}

variable "enable_events" {
  description = "Optional chapter O1: allow orders-api to events:PutEvents on this account's default bus."
  type        = bool
  default     = false
}

variable "enable_argo_rollouts" {
  description = "Optional chapter O4."
  type        = bool
  default     = false
}

variable "argo_rollouts_chart_version" {
  description = "argo-helm chart argo-rollouts version (2.40.5 ships Argo Rollouts v1.8.3)."
  type        = string
  default     = "2.40.5"
}
