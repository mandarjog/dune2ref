#!/usr/bin/env bash
# Deploy the Dune II game to Fly.io with a baked git revision.
# Run from the game repository root (directory that contains fly.toml / Dockerfile),
# or set GAME_ROOT to that path.
set -euo pipefail

APP="${FLY_APP:-dune2v}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Default: sibling game repo next to dune2ref
DEFAULT_GAME_ROOT="$(cd "${SCRIPT_DIR}/../../dune2" 2>/dev/null && pwd || true)"
GAME_ROOT="${GAME_ROOT:-${DEFAULT_GAME_ROOT:-$PWD}}"

if ! command -v fly >/dev/null 2>&1; then
  echo "error: flyctl not found (install from https://fly.io/docs/hands-on/install-flyctl/)" >&2
  exit 1
fi

if [[ ! -f "${GAME_ROOT}/fly.toml" && ! -f "${GAME_ROOT}/Dockerfile" ]]; then
  echo "error: ${GAME_ROOT} does not look like the game repo (no fly.toml/Dockerfile)." >&2
  echo "  cd into the game root, or set GAME_ROOT=/path/to/game" >&2
  exit 1
fi

cd "${GAME_ROOT}"

if ! command -v git >/dev/null 2>&1; then
  echo "error: git is required to bake GIT_COMMIT" >&2
  exit 1
fi

REV="$(git rev-parse --short HEAD)"
echo "→ Deploying app=${APP} rev=${REV}"
echo "  root=${GAME_ROOT}"
echo

fly deploy \
  --build-arg "GIT_COMMIT=${REV}" \
  -a "${APP}"

echo
echo "Deploy finished."
echo "  Health:  https://${APP}.fly.dev/health"
echo "  Version: https://${APP}.fly.dev/api/version"
echo "  Game:    https://${APP}.fly.dev/"
echo
echo "Verify:  ${SCRIPT_DIR}/verify.sh"
echo "Note:    machine restart drops in-memory multiplayer rooms; recordings on the volume survive."
