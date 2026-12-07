# Sem destino de notificacao: os incidentes aparecem no painel.
resource "newrelic_alert_policy" "services" {
  name                = "Auto Shop - Servicos"
  incident_preference = "PER_CONDITION_AND_TARGET"
}

locals {
  alerts = {
    "Mensagem da saga com falha" = {
      query       = "FROM Log SELECT count(*) WHERE entity.name LIKE '%-service-%' AND level = 'ERROR' AND (message LIKE 'Falha em %' OR message LIKE 'Comandos da OS %') FACET entity.name"
      threshold   = 0
      duration    = 60
      occurrences = "at_least_once"
    }
    "Taxa de erro das APIs acima de 10%" = {
      query       = "FROM Transaction SELECT percentage(count(*), WHERE error IS true) WHERE appName LIKE '%-service-%' AND transactionType = 'Web' FACET appName"
      threshold   = 10
      duration    = 300
      occurrences = "all"
    }
    # Janela longa: a primeira chamada depois da pausa do Aurora demora.
    "Latencia p95 acima de 3 s" = {
      query       = "FROM Transaction SELECT percentile(duration, 95) WHERE appName LIKE '%-service-%' AND transactionType = 'Web' FACET appName"
      threshold   = 3
      duration    = 600
      occurrences = "all"
    }
  }
}

resource "newrelic_nrql_alert_condition" "services" {
  for_each = local.alerts

  policy_id          = newrelic_alert_policy.services.id
  name               = each.key
  aggregation_window = 60
  aggregation_method = "event_timer"
  aggregation_timer  = 60

  # Plataforma desligada: fecha o incidente em vez de deixa-lo aberto.
  expiration_duration            = 600
  close_violations_on_expiration = true
  violation_time_limit_seconds   = 86400

  nrql {
    query = each.value.query
  }

  critical {
    operator              = "above"
    threshold             = each.value.threshold
    threshold_duration    = each.value.duration
    threshold_occurrences = each.value.occurrences
  }
}
