# 📂 Folder step 4 of 4: aft-account-customizations/sandbox/terraform = repo aft-account-customizations: extras only for accounts whose request names "sandbox" · read files: main.tf · this is file 1/1
# Account customization "sandbox": applied only to accounts whose request sets
# account_customizations_name = "sandbox" (here: shopfast-lab-sbx-1), after the
# global customizations. providers.tf / backend.tf come from the .jinja files
# copied from the official ACCOUNT_TEMPLATE folder.

# Sandboxes may never expose S3 data publicly, whatever a bucket policy says.
# ▶ 1/1 no deps -> ★ s3_account_public_access_block.sandbox -> last block, then outputs.tf
#   ↳ blocks all public S3 access account-wide, only in accounts that ask for the 'sandbox' customization
resource "aws_s3_account_public_access_block" "sandbox" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
