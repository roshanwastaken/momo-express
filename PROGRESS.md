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
- `scripts/ui.gd` (`GameUI`): hosts the "momo shop order counter" menu, HUD,
  pause, result and settings screens (see the UI section below).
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
  A full-window playtest with the final UI is still to come.

### Momo shop "order counter" UI — complete (`288adf3`, `1c3e820`, `de40519`)

- Hand-drawn art pipeline: `tools/gen_ui_art.py` uses an alpha-compositing draw wrapper
  so plaster, paper, tape, wood and tin are opaque; regenerated all 34 PNGs in
  `assets/ui/`, including the new `paper_button` and `paper_receipt` slips.
- `scripts/ui_style.gd` (`CounterStyle`): icon-black / paper-cream / one red / one blue
  palette, Kalam Bold display + Mukta body fonts, cached texture/size helpers,
  `fit_size`/`wrap_lines`/left + centred text drawing, `wobble_line`, `key_code`,
  `draw_stamp_frame`, bars and bars-of-paper helpers.
- `scripts/counter_menu.gd` (`CounterMenu`): painted tin signboard + plaster wall,
  taped order slip with difficulty stamps, taped "Khelo" slip, steamer stack and momo
  plate. Mouse/touch hover/press, Left/Right difficulty cycle, `S` opens settings.
- `scripts/counter_hud.gd` (`CounterHud`): corner paper HUD (you/rival score stamps +
  steamers, kitchen clock, delivery order slip with compass arrow, prompt, restock
  chip, controls cooldown slip, toast, banner) and the clickable "Ruko" pause tag.
  Fixed rival stamp/compass transforms and toast/banner spacing.
- `scripts/counter_pause.gd` (`CounterPause`): taped shop notice with Resume,
  Restart, Main menu and Settings; mouse/touch + arrows/Tab/Enter/Space/Esc.
- `scripts/counter_result.gd` (`CounterResult`): torn receipt with outcome kicker,
  title, red/blue score stamps, two-column stats table and Phir khelo / Main menu
  buttons; fixes the "Bache steamers" label spacing.
- `scripts/counter_settings.gd` (`CounterSettings`): modal slip with sound On/Off and
  difficulty Aasan/Normal/Mushkil; works from menu and pause; returns to the previous
  screen on Esc/Ho gaya. Keyboard rows/values supported.
- `scripts/ui.gd` (`GameUI`): preserved all original signals/methods, added
  `sound_toggled(enabled)`, `settings_closed`, `show_settings(meta)`, `hide_settings()`,
  `is_settings_open()`, `set_difficulty()`, `set_settings()`, `get_settings()`.
  Settings overlay blocks input to the screen underneath.
- `scripts/sfx.gd`: added `enabled` / `set_enabled()` / `is_enabled()` master switch;
  `play`, engine activation and engine pitch update respect it.
- `scripts/game.gd`: `sound_enabled` export, settings wiring (`sound_toggled`,
  difficulty via UI) and block of world input while settings is open. Hinglish strings
  all come from `data/hinglish.json` (`ui` keys only, no new keys needed).
- Verified: rendered and inspected menu, HUD (normal/both/low), pause, settings (from
  menu + paused match) and result (win/lose/draw) frames; `tests/test_ui_controls.gd`
  passes 64/64 checks (mouse, touch tap via emulation, keyboard, focus, signals, Esc
  safety, sound/difficulty wiring, pause/result transitions); `test_smoke_match.gd`
  passes; `test_match_rules.gd` 59/59 PASS; `test_full_match.gd` failures=0.
  Real hand playtest of the full window is still pending.

### Player experience pass — hit feel, tutorial, comeback/VIP, fair AI
- Hit feedback (`scripts/feel_fx.gd`, `scripts/game.gd`, `scripts/counter_hud.gd`):
  weighted hit-stop and camera shake (`FeelConfig.HIT_*`), stronger/different wobble on
  big vs small hits, pooled world-space dust puffs and flying momo meshes on hits and
  crashes, plus HUD floating text (`-N momo` beside the victim's slip, `+points` beside
  the attacker / player delivery).
- Tip warning (`scripts/vehicle_visual.gd`, `scripts/scooter.gd`, `scripts/sfx.gd`):
  before hit/crash steamer loss the top steamer stays visible for `TIP_WARN_SECONDS`
  while the carrier leans, a shell pulses and a procedural `creak` plays; the HUD shows
  a pulsing red edge frame and a "Stack hil raha hai!" tag for the player's own stack.
- First-delivery tutorial: five 6 s steps (drive, restock, deliver, kick, throw) with
  early advance after `TUTORIAL_MIN_STEP_SECONDS` when the action is done, `X` / HUD
  `X · chhodo` slip to skip, seen flag persisted in `user://momo_prefs.cfg`. Settings
  gained a "Tutorial dobara" row that starts a fresh match with the tutorial forced.
- Comeback & VIP (`scripts/game.gd`, `scripts/sfx.gd`): the trailing rider's next
  delivery earns +2 bonus (re-arms after catching up and trailing again); the final
  30 s turns the beacon gold, plays a `vip` chime, shows a banner and pays +5 on
  delivery. HUD shows a "Comeback +N" line and "VIP order · +N" order slip.
- Fair AI (`scripts/ai_driver.gd`): difficulty-scaled steering wobble, throttle
  lift-off and occasional whiffed kick; stuck rescue teleports only when both ends are
  off the player's screen and not too close, otherwise the AI keeps reversing and
  retries with a growing delay.
- Settings & receipt: 5-row settings overlay (sound, screen shake, difficulty, replay
  tutorial, Ho gaya) using new `assets/ui/paper_settings.png`; camera shake switch wired
  through `FollowCamera.set_shake_enabled()`. Result receipt lists 6 stat rows including
  "Gire momos" (steamers_lost). 35 UI PNGs total.
- Verified: `test_match_rules.gd` 112/112 PASS, `test_ui_controls.gd` 86/86 PASS,
  `test_full_match.gd` 3 full matches failures=0, `test_smoke_match.gd` passes. Rendered
  frames inspected for tutorial (+ skip slip), tip-warning edge frame, comeback/VIP
  HUD, floating hit text, 5-row settings and 6-row receipt.

### 2026-12-31 pass — drift, camera, nitro, animation and adaptive AI (in progress)

Branch `main` at `f7d0697` (synced with `origin/main`; `master` is the untouched
Three.js prototype). Tasks 1–3 are complete and pushed; Tasks 2 and 3 await the
user's hand-test. Unfinished before this pass: the camera/gameplay-feel work
(camera framing/avoidance polish, optional first-person POV decision, extra motion
and FX), hand playtest of the full window, and the deferred map-landmark and
load-shedding items.

Today's tasks, done one at a time with a stop for a hand test after each (commit after
the user confirms):
1. **Drift (done):** hold `Space` while turning to drift with a controllable slide,
   smooth exit, tyre smoke, skid marks, sound and a small mini-boost for long drifts.
   The existing handbrake handles both: straight or slow `Space` still brakes hard,
   `Space` + steer above 3.5 m/s slides, and a charged drift (0.8 s+) grants a 0.9 s
   mini-boost on release. Tunables in `scripts/feel_config.gd`; smoke/skid pool in
   `scripts/feel_fx.gd`; CC0 skid loop and boost sound in `assets/audio/` credited
   in `CREDITS.md`; 17 new drift checks in `tests/test_match_rules.gd` (129 total).
   Verified: all four headless tests pass and a rendered drift frame shows twin skid
   marks and tyre smoke.
2. **Camera (done, awaiting hand-test):** smooth pull-in when a building blocks the
   view, fade blocking buildings and never let the camera sit inside walls. Checked
   narrow gullies and corners. `FollowCamera` sweeps a `SphereShape3D` (0.35 m) from the
   look pivot to the smoothed boom end against occlusion layer 2, hard-clamping pull-in
   and easing pull-out; buildings/landmarks/ramp stay solid on layer 1 and add layer 2 +
   group `camera_occluder`, outer boundary walls add layer 2 only. Blockers and
   near-camera walls ghost via duplicated alpha-blended `StandardMaterial3D` surface
   overrides + faded `Label3D` signs, restoring when clear. Tunables exported on
   `FollowCamera` (Collision / Occlusion Fade). Tests: `tests/test_match_rules.gd`
   151/151 PASS (22 new camera checks), `test_ui_controls.gd` 86/86 PASS,
   `test_full_match.gd` failures=0, smoke passes; windowed frames verified in the gully
   (fade on/off), gap corners, diagonal and flyover. Commit `d0b2549`.
3. **Nitro (done, pushed `f7d0697`, awaiting hand-test):** 14 gas-canister pickups
   around the map (`MapData.CANISTER_SPOTS`, not boost pads): 10 risky spots in the
   gullies, the brick shortcut and the flyover ramp, 4 on main roads. New
   `scripts/canister_field.gd` (`CanisterField`) draws procedural red/cream/yellow
   canisters with a pulsing ground ring and faint beam; pure proximity pickup refills
   the meter by +45 (max 100), hides the canister and respawns it after 18 s;
   `reset_all()` on match start/menu/restart. `Scooter` gains `boost_meter`,
   `boost_active`, `boost_input`, `touch_boost`, signal `boosted`, `add_boost()`,
   `clear_boost()`, `set_touch_boost()`, `is_boosting()`, `boost_ratio()`; holding
   `Shift` spends 32/s for +4.2 top speed, +40% acceleration and a +1.6 impulse while
   moving and not handbraking. The Task 1 drift mini-boost stays separate
   (`drift_boost_timer`) and stacks with nitro. Inputs: `boost` action (`Shift`,
   gamepad RB + RT) plus gamepad bindings for all 12 gameplay actions, every event
   `"device": -1`; touch HUD round `Boost` button bottom-right
   (`boost_held_changed(held)` signal on `GameUI`, `clear_touch_boost()`). HUD:
   `Naksha` minimap slip (`assets/ui/paper_hud_map.png`, generated by
   `tools/gen_ui_art.py`) with roads, risky dashed shortcuts, delivery marker,
   canister dots (risky red ringed / main amber, hollow while respawning) and
   blue/red rider arrows; boost chip with refill ticks; canister pickups toast and
   float `+N boost`; boost activation toasts `memes.boost` (7 s cooldown). Hinglish
   strings in `data/hinglish.json` (`hud.boost`, `hud.map`, `hud.floatBoost`,
   `memes.canister`, `memes.boost`). AI: `AiDriver` picks only on-the-way canisters
   within `canister_detour_extra` (9 m) and `canister_detour_radius`, seeks while
   meter <= `canister_seek_meter`, boosts on straights (`boost_start_meter` /
   `boost_stop_meter`, corner guard); `EXTRA_EDGES` splits the gully and ramp
   shortcuts at mid-block nodes `n:3,5` / `n:1,1` and sharp-turn waypoint reach is
   tightened so hard AI stops wedging in the gully shortcut. Tests:
   `tests/test_match_rules.gd` 216/216 PASS (65 new checks: bindings/device -1,
   layout/no walls, pickup/proximity/y-tolerance/full meter/cap, respawn/reset, HUD
   state keys, Shift boost drain/speed/count/toast, empty meter, dry-out, drift+nitro
   stacking and cap, pause/menu/restart clearing, AI detour budget + live canister
   pickup and boost); `tests/test_ui_controls.gd` 108/108 PASS (22 new: minimap
   snapshot/respawn, boost chip, touch boost hold/release/drag-off/tap/pause safety);
   `test_full_match.gd` easy/normal/hard failures=0 across repeated runs; smoke
   passes; windowed frames verified canisters, `Naksha` minimap, boost chip/button
   and boost toast.
4. **Animations (next, not started):** rider leans and counter-steers in drifts,
   foot out, boost crouch, canister grab, exhaust flame, FOV kick.
5. **Adaptive AI (no neural training):** after each match save locally the player's
   routes/shortcuts, kick and boost timing, delivery times and result; bots use this to
   pick better routes and timing while staying within easy/normal/hard limits and still
   making small mistakes. Add a reset option. Test and document how to inspect what it
   learned.

Rules for this pass: keep screen shake subtle, put new tunables in one config, keep
driving tuning/controls unchanged unless the task asks, and run the existing tests.

## Next — camera angles, gameplay feel and visual effects

User direction (2026-12-30): after the UI, focus on camera angles, the gameplay
experience and visual effects such as speed feedback, because the current ride feels
boring. First-person POV was raised as a question — recommendation is to keep the
chase camera default (the steamer stack is the core visual/mechanic) and consider an
optional handlebar/cockpit POV plus stronger speed/lens/turn/impact camera feedback.

Future items explicitly deferred until after this pass: full map / route arrow trail
and rerouting (the HUD `Naksha` minimap now covers the canister/rider overview), Map
landmarks/district names, Load shedding.

## Verification notes

- Headless script tests live in `tests/` (run from project root, e.g.
  `godot --headless --path . --fixed-fps 60 --script tests/test_match_rules.gd`).
  UI input tests set the root window size to 1152x648 inside the script; the menu,
  settings, pause and result screens are also checked with rendered movie frames.
- Because of a Godot editor/MCP input quirk all input actions use `"device": -1` in
  `project.godot`.
