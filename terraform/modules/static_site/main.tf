# Статический сайт: S3 (website hosting) и CloudFront с HTTPS перед ним.
# Адреса из var.settings подставляются в assets/config.js при загрузке, поэтому
# на новом аккаунте сайт сразу смотрит на новые API.

locals {
  files = [for f in fileset(var.source_dir, "**") : f if !contains(var.exclude_files, f)]
  types = {
    html = "text/html; charset=utf-8"
    css  = "text/css; charset=utf-8"
    js   = "application/javascript; charset=utf-8"
    svg  = "image/svg+xml"
    png  = "image/png"
    ico  = "image/x-icon"
    json = "application/json"
  }
  config_path = "assets/config.js"
  config_raw  = file("${var.source_dir}/${local.config_path}")
  config = replace(replace(replace(replace(replace(local.config_raw,
    "/API_URL: \"[^\"]*\"/", "API_URL: \"${var.settings.API_URL}\""),
    "/REGISTER_URL: \"[^\"]*\"/", "REGISTER_URL: \"${var.settings.REGISTER_URL}\""),
    "/ACCOUNT_API_URL: \"[^\"]*\"/", "ACCOUNT_API_URL: \"${var.settings.ACCOUNT_API_URL}\""),
    "/COGNITO_REGION: \"[^\"]*\"/", "COGNITO_REGION: \"${var.settings.COGNITO_REGION}\""),
  "/COGNITO_CLIENT_ID: \"[^\"]*\"/", "COGNITO_CLIENT_ID: \"${var.settings.COGNITO_CLIENT_ID}\"")
}

resource "aws_s3_bucket" "site" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_website_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  index_document {
    suffix = "index.html"
  }
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false
  restrict_public_buckets = false
}

data "aws_iam_policy_document" "site_public" {
  statement {
    sid       = "PublicRead"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.site.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket     = aws_s3_bucket.site.id
  policy     = data.aws_iam_policy_document.site_public.json
  depends_on = [aws_s3_bucket_public_access_block.site]
}

resource "aws_s3_object" "site" {
  for_each      = toset(local.files)
  bucket        = aws_s3_bucket.site.id
  key           = each.value
  content       = each.value == local.config_path ? local.config : null
  source        = each.value == local.config_path ? null : "${var.source_dir}/${each.value}"
  etag          = each.value == local.config_path ? md5(local.config) : filemd5("${var.source_dir}/${each.value}")
  content_type  = lookup(local.types, reverse(split(".", each.value))[0], "application/octet-stream")
  cache_control = "no-cache"
}

# ---------- HTTPS: CloudFront перед сайтом ----------

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  comment             = var.description
  default_root_object = "index.html"
  price_class         = var.price_class

  origin {
    origin_id   = "s3-website"
    domain_name = aws_s3_bucket_website_configuration.site.website_endpoint
    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only" # S3 website endpoint умеет только http
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "s3-website"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    # Managed-CachingDisabled: изменения сайта видны сразу, без сброса кэша
    cache_policy_id = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}
