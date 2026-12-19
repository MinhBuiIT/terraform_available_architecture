resource "aws_vpc" "this" {
  cidr_block           = var.cidr_vpc
  region               = var.region
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-VPC"
    }
  )
}


resource "aws_subnet" "public" {
  count                   = length(var.public_subnets)
  availability_zone       = var.available_zones[count.index]
  cidr_block              = var.public_subnets[count.index]
  vpc_id                  = aws_vpc.this.id
  map_public_ip_on_launch = true
  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-public-subnet-${count.index}"
    }
  )

}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.name_prefix}-IG"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

}

resource "aws_route" "public" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  count          = length(var.public_subnets)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}



resource "aws_subnet" "private" {
  count             = length(var.private_subnets)
  availability_zone = var.available_zones[count.index]
  cidr_block        = var.private_subnets[count.index]
  vpc_id            = aws_vpc.this.id
  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-private-subnet-${count.index}"
    }
  )
}

resource "aws_eip" "this" {
  count      = length(var.private_subnets)
  domain     = "vpc"
  depends_on = [aws_internet_gateway.this]
  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-eip-${count.index}"
    }
  )
}

resource "aws_nat_gateway" "this" {
  count         = length(aws_subnet.public)
  allocation_id = aws_eip.this[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags = merge(
    var.tag,
    {
      Name = "${var.name_prefix}-NAT-${count.index}"
    }
  )
  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "private" {
  count  = length(var.private_subnets)
  vpc_id = aws_vpc.this.id
}

resource "aws_route" "private" {
  count                  = length(var.private_subnets)
  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_nat_gateway.this[count.index].id
}

resource "aws_route_table_association" "private" {
  count          = length(var.private_subnets)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}
