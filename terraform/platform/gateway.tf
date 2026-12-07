# Borda HTTPS sem dominio proprio (URL execute-api). O webhook do Mercado Pago exige HTTPS.
# Por enquanto so as rotas publicas do billing-service; as rotas com JWT entram na 5.6.
# HTTP API cobra por requisicao: custo zero parado.
resource "aws_apigatewayv2_api" "edge" {
  name          = "${var.name}-edge"
  protocol_type = "HTTP"
  description   = "Borda HTTPS dos microsservicos (Fase 4)"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.edge.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_burst_limit = 20
    throttling_rate_limit  = 10
  }
}

resource "aws_apigatewayv2_integration" "billing_public" {
  for_each = toset(var.environments)

  api_id             = aws_apigatewayv2_api.edge.id
  integration_type   = "HTTP_PROXY"
  integration_method = "ANY"
  integration_uri    = "http://${aws_eip.k3s.public_ip}/${each.key}/billing-service/public/{proxy}"
}

resource "aws_apigatewayv2_route" "billing_public" {
  for_each = toset(var.environments)

  api_id    = aws_apigatewayv2_api.edge.id
  route_key = "ANY /${each.key}/billing-service/public/{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.billing_public[each.key].id}"
}
