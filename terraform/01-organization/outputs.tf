output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "management_account_id" {
  value = data.aws_caller_identity.current.account_id
}

# Keyed by short name: shared, router, dev-cell-1, prd-cell-1, prd-cell-2.
output "account_ids" {
  value = { for k, a in aws_organizations_account.this : k => a.id }
}

output "ou_ids" {
  value = merge(local.ou_ids, { workloads = aws_organizations_organizational_unit.workloads.id })
}
