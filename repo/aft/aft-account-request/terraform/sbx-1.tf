# 📂 Folder step 2 of 4: aft-account-request/terraform = repo aft-account-request: one module call = one account request (merge = AFT vends it) · read files: sbx-1.tf · this is file 1/1
# One account request = one module block. Merging this file to main triggers
# CodePipeline ct-aft-account-request in the AFT management account.
# Module name must be unique per account; the source path never changes.
# ▶ 1/1 no deps -> ★ module.sbx_1 -> last block, then outputs.tf
#   ↳ requests account shopfast-lab-sbx-1 in OU Sandbox: writes one row to DynamoDB aft-request, AFT does the rest
module "sbx_1" {
  source = "./modules/aft-account-request" # copied from the official AFT repo (see ../../README.md)

  control_tower_parameters = {
    AccountEmail              = "you+sbx-1@example.com" # must be unused by any other AWS account
    AccountName               = "shopfast-lab-sbx-1"
    ManagedOrganizationalUnit = "Sandbox" # top-level OU registered with Control Tower (manual 1b.2)
    # Still required by the request module. With the default Service Catalog
    # vending method Account Factory uses them for the account's IAM Identity Center user.
    SSOUserEmail     = "you+sbx-1@example.com"
    SSOUserFirstName = "Sandbox"
    SSOUserLastName  = "One"
  }

  account_tags = {
    project = "shopfast-lab"
    owner   = "platform"
    env     = "sandbox"
  }

  change_management_parameters = {
    change_requested_by = "platform"
    change_reason       = "lab: learn AFT vending with one throw-away sandbox (close after the lab)"
  }

  # Written by AFT into the new account as SSM parameters under
  # /aft/account-request/custom-fields/ — the global customization reads them.
  custom_fields = {
    budget_usd   = "10"
    budget_email = "you@example.com"
  }

  # Folder name in the aft-account-customizations repo to apply to this account.
  account_customizations_name = "sandbox"
}
