# 📂 Folder step 2 of 6: 01-organization = mgmt account: Org, OUs, 5 accounts, SCP, budget, Identity Center · read files: versions.tf -> variables.tf -> main.tf -> identity-center.tf -> outputs.tf · this is file 4/5
# Requires the org-level Identity Center instance to exist already (console:
# IAM Identity Center > Enable). Everything here is skipped until
# enable_identity_center = true.

# ▶ 14/19 no deps -> ★ data.ssoadmin_instances.this -> next 15: locals(sso_instance_arn, identity_store_id +1 more)  | feeds: locals(sso_instance_arn, identity_store_id +1 more)
#   ↳ finds the Identity Center instance you enabled by hand (Terraform can't create it)
data "aws_ssoadmin_instances" "this" {
  count = var.enable_identity_center ? 1 : 0
}

# ▶ 15/19 data.caller_identity.current, organizations_account.this, data.ssoadmin_instances.this -> ★ locals(sso_instance_arn, identity_store_id +1 more) -> next 16: ssoadmin_permission_set.admin  | feeds: ssoadmin_permission_set.admin, ssoadmin_managed_policy_attachment.admin, identitystore_user.admin +1 more
#   ↳ picks the instance ARN + identity store id, and lists all 6 account ids to assign
locals {
  sso_instance_arn  = var.enable_identity_center ? one(data.aws_ssoadmin_instances.this[0].arns) : null
  identity_store_id = var.enable_identity_center ? one(data.aws_ssoadmin_instances.this[0].identity_store_ids) : null

  # all 6 accounts: management + 5 members
  all_account_ids = merge(
    { management = data.aws_caller_identity.current.account_id },
    { for k, a in aws_organizations_account.this : k => a.id },
  )
}

# ▶ 16/19 locals(sso_instance_arn, identity_store_id +1 more) -> ★ ssoadmin_permission_set.admin -> next 17: ssoadmin_managed_policy_attachment.admin  | feeds: ssoadmin_managed_policy_attachment.admin, ssoadmin_account_assignment.admin
#   ↳ permission set 'AdministratorAccess' with 8 h sessions (what you pick in the access portal)
resource "aws_ssoadmin_permission_set" "admin" {
  count            = var.enable_identity_center ? 1 : 0
  name             = "AdministratorAccess"
  instance_arn     = local.sso_instance_arn
  session_duration = "PT8H"
}

# ▶ 17/19 locals(sso_instance_arn, identity_store_id +1 more), ssoadmin_permission_set.admin -> ★ ssoadmin_managed_policy_attachment.admin -> next 18: identitystore_user.admin  | feeds: ssoadmin_account_assignment.admin
#   ↳ puts the AWS-managed AdministratorAccess policy into that permission set
resource "aws_ssoadmin_managed_policy_attachment" "admin" {
  count              = var.enable_identity_center ? 1 : 0
  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.admin[0].arn
  managed_policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# ▶ 18/19 locals(sso_instance_arn, identity_store_id +1 more) -> ★ identitystore_user.admin -> next 19: ssoadmin_account_assignment.admin  | feeds: ssoadmin_account_assignment.admin
#   ↳ creates your Identity Center user (you set the password/MFA in the console)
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

# ▶ 19/19 locals(sso_instance_arn, identity_store_id +1 more), ssoadmin_permission_set.admin, ssoadmin_managed_policy_attachment.admin +1 more -> ★ ssoadmin_account_assignment.admin -> last block, then outputs.tf
#   ↳ gives that user AdministratorAccess in all 6 accounts (creates AWSReservedSSO_* roles in each)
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
