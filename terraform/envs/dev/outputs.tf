output "instance_id" {
  description = "ID of the K3s node."
  value       = module.k3s_node.instance_id
}

output "app_url" {
  description = "URL of the demo app, served by the Traefik ingress."
  value       = "http://${module.k3s_node.public_ip}/"
}

output "ssm_shell" {
  description = "Open a shell on the node (no SSH)."
  value       = "aws ssm start-session --region ${var.region} --target ${module.k3s_node.instance_id}"
}

output "ssm_api_tunnel" {
  description = "Forward the Kubernetes API to localhost:6443 (keep it running in its own terminal)."
  value       = "aws ssm start-session --region ${var.region} --target ${module.k3s_node.instance_id} --document-name AWS-StartPortForwardingSession --parameters portNumber=6443,localPortNumber=6443"
}
