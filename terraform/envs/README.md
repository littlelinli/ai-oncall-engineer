# Окружения

| | dev | prod |
|---|---|---|
| Аккаунт AWS | текущий учебный | отдельный (новый аккаунт) |
| State | `incident-demo-tfstate-788383723111`, ключ `infra/terraform.tfstate` | `incident-demo-tfstate-<prod id>`, ключ `prod/terraform.tfstate` |
| Переменные | `envs/dev.tfvars` | `envs/prod.tfvars` |
| Демо-сервер ShopSim (EC2) | есть | нет (`enable_ec2 = false`) |
| Бюджет-алерт | $20 в месяц | $10 в месяц |
| Токен бота в SSM | `/kezekshi/dev/telegram-bot-token` | `/kezekshi/prod/telegram-bot-token` |

Окружения разделены **аккаунтами AWS и отдельными файлами state**, а не префиксами имён:
в одном аккаунте два окружения столкнулись бы именами Lambda и таблиц. Код один и тот же,
отличаются только `*.tfvars` и `*.backend.hcl`.

## Как запускать

```bash
cd terraform

# dev (как раньше: backend уже прописан в providers.tf)
terraform init
terraform plan  -var-file=envs/dev.tfvars
terraform apply -var-file=envs/dev.tfvars

# prod: войти в CloudShell prod-аккаунта, один раз создать бакет state
(cd bootstrap && terraform init && terraform apply)
terraform init -reconfigure -backend-config=envs/prod.backend.hcl
terraform plan  -var-file=envs/prod.tfvars
terraform apply -var-file=envs/prod.tfvars
```

`-reconfigure` переключает папку на другой state. Чтобы вернуться в dev:
`terraform init -reconfigure -backend-config=envs/dev.backend.hcl`.

Файлы `*.tfvars` с секретами в git не попадают (`.gitignore`), в репозитории только `*.tfvars.example`.
