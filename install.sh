#!/usr/bin/env bash
#
# 基于 Linux 的网络监控与告警平台 —— 一键安装脚本
# 组件：Prometheus + node_exporter + blackbox_exporter + Grafana
# 方式：官方二进制 + systemd，不依赖发行版仓库
#
# 用法：
#   sudo bash install.sh                 完整安装
#   sudo bash install.sh --check         仅检测环境
#   sudo bash install.sh --uninstall     卸载（保留数据）
#   sudo bash install.sh --purge         卸载并删除数据
#   sudo bash install.sh --host <IP>     指定被监控主机 IP（默认自动检测）
#   sudo bash install.sh --email <邮箱>  告警收件地址（默认 admin@example.com）
#   sudo bash install.sh -h|--help       显示本帮助
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---- 可配置参数（均可用同名环境变量覆盖）----
PROM_VERSION="${PROM_VERSION:-2.45.3}"
NODE_EXPORTER_VERSION="${NODE_EXPORTER_VERSION:-1.7.0}"
BLACKBOX_VERSION="${BLACKBOX_VERSION:-0.24.0}"
GRAFANA_VERSION="${GRAFANA_VERSION:-13.4.0}"

PROM_PORT="${PROM_PORT:-9090}"
NODE_PORT="${NODE_PORT:-9100}"
BLACKBOX_PORT="${BLACKBOX_PORT:-9115}"
GRAFANA_PORT="${GRAFANA_PORT:-3000}"

INSTALL_DIR="${INSTALL_DIR:-/opt/monitor}"
CONF_DIR="${CONF_DIR:-/etc/monitor}"
DATA_DIR="${DATA_DIR:-/var/lib/monitor}"
LOG_DIR="${LOG_DIR:-/var/log/monitor}"
RETENTION="${RETENTION:-90d}"

DNS_TARGET="${DNS_TARGET:-223.5.5.5}"
ALERT_EMAIL="${ALERT_EMAIL:-admin@example.com}"
HOST_IP="${HOST_IP:-}"
GATEWAY="${GATEWAY:-}"

# 国内网络可换镜像，如 GITHUB_BASE=https://gh-proxy.com/https://github.com
GITHUB_BASE="${GITHUB_BASE:-https://github.com}"
GRAFANA_BASE="${GRAFANA_BASE:-https://dl.grafana.com/oss/release}"

MODE="install"

# ---- 输出 ----
log()  { printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"; }
ok()   { printf '  [OK] %s\n' "$*"; }
warn() { printf '  [!]  %s\n' "$*"; }
fail() { printf '  [X]  %s\n' "$*" >&2; }
die()  { fail "$*"; exit 1; }

usage() {
  sed -n '3,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ---- 环境检测 ----
detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64)  echo amd64 ;;
    aarch64|arm64) echo arm64 ;;
    *) die "不支持的架构：$(uname -m)（仅支持 x86_64 / aarch64）" ;;
  esac
}

detect_host_ip() {
  ip -4 -o addr show scope global 2>/dev/null \
    | awk '{print $4}' | cut -d/ -f1 | head -n1
}

detect_gateway() {
  ip route show default 2>/dev/null | awk '{print $3; exit}'
}

port_in_use() {
  local port="$1"
  if command -v ss >/dev/null 2>&1; then
    ss -ltn 2>/dev/null | grep -q ":${port} " && return 0
  elif command -v netstat >/dev/null 2>&1; then
    netstat -ltn 2>/dev/null | grep -q ":${port} " && return 0
  fi
  return 1
}

check_env() {
  log "检测运行环境"
  local errors=0

  if [ "$(id -u)" -eq 0 ]; then
    ok "root 权限"
  else
    fail "需要 root 权限，请用 sudo 运行"; errors=$((errors+1))
  fi

  local arch; arch="$(detect_arch)"
  ok "架构：${arch}"

  if [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1; then
    ok "systemd 可用"
  else
    fail "未检测到 systemd，本平台依赖 systemd 管理服务"; errors=$((errors+1))
  fi

  if command -v curl >/dev/null 2>&1; then
    ok "下载工具：curl"
  elif command -v wget >/dev/null 2>&1; then
    ok "下载工具：wget"
  else
    fail "缺少 curl 或 wget"; errors=$((errors+1))
  fi

  if command -v tar >/dev/null 2>&1; then
    ok "解压工具：tar"
  else
    fail "缺少 tar"; errors=$((errors+1))
  fi

  local avail
  avail="$(df -Pm /opt 2>/dev/null | awk 'NR==2 {print $4}')"
  if [ -n "${avail}" ] && [ "${avail}" -ge 3072 ]; then
    ok "磁盘空间：/opt 可用 ${avail} MB"
  else
    warn "/opt 可用空间不足 3GB（当前 ${avail:-未知} MB），Grafana 解压后约需 2GB"
  fi

  local p
  for p in "${PROM_PORT}" "${NODE_PORT}" "${BLACKBOX_PORT}" "${GRAFANA_PORT}"; do
    if port_in_use "${p}"; then
      warn "端口 ${p} 已被占用（可用环境变量修改端口）"
    fi
  done
  ok "端口检查完成：${PROM_PORT}/${NODE_PORT}/${BLACKBOX_PORT}/${GRAFANA_PORT}"

  [ "${errors}" -eq 0 ] || die "环境检测未通过，共 ${errors} 项错误"
  ok "环境检测通过"
}

# ---- 安装组件 ----
download() {
  local url="$1" dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --connect-timeout 20 -o "${dest}" "${url}"
  else
    wget -O "${dest}" "${url}"
  fi
}

fetch_binary() {
  local name="$1" url="$2" bin="$3"
  local tmp; tmp="$(mktemp -d)"
  log "下载 ${name}"
  download "${url}" "${tmp}/pkg.tar.gz" || die "${name} 下载失败：${url}"
  tar -xzf "${tmp}/pkg.tar.gz" -C "${tmp}"
  local dir; dir="$(find "${tmp}" -maxdepth 1 -mindepth 1 -type d | head -n1)"
  [ -f "${dir}/${bin}" ] || die "${name} 压缩包结构异常，找不到 ${bin}"
  install -m 0755 "${dir}/${bin}" "${INSTALL_DIR}/bin/${bin}"
  rm -rf "${tmp}"
  ok "${name} 已安装到 ${INSTALL_DIR}/bin/${bin}"
}

install_binaries() {
  local arch; arch="$(detect_arch)"
  log "创建目录与运行账号"
  install -d -m 0755 "${INSTALL_DIR}/bin" "${CONF_DIR}" \
    "${DATA_DIR}/prometheus" "${DATA_DIR}/grafana/plugins" "${LOG_DIR}"

  for u in prometheus grafana; do
    if id "${u}" >/dev/null 2>&1; then
      ok "账号 ${u} 已存在"
    else
      useradd --system --no-create-home --shell /usr/sbin/nologin "${u}" \
        && ok "已创建账号 ${u}"
    fi
  done

  fetch_binary "Prometheus ${PROM_VERSION}" \
    "${GITHUB_BASE}/prometheus/prometheus/releases/download/v${PROM_VERSION}/prometheus-${PROM_VERSION}.linux-${arch}.tar.gz" \
    prometheus

  fetch_binary "node_exporter ${NODE_EXPORTER_VERSION}" \
    "${GITHUB_BASE}/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-${arch}.tar.gz" \
    node_exporter

  fetch_binary "blackbox_exporter ${BLACKBOX_VERSION}" \
    "${GITHUB_BASE}/prometheus/blackbox_exporter/releases/download/v${BLACKBOX_VERSION}/blackbox_exporter-${BLACKBOX_VERSION}.linux-${arch}.tar.gz" \
    blackbox_exporter

  log "安装 Grafana ${GRAFANA_VERSION}"
  local tmp; tmp="$(mktemp -d)"
  download "${GRAFANA_BASE}/grafana-${GRAFANA_VERSION}.linux-${arch}.tar.gz" "${tmp}/grafana.tar.gz" \
    || die "Grafana 下载失败"
  tar -xzf "${tmp}/grafana.tar.gz" -C "${tmp}"
  local gdir; gdir="$(find "${tmp}" -maxdepth 1 -mindepth 1 -type d | head -n1)"
  rm -rf "${INSTALL_DIR}/grafana"
  mv "${gdir}" "${INSTALL_DIR}/grafana"
  rm -rf "${tmp}"
  ok "Grafana 已安装到 ${INSTALL_DIR}/grafana"

  # ICMP 探测需要 CAP_NET_RAW
  if command -v setcap >/dev/null 2>&1; then
    setcap cap_net_raw+ep "${INSTALL_DIR}/bin/blackbox_exporter" \
      && ok "已为 blackbox_exporter 授予 CAP_NET_RAW（ICMP 探测所需）"
  else
    warn "缺少 setcap，ICMP 探测可能失败（需安装 libcap2-bin）"
  fi

  chown -R prometheus:prometheus "${DATA_DIR}/prometheus"
  chown -R grafana:grafana "${DATA_DIR}/grafana" "${LOG_DIR}"
}

# ---- 写入配置 ----
render() {
  local src="$1" dst="$2"
  sed \
    -e "s|@HOST_IP@|${HOST_IP}|g" \
    -e "s|@GATEWAY@|${GATEWAY}|g" \
    -e "s|@DNS_TARGET@|${DNS_TARGET}|g" \
    -e "s|@PROM_PORT@|${PROM_PORT}|g" \
    -e "s|@NODE_PORT@|${NODE_PORT}|g" \
    -e "s|@BLACKBOX_PORT@|${BLACKBOX_PORT}|g" \
    -e "s|@GRAFANA_PORT@|${GRAFANA_PORT}|g" \
    -e "s|@ALERT_EMAIL@|${ALERT_EMAIL}|g" \
    -e "s|@INSTALL_DIR@|${INSTALL_DIR}|g" \
    -e "s|@CONF_DIR@|${CONF_DIR}|g" \
    -e "s|@DATA_DIR@|${DATA_DIR}|g" \
    -e "s|@LOG_DIR@|${LOG_DIR}|g" \
    -e "s|@RETENTION@|${RETENTION}|g" \
    "${src}" > "${dst}"
}

write_configs() {
  log "生成配置文件"
  [ -n "${HOST_IP}" ] || HOST_IP="$(detect_host_ip)"
  [ -n "${GATEWAY}" ] || GATEWAY="$(detect_gateway)"
  [ -n "${HOST_IP}" ] || die "无法自动检测主机 IP，请用 --host 指定"
  [ -n "${GATEWAY}" ] || GATEWAY="${DNS_TARGET}"
  ok "被监控主机 IP：${HOST_IP}"
  ok "默认网关：${GATEWAY}"

  install -d -m 0755 "${CONF_DIR}/provisioning/datasources" \
    "${CONF_DIR}/provisioning/alerting" "${CONF_DIR}/provisioning/dashboards" \
    "${CONF_DIR}/dashboards"

  render "${SCRIPT_DIR}/conf/prometheus.yml.tpl"    "${CONF_DIR}/prometheus.yml"
  render "${SCRIPT_DIR}/conf/grafana.ini.tpl"       "${CONF_DIR}/grafana.ini"
  render "${SCRIPT_DIR}/conf/provisioning/datasources/prometheus.yml.tpl" \
         "${CONF_DIR}/provisioning/datasources/prometheus.yml"
  render "${SCRIPT_DIR}/conf/provisioning/alerting/contactpoints.yml.tpl" \
         "${CONF_DIR}/provisioning/alerting/contactpoints.yml"
  cp "${SCRIPT_DIR}/conf/blackbox.yml"                        "${CONF_DIR}/blackbox.yml"
  cp "${SCRIPT_DIR}/conf/provisioning/alerting/rules.yml"     "${CONF_DIR}/provisioning/alerting/rules.yml"
  cp "${SCRIPT_DIR}/conf/provisioning/alerting/policies.yml"   "${CONF_DIR}/provisioning/alerting/policies.yml"
  cp "${SCRIPT_DIR}/conf/provisioning/dashboards/dashboards.yml" \
     "${CONF_DIR}/provisioning/dashboards/dashboards.yml"
  cp "${SCRIPT_DIR}"/conf/dashboards/*.json                  "${CONF_DIR}/dashboards/"

  chown -R prometheus:prometheus "${CONF_DIR}/prometheus.yml" "${CONF_DIR}/blackbox.yml"
  chown -R grafana:grafana "${CONF_DIR}/grafana.ini" "${CONF_DIR}/provisioning" "${CONF_DIR}/dashboards"
  ok "配置已生成到 ${CONF_DIR}"
}

# ---- systemd ----
write_systemd() {
  log "配置 systemd 服务（Restart=always，异常自动拉起）"
  local f
  for f in "${SCRIPT_DIR}"/systemd/*.service; do
    render "${f}" "/etc/systemd/system/$(basename "${f}")"
  done
  systemctl daemon-reload
  systemctl enable --now prometheus node_exporter blackbox_exporter grafana-server
  ok "四个服务已启动并设为开机自启"
}

# ---- 自检 ----
self_check() {
  log "安装自检"
  local i
  for i in $(seq 1 20); do
    curl -fsS "http://127.0.0.1:${PROM_PORT}/-/ready" >/dev/null 2>&1 && break
    sleep 2
  done
  curl -fsS "http://127.0.0.1:${PROM_PORT}/-/ready" >/dev/null 2>&1 \
    || die "Prometheus 未就绪，请查看：journalctl -u prometheus -n 50"
  ok "Prometheus 就绪"

  for i in $(seq 1 20); do
    curl -fsS "http://127.0.0.1:${GRAFANA_PORT}/api/health" >/dev/null 2>&1 && break
    sleep 2
  done
  curl -fsS "http://127.0.0.1:${GRAFANA_PORT}/api/health" >/dev/null 2>&1 \
    || die "Grafana 未就绪，请查看：journalctl -u grafana-server -n 50"
  ok "Grafana 就绪"

  log "等待第一个采集周期（30 秒）后检查采集目标"
  sleep 32
  local down
  down="$(curl -fsS "http://127.0.0.1:${PROM_PORT}/api/v1/targets" 2>/dev/null \
    | grep -o '"health":"down"' | wc -l | tr -d ' ')"
  if [ "${down:-0}" -eq 0 ]; then
    ok "全部采集目标状态正常（UP）"
  else
    warn "有 ${down} 个采集目标处于 DOWN 状态，请访问 http://${HOST_IP}:${PROM_PORT}/targets 查看"
  fi

  cat <<EOF

安装完成。

  Grafana 界面：  http://${HOST_IP}:${GRAFANA_PORT}   （默认账号 admin / admin，首次登录请修改密码）
  Prometheus：    http://${HOST_IP}:${PROM_PORT}/targets
  告警规则：      http://${HOST_IP}:${GRAFANA_PORT}/alerting/list

  告警通知收件地址当前为：${ALERT_EMAIL}
  如需启用邮件通知，请编辑 ${CONF_DIR}/grafana.ini 的 [smtp] 段后重启 grafana-server。

EOF
}

# ---- 卸载 ----
uninstall() {
  local purge="${1:-no}"
  log "停止并禁用服务"
  systemctl disable --now prometheus node_exporter blackbox_exporter grafana-server 2>/dev/null || true
  rm -f /etc/systemd/system/{prometheus,node_exporter,blackbox_exporter,grafana-server}.service
  systemctl daemon-reload
  ok "服务已移除"
  rm -rf "${INSTALL_DIR}" "${CONF_DIR}"
  ok "程序与配置已删除"
  if [ "${purge}" = "yes" ]; then
    rm -rf "${DATA_DIR}" "${LOG_DIR}"
    ok "监控数据已删除"
  else
    log "监控数据保留在 ${DATA_DIR}（如需彻底删除，请加 --purge）"
  fi
}

# ---- 参数解析 ----
while [ $# -gt 0 ]; do
  case "$1" in
    --check)     MODE="check" ;;
    --uninstall) MODE="uninstall" ;;
    --purge)     MODE="purge" ;;
    --host)      HOST_IP="${2:-}"; shift ;;
    --email)     ALERT_EMAIL="${2:-}"; shift ;;
    -h|--help)   usage; exit 0 ;;
    *) die "未知参数：$1（使用 --help 查看用法）" ;;
  esac
  shift
done

case "${MODE}" in
  check)
    check_env
    log "检测完成，未做任何改动"
    ;;
  uninstall)
    [ "$(id -u)" -eq 0 ] || die "卸载需要 root 权限"
    uninstall no
    ;;
  purge)
    [ "$(id -u)" -eq 0 ] || die "卸载需要 root 权限"
    uninstall yes
    ;;
  install)
    check_env
    install_binaries
    write_configs
    write_systemd
    self_check
    ;;
esac
