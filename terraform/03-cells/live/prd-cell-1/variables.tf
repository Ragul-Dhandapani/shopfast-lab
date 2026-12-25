variable "state_bucket" {
  description = "State bucket from 00-bootstrap (export TF_VAR_state_bucket=...)."
  type        = string
}

variable "api_allowed_cidrs" {
  description = "Who may reach the public EKS API endpoint, e.g. [\"<your-ip>/32\"] (curl -s https://checkip.amazonaws.com). A GitHub-hosted runner needs access too if CI applies this root (see guide 9b)."
  type        = list(string)
}

variable "github_owner" {
  description = "GitHub user/org owning the shopfast-lab repo."
  type        = string
}

variable "gitops_repo_token" {
  description = "The lab assumes a PUBLIC repo (leave null). Private repo only: fine-grained PAT with contents:read."
  type        = string
  default     = null
  sensitive   = true
}

variable "enable_events" {
  description = "Optional chapter O1."
  type        = bool
  default     = false
}

variable "enable_argo_rollouts" {
  description = "Optional chapter O4."
  type        = bool
  default     = false
}

variable "db_self_managed_password" {
  description = "Optional chapter O2 (dr_mode = replica): switch the DB to a Terraform-owned secret shopfast-lab/orders-db-<cell>."
  type        = bool
  default     = false
}
