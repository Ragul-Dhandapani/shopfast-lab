# Optional chapter O1: central bus that every cell's default bus forwards
# OrderPlaced events to; a rule here writes them into one log group = the
# "merged read-only view". The per-cell forwarding rules live in
# 05-optional/o1-events.

resource "aws_cloudwatch_event_bus" "central" {
  count = var.enable_central_bus ? 1 : 0
  name  = "shopfast-lab-central"
}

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

resource "aws_cloudwatch_log_group" "orders_all_cells" {
  count             = var.enable_central_bus ? 1 : 0
  name              = "/shopfast-lab/orders-all-cells"
  retention_in_days = 7
}

# EventBridge needs a CloudWatch Logs *resource policy* to write to the group.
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

resource "aws_cloudwatch_event_rule" "all_orders" {
  count          = var.enable_central_bus ? 1 : 0
  name           = "shopfast-lab-orders-to-logs"
  event_bus_name = aws_cloudwatch_event_bus.central[0].name
  event_pattern  = jsonencode({ "detail-type" = ["OrderPlaced"] })
}

resource "aws_cloudwatch_event_target" "all_orders" {
  count          = var.enable_central_bus ? 1 : 0
  rule           = aws_cloudwatch_event_rule.all_orders[0].name
  event_bus_name = aws_cloudwatch_event_bus.central[0].name
  arn            = aws_cloudwatch_log_group.orders_all_cells[0].arn
}
