# State окружения prod: бакет создаётся в prod-аккаунте из terraform/bootstrap.
# Замените номер на ID prod-аккаунта (aws sts get-caller-identity).
bucket = "incident-demo-tfstate-PROD_ACCOUNT_ID"
key    = "prod/terraform.tfstate"
