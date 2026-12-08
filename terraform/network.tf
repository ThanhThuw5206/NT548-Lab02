data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}

locals {
  availability_zone = coalesce(var.availability_zone, sort(data.aws_availability_zones.available.names)[0])
}

resource "aws_vpc" "lab" {
  # checkov:skip=CKV2_AWS_11:This short-lived lab verifies NAT using a Session Manager HTTPS request. Flow Log storage is outside the lab scope.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.name_prefix}-vpc" }
}

resource "aws_default_security_group" "restricted" {
  vpc_id = aws_vpc.lab.id

  tags = { Name = "${var.name_prefix}-default-restricted" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.lab.id
  availability_zone       = local.availability_zone
  cidr_block              = var.public_subnet_cidr
  map_public_ip_on_launch = false

  tags = { Name = "${var.name_prefix}-public" }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.lab.id
  availability_zone       = local.availability_zone
  cidr_block              = var.private_subnet_cidr
  map_public_ip_on_launch = false

  tags = { Name = "${var.name_prefix}-private" }
}

resource "aws_internet_gateway" "public" {
  vpc_id = aws_vpc.lab.id

  tags = { Name = "${var.name_prefix}-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id

  tags = { Name = "${var.name_prefix}-public-rt" }
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.public.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = { Name = "${var.name_prefix}-nat-eip" }
}

resource "aws_nat_gateway" "public" {
  connectivity_type = "public"
  subnet_id         = aws_subnet.public.id
  allocation_id     = aws_eip.nat.id

  tags = { Name = "${var.name_prefix}-nat" }

  depends_on = [aws_route.public_default, aws_route_table_association.public]
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.lab.id

  tags = { Name = "${var.name_prefix}-private-rt" }
}

resource "aws_route" "private_default" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
