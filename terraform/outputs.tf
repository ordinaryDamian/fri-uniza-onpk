output "instance_id" {
  description = "ID EC2 instancie"
  value       = aws_instance.main.id
}

output "public_ip" {
  description = "Verejna IPv4 EC2 instancie"
  value       = aws_instance.main.public_ip
}

output "ssh_command" {
  description = "SSH prikaz pri pouziti kluca v SSH agentovi"
  value       = "ssh ubuntu@${aws_instance.main.public_ip}"
}

output "application_url" {
  description = "Adresa aplikacie dostupna z povolenej IPv4"
  value       = "http://${aws_instance.main.public_ip}:${var.app_node_port}"
}
