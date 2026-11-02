#!/bin/sh
# Starts the memory server locally without Docker (embedded Kuzu database).
# First-time setup:
#   curl -LsSf https://astral.sh/uv/install.sh | sh
#   uv venv --python 3.12 .venv && uv pip install --python .venv/bin/python -r requirements.txt
#   cp .env.example .env   # then add GEMINI_API_KEY
set -e
cd "$(dirname "$0")"
exec .venv/bin/uvicorn server:app --host 127.0.0.1 --port 8000 "$@"
