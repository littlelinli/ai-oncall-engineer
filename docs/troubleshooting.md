# Типовые проблемы и решения

| № | Симптом | Причина | Решение |
|---|---|---|---|
| 1 | `terraform apply` падает на `terraform_data.ml_image` или `llm_image`: `no space left on device` | в CloudShell всего 1 ГБ домашней папки, Docker копит слои старых сборок | `docker system prune -af` и `docker builder prune -af`, затем повторить `apply`. Если не помогло, в меню CloudShell **Actions → Delete AWS CloudShell home directory** (удалит файлы в `~`, репозиторий клонировать заново) |
| 2 | `Error acquiring the state lock` | прошлый `apply` прервали (закрыли вкладку), блокировка осталась | убедиться, что больше никто не запускает Terraform, затем `terraform force-unlock <ID из ошибки>` |
| 3 | `plan` хочет создать заново таблицу или Lambda, которая уже есть (`kezekshi-predictions`, `kezekshi-predictor`), или пишет `already exists` | ресурс создан руками в консоли и не записан в state | не применять. Взять ресурс под Terraform: `terraform import <адрес из plan> <имя ресурса>`, затем снова `plan` |
| 4 | `BucketAlreadyExists` при создании бакета сайта | имена бакетов S3 уникальны во всём мире, имя занято другим аккаунтом | задать другое `site_bucket_name` в `envs/*.tfvars` |
| 5 | `kezekshi-llm`: ошибка `MemorySize value failed to satisfy constraint` | у новых аккаунтов Lambda ограничена 3008 МБ памяти | оставить `llm_memory_mb = 3008` или запросить увеличение квоты в Service Quotas |
| 6 | Сообщения в Telegram не приходят, в логе анализатора `SSM: не удалось прочитать токен` | у роли Lambda нет права на параметр или параметра нет | `terraform apply` (создаст параметр и политику `read-telegram-token`); проверить: `aws ssm get-parameter --name /kezekshi/dev/telegram-bot-token --with-decryption --query Parameter.Name` |
| 7 | Бот не отвечает на команды (`/servers`), а уведомления приходят | у Telegram не тот адрес вебхука (поменяли токен или адрес API) | `terraform apply -replace=terraform_data.telegram_webhook -var-file=envs/dev.tfvars`; проверить: `https://api.telegram.org/bot<токен>/getWebhookInfo` |
| 8 | Письма об инцидентах или об ошибках Lambda не приходят | подписка SNS не подтверждена (`PendingConfirmation`) | найти письмо **AWS Notification - Subscription Confirmation** (в Gmail проверить «Спам» и «Промоакции»), нажать **Confirm subscription**. Отправить заново: `aws sns subscribe --topic-arn <ARN> --protocol email --notification-endpoint <почта>` |
| 9 | Приходит «Сервер не выходит на связь», хотя сервер работает | агент остановлен или не может достучаться до `/ingest` | на сервере `systemctl status kezekshi-agent` и `journalctl -u kezekshi-agent -n 50`; проверить исходящий HTTPS в Security Group и ключ в `/etc/kezekshi/agent.env` |
| 10 | В сообщении стоит шаблонный текст причины, а не текст модели | `kezekshi-llm` не успела (холодный старт: модель ~1,1 ГБ копируется в `/tmp`) или текст не прошёл проверку | так и задумано: сообщение всё равно уходит. Подробности в логе анализатора (строка `llm:` с полями `seconds`, `rejected`). Первый вызов после простоя медленнее, следующие быстрее |
| 11 | Сайт показывает старые адреса API или не входит после переезда | в браузере закэширован старый `assets/config.js` | `terraform apply` перезаписывает `config.js`; обновить страницу с очисткой кэша (Ctrl+F5) |
| 12 | `terraform destroy` не удаляет пул Cognito | включена защита от удаления (`deletion_protection = ACTIVE`) | выключить защиту в консоли Cognito (User pool → Settings) и повторить `destroy` |

## Где смотреть логи

| Что | Лог-группа CloudWatch |
|---|---|
| Анализ инцидентов | `/aws/lambda/incident-analyzer` |
| Приём данных агентов | `/aws/lambda/kezekshi-ingest` |
| Прогноз | `/aws/lambda/kezekshi-predictor` |
| Своя LLM | `/aws/lambda/kezekshi-llm` |
| Бот | `/aws/lambda/kezekshi-telegram` |
| Ошибки с серверов клиентов | `/kezekshi/servers` (поток = ServerId) |
| Демо-приложение | `/demoapp/app` |

Быстро посмотреть последние сообщения из CloudShell:

```bash
aws logs tail /aws/lambda/incident-analyzer --since 30m
```
