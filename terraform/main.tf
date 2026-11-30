# Корневой модуль Kezekshi: собирает платформу из модулей (modules/*) и связывает их.
#
#   module.network     VPC, подсеть, интернет-шлюз, security group, Elastic IP
#   module.compute     демо-сервер ShopSim на EC2 и его IAM-роль
#   module.database    таблицы DynamoDB
#   module.site        сайт и личный кабинет: S3 + CloudFront (HTTPS)
#   module.monitoring  алармы на ошибки Lambda и месячный бюджет
#
# Логика приложения (Lambda, API Gateway, Cognito, ML и LLM в ECR) лежит рядом
# в отдельных файлах: lambda.tf, accounts.tf, servers_api.tf, predictor.tf, ml.tf, llm.tf и др.
# Перенос ресурсов в модули без пересоздания описан в moved.tf.

locals {
  # The Elastic IP is kept while the demo server is deleted (enable_ec2 = false),
  # unless keep_demo_ip = false (prod has no demo server at all)
  demo_public_ip = var.enable_ec2 || var.keep_demo_ip
}

module "network" {
  source = "./modules/network"

  name             = "incident-demo"
  app_port         = var.app_port
  app_allowed_cidr = var.app_allowed_cidr
  create_eip       = local.demo_public_ip
}

module "compute" {
  source = "./modules/compute"

  name              = "incident-demo-app"
  enabled           = var.enable_ec2
  running           = var.app_running
  instance_type     = var.instance_type
  subnet_id         = module.network.public_subnet_id
  security_group_id = module.network.app_security_group_id
  attach_eip        = local.demo_public_ip
  eip_allocation_id = module.network.app_eip_allocation_id
  # Installs the demo app (systemd, port 8080) and CloudWatch Agent
  user_data = file("${path.module}/../scripts/setup.sh")
}

module "database" {
  source = "./modules/database"

  tables = {
    # Lambda incident-analyzer sets ttl = now + 7 days
    incidents = { name = "incident-demo-incidents", hash_key = "incident_id", ttl_attribute = "ttl" }
    # One item per connected server, key = sha256 of the agent key.
    # /register sets ttl = now + 1 day, the first /ingest removes it
    servers = { name = "incident-demo-servers", hash_key = "key_hash", ttl_attribute = "ttl" }
    # user_id = sub from Cognito; "link#<code>" items for Telegram linking (with ttl)
    users = { name = "kezekshi-users", hash_key = "user_id", ttl_attribute = "ttl" }
    # Forecasts of kezekshi-predictor, one item per server and 5-minute step
    predictions = { name = "kezekshi-predictions", hash_key = "server_id", range_key = "ts", ttl_attribute = "expires_at" }
  }
}

module "site" {
  source = "./modules/static_site"

  bucket_name = var.site_bucket_name
  source_dir  = "${path.module}/../src/dashboard"
  settings = {
    API_URL           = trimsuffix(aws_lambda_function_url.api.function_url, "/")
    REGISTER_URL      = local.register_url
    ACCOUNT_API_URL   = local.account_api_url
    COGNITO_REGION    = var.aws_region
    COGNITO_CLIENT_ID = aws_cognito_user_pool_client.site.id
  }
}

module "monitoring" {
  source = "./modules/monitoring"

  lambda_function_names = [
    aws_lambda_function.incident_analyzer.function_name,
    aws_lambda_function.predictor.function_name,
    aws_lambda_function.ingest.function_name,
    aws_lambda_function.register.function_name,
    aws_lambda_function.account.function_name,
    aws_lambda_function.telegram.function_name,
    aws_lambda_function.api.function_name,
    aws_lambda_function.ml.function_name,
    aws_lambda_function.llm.function_name,
  ]
  alert_emails       = var.ops_alert_emails
  monthly_budget_usd = var.monthly_budget_usd
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# Telegram bot token: SecureString in SSM Parameter Store. Lambdas read it at cold start
# (TELEGRAM_TOKEN_PARAM), so the token is not visible in the Lambda console or its configuration.
resource "aws_ssm_parameter" "telegram_bot_token" {
  name        = "/kezekshi/${var.environment}/telegram-bot-token"
  description = "Telegram bot token for Kezekshi notifications"
  type        = "SecureString"
  value       = var.telegram_bot_token
}

data "aws_iam_policy_document" "read_telegram_token" {
  statement {
    sid       = "ReadTelegramToken"
    actions   = ["ssm:GetParameter"]
    resources = [aws_ssm_parameter.telegram_bot_token.arn]
  }
}

resource "aws_iam_role_policy" "read_telegram_token" {
  for_each = {
    incident_analyzer = aws_iam_role.incident_analyzer.id
    predictor         = aws_iam_role.predictor.id
    account           = aws_iam_role.account.id
    telegram          = aws_iam_role.telegram.id
  }

  name   = "read-telegram-token"
  role   = each.value
  policy = data.aws_iam_policy_document.read_telegram_token.json
}
