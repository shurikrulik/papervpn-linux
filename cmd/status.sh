#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "${PAPERVPN_ROOT}/lib/bootstrap.sh"

usage() {
  cat <<EOF
Usage: papervpn status [--rounds N] [--timeout SEC]

Benchmark direct vs proxied reachability and latency.
EOF
}

ROUNDS=3
TIMEOUT=18

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --rounds) ROUNDS="${2:-}"; shift 2 ;;
    --timeout) TIMEOUT="${2:-}"; shift 2 ;;
    *) echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

[[ -s "${PAPERVPN_CURRENT_CFG}" ]] || {
  echo "ERROR: missing ${PAPERVPN_CURRENT_CFG}" >&2
  echo "Fix: papervpn setup \"<subscription_url>\"" >&2
  exit 3
}

read -r PROXY_HOST PROXY_PORT < <(pvpn_read_mixed)
PROXY_HTTP="http://${PROXY_HOST}:${PROXY_PORT}"
PROXY_SOCKS="socks5h://${PROXY_HOST}:${PROXY_PORT}"

echo "==> Local proxy: ${PROXY_HOST}:${PROXY_PORT}"
pvpn_port_open || { echo "ERROR: proxy port not reachable — run: papervpn on" >&2; exit 5; }
echo

TARGETS=(
  "google|https://www.google.com/generate_204"
  "youtube|https://www.youtube.com/generate_204"
  "cursor|https://cursor.sh/"
)

bench() {
  local mode="$1" proxy="$2" name="$3" url="$4"
  local fmt='code=%{http_code} total=%{time_total} tls=%{time_appconnect}'
  local out code total tls
  if [[ "${mode}" == "direct" ]]; then
    out="$(curl -sS -o /dev/null --max-time "${TIMEOUT}" --connect-timeout 10 -w "${fmt}" "${url}" 2>/dev/null || true)"
  else
    out="$(curl -sS -o /dev/null --max-time "${TIMEOUT}" --connect-timeout 10 --proxy "${proxy}" -w "${fmt}" "${url}" 2>/dev/null || true)"
  fi
  code="$(printf '%s' "${out}" | sed -n 's/.*code=\([0-9][0-9][0-9]\).*/\1/p')"
  total="$(printf '%s' "${out}" | sed -n 's/.*total=\([0-9.]*\).*/\1/p')"
  tls="$(printf '%s' "${out}" | sed -n 's/.*tls=\([0-9.]*\).*/\1/p')"
  [[ -n "${code}" ]] || code="000"
  printf '%s\t%s\t%s\t%s\t%s\n' "${mode}" "${name}" "${code}" "${total:-}" "${tls:-}"
}

pvpn_have curl || { echo "ERROR: curl required" >&2; exit 4; }

round=1
while [[ "${round}" -le "${ROUNDS}" ]]; do
  echo "==> Round ${round}/${ROUNDS}"
  for t in "${TARGETS[@]}"; do
    name="${t%%|*}"
    url="${t#*|}"
    bench direct "" "${name}" "${url}"
    bench proxy "${PROXY_SOCKS}" "${name}" "${url}"
    bench proxy "${PROXY_HTTP}" "${name}" "${url}"
  done | awk -F'\t' '
    {
      mode=$1; name=$2; code=$3; total=$4; tls=$5
      ok = (code != "000" && code != "")
      st = ok ? "OK" : "FAIL"
      printf "  %-8s %-10s %s code=%s total=%ss tls=%ss\n", mode, name, st, code, total, tls
    }'
  echo
  round=$((round + 1))
done

echo "==> Summary"
echo "  direct  = without proxy (system route)"
echo "  proxy   = via local Hiddify mixed inbound (SOCKS5h / HTTP)"
