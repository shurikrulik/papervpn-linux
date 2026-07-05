#!/usr/bin/env bash
set -euo pipefail
# papervpn open youtube — Chrome/Chromium via local PaperVPN proxy

# Environment (optional):
#   VPN_OPEN_USE_SYSTEM_PROFILE=1   Use ~/.config/google-chrome (logged-in Gmail)
#   VPN_OPEN_USER_DATA_DIR=/path    Override Chrome user-data-dir
#   VPN_OPEN_CHROME_PROFILE_NAME    Default profile name (default: Default)
#   VPN_OPEN_PROXY_MODE=http|socks5 Proxy mode for Chrome (default: http)
#   VPN_OPEN_DISABLE_DOH=0          Keep Chrome Secure DNS (default: disable DoH)
#   VPN_OPEN_PROBE=1                curl probe before launch (default: on)
#   VPN_OPEN_DEBUG=1                Verbose logging

_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PAPERVPN_ROOT="$(cd "${_SCRIPT_DIR}/.." && pwd -P)"
CONFIG_PY="${PAPERVPN_ROOT}/lib/config.py"

read -r HOST PORT < <(python3 "${CONFIG_PY}" mixed 2>/dev/null || echo "127.0.0.1 12334")

URLS=("$@")
[[ ${#URLS[@]} -gt 0 ]] || URLS=("https://www.youtube.com/")

PROXY_MODE="${VPN_OPEN_PROXY_MODE:-http}"
case "${PROXY_MODE}" in
  http) PROXY_SPEC="http://${HOST}:${PORT}" ;;
  socks5|socks) PROXY_SPEC="socks5://${HOST}:${PORT}" ;;
  *) echo "ERROR: VPN_OPEN_PROXY_MODE must be http or socks5" >&2; exit 2 ;;
esac

find_chrome() {
  local c
  for c in google-chrome-stable google-chrome chromium chromium-browser chrome; do
    command -v "${c}" >/dev/null 2>&1 && { command -v "${c}"; return 0; }
  done
  return 1
}

system_profile_root() {
  local bin="$1" base
  base="$(basename "${bin}")"
  case "${base}" in
    chromium|chromium-browser) printf '%s' "${XDG_CONFIG_HOME:-${HOME}/.config}/chromium" ;;
    *) printf '%s' "${XDG_CONFIG_HOME:-${HOME}/.config}/google-chrome" ;;
  esac
}

CHROME="$(find_chrome || true)"
[[ -n "${CHROME}" ]] || { echo "ERROR: Chrome/Chromium not found in PATH" >&2; exit 4; }

PROFILE_DIR="${HOME}/.local/share/papervpn-youtube-profile"
PROFILE_DIRECTORY_ARG=()
USE_SYSTEM=0

if [[ "${VPN_OPEN_USE_SYSTEM_PROFILE:-0}" == "1" ]]; then
  USE_SYSTEM=1
  if [[ -n "${VPN_OPEN_USER_DATA_DIR:-}" ]]; then
    PROFILE_DIR="${VPN_OPEN_USER_DATA_DIR}"
  else
    PROFILE_DIR="$(system_profile_root "${CHROME}")"
  fi
  PROFILE_DIRECTORY_ARG=(--profile-directory="${VPN_OPEN_CHROME_PROFILE_NAME:-Default}")
  if [[ -f "${PROFILE_DIR}/SingletonLock" ]] || pgrep -f '[c]hrome.*--type=' >/dev/null 2>&1; then
    echo "WARN: Chrome may already be running — close all windows so --proxy-server applies." >&2
  fi
elif [[ -n "${VPN_OPEN_USER_DATA_DIR:-}" ]]; then
  PROFILE_DIR="${VPN_OPEN_USER_DATA_DIR}"
fi

mkdir -p "${PROFILE_DIR}"

python3 "${CONFIG_PY}" port-open || {
  echo "ERROR: proxy not listening at ${HOST}:${PORT} — run: papervpn on" >&2
  exit 5
}

if [[ "${VPN_OPEN_PROBE:-1}" == "1" ]] && command -v curl >/dev/null 2>&1; then
  if ! curl -fsS --max-time 20 --proxy "socks5h://${HOST}:${PORT}" \
    "https://www.youtube.com/generate_204" >/dev/null 2>&1; then
    echo "WARN: YouTube probe via proxy failed — Chrome may show 'No internet'" >&2
  fi
fi

CHROME_ARGS=(
  --user-data-dir="${PROFILE_DIR}"
  "${PROFILE_DIRECTORY_ARG[@]}"
  --proxy-server="${PROXY_SPEC}"
  --proxy-bypass-list="<-loopback>"
  --no-first-run
  --no-default-browser-check
)

[[ "${VPN_OPEN_DISABLE_DOH:-1}" == "1" ]] && \
  CHROME_ARGS+=(--disable-features=DnsOverHttps)

[[ "${VPN_OPEN_DEBUG:-0}" == "1" ]] && {
  echo "DEBUG: CHROME=${CHROME}" >&2
  echo "DEBUG: PROFILE_DIR=${PROFILE_DIR} system=${USE_SYSTEM}" >&2
  echo "DEBUG: PROXY=${PROXY_SPEC}" >&2
  echo "DEBUG: URLS=${URLS[*]}" >&2
}

exec "${CHROME}" "${CHROME_ARGS[@]}" "${URLS[@]}"
