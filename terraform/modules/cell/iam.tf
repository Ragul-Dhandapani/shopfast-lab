data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

# --- orders-api: may read exactly one secret ---------------------------------
resource "aws_iam_role" "orders_api" {
  name               = "orders-api-${var.cell_name}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

resource "aws_iam_role_policy" "orders_api" {
  name = "read-db-secret"
  role = aws_iam_role.orders_api.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [{
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = local.db_secret_arn
      }],
      # O1: OrderPlaced events (source shopfast.orders) to the cell's default bus.
      var.enable_events ? [{
        Effect   = "Allow"
        Action   = ["events:PutEvents"]
        Resource = "arn:aws:events:us-east-1:${data.aws_caller_identity.current.account_id}:event-bus/default"
      }] : [],
    )
  })
}

# Pod Identity: no SA annotation needed; any pod using SA orders/orders-api
# gets this role. The SA itself is created by Argo CD from deploy/base.
resource "aws_eks_pod_identity_association" "orders_api" {
  cluster_name    = module.eks.cluster_name
  namespace       = "orders"
  service_account = "orders-api"
  role_arn        = aws_iam_role.orders_api.arn
}

# --- CloudWatch agent / Fluent Bit (add-on) ----------------------------------
resource "aws_iam_role" "cloudwatch_agent" {
  name               = "cloudwatch-agent-${var.cell_name}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  for_each = toset([
    "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy",
    "arn:aws:iam::aws:policy/AWSXrayWriteOnlyAccess",
  ])
  role       = aws_iam_role.cloudwatch_agent.name
  policy_arn = each.value
}
