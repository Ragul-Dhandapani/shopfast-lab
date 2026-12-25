# The shared secret CloudFront adds as X-Origin-Verify and the app checks.
# Generated once here; read by every cell root (k8s Secret) and by 04-router
# (origin custom header) through terraform_remote_state. Lab-grade: it lives
# in state. Prod alternative: CloudFront VPC origins + internal ALBs.
resource "random_password" "origin_verify" {
  length  = 40
  special = false
}
