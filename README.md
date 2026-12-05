# dune2ref

Reference package for the **shipped** Dune II browser skirmish (public Fly.io game), separate from the game source tree.

| Document | Contents |
|----------|----------|
| **REQUIREMENTS.md** | Outcome, gameplay, and performance for the live product |
| **PUBLISH.md** | Fly.io setup, deploy, verify, scale, rollback, day-2 ops |
| **scripts/** | Deploy, verify, and vertical scale helpers |

## Scripts

Run from a machine with `fly` authenticated. Override app with `FLY_APP` (default `dune2v`).

| Script | Purpose |
|--------|---------|
| `scripts/deploy.sh` | `fly deploy` with baked `GIT_COMMIT` (expects game repo root via `cwd` or `GAME_ROOT`) |
| `scripts/verify.sh` | Hit `/health` and `/api/version`; show `fly status` |
| `scripts/scale-mp.sh` | Dedicated CPU + 2GB for multiplayer nights (**restarts machine**) |
| `scripts/scale-idle.sh` | Shared CPU + 512MB baseline (**restarts machine**) |

```bash
chmod +x scripts/*.sh

# Deploy current game checkout:
GAME_ROOT=/path/to/game/repo ./scripts/deploy.sh
./scripts/verify.sh

# Before a multiplayer session:
./scripts/scale-mp.sh
# After:
./scripts/scale-idle.sh
```

Production URL: `https://dune2v.fly.dev/`
