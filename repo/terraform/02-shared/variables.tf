# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 2/10
# ▶ input var.github_owner (tfvars/-var/TF_VAR_) -> used by: data.iam_policy_document.github_ci_trust
variable "github_owner" {
  description = "GitHub user/org that owns the shopfast-lab repo, e.g. \"octocat\"."
  type        = string
}

# ▶ input var.alert_email (tfvars/-var/TF_VAR_) -> used by: sns_topic_subscription.email
variable "alert_email" {
  description = "Email subscribed to the shopfast-lab-alerts SNS topic (confirm the mail!)."
  type        = string
}

# ▶ input var.enable_central_bus (tfvars/-var/TF_VAR_) -> used by: cloudwatch_event_bus.central, cloudwatch_event_bus_policy.central, cloudwatch_log_group.orders_all_cells +3 more
variable "enable_central_bus" {
  description = "Optional chapter O1: create EventBridge bus shopfast-lab-central + log group."
  type        = bool
  default     = false
}

# Chapter 10 (after the cells exist and their ALB is known): list the cells
# whose remote state should feed the dashboard and alarms. Empty on first apply
# because the cell states don't exist yet.
# ▶ input var.observed_cells (tfvars/-var/TF_VAR_) -> used by: data.terraform_remote_state.cell
variable "observed_cells" {
  type    = list(string)
  default = []
}
