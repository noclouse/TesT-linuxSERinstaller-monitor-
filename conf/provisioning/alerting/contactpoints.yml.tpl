# 告警通知渠道（provisioning 自动加载）
# 主题与正文为 Go template 中文模板；能否发出取决于 grafana.ini 的 [smtp] 段

apiVersion: 1

contactPoints:
  - orgId: 1
    name: default
    receivers:
      - uid: default_email
        type: email
        disableResolveMessage: false
        settings:
          addresses: "@ALERT_EMAIL@"
          singleEmail: false
          subject: >-
            {{ if eq .Status "firing" }}【告警触发】{{ .GroupLabels.alertname }}{{ else }}【告警恢复】{{ .GroupLabels.alertname }}{{ end }}
          message: |-
            平台告警通知
            ====================================
            告警名称：{{ .GroupLabels.alertname }}
            当前状态：{{ if eq .Status "firing" }}触发中{{ else }}已恢复{{ end }}
            告警数量：触发 {{ len .Alerts.Firing }} 条 / 恢复 {{ len .Alerts.Resolved }} 条
            ------------------------------------
            {{ range .Alerts }}
            实例：{{ .Labels.instance }}
            级别：{{ if eq .Labels.severity "critical" }}严重{{ else }}警告{{ end }}
            说明：{{ .Annotations.summary }}
            开始时间：{{ .StartsAt.Format "2006-01-02 15:04:05" }}（UTC）
            {{ if eq .Status "resolved" }}恢复时间：{{ .EndsAt.Format "2006-01-02 15:04:05" }}（UTC）{{ end }}
            ------------------------------------
            {{ end }}
            查看详情：{{ .ExternalURL }}
