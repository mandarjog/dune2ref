#!/usr/bin/env bash
# Scale the Fly app down to the cheap baseline (shared CPU).
# Restarts the machine — active in-memory matches will drop.
set -euo pipefail

APP="${FLY_APP:-dune2v}"

if ! command -v fly >/dev/null 2>&1; then
  echo "error: flyctl not found" >&2
  exit 1
fi

echo "→ Scaling ${APP} to shared-cpu-1x (1 shared vCPU, 512MB RAM)…"
echo "  Warning: machine restart — open multiplayer rooms will be lost."
echo

fly scale vm shared-cpu-1x --memory 512 -a "${APP}"

echo
fly scale show -a "${APP}"
echo
fly status -a "${APP}" || true
echo
echo "Done. Health: https://${APP}.fly.dev/health"
echo "Size up for MP:  $(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/scale-mp.sh"
