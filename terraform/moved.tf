# Ресурсы, которые раньше лежали прямо в корне, переехали в модули (main.tf).
# moved говорит Terraform, что это те же объекты: при plan они показываются как
# "has moved to module...", ничего не удаляется и не создаётся заново.
# На новом (пустом) аккаунте эти блоки ни на что не влияют.
# Когда все окружения применили эту версию, файл можно удалить.

# ---------- module.network ----------
moved {
  from = aws_vpc.main
  to   = module.network.aws_vpc.main
}
moved {
  from = aws_internet_gateway.main
  to   = module.network.aws_internet_gateway.main
}
moved {
  from = aws_subnet.public
  to   = module.network.aws_subnet.public
}
moved {
  from = aws_route_table.public
  to   = module.network.aws_route_table.public
}
moved {
  from = aws_route_table_association.public
  to   = module.network.aws_route_table_association.public
}
moved {
  from = aws_security_group.app
  to   = module.network.aws_security_group.app
}
moved {
  from = aws_eip.app
  to   = module.network.aws_eip.app[0]
}

# ---------- module.compute ----------
moved {
  from = aws_iam_role.app
  to   = module.compute.aws_iam_role.app
}
moved {
  from = aws_iam_role_policy_attachment.ssm
  to   = module.compute.aws_iam_role_policy_attachment.ssm
}
moved {
  from = aws_iam_role_policy_attachment.cloudwatch_agent
  to   = module.compute.aws_iam_role_policy_attachment.cloudwatch_agent
}
moved {
  from = aws_iam_instance_profile.app
  to   = module.compute.aws_iam_instance_profile.app
}
moved {
  from = aws_instance.app
  to   = module.compute.aws_instance.app
}
moved {
  from = aws_ec2_instance_state.app
  to   = module.compute.aws_ec2_instance_state.app
}
moved {
  from = aws_eip_association.app
  to   = module.compute.aws_eip_association.app
}

# ---------- module.site ----------
moved {
  from = aws_s3_bucket.site
  to   = module.site.aws_s3_bucket.site
}
moved {
  from = aws_s3_bucket_website_configuration.site
  to   = module.site.aws_s3_bucket_website_configuration.site
}
moved {
  from = aws_s3_bucket_public_access_block.site
  to   = module.site.aws_s3_bucket_public_access_block.site
}
moved {
  from = aws_s3_bucket_policy.site
  to   = module.site.aws_s3_bucket_policy.site
}
moved {
  from = aws_s3_object.site
  to   = module.site.aws_s3_object.site
}
moved {
  from = aws_cloudfront_distribution.site
  to   = module.site.aws_cloudfront_distribution.site
}

# ---------- module.database ----------
moved {
  from = aws_dynamodb_table.incidents
  to   = module.database.aws_dynamodb_table.this["incidents"]
}
moved {
  from = aws_dynamodb_table.servers
  to   = module.database.aws_dynamodb_table.this["servers"]
}
moved {
  from = aws_dynamodb_table.users
  to   = module.database.aws_dynamodb_table.this["users"]
}
moved {
  from = aws_dynamodb_table.predictions
  to   = module.database.aws_dynamodb_table.this["predictions"]
}
