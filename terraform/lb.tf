# Network Load Balancer for Kubernetes API Server

resource "aws_lb" "kubernetes_api" {
  name               = "${var.cluster_name}-api-lb"
  internal           = false
  load_balancer_type = "network"
  subnets            = aws_subnet.public[*].id

  enable_cross_zone_load_balancing = true

  tags = {
    Name = "${var.cluster_name}-api-lb"
  }
}

# Target Group for API Server
resource "aws_lb_target_group" "kubernetes_api" {
  name     = "${var.cluster_name}-api-tg"
  port     = 6443
  protocol = "TCP"
  vpc_id   = aws_vpc.main.id

  health_check {
    enabled             = true
    protocol            = "HTTPS"
    port                = "6443"
    path                = "/healthz"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    interval            = 10
  }

  tags = {
    Name = "${var.cluster_name}-api-tg"
  }
}

# Target Group Attachments for Controllers
resource "aws_lb_target_group_attachment" "kubernetes_api" {
  count = var.controller_count

  target_group_arn = aws_lb_target_group.kubernetes_api.arn
  target_id        = aws_instance.controllers[count.index].id
  port             = 6443
}

# Listener for API Server
resource "aws_lb_listener" "kubernetes_api" {
  load_balancer_arn = aws_lb.kubernetes_api.arn
  port              = 6443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.kubernetes_api.arn
  }

  tags = {
    Name = "${var.cluster_name}-api-listener"
  }
}
