output "instance_id" {
  description = "ID of the K3s node, used for SSM sessions."
  value       = aws_instance.node.id
}

output "public_ip" {
  description = "Public IP of the K3s node."
  value       = aws_instance.node.public_ip
}
