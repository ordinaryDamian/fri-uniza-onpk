resource "aws_security_group" "instance" {
  name_prefix = "${var.project_name}-"
  description = "SSH a frontend iba z povolenej IPv4 adresy"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.instance.id
  description       = "SSH z povolenej IPv4 adresy"

  cidr_ipv4   = var.allowed_cidr
  ip_protocol = "tcp"
  from_port   = 22
  to_port     = 22
}

resource "aws_vpc_security_group_ingress_rule" "frontend" {
  security_group_id = aws_security_group.instance.id
  description       = "TaskList frontend z povolenej IPv4 adresy"

  cidr_ipv4   = var.allowed_cidr
  ip_protocol = "tcp"
  from_port   = var.app_node_port
  to_port     = var.app_node_port
}

resource "aws_vpc_security_group_egress_rule" "internet" {
  security_group_id = aws_security_group.instance.id
  description       = "Odchadzajuce spojenia pre instalaciu a stahovanie images"

  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "-1"
}