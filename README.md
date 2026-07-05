# PaperVPN Linux

Minimal Linux toolkit for [PaperVPN](https://papervpn.io) using [HiddifyCli](https://github.com/hiddify/hiddify-core) as a **local mixed proxy** (HTTP + SOCKS on loopback). Apps opt in via proxy env vars or dedicated launchers — this is not a full-tunnel VPN.

## Requirements

- Linux (x86_64 or arm64)
- `curl`, `python3`, `systemd --user`
- PaperVPN subscription URL or `vless://` URI

## Quick start

```bash
git clone https://github.com/YOUR_USER/papervpn-linux.git
cd papervpn-linux
./install.sh --link-compat

papervpn setup "https://your-subscription-url"
papervpn on
papervpn open youtube
```

## Commands

| Command | Description |
|---------|-------------|
| `papervpn setup <url>` | First-time install (Hiddify + config) |
| `papervpn on` | Bring up proxy (refreshes node, smoke tests) |
| `papervpn off` | Stop and disable `hiddifycli.service` |
| `papervpn status` | Direct vs proxied latency benchmarks |
| `papervpn doctor` | Diagnose and auto-fix common issues |
| `papervpn apply [url]` | Re-apply subscription or URI |
| `papervpn env` | Print `HTTP_PROXY` / `ALL_PROXY` exports |
| `papervpn open youtube` | Chrome via proxy (YouTube) |
| `papervpn open cursor` | Cursor IDE via proxy |

Legacy wrappers at repo root (`vpn-on`, `vpn-off`, …) delegate to `papervpn`.

## Configuration

User data lives under XDG paths (not in this repo):

| Path | Purpose |
|------|---------|
| `~/.config/hiddifycli/papervpn.subscription` | HTTPS subscription (preferred) |
| `~/.config/hiddifycli/papervpn.config` | Resolved `vless://` URI |
| `~/.local/state/hiddifycli/data/current-config.json` | Hiddify runtime config |
| `~/.local/bin/HiddifyCli` | Hiddify binary |

Environment:

- `PAPERVPN_WORK_WG_IF` — work WireGuard interface to bring down before connect (default: `sas_evo`)
- `VPN_OPEN_USE_SYSTEM_PROFILE=1` — use main Chrome profile for YouTube (Gmail session)

## Project layout

```
papervpn              CLI dispatcher
lib/                  Shared modules (paths, UI, system, config.py)
cmd/                  Subcommands (on, off, status, …)
extras/               Optional health monitor
```

Design: thin dispatcher + single-responsibility `cmd/*` scripts + shared `lib/*` (SOLID-friendly separation without over-abstraction).

## Work VPN + PaperVPN

If a corporate WireGuard tunnel breaks PaperVPN upstream routing, `papervpn on` brings it down by default. Use `papervpn on --keep-work-vpn` to skip that step.

## Optional health monitor

Background checker with auto-restart:

```bash
./extras/health-monitor.sh &
```

Tune via `VPN_HEALTH_INTERVAL_SEC`, `VPN_HEALTH_MIN_AVAIL`, etc.

## License

MIT — see [LICENSE](LICENSE).
