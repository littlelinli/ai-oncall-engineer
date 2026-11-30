output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

output "app_security_group_id" {
  description = "ID of the demo app security group"
  value       = aws_security_group.app.id
}

output "app_eip_allocation_id" {
  description = "Allocation ID of the Elastic IP for the demo server, null without it"
  value       = one(aws_eip.app[*].id)
}

output "app_public_ip" {
  description = "Elastic IP address of the demo server"
  value       = one(aws_eip.app[*].public_ip)
}
