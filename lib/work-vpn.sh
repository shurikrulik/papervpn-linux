# shellcheck shell=bash

pvpn_work_wg_present() {
  pvpn_have ip && ip link show "${PAPERVPN_WORK_WG_IF}" >/dev/null 2>&1
}

pvpn_work_wg_status() {
  pvpn_hdr "Work VPN (WireGuard): ${PAPERVPN_WORK_WG_IF}"
  if pvpn_work_wg_present; then
    pvpn_note "interface is UP"
    pvpn_have ip && ip -brief addr show dev "${PAPERVPN_WORK_WG_IF}" 2>/dev/null | while read -r line; do pvpn_note "${line}"; done || true
  else
    pvpn_note "interface is DOWN (not present)"
  fi
  echo
}

pvpn_work_wg_down() {
  pvpn_work_wg_present || return 0
  if pvpn_have sudo && sudo -n wg-quick down "${PAPERVPN_WORK_WG_IF}" >/dev/null 2>&1; then
    pvpn_ok "wg-quick down ${PAPERVPN_WORK_WG_IF}"
  elif pvpn_have sudo && sudo wg-quick down "${PAPERVPN_WORK_WG_IF}" >/dev/null 2>&1; then
    pvpn_ok "wg-quick down ${PAPERVPN_WORK_WG_IF} (interactive sudo)"
  else
    pvpn_err "failed to bring down ${PAPERVPN_WORK_WG_IF}"
    return 1
  fi
  pvpn_work_wg_present && { pvpn_err "${PAPERVPN_WORK_WG_IF} still present"; return 1; }
  return 0
}

pvpn_maybe_down_work_wg() {
  [[ "${PAPERVPN_DOWN_WORK_WG:-0}" == "1" ]] || return 0
  pvpn_hdr "Bringing down work WireGuard (${PAPERVPN_WORK_WG_IF})"
  pvpn_work_wg_down
}
