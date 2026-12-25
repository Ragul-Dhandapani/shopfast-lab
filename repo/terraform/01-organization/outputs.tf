# 📂 Folder step 2 of 6: 01-organization = mgmt account: Org, OUs, 5 accounts, SCP, budget, Identity Center · read files: versions.tf -> variables.tf -> main.tf -> identity-center.tf -> outputs.tf · this is file 5/5
# ▶ output organization_id <- organizations_organization.this -> read by: 02-shared
#   ↳ Org id (o-...); 02-shared uses it to allow 'any account in my org' in ECR/OAM/events policies
output "organization_id" {
  value = aws_organizations_organization.this.id
}

# ▶ output management_account_id <- data.caller_identity.current -> read by: you (terraform output) / the guide
#   ↳ management account id, for reference
output "management_account_id" {
  value = data.aws_caller_identity.current.account_id
}

# Keyed by short name: shared, router, dev-cell-1, prd-cell-1, prd-cell-2.
# ▶ output account_ids <- organizations_account.this -> read by: 02-shared, 04-router, 03-cells/live/<cell> +2 more
#   ↳ short name -> account id; every later folder reads it to know which account to assume into
output "account_ids" {
  value = { for k, a in aws_organizations_account.this : k => a.id }
}

# ▶ output ou_ids <- organizations_organizational_unit.workloads, locals(ou_ids) -> read by: you (terraform output) / the guide
#   ↳ OU ids, for reference and checks
output "ou_ids" {
  value = merge(local.ou_ids, { workloads = aws_organizations_organizational_unit.workloads.id })
}
