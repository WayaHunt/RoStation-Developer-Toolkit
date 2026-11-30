#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")"
exec python3 mcp/director_app.py "$@"
