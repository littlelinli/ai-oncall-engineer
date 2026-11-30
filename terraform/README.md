# Terraform: инфраструктура Kezekshi

Вся инфраструктура описана здесь. State хранится в S3 (бакет создаётся один раз из `bootstrap/`),
блокировка через lockfile в том же бакете, шифрование включено.

## Структура

```
terraform/
├── main.tf            сборка модулей, токен Telegram в SSM
├── variables.tf       входные переменные корня
├── outputs.tf         адреса сайта, API, ID ресурсов
├── providers.tf       провайдер AWS и backend S3
├── moved.tf           перенос старых ресурсов в модули без пересоздания
├── envs/              dev и prod: *.tfvars.example и *.backend.hcl (см. envs/README.md)
├── bootstrap/         бакет для state (один раз на аккаунт)
├── modules/
│   ├── network/       VPC, подсеть, интернет-шлюз, security group, Elastic IP
│   ├── compute/       демо-сервер ShopSim (EC2) и его IAM-роль
│   ├── database/      таблицы DynamoDB
│   ├── static_site/   сайт: S3 + CloudFront (HTTPS)
│   └── monitoring/    алармы на ошибки Lambda, SNS, месячный бюджет
└── *.tf               логика приложения: Lambda, API Gateway, Cognito, ML и LLM
```

## Модули

| Модуль | Что создаёт | Входы | Выходы |
|---|---|---|---|
| `network` | VPC, публичная подсеть, интернет-шлюз, таблица маршрутов, security group, Elastic IP | `name`, `vpc_cidr`, `public_subnet_cidr`, `app_port`, `app_allowed_cidr`, `create_eip` | `vpc_id`, `public_subnet_id`, `app_security_group_id`, `app_eip_allocation_id`, `app_public_ip` |
| `compute` | EC2 (Amazon Linux 2023, gp3), IAM-роль и instance profile (SSM, CloudWatch Agent), состояние запущен/остановлен, привязка EIP | `name`, `enabled`, `running`, `instance_type`, `root_volume_gb`, `subnet_id`, `security_group_id`, `attach_eip`, `eip_allocation_id`, `user_data` | `instance_id`, `instance_arns`, `role_id`, `role_name` |
| `database` | таблицы DynamoDB on-demand с TTL, по одной на элемент `tables` | `tables` (имя, hash/range key, TTL) | `table_names`, `table_arns` |
| `static_site` | S3 website, публичная политика на чтение, загрузка файлов с подстановкой адресов в `config.js`, CloudFront с HTTPS | `bucket_name`, `source_dir`, `exclude_files`, `settings`, `description`, `price_class` | `url`, `bucket`, `distribution_id` |
| `monitoring` | аларм `Errors >= 1 за 5 минут` на каждую Lambda, SNS-топик для команды, AWS Budget (80 % факта, 100 % прогноза) | `lambda_function_names`, `alert_emails`, `errors_threshold`, `monthly_budget_usd`, `name_prefix` | `alerts_topic_arn`, `alarm_names` |

Модули не знают про конкретный проект: например, `database` создаёт любые таблицы по описанию,
а `monitoring` следит за любым списком Lambda.

## Запуск (AWS CloudShell)

```bash
cd terraform
cp envs/dev.tfvars.example envs/dev.tfvars   # один раз, вписать токен бота и почты
terraform init
terraform plan  -var-file=envs/dev.tfvars
terraform apply -var-file=envs/dev.tfvars
```

Для сборки образов `kezekshi-ml` и `kezekshi-llm` нужен Docker (в CloudShell есть).
Как запускать prod: `envs/README.md`.

## Секреты

Токен Telegram-бота передаётся только через `envs/*.tfvars` (не в git) и хранится
в SSM Parameter Store как SecureString (`/kezekshi/<env>/telegram-bot-token`).
Lambda читают его при холодном старте по имени из `TELEGRAM_TOKEN_PARAM`, в настройках
Lambda самого токена нет. Каждой Lambda с ботом выдано право `ssm:GetParameter` только на этот параметр.
