# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 3/10
# Images are built once and stored once, here. Cells pull cross-account.
# ▶ 3/26 no deps -> ★ ecr_repository.orders_api -> next 4: data.iam_policy_document.ecr_org_pull  | feeds: ecr_repository_policy.orders_api, ecr_lifecycle_policy.orders_api, data.iam_policy_document.github_ci  | output: ecr_repository_url
#   ↳ the one image repo for all cells; IMMUTABLE tags so a sha7 image can never be replaced; scans on push
resource "aws_ecr_repository" "orders_api" {
  name                 = "shopfast-lab/orders-api"
  image_tag_mutability = "IMMUTABLE" # a sha7 tag can never be overwritten

  image_scanning_configuration {
    scan_on_push = true
  }

  force_delete = true # lab teardown convenience
}

# ▶ 4/26 locals(org_id, shared_account_id) -> ★ data.iam_policy_document.ecr_org_pull -> next 5: ecr_repository_policy.orders_api  | feeds: ecr_repository_policy.orders_api
#   ↳ writes the repo policy: any account inside our Organization may pull images
data "aws_iam_policy_document" "ecr_org_pull" {
  statement {
    sid = "OrgPull"
    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    # "*" principal is safe only because of this condition: any principal in
    # *our* organization (the cells' Auto Mode node roles) may pull.
    condition {
      test     = "StringEquals"
      variable = "aws:PrincipalOrgID"
      values   = [local.org_id]
    }
  }
}

# ▶ 5/26 ecr_repository.orders_api, data.iam_policy_document.ecr_org_pull -> ★ ecr_repository_policy.orders_api -> next 6: ecr_lifecycle_policy.orders_api
#   ↳ attaches that pull policy to the repo (cells pull cross-account, no per-cell copies)
resource "aws_ecr_repository_policy" "orders_api" {
  repository = aws_ecr_repository.orders_api.name
  policy     = data.aws_iam_policy_document.ecr_org_pull.json
}

# ▶ 6/26 ecr_repository.orders_api -> ★ ecr_lifecycle_policy.orders_api -> next 7: iam_openid_connect_provider.github (github-oidc.tf)
#   ↳ keeps only the last 30 images so the repo doesn't grow forever
resource "aws_ecr_lifecycle_policy" "orders_api" {
  repository = aws_ecr_repository.orders_api.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "keep last 30 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 30
      }
      action = { type = "expire" }
    }]
  })
}
