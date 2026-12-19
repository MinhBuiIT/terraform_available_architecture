output "vpc_id" {
  description = "ID của VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "CIDR block của VPC"
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "Danh sách ID của các public subnet"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Danh sách ID của các private subnet"
  value       = aws_subnet.private[*].id
}

output "internet_gateway_id" {
  description = "ID của Internet Gateway"
  value       = aws_internet_gateway.this.id
}

output "nat_gateway_ids" {
  description = "Danh sách ID của các NAT Gateway"
  value       = aws_nat_gateway.this[*].id
}

output "nat_gateway_public_ips" {
  description = "Danh sách địa chỉ IP công khai (EIP) của các NAT Gateway"
  value       = aws_eip.this[*].public_ip
}

output "public_route_table_id" {
  description = "ID của public route table"
  value       = aws_route_table.public.id
}

output "private_route_table_ids" {
  description = "Danh sách ID của các private route table"
  value       = aws_route_table.private[*].id
}
