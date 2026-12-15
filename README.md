# 基于 Linux 的网络监控与告警平台 —— 一键安装包

> 毕业设计展示版，不建议作为正式项目使用。

平台由四个组件构成，全部使用**官方二进制**安装，不依赖发行版仓库，任何 Linux + systemd 环境通用：

| 组件 | 作用 |
| --- | --- |
| Prometheus | 监控核心：每 30 秒拉取指标，存入内置时序数据库（保留 90 天） |
| node_exporter | 采集主机指标（CPU / 内存 / 磁盘 / 负载 / 网络流量） |
| blackbox_exporter | 网络连通性探测（ICMP Ping、TCP 端口） |
| Grafana | 可视化展示与告警中枢（告警规则、邮件通知、界面提示） |

## 目录结构

```
installer/
├── install.sh                 主脚本（检测 → 安装 → 配置 → 启动 → 自检）
├── conf/
│   ├── prometheus.yml.tpl     Prometheus 主配置模板
│   ├── blackbox.yml           探测模块（icmp / tcp_connect）
│   ├── grafana.ini.tpl        Grafana 关键配置模板（中文界面、SMTP 开关）
│   ├── provisioning/
│   │   ├── datasources/       数据源自动创建
│   │   ├── alerting/          7 条告警规则、中文邮件模板、通知策略
│   │   └── dashboards/        仪表盘自动加载配置
│   └── dashboards/            主机监控仪表盘 + 网络探测面板
└── systemd/                   四个服务的 unit（Restart=always，异常自动拉起）
```

模板中的 `@XXX@` 为占位符，安装时由 `install.sh` 替换为实际值。

## 使用方法

```bash
sudo bash install.sh --check      # 仅检测环境，不做任何改动
sudo bash install.sh              # 完整安装
sudo bash install.sh --uninstall  # 卸载（保留监控数据）
sudo bash install.sh --purge      # 卸载并删除监控数据
```

可选参数：

| 参数 | 说明 | 默认值 |
| --- | --- | --- |
| `--host <IP>` | 被监控主机 IP | 自动检测 |
| `--email <邮箱>` | 告警通知收件地址 | `admin@example.com`（占位） |

可用环境变量覆盖的参数：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `PROM_VERSION` | 2.45.3 | Prometheus 版本 |
| `NODE_EXPORTER_VERSION` | 1.7.0 | node_exporter 版本 |
| `BLACKBOX_VERSION` | 0.24.0 | blackbox_exporter 版本 |
| `GRAFANA_VERSION` | 13.4.0 | Grafana 版本 |
| `PROM_PORT` / `NODE_PORT` / `BLACKBOX_PORT` / `GRAFANA_PORT` | 9090 / 9100 / 9115 / 3000 | 各组件端口，均可自定义 |
| `RETENTION` | 90d | 监控数据保留期 |
| `DNS_TARGET` | 223.5.5.5 | ICMP 探测的公共 DNS 目标 |
| `GITHUB_BASE` | https://github.com | 下载源，国内网络可换镜像 |
| `GRAFANA_BASE` | https://dl.grafana.com/oss/release | Grafana 下载源 |

## 安装后

| 入口 | 地址 |
| --- | --- |
| Grafana 界面 | `http://<主机IP>:3000`（默认账号 `admin` / `admin`，首次登录请修改密码） |
| 采集目标状态 | `http://<主机IP>:9090/targets` |
| 告警规则 | `http://<主机IP>:3000/alerting/list` |

## 启用邮件通知

邮件通知默认关闭。启用步骤：

1. 编辑 `/etc/monitor/grafana.ini` 的 `[smtp]` 段，填写邮箱与 SMTP 授权码；
2. 重启服务：`sudo systemctl restart grafana-server`；
3. 重新安装时可加 `--email 收件地址` 指定通知对象。

告警邮件的主题与正文已内置中文模板（【告警触发】/【告警恢复】）。

## 设计要点

- **告警防抖**：每 2 分钟评估一次，最近 4 次采样中至少 3 次超阈值才触发，避免瞬时抖动误报。
- **服务自愈**：四个服务均配置 `Restart=always` + `RestartSec=5s`，进程异常退出后自动拉起。
- **ICMP 权限**：安装时自动为 blackbox_exporter 授予 `CAP_NET_RAW`，并在 unit 中以 `AmbientCapabilities` 兜底。
- **幂等性**：重复执行安装脚本会覆盖配置并重启服务，不会产生重复实例。

## 说明

- Grafana 13.4.0 官方包体积约 392MB，解压后约需 2GB 磁盘空间；国内网络建议配置镜像源。

## 许可

本仓库自身的代码与配置（`install.sh`、`conf/` 下的模板与自建仪表盘、`systemd/` 单元）以 MIT 协议发布，
详见 [LICENSE](LICENSE)。`conf/dashboards/node-exporter-full.json` 来自第三方开源项目，
以 Apache-2.0 协议再分发，详见 [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)。

