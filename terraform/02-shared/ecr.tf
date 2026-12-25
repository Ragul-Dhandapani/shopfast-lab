# Images are built once and stored once, here. Cells pull cross-account.
resource "aws_ecr_repository" "orders_api" {
  name                 = "shopfast-lab/orders-api"
  image_tag_mutability = "IMMUTABLE" # a sha7 tag can never be overwritten

  image_scanning_configuration {
    scan_on_push = true
  }

  force_delete = true # lab teardown convenience
}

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

resource "aws_ecr_repository_policy" "orders_api" {
  repository = aws_ecr_repository.orders_api.name
  policy     = data.aws_iam_policy_document.ecr_org_pull.json
}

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
