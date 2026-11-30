variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "eu-north-1"
}

variable "project_name" {
  description = "Project name used in resource names and tags"
  type        = string
  default     = "ai-oncall-engineer"
}

variable "environment" {
  description = "Environment name (dev or prod), see envs/README.md"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "enable_ec2" {
  description = "Create the EC2 demo app (the only part that costs money while running)"
  type        = bool
  default     = true
}

variable "keep_demo_ip" {
  description = "Keep the demo server Elastic IP even when enable_ec2 = false (false in prod)"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "EC2 instance type for the demo app"
  type        = string
  default     = "t3.micro"
}

variable "app_port" {
  description = "Port the demo app listens on"
  type        = number
  default     = 8080
}

# Secrets: set them in envs/<env>.tfvars (not in git) or as TF_VAR_* env variables.
# The bot token is stored in SSM Parameter Store (SecureString), see main.tf.
variable "telegram_bot_token" {
  description = "Telegram bot token for incident messages"
  type        = string
  sensitive   = true
}

variable "telegram_chat_id" {
  description = "Telegram chat that receives incident messages"
  type        = string
}

variable "alert_emails" {
  description = "Emails subscribed to incident alerts (SNS)"
  type        = list(string)
  default     = []
}

variable "alarm_prefix" {
  description = "Alarm name prefix; the EventBridge rule only catches these alarms"
  type        = string
  default     = "ai-oncall-engineer-"
}

variable "root_disk_device" {
  description = "Root disk name in the CWAgent metric (nvme0n1p1 for t3/t4g)"
  type        = string
  default     = "nvme0n1p1"
}

variable "app_allowed_cidr" {
  description = "Who can open the demo app in a browser"
  type        = string
  default     = "0.0.0.0/0"
}

variable "site_allowed_origins" {
  description = "Sites allowed to call /register from the browser (CORS)"
  type        = list(string)
  default     = ["*"]
}

variable "servers_metrics_namespace" {
  description = "CloudWatch namespace for metrics sent by agents on connected servers"
  type        = string
  default     = "Kezekshi"
}

variable "app_running" {
  description = "Demo server state: true = running, false = stopped (keeps disk, agent and IP; see scripts/demo-down)"
  type        = bool
  default     = true
}

variable "auto_fix" {
  description = "Let incident-analyzer run /fix on the demo server when an alarm fires (keep false while ShopSim collects the dataset)"
  type        = bool
  default     = false
}

variable "demo_server_id" {
  description = "ServerId of the Kezekshi agent on the demo EC2 (auto-fix is allowed only there)"
  type        = string
  default     = ""
}

variable "site_bucket_name" {
  description = "S3 bucket of the Kezekshi website (must be globally unique; change it on a new account)"
  type        = string
  default     = "kezekshi-dashboard-alikhan"
}

variable "ops_alert_emails" {
  description = "Team emails for platform alarms (Lambda errors) and budget alerts"
  type        = list(string)
  default     = []
}

variable "monthly_budget_usd" {
  description = "Monthly AWS budget in USD for the budget alert; 0 = no budget"
  type        = number
  default     = 20
}
