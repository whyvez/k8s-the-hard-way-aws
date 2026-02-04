# Terraform Outputs for Ansible Integration

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = aws_vpc.main.cidr_block
}

output "bastion_public_ip" {
  description = "Bastion host public IP"
  value       = aws_instance.bastion.public_ip
}

output "bastion_private_ip" {
  description = "Bastion host private IP"
  value       = aws_instance.bastion.private_ip
}

output "controller_private_ips" {
  description = "Private IPs of control plane nodes"
  value       = aws_instance.controllers[*].private_ip
}

output "controller_hostnames" {
  description = "Hostnames of control plane nodes"
  value       = [for i in range(var.controller_count) : "master-${i}"]
}

output "worker_private_ips" {
  description = "Private IPs of worker nodes"
  value       = aws_instance.workers[*].private_ip
}

output "worker_hostnames" {
  description = "Hostnames of worker nodes"
  value       = [for i in range(var.worker_count) : "worker-${i}"]
}

output "worker_pod_cidrs" {
  description = "Pod CIDRs for each worker node"
  value       = [for i in range(var.worker_count) : "10.200.${i}.0/24"]
}

output "kubernetes_api_lb_dns" {
  description = "DNS name of the Kubernetes API load balancer"
  value       = aws_lb.kubernetes_api.dns_name
}

output "kubernetes_api_endpoint" {
  description = "Kubernetes API endpoint URL"
  value       = "https://${aws_lb.kubernetes_api.dns_name}:6443"
}

output "ssh_key_path" {
  description = "Path to the SSH private key"
  value       = local_file.ssh_private_key.filename
}

output "cluster_name" {
  description = "Name of the Kubernetes cluster"
  value       = var.cluster_name
}

output "pod_cidr" {
  description = "Pod CIDR block"
  value       = var.pod_cidr
}

output "service_cidr" {
  description = "Service CIDR block"
  value       = var.service_cidr
}

output "kubernetes_version" {
  description = "Kubernetes version"
  value       = var.kubernetes_version
}

# Output for generating Ansible inventory
output "ansible_inventory" {
  description = "Data for generating Ansible inventory"
  value = {
    bastion = {
      public_ip  = aws_instance.bastion.public_ip
      private_ip = aws_instance.bastion.private_ip
    }
    controllers = [
      for i, instance in aws_instance.controllers : {
        hostname   = "master-${i}"
        private_ip = instance.private_ip
        index      = i
      }
    ]
    workers = [
      for i, instance in aws_instance.workers : {
        hostname   = "worker-${i}"
        private_ip = instance.private_ip
        pod_cidr   = "10.200.${i}.0/24"
        index      = i
      }
    ]
    api_lb_dns        = aws_lb.kubernetes_api.dns_name
    cluster_name      = var.cluster_name
    pod_cidr          = var.pod_cidr
    service_cidr      = var.service_cidr
    kubernetes_version = var.kubernetes_version
  }
}
