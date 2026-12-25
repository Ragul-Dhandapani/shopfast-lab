# In ONE cell account: rule on the default bus forwards OrderPlaced to the
# central bus in shopfast-lab-shared. Cross-account bus targets need a role.
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

variable "cell" {
  type = string
}

variable "central_bus_arn" {
  type = string
}

resource "aws_cloudwatch_event_rule" "orders" {
  name           = "shopfast-lab-orders-to-central"
  event_bus_name = "default"
  event_pattern = jsonencode({
    source        = ["shopfast.orders"]
    "detail-type" = ["OrderPlaced"]
  })
}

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

resource "aws_cloudwatch_event_target" "central" {
  rule           = aws_cloudwatch_event_rule.orders.name
  event_bus_name = "default"
  arn            = var.central_bus_arn
  role_arn       = aws_iam_role.forward.arn
}
