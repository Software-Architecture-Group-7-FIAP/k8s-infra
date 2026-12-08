# Contrato com os repos de servico: o que a plataforma publica no SSM para eles consumirem
# no proprio Terraform (sem ler o state deste repo).
locals {
  platform_parameters = {
    "vpc-id"                 = aws_vpc.this.id
    "private-subnet-ids"     = join(",", aws_subnet.private[*].id)
    "node-security-group-id" = aws_security_group.k3s.id
    "node-role-name"         = aws_iam_role.k3s_node.name
    "public-ip"              = aws_eip.k3s.public_ip
    "gateway-url"            = local.api_url
    "certificate-arn"        = aws_acm_certificate_validation.public.certificate_arn
  }
}

resource "aws_ssm_parameter" "platform" {
  for_each = local.platform_parameters

  name  = "/${var.name}/platform/${each.key}"
  type  = each.key == "private-subnet-ids" ? "StringList" : "String"
  value = each.value
}
