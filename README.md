# Kezekshi: ИИ-дежурный для облачных серверов

Kezekshi (каз. кезекші, «дежурный») следит за серверами вместо дежурного инженера.
Он предупреждает о перегрузке заранее, а когда что-то сломалось, присылает в Telegram и на почту
понятное объяснение: что случилось, вероятная причина и что сделать. Все модели работают
в нашем аккаунте AWS, внешние ИИ-API не используются.

**Команда:** Лилизов Ренат, Рудковская Арина, Кемелхан Алихан, Уразова Алина

## Как это работает

```mermaid
flowchart LR
    A[Агент на сервере] -->|метрики раз в минуту| B[API Gateway + Lambda ingest]
    B --> C[CloudWatch]
    C -->|аларм| D[EventBridge]
    D --> E[Lambda incident-analyzer]
    E --> F[Свои модели:<br/>прогноз ONNX, LLM Qwen2.5]
    E --> G[(DynamoDB)]
    E --> H[Telegram и почта]
    G --> I[Сайт и личный кабинет<br/>CloudFront + S3 + Cognito]
```

1. **Агент** на сервере раз в минуту отправляет CPU, память, диск, ошибки из логов и проверку приложения.
2. **CloudWatch** хранит метрики, по ним срабатывают алармы (CPU, память, диск, ошибки, сервер пропал и др.).
3. **Анализатор** по аларму собирает метрики и логи, определяет причину по правилам и ML,
   своя **LLM** (Qwen2.5-1.5B в Lambda) переписывает причину живым языком.
4. **Прогноз** раз в 5 минут предсказывает метрики на 15/30/60 минут и предупреждает до аларма.
5. **Сайт** с личным кабинетом: подключение серверов, графики, инциденты, привязка Telegram.

Подробно: [docs/architecture.md](docs/architecture.md) (схема, поток данных, последовательность, безопасность).

## Сервисы AWS

VPC, EC2, CloudWatch, EventBridge, Lambda (9 функций), API Gateway, Cognito, DynamoDB, S3, CloudFront,
ECR, SNS, SSM (Parameter Store, Session Manager), IAM, AWS Budgets.

## Структура репозитория

```
terraform/   инфраструктура: модули, окружения dev/prod, bootstrap для state (см. terraform/README.md)
src/
  lambda/    код Lambda: ingest, register, incident_processor, predictor, account, telegram, api
  ml/        нейросети в ONNX (Lambda kezekshi-ml)
  llm/       своя LLM через llama.cpp (Lambda kezekshi-llm)
  agent/     агент для серверов и установщик install.sh
  dashboard/ сайт и личный кабинет
sim/         ShopSim: демо-магазин с трафиком, сбоями и сбором датасета
ml/llm/      генератор датасета и ноутбук дообучения LLM (QLoRA)
scripts/     demo-up, demo-down и служебные скрипты развёртывания
docs/        документация
```

## Документация

| Документ | О чём |
|---|---|
| [docs/architecture.md](docs/architecture.md) | архитектура, поток данных, диаграмма последовательности, безопасность |
| [docs/setup-guide.md](docs/setup-guide.md) | развёртывание с нуля до работающего сайта |
| [docs/monitoring.md](docs/monitoring.md) | какие алармы и метрики настроены |
| [docs/troubleshooting.md](docs/troubleshooting.md) | типовые проблемы и решения |
| [docs/cost.md](docs/cost.md) | стоимость, бесплатные лимиты, прогноз на 100 и 1000 серверов |
| [docs/migration.md](docs/migration.md) | переезд на новый аккаунт (prod) |
| [docs/demo-script.md](docs/demo-script.md) | сценарий демонстрации на 10 минут |
| [terraform/README.md](terraform/README.md) | модули Terraform, их входы и выходы |

## Быстрый старт

```bash
cd terraform
cp envs/dev.tfvars.example envs/dev.tfvars   # вписать токен бота и почты
terraform init
terraform apply -var-file=envs/dev.tfvars
terraform output site_url
```

Полная инструкция: [docs/setup-guide.md](docs/setup-guide.md).

## Стоимость

Платформа без демо-сервера ≈ $1,2 в месяц, с демо-сервером ≈ $14,9, плюс ≈ $2,5 за каждый
подключённый сервер (почти всё это метрики CloudWatch). Подробно: [docs/cost.md](docs/cost.md).
