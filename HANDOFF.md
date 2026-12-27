# Momo Express — handoff prompt for the next AI

You are taking over **Momo Express**, a Vite + TypeScript + Three.js (0.188) + Rapier
(`@dimforge/rapier3d-compat` 0.21) browser game about a warm, cel-shaded Kathmandu
scooter ride and a Vs AI momo-delivery brawl. The owner has paused the previous
agent mid-task and committed the current state to GitHub so you can continue.

**Repo:** https://github.com/roshanwastaken/momo-express (branch `master`)
**Read first:** `AGENTS.md`, `PROGRESS.md`, this file, then the code you touch.
**Run from repo root:** `npm install`, `npm run dev`, `npm run build` (must pass).
The repo's previous commit history shows the owner's style; follow `AGENTS.md`.

---

## 0. Ground rules

- **Do not switch physics engines.** Keep Rapier, Three.js, Vite and the existing
  dependencies unless the owner explicitly approves a change.
- **Do not rewrite working systems.** Preserve the menu styling, Story Mode lock,
  existing maps, fixed 60 Hz loop, steamer stack, camera collision/fading, static
  batching, quality auto-downshift, shared `RiderInput`/`Rider` layers, fight feel
  (hit-stop, shake, slow-mo), difficulty tiers, pause/restart/`R`, win/lose/draw,
  taunt flow (2.5 s cap, mute, repeat-click safety), touch controls, portrait
  overlay, debug overlay and disposal when leaving maps.
- **Work in milestones. Stop after each milestone and report what you built and
  what you verified** so the owner can test before you continue. Do not start the
  next milestone until the owner says so.
- **Do not commit or push unless the owner explicitly asks you to.** Keep changes
  small, readable and relevant. Never commit secrets, `.env*`, `private/` notes,
  machine paths, logs, `node_modules/` or `dist/`.
- **Assets and licences:** only self-made, CC0 or clearly open-source-compatible
  assets and libraries. Record every new model, texture, font or sound with its
  source and licence in `CREDITS.md` (and third-party licences if needed). No paid
  APIs, remote runtime services, analytics or unlicensed downloads. Existing
  textures are procedural canvases in `src/textures.ts`; Devanagari shop signs
  stay inside the game world.
- **Editorial:** keep copy spoiler-free; never publish `private/` notes.
- **Dev-only UI** (such as the AI graph overlay) must only run in development
  (`import.meta.env.DEV`) and must not leak into production builds.
- **Verification bar:** `npm run build` (tsc `--noEmit` + Vite build) must pass
  with only the pre-existing Three.js chunk-size warning. Exercise changes in a
  real browser via `npm run dev` and the dev hooks; inspect rendered frames, not
  just numbers. Background/throttled tabs make FPS readings unreliable — use
  draw calls/triangles for budgets and check real FPS in a focused tab. Budget:
  60 FPS desktop at 1080p, 30+ FPS mobile.
- **No automated gameplay test suite exists yet.** Say what you verified and what
  you did not.

---

## 1. Where the repo stands right now

Committed and pushed in the handoff commit: the earlier Vs AI phase + the driving
research prototype/handoff docs. Already implemented:

- **UI shell & styling:** self-hosted Baloo 2 / Mukta fonts, truck-art menu over
  the live street, responsive/portrait handling, touch controls, settings modal
  (sound, quality, difficulty), controls modal, toasts, debug overlay.
- **Runtime systems:** `src/quality.ts` (tiers + auto-downshift), `src/audio.ts`
  (Web Audio SFX + taunt, placeholder-safe), `src/memes.ts` + `public/memes.json`,
  `src/settings.ts` (localStorage), `src/riderInput.ts` (`RiderInput`,
  `ScriptedRiderInput`, `PlayerRiderInput`, `TouchInputLike`), `src/dispose.ts`.
- **Maps & match:** `src/stage.ts` contracts (`MapStage`, `CameraStage`,
  `ScooterStage`), `src/maps/marketChowk/` (data-driven 3x3 chunk map with kiosk,
  alleys, ramps, stalls, waypoints, deliveries, fight spots, LOD/instancing),
  `src/modes/vsAi/` (`Rider`, `AiDriver`, `VsAiMatch`: restock/delivery loop,
  kicks, momo throws, horn, scoring, result, difficulty, pause/reset, debug HUD).
  `src/main.ts` owns engine/menu/match lifecycle and dev hooks; `src/shell.ts`
  owns DOM; `index.html` owns markup/CSS.
- **Existing street:** `src/game.ts` + `src/world.ts` + `src/street.ts` + procedural
  art modules (`architecture.ts`, `landmarks.ts`, `props.ts`, `textures.ts`,
  `palette.ts`, `atmosphere.ts`, `life.ts`, `assets.ts`, `stack.ts`, `camera.ts`,
  `scooter.ts`, `input.ts`, `touch.ts`). `src/bazaar.ts` is the old bazaar area.
- **Driving research/prototype (not yet ported):** see `docs/handoff/`. The
  controller pick, prototype and tuning harness are ready; Step 1 below is to
  finish tuning, port it into `src/scooter.ts` and add a test strip.

Known gaps / issues to keep in mind:

- Current `Scooter` is still the hand-written kinematic-position controller; it
  has not been replaced yet. `boost` does not exist yet in inputs/HUD/touch.
- Old Market Chowk AI (`src/modes/vsAi/ai.ts`) uses a waypoint graph with
  direction-aware Dijkstra + turn penalties; it still corners badly and sometimes
  gets stuck near the chiya stall around `(-2.8, 20.1)` before recovering. The new
  big map and the AI-path requirement below supersede it.
- Earlier Vs AI work still lacks full manual verification of held-key driving,
  ramps, action cooldowns, restock/delivery/scoring, `R`/pause/camera/result/
  play-again/menu disposal, multi-angle visuals, mobile/touch portrait and quality
  auto-downshift. Re-verify anything you touch.
- Final taunt/meme audio and written meme lines arrive later; keep placeholder /
  silent fallbacks working. `public/audio/vsai-taunt.mp3` is not present.
- Existing verification notes/history live in `PROGRESS.md`.

### Files you will most likely touch

| Path | Role |
| --- | --- |
| `src/config.ts` | All tuning numbers (physics, scooter, stack, camera, vsAi, quality) |
| `src/scooter.ts` | Current hand-written scooter physics + model; replace physics, keep API |
| `src/stack.ts` | Steamer tower sway/tip/free bodies, tray mount (`CONFIG.scooter.tray`) |
| `src/riderInput.ts`, `src/input.ts`, `src/touch.ts` | Input contract/keyboard/touch adapters |
| `src/modes/vsAi/rider.ts`, `mode.ts`, `ai.ts` | Riders, match loop, AI driver |
| `src/maps/marketChowk/data.ts`, `stage.ts` | Legacy data-driven map schema/example |
| `src/stage.ts` | `MapStage`/`CameraStage`/`ScooterStage` contracts |
| `src/main.ts`, `src/shell.ts`, `index.html` | Engine lifecycle, menu/HUD DOM, CSS, dev hooks |
| `src/settings.ts`, `src/memes.ts`, `public/memes.json` | Persisted prefs, meme lines |
| `docs/handoff/vehicle-proto.mjs`, `drive-scenarios.mjs` | Tuning prototype + scenarios |

Dev hooks (dev builds only) include `__momo`, `await __momoReady`, `__momoView`,
`__momoPerf`, `__momoCam`, `__momoPointBlocked`, `__momoPhase`, `__momoMatch`,
`__momoHud`, `__momoMapInfo`, `__momoQuality`, `__momoDebug`, `__momoPreviewResult`,
`__momoSkipTaunt`, `__momoStart`, `__momoStart` / `__momo.reset()`.

---

## 2. Decisions already made (do not relitigate)

### Driving controller pick (Step 1)

Use **Rapier's built-in `DynamicRayCastVehicleController`** through the existing
`@dimforge/rapier3d-compat@0.21.0` (Apache-2.0, maintained, no new dependency, no
engine switch), tuned as a two-wheeler: front wheel at `z ≈ +0.62`, rear at
`z ≈ -0.55`, both `x = 0`, on a dynamic chassis body (mass ~150 kg, low/central
COM, CCD). Add custom upright balance assist, visual lean, drift, and boost on
top. Rejected alternatives (already researched): `ecctrl@2.0.2` (MIT, React/R3F/leva
stack), `cannon-es@0.20.0` RaycastVehicle (MIT, stale since 2022, car-style,
second physics engine), `@enable3d/ammo-physics@0.26.1` (LGPL-3.0, Ammo.js, pinned
three 0.171), `burn-the-wheel@1.0.0-rc.2` (MIT, brand-new RC),
`@skidpad/core@0.14.0` (MIT/Apache, four-wheel Rust/WASM sim, early 0.x). Report
this pick and why in your first milestone.

### Gameplay / map

- The Vs AI mode stays a **delivery brawl** (kick, momo throw, horn, delivery,
  restock, score, Vs AI) — do **not** turn it into a lap race.
- The **new much bigger open map will replace compact Market Chowk as the Vs AI
  map**. Keep Market Chowk and the existing street/bazaar playable/unchanged for
  now, and expose them through level select where applicable.
- Do not change existing gameplay tuning while doing art/menu/refactor work.

### Assets, audio and memes

- Final voice recordings / meme lines arrive later. Use placeholder or silent
  fallback paths; never block the game on missing audio or lines.
- Meme lines only appear on big moments, at most one every 20 seconds, last about
  2 seconds, and never cover the road. Keep the current data-driven meme lookup
  and placeholder handling working.
- Every new model, texture, font or sound needs a source + licence in `CREDITS.md`.

---

## 3. Ordered work plan

The owner's original order was: (1) driving on a test strip, (2) models, (3) one
map district, (4) remaining districts, (5) AI and polish. New requests below are
folded in. **Build the pre-match menu flow with dummy characters before the AI
paths; stop after every milestone so the owner can test.**

### Milestone 1 — Driving on a test strip (resume here)

Goal: replace the hand-written scooter driving with a researched, maintained
controller (`DynamicRayCastVehicleController`) with balance assist, visual lean,
smooth steering, drift and boost — first proven on a dedicated **test strip**
reachable from the menu, then usable by existing modes.

**Prototype status (already verified in Node):**

- Files: `docs/handoff/vehicle-proto.mjs` (model) and
  `docs/handoff/drive-scenarios.mjs` (scenarios). Run from repo root:
  `node docs/handoff/drive-scenarios.mjs [idle|accel|steer|drift|ramp|reverse|wall|all]`.
- Working: straight accel ~0 → 12.9 m/s (46 km/h) in ~4 s, boost to ~15.2 m/s
  (55 km/h), stable steering/slalom (roll ≤ ~13°, speed bleed on tight low-speed
  turns), reverse + steer, ramp jump (y peak ~1.97 m at 1.7 m ramp, landing
  impact ~6.2 m/s), no flipping in those runs.
- **Needs tuning before porting:** handbrake drift. The current `.9 s` drift
  scenario reaches ~42° slip and ~-158° yaw by the end (it over-rotates, though
  far less violent than the first version); gentle drift still swings ~73° in the
  harness. Tune rear grip/side stiffness/slide decel/engine keep (or cap yaw) so
  a handbrake turn is controllable and releases cleanly; also verify
  `joltForward` fires on wall crashes in the harness (wall traces currently show
  `jolt=0.0`, so check the crash timing/condition) and check `landingImpact`.

**Prototype tunables (current `DEFAULTS` in `docs/handoff/vehicle-proto.mjs`):**
mass 150, COM `(0, 0.44, -0.04)`, inertia `(34, 28, 14)`, chassis
`hx 0.22, hy 0.30, hz 0.62` at `y 0.48`, friction 0.12, restitution 0.05, CCD on;
wheels radius 0.28, hardY 0.46, travel 0.14, frontZ 0.62, rearZ -0.55, stiffness
180, compression 14, relaxation 18, maxForce 16000, frictionSlip 2.4,
sideStiffness 1.0; linear/angular damping 0.02/0.35; `indexUpAxis = 1`,
`setIndexForwardAxis = 2`, `canSleep(false)`. Rest length includes sag:
`restLength = hardY - wheelRadius + 9.81 / (2 * stiffness)`. Engine-force,
brake, steering, friction/side-grip changes are set per wheel each step;
`ctrl.updateVehicle(dt, RAPIER.QueryFilterFlags.EXCLUDE_DYNAMIC)` is called
immediately before `world.step()`. Balance assist applies a corrective torque
impulse toward the summed wheel-contact normal (grounded kp 150 / kd 26) or sky
(air kp 20 / kd 8), body I 22; visual lean is a smoothed mesh roll driven by
lateral acceleration (gain 0.028, max 0.34 rad, smooth 7) while the physics body
stays controlled. Drive model: max speed 13, reverse max 5, engine accel 4.5,
boost accel 4.0, boost max speed scale 1.36, boost duration 2.6 s, recharge 5 s,
release lock 0.18, taper 2.5, brake 9, reverse accel 4.2, coast 1.8, handbrake
straight decel 22, drift min speed 3.6, steer max angle 0.50 rad, steer rate 4,
steer return 6, high-speed steer starts 4.5 m/s and keeps 30% authority.
Keep tuning numbers in `src/config.ts` (new vehicle/assist/boost/drift/test-strip
blocks); keep legacy keys (`CONFIG.scooter.maxSpeed`, `tray`, `colors`, etc.)
that other modules read.

**What to implement:**

1. Port the tuned prototype into `src/scooter.ts` with a Rapier dynamic body +
   `world.createVehicleController(body)`. Preserve the public API used elsewhere:
   `mesh`, `position`, `orientation`, `velocity`, `yaw`, `speed`, `grounded`,
   `spawn`, `maxSpeedScale`, `yawRate`, `latAccel`, `longAccel`, `joltForward`,
   `landingImpact`, `reset`, `teleport`, `applyKnock`, `trayMountPoint`,
   `dispose`, exported `ScooterColors`, and the `update(...)` call signature
   (add optional `boost`). Attach the tray colliders to the dynamic chassis so
   detached steamers collide with the scooter; keep reset/teleport resetting body
   pose + velocities; `dispose()` must call `world.removeVehicleController(ctrl)`
   before removing the body and tray colliders.
2. Mind the loop order: both `Game.fixedUpdate` (`src/game.ts`) and
   `VsAiMatch.fixedUpdate` (`src/modes/vsAi/mode.ts`) currently call
   `scooter.update(dt, ...)` and then `physics.step()`, with `afterPhysics` after.
   `updateVehicle` must run immediately before `world.step()`, and readouts are
   best refreshed after the step. Restructure that boundary carefully (e.g. a
   pre-step control call + post-step readout, or a vehicle `tick`/`afterPhysics`
   hook) without breaking hit-stop/slow-mo (`physics.timestep = simDt` in
   `VsAiMatch`, no physics step during hit-stop) or any camera/stack consumers.
   Verify on both the test strip and Vs AI.
3. Add **boost** consistently across the input contract: `ShiftLeft`/`ShiftRight`
   in `Input` with a `boost` getter, `TouchInputLike.boost`, `RiderInput.boost`,
   `ScriptedRiderInput.boost` (reset false; AI may use it later on straights),
   `PlayerRiderInput.boost` merging keyboard + touch, and a touch button
   `data-touch="boost"` in `index.html`/`src/touch.ts`. Update hint/controls text
   (`Shift` = boost, `Space` = handbrake/drift). Keep `W/S` throttle/brake,
   `A/D` steer, `Q/E/F/H` actions.
4. Build a **test strip** stage implementing the `CameraStage` contract (e.g.
   `src/testStrip.ts`): scene/sky/lighting/ground, wide straight lane, slalom or
   lane markers, ramp/launch, corner/brake area, drift pad, boost strip, walls /
   obstacles for crash tests, `bounds`, `castGround`, `castCamera`,
   `pointInsideFixed`, `updateFades`, `update`, `applyQuality`, `dispose`.
   Reuse palette/toon helpers and physics helpers (`addFixedCuboid`,
   `addFixedCylinder`, trimesh ramps) so it matches the art style and is cheap.
   Wire it into `src/main.ts` + `src/shell.ts` + `index.html` as a menu utility
   button (e.g. "Test strip") and a dev hook (`__momoTestStrip()`), with its own
   lifecycle/disposal, pause/`R` reset, camera cycling and HUD (or minimal
   labels) while keeping Story Mode locked and the existing Vs AI flow intact.
5. Verify: `npx tsc --noEmit`, `npm run build`; in browser drive the strip
   (accel, brake/reverse, steer both ways, handbrake drift, boost, ramp jump,
   wall crash + recovery, `R` reset, pause/resume, return to menu), check
   `__momoCam()` (`insideWall:false`, sane distance), console errors = 0, and
   regression smoke on Vs AI start/spawn. Report the controller pick/licence/
   rationale, tuning, what you tested and what is still open. **Stop for owner
   testing.**

### Milestone 2 — Models

- Build a **detailed scooter** (body panels, headlight, mirrors, handlebars, seat,
  fenders, wheels, suspension, exhaust, number plate) and a **helmeted rider**;
  upgrade the **tiered momo steamers** (lids, rims, straps, steam) while keeping
  them readable from the chase camera and cheap enough for the draw-call/triangle
  budget. Prefer good licensed CC0 models; otherwise model carefully from code
  primitives/procedural textures. Keep the scooter model swappable via character/
  scooter colour options (see Milestone 3 customization).
- Record all new assets and licences in `CREDITS.md`; if a model is self-made say
  so. Check from multiple camera distances; measure draw calls/triangles before
  and after. `npm run build` + browser check, then **stop for testing**.
- Note: characters are people who ride the scooter, not different scooters
  (see Milestone 3); detailed character models should be swappable later through
  data paths.

### Milestone 3 — Pre-match menu flow with dummy characters + language/title

Owner explicitly asked: **build the menu flow with dummies first, then the AI
paths. Stop after each so the owner can test.** This milestone covers the flow
and the language/title request; split them into two stop-points if useful
(flow first, then language), but keep both before AI paths.

**New flow:** Main menu → Character select → Customization → Opponent select →
Level select → Loading → Match.

- Every step needs a **Back** button (and keyboard/touch operation, focus
  handling, Escape behavior consistent with existing modals/overlays), and the
  game must **remember the last choices** across reloads (extend
  `src/settings.ts` or a small persisted profile; keep localStorage safe/fallback).
- Keep the existing main menu visual style, Story Mode lock, Settings/Controls
  utilities, taunt flow + 2.5 s cap/mute/skip and Loading screen. The taunt may
  sit before Loading (as today) or inside Loading, but don't lose it.
- **Characters (4 dummy characters):**
  - Characters are the **people who ride the scooter**, not different scooters.
  - Define 4 dummies in a data file (e.g. `src/characters.ts` or
    `public/characters.json` — pick a clear schema) with a model path so detailed
    models can be swapped in later without code changes. For now all 4 share a
    simple low-poly body (can be code-built placeholder geometry) and differ by
    name and colours. Use safe Latin names/placeholders; they are editable data.
  - Refactor `Rider`/`Scooter` visual wiring so the player and rival appearance
    comes from character data + customization, not hardcoded colours. Rival name
    currently hardcoded "Dai" in `VsAiMatch` — move identity to data. AI difficulty
    stays from `CONFIG.vsAi.ai` but is selected in Opponent select.
- **Customization:** outfit colour (character), helmet (colour and/or style/
  visibility), scooter colour, with a **rotating 3D preview** that updates live.
  Keep preview rendering lightweight (own small scene/canvas or main-renderer
  region, capped pixel ratio, disposed properly when leaving). Remember choices.
- **Opponent select:** pick AI character (one of the 4) and difficulty
  (easy/normal/hard), persisted and applied to the match.
- **Level select:** show the new big map and existing playable maps (e.g. Market
  Chowk; expose the street/bazaar as a playable card only if it works cleanly)
  with **previews** (no unlicensed images; previews can be rendered/captured from
  data/palette or built in code and documented). **Unfinished levels show as
  locked.** The new big map stays locked/"coming soon" until its milestone if it
  isn't built yet; selecting a level starts that map through the match factory.
  Prepare a map registry instead of hardcoding `marketChowk` in `main.ts`.
- **Language + title (owner request):**
  - Add a **Neplish / Hinglish** toggle on the **main menu** and in **settings**,
    remembered in storage. Both languages use **Latin letters only** in UI copy.
  - Move **all menu text, HUD labels, buttons and meme lines** into
    `public/neplish.json` and `public/hinglish.json` (or two sections of
    `memes.json`) with **matching keys**, so the owner's friend can edit copy
    without touching code. Keep keys stable and grouped; document the schema in a
    comment or `CREDITS`/README if helpful.
  - Switching language must **update the visible screen without reload**.
    Missing lines/keys fall back to **Neplish**; keep placeholders where lines
    aren't written yet (e.g. `""` or placeholder tokens; never crash on missing).
    Meme lines in the active language replace the current single `memes.json`
    lookup while preserving `getMeme`/`getMemeFirst`/taunt fallback behavior and
    placeholders like `{rival}`, `{points}`, `{time}`.
  - **Homepage title:** render the big title **"MOMO EXPRESS"** in English with
    the existing heading font; **remove the Devanagari title and the duplicate
    small "Momo Express" badge**. Make sure it fits on phones (clamp sizes,
    test narrow/landscape). Keep Devanagari **shop signs inside the game world**
    untouched. Localize other static homepage/loading/HUD strings through the
    language files (no Devanagari in UI outside world signage).
- Verify: full click-through on keyboard and touch from menu → back/forward at
  each step → play; reload remembers character/customization/opponent/difficulty/
  level/language; language switches live with fallback; title fits phone widths;
  `npm run build` + browser check with zero console errors; existing Vs AI still
  starts and plays. **Stop for owner testing.**

### Milestone 4 — New big open tile-grid Vs AI map

Requirements from the owner (still in force):

- **Much bigger open delivery map** for Vs AI, not a compact arena: wide main
  roads for speed, narrow gullies as risky shortcuts, chowks for fights, a temple
  square, bazaar, hillside lanes and ramps; **several routes between any two
  points**, **no dead ends**.
- **Data-file tile grid** with validation for reachability and no overlap.
- **3 momo shops for restocking** (replace the single central kiosk assumption in
  `MapStage`/`VsAiMatch`/`AiDriver`/minimap/HUD: generalize `shop` to shops list
  and choose nearest/relevant; restock logic, markers and minimap must handle 3).
- **Spread-out delivery points**; AI pathfinding, minimap and direction arrow.
- **Chunk loading by render distance** (follow quality profile like Market Chowk,
  with LOD/instancing/batching to keep draw calls and triangles affordable).
- Validate tile grid connectivity/overlaps and that every shop, delivery point,
  spawn, fight spot and gully/shortcut is reachable from spawn without dead ends.
- Build it in two stops as originally requested: **first one district** (prove
  the tile/grid/loader pipeline, playable slice, validation), then **remaining
  districts** (temple square, bazaar, hillside lanes, ramps, etc.). Make the new
  map the default Vs AI map once complete; keep Market Chowk and street/bazaar
  intact. Update level-select previews/availability when it lands.

### Milestone 5 — AI paths (+ polish)

Owner request, verbatim requirements:

> AI paths: a waypoint graph across the whole map, invisible to the player,
> covering main roads, gullies and shortcuts. AI uses A* to reach restock shops,
> delivery points and opponents, smooths its steering along the path, avoids
> obstacles and resets if stuck. Easy, normal and hard differ in speed, shortcut
> use and aggression. Add a debug key that shows the graph in development only,
> and validate that all points are connected.

Implementation notes:

- Replace/upgrade the current direction-aware Dijkstra in `src/modes/vsAi/ai.ts`
  with real **A\*** over a data-defined waypoint graph for the **new map** (and
  apply the same approach to Market Chowk if kept playable, which should also fix
  its tight-corner/stuck issues). Nodes/edges live in map data and are validated
  at load/build time (connectivity across every shop, delivery point, spawn,
  fight spot and shortcut; no orphan nodes; no node/edge buried in a collider).
- Steer smoothly along the path (lookahead/tangent sampling, corner speed plan,
  no robotic bang-bang), avoid obstacles (props/stalls/other rider), and recover
  from stuck (reverse/three-point or reset to nearest valid node without losing
  cargo unless rules say otherwise). AI can target restock shops, delivery
  points and the opponent; difficulty tiers differ in **speed, shortcut use and
  aggression** (`CONFIG.vsAi.ai`).
- Add a **dev-only debug key** (e.g. `G`) that draws the graph overlay in the
  scene/overlay; ensure it is tree-shaken/guarded out of production. Also expose
  a dev hook if useful. Validate all points are connected (automated check).
- Also finish the pending polish/verification list: full held-key driving/ramps/
  action cooldown/restock-delivery-scoring checks, result/restart/pause/disposal,
  multi-angle visual inspection, mobile/touch portrait, quality auto-downshift,
  perf measurement and `CREDITS.md`/`PROGRESS.md`/README updates. Reset all state
  in `reset()`; dispose everything on leaving maps. Stop for owner testing.

---

## 4. Quick verification checklist

```bash
npm install
npm run build          # tsc --noEmit + vite build, must pass
npx tsc --noEmit
npm run dev            # open in desktop browser (and mobile emulation/device)
node docs/handoff/drive-scenarios.mjs drift   # prototype tuning harness
```

Browser checks: wait for `"Steaming the momos…"` to disappear; console has zero
errors/failed asset requests; menu/Story lock intact; drive, steer, brake/reverse,
handbrake, boost, ramps, wall hit + recovery, reset `R`, camera `C`, pause/Esc/resume;
Vs AI flow through the new pre-match screens; language switch without reload and
fallback; reload persistence; touch controls & portrait overlay; graph debug key
(dev only); level select locks/previews; no leaked timers/listeners/scenes after
returning to menu (disposal); check draw calls/triangles with `__momoPerf()`.

When reporting a milestone, include: files changed, key decisions/tuning, exact
commands run, what you inspected visually/in-browser, what remains unverified,
and then wait for the owner's testing before starting the next milestone.
