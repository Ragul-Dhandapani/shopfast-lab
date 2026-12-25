# 📂 Folder step 1 of 4: aft-deploy = run once from your laptop: deploys AFT (pipelines, DynamoDB, Lambda, Step Functions) into the AFT management account · read files: versions.tf -> variables.tf -> main.tf -> outputs.tf · this is file 2/4
# ▶ input var.ct_management_account_id (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "ct_management_account_id" {
  description = "Control Tower management account id (= shopfast-lab-management)."
  type        = string
}

# ▶ input var.log_archive_account_id (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "log_archive_account_id" {
  description = "Log Archive account id created by the landing zone (shopfast-lab-log-archive)."
  type        = string
}

# ▶ input var.audit_account_id (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "audit_account_id" {
  description = "Audit account id created by the landing zone (shopfast-lab-audit)."
  type        = string
}

# ▶ input var.aft_management_account_id (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "aft_management_account_id" {
  description = "AFT management account id vended into OU AFT (shopfast-lab-aft-mgmt)."
  type        = string
}

# ▶ input var.github_owner (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "github_owner" {
  description = "GitHub user or organization that owns the 4 AFT repositories."
  type        = string
}

# ▶ input var.aft_enable_vpc (tfvars/-var/TF_VAR_) -> used by: module.aft
variable "aft_enable_vpc" {
  description = "true = AFT VPC with NAT gateways and VPC endpoints (AWS default, ~$9/day); false = no VPC (lab default)."
  type        = bool
  default     = false
}
