# 📂 Folder step 1 of 6: 00-bootstrap = mgmt account: S3 state bucket · read files: versions.tf -> main.tf -> github-terraform-role.tf -> outputs.tf · this is file 3/4
# OPTIONAL (chapter 9b): an OIDC role in the management account that a GitHub
# Actions pipeline can use to run the cell roots. It may read/write state and
# assume OrganizationAccountAccessRole in member accounts - i.e. it is admin of
# the whole lab. Off by default.

# ▶ input var.enable_github_terraform_role (tfvars/-var/TF_VAR_) -> used by: iam_openid_connect_provider.github, data.iam_policy_document.github_tf_trust, iam_role.github_tf +2 more
variable "enable_github_terraform_role" {
  description = "Create the GitHub OIDC provider + shopfast-lab-github-terraform role in the management account."
  type        = bool
  default     = false
}

# ▶ input var.github_owner (tfvars/-var/TF_VAR_) -> used by: data.iam_policy_document.github_tf_trust
variable "github_owner" {
  description = "GitHub user/org that owns the shopfast-lab repo (only needed when enable_github_terraform_role = true)."
  type        = string
  default     = ""
}

# ▶ 8/12 no deps -> ★ iam_openid_connect_provider.github -> next 9: data.iam_policy_document.github_tf_trust  | feeds: data.iam_policy_document.github_tf_trust
#   ↳ optional: lets GitHub Actions log in to the management account with short-lived OIDC tokens (no stored keys)
resource "aws_iam_openid_connect_provider" "github" {
  count          = var.enable_github_terraform_role ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ▶ 9/12 iam_openid_connect_provider.github -> ★ data.iam_policy_document.github_tf_trust -> next 10: iam_role.github_tf  | feeds: iam_role.github_tf
#   ↳ writes the trust policy: only GitHub OIDC tokens from your repo may assume the Terraform role
data "aws_iam_policy_document" "github_tf_trust" {
  count = var.enable_github_terraform_role ? 1 : 0

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Only jobs bound to GitHub Environments "infra" (dev) or "infra-prod"
    # (required reviewer) may assume this role.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_owner}/shopfast-lab:environment:infra*"]
    }
  }
}

# ▶ 10/12 data.iam_policy_document.github_tf_trust -> ★ iam_role.github_tf -> next 11: data.iam_policy_document.github_tf  | feeds: iam_role_policy.github_tf  | output: github_terraform_role_arn
#   ↳ the role a GitHub Terraform pipeline assumes (shopfast-lab-github-terraform), used by the 9b cell pipeline
resource "aws_iam_role" "github_tf" {
  count              = var.enable_github_terraform_role ? 1 : 0
  name               = "shopfast-lab-github-terraform"
  assume_role_policy = data.aws_iam_policy_document.github_tf_trust[0].json
}

# ▶ 11/12 s3_bucket.state -> ★ data.iam_policy_document.github_tf -> next 12: iam_role_policy.github_tf  | feeds: iam_role_policy.github_tf
#   ↳ writes the permissions: read/write the state bucket + assume OrganizationAccountAccessRole in cell accounts
data "aws_iam_policy_document" "github_tf" {
  count = var.enable_github_terraform_role ? 1 : 0

  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/*"]
  }
  statement {
    actions   = ["sts:AssumeRole", "sts:TagSession"]
    resources = ["arn:aws:iam::*:role/OrganizationAccountAccessRole"]
  }
}

# ▶ 12/12 iam_role.github_tf, data.iam_policy_document.github_tf -> ★ iam_role_policy.github_tf -> last block, then outputs.tf
#   ↳ attaches those permissions to the GitHub Terraform role
resource "aws_iam_role_policy" "github_tf" {
  count  = var.enable_github_terraform_role ? 1 : 0
  name   = "terraform-cells"
  role   = aws_iam_role.github_tf[0].id
  policy = data.aws_iam_policy_document.github_tf[0].json
}

# ▶ output github_terraform_role_arn <- iam_role.github_tf -> read by: you (terraform output) / the guide
#   ↳ role ARN to paste into the GitHub repo for the Terraform pipeline (null if disabled)
output "github_terraform_role_arn" {
  value = try(aws_iam_role.github_tf[0].arn, null)
}
