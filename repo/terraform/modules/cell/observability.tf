# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 8/9
# This cell account becomes a SOURCE account of the shared monitoring account.
# ▶ 28/28 no deps -> ★ oam_link.shared -> last block, then outputs.tf  | output: oam_link_arn
#   ↳ links this cell account to the shared sink: shares metrics, logs, traces read-only
resource "aws_oam_link" "shared" {
  sink_identifier = var.oam_sink_arn
  label_template  = "$AccountName"
  resource_types = [
    "AWS::CloudWatch::Metric",
    "AWS::Logs::LogGroup",
    "AWS::XRay::Trace",
  ]
}
