output "instance_id" {
  description = "ID of the demo server, null when enabled = false"
  value       = one(aws_instance.app[*].id)
}

output "instance_arns" {
  description = "ARNs of the demo server (empty list when enabled = false)"
  value       = aws_instance.app[*].arn
}

output "role_id" {
  description = "ID of the instance IAM role (to attach extra policies)"
  value       = aws_iam_role.app.id
}

output "role_name" {
  description = "Name of the instance IAM role"
  value       = aws_iam_role.app.name
}
