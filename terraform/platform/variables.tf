variable "region" {
  description = "Regiao AWS."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefixo dos recursos."
  type        = string
  default     = "auto-shop"
}

variable "instance_type" {
  description = "Tipo da EC2 do k3s. Comecar no menor viavel e subir so se os pods nao couberem."
  type        = string
  default     = "t3a.medium"
}

variable "root_volume_gb" {
  description = "Tamanho do disco gp3 da EC2 (imagens, containerd, logs)."
  type        = number
  default     = 20
}

variable "k3s_version" {
  description = "Versao do k3s. Mesma do cluster local (k3d) para paridade."
  type        = string
  default     = "v1.35.5+k3s1"
}

variable "vpc_cidr" {
  description = "CIDR da VPC da plataforma."
  type        = string
  default     = "10.90.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR da subnet publica (sem NAT: a EC2 sai pela internet com o proprio IP)."
  type        = string
  default     = "10.90.1.0/24"
}

variable "k8s_api_allowed_cidrs" {
  description = "Origens permitidas na API do k3s (6443). Aberta porque o deploy por push vem dos runners do GitHub, que nao tem IP fixo; o acesso exige certificado de cliente."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "github_platform_sub_prefix" {
  description = "Prefixo do claim sub do token OIDC deste repo. O GitHub usa sujeito imutavel (org@id/repo@id); conferir em GET /repos/{org}/{repo}/actions/oidc/customization/sub."
  type        = string
  default     = "repo:Software-Architecture-Group-7-FIAP@279547328/k8s-infra@1431503198"
}

variable "github_service_sub_prefixes" {
  description = "Prefixos do claim sub (formato imutavel) dos repos de servico que fazem deploy no k3s."
  type        = list(string)
  default = [
    "repo:Software-Architecture-Group-7-FIAP@279547328/os-service@1483781259",
    "repo:Software-Architecture-Group-7-FIAP@279547328/billing-service@1483781327",
    "repo:Software-Architecture-Group-7-FIAP@279547328/execution-service@1483781411",
  ]
}

variable "private_subnet_cidrs" {
  description = "Subnets privadas (sem rota para a internet) para bancos gerenciados. O Aurora exige 2 AZs."
  type        = list(string)
  default     = ["10.90.11.0/24", "10.90.12.0/24"]
}

variable "environments" {
  description = "Ambientes expostos na borda (prefixo do ingress: /<ambiente>/<servico>)."
  type        = list(string)
  default     = ["hml", "prod"]
}

variable "customer_auth_environments" {
  description = "Ambientes com login do cliente no gateway. O authorizer consulta a lambda-auth ao ser criado: incluir prod so depois de o codigo dela estar publicado la."
  type        = list(string)
  default     = ["hml", "prod"]
}

variable "domain" {
  description = "Dominio registrado no Registro.br."
  type        = string
  default     = "oficina-workshop.com.br"
}

variable "github_edge_sub_prefixes" {
  description = "Prefixos do claim sub (formato imutavel) dos outros repos com Terraform."
  type        = list(string)
  default = [
    "repo:Software-Architecture-Group-7-FIAP@279547328/lambda-auth@1418895421",
    "repo:Software-Architecture-Group-7-FIAP@279547328/frontend@1487802326",
  ]
}

variable "state_bucket" {
  description = "Bucket do state do Terraform, criado na Fase 3."
  type        = string
  default     = "auto-shop-tfstate-035611741563-use1"
}
