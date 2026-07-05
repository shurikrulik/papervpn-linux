# shellcheck shell=bash
# Load all shared libraries. Set PAPERVPN_ROOT before sourcing.

[[ -n "${PAPERVPN_ROOT:-}" ]] || {
  echo "papervpn: internal error — PAPERVPN_ROOT not set" >&2
  exit 1
}

# shellcheck source=paths.sh
source "${PAPERVPN_ROOT}/lib/paths.sh"
# shellcheck source=ui.sh
source "${PAPERVPN_ROOT}/lib/ui.sh"
# shellcheck source=system.sh
source "${PAPERVPN_ROOT}/lib/system.sh"
# shellcheck source=work-vpn.sh
source "${PAPERVPN_ROOT}/lib/work-vpn.sh"
