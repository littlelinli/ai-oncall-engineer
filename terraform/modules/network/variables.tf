variable "name" {
  description = "Prefix for resource names and Name tags"
  type        = string
  default     = "incident-demo"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block of the public subnet (must be inside vpc_cidr)"
  type        = string
  default     = "10.20.1.0/24"
}

variable "app_port" {
  description = "Port the demo app listens on (opened in the security group)"
  type        = number
}

variable "app_allowed_cidr" {
  description = "Who can open the demo app in a browser"
  type        = string
  default     = "0.0.0.0/0"
}

variable "create_eip" {
  description = "Create the Elastic IP for the demo server"
  type        = bool
  default     = true
}
