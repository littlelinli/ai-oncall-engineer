# Развёртывание: от пустого аккаунта до работающего сайта

Все команды выполняются в **AWS CloudShell** (значок `>_` в верхней панели консоли AWS),
регион **eu-north-1 (Stockholm)**. В CloudShell уже есть AWS CLI, git и Docker.

## 1. Что нужно заранее

1. Аккаунт AWS с правами администратора.
2. Telegram-бот: в Telegram написать **@BotFather**, команда `/newbot`, сохранить токен.
3. ID чата команды для уведомлений: добавить бота в группу, написать в ней что-нибудь и открыть
   `https://api.telegram.org/bot<токен>/getUpdates`, в ответе поле `chat.id` (у групп начинается с `-`).
4. Почта для писем об инцидентах и об ошибках платформы.

## 2. Terraform

```bash
terraform -version || {
  sudo yum install -y yum-utils
  sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
  sudo yum -y install terraform
}
```

Нужна версия 1.10 или новее.

## 3. Код

```bash
git clone https://github.com/littlelinli/ai-oncall-engineer.git ~/ai-oncall-engineer
cd ~/ai-oncall-engineer/terraform
```

## 4. Бакет для state (один раз на аккаунт)

```bash
(cd bootstrap && terraform init && terraform apply)
```

Создаётся бакет `incident-demo-tfstate-<ID аккаунта>` с версиями и закрытым доступом.
Если аккаунт новый, впишите имя бакета в `providers.tf` (backend `s3`) или в `envs/*.backend.hcl`
(подробно: [migration.md](migration.md)).

## 5. Настройки

```bash
cp envs/dev.tfvars.example envs/dev.tfvars
nano envs/dev.tfvars
```

Обязательно заполнить:

| Переменная | Что вписать |
|---|---|
| `telegram_bot_token` | токен из @BotFather |
| `telegram_chat_id` | ID чата команды |
| `alert_emails` | почты для писем об инцидентах |
| `ops_alert_emails` | почты для писем об ошибках Lambda и бюджете |
| `site_bucket_name` | своё имя бакета сайта (уникально во всём мире) |

Файл `envs/dev.tfvars` в git не попадает. Сохранить в nano: Ctrl+O, Enter, выйти: Ctrl+X.

## 6. Развёртывание

```bash
terraform init
terraform plan  -var-file=envs/dev.tfvars
terraform apply -var-file=envs/dev.tfvars    # подтвердить: yes
```

Первый `apply` идёт 15–25 минут: собираются Docker-образы `kezekshi-ml` и `kezekshi-llm`
(компиляция llama.cpp) и копируется файл модели (~1,1 ГБ) с Hugging Face в S3.

После `apply`:

```bash
terraform output site_url           # адрес сайта (HTTPS)
terraform output app_url            # демо-сервер ShopSim
terraform output agent_install_url  # установщик агента
```

## 7. Подтвердить почту

На каждую почту из `alert_emails` и `ops_alert_emails` придёт письмо
**AWS Notification - Subscription Confirmation**. Нажать **Confirm subscription**.
Проверить статус:

```bash
aws sns list-subscriptions-by-topic --topic-arn $(terraform output -raw ops_alerts_topic_arn) \
  --query 'Subscriptions[].[Endpoint,SubscriptionArn]' --output table
```

`PendingConfirmation` означает, что письмо ещё не подтвердили.

## 8. Демо-сервер ShopSim

Сервер создаётся Terraform, приложение ставится скриптом `scripts/setup.sh` при первом запуске.
Чтобы поставить симулятор магазина с трафиком и сбором датасета, зайти на сервер:

```bash
aws ssm start-session --target $(terraform output -raw instance_id)
```

и выполнить на нём:

```bash
sudo dnf install -y git
git clone https://github.com/littlelinli/ai-oncall-engineer.git
sudo bash ai-oncall-engineer/sim/install_sim.sh
```

## 9. Подключить сервер к Kezekshi

1. Открыть `site_url`, зарегистрироваться (код подтверждения придёт на почту).
2. Страница «Подключить сервер»: ввести имя сервера, получить команду установки.
3. Выполнить команду на сервере, она выглядит так:
   ```bash
   curl -sSL <agent_install_url> | sudo bash -s -- --key <ключ> --name <имя>
   ```
4. Через 1–2 минуты сервер появится в личном кабинете со статусом online.
5. Для демо-сервера ServerId агента вписать в `demo_server_id` в `envs/dev.tfvars` и повторить `apply`.

## 10. Проверка, что всё работает

1. Сайт открывается по HTTPS, вход работает.
2. В личном кабинете идут графики сервера.
3. Сломать демо-сервер. На сервере (через Session Manager) выполнить:
   ```bash
   source /etc/demoapp.env
   curl -s -X POST -H "X-Demo-Token: $DEMO_TOKEN" http://127.0.0.1:8080/break/cpu
   ```
   Через 2–3 минуты в Telegram придёт сообщение с причиной и шагами.
4. Нагрузка CPU сама прекращается через 5 минут (или `POST /fix` с тем же заголовком),
   после этого придёт «Решено».
5. В DynamoDB, таблица `incident-demo-incidents`, появилась запись инцидента.

## 11. Остановить и удалить

```bash
bash ../scripts/demo-down.sh    # остановить демо-сервер (EC2 не тарифицируется, IP и диск остаются)
bash ../scripts/demo-up.sh      # запустить снова
terraform destroy -var-file=envs/dev.tfvars   # удалить всё
```

Пул пользователей Cognito защищён от удаления (`deletion_protection`). Чтобы удалить всё,
сначала выключите защиту в консоли Cognito.

Проблемы и их решения: [troubleshooting.md](troubleshooting.md).
