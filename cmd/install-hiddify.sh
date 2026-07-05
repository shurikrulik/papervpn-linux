#!/usr/bin/env bash
# Installs HiddifyCli + user systemd unit. Called by papervpn apply/setup.
set -euo pipefail

OFFLINE=0
FORCE_UPDATE=0
SUBLINK_RAW=""

while [[ $# -gt 0 ]]; do
  case "${1}" in
    -h|--help)
      cat <<'EOF'
Usage: papervpn install-hiddify [--offline] [--force-update] <subscription_or_uri>

Installs HiddifyCli to ~/.local/bin and creates hiddifycli.service (systemd --user).
EOF
      exit 0
      ;;
    --offline) OFFLINE=1; shift ;;
    --force-update) FORCE_UPDATE=1; shift ;;
    -*)
      echo "ERROR: unknown flag: ${1}" >&2
      exit 2
      ;;
    *)
      SUBLINK_RAW="${1}"
      shift
      break
      ;;
  esac
done

[[ $# -eq 0 ]] || { echo "ERROR: too many arguments" >&2; exit 2; }
[[ -n "${SUBLINK_RAW}" ]] || { echo "ERROR: missing subscription/URI" >&2; exit 2; }

SUBLINK="${SUBLINK_RAW}"

if [[ "${SUBLINK}" =~ ^https?:// ]]; then
  SUBLINK_URL="${SUBLINK%%#*}"
  if [[ "${OFFLINE}" != "1" ]]; then
    BODY=""
    if command -v curl >/dev/null 2>&1; then
      BODY="$(curl -fsSL "${SUBLINK_URL}" 2>/dev/null | tr -d '\r' | head -n 5 || true)"
    elif command -v wget >/dev/null 2>&1; then
      BODY="$(wget -qO- "${SUBLINK_URL}" 2>/dev/null | tr -d '\r' | head -n 5 || true)"
    fi
    FIRST_LINE="$(printf '%s\n' "${BODY}" | head -n 1 | tr -d '\n')"
    if [[ "${FIRST_LINE}" =~ ^(vless|vmess|trojan|ss|hysteria2|tuic):// ]]; then
      SUBLINK="${FIRST_LINE}"
    else
      SUBLINK="${SUBLINK_URL}"
    fi
  else
    SUBLINK="${SUBLINK_URL}"
  fi
fi

ARCH="$(uname -m)"
case "${ARCH}" in
  x86_64|amd64) ASSET="hiddify-core-linux-amd64-glibc.tar.gz" ;;
  aarch64|arm64) ASSET="hiddify-core-linux-arm64-glibc.tar.gz" ;;
  *) echo "ERROR: unsupported arch: ${ARCH}" >&2; exit 3 ;;
esac

HIDDIFY_CORE_VERSION="${HIDDIFY_CORE_VERSION:-v4.1.0}"
URL="https://github.com/hiddify/hiddify-core/releases/download/${HIDDIFY_CORE_VERSION}/${ASSET}"

BIN_DIR="${HOME}/.local/bin"
INSTALL_DIR="${HOME}/.local/share/hiddifycli"
STATE_DIR="${HOME}/.local/state/hiddifycli"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"
CFG_DIR="${HOME}/.config/hiddifycli"

mkdir -p "${BIN_DIR}" "${INSTALL_DIR}" "${STATE_DIR}" "${SYSTEMD_USER_DIR}" "${CFG_DIR}"

EXISTING_BIN="${BIN_DIR}/HiddifyCli"
HAVE_EXISTING=0
[[ -x "${EXISTING_BIN}" ]] && HAVE_EXISTING=1

SKIP_CORE_INSTALL=0
[[ "${HAVE_EXISTING}" == "1" && "${FORCE_UPDATE}" == "0" ]] && SKIP_CORE_INSTALL=1

if [[ "${OFFLINE}" == "1" && "${HAVE_EXISTING}" != "1" ]]; then
  echo "ERROR: --offline but HiddifyCli not installed" >&2
  exit 4
fi

TMP_TGZ="$(mktemp -t hiddify-core.XXXXXX.tar.gz)"
TMP_DIR="$(mktemp -d -t hiddify-core.extract.XXXXXX)"
cleanup() { rm -f "${TMP_TGZ}"; rm -rf "${TMP_DIR}"; }
trap cleanup EXIT

CLI_INSTALLED=""
if [[ "${SKIP_CORE_INSTALL}" == "1" ]]; then
  CLI_INSTALLED="${EXISTING_BIN}"
  echo "Using existing HiddifyCli at ${CLI_INSTALLED}"
else
  if [[ "${OFFLINE}" != "1" ]]; then
    echo "Downloading ${URL}"
    set +e
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL --retry 2 --retry-delay 1 -o "${TMP_TGZ}" "${URL}"
    else
      wget -O "${TMP_TGZ}" "${URL}" --tries=2
    fi
    set -e
  fi
  if [[ ! -s "${TMP_TGZ:-}" ]] && [[ "${HAVE_EXISTING}" == "1" ]]; then
    CLI_INSTALLED="${EXISTING_BIN}"
  else
    systemctl --user stop hiddifycli.service >/dev/null 2>&1 || true
    rm -rf "${TMP_DIR:?}/"*
    tar -xzf "${TMP_TGZ}" -C "${TMP_DIR}"
    CLI_PATH="$(find "${TMP_DIR}" -maxdepth 4 -type f \( -name 'HiddifyCli' -o -name 'hiddify-core' \) 2>/dev/null | head -n1)"
    [[ -n "${CLI_PATH}" && -f "${CLI_PATH}" ]] || { echo "ERROR: binary not found in archive" >&2; exit 5; }
    rm -rf "${INSTALL_DIR:?}/"*
    cp -a "${TMP_DIR}/." "${INSTALL_DIR}/"
    CLI_INSTALLED="$(find "${INSTALL_DIR}" -maxdepth 4 -type f \( -name 'HiddifyCli' -o -name 'hiddify-core' \) 2>/dev/null | head -n1)"
    chmod +x "${CLI_INSTALLED}"
    ln -sf "${CLI_INSTALLED}" "${BIN_DIR}/HiddifyCli"
  fi
fi

CONFIG_FILE="${CFG_DIR}/papervpn.config"
if [[ "${SUBLINK}" =~ ^(vless|vmess|trojan|ss|hysteria2|tuic):// ]]; then
  printf '%s\n' "${SUBLINK}" > "${CONFIG_FILE}"
  SUBLINK_ARG="${CONFIG_FILE}"
else
  SUBLINK_ARG="${SUBLINK}"
fi

ESCAPED="${SUBLINK_ARG//\'/\'\\\'\'}"
printf "HIDDIFY_SUBLINK='%s'\n" "${ESCAPED}" > "${CFG_DIR}/papervpn.env"
chmod 600 "${CFG_DIR}/papervpn.env" "${CONFIG_FILE}" 2>/dev/null || true

cat > "${SYSTEMD_USER_DIR}/hiddifycli.service" <<'EOF'
[Unit]
Description=HiddifyCli (PaperVPN local proxy)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=%h/.local/state/hiddifycli
EnvironmentFile=%h/.config/hiddifycli/papervpn.env
ExecStart=/bin/sh -lc 'exec "%h/.local/bin/HiddifyCli" run -c "$HIDDIFY_SUBLINK"'
Restart=always
RestartSec=3
TimeoutStartSec=30
StandardOutput=append:%h/.local/state/hiddifycli/hiddifycli.log
StandardError=append:%h/.local/state/hiddifycli/hiddifycli.log

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
if [[ "${PAPERVPN_INSTALL_NO_AUTOSTART:-0}" == "1" ]]; then
  systemctl --user enable hiddifycli.service >/dev/null 2>&1 || true
else
  systemctl --user enable --now hiddifycli.service
fi

echo "Installed: ${BIN_DIR}/HiddifyCli"
