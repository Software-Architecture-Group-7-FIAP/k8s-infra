# Login do cliente (lambda-auth) e APIs dos servicos.
# So entra no gateway o que esta listado aqui; /internal fica de fora.
locals {
  # O token do admin e HS256 e o authorizer nativo so aceita RSA: cada servico valida o proprio token.
  admin_resources = {
    "os-service"        = ["auth", "customers", "vehicles", "service-orders"]
    "billing-service"   = ["budgets"]
    "execution-service" = ["products", "services", "executions"]
  }

  api_paths = toset(flatten([
    for env in var.environments : [
      for service, resources in local.admin_resources : concat(
        [for resource in resources : "ANY /${env}/${service}/${resource}"],
        [for resource in resources : "ANY /${env}/${service}/${resource}/{proxy+}"],
        ["GET /${env}/${service}/docs", "GET /${env}/${service}/openapi.json"],
      )
    ]
  ]))

  customer_paths = {
    for pair in setproduct(var.customer_auth_environments, ["", "/{id}"]) :
    "GET /${pair[0]}/os-service/customer/service-orders${pair[1]}" => pair[0]
  }
}

# Uma integracao para todas as rotas: o caminho recebido (/<ambiente>/<servico>/...) ja e o do ingress.
resource "aws_apigatewayv2_integration" "services" {
  api_id             = aws_apigatewayv2_api.edge.id
  integration_type   = "HTTP_PROXY"
  integration_method = "ANY"
  integration_uri    = "http://${aws_eip.k3s.public_ip}"

  request_parameters = {
    "overwrite:path" = "$request.path"
  }
}

resource "aws_apigatewayv2_route" "services" {
  for_each = local.api_paths

  api_id    = aws_apigatewayv2_api.edge.id
  route_key = each.key
  target    = "integrations/${aws_apigatewayv2_integration.services.id}"
}

# A funcao e criada no repo lambda-auth; o nome e a convencao entre os dois.
data "aws_lambda_function" "auth" {
  for_each = toset(var.customer_auth_environments)

  function_name = "${var.name}-auth-${each.key}"
}

resource "aws_lambda_permission" "gateway" {
  for_each = data.aws_lambda_function.auth

  statement_id  = "api-gateway"
  action        = "lambda:InvokeFunction"
  function_name = each.value.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.edge.execution_arn}/*"
}

resource "aws_apigatewayv2_integration" "auth" {
  for_each = data.aws_lambda_function.auth

  api_id                 = aws_apigatewayv2_api.edge.id
  integration_type       = "AWS_PROXY"
  integration_uri        = each.value.arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "customer_token" {
  for_each = aws_apigatewayv2_integration.auth

  api_id    = aws_apigatewayv2_api.edge.id
  route_key = "POST /${each.key}/auth/customer/token"
  target    = "integrations/${each.value.id}"
}

resource "aws_apigatewayv2_route" "well_known" {
  for_each = aws_apigatewayv2_integration.auth

  api_id    = aws_apigatewayv2_api.edge.id
  route_key = "GET /${each.key}/.well-known/{proxy+}"
  target    = "integrations/${each.value.id}"
}

# Ao criar ou mudar o authorizer, o gateway busca <issuer>/.well-known/openid-configuration nesta
# mesma API: a lambda-auth ja precisa publicar o mesmo issuer.
# Se a rota ainda nao tiver propagado, a criacao falha: repetir o apply.
resource "aws_apigatewayv2_authorizer" "customer" {
  for_each = toset(var.customer_auth_environments)

  api_id           = aws_apigatewayv2_api.edge.id
  name             = "customer-${each.key}"
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]

  jwt_configuration {
    issuer   = "${local.api_url}/${each.key}"
    audience = ["auto-shop-api"]
  }

  depends_on = [
    aws_apigatewayv2_api_mapping.api,
    aws_apigatewayv2_route.well_known,
    aws_apigatewayv2_stage.default,
    aws_lambda_permission.gateway,
  ]
}

resource "aws_apigatewayv2_route" "customer" {
  for_each = local.customer_paths

  api_id               = aws_apigatewayv2_api.edge.id
  route_key            = each.key
  target               = "integrations/${aws_apigatewayv2_integration.services.id}"
  authorization_type   = "JWT"
  authorizer_id        = aws_apigatewayv2_authorizer.customer[each.value].id
  authorization_scopes = ["customer"]
}
