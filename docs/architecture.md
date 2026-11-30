# Архитектура Kezekshi

Kezekshi (каз. кезекші, «дежурный») следит за серверами, предупреждает о перегрузке заранее
и, когда что-то сломалось, присылает владельцу объяснение причины и шаги по исправлению.
Всё работает в одном аккаунте AWS (регион eu-north-1), внешние ИИ-API не используются.

## 1. Общая схема

```mermaid
flowchart LR
    subgraph Clients["Серверы"]
        AG[Агент Kezekshi<br/>на сервере клиента]
        SIM[EC2 ShopSim<br/>демо-сервер + агент]
    end

    subgraph Edge["Вход"]
        CF[CloudFront + S3<br/>сайт и кабинет]
        COG[Cognito<br/>вход по почте]
        APIGW[API Gateway HTTP API<br/>/register /ingest /me /telegram]
        FURL[Lambda Function URL<br/>публичные инциденты демо]
    end

    subgraph Core["Обработка"]
        ING[λ kezekshi-ingest]
        REG[λ kezekshi-register]
        ACC[λ kezekshi-account]
        TG[λ kezekshi-telegram]
        API[λ kezekshi-api]
        CW[CloudWatch<br/>метрики, логи, алармы]
        EB[EventBridge]
        AN[λ incident-analyzer]
        PR[λ kezekshi-predictor<br/>каждые 5 мин]
        ML[λ kezekshi-ml<br/>ONNX, ECR]
        LLM[λ kezekshi-llm<br/>Qwen2.5-1.5B, ECR]
    end

    subgraph Data["Данные"]
        DDB[(DynamoDB<br/>incidents, servers,<br/>users, predictions)]
        S3D[(S3 dataset<br/>датасет и модели)]
        SSM[SSM Parameter Store<br/>токен бота]
    end

    OUT[Telegram и почта SNS]

    AG -->|метрики раз в минуту| APIGW
    SIM -->|метрики раз в минуту| APIGW
    APIGW --> ING --> CW
    CW -->|аларм ALARM / OK| EB --> AN
    AN --> ML
    AN --> LLM
    AN --> DDB
    AN --> OUT
    PR --> CW
    PR --> ML
    PR --> DDB
    PR --> OUT
    CF --> COG
    CF --> APIGW
    CF --> FURL --> API --> DDB
    APIGW --> REG --> DDB
    APIGW --> ACC --> DDB
    APIGW --> TG --> DDB
    LLM -.->|модель при старте| S3D
    AN -.-> SSM
    PR -.-> SSM
    TG -.-> SSM
    ACC -.-> SSM
```

## 2. Сервисы AWS

| Сервис | Зачем | Где в Terraform |
|---|---|---|
| VPC, подсеть, IGW, Security Group | сеть демо-сервера; SSH закрыт, вход через Session Manager | `modules/network` |
| EC2 (t3.micro, Amazon Linux 2023) | демо-сервер ShopSim: магазин-аукцион, на котором показываем сбои | `modules/compute` |
| CloudWatch | метрики серверов (namespace `Kezekshi`), логи, алармы, прогноз (`Kezekshi/Forecast`) | `monitoring.tf`, `modules/monitoring`, алармы серверов создаёт `kezekshi-ingest` |
| EventBridge | правило «аларм с префиксом `ai-oncall-engineer-` сменил состояние» → анализатор; расписание прогноза раз в 5 минут | `monitoring.tf`, `predictor.tf` |
| Lambda (9 функций) | вся логика, см. раздел 3 | `lambda.tf`, `servers_api.tf`, `accounts.tf`, `api.tf`, `predictor.tf`, `ml.tf`, `llm.tf` |
| API Gateway HTTP API | `/register`, `/ingest`, `/me/*`, `/telegram/{secret}`; throttling 20 запросов/с, `/register` 2 запроса/с | `servers_api.tf`, `accounts.tf` |
| Cognito | регистрация и вход на сайт по почте, JWT для `/me/*` и `/register` | `accounts.tf` |
| DynamoDB (4 таблицы, on-demand) | инциденты, серверы, пользователи, прогнозы | `modules/database` |
| S3 | сайт; датасет ShopSim и файлы моделей; установщик агента; state Terraform | `modules/static_site`, `dataset.tf`, `agent.tf`, `bootstrap/` |
| CloudFront | HTTPS перед сайтом (без HTTPS вход по паролю делать нельзя) | `modules/static_site` |
| ECR | Docker-образы `kezekshi-ml` и `kezekshi-llm` | `ml.tf`, `llm.tf` |
| SNS | письма об инцидентах; письма об ошибках платформы | `lambda.tf`, `accounts.tf`, `modules/monitoring` |
| SSM | Parameter Store (токен бота), Session Manager (вход на EC2), Run Command (автопочинка демо) | `main.tf`, `modules/compute` |
| IAM | своя роль у каждой Lambda и у EC2, права только на свои ресурсы | рядом с каждым ресурсом |
| AWS Budgets | письмо при 80 % бюджета и при прогнозе выше 100 % | `modules/monitoring` |

## 3. Lambda-функции

| Функция | Кто вызывает | Что делает |
|---|---|---|
| `kezekshi-ingest` | агент, `POST /ingest` раз в минуту | проверяет ключ сервера, пишет метрики и ошибки в CloudWatch, создаёт алармы сервера |
| `kezekshi-register` | сайт, `POST /register` (JWT) | регистрирует сервер, выдаёт ключ и команду установки агента |
| `incident-analyzer` | EventBridge по аларму | собирает метрики и логи, определяет причину, сохраняет инцидент, шлёт Telegram и почту |
| `kezekshi-predictor` | EventBridge раз в 5 минут | прогноз CPU, памяти, диска и ошибок на 15/30/60 минут, предупреждение до аларма |
| `kezekshi-ml` | анализатор, прогноз | нейросети в ONNX (прогноз GRU), без модели функции работают по правилам |
| `kezekshi-llm` | анализатор | своя LLM (Qwen2.5-1.5B, llama.cpp) пишет «Вероятную причину» живым языком |
| `kezekshi-account` | сайт, `/me/*` (JWT) | личный кабинет: серверы, графики, инциденты, привязка Telegram, почта |
| `kezekshi-telegram` | Telegram webhook | команды бота `/start`, `/servers`, `/lang`, `/stop`, кнопки |
| `kezekshi-api` | сайт, Function URL | публичная витрина инцидентов демо-сервера для гостей |

## 4. Поток данных

Что откуда берётся и где хранится.

```mermaid
flowchart TB
    A[Агент на сервере<br/>CPU, память, диск,<br/>строки ERROR, health-check] -->|JSON, ключ в заголовке| B[POST /ingest]
    B --> C[kezekshi-ingest]
    C -->|5–9 метрик, 1 вызов PutMetricData| D[(CloudWatch Metrics<br/>Kezekshi / ServerId)]
    C -->|строки ERROR| E[(CloudWatch Logs<br/>/kezekshi/servers)]
    C -->|online, last_seen| F[(DynamoDB servers)]
    D -->|порог превышен| G{CloudWatch Alarm}
    G -->|событие| H[incident-analyzer]
    D -->|ряды за 3 часа| H
    E -->|ошибки за 10 минут| H
    H -->|факты| I[kezekshi-llm]
    I -->|текст причины| H
    H -->|инцидент, TTL 7 дней| J[(DynamoDB incidents)]
    H --> K[Telegram / SNS]
    D -->|ряды| L[kezekshi-predictor]
    L -->|прогноз| M[(DynamoDB predictions)]
    L -->|прогноз на 30 мин| N[(CloudWatch<br/>Kezekshi/Forecast)]
    J --> O[Сайт: личный кабинет]
    M --> O
    D --> O
```

Какие данные НЕ покидают аккаунт: метрики, логи и тексты инцидентов обрабатываются только
внутри AWS. Наружу уходит только готовое сообщение владельцу в Telegram и на почту.

## 5. Последовательность: от сбоя до сообщения

```mermaid
sequenceDiagram
    autonumber
    participant S as Сервер клиента (агент)
    participant I as API Gateway + kezekshi-ingest
    participant CW as CloudWatch
    participant EB as EventBridge
    participant A as incident-analyzer
    participant ML as kezekshi-ml
    participant L as kezekshi-llm
    participant D as DynamoDB
    participant T as Telegram

    loop каждую минуту
        S->>I: POST /ingest (cpu, mem, disk, errors)
        I->>CW: PutMetricData, PutLogEvents
    end
    CW->>CW: CPU > 80 % две минуты подряд
    CW->>EB: Alarm State Change → ALARM
    EB->>A: событие аларма
    A->>CW: метрики за 3 часа, логи за 10 минут
    A->>D: есть открытый инцидент по серверу?
    alt уже есть за последние 15 минут
        A->>D: добавить аларм к инциденту
    else новый
        A->>ML: классификатор причины (если модель есть)
        A->>A: правила explain.py: причина, важность, шаги
        A->>L: переписать причину живым языком
        L-->>A: текст или отказ (проверка не прошла)
        A->>D: сохранить инцидент
        A->>T: сообщение владельцу + кнопка «Разбор на сайте»
    end
    CW->>EB: аларм вернулся в OK
    EB->>A: событие OK
    A->>D: инцидент resolved, длительность
    A->>T: «Решено: ..., длилось N мин»
```

## 6. Безопасность

1. **IAM по минимуму.** У каждой Lambda своя роль. Права выдаются на конкретные таблицы,
   лог-группы и функции, `*` только там, где AWS не поддерживает ограничение по ресурсу
   (`cloudwatch:GetMetricData`, `ssm:GetCommandInvocation`).
2. **Секреты.** Токен Telegram-бота хранится в SSM Parameter Store как SecureString.
   Lambda читают его при холодном старте, в настройках Lambda его нет. Файлы `*.tfvars`
   с секретами не попадают в git.
3. **Вход на сайт.** Cognito, почта подтверждается кодом, пароль от 8 символов. API Gateway
   сам проверяет JWT для `/me/*` и `/register`: Lambda получают только проверенные запросы.
4. **Агент.** Ключ сервера показывается один раз, в таблице хранится только sha256 от него.
5. **Ограничение запросов.** API Gateway: 20 запросов/с (всплеск 40), `/register` 2 запроса/с.
   Это защищает от исчерпания квот Lambda и роста счёта.
6. **Сеть.** На демо-сервере закрыт SSH, открыт только порт приложения; IMDSv2 обязателен;
   вход через Session Manager. Сайт отдаётся только по HTTPS (CloudFront).
7. **Хранилища.** Бакеты датасета и state закрыты, state шифруется. Публично читаются только
   файлы сайта и установщик агента.
8. **LLM и prompt injection.** Модель не получает команд от пользователя: на вход ей идут
   только факты, собранные анализатором (метрики, тип аларма, до трёх сообщений из логов).
   Ответ проверяется: язык, длина, в тексте нет чисел, которых нет в фактах. Не прошёл проверку,
   значит, отправляется шаблонный текст правил. Модель только пишет текст, действий она не выполняет.
9. **Автопочинка** (`AUTO_FIX`) разрешена только на демо-сервере и только фиксированной командой.
   На серверах клиентов Kezekshi ничего не запускает.

## 7. Масштабирование и надёжность

1. Вся обработка serverless: Lambda, API Gateway и DynamoDB on-demand растут вместе с числом
   серверов без настройки. Платим за вызовы, а не за время простоя.
2. Демо-сервер один, в одной зоне доступности: это сознательное упрощение, он нужен только
   для показа сбоев. В prod его нет (`enable_ec2 = false`).
3. Если ML или LLM недоступны или отвечают дольше таймаута, анализатор всё равно отправляет
   сообщение по правилам. Сбой модели не ломает оповещение.
4. Повторы: алармы одного сервера за 15 минут собираются в один инцидент, повторная доставка
   события не создаёт дубль (id инцидента зависит от аларма и времени).
5. Ошибки самих Lambda отслеживаются алармами `kezekshi-ops-*` (см. [monitoring.md](monitoring.md)).

## 8. Инфраструктура как код

Всё описано в Terraform, модули и окружения: [../terraform/README.md](../terraform/README.md),
[../terraform/envs/README.md](../terraform/envs/README.md).
