data "aws_caller_identity" "current" {}

# If your management account already has an Organization, import it instead of
# creating: terraform import aws_organizations_organization.this <o-xxxxxxxxxx>
resource "aws_organizations_organization" "this" {
  feature_set = "ALL"

  aws_service_access_principals = [
    "sso.amazonaws.com",                       # IAM Identity Center
    "account.amazonaws.com",                   # account management
    "account-access.amazonaws.com",            # added by AWS sign-up (delegated admin: Identity Delegated Admin)
    "iam.amazonaws.com",                       # IAM org features (centralized root access) - re-enabled by this apply
    "compute-optimizer.amazonaws.com",         # right-sizing across accounts - re-enabled by this apply
    "cost-optimization-hub.bcm.amazonaws.com", # added by AWS sign-up
    "notifications.amazonaws.com",             # added by AWS sign-up
  ]

  enabled_policy_types = ["SERVICE_CONTROL_POLICY", "RESOURCE_CONTROL_POLICY"]   # re-enables RCPs
}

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
resource "aws_organizations_organizational_unit" "infrastructure" {
  name      = "Infrastructure"
  parent_id = local.root_id
}

resource "aws_organizations_organizational_unit" "workloads" {
  name      = "Workloads"
  parent_id = local.root_id
}

resource "aws_organizations_organizational_unit" "nonprod" {
  name      = "NonProd"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

resource "aws_organizations_organizational_unit" "prod" {
  name      = "Prod"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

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

resource "aws_organizations_policy" "region_guard" {
  name        = "shopfast-lab-region-guard"
  description = "Deny everything outside us-east-1/us-west-2 except global services"
  type        = "SERVICE_CONTROL_POLICY"
  content     = data.aws_iam_policy_document.region_guard.json
}

resource "aws_organizations_policy_attachment" "region_guard" {
  policy_id = aws_organizations_policy.region_guard.id
  target_id = aws_organizations_organizational_unit.workloads.id
}

resource "aws_organizations_policy_attachment" "managed_account_rcp" {
  policy_id = "p-02fvuty0m1"                                   # ManagedAccountResourceControlPolicy
  target_id = aws_organizations_organization.this.roots[0].id  # Root
  depends_on = [aws_organizations_organization.this]            # RCP type must be on first
}

# --- Budget (management account sees consolidated cost of all accounts) -----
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
