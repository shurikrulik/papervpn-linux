# shellcheck shell=bash
# TTY-aware CLI styling.

_pvpn_use_color() {
  [[ -z "${NO_COLOR:-}" ]] || return 1
  [[ -z "${PAPERVPN_NO_COLOR:-}" ]] || return 1
  [[ -t 1 ]] || return 1
  [[ "${TERM:-dumb}" != "dumb" ]] || return 1
}

if _pvpn_use_color; then
  PVPN_BD=$'\033[1m' PVPN_DIM=$'\033[2m' PVPN_RST=$'\033[0m'
  PVPN_RED=$'\033[31m' PVPN_GRN=$'\033[32m' PVPN_YLW=$'\033[33m'
  PVPN_BLU=$'\033[34m' PVPN_MAG=$'\033[35m' PVPN_CYN=$'\033[36m'
else
  PVPN_BD='' PVPN_DIM='' PVPN_RST=''
  PVPN_RED='' PVPN_GRN='' PVPN_YLW='' PVPN_BLU='' PVPN_MAG='' PVPN_CYN=''
fi

pvpn_banner() { printf '%b%s%b\n' "${PVPN_CYN}${PVPN_BD}" "$1" "${PVPN_RST}"; }
pvpn_phase() {
  printf '\n%b[%s/%s]%b %b%s%b\n' "${PVPN_DIM}" "$1" "$2" "${PVPN_RST}" \
    "${PVPN_BD}${PVPN_BLU}" "$3" "${PVPN_RST}"
}
pvpn_hdr() { printf '%b==>%b %s\n' "${PVPN_GRN}${PVPN_BD}" "${PVPN_RST}" "$*"; }
pvpn_sub() { printf '  %b›%b %s\n' "${PVPN_MAG}" "${PVPN_RST}" "$*"; }
pvpn_ok() { printf '  %b✓%b %s\n' "${PVPN_GRN}" "${PVPN_RST}" "$*"; }
pvpn_warn() { printf '  %b!%b %s\n' "${PVPN_YLW}" "${PVPN_RST}" "$*" >&2; }
pvpn_err() { printf '  %b×%b %s\n' "${PVPN_RED}" "${PVPN_RST}" "$*" >&2; }
pvpn_note() { printf '  %b·%b %s\n' "${PVPN_DIM}" "${PVPN_RST}" "$*"; }
pvpn_progress() { printf '  %b…%b %s\n' "${PVPN_DIM}" "${PVPN_RST}" "$*"; }
