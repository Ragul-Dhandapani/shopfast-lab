# 📂 Folder step 1 of 6: 00-bootstrap = mgmt account: S3 state bucket · read files: versions.tf -> main.tf -> github-terraform-role.tf -> outputs.tf · this is file 4/4
# ▶ output state_bucket <- s3_bucket.state -> read by: you (terraform output) / the guide
#   ↳ the bucket name; export it as TF_VAR_state_bucket for every later folder
output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

# `terraform output -raw backend_hcl > ../backend.hcl` - every other root runs
# `terraform init -backend-config=<path>/backend.hcl`.
# ▶ output backend_hcl <- s3_bucket.state -> read by: you (terraform output) / the guide
#   ↳ ready-made backend settings: save as backend.hcl and pass to 'terraform init -backend-config' everywhere
output "backend_hcl" {
  value = <<-EOT
    bucket       = "${aws_s3_bucket.state.bucket}"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  EOT
}
