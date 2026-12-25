# 📂 Folder step 2 of 6: 01-organization = mgmt account: Org, OUs, 5 accounts, SCP, budget, Identity Center · read files: versions.tf -> variables.tf -> main.tf -> identity-center.tf -> outputs.tf · this is file 2/5
# ▶ input var.account_emails (tfvars/-var/TF_VAR_) -> used by: organizations_account.this
variable "account_emails" {
  description = "Unique, never-before-used root email per member account (plus-addressing works: you+shared@example.com)."
  type = object({
    shared     = string
    router     = string
    dev-cell-1 = string
    prd-cell-1 = string
    prd-cell-2 = string
  })
}

# ▶ input var.budget_email (tfvars/-var/TF_VAR_) -> used by: budgets_budget.lab
variable "budget_email" {
  description = "Where the USD 50/month budget alert goes."
  type        = string
}

# ▶ input var.budget_limit_usd (tfvars/-var/TF_VAR_) -> used by: budgets_budget.lab
variable "budget_limit_usd" {
  type    = number
  default = 50
}

# --- IAM Identity Center (optional automation) -------------------------------
# The Identity Center *instance* cannot be created by Terraform for an
# organization: enable it once in the console (chapter 1.4), then set this to
# true and re-apply to create the permission set, the admin user and the
# assignments to all 6 accounts.
# ▶ input var.enable_identity_center (tfvars/-var/TF_VAR_) -> used by: data.ssoadmin_instances.this, locals(sso_instance_arn, identity_store_id +1 more), ssoadmin_permission_set.admin +3 more
variable "enable_identity_center" {
  type    = bool
  default = false
}

# ▶ input var.sso_admin_user (tfvars/-var/TF_VAR_) -> used by: identitystore_user.admin
variable "sso_admin_user" {
  description = "Identity Center admin user (only used when enable_identity_center = true)."
  type = object({
    user_name   = string
    given_name  = string
    family_name = string
    email       = string
  })
  default = {
    user_name   = "shopfast-admin"
    given_name  = "Lab"
    family_name = "Admin"
    email       = "you@example.com"
  }
}
