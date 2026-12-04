# Role assumida pelo job "deploy" dos servicos (workflow reutilizavel do repo .github).
# So aceita jobs nos environments hml/prod dos repos de servico; so le o kubeconfig.
locals {
  deploy_subjects = flatten([
    for prefix in var.github_service_sub_prefixes : [
      for env in ["hml", "prod"] : "${prefix}:environment:${env}"
    ]
  ])
}

data "aws_iam_policy_document" "github_deploy_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.deploy_subjects
    }
  }
}

resource "aws_iam_role" "github_deploy" {
  name                 = "${var.name}-github-deploy"
  assume_role_policy   = data.aws_iam_policy_document.github_deploy_assume.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "github_deploy" {
  statement {
    sid       = "ReadKubeconfig"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${local.kubeconfig_parameter}"]
  }
}

resource "aws_iam_role_policy" "github_deploy" {
  name   = "read-kubeconfig"
  role   = aws_iam_role.github_deploy.id
  policy = data.aws_iam_policy_document.github_deploy.json
}
