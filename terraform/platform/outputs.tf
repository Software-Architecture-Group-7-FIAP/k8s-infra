output "public_ip" {
  description = "IP publico fixo da plataforma (Traefik em 80/443, API do k3s em 6443)."
  value       = aws_eip.k3s.public_ip
}

output "instance_id" {
  description = "ID da EC2 (usar para stop/start e para o Session Manager)."
  value       = aws_instance.k3s.id
}

output "kubeconfig_parameter" {
  description = "Parametro SSM (SecureString) com o kubeconfig apontando para o IP publico."
  value       = local.kubeconfig_parameter
}
