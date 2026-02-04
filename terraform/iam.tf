# IAM Roles and Policies for Kubernetes Nodes

# IAM Role for Kubernetes Nodes
resource "aws_iam_role" "kubernetes_node" {
  name = "${var.cluster_name}-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.cluster_name}-node-role"
  }
}

# IAM Policy for EC2 Describe operations (needed for cloud provider)
resource "aws_iam_role_policy" "kubernetes_node_ec2" {
  name = "${var.cluster_name}-node-ec2-policy"
  role = aws_iam_role.kubernetes_node.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeRegions",
          "ec2:DescribeRouteTables",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeVolumes",
          "ec2:DescribeVpcs",
          "ec2:DescribeTags",
          "ec2:DescribeNetworkInterfaces"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateRoute",
          "ec2:DeleteRoute",
          "ec2:ReplaceRoute"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:ModifyInstanceAttribute",
          "ec2:DescribeInstanceAttribute"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Policy for ECR access (optional, for pulling images)
resource "aws_iam_role_policy" "kubernetes_node_ecr" {
  name = "${var.cluster_name}-node-ecr-policy"
  role = aws_iam_role.kubernetes_node.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage"
        ]
        Resource = "*"
      }
    ]
  })
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "kubernetes_node" {
  name = "${var.cluster_name}-node-profile"
  role = aws_iam_role.kubernetes_node.name

  tags = {
    Name = "${var.cluster_name}-node-profile"
  }
}
