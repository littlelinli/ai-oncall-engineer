output "table_names" {
  description = "Table names by short name, e.g. table_names[\"incidents\"]"
  value       = { for k, t in aws_dynamodb_table.this : k => t.name }
}

output "table_arns" {
  description = "Table ARNs by short name, e.g. table_arns[\"incidents\"]"
  value       = { for k, t in aws_dynamodb_table.this : k => t.arn }
}
