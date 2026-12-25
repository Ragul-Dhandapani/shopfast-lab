# 📂 Folder step 5b of 6: 03-cells/live/prd-cell-1 = prd-cell-1 account (canary, apply second) · read files: backend.tf -> providers.tf -> variables.tf -> cell.tf -> main.tf -> outputs.tf · this is file 3/6
# ▶ input var.state_bucket (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.org, data.terraform_remote_state.shared
variable "state_bucket" {
  description = "State bucket from 00-bootstrap (export TF_VAR_state_bucket=...)."
  type        = string
}

# ▶ input var.api_allowed_cidrs (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "api_allowed_cidrs" {
  description = "Who may reach the public EKS API endpoint, e.g. [\"<your-ip>/32\"] (curl -s https://checkip.amazonaws.com). A GitHub-hosted runner needs access too if CI applies this root (see guide 9b)."
  type        = list(string)
}

# ▶ input var.github_owner (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "github_owner" {
  description = "GitHub user/org owning the shopfast-lab repo."
  type        = string
}

# ▶ input var.gitops_repo_token (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "gitops_repo_token" {
  description = "The lab assumes a PUBLIC repo (leave null). Private repo only: fine-grained PAT with contents:read."
  type        = string
  default     = null
  sensitive   = true
}

# ▶ input var.enable_events (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "enable_events" {
  description = "Optional chapter O1."
  type        = bool
  default     = false
}

# ▶ input var.enable_argo_rollouts (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "enable_argo_rollouts" {
  description = "Optional chapter O4."
  type        = bool
  default     = false
}

# ▶ input var.db_self_managed_password (tfvars/-var/TF_VAR_) -> used by: module.cell
variable "db_self_managed_password" {
  description = "Optional chapter O2 (dr_mode = replica): switch the DB to a Terraform-owned secret shopfast-lab/orders-db-<cell>."
  type        = bool
  default     = false
}
