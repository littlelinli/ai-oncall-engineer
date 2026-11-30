# Демо-сервер ShopSim: EC2 с IAM-ролью (Session Manager + CloudWatch Agent),
# привязка Elastic IP и управление состоянием (запущен / остановлен).

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = var.name
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# Session Manager (access without SSH) and CloudWatch Agent (logs, disk and memory metrics)
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "app" {
  name = var.name
  role = aws_iam_role.app.name
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_instance" "app" {
  count = var.enabled ? 1 : 0

  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.app.name

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_gb
  }

  # Install log on the instance: /var/log/cloud-init-output.log
  user_data                   = var.user_data
  user_data_replace_on_change = true

  # A new AMI release must not recreate the instance with the app on it
  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = var.name }
}

# demo-down / demo-up only stop and start the server (running); enabled = false deletes it
resource "aws_ec2_instance_state" "app" {
  count = var.enabled ? 1 : 0

  instance_id = aws_instance.app[0].id
  state       = var.running ? "running" : "stopped"
}

resource "aws_eip_association" "app" {
  count = var.enabled && var.attach_eip ? 1 : 0

  instance_id   = aws_instance.app[0].id
  allocation_id = var.eip_allocation_id
}
