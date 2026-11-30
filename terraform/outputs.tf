output "project_name" {
  description = "Project name"
  value       = var.project_name
}

output "environment" {
  description = "Current environment"
  value       = var.environment
}

output "instance_id" {
  description = "Demo app EC2 instance (connect with: aws ssm start-session --target <id>)"
  value       = module.compute.instance_id
}

output "instance_public_ip" {
  description = "Public IP of the demo app (Elastic IP, does not change)"
  value       = module.network.app_public_ip
}

output "app_url" {
  description = "Demo app URL"
  value       = var.enable_ec2 ? "http://${module.network.app_public_ip}:${var.app_port}" : null
}

output "subnet_id" {
  description = "Public subnet"
  value       = module.network.public_subnet_id
}

output "security_group_id" {
  description = "Security group of the demo app"
  value       = module.network.app_security_group_id
}

output "ec2_role_name" {
  description = "IAM role of the demo app instance"
  value       = module.compute.role_name
}

output "incidents_table_name" {
  description = "DynamoDB table with incident history"
  value       = module.database.table_names["incidents"]
}


output "incidents_table_arn" {
  description = "DynamoDB table ARN (for Lambda IAM policies)"
  value       = module.database.table_arns["incidents"]
}

output "register_url" {
  description = "POST: site gets a server key and the install command (-> #4)"
  value       = local.register_url
}

output "ingest_url" {
  description = "POST: agent sends metrics, header X-Kezekshi-Key (-> #2, #3)"
  value       = local.ingest_url
}

output "agent_install_url" {
  description = "Public agent installer: curl -sSL <url> | sudo bash -s -- --key KEY --name NAME"
  value       = local.agent_install_url
}

output "servers_table_name" {
  description = "DynamoDB table with connected servers"
  value       = module.database.table_names["servers"]
}

output "site_url" {
  description = "Kezekshi website (HTTPS)"
  value       = module.site.url
}

output "account_api_url" {
  description = "Account API (/me/*), needs a Cognito JWT"
  value       = local.account_api_url
}

output "cognito_client_id" {
  description = "Cognito app client of the website"
  value       = aws_cognito_user_pool_client.site.id
}

output "api_url" {
  description = "API for the dashboard (GET /incidents)"
  value       = aws_lambda_function_url.api.function_url
}

output "dataset_bucket" {
  description = "Private bucket with the ShopSim dataset for ML"
  value       = aws_s3_bucket.dataset.bucket
}

output "vpc_id" {
  description = "VPC of the demo server"
  value       = module.network.vpc_id
}

output "ops_alerts_topic_arn" {
  description = "SNS topic with platform alarms (Lambda errors)"
  value       = module.monitoring.alerts_topic_arn
}

output "telegram_token_parameter" {
  description = "SSM parameter with the Telegram bot token"
  value       = aws_ssm_parameter.telegram_bot_token.name
}
