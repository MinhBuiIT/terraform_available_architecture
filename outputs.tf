output "region" {
  description = "AWS region"
  value       = var.region
}

output "alb_url" {
  description = "Link truy cập ALB"
  value       = "http://${module.lb.alb_dns_name}"
}
