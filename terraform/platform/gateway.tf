# Borda HTTPS no dominio proprio (domain.tf). A URL execute-api segue ativa para links ja emitidos.
# Rotas publicas do billing-service aqui; login do cliente e APIs em gateway-routes.tf.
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

  # Login so com CPF: limite baixo contra varredura.
  dynamic "route_settings" {
    for_each = aws_apigatewayv2_route.customer_token

    content {
      route_key              = route_settings.value.route_key
      throttling_burst_limit = 5
      throttling_rate_limit  = 2
    }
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
