#!/usr/bin/env bash
# Start the API (and the web app, if app/build/web exists) on http://127.0.0.1:8000.
# Reads SUPABASE_URL / SUPABASE_KEY from .env by parsing KEY=value lines (the file is never sourced or printed).
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -f .env ]]; then
  while IFS='=' read -r key value; do
    [[ "$key" =~ ^(SUPABASE_URL|SUPABASE_KEY|CORS_ALLOW_ORIGINS)$ ]] && export "$key=$value"
  done < .env
fi
exec .venv/bin/python -m uvicorn src.api:app --host "${HOST:-127.0.0.1}" --port "${PORT:-8000}"
