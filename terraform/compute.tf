data "aws_ssm_parameter" "al2023" {
  count = var.ami_id == null ? 1 : 0
  name  = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-ec2"
  description = "Security group for the private lab instance"
  vpc_id      = aws_vpc.lab.id

  tags = { Name = "${var.name_prefix}-ec2-sg" }
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.instance.id
  description       = "HTTPS to Systems Manager endpoints and the lab NAT test endpoint"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_instance" "private" {
  ami                         = var.ami_id == null ? data.aws_ssm_parameter.al2023[0].insecure_value : var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private.id
  vpc_security_group_ids      = [aws_security_group.instance.id]
  associate_public_ip_address = false
  iam_instance_profile        = var.instance_profile_name
  ebs_optimized               = true
  monitoring                  = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = { Name = "${var.name_prefix}-private-ec2" }

  depends_on = [aws_route.private_default, aws_route_table_association.private, aws_vpc_security_group_egress_rule.https]
}
