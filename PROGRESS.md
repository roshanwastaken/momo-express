# Momo Express — Build Progress

Branch: `main` (default branch on GitHub). Target: full playable timed scooter delivery
brawl (120 s default, tunable) in Godot 4.8, GDScript, Compatibility renderer, 60 FPS on
an 8 GB PC.

Repo docs: `README.md` (overview, controls, setup, tests), `CONTRIBUTING.md`,
`HANDOFF.md` (current WIP takeover notes). The earlier Three.js prototype is kept on
`master`; the Godot project is `main`.

## Done

### Step 1–2 — Base project & drivable scooter (`43b6b6c`)
- Godot 4.8 project, input map (`accelerate`, `brake_reverse`, `steer_left/right`,
  `handbrake`, `reset_scooter`), Jolt physics, Compatibility renderer.
- `scenes/scooter.tscn` + `scripts/scooter.gd`: `CharacterBody3D` scooter with tuned
  `@export` driving feel, follow camera, grey test street. 22/22 automated checks passed.

### Priority 1 — Warm golden-hour toon look
- `scripts/world_builder.gd`: `ProceduralSkyMaterial` sunset gradient, warm sun with
  4-split shadows, filmic tonemap, glow, warm exponential fog, colour grading; low-poly
  snow-capped Himalaya ring + foothills behind the city.
- `scripts/toon_materials.gd`: cached toon materials (diffuse toon, rim light, glow,
  beams, unshaded). Outline geometry is real inverted-hull geometry from
  `scripts/mesh_builder.gd`, so outlines work in the Compatibility renderer.
- `scripts/palette.gd`: shared warm palette; `scripts/fonts.gd`: cached Baloo 2 + Mukta
  OFL fonts.
- Verified with rendered 1280×720 frames (`scenes/dev_map_preview.tscn`).

### Priority 2 — Kathmandu map "Momo Chowk"
- 3×3 city blocks on a 17 m × 13 m grid (see `scripts/map_data.gd`): 5 main roads
  (9 m wide), 4 gully roads (6 m wide), zebra crossings, lane dashes, manholes.
- Modular scenes in `scenes/modules/` (each a `PackedScene` wrapper around a builder in
  `scripts/modules/`): house, temple, stupa, momo_mahal, bazaar_stall, chautara, ramp,
  gate, street_lamp, prayer_flags, tree, prop, parked_vehicle.
- Landmark blocks: Temple Square (pagoda, 2 stupas, stalls, flag canopy), Momo Mahal
  (shop + restock forecourt), Thamel Bazaar (10 stalls + bunting), Momo Chowk (banyan
  chautara, benches), flyover ramp block, 5 m gully shortcut block, 10 regular shop-house
  blocks. Skyline ring of merged low-poly buildings + street trees outside the boundary.
- Street dressing: lamps, 5 parked Kenney vehicles, cones, dumpster, barrels, crates,
  planters, flower pots, signposts.
- `scripts/dev_map_preview.tscn` renders 15 camera presets for visual checks.
- Verified: headless build (0 errors, ~0.9 s), 15 rendered views inspected, physics ray
  tests confirm ramp profile (0 → 2.0 m → 0), every road centre lane, the gully shortcut
  and all pads (restock + 4 delivery pads) are free of blocking colliders.

### Priority 3 — Third-party assets
- Only CC0 / OFL assets copied from the earlier prototype bundle; see `CREDITS.md`.
  Every asset records author, licence and source link there.

### Priority 4 — Scooter, rider & steamer visuals
- `scripts/vehicle_visual.gd` (`VehicleVisual`): procedural toon scooter (rounded cowls,
  leg shield, fender, chrome handlebars, mirrors, glowing headlight, indicators, tail
  light, exhaust, licence plate, side pennant), seated rider (helmet with peak & stripe,
  sunglasses, jacket, scarf, gloves, sneakers) and a 5-tier momo steamer stack on a rear
  rack with bamboo bands, red straps, lid and animated steam puffs.
- `scripts/scooter.gd`: now spawns `VehicleVisual`; new `@export` look/rider settings
  (`is_player_controlled`, `start_steamers`, `body_color`, `accent_color`,
  `jacket_color`, `helmet_color`, `skin_color`); `steamer_count` property updates the
  stack; wheels spin, front fork steers, scooter leans into turns, rider bobs/leans,
  scarf flutters. Player and AI variants share the same scene.
- Verified: headless drive test (accelerate to ~9.6 m/s, steer turn, handbrake, reset,
  steamer count 5→2, non-player scooter driving from external inputs) and rendered
  close-ups (`scenes/dev_scooter_preview.tscn`: front, side, rear, stack, rival, chase).

### Priority 5 — Gameplay foundation & full match (first pass)
- `scripts/waypoint_graph.gd` (`WaypointGraph`): all 81 road-grid nodes + extra
  pad nodes (restock pad, temple, bazaar), direction-aware Dijkstra with turn
  penalties (port of the web game's AI route search). Pads may only start or end
  a route (never transit), so the kiosk forecourt does not pull passing routes.
- `scripts/sfx.gd` (`Sfx`): fully procedural sound kit (engine loop, horn, kick/
  throw whooshes, hit thump, delivery/restock arpeggios, UI blips) synthesized
  into `AudioStreamWAV`s — no audio files needed. Not yet listened to in-game.
- `scripts/scooter.gd`: gameplay plumbing — `speed_scale` (AI difficulty),
  knockback (`apply_knock` + `knock_velocity` decay), `teleport_to` (AI stuck
  rescue), `set_racing`, manual `simulate(dt)` stepping by the match, measured
  `ground_speed` (for AI stuck detection), wall-crash detection (`crashed`
  signal). Driving exports still Inspector-tunable.
- `scripts/vehicle_visual.gd`: `play_kick(side)` boot swing and `jolt()` stack
  shake on hits. `scripts/follow_camera.gd`: wall avoidance via raycasts, impact
  shake, menu orbit.
- `scripts/momo_projectile.gd` (`MomoProjectile`): thrown steamer with basket
  mesh, pulsing gold marker, ballistic arc and ground bounce.
- `scripts/ai_driver.gd` (`AiDriver`): waypoint driver ported from `ai.ts` —
  deliver / restock / recover states, latched restock apron point, corner-aware
  speed plan, slow approach & hold parking, difficulty presets (easy/normal/
  hard) exposed as `@export` tunables, combat timers, stuck detection, stuck
  rescue teleport. Fixed replan U-turn thrash by skipping a start waypoint the
  rider has already passed.
- `scripts/game.gd` (`Game`): full Vs-AI match — menu → playing → paused →
  result, manual fixed-step simulation for exact hit-stop/slow-mo, kick / throw
  / horn combat with invulnerability window, shared rotating delivery point +
  beacon (rotates on handover or every `delivery_rotate_seconds`), Momo Mahal
  restock apron, crash steamer loss, scoring, crash/HUD FX pool, toasts, match
  clock, test hooks. All match/combat/restock/delivery numbers are `@export`s.
  Text and meme lines come from `data/hinglish.json` only (Hinglish-only for now;
  `data/neplish.json` and `scripts/lang.gd` are kept but unused).
- `scripts/ui.gd` (`GameUI`): originally bare placeholder UI; now hosts the first pass
  of the new "momo shop order counter" menu + HUD (see WIP section below). Pause and
  result screens are still temporary default-Godot placeholders.
- `main.tscn` rewired: `Main` (Game) → `World`, `Player`, `Rival`, `Camera`,
  `Sfx`, `AI`, `Beacon`, `Projectiles`, `UI`.
- `map_data.gd`: default delivery auto-rotate raised from 14 s to 30 s because
  this map is much larger than the web prototype's ring (exported/tunable).
- Input actions in `project.godot` (all `"device": -1`): driving + `kick_left` (Q),
  `kick_right` (E), `throw_momo` (F), `horn` (H), `pause_game` (Esc). Spawns sit
  on the main road (`(-20, 0)` / `(-26, 2.4)`), facing west.
- Verified headless: 59/59 scripted rules checks (driving, restock, delivery,
  kick left/right + invulnerability, throw hit/miss/empty, horn, wall-crash loss,
  pause/resume, finish, win/lose/draw, difficulty presets, restart) and three
  full 120 s matches (easy/normal/hard) finishing with AI deliveries, kicks and
  throws. Main scene renders in Compatibility (movie mode, 4.7 ms GPU/frame).
  A full-window playtest with real input and the visual UI pass are still to come.

### WIP — Momo shop "order counter" UI (menu + HUD first pass) (`288adf3`)

- New `scripts/ui_style.gd` (`CounterStyle`), `scripts/counter_menu.gd` (`CounterMenu`)
  and `scripts/counter_hud.gd` (`CounterHud`); `scripts/ui.gd` rewritten to use them
  while keeping the old signal/method contract. Pause and result screens are still
  temporary default-Godot placeholders.
- Hand-drawn art in `assets/ui/` (32 PNGs generated by `tools/gen_ui_art.py`), Kalam
  display font added (OFL) alongside Mukta, Hinglish string added in
  `data/hinglish.json` (`hud.meters`), `game.gd` gained `time_left_exact`/`match_seconds`
  in HUD state and a `pause_pressed` hookup.
- Verified: all new scripts parse; `tests/test_smoke_match.gd` passes; 59/59 rules checks
  pass; menu renders in movie mode. NOT verified yet: HUD render, menu clicks, pause tag
  click, full-match retest after UI changes.
- KNOWN BUG: `tools/gen_ui_art.py` draws semi-transparent strokes with raw `ImageDraw`
  on RGBA, which replaces pixels instead of alpha-blending. `wall_plaster.png` is
  see-through (3D world shows through the menu), and paper/wood/tin art has translucent
  marks. Fix the generator, regenerate art, re-import, then screenshot and polish menu +
  HUD. Full details and layout coordinates are in `HANDOFF.md`.

## Next — finish the counter UI

- Fix the UI art generator alpha bug (see `HANDOFF.md`), regenerate and re-import art.
- Render and polish the menu + HUD screenshots; show the user and wait for OK.
- Then build the counter-styled pause, result and settings screens (using `paper_panel`
  and existing Hinglish keys), update docs and commit each approved step.

## Verification notes

- Headless script tests live in `tests/` (run from project root, e.g.
  `godot --headless --path . --fixed-fps 60 --script tests/test_match_rules.gd`).
- Because of a Godot editor/MCP input quirk all input actions use `"device": -1` in
  `project.godot`.
