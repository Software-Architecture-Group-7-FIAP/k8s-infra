locals {
  kubeconfig_parameter = "/${var.name}/k3s/kubeconfig"
}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# IP fixo: sobrevive a stop/start da EC2 e entra no certificado da API do k3s.
resource "aws_eip" "k3s" {
  domain = "vpc"

  tags = { Name = "${var.name}-k3s" }
}

resource "aws_instance" "k3s" {
  ami                    = nonsensitive(data.aws_ssm_parameter.al2023_ami.value)
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.k3s.id]
  iam_instance_profile   = aws_iam_instance_profile.k3s_node.name

  user_data = templatefile("${path.module}/user-data.sh.tftpl", {
    k3s_version          = var.k3s_version
    public_ip            = aws_eip.k3s.public_ip
    region               = var.region
    kubeconfig_parameter = local.kubeconfig_parameter
  })

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_gb
    encrypted             = true
    delete_on_termination = true
  }

  tags = { Name = "${var.name}-k3s" }

  lifecycle {
    # AMI nova nao deve recriar o cluster; atualizar a AMI e uma decisao explicita.
    ignore_changes = [ami, user_data]
  }
}

resource "aws_eip_association" "k3s" {
  instance_id   = aws_instance.k3s.id
  allocation_id = aws_eip.k3s.id
}
