# Roles do workflow reutilizavel terraform-apply.yml (repo .github).
# plan: so leitura, a partir da branch protegida que aplica. apply: administrador, porque o Terraform
# cria IAM; so aceita jobs do environment infra, que exige aprovacao humana no GitHub.
locals {
  terraform_sub_prefixes = concat(var.github_service_sub_prefixes, var.github_edge_sub_prefixes)

  terraform_subjects = {
    plan = concat(
      ["${var.github_platform_sub_prefix}:ref:refs/heads/main"],
      [for prefix in local.terraform_sub_prefixes : "${prefix}:ref:refs/heads/develop"],
    )
    apply = [
      for prefix in concat([var.github_platform_sub_prefix], local.terraform_sub_prefixes) :
      "${prefix}:environment:infra"
    ]
  }

  terraform_policies = {
    plan  = "arn:aws:iam::aws:policy/ReadOnlyAccess"
    apply = "arn:aws:iam::aws:policy/AdministratorAccess"
  }

  state_bucket_arn = "arn:aws:s3:::${var.state_bucket}"
}

data "aws_iam_policy_document" "github_terraform_assume" {
  for_each = local.terraform_subjects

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
      values   = each.value
    }
  }
}

resource "aws_iam_role" "github_terraform" {
  for_each = local.terraform_subjects

  name                 = "${var.name}-github-terraform-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.github_terraform_assume[each.key].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "github_terraform" {
  for_each = local.terraform_policies

  role       = aws_iam_role.github_terraform[each.key].name
  policy_arn = each.value
}

# O plan trava o state e guarda o arquivo de plano; nao grava o state.
data "aws_iam_policy_document" "github_terraform_plan" {
  statement {
    sid       = "StateLock"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_bucket_arn}/*.tflock"]
  }

  statement {
    sid       = "KeepPlan"
    actions   = ["s3:PutObject"]
    resources = ["${local.state_bucket_arn}/plans/*"]
  }
}

resource "aws_iam_role_policy" "github_terraform_plan" {
  name   = "state-lock-and-plan"
  role   = aws_iam_role.github_terraform["plan"].id
  policy = data.aws_iam_policy_document.github_terraform_plan.json
}
