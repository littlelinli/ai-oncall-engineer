# Функциональные тест-кейсы

Заполнить колонки «Фактический результат» и «Статус» (✅ пройден / ❌ не пройден) по ходу проверки.
Для каждого ❌ коротко написать причину. Скриншот прикладывать только как доказательство
(Telegram, консоль AWS); вывод команд вставлять текстом.

Подготовка в CloudShell:

```bash
cd ~/ai-oncall-engineer/terraform
API=$(terraform output -raw api_url); INGEST=$(terraform output -raw ingest_url)
SITE=$(terraform output -raw site_url); ACC=$(terraform output -raw account_api_url)
aws ssm start-session --target $(terraform output -raw instance_id)   # вход на демо-сервер, там: source /etc/demoapp.env
```

На демо-сервере сбой включается так (`<вид>` = `cpu`, `500`, `disk`):
`curl -s -X POST -H "X-Demo-Token: $DEMO_TOKEN" http://127.0.0.1:8080/break/<вид>`,
снимается: `curl -s -X POST -H "X-Demo-Token: $DEMO_TOKEN" http://127.0.0.1:8080/fix`.

| ID | Что проверяем | Шаги | Ожидаемый результат | Фактический результат | Статус |
|---|---|---|---|---|---|
| TC01 | Регистрация и вход на сайт | `$SITE` → «Регистрация», почта, пароль, код из письма, вход | вход выполнен, открылся личный кабинет | | |
| TC02 | Подключение сервера | кабинет → «Подключить сервер», выполнить команду установки на сервере | через 1–2 мин сервер в кабинете со статусом online и графиками | | |
| TC03 | Сбой CPU | `/break/cpu` на демо-сервере | через 2–4 мин аларм `cpu-high` в ALARM, в Telegram сообщение: причина, шаги, кнопка «Разбор на сайте» | | |
| TC04 | Ошибки приложения | `/break/500` | аларм `app-errors`, в сообщении причина по логам | | |
| TC05 | Заполнение диска | `/break/disk` | аларм `disk-high`, в сообщении оценка, когда заполнится диск | | |
| TC06 | Сервер пропал | `sudo systemctl stop kezekshi-agent` на сервере, через 5 мин `start` | «Сервер не выходит на связь», после запуска агента «Решено» | | |
| TC07 | Закрытие инцидента | `/fix` после TC03 | «✅ Решено: … Длилось N мин», статус resolved в DynamoDB | | |
| TC08 | Без дублей | во время открытого инцидента включить второй сбой на том же сервере | второй аларм добавлен к открытому инциденту, нового сообщения-дубля нет | | |
| TC09 | Инцидент сохранён | DynamoDB → `incident-demo-incidents` → Explore items | запись с причиной, шагами, `text_source` = llm или template | | |
| TC10 | Неверный ключ агента | `curl -s -o /dev/null -w "%{http_code}\n" -X POST -H "X-Kezekshi-Key: wrong" -d '{}' $INGEST` | `401` | | |
| TC11 | Кабинет без входа | `curl -s -o /dev/null -w "%{http_code}\n" $ACC/me` | `401` | | |
| TC12 | Ограничение запросов | `python3 ../tests/load_test.py --name throttle --url $INGEST --method POST --data '{}' --header "X-Kezekshi-Key: wrong" -n 300 -c 60` | среди ответов есть `429` | | |
| TC13 | HTTPS | `curl -sI http://${SITE#https://} \| head -3` | `301`, `Location: https://…` | | |
| TC14 | Бот | в Telegram `/servers`, `/lang` | бот отвечает списком серверов / переключает язык | | |
| TC15 | Запасной текст без LLM | `aws lambda put-function-concurrency --function-name kezekshi-llm --reserved-concurrent-executions 0`, сбой, затем `aws lambda delete-function-concurrency --function-name kezekshi-llm` | сообщение всё равно пришло, текст шаблонный (`text_source` = template) | | |
| TC16 | Прогноз | кабинет → сервер → график прогноза; лог `kezekshi-predictor` | прогноз на 30 мин виден, предиктор работает каждые 5 мин без ошибок | | |
| TC17 | Инфраструктура воспроизводима | `terraform plan -var-file=envs/dev.tfvars` после `apply` | `No changes` | | |
| TC18 | Алармы платформы | CloudWatch → Alarms, префикс `kezekshi-ops-` | 9 алармов в состоянии OK, подписка SNS подтверждена | | |

Итог: пройдено __ из 18.
