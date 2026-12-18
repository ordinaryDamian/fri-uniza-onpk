resource "aws_instance" "main" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.instance.id]
  key_name                    = aws_key_pair.main.key_name

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    app_node_port = var.app_node_port
    git_revision  = var.git_revision
    app_version   = var.app_version
  })

  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  depends_on = [
    aws_route.internet,
    aws_route_table_association.public
  ]

  tags = {
    Name = "${var.project_name}-ec2"
  }
}
