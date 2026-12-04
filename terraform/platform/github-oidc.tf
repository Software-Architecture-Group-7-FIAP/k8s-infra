# Provider OIDC do GitHub ja existe na conta (criado na Fase 3); so referenciado.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# Role assumida pelo workflow platform.yml deste repo, so a partir da main.
data "aws_iam_policy_document" "github_platform_assume" {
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
      values   = ["${var.github_platform_sub_prefix}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "github_platform" {
  name                 = "${var.name}-github-platform"
  assume_role_policy   = data.aws_iam_policy_document.github_platform_assume.json
  max_session_duration = 3600
}

# Ligar/desligar apenas a EC2 do k3s e ler o kubeconfig para o teste pos-ligar.
data "aws_iam_policy_document" "github_platform" {
  statement {
    sid       = "Describe"
    actions   = ["ec2:DescribeInstances", "ec2:DescribeInstanceStatus"]
    resources = ["*"]
  }

  statement {
    sid       = "StartStop"
    actions   = ["ec2:StartInstances", "ec2:StopInstances"]
    resources = [aws_instance.k3s.arn]
  }

  statement {
    sid       = "ReadKubeconfig"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${local.kubeconfig_parameter}"]
  }
}

resource "aws_iam_role_policy" "github_platform" {
  name   = "start-stop-k3s"
  role   = aws_iam_role.github_platform.id
  policy = data.aws_iam_policy_document.github_platform.json
}
