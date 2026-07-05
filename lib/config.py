#!/usr/bin/env python3
"""Hiddify runtime config reader (single source of truth for proxy endpoints)."""
from __future__ import annotations

import json
import os
import socket
import sys

CFG = os.path.expanduser("~/.local/state/hiddifycli/data/current-config.json")


def load() -> dict:
    with open(CFG, encoding="utf-8") as fh:
        return json.load(fh)


def mixed(data: dict | None = None) -> tuple[str, int]:
    data = data or load()
    inbounds = data.get("inbounds") or []
    candidates = [
        x
        for x in inbounds
        if x.get("type") == "mixed" and x.get("listen") in ("127.0.0.1", "::1")
    ]
    candidates.sort(key=lambda x: 0 if x.get("listen") == "127.0.0.1" else 1)
    if not candidates:
        return "127.0.0.1", 12334
    item = candidates[0]
    host = item.get("listen") or "127.0.0.1"
    if host == "::1":
        host = "127.0.0.1"
    return host, int(item.get("listen_port") or 12334)


def upstream(data: dict | None = None) -> tuple[str, int]:
    data = data or load()
    for outbound in data.get("outbounds") or []:
        if outbound.get("type") not in (
            "vless",
            "vmess",
            "trojan",
            "ss",
            "hysteria2",
            "tuic",
        ):
            continue
        server = outbound.get("server")
        port = outbound.get("server_port")
        if server and port:
            return str(server), int(port)
    return "", 0


def port_open(host: str, port: int, timeout: float = 1.0) -> bool:
    family = socket.AF_INET6 if ":" in host else socket.AF_INET
    sock = socket.socket(family, socket.SOCK_STREAM)
    sock.settimeout(timeout)
    try:
        sock.connect((host, port))
        return True
    except OSError:
        return False
    finally:
        sock.close()


def main() -> None:
    if len(sys.argv) < 2:
        host, port = mixed()
        print(host, port)
        return
    command = sys.argv[1]
    if command == "mixed":
        host, port = mixed()
        print(host, port)
    elif command == "upstream":
        host, port = upstream()
        print(host, port)
    elif command == "port-open":
        host, port = mixed()
        raise SystemExit(0 if port_open(host, port) else 1)
    else:
        print(f"unknown command: {command}", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
