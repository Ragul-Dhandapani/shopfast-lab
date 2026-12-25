# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 8/10
# Optional chapter O1: central bus that every cell's default bus forwards
# OrderPlaced events to; a rule here writes them into one log group = the
# "merged read-only view". The per-cell forwarding rules live in
# 05-optional/o1-events.

# ▶ 17/26 no deps -> ★ cloudwatch_event_bus.central -> next 18: cloudwatch_event_bus_policy.central  | feeds: cloudwatch_event_bus_policy.central, cloudwatch_event_rule.all_orders, cloudwatch_event_target.all_orders  | output: central_bus_arn
#   ↳ optional O1: central event bus that collects OrderPlaced events from every cell
resource "aws_cloudwatch_event_bus" "central" {
  count = var.enable_central_bus ? 1 : 0
  name  = "shopfast-lab-central"
}

# ▶ 18/26 locals(org_id, shared_account_id), cloudwatch_event_bus.central -> ★ cloudwatch_event_bus_policy.central -> next 19: cloudwatch_log_group.orders_all_cells
#   ↳ optional O1: lets accounts in our Organization put events onto the central bus
resource "aws_cloudwatch_event_bus_policy" "central" {
  count          = var.enable_central_bus ? 1 : 0
  event_bus_name = aws_cloudwatch_event_bus.central[0].name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "OrgPutEvents"
      Effect    = "Allow"
      Principal = "*"
      Action    = "events:PutEvents"
      Resource  = aws_cloudwatch_event_bus.central[0].arn
      Condition = { StringEquals = { "aws:PrincipalOrgID" = local.org_id } }
    }]
  })
}

# ▶ 19/26 no deps -> ★ cloudwatch_log_group.orders_all_cells -> next 20: cloudwatch_log_resource_policy.events  | feeds: cloudwatch_log_resource_policy.events, cloudwatch_event_target.all_orders
#   ↳ optional O1: log group holding the merged order events of all cells (7-day retention)
resource "aws_cloudwatch_log_group" "orders_all_cells" {
  count             = var.enable_central_bus ? 1 : 0
  name              = "/shopfast-lab/orders-all-cells"
  retention_in_days = 7
}

# EventBridge needs a CloudWatch Logs *resource policy* to write to the group.
# ▶ 20/26 cloudwatch_log_group.orders_all_cells -> ★ cloudwatch_log_resource_policy.events -> next 21: cloudwatch_event_rule.all_orders
#   ↳ optional O1: allows EventBridge to write into that log group
resource "aws_cloudwatch_log_resource_policy" "events" {
  count       = var.enable_central_bus ? 1 : 0
  policy_name = "shopfast-lab-events-to-logs"
  policy_document = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = ["events.amazonaws.com", "delivery.logs.amazonaws.com"] }
      Action    = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource  = "${aws_cloudwatch_log_group.orders_all_cells[0].arn}:*"
    }]
  })
}

# ▶ 21/26 cloudwatch_event_bus.central -> ★ cloudwatch_event_rule.all_orders -> next 22: cloudwatch_event_target.all_orders  | feeds: cloudwatch_event_target.all_orders
#   ↳ optional O1: rule on the central bus that matches every OrderPlaced event
resource "aws_cloudwatch_event_rule" "all_orders" {
  count          = var.enable_central_bus ? 1 : 0
  name           = "shopfast-lab-orders-to-logs"
  event_bus_name = aws_cloudwatch_event_bus.central[0].name
  event_pattern  = jsonencode({ "detail-type" = ["OrderPlaced"] })
}

# ▶ 22/26 cloudwatch_event_bus.central, cloudwatch_log_group.orders_all_cells, cloudwatch_event_rule.all_orders -> ★ cloudwatch_event_target.all_orders -> next 23: data.terraform_remote_state.cell (observability.tf)
#   ↳ optional O1: sends the matched events to the merged log group
resource "aws_cloudwatch_event_target" "all_orders" {
  count          = var.enable_central_bus ? 1 : 0
  rule           = aws_cloudwatch_event_rule.all_orders[0].name
  event_bus_name = aws_cloudwatch_event_bus.central[0].name
  arn            = aws_cloudwatch_log_group.orders_all_cells[0].arn
}
