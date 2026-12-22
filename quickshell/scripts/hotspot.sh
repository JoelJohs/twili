#!/usr/bin/env bash
set -euo pipefail

CFG="${XDG_STATE_HOME:-$HOME/.local/state}/twili/hotspot.json"

is_running() {
    pgrep -f '[c]reate_ap' >/dev/null 2>&1
}

read_cfg() {
    local key="$1" def="$2"
    if [ -f "$CFG" ] && command -v jq >/dev/null 2>&1; then
        local v
        v="$(jq -r --arg k "$key" '.[$k] // empty' "$CFG" 2>/dev/null || true)"
        [ -n "$v" ] && { printf '%s' "$v"; return; }
    fi
    printf '%s' "$def"
}

case "${1:-status}" in
    status)
        if is_running; then
            echo "active"
            for d in /sys/class/net/ap*; do
                [ -d "$d" ] || continue
                ip neigh show dev "${d##*/}" 2>/dev/null | grep -E 'REACHABLE|DELAY|STALE' || true
            done
        else
            echo "inactive"
        fi
        ;;
    status-psk)
        if is_running; then
            printf 'active:%s\n' "$(read_cfg password twili1234)"
        else
            echo "inactive"
        fi
        ;;
    start)
        command -v create_ap >/dev/null 2>&1 || { echo "create_ap no está instalado (instala linux-wifi-hotspot)" >&2; exit 1; }
        is_running && exit 0
        ssid="${2:-$(read_cfg ssid Twili-Hotspot)}"
        pass="${3:-$(read_cfg password twili1234)}"
        band="${4:-$(read_cfg band bg)}"
        freq="2.4"
        [ "$band" = "a" ] && freq="5"
        dev="$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2=="wifi" && $1 !~ /^ap[0-9]+$/ {print $1; exit}')"
        [ -n "$dev" ] || { echo "No se detectó interfaz Wi-Fi" >&2; exit 1; }
        inet="$(ip route show default 2>/dev/null | awk '{print $5; exit}')"
        [ -n "$inet" ] || inet="$dev"
        # Virtual AP via create_ap keeps $dev connected to Wi-Fi while sharing $inet
        pkexec create_ap --daemon --no-haveged --freq-band "$freq" "$dev" "$inet" "$ssid" "$pass"
        ;;
    stop)
        is_running || exit 0
        pkexec bash -c 'for p in $(create_ap --list-running | awk "{print \$1}"); do create_ap --stop "$p"; done'
        ;;
    *)
        echo "Uso: $0 {status|status-psk|start [ssid] [pass] [band]|stop}" >&2
        exit 2
        ;;
esac
