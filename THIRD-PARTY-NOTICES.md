# 第三方组件与许可声明

本仓库包含以下第三方成果。仓库自身的代码与配置以 MIT 协议发布（见 [LICENSE](LICENSE)），
本文件仅说明不属于本仓库原创的部分。

## 一、随仓库分发的第三方文件

### `conf/dashboards/node-exporter-full.json`

| 项目 | 内容 |
| --- | --- |
| 仪表盘名称 | Node Exporter Full |
| Grafana 仪表盘库 ID | 1860（`gnetId` 字段已保留在文件内） |
| 上游项目 | [rfmoz/grafana-dashboards](https://github.com/rfmoz/grafana-dashboards) |
| 许可 | **Apache License 2.0**，全文见 [licenses/Apache-2.0.txt](licenses/Apache-2.0.txt) |
| 归属声明 | 文件内 `links` 字段已保留指向 GitHub 上游与 Grafana 仪表盘页面的原始链接，未作改动 |
| 本仓库所做处理 | 由 Grafana 导出后原样随安装包分发；如与上游仓库存在差异，以本仓库内的版本为准 |

依据 Apache-2.0 第 4 条，再分发须满足：随附许可副本（已满足）、保留原作品的版权与归属声明（已满足）、
对修改过的文件标注改动（若后续修改此文件，请在本节注明改动内容）。

> 说明：Grafana 官方仪表盘库（grafana.com/grafana/dashboards）本身并未对仪表盘统一约定许可，
> 其许可由各作者自行决定。本文件所依据的是上游作者 rfmoz 在 GitHub 仓库中明确声明的 Apache-2.0。

### `conf/dashboards/net-probe.json`

本项目自行设计的网络探测仪表盘，不含第三方内容。

## 二、运行时下载、不随仓库分发的第三方软件

安装脚本 `install.sh` 在部署时从各项目官方站点下载下列软件的二进制文件，
**本仓库不包含、不再分发这些二进制文件**：

| 组件 | 版本 | 许可 | 下载来源 |
| --- | --- | --- | --- |
| Prometheus | 2.45.3 | Apache-2.0 | github.com/prometheus/prometheus |
| node_exporter | 1.7.0 | Apache-2.0 | github.com/prometheus/node_exporter |
| blackbox_exporter | 0.24.0 | Apache-2.0 | github.com/prometheus/blackbox_exporter |
| Grafana | 13.4.0 | AGPL-3.0（自 8.0 起） | dl.grafana.com/oss/release |

由于本仓库不修改也不分发 Grafana 本体，AGPL-3.0 的源码公开义务不适用于本仓库。
使用者自行下载并运行 Grafana 时，应遵守其 AGPL-3.0 许可条款。

## 三、商标

Prometheus、Grafana 及其各自标识分别为其权利人的商标。本仓库仅在说明用途时提及这些名称，
不代表任何官方关联或授权。
