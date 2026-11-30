variable "aws_region" {
  type        = string
  description = "Region containing ansible-master"
}
variable "subnet_id" {
  type        = string
  description = "Subnet in the master's VPC with internet access"
}
variable "ssh_key_name" {
  type        = string
  description = "AWS key pair whose private key is stored in Jenkins"
}
variable "master_private_ip" {
  type        = string
  description = "Master's private IPv4 for SSH access"
}
variable "demo_cidr" {
  type        = string
  description = "IPv4 CIDR allowed to access NodePort 31691"
}
variable "instance_type" {
  type        = string
  default     = "t3.small"
  description = "Change to t3.medium if Minikube and three pods exhaust 2 GB RAM"
}
