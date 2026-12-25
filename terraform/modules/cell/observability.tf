# This cell account becomes a SOURCE account of the shared monitoring account.
resource "aws_oam_link" "shared" {
  sink_identifier = var.oam_sink_arn
  label_template  = "$AccountName"
  resource_types = [
    "AWS::CloudWatch::Metric",
    "AWS::Logs::LogGroup",
    "AWS::XRay::Trace",
  ]
}
