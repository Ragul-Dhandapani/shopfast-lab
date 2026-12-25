# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 6/10
# CloudWatch cross-account observability: this account is the MONITORING
# account (sink). Each cell creates an aws_oam_link to it (modules/cell).
# ▶ 14/26 no deps -> ★ oam_sink.this -> next 15: oam_sink_policy.this  | feeds: oam_sink_policy.this  | output: oam_sink_arn
#   ↳ CloudWatch cross-account sink: the 'control room' that receives metrics/logs/traces from every cell
resource "aws_oam_sink" "this" {
  name = "shopfast-lab-sink"
}

# ▶ 15/26 locals(org_id, shared_account_id), oam_sink.this -> ★ oam_sink_policy.this -> next 16: random_password.origin_verify (origin-verify.tf)
#   ↳ lets accounts in our Organization link to the sink (each cell then creates its link)
resource "aws_oam_sink_policy" "this" {
  sink_identifier = aws_oam_sink.this.arn
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = "*"
      Action    = ["oam:CreateLink", "oam:UpdateLink"]
      Resource  = "*"
      Condition = {
        StringEquals = { "aws:PrincipalOrgID" = local.org_id }
        "ForAllValues:StringEquals" = {
          "oam:ResourceTypes" = [
            "AWS::CloudWatch::Metric",
            "AWS::Logs::LogGroup",
            "AWS::XRay::Trace",
          ]
        }
      }
    }]
  })
}
