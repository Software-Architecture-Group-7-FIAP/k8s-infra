terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Bucket criado na Fase 3 e reaproveitado (custo ~0). Chave nova, isolada do state antigo.
  backend "s3" {
    bucket       = "auto-shop-tfstate-035611741563-use1"
    key          = "k8s-infra/fase4/platform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "auto-shop"
      Phase     = "fase-4"
      ManagedBy = "terraform"
      Repo      = "k8s-infra"
    }
  }
}
