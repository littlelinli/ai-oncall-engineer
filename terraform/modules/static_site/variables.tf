variable "bucket_name" {
  description = "S3 bucket for the site (globally unique)"
  type        = string
}

variable "source_dir" {
  description = "Folder with the site files; must contain assets/config.js"
  type        = string
}

variable "exclude_files" {
  description = "Files from source_dir that are not uploaded"
  type        = list(string)
  default     = ["README.md"]
}

variable "settings" {
  description = "Addresses written into assets/config.js"
  type = object({
    API_URL           = string
    REGISTER_URL      = string
    ACCOUNT_API_URL   = string
    COGNITO_REGION    = string
    COGNITO_CLIENT_ID = string
  })
}

variable "description" {
  description = "Comment of the CloudFront distribution"
  type        = string
  default     = "Kezekshi website"
}

variable "price_class" {
  description = "CloudFront price class (PriceClass_100 = cheapest edge locations)"
  type        = string
  default     = "PriceClass_100"
}
