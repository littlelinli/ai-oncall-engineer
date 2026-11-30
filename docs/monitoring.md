# Мониторинг

Kezekshi следит за двумя вещами: за **серверами клиентов** (это и есть продукт) и за **самой
платформой** (чтобы узнать, если сломался Kezekshi).

## 1. Серверы клиентов

Агент раз в минуту присылает данные на `/ingest`, Lambda `kezekshi-ingest` пишет их в
CloudWatch (namespace `Kezekshi`, измерение `ServerId`) и сама создаёт алармы сервера с
префиксом `ai-oncall-engineer-srv-<ServerId>-`. Любой такой аларм через EventBridge
запускает `incident-analyzer`.

| Аларм | Метрика | Условие | Когда создаётся |
|---|---|---|---|
| `cpu-high` | `CpuPercent` (Average) | > 80 % две минуты подряд | сразу |
| `mem-high` | `MemPercent` (Average) | > 90 % три минуты | сразу |
| `disk-high` | `DiskPercent` (Maximum) | > 85 % | сразу |
| `app-errors` | `ErrorCount` (Sum) | > 5 ошибок в минуту | сразу |
| `server-down` | `Heartbeat` (SampleCount) | нет данных 3 минуты | после первых минут работы агента |
| `app-down` | `HealthOk` (Average) | приложение не отвечает 2 минуты | агент v2 с health-check |
| `slow-responses` | время ответа (Average) | > 2 с три минуты | агент v2 с health-check |
| `auth-attack` | `AuthFailures` (Sum) | > 60 ответов 401/403 в минуту | агент v2 |
| `log-flood` | `LogLines` (Sum) | > 12 000 строк лога в минуту | агент v2 |

Пороги и логика: `src/lambda/ingest/lambda_function.py` (словарь `ALARMS`).

**Прогноз.** `kezekshi-predictor` раз в 5 минут строит прогноз CPU, памяти, диска и ошибок
на 15/30/60 минут и пишет прогноз на 30 минут в namespace `Kezekshi/Forecast`. На одном
графике CloudWatch видно факт и прогноз. При риске владелец получает предупреждение
«🔮 Прогноз» в Telegram до того, как сработал аларм.

## 2. Платформа Kezekshi

Модуль `terraform/modules/monitoring`:

| Что | Условие | Куда сообщение |
|---|---|---|
| Аларм `kezekshi-ops-<функция>-errors` на каждую из 9 Lambda | `Errors >= 1` за 5 минут | SNS-топик `kezekshi-ops-alerts` → почты `ops_alert_emails` (и письмо, когда аларм вернулся в OK) |
| Бюджет `kezekshi-ops-monthly` | факт > 80 % или прогноз на месяц > 100 % от `monthly_budget_usd` | те же почты |

Имена этих алармов не начинаются с `ai-oncall-engineer-`, поэтому правило EventBridge их не ловит
и они не превращаются в «инциденты» клиентов.

## 3. Логи

| Лог-группа | Что внутри | Хранение |
|---|---|---|
| `/aws/lambda/<функция>` | логи каждой Lambda | 14 дней |
| `/kezekshi/servers` | строки ERROR с серверов клиентов, поток = ServerId | 7 дней |
| `/demoapp/app` | JSON-лог демо-приложения ShopSim; фильтр `level = ERROR` даёт метрику `DemoApp/AppErrors` | 7 дней |

## 4. Где смотреть

1. **CloudWatch → Alarms**: состояние всех алармов (`ai-oncall-engineer-srv-*` для серверов,
   `kezekshi-ops-*` для платформы).
2. **CloudWatch → Metrics → Kezekshi**: графики серверов; `Kezekshi/Forecast`: прогноз.
3. **Сайт → личный кабинет**: графики, инциденты и прогноз по каждому серверу.
4. **Billing → Budgets**: расход за месяц против бюджета.
5. Из CloudShell:
   ```bash
   aws cloudwatch describe-alarms --alarm-name-prefix kezekshi-ops- \
     --query 'MetricAlarms[].[AlarmName,StateValue]' --output table
   ```
