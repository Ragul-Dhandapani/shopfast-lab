resource "aws_sns_topic" "alerts" {
  name = "shopfast-lab-alerts"
}

# Stays "PendingConfirmation" until you click the link in the email.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}
