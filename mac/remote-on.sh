#!/usr/bin/env bash
# Muse Screen REMOTE (hotel/family) ON - owner approved.
# Starts a WATCH-ONLY server on 127.0.0.1:8918 (no /control route exists on
# it, so the public path can never click the Mac) and ONE public HTTPS tunnel
# (Tailscale Funnel) pointed only at that port. Token-in-path is the only
# credential; wrong token = 404. Auto-off: 30 min idle or 4 h max, then the
# funnel is reset. Kill switch anytime: ./remote-off.sh
# Prereq: LAN streamer running (muse-roku-stream.sh lan) so HLS segments exist.
set -euo pipefail
cd "$(dirname "$0")"
TS="/opt/homebrew/bin/tailscale"
SOCK="$HOME/.tailscale/tailscaled.sock"
PORT="${REMOTE_PORT:-8918}"
IDLE="${IDLE_MINUTES:-30}"
MAX="${MAX_MINUTES:-240}"

[ -f .token ] || { echo "no .token - run ./make-token.sh"; exit 1; }
if pgrep -f "hls-server.py.*--port $PORT" >/dev/null; then
  echo "remote server already running on :$PORT"; exit 0
fi

# watch-only instance, localhost only; supervisor resets funnel when it exits
nohup bash -c "
  /usr/bin/python3 hls-server.py --dir stream --port $PORT --watch-only \
    --idle-exit-minutes $IDLE --max-minutes $MAX >> remote.log 2>&1
  $TS --socket=$SOCK funnel reset >> remote.log 2>&1 || true
  echo \"remote off (idle/max/kill) funnel reset\" >> remote.log
" >/dev/null 2>&1 &
sleep 2
pgrep -f "hls-server.py.*--port $PORT" >/dev/null || { echo "remote server failed - see remote.log"; exit 1; }

"$TS" --socket="$SOCK" funnel --bg "$PORT"
echo "REMOTE ON watch-only :$PORT via funnel (auto-off ${IDLE}m idle / ${MAX}m max)"
"$TS" --socket="$SOCK" funnel status || true
echo "Kill switch: ./remote-off.sh"
