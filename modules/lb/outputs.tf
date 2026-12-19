output "lb_target_group" {
  value = aws_lb_target_group.this
}

output "lb_security_group_id" {
  value = aws_security_group.sg_lb
}

output "alb_dns_name" {
  description = "DNS name của Application Load Balancer"
  value       = aws_lb.this.dns_name
}


