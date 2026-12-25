# 📂 Folder step 3 of 4: aft-global-customizations/terraform = repo aft-global-customizations: baseline AFT applies to EVERY vended account · read files: main.tf · this is file 1/1
# Global customizations: applied by AFT to EVERY account it vends or updates,
# before the account-specific customizations. providers.tf / backend.tf are
# rendered at run time from aft-providers.jinja / backend.jinja (copy those
# from the official AFT repo) and point at the vended account's AWSAFTExecution role.

# Custom fields from the account request (SSM parameters written by AFT).
# ▶ 1/4 no deps -> ★ data.ssm_parameters_by_path.custom_fields -> next 2: locals(custom_fields, budget_usd +1 more)  | feeds: locals(custom_fields, budget_usd +1 more)
#   ↳ reads the request's custom_fields that AFT stored as SSM parameters in the vended account
data "aws_ssm_parameters_by_path" "custom_fields" {
  path = "/aft/account-request/custom-fields/"
}

# ▶ 2/4 data.ssm_parameters_by_path.custom_fields -> ★ locals(custom_fields, budget_usd +1 more) -> next 3: budgets_budget.baseline  | feeds: budgets_budget.baseline
#   ↳ turns the SSM parameters into a name -> value map and picks budget amount and email (with defaults)
locals {
  custom_fields = {
    for i, name in data.aws_ssm_parameters_by_path.custom_fields.names :
    trimprefix(name, "/aft/account-request/custom-fields/") => nonsensitive(data.aws_ssm_parameters_by_path.custom_fields.values[i])
  }
  budget_usd   = lookup(local.custom_fields, "budget_usd", "10")
  budget_email = lookup(local.custom_fields, "budget_email", "")
}

# Baseline 1: a monthly cost budget in every vended account (budgets are free).
# ▶ 3/4 locals(custom_fields, budget_usd +1 more) -> ★ budgets_budget.baseline -> next 4: ebs_encryption_by_default.baseline
#   ↳ monthly cost budget aft-baseline-monthly in every vended account, email alerts at 80 % and 100 %
resource "aws_budgets_budget" "baseline" {
  name         = "aft-baseline-monthly"
  budget_type  = "COST"
  limit_amount = local.budget_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = local.budget_email == "" ? [] : [80, 100]
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = [local.budget_email]
    }
  }
}

# Baseline 2: new EBS volumes are encrypted by default (free, per region).
# ▶ 4/4 no deps -> ★ ebs_encryption_by_default.baseline -> last block, then outputs.tf
#   ↳ turns on EBS encryption by default in every vended account (this region)
resource "aws_ebs_encryption_by_default" "baseline" {
  enabled = true
}
