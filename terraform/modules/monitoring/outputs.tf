output "alerts_topic_arn" {
  description = "SNS topic with platform alarms"
  value       = aws_sns_topic.ops.arn
}

output "alarm_names" {
  description = "Names of all platform alarms"
  value       = [for a in aws_cloudwatch_metric_alarm.lambda_errors : a.alarm_name]
}
