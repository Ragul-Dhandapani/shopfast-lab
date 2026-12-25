# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 7/10
# The shared secret CloudFront adds as X-Origin-Verify and the app checks.
# Generated once here; read by every cell root (k8s Secret) and by 04-router
# (origin custom header) through terraform_remote_state. Lab-grade: it lives
# in state. Prod alternative: CloudFront VPC origins + internal ALBs.
# ▶ 16/26 no deps -> ★ random_password.origin_verify -> next 17: cloudwatch_event_bus.central (events.tf)  | output: origin_verify_secret
#   ↳ generates the X-Origin-Verify secret; CloudFront sends it, the app rejects requests without it
resource "random_password" "origin_verify" {
  length  = 40
  special = false
}
