resource "aws_key_pair" "main" {
  key_name_prefix = "${var.project_name}-"
  public_key      = var.ssh_public_key

  tags = {
    Name = "${var.project_name}-ssh"
  }
}