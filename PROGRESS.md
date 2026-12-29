# Momo Express — Build Progress

Branch: `big-build` (never pushed). Target: full playable 3-minute scooter delivery brawl
in Godot 4.8, GDScript, Compatibility renderer, 60 FPS on an 8 GB PC.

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

## In progress (uncommitted WIP state)

### Priority 5 — Gameplay (foundation committed as WIP; not playable yet)

Foundation laid, verified headless where noted:

- `scripts/waypoint_graph.gd` (`WaypointGraph`): all 81 road-grid nodes + extra
  nodes (restock pad, temple, bazaar), direction-aware Dijkstra with turn
  penalties (port of the web game's AI route search). Verified headless: 84
  nodes, 92 edges; a 0.9 m sphere sweep over every edge found 5 blocked
  approach lines, so `MapData.EXTRA_EDGES` was pruned to collision-free links
  (temple from n:5,2; bazaar from n:7,6 / n:7,8; restock from n:4,4 / n:3,4).
  Sample routes print correctly (restock→temple 59.7 m, restock→bazaar 104.1 m).
- `scripts/lang.gd` (`Lang`): bilingual Neplish/Hinglish lookup from
  `data/*.json` with `{placeholder}` formatting and meme lines; a few missing
  HUD/menu keys were added to both JSON bundles.
- `scripts/sfx.gd` (`Sfx`): fully procedural sound kit (engine loop, horn, kick/
  throw whooshes, hit thump, delivery/restock arpeggios, UI blips) synthesized
  into `AudioStreamWAV`s — no audio files needed. Not yet listened to in-game.
- `scripts/scooter.gd`: gameplay plumbing added — `speed_scale` (AI difficulty),
  knockback (`apply_knock` + `knock_velocity` decay), `teleport_to` (AI stuck
  rescue), `set_racing` (freeze during menu/pause/result), wall-crash detection
  (`crashed` signal, natural steamer-loss hook), R-reset now guarded while
  frozen. Driving exports unchanged and still Inspector-tunable.
- `scripts/vehicle_visual.gd`: `play_kick(side)` swings a boot mesh out (kick
  animation) and `jolt()` shakes rider + steamer stack on hits.
- `scripts/follow_camera.gd`: rewritten — raycast wall avoidance (no clipping
  through buildings), impact shake with decay, and a slow menu-orbit mode.
- Spawn points in `map_data.gd` moved onto the main road (`(-20, 0)` / `(-26, 2.4)`,
  facing west) so both riders start on tarmac.
- New input actions in `project.godot`: `kick_left` (Q), `kick_right` (E),
  `throw_momo` (F), `horn` (H), `pause_game` (Esc) — all `"device": -1`.

Still to do for Priority 5: `ai_driver.gd` (port of the web AI states), thrown
momo projectiles, match rules in `game.gd` (score/timer/restock/delivery/hit-stop),
custom UI (menu/HUD/pause/result), rewritten `main.tscn` wiring it all together,
then headless match simulation + rendered screenshots.

## Verification notes

- Headless script tests live in `C:\Users\user\AppData\Local\Temp\opencode\` (not in repo).
- Because of a Godot editor/MCP input quirk all input actions use `"device": -1` in
  `project.godot`.
