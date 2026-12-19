resource "aws_security_group" "sg_lb" {
  name   = "allow_access_internet"
  vpc_id = var.vpc_id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_lb" "this" {
  name                       = "load-balancer-TF"
  internal                   = false
  load_balancer_type         = "application"
  subnets                    = var.public_subnets
  enable_deletion_protection = var.environment == "production"
  security_groups            = [aws_security_group.sg_lb.id]
  idle_timeout               = 60

  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-LB"
    }
  )
}

resource "aws_lb_target_group" "this" {
  vpc_id   = var.vpc_id
  port     = 80
  protocol = "HTTP"

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "this" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}
