output "account_id" {
  value = local.shared_account_id
}

output "ecr_repository_url" {
  value = aws_ecr_repository.orders_api.repository_url
}

output "github_ci_role_arn" {
  value = aws_iam_role.github_ci.arn
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "oam_sink_arn" {
  value = aws_oam_sink.this.arn
}

output "central_bus_arn" {
  value = try(aws_cloudwatch_event_bus.central[0].arn, null)
}

output "origin_verify_secret" {
  value     = random_password.origin_verify.result
  sensitive = true
}
