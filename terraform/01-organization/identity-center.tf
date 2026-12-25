# Requires the org-level Identity Center instance to exist already (console:
# IAM Identity Center > Enable). Everything here is skipped until
# enable_identity_center = true.

data "aws_ssoadmin_instances" "this" {
  count = var.enable_identity_center ? 1 : 0
}

locals {
  sso_instance_arn  = var.enable_identity_center ? one(data.aws_ssoadmin_instances.this[0].arns) : null
  identity_store_id = var.enable_identity_center ? one(data.aws_ssoadmin_instances.this[0].identity_store_ids) : null

  # all 6 accounts: management + 5 members
  all_account_ids = merge(
    { management = data.aws_caller_identity.current.account_id },
    { for k, a in aws_organizations_account.this : k => a.id },
  )
}

resource "aws_ssoadmin_permission_set" "admin" {
  count            = var.enable_identity_center ? 1 : 0
  name             = "AdministratorAccess"
  instance_arn     = local.sso_instance_arn
  session_duration = "PT8H"
}

resource "aws_ssoadmin_managed_policy_attachment" "admin" {
  count              = var.enable_identity_center ? 1 : 0
  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.admin[0].arn
  managed_policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_identitystore_user" "admin" {
  count             = var.enable_identity_center ? 1 : 0
  identity_store_id = local.identity_store_id
  user_name         = var.sso_admin_user.user_name
  display_name      = "${var.sso_admin_user.given_name} ${var.sso_admin_user.family_name}"

  name {
    given_name  = var.sso_admin_user.given_name
    family_name = var.sso_admin_user.family_name
  }

  emails {
    value   = var.sso_admin_user.email
    primary = true
  }
}

resource "aws_ssoadmin_account_assignment" "admin" {
  for_each = var.enable_identity_center ? local.all_account_ids : {}

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.admin[0].arn
  principal_id       = aws_identitystore_user.admin[0].user_id
  principal_type     = "USER"
  target_id          = each.value
  target_type        = "AWS_ACCOUNT"

  # assignment provisions the AWSReservedSSO_AdministratorAccess_* role that
  # the cell roots later grant EKS cluster-admin to.
  depends_on = [aws_ssoadmin_managed_policy_attachment.admin]
}
