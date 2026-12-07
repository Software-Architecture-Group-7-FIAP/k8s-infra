terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    newrelic = {
      source  = "newrelic/newrelic"
      version = "~> 3.102"
    }
  }

  backend "s3" {
    bucket       = "auto-shop-tfstate-035611741563-use1"
    key          = "k8s-infra/fase4/observability.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

# A User key vem de NEW_RELIC_API_KEY (lida do SSM na hora; ver README).
provider "newrelic" {
  account_id = var.account_id
  region     = "US"
}

variable "account_id" {
  description = "Conta do New Relic"
  type        = number
  default     = 8684974
}

variable "environments" {
  description = "Uma pagina do dashboard por ambiente"
  type        = list(string)
  default     = ["hml", "prod"]
}
