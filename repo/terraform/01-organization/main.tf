# 📂 Folder step 2 of 6: 01-organization = mgmt account: Org, OUs, 5 accounts, SCP, budget, Identity Center · read files: versions.tf -> variables.tf -> main.tf -> identity-center.tf -> outputs.tf · this is file 3/5
# ▶ 1/19 no deps -> ★ data.caller_identity.current -> next 2: organizations_organization.this  | feeds: locals(sso_instance_arn, identity_store_id +1 more)  | output: management_account_id
#   ↳ reads the management account id (used for Identity Center assignments and outputs)
data "aws_caller_identity" "current" {}

# If your management account already has an Organization, import it instead of
# creating: terraform import aws_organizations_organization.this <o-xxxxxxxxxx>
# ▶ 2/19 no deps -> ★ organizations_organization.this -> next 3: locals(root_id, accounts)  | feeds: locals(root_id, accounts)  | output: organization_id
#   ↳ creates the AWS Organization with all features + SCPs enabled (IMPORT it if one already exists)
resource "aws_organizations_organization" "this" {
  feature_set = "ALL"

  aws_service_access_principals = [
    "sso.amazonaws.com",     # IAM Identity Center
    "account.amazonaws.com", # account management (alternate contacts, regions)
  ]

  enabled_policy_types = ["SERVICE_CONTROL_POLICY"]

  # Chapter 1b (Control Tower / AFT): CT turns on its own trusted services (controltower, config, cloudtrail, ...).
  # The list above is the FULL list, so the next apply here would switch those off again.
  # Uncomment AFTER you have set up Control Tower (manual guide 1b.2), then run plan - it must show no change here.
  # lifecycle {
  #   ignore_changes = [aws_service_access_principals]
  # }
}

# ▶ 3/19 organizations_organization.this -> ★ locals(root_id, accounts) -> next 4: organizations_organizational_unit.infrastructure  | feeds: organizations_organizational_unit.infrastructure, organizations_organizational_unit.workloads, organizations_account.this
#   ↳ remembers the Org root id and the list 'account short name -> which OU it goes in'
locals {
  root_id = aws_organizations_organization.this.roots[0].id

  # short name => OU key. Account names are "shopfast-lab-<short name>".
  accounts = {
    shared     = "infrastructure"
    router     = "infrastructure"
    dev-cell-1 = "nonprod"
    prd-cell-1 = "prod"
    prd-cell-2 = "prod"
  }
}

# --- OUs: Infrastructure, Workloads/NonProd, Workloads/Prod ------------------
# ▶ 4/19 locals(root_id, accounts) -> ★ organizations_organizational_unit.infrastructure -> next 5: organizations_organizational_unit.workloads  | feeds: locals(ou_ids)
#   ↳ OU 'Infrastructure' under Root: home of the shared + router accounts (no region SCP here)
resource "aws_organizations_organizational_unit" "infrastructure" {
  name      = "Infrastructure"
  parent_id = local.root_id
}

# ▶ 5/19 locals(root_id, accounts) -> ★ organizations_organizational_unit.workloads -> next 6: organizations_organizational_unit.nonprod  | feeds: organizations_organizational_unit.nonprod, organizations_organizational_unit.prod, organizations_policy_attachment.region_guard  | output: ou_ids
#   ↳ OU 'Workloads' under Root: parent of NonProd/Prod; the region SCP is attached here
resource "aws_organizations_organizational_unit" "workloads" {
  name      = "Workloads"
  parent_id = local.root_id
}

# ▶ 6/19 organizations_organizational_unit.workloads -> ★ organizations_organizational_unit.nonprod -> next 7: organizations_organizational_unit.prod  | feeds: locals(ou_ids)
#   ↳ OU 'NonProd' under Workloads: home of dev-cell-1
resource "aws_organizations_organizational_unit" "nonprod" {
  name      = "NonProd"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

# ▶ 7/19 organizations_organizational_unit.workloads -> ★ organizations_organizational_unit.prod -> next 8: locals(ou_ids)  | feeds: locals(ou_ids)
#   ↳ OU 'Prod' under Workloads: home of prd-cell-1 and prd-cell-2
resource "aws_organizations_organizational_unit" "prod" {
  name      = "Prod"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

# ▶ 8/19 organizations_organizational_unit.infrastructure, organizations_organizational_unit.nonprod, organizations_organizational_unit.prod -> ★ locals(ou_ids) -> next 9: organizations_account.this  | feeds: organizations_account.this  | output: ou_ids
#   ↳ maps OU key -> OU id so each account can find its parent OU
locals {
  ou_ids = {
    infrastructure = aws_organizations_organizational_unit.infrastructure.id
    nonprod        = aws_organizations_organizational_unit.nonprod.id
    prod           = aws_organizations_organizational_unit.prod.id
  }
}

# --- 5 member accounts --------------------------------------------------------
# Organizations creates OrganizationAccountAccessRole in each new account; every
# later root assumes it. Account creation takes ~1-4 min each.
# ▶ 9/19 locals(root_id, accounts), locals(ou_ids) -> ★ organizations_account.this -> next 10: data.iam_policy_document.region_guard  | feeds: locals(sso_instance_arn, identity_store_id +1 more)  | output: account_ids
#   ↳ creates the 5 member accounts (one per cell + shared + router) in their OU; destroy = CLOSE (import existing ones)
resource "aws_organizations_account" "this" {
  for_each = local.accounts

  name      = "shopfast-lab-${each.key}"
  email     = var.account_emails[each.key]
  parent_id = local.ou_ids[each.value]
  role_name = "OrganizationAccountAccessRole"

  # On `terraform destroy` the account is CLOSED (90-day suspension, counts
  # against the 10%-per-30-days close quota). Set false to only remove it from
  # state instead.
  close_on_deletion = true

  lifecycle {
    # role_name/email are only used at creation; AWS doesn't return them.
    ignore_changes = [role_name, email]
  }
}

# --- SCP: region guard on Workloads (inherited by NonProd + Prod) ------------
# ▶ 10/19 no deps -> ★ data.iam_policy_document.region_guard -> next 11: organizations_policy.region_guard  | feeds: organizations_policy.region_guard
#   ↳ writes the SCP text: deny every action outside us-east-1/us-west-2, except global services (IAM, CloudFront...)
data "aws_iam_policy_document" "region_guard" {
  statement {
    sid    = "DenyOutsideLabRegions"
    effect = "Deny"
    # Global services are called via us-east-1 endpoints (or have no region);
    # exclude them so IAM/STS/CloudFront/etc. keep working.
    not_actions = [
      "iam:*", "organizations:*", "sts:*", "cloudfront:*", "route53:*",
      "route53domains:*", "support:*", "budgets:*", "ce:*", "cur:*",
      "health:*", "trustedadvisor:*", "waf:*", "wafv2:*", "shield:*",
      "globalaccelerator:*", "account:*", "pricing:*", "sso:*",
      "identitystore:*", "ecr-public:*", "s3:GetBucketLocation",
      "s3:ListAllMyBuckets", "access-analyzer:*", "tag:*", "aws-portal:*",
      "billing:*", "payments:*", "tax:*", "notifications:*",
    ]
    resources = ["*"]
    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestedRegion"
      values   = ["us-east-1", "us-west-2"]
    }
  }
}

# ▶ 11/19 data.iam_policy_document.region_guard -> ★ organizations_policy.region_guard -> next 12: organizations_policy_attachment.region_guard  | feeds: organizations_policy_attachment.region_guard
#   ↳ creates that SCP 'shopfast-lab-region-guard' in the Organization (not attached yet)
resource "aws_organizations_policy" "region_guard" {
  name        = "shopfast-lab-region-guard"
  description = "Deny everything outside us-east-1/us-west-2 except global services"
  type        = "SERVICE_CONTROL_POLICY"
  content     = data.aws_iam_policy_document.region_guard.json
}

# ▶ 12/19 organizations_organizational_unit.workloads, organizations_policy.region_guard -> ★ organizations_policy_attachment.region_guard -> next 13: budgets_budget.lab
#   ↳ attaches the SCP to the Workloads OU, so it applies to all 3 cell accounts
resource "aws_organizations_policy_attachment" "region_guard" {
  policy_id = aws_organizations_policy.region_guard.id
  target_id = aws_organizations_organizational_unit.workloads.id
}

# --- Budget (management account sees consolidated cost of all accounts) -----
# ▶ 13/19 no deps -> ★ budgets_budget.lab -> next 14: data.ssoadmin_instances.this (identity-center.tf)
#   ↳ monthly cost budget; emails you at 80% actual and 100% forecast
resource "aws_budgets_budget" "lab" {
  name         = "shopfast-lab-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}
