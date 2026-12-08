output "vpc_id" {
  description = "ID of the lab VPC."
  value       = aws_vpc.lab.id
}

output "subnet_ids" {
  description = "Public and private subnet IDs."
  value = {
    public  = aws_subnet.public.id
    private = aws_subnet.private.id
  }
}

output "route_table_ids" {
  description = "Public and private route table IDs."
  value = {
    public  = aws_route_table.public.id
    private = aws_route_table.private.id
  }
}

output "nat_gateway_id" {
  description = "Public NAT Gateway ID."
  value       = aws_nat_gateway.public.id
}

output "nat_public_ip" {
  description = "Elastic IP that appears as the EC2 instance's public egress address."
  value       = aws_eip.nat.public_ip
}

output "security_group_id" {
  description = "ID of the security group attached to the private instance."
  value       = aws_security_group.instance.id
}

output "instance_id" {
  description = "ID of the private EC2 instance."
  value       = aws_instance.private.id
}

output "instance_private_ip" {
  description = "Private IPv4 address of the EC2 instance."
  value       = aws_instance.private.private_ip
}
