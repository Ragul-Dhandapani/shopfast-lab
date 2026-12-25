# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 4/10
# GitHub Actions (build.yml) authenticates with OIDC - no long-lived keys.
# ▶ 7/26 no deps -> ★ iam_openid_connect_provider.github -> next 8: data.iam_policy_document.github_ci_trust  | feeds: data.iam_policy_document.github_ci_trust
#   ↳ trusts GitHub's OIDC issuer so Actions can log in without stored AWS keys
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  # thumbprint_list is optional since AWS validates GitHub's cert chain itself.
}

# ▶ 8/26 iam_openid_connect_provider.github -> ★ data.iam_policy_document.github_ci_trust -> next 9: iam_role.github_ci  | feeds: iam_role.github_ci
#   ↳ trust policy: only tokens from your repo (main / PRs) may assume the CI role
data "aws_iam_policy_document" "github_ci_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Any workflow in YOUR repo (branches + environment:production, which
    # promote.yml uses). Tighten to ":ref:refs/heads/main" if you only push
    # from main.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_owner}/shopfast-lab:*",                   # classic subject
        "repo:${var.github_owner}@61295079/shopfast-lab@1458985054:*", # immutable subject (owner id / repo id)
      ]
    }
  }
}

# ▶ 9/26 data.iam_policy_document.github_ci_trust -> ★ iam_role.github_ci -> next 10: data.iam_policy_document.github_ci  | feeds: iam_role_policy.github_ci  | output: github_ci_role_arn
#   ↳ the role build.yml/promote.yml assume (shopfast-lab-github-ci)
resource "aws_iam_role" "github_ci" {
  name               = "shopfast-lab-github-ci"
  assume_role_policy = data.aws_iam_policy_document.github_ci_trust.json
}

# ▶ 10/26 ecr_repository.orders_api -> ★ data.iam_policy_document.github_ci -> next 11: iam_role_policy.github_ci  | feeds: iam_role_policy.github_ci
#   ↳ CI permissions: get an ECR login token, push/read images in orders-api only
data "aws_iam_policy_document" "github_ci" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeImages",
    ]
    resources = [aws_ecr_repository.orders_api.arn]
  }
}

# ▶ 11/26 iam_role.github_ci, data.iam_policy_document.github_ci -> ★ iam_role_policy.github_ci -> next 12: sns_topic.alerts (alerts.tf)
#   ↳ attaches those ECR permissions to the CI role
resource "aws_iam_role_policy" "github_ci" {
  name   = "ecr-push"
  role   = aws_iam_role.github_ci.id
  policy = data.aws_iam_policy_document.github_ci.json
}
