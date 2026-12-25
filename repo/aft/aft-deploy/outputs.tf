# 📂 Folder step 1 of 4: aft-deploy = run once from your laptop: deploys AFT (pipelines, DynamoDB, Lambda, Step Functions) into the AFT management account · read files: versions.tf -> variables.tf -> main.tf -> outputs.tf · this is file 4/4
# ▶ output aft_management_account_id <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints the AFT management account id, where the AFT pipelines and Step Functions run
output "aft_management_account_id" {
  description = "Where the AFT pipelines, Step Functions and DynamoDB tables live."
  value       = module.aft.aft_management_account_id
}

# ▶ output account_request_repo_name <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints the GitHub repo (owner/aft-account-request) that CodePipeline ct-aft-account-request watches
output "account_request_repo_name" {
  description = "GitHub repo watched by CodePipeline ct-aft-account-request."
  value       = module.aft.account_request_repo_name
}

# ▶ output aft_primary_backend_bucket_id <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints AFT's own state bucket for its pipelines (must be emptied before terraform destroy)
output "aft_primary_backend_bucket_id" {
  description = "AFT's own Terraform state bucket for its pipelines (empty it before destroy)."
  value       = module.aft.aft_primary_backend_bucket_id
}

# ▶ output aft_secondary_backend_bucket_id <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints the us-west-2 replica of AFT's state bucket (must be emptied before terraform destroy)
output "aft_secondary_backend_bucket_id" {
  description = "Replica of the AFT state bucket in tf_backend_secondary_region (empty it before destroy)."
  value       = module.aft.aft_secondary_backend_bucket_id
}

# ▶ output aft_sns_topic_arn <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints the AFT notifications SNS topic; subscribe an email to follow account vending
output "aft_sns_topic_arn" {
  description = "AFT notifications topic (subscribe an email to follow vending)."
  value       = module.aft.aft_sns_topic_arn
}

# ▶ output aft_failure_sns_topic_arn <- module.aft -> read by: you (terraform output) / the guide
#   ↳ prints the AFT failure notifications SNS topic; subscribe an email to hear about failed requests
output "aft_failure_sns_topic_arn" {
  description = "AFT failure notifications topic."
  value       = module.aft.aft_failure_sns_topic_arn
}
