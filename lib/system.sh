# shellcheck shell=bash

pvpn_have() { command -v "$1" >/dev/null 2>&1; }

pvpn_read_mixed() {
  python3 "${PAPERVPN_CONFIG_PY}" mixed 2>/dev/null || echo "127.0.0.1 12334"
}

pvpn_read_upstream() {
  python3 "${PAPERVPN_CONFIG_PY}" upstream 2>/dev/null || echo " 0"
}

pvpn_port_open() {
  python3 "${PAPERVPN_CONFIG_PY}" port-open 2>/dev/null
}

pvpn_ensure_lo_ipv6() {
  [[ -r /proc/sys/net/ipv6/conf/lo/disable_ipv6 ]] || return 0
  [[ "$(</proc/sys/net/ipv6/conf/lo/disable_ipv6)" == "1" ]] || return 0
  if pvpn_have sudo && sudo -n sysctl -w net.ipv6.conf.lo.disable_ipv6=0 >/dev/null 2>&1; then
    return 0
  fi
  if pvpn_have sudo && sudo sysctl -w net.ipv6.conf.lo.disable_ipv6=0 >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

pvpn_systemd_user_ok() {
  pvpn_have systemctl && systemctl --user show-environment >/dev/null 2>&1
}

pvpn_hiddify_restart() {
  pvpn_systemd_user_ok || return 1
  systemctl --user restart "${PAPERVPN_HIDDIFY_SERVICE}" >/dev/null 2>&1
}

pvpn_hiddify_hard_restart() {
  rm -f "${PAPERVPN_CURRENT_CFG}" 2>/dev/null || true
  pvpn_hiddify_restart || true
}

pvpn_wait_for_proxy() {
  local host="$1" port="$2" deadline=$((SECONDS + 25)) last=${SECONDS}
  while [[ "${SECONDS}" -lt "${deadline}" ]]; do
    if python3 - "${host}" "${port}" >/dev/null 2>&1 <<'PY'
import socket, sys
host, port = sys.argv[1], int(sys.argv[2])
s = socket.socket(socket.AF_INET6 if ":" in host else socket.AF_INET, socket.SOCK_STREAM)
s.settimeout(0.5)
try:
    s.connect((host, port))
except Exception:
    raise SystemExit(1)
finally:
    s.close()
PY
    then
      return 0
    fi
    if (( SECONDS - last >= 2 )); then
      last=${SECONDS}
      pvpn_progress "waiting for ${host}:${port}… (~$((deadline - SECONDS))s left)"
    fi
    sleep 0.4
  done
  return 1
}

pvpn_proxy_smoke() {
  local host="$1" port="$2" mode="${3:-socks}"
  pvpn_have curl || return 0
  local proxy="socks5h://${host}:${port}"
  [[ "${mode}" == "http" ]] && proxy="http://${host}:${port}"
  curl -fsS --max-time 22 --connect-timeout 6 --proxy "${proxy}" \
    "https://www.google.com/generate_204" >/dev/null 2>&1
}

pvpn_proxy_smoke_retries() {
  local host="$1" port="$2" max="${3:-4}" delay="${4:-3}" attempt=1
  while [[ "${attempt}" -le "${max}" ]]; do
    pvpn_proxy_smoke "${host}" "${port}" socks && return 0
    pvpn_proxy_smoke "${host}" "${port}" http && return 0
    [[ "${attempt}" -lt "${max}" ]] && pvpn_progress "tunnel not ready (${attempt}/${max}); retry in ${delay}s…" && sleep "${delay}"
    attempt=$((attempt + 1))
  done
  return 1
}

pvpn_resolve_saved_input() {
  local from_sub="" from_cfg="" prefer_sub="${1:-0}"
  [[ -s "${PAPERVPN_SUBSCRIPTION_FILE}" ]] && from_sub="$(head -n1 "${PAPERVPN_SUBSCRIPTION_FILE}" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  [[ -s "${PAPERVPN_CONFIG_FILE}" ]] && from_cfg="$(head -n1 "${PAPERVPN_CONFIG_FILE}" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  if [[ "${prefer_sub}" == "1" && -n "${from_sub}" ]]; then printf '%s' "${from_sub}"; return 0; fi
  if [[ -n "${from_sub}" && "${from_sub}" =~ ^https?:// ]]; then printf '%s' "${from_sub}"; return 0; fi
  if [[ -n "${from_cfg}" ]]; then printf '%s' "${from_cfg}"; return 0; fi
  return 1
}
