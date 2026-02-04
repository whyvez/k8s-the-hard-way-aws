# EC2 Instances for Kubernetes Cluster

# Generate SSH Key Pair
resource "tls_private_key" "ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "kubernetes" {
  key_name   = "${var.cluster_name}-key"
  public_key = var.ssh_public_key != "" ? var.ssh_public_key : tls_private_key.ssh.public_key_openssh

  tags = {
    Name = "${var.cluster_name}-key"
  }
}

# Save private key locally
resource "local_file" "ssh_private_key" {
  content         = tls_private_key.ssh.private_key_pem
  filename        = "${path.module}/../${var.cluster_name}-key.pem"
  file_permission = "0600"
}

# Bastion Host
resource "aws_instance" "bastion" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.bastion_instance_type
  key_name                    = aws_key_pair.kubernetes.key_name
  vpc_security_group_ids      = [aws_security_group.bastion.id]
  subnet_id                   = aws_subnet.public[0].id
  associate_public_ip_address = true

  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    delete_on_termination = true
  }

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname bastion
    echo "127.0.0.1 bastion" >> /etc/hosts
  EOF

  tags = {
    Name = "${var.cluster_name}-bastion"
    Role = "bastion"
  }
}

# Control Plane Nodes
resource "aws_instance" "controllers" {
  count = var.controller_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.controller_instance_type
  key_name               = aws_key_pair.kubernetes.key_name
  vpc_security_group_ids = [aws_security_group.controllers.id]
  subnet_id              = aws_subnet.private[count.index % 3].id
  iam_instance_profile   = aws_iam_instance_profile.kubernetes_node.name

  # Disable source/dest check for pod networking
  source_dest_check = false

  root_block_device {
    volume_size           = 50
    volume_type           = "gp3"
    delete_on_termination = true
  }

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname master-${count.index}
    echo "127.0.0.1 master-${count.index}" >> /etc/hosts

    # Set up hostname resolution for cluster
    cat >> /etc/hosts <<HOSTS
    # Kubernetes cluster nodes
    HOSTS
  EOF

  tags = {
    Name                   = "${var.cluster_name}-master-${count.index}"
    Role                   = "controller"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  }
}

# Worker Nodes
resource "aws_instance" "workers" {
  count = var.worker_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.worker_instance_type
  key_name               = aws_key_pair.kubernetes.key_name
  vpc_security_group_ids = [aws_security_group.workers.id]
  subnet_id              = aws_subnet.private[count.index % 3].id
  iam_instance_profile   = aws_iam_instance_profile.kubernetes_node.name

  # Disable source/dest check for pod networking
  source_dest_check = false

  root_block_device {
    volume_size           = 50
    volume_type           = "gp3"
    delete_on_termination = true
  }

  user_data = <<-EOF
    #!/bin/bash
    hostnamectl set-hostname worker-${count.index}
    echo "127.0.0.1 worker-${count.index}" >> /etc/hosts

    # Set pod CIDR for this worker (used by CNI)
    echo "POD_CIDR=10.200.${count.index}.0/24" >> /etc/environment
  EOF

  tags = {
    Name                   = "${var.cluster_name}-worker-${count.index}"
    Role                   = "worker"
    PodCIDR                = "10.200.${count.index}.0/24"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  }
}
