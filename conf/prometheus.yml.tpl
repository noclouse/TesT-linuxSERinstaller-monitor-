# Prometheus 主配置（由 install.sh 渲染生成，@xxx@ 为占位符）
# 告警规则由 Grafana 评估，故不配置 rule_files 与 alerting 段

global:
  scrape_interval: 30s
  evaluation_interval: 30s

scrape_configs:
  - job_name: "prometheus"          # 平台自监控
    static_configs:
      - targets: ["127.0.0.1:@PROM_PORT@"]

  - job_name: "linux_host"          # 主机指标：CPU / 内存 / 磁盘 / 负载 / 网络流量
    static_configs:
      - targets: ["@HOST_IP@:@NODE_PORT@"]

  - job_name: "icmp_probe"          # ICMP Ping：网关 + 公共 DNS
    metrics_path: /probe
    params:
      module: [icmp]
    static_configs:
      - targets:
          - "@GATEWAY@"
          - "@DNS_TARGET@"
    relabel_configs:
      - source_labels: [__address__]
        target_label: __param_target
      - source_labels: [__param_target]
        target_label: instance
      - target_label: __address__
        replacement: 127.0.0.1:@BLACKBOX_PORT@

  - job_name: "tcp_probe"           # TCP 端口：SSH / Prometheus / Grafana
    metrics_path: /probe
    params:
      module: [tcp_connect]
    static_configs:
      - targets:
          - "@HOST_IP@:22"
          - "@HOST_IP@:@PROM_PORT@"
          - "@HOST_IP@:@GRAFANA_PORT@"
    relabel_configs:
      - source_labels: [__address__]
        target_label: __param_target
      - source_labels: [__param_target]
        target_label: instance
      - target_label: __address__
        replacement: 127.0.0.1:@BLACKBOX_PORT@
