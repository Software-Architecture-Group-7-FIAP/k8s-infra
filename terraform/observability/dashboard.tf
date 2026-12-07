# SagaStep e ServiceOrderStatus sao eventos de negocio do os-service.
resource "newrelic_one_dashboard" "saga" {
  name        = "Auto Shop - Saga"
  permissions = "public_read_only"

  dynamic "page" {
    for_each = var.environments

    content {
      name = page.value

      widget_billboard {
        title  = "Sagas (7 dias)"
        row    = 1
        column = 1
        width  = 4
        height = 3

        nrql_query {
          query = "FROM SagaStep SELECT filter(count(*), WHERE to_status = 'STARTED') AS 'Iniciadas', filter(count(*), WHERE to_status = 'COMPLETED') AS 'Concluídas', filter(count(*), WHERE to_status = 'COMPENSATED') AS 'Compensadas' WHERE appName = 'os-service-${page.value}' SINCE 7 days ago"
        }
      }

      widget_stacked_bar {
        title  = "Passos da saga"
        row    = 1
        column = 5
        width  = 4
        height = 3

        nrql_query {
          query = "FROM SagaStep SELECT count(*) WHERE appName = 'os-service-${page.value}' FACET to_status TIMESERIES"
        }
      }

      widget_bar {
        title  = "Mensagens consumidas por tipo"
        row    = 1
        column = 9
        width  = 4
        height = 3

        nrql_query {
          query = "FROM Transaction SELECT count(*) WHERE appName LIKE '%-service-${page.value}' AND name LIKE 'OtherTransaction/Message/%' FACET name LIMIT 20"
        }
      }

      widget_bar {
        title  = "Volume diário de OS"
        row    = 4
        column = 1
        width  = 4
        height = 3

        nrql_query {
          query = "FROM ServiceOrderStatus SELECT count(*) WHERE appName = 'os-service-${page.value}' AND from_status IS NULL FACET dateOf(timestamp) SINCE 7 days ago"
        }
      }

      widget_bar {
        title  = "Tempo médio por status (min)"
        row    = 4
        column = 5
        width  = 4
        height = 3

        nrql_query {
          query = "FROM ServiceOrderStatus SELECT average(seconds) / 60 WHERE appName = 'os-service-${page.value}' AND from_status IS NOT NULL FACET from_status SINCE 7 days ago"
        }
      }

      widget_table {
        title  = "Últimos passos"
        row    = 4
        column = 9
        width  = 4
        height = 3

        nrql_query {
          query = "FROM SagaStep SELECT service_order_id, from_status, to_status, saga_id WHERE appName = 'os-service-${page.value}' SINCE 7 days ago LIMIT 100"
        }
      }

      widget_line {
        title  = "Latência p95 das APIs (s)"
        row    = 7
        column = 1
        width  = 4
        height = 3

        nrql_query {
          query = "FROM Transaction SELECT percentile(duration, 95) WHERE appName LIKE '%-service-${page.value}' AND transactionType = 'Web' FACET appName TIMESERIES"
        }
      }

      widget_stacked_bar {
        title  = "Erros por serviço"
        row    = 7
        column = 5
        width  = 4
        height = 3

        nrql_query {
          query = "FROM TransactionError SELECT count(*) WHERE appName LIKE '%-service-${page.value}' FACET appName TIMESERIES"
        }
      }

      widget_table {
        title  = "Erros de integração e de mensagens"
        row    = 7
        column = 9
        width  = 4
        height = 3

        nrql_query {
          query = "FROM TransactionError SELECT count(*) WHERE appName LIKE '%-service-${page.value}' AND (error.class LIKE '%UpstreamError' OR error.class LIKE '%PaymentGatewayError' OR transactionName LIKE 'OtherTransaction/Message/%') FACET appName, transactionName, error.class SINCE 7 days ago"
        }
      }

      widget_line {
        title  = "CPU por pod (cores)"
        row    = 10
        column = 1
        width  = 4
        height = 3

        nrql_query {
          query = "FROM K8sContainerSample SELECT average(cpuUsedCores) WHERE clusterName = 'auto-shop' AND namespaceName = 'auto-shop-${page.value}' FACET podName TIMESERIES"
        }
      }

      widget_line {
        title  = "Memória por pod (MB)"
        row    = 10
        column = 5
        width  = 4
        height = 3

        nrql_query {
          query = "FROM K8sContainerSample SELECT average(memoryWorkingSetBytes) / 1e6 WHERE clusterName = 'auto-shop' AND namespaceName = 'auto-shop-${page.value}' FACET podName TIMESERIES"
        }
      }

      widget_line {
        title  = "Pods prontos"
        row    = 10
        column = 9
        width  = 4
        height = 3

        nrql_query {
          query = "FROM K8sPodSample SELECT uniqueCount(podName) WHERE clusterName = 'auto-shop' AND namespaceName = 'auto-shop-${page.value}' AND isReady = 1 FACET deploymentName TIMESERIES"
        }
      }
    }
  }
}

output "dashboard_url" {
  value = newrelic_one_dashboard.saga.permalink
}
