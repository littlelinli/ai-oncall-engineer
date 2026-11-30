# Мониторинг самой платформы Kezekshi (не серверов клиентов):
#   ошибки каждой Lambda -> CloudWatch-аларм -> SNS -> почта команды;
#   месячный бюджет AWS -> письмо при 80 % факта и 100 % прогноза.
# Имена алармов начинаются с var.name_prefix, а не с alarm_prefix проекта: правило EventBridge
# ловит только alarm_prefix, поэтому эти алармы не превращаются в «инциденты» клиентов.

resource "aws_sns_topic" "ops" {
  name = "${var.name_prefix}alerts"
}

# Each address gets a confirmation email and must click the link once
resource "aws_sns_topic_subscription" "ops_email" {
  for_each = toset(var.alert_emails)

  topic_arn = aws_sns_topic.ops.arn
  protocol  = "email"
  endpoint  = each.value
}

resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  for_each = toset(var.lambda_function_names)

  alarm_name          = "${var.name_prefix}${each.value}-errors"
  alarm_description   = "Lambda ${each.value} returned errors"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = each.value }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = var.errors_threshold
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.ops.arn]
  ok_actions          = [aws_sns_topic.ops.arn]
}

# Budgets: the first two budgets in an account are free
resource "aws_budgets_budget" "monthly" {
  count = var.monthly_budget_usd > 0 ? 1 : 0

  name         = "${var.name_prefix}monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = length(var.alert_emails) > 0 ? [
      { type = "ACTUAL", threshold = 80 },
      { type = "FORECASTED", threshold = 100 },
    ] : []
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = var.alert_emails
    }
  }
}
