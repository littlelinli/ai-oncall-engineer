# Сеть демо-сервера: VPC, одна публичная подсеть, интернет-шлюз, security group
# и постоянный публичный IP (Elastic IP).

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  tags                 = { Name = var.name }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = var.name }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${var.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${var.name}-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# No SSH: connect to the instance with SSM Session Manager
resource "aws_security_group" "app" {
  name        = "${var.name}-app"
  description = "Demo app"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Demo app"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = [var.app_allowed_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Fixed public IP: survives stop/start and demo-down/demo-up.
# While unattached it costs the same $0.005/h as a public IPv4, so prod (no demo server) skips it.
resource "aws_eip" "app" {
  count = var.create_eip ? 1 : 0

  domain = "vpc"
  tags   = { Name = "${var.name}-app" }

  depends_on = [aws_internet_gateway.main]
}
