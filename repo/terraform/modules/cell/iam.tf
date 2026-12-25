# 📂 Folder step 5 of 6 (module): modules/cell = the cell recipe; called by 03-cells/live/<cell>/main.tf · read files: versions.tf -> variables.tf -> vpc.tf -> eks.tf -> iam.tf -> rds.tf -> kubernetes.tf -> observability.tf -> outputs.tf · this is file 5/9
# ▶ 5/28 no deps -> ★ data.iam_policy_document.pod_identity_trust -> next 6: iam_role.orders_api  | feeds: iam_role.orders_api, iam_role.cloudwatch_agent
#   ↳ trust policy: only EKS Pod Identity (pods.eks.amazonaws.com) may assume these roles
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
# ▶ 6/28 data.iam_policy_document.pod_identity_trust -> ★ iam_role.orders_api -> next 7: iam_role.cloudwatch_agent  | feeds: eks_pod_identity_association.orders_api, iam_role_policy.orders_api  | output: orders_api_role_arn
#   ↳ IAM role for the orders-api pods (orders-api-<cell>)
resource "aws_iam_role" "orders_api" {
  name               = "orders-api-${var.cell_name}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

# ▶ 19/28 data.caller_identity.current, iam_role.orders_api, locals(db_secret_arn) -> ★ iam_role_policy.orders_api -> next 20: kubernetes_namespace_v1.orders (kubernetes.tf)
#   ↳ lets the pod read ONLY this cell's DB secret (+ put events if O1 is on)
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
# ▶ 9/28 iam_role.orders_api, module.eks -> ★ eks_pod_identity_association.orders_api -> next 10: iam_role_policy_attachment.cloudwatch_agent  | feeds: helm_release.cell_bootstrap
#   ↳ links k8s service account orders/orders-api -> that IAM role (the pod gets AWS creds automatically)
resource "aws_eks_pod_identity_association" "orders_api" {
  cluster_name    = module.eks.cluster_name
  namespace       = "orders"
  service_account = "orders-api"
  role_arn        = aws_iam_role.orders_api.arn
}

# --- CloudWatch agent / Fluent Bit (add-on) ----------------------------------
# ▶ 7/28 data.iam_policy_document.pod_identity_trust -> ★ iam_role.cloudwatch_agent -> next 8: module.eks (eks.tf)  | feeds: module.eks, iam_role_policy_attachment.cloudwatch_agent
#   ↳ IAM role for the CloudWatch agent add-on (Container Insights)
resource "aws_iam_role" "cloudwatch_agent" {
  name               = "cloudwatch-agent-${var.cell_name}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

# ▶ 10/28 iam_role.cloudwatch_agent -> ★ iam_role_policy_attachment.cloudwatch_agent -> next 11: db_subnet_group.orders (rds.tf)
#   ↳ gives the agent permission to write metrics/logs and X-Ray traces
resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  for_each = toset([
    "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy",
    "arn:aws:iam::aws:policy/AWSXrayWriteOnlyAccess",
  ])
  role       = aws_iam_role.cloudwatch_agent.name
  policy_arn = each.value
}
