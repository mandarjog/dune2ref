# Dune II Browser Skirmish — Product Requirements

| Field | Value |
|-------|-------|
| **Product** | Unofficial browser RTS inspired by *Dune II: The Building of a Dynasty* (Westwood, 1992) |
| **Status** | Shipped, publicly deployed product (not an MVP prototype) |
| **Primary production host** | Fly.io single-app static client + WebSocket game host |
| **Public URL (current)** | `https://dune2v.fly.dev/` |
| **License posture** | MIT for original code; fan project; not affiliated with rights holders; procedural / original art only |

This document describes **outcome**, **gameplay**, and **performance** for the live game. It is self-contained: it does not point at other repository files.

---

## 1. Outcome

### 1.1 Product identity

Players open a browser and play a complete Dune-style RTS:

- Harvest finite spice, manage power and silo capacity, build a rock base, produce armies, and fight under fog of war.
- Single-player skirmish against a competent AI.
- Online multiplayer free-for-all (2–5 players) with live spectators, chat, speed consent, reconnect, and match replays.
- Houses Atreides, Harkonnen, and Ordos with distinct presentation and house-flavored units / defenses.
- Sandworms active on open sand.
- Help, feedback, version stamp, and admin tooling suitable for a public deployment.

The product is a **fully deployed game service**, not a vertical-slice demo. Offline single-file packaging remains a supported distribution path for solo play without multiplayer.

### 1.2 Modes the product must deliver

| Mode | Outcome |
|------|---------|
| **Single-player skirmish** | Human vs AI; house pick; optional start with a free starter base or classic MCV-only; fog, sandworms, and AI on by default; local sim speed control; continue after refresh via autosave. |
| **Multiplayer FFA** | Host creates a shareable room link; 2–5 human seats; server-authoritative real-time simulation; AI off; chat; optional match title; house pick per seat; resign-to-spectate; mid-match elimination while others continue. |
| **Spectate** | Join live matches as a viewer (no orders); camera and leave only; FOW off for true overview; capped spectator count per room. |
| **Replays** | Finished multiplayer matches record a compact command stream; players can watch replays from the main menu; replay re-simulates from the log. |
| **Offline pack** | A single HTML artifact can be opened via `file://` for solo play without a server (multiplayer unavailable). |

### 1.3 Deployment outcome

| Requirement | Detail |
|-------------|--------|
| One production app | Static game assets and WebSocket host run as one always-on Fly machine (rooms are in-process memory; multiple machines would split rooms). |
| HTTPS + WSS | Forced HTTPS; multiplayer over secure WebSocket. |
| Health and version | Health endpoint returns OK and build revision; client sidebar and version API agree after deploy + hard refresh. |
| Persistent volume | Match recordings (and related server data) persist on a mounted volume across deploys. |
| Feedback | Players can submit feedback; server stores/logs it. |
| Admin | Token-gated admin views can list and kill rooms without redeploying. |
| Scale profiles | Operators can scale up for multiplayer nights (dedicated CPU / more RAM) and down to a cheap idle baseline; resize restarts the machine and wipes in-memory matches. |

### 1.4 Success criteria (shipped product)

1. A new player can learn controls from in-game Help and complete a skirmish win or loss against AI without external docs.
2. Two remote players can host/join a room on the production URL, play a full match, chat, and disconnect/reconnect within the reclaim window.
3. A third party can spectate a live match or watch a finished replay.
4. Spice, power, production, combat, fog, sandworms, and win/loss rules remain consistent between single-player and multiplayer (same sim; MP runs on the server).
5. Late-game armies remain playable: pathfinding and combat stay responsive under army caps and multiplayer CPU constraints.
6. Deploy pipeline bakes git revision into the image; operators can verify health, logs, and version after publish.
7. No licensed Westwood art, audio, fonts, or ripped data files ship with the product.

### 1.5 Legal and content boundaries

- Unofficial fan project; not affiliated with Herbert estate, Legendary, or former Westwood rights holders.
- Functional genre names (houses, unit archetypes) are allowed; flavor text must be original.
- Forbidden: original game art, audio, fonts, manual/Mentat verbatim prose, ripped PAK/SHP/VOC data.

---

## 2. Gameplay

### 2.1 Core loop

```text
Establish base (starter base or MCV deploy)
  → Windtraps / power
  → Refinery + harvesters on finite spice
  → Credits under silo capacity
  → Factories, defenses, army (under army size cap)
  → Scout, harass, defend under fog of war
  → Eliminate opponents (no Construction Yard and no MCV)
  → Last house standing wins (FFA may eliminate seats mid-match)
```

### 2.2 Houses and presentation

| House | Role in product |
|-------|-----------------|
| **Atreides** | Selectable in SP and MP; blue presentation; house-flavored long-range defense options. |
| **Harkonnen** | Selectable; red (and additional seat tint variants in FFA); house-flavored heavy options (e.g. siege). |
| **Ordos** | Selectable; green / alternate seat tints; house-flavored roster options (e.g. saboteur). |

Seats in multiplayer map to house colors so five-player FFA remains readable (Atreides, Harkonnen, Ordos, alternate Harkonnen, alternate Ordos).

### 2.3 Match setup (defaults)

| Knob | Shipped default |
|------|-----------------|
| Default map size | **96×96** tiles (classic smaller map retained as an alternate) |
| Tile size | **32×32** logical pixels |
| Start mode | **Base** start: Construction Yard + Windtrap + Refinery + free harvester (classic MCV-only optional) |
| Starting credits / base spice cap | **500 / 500** (invariant: credits never exceed spice capacity) |
| Silo bonus | **+1000** capacity per completed Silo |
| Default sim speed | **2×** (SP adjustable locally; MP via consent) |
| Sandworms | **On** |
| Fog of war | **On** (disableable via debug/query for testing) |
| AI | **On** in single-player; **off** in multiplayer |
| Army size cap | **35** living units per owner |
| Concurrent structure builds | Up to **3** structures under construction per owner |
| Weapon recharge | **On** for designated tanks/towers (magazine + regen) |

### 2.4 Terrain and construction

| Terrain | Build | Notes |
|---------|-------|-------|
| Sand | No | Open ground; worm risk |
| Dune | No | Optional movement penalty |
| Rock | Yes | Only buildable foundation terrain |
| Spice / heavy spice | No | Finite amounts; tile becomes sand when depleted |
| Cliff / blocked | No | Unpathable |

**Placement rules**

- Footprint must sit on rock; must not overlap path-blocking structures.
- Concrete is a non-blocking foundation: walkable, not a combat target; full-footprint concrete grants a hit-point bonus to the completed building; slabs persist after building death.
- Structures require proximity to a completed friendly path-blocking building (first Construction Yard from MCV exempt).
- Units do not block placement; on completion, units whose centers sit on the new blocking footprint are relocated to nearby walkable ground.
- Walls block pathing and auto-merge visually.

### 2.5 Economy and power

| System | Behavior |
|--------|----------|
| Harvest | Harvesters extract spice into cargo, dock at refinery, unload to credits (1 spice → 1 credit by default). |
| Finite spice | No mid-match field regeneration; maps sized for long matches. |
| Refinery | Grants a free harvester on completion; one dock unload at a time; harvesters prefer nearest friendly refinery. |
| Silo cap | Gains clamp to capacity; unload stalls when full until capacity rises or credits are spent. |
| Cargo on death | Lost. |
| Production cost | Credits charged when a build/unit starts; cancel refunds half of cost paid. |
| Power | Windtraps produce; buildings drain. Low power slows structure/unit queues. Gun turrets go offline below a low power ratio. Unit weapons and harvesting ignore power. Construction Yard drains power but is not disabled by low power. |

**Tech spine (representative)**

Construction Yard enables Windtrap and Concrete. Windtrap unlocks Refinery, Barracks, Light Factory, defenses, walls. Refinery unlocks Silo and Heavy Factory. Light Factory unlocks Radar. Additional structures (Repair Yard, Long Range Tower, and house-flavored options) sit on this spine as implemented in balance data.

### 2.6 Units and buildings (shipped roster identity)

**Buildings (core):** Concrete, Construction Yard, Windtrap, Refinery, Silo, Barracks, Light Factory, Heavy Factory, Repair Yard, Gun Turret, Long Range Tower, Wall, Radar.

**Units (core):** Infantry, Trooper, Saboteur, Trike, Quad, Combat Tank, Siege Tank, Harvester, MCV.

Exact costs, hit points, ranges, and cooldowns are balance data and may change without changing this requirements intent. House selection gates or emphasizes house-flavored options.

### 2.7 Movement, pathfinding, and armies

| Rule | Behavior |
|------|----------|
| Stacking | Units may occupy the same tile (path grid is not unit-blocked). |
| Blockers | Path-blocking buildings, walls, cliffs. |
| Path backends | Hybrid: small groups use grid A*; large group point-moves use a shared flow field. Attack-target and harvest paths remain precise as designed. |
| Formation | Group moves spread goal slots so armies do not fully stack on one click. |
| Soft separation | Light push when fully stopped. |
| Stuck recovery | Detect frozen/stuck armies and cascade re-path so blobs do not remain idle forever. |
| Repath budgets | Higher budgets in single-player; tighter caps on multiplayer server ticks to protect frame time. |
| Diagonal movement | No corner-cutting through blocked orthogonals. |
| Arrival | Move completes near goal center (sub-tile threshold). |
| Combat range | Units stop at weapon range when engaging rather than crowding into melee by default. |

### 2.8 Orders and controls

| Action | Behavior |
|--------|----------|
| Select | Click, shift-add, box select; double-click selects all of type. |
| Control groups | Assign and recall groups 1–9. |
| Move | Right-click ground (and trackpad equivalents). |
| Attack / attack-move | Right-click enemy or dedicated attack-move bindings. |
| Harvest | Right-click spice with harvester; helper hotkey sends harvester to nearest spice. |
| Stop | Clear orders and harvest controller idle. |
| Deploy | MCV deploys to Construction Yard when footprint is legal. |
| Follow | Supported follow standoff behavior for unit-relative movement. |
| Build | Sidebar placement ghost; invalid tiles rejected; structure queue respects concurrency cap. |
| Camera | Pan via keys, edge, minimap; no zoom requirement. |
| Pause | Available in single-player; multiplayer uses server clock / consent model for speed, not unilateral pause abuse. |
| Touch | Desktop mouse/keyboard is the supported baseline. |

Replay and spectator sessions are view-only (camera allowed; orders and build disabled).

### 2.9 Combat

| Rule | Behavior |
|------|----------|
| Friendly fire | Never. |
| Targets | Enemy units and path-blocking buildings; concrete is never a target. Incomplete structures can be attacked. |
| Fog | Auto-acquire and firing require the target to be visible to the attacker’s owner (except explicit attack chase memory rules that hold fire while hidden). |
| Damage model | Weapon damage modified by target class (infantry / vehicle / building) and armor; minimum chip damage applies. |
| Turrets | Idle acquire when powered; offline under severe low power. |
| Recharge weapons | Designated weapons use a magazine that regenerates over time when the feature is on. |
| Radio share | Nearby engaged friendlies can share targets over a short radio range so blobs focus fire. |
| Feedback | Hit points, readable death, and combat alerts (including under-attack messaging). |

### 2.10 Fog of war and radar

- Per-owner explored (sticky) and visible (rebuilt each sim tick) masks.
- Vision stamped from living units and completed sighted buildings.
- Unexplored is black; explored-not-visible shows dim terrain and last-known enemy buildings without enemy units.
- Radar enables enemy unit blips on the minimap when those units are in friendly vision; explored enemy buildings can persist as blips. Radar does not reveal the entire map.
- AI respects fog (no omniscient cheat) in single-player.

### 2.11 Sandworms

- Enabled in shipped skirmish and multiplayer by default.
- Attracted by traffic on sand/spice; buildings on rock are safe.
- Present a readable threat (rumble / chew / swallow fantasy); wormsign UI respects visibility rules for the local player.
- Apply equally to all owners.

### 2.12 Artificial intelligence (single-player)

- Builds economy and military, scouts, defends under pressure, and launches periodic attack waves.
- Uses the same order and economy interfaces as a human (no separate god-move layer).
- Respects fog; remembers last-seen threats.
- Can defeat an idle or severely under-developed player on Normal settings.
- Disabled in multiplayer matches.

### 2.13 Win, loss, and FFA elimination

An owner is **eliminated** when they have **no completed Construction Yard and no living MCV**. Walls and concrete do not prevent elimination.

| Context | Outcome |
|---------|---------|
| 1v1 | Eliminated player loses; remaining player wins. |
| FFA | Eliminated seats become spectators/view-only while the match continues; last remaining house wins; draw if no houses remain. |
| Resign | Multiplayer resign drops the seat into spectate without requiring full base destruction. |

### 2.14 Multiplayer session rules

| Topic | Requirement |
|-------|-------------|
| Seats | 2 minimum to start; up to 5 players. |
| Spectators | Supported up to a server cap; no command authority. |
| Authority | Server runs the simulation; clients send orders and render snapshots. |
| Lobby | Name entry, house pick, host room, join via room code/link, optional match title; match starts when enough players connect. |
| Reconnect | Dropped players can reclaim a seat within a grace window using a stable browser identity; intentional leave frees the seat. Sim may keep running while the room is reclaimable. |
| Chat | In-match chat visible on the map/sidebar. |
| Speed | Host/player requests speed change; opponent(s) must accept; server clock applies. |
| Recordings | Command-stream recordings stored on persistent volume; small (typically well under a megabyte per match). |
| Cheats | Debug cheats off in multiplayer; optional query flags for local/dev only. |

### 2.15 Persistence and UX chrome

| Feature | Behavior |
|---------|----------|
| Autosave (SP) | Periodic save during play, on pause, and on tab close; **Continue** restores the skirmish after refresh. |
| Help | In-game help from menu / hotkey. |
| Feedback | Menu or chrome control posts feedback to the server. |
| Version | Visible build revision for support (“what build am I on?”). |
| Query flags (dev) | Debug cheats, disable AI, disable fog, toggle recharge — for testing, not required for normal players. |

### 2.16 Simulation time model

| Concern | Requirement |
|---------|-------------|
| Sim rate | Fixed **20 Hz**; all gameplay rates expressed in **seconds** (`dt = 0.05`). |
| Render | `requestAnimationFrame`; may redraw the same sim state multiple times. |
| Randomness | Seeded gameplay RNG for deterministic re-sim (replays/tests). |
| Speed multiplier | Scales effective sim pacing for SP and consented MP. |

---

## 3. Performance

### 3.1 Client targets

| Metric | Requirement |
|--------|-------------|
| View baseline | Comfortable play at **1280×720** and typical laptop widescreen. |
| Render FPS | Sustain **≥ 30 FPS** in late skirmish / MP spectator view on a mid-range laptop; **~60 FPS** when idle or lightly loaded. |
| Sim feel | Fixed 20 Hz base tick remains stable; speed multipliers must not desync MP clients from the server clock. |
| Memory (browser tab) | Stay within a healthy single-tab budget under normal army caps and 96×96 maps (order of **≤ ~150–200 MB** JS heap in ordinary play; avoid unbounded growth from logs or snapshot leaks). |

### 3.2 Simulation and pathfinding budgets

| Metric | Requirement |
|--------|-------------|
| Map scale | Default **96×96**; path node caps sized for long desert paths (thousands of nodes, not unbounded). |
| Entities | Play constrained by **army size cap (35/owner)** and structure limits; design for multi-base FFA without ECS/WebGL. |
| Sim tick CPU (SP) | Prefer **&lt; 8–12 ms** average per tick on mid-range hardware at representative late game. |
| Sim tick CPU (MP server) | Protect the shared machine: tighter path repath caps, optional tight flow bounds, chunked mass pathing so one order storm cannot stall all rooms. |
| Mass move | Large group orders use flow fields / chunked issue so the army does not freeze for seconds with empty paths. |
| Stuck recovery | Periodic cascade repath recovers frozen blobs without exceeding per-tick CPU caps. |
| Fog | Vision via entity sight stamps — not full-map floods every tick. |
| Minimap | May update slower than full framerate. |
| Terrain | Cache terrain layer; invalidate on spice depletion and structure changes. |

### 3.3 Multiplayer host performance

| Requirement | Detail |
|-------------|--------|
| Single machine | One always-on VM hosts all in-memory rooms; do not horizontally split rooms across machines without a shared room store (out of current architecture). |
| Concurrency | HTTP/WebSocket connection limits configured for dozens to low hundreds of connections; practical concurrent **matches** are limited by CPU and RAM more than raw connection count. |
| Idle vs MP night | **Idle baseline:** shared CPU, 512MB class. **MP night:** dedicated vCPU, 2GB class. Operators scale before sessions; resize restarts and drops open matches. |
| Recordings | Append compact command streams; discard trivial/empty matches; avoid multi-megabyte full-state dumps as the default format. |
| Health check | Liveness probe hits the health endpoint so dead processes are restarted. |
| Background tabs | Client hitch clamping prevents unbounded catch-up storms when a tab returns to foreground. |

### 3.4 Stability expectations

| Scenario | Expectation |
|----------|-------------|
| 1v1 late game at army cap | Playable pathing and combat; ≥30 FPS client. |
| 5-player FFA mid game | Server continues ticking all seats; path budgets may shed peak work but armies recover via cascade. |
| Spectators join a live match | Extra snapshot consumers do not grant command authority or crash the room. |
| Host disconnect / reclaim | Match state survives the reclaim window; intentional leave cleans the seat. |
| Deploy / scale restart | In-memory rooms wipe; recordings on volume survive. |

### 3.5 Observability

| Signal | Use |
|--------|-----|
| Health JSON | Process up; build revision. |
| Version API / sidebar rev | Confirm clients picked up a deploy. |
| Server logs | Room lifecycle, recordings, feedback, perf warnings. |
| Optional client debug overlay | FPS, sim cost, unit counts, AI state (dev/debug). |
| Admin room list | See live rooms; kill runaway matches. |

### 3.6 Performance non-goals

- Mobile-first touch and thermal budgets.
- Infinite army sizes.
- Multiple authoritative regions with seamless cross-region rooms (single primary region deployment).
- Guaranteeing 60 FPS under worst-case 5-player max-army fights on low-end integrated GPUs.

---

## 4. Acceptance checklist

**Outcome**

- [ ] Production URL serves the game over HTTPS
- [ ] Health and version endpoints reflect the deployed revision
- [ ] SP skirmish playable end-to-end vs AI with fog and sandworms
- [ ] MP host/join, chat, fight, resign/spectate, reconnect
- [ ] Live spectate and replay watch work
- [ ] Feedback submission succeeds
- [ ] Offline single-file solo pack still builds and runs without multiplayer

**Gameplay**

- [ ] House select affects presentation and house-flavored options
- [ ] Spice/power/silo/army-cap rules behave as specified
- [ ] Combat, fog, radar blips, and worms readable and fair
- [ ] FFA elimination and last-house-standing resolution correct
- [ ] Help and Continue/autosave work in SP

**Performance / ops**

- [ ] Late SP match holds ≥30 FPS at 1280×720 on mid-range laptop
- [ ] MP on dedicated size survives multi-room evenings without wedging the VM
- [ ] Scale-up / scale-down scripts documented and safe (operators warned about restart)
- [ ] Volume retains recordings across deploys

---

## 5. Document control

| Item | Note |
|------|------|
| Intent | Requirements for the **shipped** game and service |
| Balance numbers | May change in patches; behavioral rules above are the contract |
| Multiplayer architecture | Server-authoritative rooms in one process; clients are thin |
| Offline pack | Solo convenience; production multiplayer requires the hosted service |
