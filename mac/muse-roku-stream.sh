#!/usr/bin/env bash
# Muse Screen - Mac streamer. Captures a Mac display with ffmpeg/AVFoundation,
# encodes H.264 + silent AAC, writes rolling HLS, serves it token-gated.
#
# Usage:
#   ./muse-roku-stream.sh list          # list capture devices (find "Capture screen N")
#   ./muse-roku-stream.sh lan           # same Wi-Fi as Roku (binds LAN, token required)
#   ./muse-roku-stream.sh local         # bind 127.0.0.1 only (for an approved tunnel)
#   SCREEN_INDEX=2 ./muse-roku-stream.sh lan
#   TEST=1 ./muse-roku-stream.sh lan    # test pattern instead of screen (no permission needed)
#
# First real run: macOS will ask Screen Recording permission for Terminal/ffmpeg.
# System Settings > Privacy & Security > Screen Recording > enable, then rerun.
# Stop with Ctrl-C. Stream dir is wiped on each start. Nothing is exposed publicly
# by this script: LAN mode is home-network only; remote use needs a separate,
# Owner-approved token-gated tunnel pointed at 127.0.0.1:8917 (see README).
set -euo pipefail
cd "$(dirname "$0")"
MODE="${1:-lan}"
PORT="${PORT:-8917}"
FPS="${FPS:-30}"
SCREEN_INDEX="${SCREEN_INDEX:-1}"
STREAM_DIR="$PWD/stream"

command -v ffmpeg >/dev/null || { echo "ffmpeg missing: brew install ffmpeg"; exit 1; }

if [ "$MODE" = "list" ]; then
  ffmpeg -hide_banner -f avfoundation -list_devices true -i "" 2>&1 || true
  echo; echo "Pick the index labelled 'Capture screen ...' and run: SCREEN_INDEX=<n> $0 lan"
  exit 0
fi

[ -f .token ] || ./make-token.sh
TOKEN="$(cat .token)"

rm -rf "$STREAM_DIR"; mkdir -p "$STREAM_DIR"

SERVER_ARGS=(--dir "$STREAM_DIR" --port "$PORT")
[ "$MODE" = "lan" ] && SERVER_ARGS+=(--lan)
/usr/bin/python3 hls-server.py "${SERVER_ARGS[@]}" &
SERVER_PID=$!
trap 'kill $SERVER_PID 2>/dev/null || true' EXIT INT TERM

if [ "$MODE" = "lan" ]; then
  IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || echo YOUR_MAC_IP)"
  echo "Roku stream on http://$IP:$PORT/<token>/live.m3u8 (token in mac/.token, never printed)"
else
  echo "Local only: http://127.0.0.1:$PORT/<token>/live.m3u8"
  echo "Remote tunnel = separate step, only with owner approval. See README."
fi

if [ "${TEST:-0}" = "1" ]; then
  INPUT=(-re -f lavfi -i "testsrc2=size=1280x720:rate=$FPS" -f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=48000")
else
  # Video = screen device, audio = silence (Roku HLS is happiest with an AAC track;
  # capturing Mac system audio needs a loopback device - out of scope v1, watch-only).
  INPUT=(-f avfoundation -capture_cursor 1 -framerate "$FPS" -i "$SCREEN_INDEX:none"
         -f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=48000")
fi

ENC=(-vf "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps=$FPS,format=yuv420p"
  -c:v libx264 -preset veryfast -tune zerolatency -profile:v high -level 4.1
  -b:v 3000k -maxrate 3000k -bufsize 6000k -g $((FPS*2)) -keyint_min $((FPS*2)) -sc_threshold 0
  -c:a aac -b:a 96k -ar 48000 -ac 2
  -f hls -hls_time 2 -hls_list_size 6
  -hls_flags delete_segments+independent_segments+omit_endlist
  -hls_segment_filename "$STREAM_DIR/seg%05d.ts"
  "$STREAM_DIR/live.m3u8")
if [ "${TEST:-0}" = "1" ] || [ "${CAPTURE:-quartz}" = "avfoundation" ]; then
  ffmpeg -hide_banner -loglevel warning "${INPUT[@]}" -map 0:v -map 1:a "${ENC[@]}"
else
  W=$(/usr/bin/python3 -c "import Quartz;d=Quartz.CGMainDisplayID();print(Quartz.CGDisplayPixelsWide(d))")
  H=$(/usr/bin/python3 -c "import Quartz;d=Quartz.CGMainDisplayID();print(Quartz.CGDisplayPixelsHigh(d))")
  /usr/bin/python3 capture.py "$FPS" | ffmpeg -hide_banner -loglevel warning \
    -f rawvideo -pix_fmt bgra -s "${W}x${H}" -r "$FPS" -i - \
    -f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=48000" \
    -map 0:v -map 1:a "${ENC[@]}"
fi
