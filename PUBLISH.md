# Publishing and Fly.io operations

How to run, deploy, verify, and scale the Dune II browser skirmish on Fly.io.

The production app name used today is **`dune2v`** in region **`sjc`**.  
Public game: `https://dune2v.fly.dev/`  
WebSocket: `wss://dune2v.fly.dev/ws`

Scripts in `scripts/` wrap the common commands. Set `FLY_APP` to override the app name.

---

## 1. Prerequisites

| Tool | Purpose |
|------|---------|
| **Node.js 20+** | Local server and tests |
| **npm** | Install the `ws` dependency |
| **flyctl** | Fly.io CLI (`fly` / `flyctl`) |
| **Docker** (optional) | Fly builds remote by default; local Docker only if you choose local build |
| **Git** | Short SHA baked into the image as the build revision |

Authenticate once:

```bash
fly auth login
fly auth whoami
```

Confirm the app exists (create only if you intend a new app name):

```bash
fly apps list
# first time only, if creating fresh:
# fly apps create dune2v
```

---

## 2. Local run (before publish)

From the **game repository root** (the codebase you are shipping):

```bash
npm install
npm start
# → http://localhost:8080/
# → ws://localhost:8080/ws
```

Optional checks:

```bash
npm test
curl -s http://localhost:8080/health
curl -s http://localhost:8080/api/version
```

Single-player also works by opening the static page without the Node host; multiplayer and recordings require the Node server.

---

## 3. What production is

One Fly app runs:

- Static client (HTML, JS, CSS, maps, assets)
- HTTP API (health, version, feedback, live/admin helpers)
- WebSocket multiplayer host (rooms in **process memory**)
- Persistent volume for multiplayer **recordings** (and related server data)

**Important architecture constraint:** keep **exactly one always-on machine**.  
Rooms live in memory on that process. A second machine would split hosts and guests across different room maps. Do not enable multi-machine horizontal scaling for rooms without a shared room store.

Typical Fly settings for this product:

| Setting | Intent |
|---------|--------|
| `auto_stop_machines = off` | Do not cold-stop mid-match |
| `min_machines_running = 1` | Always one machine |
| `force_https = true` | HTTPS / WSS |
| Volume mount | e.g. `/data` with recordings under `/data/recordings` |
| Default VM (MP-ready) | `performance-1x` / 2GB |
| Idle VM | `shared-cpu-1x` / 512MB |

---

## 4. First-time Fly setup

Run these only when bringing up a **new** app or region.

### 4.1 Create the app

```bash
fly apps create dune2v
```

### 4.2 Create and attach a volume (recordings)

Pick the same region as the app (production uses `sjc`):

```bash
fly volumes create dune2v_data --region sjc --size 1 -a dune2v
```

The app config must mount that volume at `/data` (or whatever path the server expects for `RECORDINGS_DIR`).

### 4.3 App configuration checklist

Ensure the deployed app config includes:

- App name and primary region
- HTTP service on internal port **8080**
- `min_machines_running = 1`, `auto_stop_machines = off`
- Volume mount source → `/data`
- Env `RECORDINGS_DIR=/data/recordings` (or equivalent)
- VM size appropriate for whether you are idle or hosting multiplayer nights

### 4.4 Secrets / admin

If you use a token-gated admin UI, set it as a Fly secret (name depends on server env):

```bash
fly secrets set ADMIN_TOKEN='your-long-random-token' -a dune2v
```

Do not commit real tokens.

---

## 5. Deploy (publish a new build)

### 5.1 Recommended: script

From this reference directory, with the game repo as the current working tree you intend to ship:

```bash
# From the game repository root:
../dune2ref/scripts/deploy.sh
```

Or with an explicit path:

```bash
/Users/mjog/dev/dune2ref/scripts/deploy.sh
```

The script:

1. Requires `fly` and a clean-enough git checkout to read HEAD
2. Runs `fly deploy` with `GIT_COMMIT` build-arg set to the short SHA
3. Prints health and version URLs

Equivalent manual command (run in the game repo root where `Dockerfile` / `fly.toml` live):

```bash
fly deploy --build-arg GIT_COMMIT="$(git rev-parse --short HEAD)" -a dune2v
```

### 5.2 What gets baked

- Production Node image
- Game static files + server
- `GIT_COMMIT` → shown in health, version API, sidebar, WebSocket hello

Because `.git` is typically not in the image, **always pass the build-arg**; do not rely on `git rev-parse` inside the container.

### 5.3 Deploy effects

| Survives deploy | Lost on deploy / machine replace |
|-----------------|----------------------------------|
| Volume data (recordings) | In-memory multiplayer rooms and live matches |
| App config / secrets | Connected WebSocket sessions |

Warn active multiplayer players before deploying.

---

## 6. Verify after publish

```bash
../dune2ref/scripts/verify.sh
# or:
curl -sS "https://dune2v.fly.dev/health"
curl -sS "https://dune2v.fly.dev/api/version"
fly status -a dune2v
fly logs -a dune2v
```

Acceptance:

1. Health returns OK and a revision string.
2. Version API revision matches the SHA you just deployed.
3. Open the site, hard-refresh (cache bust), confirm sidebar `rev` matches.
4. Smoke: start SP skirmish; optionally host a tiny MP room on a second browser.
5. If you use admin, confirm room list loads with your token.

Browser checks:

- Game shell loads over HTTPS
- `wss://` connects when hosting/joining
- Feedback POST succeeds (optional)

---

## 7. Scaling

Rooms are in RAM on one VM. Scaling is **vertical** only.

| Profile | Size | When |
|---------|------|------|
| **Multiplayer night** | `performance-1x`, 2GB RAM | Several concurrent matches / FFA |
| **Idle / cheap** | `shared-cpu-1x`, 512MB RAM | Low traffic |

Scripts:

```bash
../dune2ref/scripts/scale-mp.sh      # up for MP
../dune2ref/scripts/scale-idle.sh    # down to baseline
fly scale show -a dune2v
```

**Warning:** `fly scale vm` **restarts** the machine and **wipes open matches**. Scale before a session, not mid-tournament.

---

## 8. Day-2 operations

| Task | Command / action |
|------|------------------|
| Status | `fly status -a dune2v` |
| Logs | `fly logs -a dune2v` |
| SSH | `fly ssh console -a dune2v` |
| Open in browser | `fly apps open -a dune2v` |
| List volumes | `fly volumes list -a dune2v` |
| Restart machine | `fly machine restart <id> -a dune2v` (drops rooms) |
| Kill runaway room | Use admin UI/API with token, or restart machine as last resort |

### Recordings

- Stored under the volume (`RECORDINGS_DIR`, default `/data/recordings`)
- Survive deploys; do not survive destroying the volume
- Back up periodically if you care about long-term replay archives:

```bash
fly ssh console -a dune2v -C "ls -la /data/recordings"
# copy out via sftp/ssh as needed
```

### Feedback / telemetry

Server persists feedback (and any telemetry) according to its store implementation—often on local disk/volume. Check logs after a test submission.

---

## 9. Offline single-file pack (optional distribute)

Solo offline build (no multiplayer):

```bash
# in game repo
npm run pack
# → dist/index.html  (open via file://)
```

This is a **distribution** path, not a replacement for Fly multiplayer hosting.

---

## 10. Rollback

Fly keeps prior releases. To roll back:

```bash
fly releases -a dune2v
fly deploy --image <previous-image-ref> -a dune2v
# or use fly's release rollback flow for your flyctl version:
# fly deploy --image registry.fly.io/dune2v:deployment-...
```

Confirm health/version after rollback. Volume data remains; in-memory rooms were already lost on restart.

---

## 11. Publish checklist (short)

1. [ ] `npm test` (or known-good local smoke) on the commit you ship  
2. [ ] Warn MP players if any live sessions matter  
3. [ ] `scripts/deploy.sh` (bakes `GIT_COMMIT`)  
4. [ ] `scripts/verify.sh` — health + version match SHA  
5. [ ] Hard-refresh browser; sidebar rev matches  
6. [ ] SP smoke + optional MP host/join  
7. [ ] Scale profile correct for the upcoming traffic (`scale-mp` vs `scale-idle`)  

---

## 12. Environment variables (reference)

| Variable | Where | Meaning |
|----------|--------|---------|
| `PORT` | Runtime | Listen port (Fly sets; app default 8080) |
| `HOST` | Runtime | Bind address (`0.0.0.0` in production) |
| `GIT_COMMIT` | Build-arg → image env | Short revision stamp |
| `RECORDINGS_DIR` | Runtime | Directory for MP command-stream recordings |
| `STATIC_ROOT` | Runtime optional | Override static file root |
| `ADMIN_TOKEN` | Secret optional | Gate admin room list/kill |
| `NODE_ENV` | Runtime | `production` in the image |

---

## 13. Common failures

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| Sidebar rev stale after deploy | Browser cache | Hard refresh; confirm `/api/version` |
| Health OK but WS fails | Mixed content / wrong host | Use `https://` and `wss://` on same host |
| Friends cannot join same room | Two machines / old instance | Ensure single machine; `fly scale show`; restart one machine only |
| Recordings missing after deploy | Volume not mounted | `fly volumes list`; check mount path and `RECORDINGS_DIR` |
| OOM / huge lag on MP night | Shared-CPU idle size | `scripts/scale-mp.sh` before the session |
| Deploy lacks git rev | Forgot build-arg | Redeploy with `GIT_COMMIT=$(git rev-parse --short HEAD)` |
