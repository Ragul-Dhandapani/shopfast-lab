# CloudWatch cross-account observability: this account is the MONITORING
# account (sink). Each cell creates an aws_oam_link to it (modules/cell).
resource "aws_oam_sink" "this" {
  name = "shopfast-lab-sink"
}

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
