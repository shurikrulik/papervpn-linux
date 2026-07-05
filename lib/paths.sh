# shellcheck shell=bash
# XDG paths and runtime locations for PaperVPN Linux tooling.

: "${PAPERVPN_ROOT:?PAPERVPN_ROOT must be set before sourcing paths.sh}"

PAPERVPN_CFG_DIR="${PAPERVPN_CFG_DIR:-${HOME}/.config/hiddifycli}"
PAPERVPN_STATE_DIR="${PAPERVPN_STATE_DIR:-${HOME}/.local/state/hiddifycli}"
PAPERVPN_BIN_DIR="${PAPERVPN_BIN_DIR:-${HOME}/.local/bin}"
PAPERVPN_INSTALL_DIR="${PAPERVPN_INSTALL_DIR:-${HOME}/.local/share/hiddifycli}"
PAPERVPN_SYSTEMD_DIR="${PAPERVPN_SYSTEMD_DIR:-${HOME}/.config/systemd/user}"

PAPERVPN_CONFIG_FILE="${PAPERVPN_CFG_DIR}/papervpn.config"
PAPERVPN_SUBSCRIPTION_FILE="${PAPERVPN_CFG_DIR}/papervpn.subscription"
PAPERVPN_ENV_FILE="${PAPERVPN_CFG_DIR}/papervpn.env"
PAPERVPN_CURRENT_CFG="${PAPERVPN_STATE_DIR}/data/current-config.json"
PAPERVPN_HLOG="${PAPERVPN_STATE_DIR}/hiddifycli.log"
PAPERVPN_CONFIG_PY="${PAPERVPN_ROOT}/lib/config.py"

PAPERVPN_WORK_WG_IF="${PAPERVPN_WORK_WG_IF:-sas_evo}"
PAPERVPN_HIDDIFY_SERVICE="${PAPERVPN_HIDDIFY_SERVICE:-hiddifycli.service}"
