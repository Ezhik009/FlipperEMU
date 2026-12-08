#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -f /tmp/flipperemu-web.pid ]] && kill -0 "$(cat /tmp/flipperemu-web.pid)" 2>/dev/null; then
    exit 0
fi
nohup .venv/bin/uvicorn web.server:app --host 0.0.0.0 --port 8000 \
    >/tmp/flipperemu-web.log 2>&1 &
echo $! >/tmp/flipperemu-web.pid
