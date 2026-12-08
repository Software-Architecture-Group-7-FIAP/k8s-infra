# Dominio proprio. O DNS fica no Registro.br (CNAMEs criados a mao), sem zona no Route 53.
locals {
  api_domain = "api.${var.domain}"
  api_url    = "https://${local.api_domain}"
}

# Um certificado para a API e para os fronts (o repo frontend le o ARN no SSM).
resource "aws_acm_certificate" "public" {
  domain_name               = local.api_domain
  subject_alternative_names = [for host in ["app-hml", "app"] : "${host}.${var.domain}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_acm_certificate_validation" "public" {
  certificate_arn = aws_acm_certificate.public.arn
}

# Criado na Fase 3 e importado: o destino do CNAME de api. continua o mesmo.
resource "aws_apigatewayv2_domain_name" "api" {
  domain_name = local.api_domain

  domain_name_configuration {
    certificate_arn = aws_acm_certificate_validation.public.certificate_arn
    endpoint_type   = "REGIONAL"
    security_policy = "TLS_1_2"
  }
}

resource "aws_apigatewayv2_api_mapping" "api" {
  api_id      = aws_apigatewayv2_api.edge.id
  domain_name = aws_apigatewayv2_domain_name.api.id
  stage       = aws_apigatewayv2_stage.default.id
}

output "certificate_validation_records" {
  description = "CNAMEs de validacao do certificado, para o Registro.br."
  value = {
    for option in aws_acm_certificate.public.domain_validation_options :
    option.domain_name => "${option.resource_record_name} -> ${option.resource_record_value}"
  }
}

output "api_cname_target" {
  description = "Destino do CNAME de api., no Registro.br."
  value       = aws_apigatewayv2_domain_name.api.domain_name_configuration[0].target_domain_name
}
