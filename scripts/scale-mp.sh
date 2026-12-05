#!/usr/bin/env bash
# Scale the Fly app up for multiplayer nights (dedicated CPU).
# Restarts the machine — active in-memory matches will drop.
set -euo pipefail

APP="${FLY_APP:-dune2v}"

if ! command -v fly >/dev/null 2>&1; then
  echo "error: flyctl not found" >&2
  exit 1
fi

echo "→ Scaling ${APP} to performance-1x (1 dedicated vCPU, 2GB RAM)…"
echo "  Warning: machine restart — open multiplayer rooms will be lost."
echo

fly scale vm performance-1x --memory 2048 -a "${APP}"

echo
fly scale show -a "${APP}"
echo
fly status -a "${APP}" || true
echo
echo "Done. Health: https://${APP}.fly.dev/health"
echo "Size down later:  $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/scale-idle.sh"
