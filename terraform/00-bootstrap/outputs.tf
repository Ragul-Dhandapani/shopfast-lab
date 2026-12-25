output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

# `terraform output -raw backend_hcl > ../backend.hcl` - every other root runs
# `terraform init -backend-config=<path>/backend.hcl`.
output "backend_hcl" {
  value = <<-EOT
    bucket       = "${aws_s3_bucket.state.bucket}"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  EOT
}
