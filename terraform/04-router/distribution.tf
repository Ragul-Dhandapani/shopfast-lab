data "terraform_remote_state" "cell" {
  for_each = var.create_distribution ? toset(var.cells) : toset([])
  backend  = "s3"
  config = {
    bucket = var.state_bucket
    key    = "cells/${each.key}.tfstate"
    region = "us-east-1"
  }
}

data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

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
