#!/usr/bin/env bash
# Generate the stream token once. Stored only in mac/.token (chmod 600, gitignored).
set -euo pipefail
cd "$(dirname "$0")"
if [ -f .token ]; then echo ".token already exists - delete it to rotate"; exit 0; fi
python3 -c "import secrets; print(secrets.token_urlsafe(32))" > .token
chmod 600 .token
echo "Token created at mac/.token (not printed). Rotate = delete file, rerun, rebuild channel."
