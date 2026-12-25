# 📂 Folder step 3 of 6: 02-shared = shared account: ECR, GitHub OIDC, SNS, OAM sink, origin secret · read files: versions.tf -> variables.tf -> ecr.tf -> github-oidc.tf -> alerts.tf -> oam.tf -> origin-verify.tf -> events.tf -> observability.tf -> outputs.tf · this is file 9/10
# Dashboard + alarms live in the monitoring account and query source-account
# metrics by accountId (made possible by the OAM links). Fed from each cell's
# remote state once var.observed_cells is filled in (chapter 10).

# ▶ 23/26 no deps -> ★ data.terraform_remote_state.cell (reads 03-cells/live/<cell> outputs) -> next 24: locals(cells, cells_with_alb)  | feeds: locals(cells, cells_with_alb)
#   ↳ reads each cell's state (account id, ALB) for the cells listed in observed_cells
data "terraform_remote_state" "cell" {
  for_each = toset(var.observed_cells)
  backend  = "s3"
  config = {
    bucket = var.state_bucket
    key    = "cells/${each.key}.tfstate"
    region = "us-east-1"
  }
}

# ▶ 24/26 data.terraform_remote_state.cell -> ★ locals(cells, cells_with_alb) -> next 25: cloudwatch_dashboard.cells  | feeds: cloudwatch_dashboard.cells, cloudwatch_metric_alarm.alb_5xx
#   ↳ reshapes the cell outputs; keeps only cells whose ALB exists, for the dashboard and alarms
locals {
  cells = {
    for name, s in data.terraform_remote_state.cell : name => {
      account_id     = s.outputs.account_id
      env            = s.outputs.env
      cluster_name   = s.outputs.cluster_name
      alb_arn_suffix = s.outputs.alb_arn_suffix # null until the cell was re-applied after its ALB exists
    }
  }
  cells_with_alb = { for k, c in local.cells : k => c if c.alb_arn_suffix != null }
}

# ▶ 25/26 locals(cells, cells_with_alb) -> ★ cloudwatch_dashboard.cells -> next 26: cloudwatch_metric_alarm.alb_5xx
#   ↳ dashboard 'shopfast-lab-cells': 5xx, requests, CPU, memory, one line per cell
resource "aws_cloudwatch_dashboard" "cells" {
  count          = length(local.cells) > 0 ? 1 : 0
  dashboard_name = "shopfast-lab-cells"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title  = "ALB target 5xx per cell"
          region = "us-east-1", stat = "Sum", period = 60, view = "timeSeries"
          metrics = [for k, c in local.cells_with_alb :
            ["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", c.alb_arn_suffix, { accountId = c.account_id, label = k }]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title  = "ALB request count per cell"
          region = "us-east-1", stat = "Sum", period = 60, view = "timeSeries"
          metrics = [for k, c in local.cells_with_alb :
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", c.alb_arn_suffix, { accountId = c.account_id, label = k }]
          ]
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 12, height = 6
        properties = {
          title  = "orders pods CPU % per cell"
          region = "us-east-1", stat = "Average", period = 60, view = "timeSeries"
          metrics = [for k, c in local.cells :
            ["ContainerInsights", "pod_cpu_utilization", "ClusterName", c.cluster_name, "Namespace", "orders", { accountId = c.account_id, label = k }]
          ]
        }
      },
      {
        type = "metric", x = 12, y = 6, width = 12, height = 6
        properties = {
          title  = "orders pods memory % per cell"
          region = "us-east-1", stat = "Average", period = 60, view = "timeSeries"
          metrics = [for k, c in local.cells :
            ["ContainerInsights", "pod_memory_utilization", "ClusterName", c.cluster_name, "Namespace", "orders", { accountId = c.account_id, label = k }]
          ]
        }
      },
    ]
  })
}

# One alarm per PROD cell: target 5xx > 5 in 5 minutes -> SNS email.
# ▶ 26/26 sns_topic.alerts, locals(cells, cells_with_alb) -> ★ cloudwatch_metric_alarm.alb_5xx -> last block, then outputs.tf
#   ↳ one alarm per PROD cell: ALB 5xx > 5 in 5 min -> email via the SNS topic
resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  for_each = { for k, c in local.cells_with_alb : k => c if c.env == "prd" }

  alarm_name          = "shopfast-lab-${each.key}-alb-5xx"
  alarm_description   = "ALB HTTPCode_Target_5XX_Count > 5 in 5 min in ${each.key}"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 5
  evaluation_periods  = 1
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  # metric_query (not metric_name) because only queries can carry account_id,
  # i.e. alarm here on a metric that lives in the cell account.
  metric_query {
    id          = "m1"
    account_id  = each.value.account_id
    return_data = true
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HTTPCode_Target_5XX_Count"
      dimensions  = { LoadBalancer = each.value.alb_arn_suffix }
      period      = 300
      stat        = "Sum"
    }
  }
}
