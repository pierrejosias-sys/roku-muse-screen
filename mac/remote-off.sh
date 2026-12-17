#!/usr/bin/env bash
# Muse Screen REMOTE kill switch: stop watch-only server + reset funnel.
# LAN streamer (:8917) and home control are untouched.
set -uo pipefail
cd "$(dirname "$0")"
TS="/opt/homebrew/bin/tailscale"
SOCK="$HOME/.tailscale/tailscaled.sock"
PORT="${REMOTE_PORT:-8918}"
pkill -f "hls-server.py.*--port $PORT" && echo "remote server stopped" || echo "remote server not running"
"$TS" --socket="$SOCK" funnel reset && echo "funnel reset - public path closed"
"$TS" --socket="$SOCK" funnel status || true
