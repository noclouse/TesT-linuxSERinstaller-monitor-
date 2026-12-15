# Prometheus 数据源（provisioning 自动创建）
apiVersion: 1

datasources:
  - name: Prometheus
    uid: prometheus
    type: prometheus
    access: proxy
    url: http://127.0.0.1:@PROM_PORT@
    isDefault: true
    editable: false
    jsonData:
      httpMethod: POST
      timeInterval: 30s
