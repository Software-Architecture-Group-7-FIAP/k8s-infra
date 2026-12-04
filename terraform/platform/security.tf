resource "aws_security_group" "k3s" {
  name        = "${var.name}-k3s"
  description = "EC2 do k3s: HTTP/HTTPS do Traefik e API do Kubernetes. Sem SSH (acesso via SSM)."
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.name}-k3s" }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.k3s.id
  description       = "Traefik HTTP"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.k3s.id
  description       = "Traefik HTTPS"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "k8s_api" {
  for_each = toset(var.k8s_api_allowed_cidrs)

  security_group_id = aws_security_group.k3s.id
  description       = "API do k3s (certificado de cliente obrigatorio)"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 6443
  to_port           = 6443
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.k3s.id
  description       = "Saida para internet (imagens, SSM, AWS APIs)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
