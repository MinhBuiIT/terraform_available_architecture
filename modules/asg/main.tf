data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "http_sg" {
  name   = "${var.name_prefix}-allow-access-from-lb"
  vpc_id = var.vpc_id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [var.lb_security_group_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-asg-sg"
    }
  )
}

resource "aws_iam_role" "ssm" {
  name = "${var.name_prefix}-ec2-ssm-role"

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

  tags = var.tag
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm" {
  name = "${var.name_prefix}-ec2-ssm-profile"
  role = aws_iam_role.ssm.name
}

resource "aws_launch_template" "this" {
  name          = "${var.name_prefix}-template-ec2"
  instance_type = "t3.micro"
  image_id      = coalesce(var.ami_id, data.aws_ami.ubuntu.id)

  monitoring {
    enabled = true
  }

  iam_instance_profile {
    name = aws_iam_instance_profile.ssm.name
  }

  vpc_security_group_ids = [
    aws_security_group.http_sg.id
  ]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }
  user_data = filebase64("${path.module}/../../script/user_data.sh")

  tag_specifications {
    resource_type = "instance"
    tags = merge(
      var.tag,
      {
        Name = "${var.name_prefix}-ec2"
      }
    )
  }
}

resource "aws_autoscaling_group" "this" {
  name                = "${var.name_prefix}-asg"
  max_size            = var.max_asg
  min_size            = var.min_asg
  desired_capacity    = var.desired_asg
  health_check_type   = "ELB"
  target_group_arns   = [var.target_group_arn]
  vpc_zone_identifier = var.private_subnet_ids

  launch_template {
    id      = aws_launch_template.this.id
    version = "$Latest"
  }

  lifecycle { ignore_changes = [desired_capacity] }
}


resource "aws_autoscaling_policy" "this" {
  name                   = "${var.name_prefix}-asg-cpu-policy"
  autoscaling_group_name = aws_autoscaling_group.this.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 40.0
  }
}
