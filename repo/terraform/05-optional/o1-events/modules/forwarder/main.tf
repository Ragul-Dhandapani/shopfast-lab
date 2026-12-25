# 📂 Folder step 6 of 6 (optional module): 05-optional/o1-events/modules/forwarder = called by o1-events/main.tf once per cell · read files: main.tf · this is file 1/1
# In ONE cell account: rule on the default bus forwards OrderPlaced to the
# central bus in shopfast-lab-shared. Cross-account bus targets need a role.
# ▶ setup: Terraform/provider versions -> read first, then the numbered blocks
#   ↳ needs the aws provider (passed in by the caller per cell)
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

# ▶ input var.cell (tfvars/-var/TF_VAR_) -> used by: iam_role.forward
variable "cell" {
  type = string
}

# ▶ input var.central_bus_arn (tfvars/-var/TF_VAR_) -> used by: iam_role_policy.forward, cloudwatch_event_target.central
variable "central_bus_arn" {
  type = string
}

# ▶ 1/4 no deps -> ★ cloudwatch_event_rule.orders -> next 2: iam_role.forward  | feeds: cloudwatch_event_target.central
#   ↳ rule on the cell's default bus matching OrderPlaced events from the app
resource "aws_cloudwatch_event_rule" "orders" {
  name           = "shopfast-lab-orders-to-central"
  event_bus_name = "default"
  event_pattern = jsonencode({
    source        = ["shopfast.orders"]
    "detail-type" = ["OrderPlaced"]
  })
}

# ▶ 2/4 no deps -> ★ iam_role.forward -> next 3: iam_role_policy.forward  | feeds: iam_role_policy.forward, cloudwatch_event_target.central
#   ↳ role EventBridge uses to send events cross-account
resource "aws_iam_role" "forward" {
  name = "shopfast-lab-events-forward-${var.cell}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "events.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# ▶ 3/4 iam_role.forward -> ★ iam_role_policy.forward -> next 4: cloudwatch_event_target.central
#   ↳ allows PutEvents on the central bus only
resource "aws_iam_role_policy" "forward" {
  name = "put-central"
  role = aws_iam_role.forward.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "events:PutEvents"
      Resource = var.central_bus_arn
    }]
  })
}

# ▶ 4/4 cloudwatch_event_rule.orders, iam_role.forward -> ★ cloudwatch_event_target.central -> last block, then outputs.tf
#   ↳ sends matched events to the central bus in the shared account
resource "aws_cloudwatch_event_target" "central" {
  rule           = aws_cloudwatch_event_rule.orders.name
  event_bus_name = "default"
  arn            = var.central_bus_arn
  role_arn       = aws_iam_role.forward.arn
}
