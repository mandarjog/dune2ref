#!/usr/bin/env bash
# Smoke-check the deployed Fly app: health + version (+ optional git compare).
set -euo pipefail

APP="${FLY_APP:-dune2v}"
BASE="${FLY_URL:-https://${APP}.fly.dev}"

if ! command -v curl >/dev/null 2>&1; then
  echo "error: curl required" >&2
  exit 1
fi

echo "→ Checking ${BASE}"
echo

HEALTH="$(curl -fsS "${BASE}/health" || true)"
if [[ -z "${HEALTH}" ]]; then
  echo "FAIL: /health unreachable" >&2
  exit 1
fi
echo "health:   ${HEALTH}"

VERSION="$(curl -fsS "${BASE}/api/version" || true)"
if [[ -z "${VERSION}" ]]; then
  echo "FAIL: /api/version unreachable" >&2
  exit 1
fi
echo "version:  ${VERSION}"

# Best-effort extract rev-like tokens for display
echo
if command -v fly >/dev/null 2>&1; then
  echo "→ fly status -a ${APP}"
  fly status -a "${APP}" || true
  echo
fi

if command -v git >/dev/null 2>&1 && git rev-parse --short HEAD >/dev/null 2>&1; then
  LOCAL_REV="$(git rev-parse --short HEAD 2>/dev/null || true)"
  if [[ -n "${LOCAL_REV}" ]]; then
    echo "local HEAD: ${LOCAL_REV}"
    if echo "${HEALTH} ${VERSION}" | grep -qi "${LOCAL_REV}"; then
      echo "OK: deployed revision mentions local HEAD ${LOCAL_REV}"
    else
      echo "NOTE: deployed body may not include local HEAD ${LOCAL_REV} (stale deploy or different checkout)."
    fi
  fi
fi

echo
echo "Manual: open ${BASE}/ and hard-refresh; confirm sidebar rev matches /api/version."
echo "MP smoke: host a room, join from a second browser, confirm wss works."
