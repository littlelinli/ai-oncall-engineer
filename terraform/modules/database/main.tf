# Таблицы DynamoDB (on-demand). Одна таблица на элемент var.tables; ключи и TTL задаются данными,
# поэтому новая таблица добавляется одной записью в main.tf, без нового ресурса.

resource "aws_dynamodb_table" "this" {
  for_each = var.tables

  name         = each.value.name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = each.value.hash_key
  range_key    = each.value.range_key

  attribute {
    name = each.value.hash_key
    type = "S"
  }

  dynamic "attribute" {
    for_each = each.value.range_key == null ? [] : [each.value.range_key]
    content {
      name = attribute.value
      type = "S"
    }
  }

  # DynamoDB itself deletes items whose TTL attribute is in the past
  dynamic "ttl" {
    for_each = each.value.ttl_attribute == null ? [] : [each.value.ttl_attribute]
    content {
      attribute_name = ttl.value
      enabled        = true
    }
  }
}
