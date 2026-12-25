# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 10/10
# ▶ output account_id <- locals(org_id, shared_account_id) -> read by: you (terraform output) / the guide
#   ↳ shared account id (cells need it for the ECR image URL)
output "account_id" {
  value = local.shared_account_id
}

# ▶ output ecr_repository_url <- ecr_repository.orders_api -> read by: you (terraform output) / the guide
#   ↳ full ECR URL for the image (used in the overlays)
output "ecr_repository_url" {
  value = aws_ecr_repository.orders_api.repository_url
}

# ▶ output github_ci_role_arn <- iam_role.github_ci -> read by: you (terraform output) / the guide
#   ↳ CI role ARN (the workflows build it from SHARED_ACCOUNT_ID)
output "github_ci_role_arn" {
  value = aws_iam_role.github_ci.arn
}

# ▶ output sns_topic_arn <- sns_topic.alerts -> read by: you (terraform output) / the guide
#   ↳ alert topic ARN
output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

# ▶ output oam_sink_arn <- oam_sink.this -> read by: you (terraform output) / the guide
#   ↳ sink ARN; every cell's OAM link points at it
output "oam_sink_arn" {
  value = aws_oam_sink.this.arn
}

# ▶ output central_bus_arn <- cloudwatch_event_bus.central -> read by: 05-optional/o1-events
#   ↳ central bus ARN for O1 (null when O1 is off)
output "central_bus_arn" {
  value = try(aws_cloudwatch_event_bus.central[0].arn, null)
}

# ▶ output origin_verify_secret <- random_password.origin_verify -> read by: you (terraform output) / the guide
#   ↳ the origin secret (sensitive); cells put it in a k8s secret, the router puts it in the CloudFront header
output "origin_verify_secret" {
  value     = random_password.origin_verify.result
  sensitive = true
}
