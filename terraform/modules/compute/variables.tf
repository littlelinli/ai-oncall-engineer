variable "name" {
  description = "Name of the instance, its IAM role and instance profile"
  type        = string
  default     = "incident-demo-app"
}

variable "enabled" {
  description = "Create the instance (false deletes it; the IAM role stays)"
  type        = bool
  default     = true
}

variable "running" {
  description = "true = running, false = stopped (keeps disk and IP)"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "root_volume_gb" {
  description = "Size of the gp3 root disk in GB"
  type        = number
  default     = 8
}

variable "subnet_id" {
  description = "Subnet for the instance (from the network module)"
  type        = string
}

variable "security_group_id" {
  description = "Security group of the instance (from the network module)"
  type        = string
}

variable "attach_eip" {
  description = "Attach the Elastic IP eip_allocation_id to the instance"
  type        = bool
  default     = true
}

variable "eip_allocation_id" {
  description = "Elastic IP to attach (from the network module)"
  type        = string
  default     = null
}

variable "user_data" {
  description = "Cloud-init script that installs the app and CloudWatch Agent"
  type        = string
}
