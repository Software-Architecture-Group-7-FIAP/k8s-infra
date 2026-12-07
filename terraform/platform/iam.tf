data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "k3s_node" {
  name               = "${var.name}-k3s-node"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# Acesso ao shell da EC2 pelo Session Manager (sem SSH, sem chave, sem porta 22).
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.k3s_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# A EC2 publica o proprio kubeconfig no SSM ao subir (user data). So escrita, so esse parametro.
data "aws_iam_policy_document" "publish_kubeconfig" {
  statement {
    actions   = ["ssm:PutParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${local.kubeconfig_parameter}"]
  }
}

resource "aws_iam_role_policy" "publish_kubeconfig" {
  name   = "publish-kubeconfig"
  role   = aws_iam_role.k3s_node.id
  policy = data.aws_iam_policy_document.publish_kubeconfig.json
}

# License key do New Relic (gravada a mao no SSM): lida pelos 3 servicos e pelo chart k8s/new-relic.yaml.
data "aws_iam_policy_document" "read_new_relic_key" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter/${var.name}/platform/new-relic-license-key"]
  }
}

resource "aws_iam_role_policy" "read_new_relic_key" {
  name   = "read-new-relic-key"
  role   = aws_iam_role.k3s_node.id
  policy = data.aws_iam_policy_document.read_new_relic_key.json
}

resource "aws_iam_instance_profile" "k3s_node" {
  name = "${var.name}-k3s-node"
  role = aws_iam_role.k3s_node.name
}
