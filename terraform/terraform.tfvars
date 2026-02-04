# Terraform variable values for Kubernetes the Hard Way

aws_region   = "us-east-1"
environment  = "dev"
cluster_name = "k8s-hard-way"

# Network configuration
vpc_cidr     = "10.0.0.0/16"
pod_cidr     = "10.200.0.0/16"
service_cidr = "10.32.0.0/24"

# Node configuration
controller_count         = 3
worker_count             = 2
controller_instance_type = "t3.medium"
worker_instance_type     = "t3.medium"
bastion_instance_type    = "t3.micro"

# Kubernetes version
kubernetes_version = "1.30.0"
