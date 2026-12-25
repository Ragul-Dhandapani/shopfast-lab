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

variable "budget_email" {
  description = "Where the USD 50/month budget alert goes."
  type        = string
}

variable "budget_limit_usd" {
  type    = number
  default = 50
}

# --- IAM Identity Center (optional automation) -------------------------------
# The Identity Center *instance* cannot be created by Terraform for an
# organization: enable it once in the console (chapter 1.4), then set this to
# true and re-apply to create the permission set, the admin user and the
# assignments to all 6 accounts.
variable "enable_identity_center" {
  type    = bool
  default = false
}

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
