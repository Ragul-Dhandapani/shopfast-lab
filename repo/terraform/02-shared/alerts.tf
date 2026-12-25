# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 5/10
# ▶ 12/26 no deps -> ★ sns_topic.alerts -> next 13: sns_topic_subscription.email  | feeds: sns_topic_subscription.email, cloudwatch_metric_alarm.alb_5xx  | output: sns_topic_arn
#   ↳ SNS topic 'shopfast-lab-alerts': the one alert channel for all cells
resource "aws_sns_topic" "alerts" {
  name = "shopfast-lab-alerts"
}

# Stays "PendingConfirmation" until you click the link in the email.
# ▶ 13/26 sns_topic.alerts -> ★ sns_topic_subscription.email -> next 14: oam_sink.this (oam.tf)
#   ↳ subscribes your email to the topic (click the confirmation mail!)
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
