# Переезд на новый аккаунт AWS (prod)

Вся инфраструктура описана в `terraform/`, поэтому новый аккаунт поднимается теми же командами.
Новый аккаунт оформлен как окружение **prod** (`terraform/envs/README.md`): свой state,
свои `prod.tfvars`, без демо-сервера.

## Шаги

1. Войти в консоль нового аккаунта, открыть CloudShell (регион eu-north-1), склонировать репозиторий.
2. Создать бакет для state:
   ```bash
   cd terraform/bootstrap && terraform init && terraform apply && cd ..
   ```
3. Узнать ID аккаунта (`aws sts get-caller-identity --query Account --output text`) и вписать его
   в `envs/prod.backend.hcl` вместо `PROD_ACCOUNT_ID`.
4. Подготовить настройки:
   ```bash
   cp envs/prod.tfvars.example envs/prod.tfvars
   nano envs/prod.tfvars
   ```
   1. `site_bucket_name`: новое имя (имена бакетов S3 уникальны во всём мире);
   2. `telegram_bot_token`, `telegram_chat_id`, `alert_emails`, `ops_alert_emails`;
   3. нужен демо-сервер: `enable_ec2 = true`, `keep_demo_ip = true`.
5. Развернуть:
   ```bash
   terraform init -reconfigure -backend-config=envs/prod.backend.hcl
   terraform plan  -var-file=envs/prod.tfvars
   terraform apply -var-file=envs/prod.tfvars
   ```
6. Если включён демо-сервер: поставить ShopSim (`sim/install_sim.sh`) и агента (команда со
   страницы «Подключить сервер»), ServerId агента вписать в `demo_server_id`, повторить `apply`.
7. Перенести датасет и дообученную модель из старого бакета датасета:
   `aws s3 sync s3://<старый бакет> s3://<новый>` (нужен доступ к обоим аккаунтам)
   или скачать и загрузить заново. Ключ дообученной модели указать в `llm_model_key`.
8. Подтвердить подписки SNS из писем.

Адреса API, `/register`, личного кабинета и настройки входа (Cognito) в `assets/config.js` сайта
и адрес `/ingest` в установщике агента Terraform подставляет сам. Вебхук Telegram-бота тоже
настраивается при `apply`.

Аккаунты пользователей (Cognito) не переносятся: на новом аккаунте все регистрируются заново
и заново подключают свои серверы и Telegram.

## Вернуться к старому аккаунту (dev)

```bash
terraform init -reconfigure -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars
```
