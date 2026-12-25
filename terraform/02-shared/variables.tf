variable "github_owner" {
  description = "GitHub user/org that owns the shopfast-lab repo, e.g. \"octocat\"."
  type        = string
}

variable "alert_email" {
  description = "Email subscribed to the shopfast-lab-alerts SNS topic (confirm the mail!)."
  type        = string
}

variable "enable_central_bus" {
  description = "Optional chapter O1: create EventBridge bus shopfast-lab-central + log group."
  type        = bool
  default     = false
}

# Chapter 10 (after the cells exist and their ALB is known): list the cells
# whose remote state should feed the dashboard and alarms. Empty on first apply
# because the cell states don't exist yet.
variable "observed_cells" {
  type    = list(string)
  default = []
}
