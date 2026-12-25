# OPTIONAL (chapter 9b): an OIDC role in the management account that a GitHub
# Actions pipeline can use to run the cell roots. It may read/write state and
# assume OrganizationAccountAccessRole in member accounts - i.e. it is admin of
# the whole lab. Off by default.

variable "enable_github_terraform_role" {
  description = "Create the GitHub OIDC provider + shopfast-lab-github-terraform role in the management account."
  type        = bool
  default     = false
}

variable "github_owner" {
  description = "GitHub user/org that owns the shopfast-lab repo (only needed when enable_github_terraform_role = true)."
  type        = string
  default     = ""
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.enable_github_terraform_role ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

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

resource "aws_iam_role" "github_tf" {
  count              = var.enable_github_terraform_role ? 1 : 0
  name               = "shopfast-lab-github-terraform"
  assume_role_policy = data.aws_iam_policy_document.github_tf_trust[0].json
}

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

resource "aws_iam_role_policy" "github_tf" {
  count  = var.enable_github_terraform_role ? 1 : 0
  name   = "terraform-cells"
  role   = aws_iam_role.github_tf[0].id
  policy = data.aws_iam_policy_document.github_tf[0].json
}

output "github_terraform_role_arn" {
  value = try(aws_iam_role.github_tf[0].arn, null)
}
