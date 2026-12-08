# k8s-infra

Plataforma Kubernetes do sistema da oficina mecânica (Tech Challenge SOAT, Fase 4): **um nó k3s numa EC2**, provisionado com Terraform. Visão geral do sistema: [arquitetura da Fase 4](https://github.com/Software-Architecture-Group-7-FIAP/.github/blob/main/docs/arquitetura.md).

> A versão da Fase 3 (EKS, VPC com NAT, módulos e esteira próprios) está preservada na tag [`fase-3`](../../tree/fase-3). Na Fase 4 o repositório foi reescrito para caber nos créditos da AWS (ver "Custo").

```mermaid
flowchart LR
    net([Internet]) -- HTTPS --> gw[API Gateway]
    gw --> lam[lambda-auth]
    gw & lam -- HTTP --> traefik
    gh[GitHub Actions] -- "deploy (6443)" --> ec2
    subgraph vpc[VPC]
        subgraph ec2["EC2 com k3s"]
            traefik[Traefik] --> apps
            subgraph apps["Namespaces auto-shop-hml e auto-shop-prod"]
                os[os-service]
                bill[billing-service]
                exec[execution-service]
            end
        end
        subgraph priv[Subnets privadas]
            aurora[(Aurora)]
        end
    end
    os --> aurora
    ec2 --> ext[DynamoDB, SQS, SNS, SSM<br/>e New Relic]
```

## O que é criado

| Recurso | Detalhe |
|---|---|
| VPC `10.90.0.0/16` | 1 subnet pública + Internet Gateway. **Sem NAT Gateway** (a EC2 sai pela internet com o próprio IP). 2 subnets privadas (2 AZs, sem rota para a internet) para bancos gerenciados. |
| EC2 `t3a.medium` | Amazon Linux 2023, disco gp3 de 20 GB criptografado, IMDSv2 obrigatório. |
| k3s `v1.35.5+k3s1` | Servidor único, com Traefik (ingress) e metrics-server (HPA). Mesma versão do cluster local (k3d). |
| Elastic IP | IP fixo: sobrevive a stop/start e entra no certificado da API (`--tls-san`). |
| Security group | 80/443 (Traefik) e 6443 (API do k3s, exige certificado de cliente). **Sem porta 22.** |
| IAM | Role da EC2 com `AmazonSSMManagedInstanceCore` (shell pelo Session Manager) e permissão para gravar só o próprio kubeconfig e ler a license key do New Relic no SSM. |
| Role `auto-shop-github-platform` | Assumida via OIDC pelo workflow `platform` (só da `main` deste repo): liga/desliga só esta EC2 e lê o kubeconfig. O provider OIDC do GitHub já existia na conta e é só referenciado. |
| Role `auto-shop-github-deploy` | Assumida via OIDC pelo job `deploy` dos 3 serviços, só nos environments `hml`/`prod`. Só lê o kubeconfig. |
| Roles `auto-shop-github-terraform-plan` e `-apply` | Pipeline de Terraform dos 6 repositórios, via OIDC. A `plan` só lê a conta e grava o plano e o lock no bucket do state. A `apply` é administradora e só aceita jobs do environment `infra`, que exige aprovação. |
| SES | Identidade do domínio `oficina-workshop.com.br`, remetente dos e-mails do `os-service`. Os 3 CNAMEs do DKIM ficam no Registro.br (output `dkim_records`). |
| API Gateway `auto-shop-edge` | HTTP API em `https://api.oficina-workshop.com.br/{hml,prod}` (`terraform/platform/domain.tf`; a URL `execute-api` continua ativa), throttling de 10 req/s (burst 20). Encaminha as páginas públicas do billing-service, as APIs dos 3 serviços (lista fixa, sem `/internal`) e o login do cliente na `lambda-auth`. As rotas `/os-service/customer/*` exigem o JWT do cliente (authorizer nativo); o token do admin é validado por cada serviço. Cobrado por requisição. |
| SSM `/auto-shop/k3s/kubeconfig` | Kubeconfig (SecureString) apontando para o IP público, gravado pela EC2 na primeira inicialização. |

## Contrato com os serviços (SSM)

Os repos de serviço leem estes parâmetros no próprio Terraform, sem acessar o state daqui:

| Parâmetro | Uso |
|---|---|
| `/auto-shop/platform/vpc-id` | VPC dos recursos do serviço |
| `/auto-shop/platform/private-subnet-ids` | DB subnet group (Aurora) |
| `/auto-shop/platform/node-security-group-id` | Origem liberada no SG do banco |
| `/auto-shop/platform/node-role-name` | Role da EC2: cada serviço anexa a policy dos próprios recursos (DynamoDB, SQS, SNS). Os pods usam essa role pelo IMDS. |
| `/auto-shop/platform/public-ip` | IP público (ingress) |
| `/auto-shop/platform/gateway-url` | URL HTTPS da borda (API Gateway), base dos links públicos |
| `/auto-shop/platform/certificate-arn` | Certificado ACM de `api.`, `app-hml.` e `app.`, usado pelo CloudFront do `frontend` |
| `/auto-shop/platform/new-relic-license-key` | Envio de dados ao New Relic (SecureString, gravada à mão) |
| `/auto-shop/platform/new-relic-user-key` | Terraform do dashboard e dos alertas (SecureString, gravada à mão; a EC2 não lê) |

O state fica no bucket `auto-shop-tfstate-035611741563-use1`, com lock nativo do S3: `k8s-infra/fase4/platform.tfstate` para a plataforma e `k8s-infra/fase4/observability.tfstate` para o dashboard e os alertas.

## Uso

`terraform/platform` é aplicado pela pipeline: o merge em `main` que muda o Terraform roda o `plan`, espera aprovação no environment `infra` e aplica exatamente aquele plano. Todo PR roda `fmt` e `validate`, sem credencial da AWS.

Só a primeira criação, numa conta vazia, é manual (CloudShell), porque as roles da pipeline nascem dela:

```bash
terraform -chdir=terraform/platform init
terraform -chdir=terraform/platform apply
```

O k3s leva cerca de 1 a 2 minutos para subir depois que a EC2 inicia. Para usar o `kubectl`:

```bash
aws ssm get-parameter --name /auto-shop/k3s/kubeconfig --with-decryption \
  --query Parameter.Value --output text > ~/.kube/auto-shop-aws.yaml
kubectl --kubeconfig ~/.kube/auto-shop-aws.yaml get nodes
```

Shell na EC2 (sem SSH): `aws ssm start-session --target <instance_id>` ou pelo console (EC2 > Connect > Session Manager).

## Ligar e desligar

Workflow `platform` (Actions > platform > Run workflow):

- `up`: liga a EC2 e espera o nó do k3s ficar `Ready` (lendo o kubeconfig do SSM).
- `down`: desliga a EC2.
- Agendado todo dia às 02:00 UTC (23h em Brasília) com `down`, para a plataforma não ficar ligada esquecida.

## Observabilidade (New Relic)

Cada serviço envia traces, erros, logs e eventos de negócio pelo próprio agente. Aqui ficam as partes comuns:

- `k8s/new-relic.yaml`: CPU, memória e estado dos pods (`nri-bundle` mínimo, instalado pelo helm-controller do k3s).
- `terraform/observability`: dashboard "Auto Shop - Saga" (uma página por ambiente) e alertas de falha em mensagem da saga, taxa de erro e latência. Os incidentes aparecem no painel, sem e-mail.

O chart é aplicado uma vez, na EC2 (Session Manager ou Run Command, como root), com o conteúdo de `k8s/new-relic.yaml` em `/tmp/new-relic.yaml`. A chave não é impressa:

```bash
k3s kubectl apply -f /tmp/new-relic.yaml
aws ssm get-parameter --region us-east-1 --name /auto-shop/platform/new-relic-license-key \
  --with-decryption --query Parameter.Value --output text | tr -d '\n' |
  k3s kubectl -n newrelic create secret generic new-relic-license --from-file=licenseKey=/dev/stdin
```

Dashboard e alertas, pelo CloudShell:

```bash
export NEW_RELIC_API_KEY=$(aws ssm get-parameter --name /auto-shop/platform/new-relic-user-key \
  --with-decryption --query Parameter.Value --output text)
terraform -chdir=terraform/observability init
terraform -chdir=terraform/observability apply
```

## Custo

A plataforma fica **desligada por padrão**. Com a EC2 parada, sobram o disco (~US$ 1,60/mês) e o Elastic IP (~US$ 3,60/mês). Ligada, a `t3a.medium` custa ~US$ 0,038/hora.

Regra de dimensionamento: começar na menor máquina viável e subir um degrau só se os pods deixarem de caber (OOM, pods pendentes).

## Decisões e riscos aceitos

- **API do k3s aberta (6443) para a internet:** o deploy por push sai dos runners do GitHub, que não têm IP fixo. O acesso exige certificado de cliente. Restringir está no backlog.
- **`ami` e `user_data` ignorados em mudanças:** uma AMI nova não pode recriar o cluster sem decisão explícita.
- **Nó único:** sem alta disponibilidade, por custo. O HPA escala pods dentro do nó.
