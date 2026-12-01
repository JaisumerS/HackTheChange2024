provider "aws" {
  region = var.aws_region
}

# Reuse the existing VPC/subnet; do not create a new VPC for this lab.
data "aws_subnet" "existing" {
  id = var.subnet_id
}


# Same Canonical AMI lookup pattern as the Terraform lab, using Ubuntu 24.04 LTS.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

data "aws_ec2_managed_prefix_list" "instance_connect" {
  name = "com.amazonaws.${var.aws_region}.ec2-instance-connect"
}

resource "aws_security_group" "app" {
  name_prefix = "empowernest-final-"
  description = "SSH from Jenkins master, NodePort from demo browser"
  vpc_id      = data.aws_subnet.existing.vpc_id

  ingress {
    description = "Ansible SSH from master"
    protocol    = "tcp"
    from_port   = 22
    to_port     = 22
    cidr_blocks = ["${var.master_private_ip}/32"]
  }
  ingress {
    description = "Kubernetes NodePort from demo client"
    protocol    = "tcp"
    from_port   = 31691
    to_port     = 31691
    cidr_blocks = [var.demo_cidr]
  }
  ingress {
    description = "Public Kubernetes Website Access"
    protocol    = "tcp"
    from_port   = 31691
    to_port     = 31691
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description     = "Manual EC2 Instance Connect"
    protocol        = "tcp"
    from_port       = 22
    to_port         = 22
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.instance_connect.id]
  }
  egress {
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Project = "EmpowerNest", ManagedBy = "Terraform" }
}

resource "aws_instance" "app_server" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  key_name                    = var.ssh_key_name
  vpc_security_group_ids      = [aws_security_group.app.id]

  root_block_device {
    volume_type = "gp3"
    volume_size = 40
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name      = "empowernest-app"
    Project   = "EmpowerNest"
    ManagedBy = "Terraform"
  }

  lifecycle {
    # Don't replace the lab EC2 server merely because a new AMI is published.
    ignore_changes = [ami]
  }
}
