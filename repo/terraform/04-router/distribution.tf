# 📂 Folder step 4 of 6: 04-router = router account: KVS + function first; distribution after cells have ALBs · read files: versions.tf -> variables.tf -> kvs.tf -> directory.tf -> distribution.tf -> function.tf -> outputs.tf · this is file 5/7
# ▶ 6/14 no deps -> ★ data.terraform_remote_state.cell (reads 03-cells/live/<cell> outputs) -> next 7: data.cloudfront_cache_policy.disabled  | feeds: cloudfront_distribution.router
#   ↳ reads each cell's state to get its ALB DNS name (the origin)
data "terraform_remote_state" "cell" {
  for_each = var.create_distribution ? toset(var.cells) : toset([])
  backend  = "s3"
  config = {
    bucket = var.state_bucket
    key    = "cells/${each.key}.tfstate"
    region = "us-east-1"
  }
}

# ▶ 7/14 no deps -> ★ data.cloudfront_cache_policy.disabled -> next 8: cloudfront_origin_request_policy.router  | feeds: cloudfront_distribution.router
#   ↳ AWS managed 'CachingDisabled' policy: it's an API, nothing is cached
data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

# ▶ 8/14 no deps -> ★ cloudfront_origin_request_policy.router -> next 9: locals(cell_map, kvs_seed) (kvs.tf)  | feeds: cloudfront_distribution.router
#   ↳ forwards all query strings + x-customer-id header to the cell
resource "aws_cloudfront_origin_request_policy" "router" {
  name    = "shopfast-lab-router-orp"
  comment = "all query strings + x-customer-id to the cell"

  query_strings_config {
    query_string_behavior = "all"
  }
  headers_config {
    header_behavior = "whitelist"
    headers {
      items = ["x-customer-id"]
    }
  }
  cookies_config {
    cookie_behavior = "none"
  }
}

# ▶ 14/14 data.terraform_remote_state.shared, data.terraform_remote_state.cell, data.cloudfront_cache_policy.disabled +2 more -> ★ cloudfront_distribution.router -> last block, then outputs.tf  | output: cloudfront_domain
#   ↳ the CloudFront distribution: one origin per cell (named = cell) with the X-Origin-Verify header + the function
resource "aws_cloudfront_distribution" "router" {
  count = var.create_distribution ? 1 : 0

  enabled         = true
  comment         = "shopfast-lab cell router"
  price_class     = "PriceClass_100"
  is_ipv6_enabled = true

  dynamic "origin" {
    for_each = data.terraform_remote_state.cell
    content {
      origin_id   = origin.key # == cell name, used by selectRequestOriginById
      domain_name = origin.value.outputs.alb_dns_name

      custom_origin_config {
        http_port              = 80
        https_port             = 443
        origin_protocol_policy = "http-only" # lab: ALB listens on 80 only
        origin_ssl_protocols   = ["TLSv1.2"]
      }

      # Proves to the cell that the request came through CloudFront.
      custom_header {
        name  = "X-Origin-Verify"
        value = data.terraform_remote_state.shared.outputs.origin_verify_secret
      }
    }
  }

  default_cache_behavior {
    # Placeholder target; the function overrides the origin per request.
    target_origin_id         = var.cells[0]
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = aws_cloudfront_origin_request_policy.router.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.cell_router.arn
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  lifecycle {
    precondition {
      condition     = alltrue([for c in data.terraform_remote_state.cell : c.outputs.alb_dns_name != null])
      error_message = "A cell has no ALB yet: wait for Argo CD to sync its Ingress, re-apply that cell root, then retry."
    }
  }
}
