variable "name_prefix" {
  description = "Prefix of alarm, topic and budget names; must differ from the project alarm_prefix"
  type        = string
  default     = "kezekshi-ops-"
}

variable "lambda_function_names" {
  description = "Lambda functions to watch"
  type        = list(string)
}

variable "errors_threshold" {
  description = "Errors in 5 minutes that raise the alarm"
  type        = number
  default     = 1
}

variable "alert_emails" {
  description = "Team emails for platform alarms and budget alerts"
  type        = list(string)
  default     = []
}

variable "monthly_budget_usd" {
  description = "Monthly AWS cost limit in USD; 0 = no budget"
  type        = number
  default     = 20
}
