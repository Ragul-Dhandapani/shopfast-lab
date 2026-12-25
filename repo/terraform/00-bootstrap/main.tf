# 📂 Folder step 1 of 6: 00-bootstrap = mgmt account: S3 state bucket · read files: versions.tf -> main.tf -> github-terraform-role.tf -> outputs.tf · this is file 2/4
# Runs in the MANAGEMENT account with your own credentials (no assume-role).
# ▶ 1/12 no deps -> ★ data.caller_identity.current -> next 2: locals(bucket_name)  | feeds: locals(bucket_name)
#   ↳ looks up who you are logged in as, to get the management account id (no resource is created)
data "aws_caller_identity" "current" {}

# ▶ 2/12 data.caller_identity.current -> ★ locals(bucket_name) -> next 3: s3_bucket.state  | feeds: s3_bucket.state
#   ↳ builds a globally-unique bucket name by adding the account id: shopfast-lab-tfstate-<account>
locals {
  bucket_name = "shopfast-lab-tfstate-${data.aws_caller_identity.current.account_id}"
  
}

# ▶ 3/12 locals(bucket_name) -> ★ s3_bucket.state -> next 4: s3_bucket_versioning.state  | feeds: s3_bucket_versioning.state, s3_bucket_server_side_encryption_configuration.state, s3_bucket_public_access_block.state +2 more  | output: state_bucket, backend_hcl
#   ↳ creates the S3 bucket that will hold the state files of every other folder (01..05)
resource "aws_s3_bucket" "state" {
  bucket = local.bucket_name

  # Lab convenience: lets `terraform destroy` remove the bucket even though it
  # holds versioned state objects. Remove for anything real.
  force_destroy = true
}

# ▶ 4/12 s3_bucket.state -> ★ s3_bucket_versioning.state -> next 5: s3_bucket_server_side_encryption_configuration.state
#   ↳ keeps old versions of every state file, so a broken apply can be rolled back to the previous state
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# ▶ 5/12 s3_bucket.state -> ★ s3_bucket_server_side_encryption_configuration.state -> next 6: s3_bucket_public_access_block.state
#   ↳ encrypts state at rest (state can contain secrets such as passwords)
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# ▶ 6/12 s3_bucket.state -> ★ s3_bucket_public_access_block.state -> next 7: s3_bucket_ownership_controls.state
#   ↳ blocks every form of public access to the state bucket
resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ▶ 7/12 s3_bucket.state -> ★ s3_bucket_ownership_controls.state -> next 8: iam_openid_connect_provider.github (github-terraform-role.tf)
#   ↳ disables ACLs: the bucket owner owns every object (modern S3 default)
resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# No DynamoDB table: every root uses `use_lockfile = true` (S3-native locking,
# Terraform >= 1.10), which writes a <key>.tflock object next to the state.
