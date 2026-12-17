#!/usr/bin/env bash
# Usage: ./build-channel.sh "http://192.168.1.50:8917/<token>" "https://host.ts.net/<token>"
# (LAN base + remote tunnel base, no /live.m3u8). VERSION defaults to AppVersion() in
# channel/components/VersionHistory.brs.
# Project rule: every build is archived to versions/ (built zip
# chmod 600 - contains token - plus token-free source snapshot) so any
# version can be reverted by sideloading its zip. Add the version's entry
# to VERSION_HISTORY.md + VersionHistory.brs BEFORE building.
set -euo pipefail
cd "$(dirname "$0")"
URL="${1:-http://REPLACE_MAC_IP:8917/REPLACE_TOKEN}"
URL="${URL%/live.m3u8}"; URL="${URL%/}"
REMOTE_URL="${2:-https://REPLACE_REMOTE_HOST/REPLACE_TOKEN}"
REMOTE_URL="${REMOTE_URL%/live.m3u8}"; REMOTE_URL="${REMOTE_URL%/}"
VERSION="${VERSION:-$(sed -n 's/.*return "\([0-9][0-9.]*\)".*/\1/p' channel/components/VersionHistory.brs | head -1)}"
IFS=. read -r MAJ MIN BLD <<<"$VERSION"
OUT="$PWD/muse-screen.zip"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cp -R channel/. "$TMP/"
python3 - "$TMP/components/Config.brs" "$URL" "$REMOTE_URL" <<'PY'
import sys, re
path, url, remote = sys.argv[1], sys.argv[2], sys.argv[3]
src = open(path).read()
src = re.sub(r'return "http://REPLACE[^"]*"', 'return "%s"' % url.replace('"',''), src, count=1)
src = re.sub(r'return "https://REPLACE[^"]*"', 'return "%s"' % remote.replace('"',''), src, count=1)
open(path,"w").write(src)
PY
# stamp manifest version from VERSION (major.minor.build)
sed -i.bak -e "s/^major_version=.*/major_version=$MAJ/" \
           -e "s/^minor_version=.*/minor_version=$MIN/" \
           -e "s/^build_version=.*/build_version=$(printf %05d "$BLD")/" "$TMP/manifest"
rm -f "$TMP/manifest.bak"
rm -f "$OUT"
(cd "$TMP" && zip -qr "$OUT" manifest source components images)
# archive for revert (skip archiving placeholder builds over a real archive)
mkdir -p versions
if [[ "$URL" != *REPLACE* ]]; then
  cp "$OUT" "versions/muse-screen-v$VERSION.zip"
  chmod 600 "versions/muse-screen-v$VERSION.zip"
  rm -f "versions/muse-screen-v$VERSION-source.zip"
  zip -qr "versions/muse-screen-v$VERSION-source.zip" channel mac build-channel.sh README.md VERSION_HISTORY.md -x 'mac/__pycache__/*' 'mac/.token' 'mac/stream/*' 'mac/*.log' '*.log'
  (cd versions && { command -v sha256sum >/dev/null && sha256sum "muse-screen-v$VERSION.zip" "muse-screen-v$VERSION-source.zip" || shasum -a 256 "muse-screen-v$VERSION.zip" "muse-screen-v$VERSION-source.zip"; } > "muse-screen-v$VERSION.sha256")
  echo "Archived versions/muse-screen-v$VERSION.zip (+source, sha256)"
fi
echo "Built $OUT (v$VERSION)"; unzip -l "$OUT"
