# Momo Express

**A golden-hour Kathmandu scooter delivery brawl, rebuilt in Godot 4.8.**

![Momo Express - scooter rider outside Momo Mahal at golden hour](docs/screenshot.png)

Momo Express is a warm, toon-shaded 3D game about a family momo shop, a trusty scooter and a tower of five momo steamers. In a timed 1v1 match you race a rival rider around the Momo Chowk neighbourhood: pick up steamers at Momo Mahal, hand them over at the current delivery spot, and kick or throw momos to knock the rival's stack down.

This is the **Godot 4.8 rebuild** (GDScript, Jolt physics, Compatibility renderer), targeting 60 FPS on an 8 GB desktop PC. The earlier Three.js browser prototype is kept on the `master` branch; `main` is the active project.

## Gameplay

- **Ride** a physics-driven scooter through a 136 m x 104 m street grid with main roads, gullies, ramps and shortcuts.
- **Carry up to 5 momo steamers.** They are visible on the back of your scooter and fall off when you crash hard, get kicked, or get hit by a thrown steamer.
- **Deliver:** slow down inside the highlighted delivery ring to hand over your steamers (3 points per steamer). The target rotates between four landmarks, and moves after a handover or every 30 seconds.
- **Restock:** pull into the Momo Mahal forecourt and stop to reload your steamers.
- **Nitro boost:** ride through gas canisters to fill the boost meter (45 per canister, max 100), then hold `Shift` to spend it for extra speed. Canisters respawn after 18 s and show on the HUD `Naksha` minimap; risky lanes (gullies, the brick shortcut and the flyover ramp) carry more canisters than the main roads. A long drift's mini-boost is separate and stacks with nitro.
- **Brawl:** kick left or right, throw a whole steamer in an arc, or honk the horn. Kicks make the rival drop steamers; a thrown steamer knocks steamers loose if it hits. Losing steamers shows a short tip warning (leaning stack, creak, red screen edge) before the stack drops.
- **Comeback & VIP order:** a rider who falls behind earns +2 bonus points on their next delivery. In the final 30 seconds the delivery beacon turns gold as a VIP order worth +5 bonus points.
- **Play Vs AI** on Aasan (easy), Normal or Mushkil (hard) difficulty. The AI makes occasional fair-play mistakes and only rescues itself from a stuck spot when off camera. You win by having the higher score when the clock hits zero.
- **First-delivery tutorial:** your first match walks through drive, restock, deliver, kick and throw in about 30 seconds. Skip with `X` or replay it from Settings.
- **Hinglish UI and meme lines** drawn from one data file, `data/hinglish.json`.

Current rules use a 120-second match clock, 5 steamers and 3 points per delivery. All of these are exported tunables on the `Main` node in `main.tscn`.

## Current status

Playable work-in-progress vertical slice:

- **Done:** golden-hour map "Momo Chowk" (modular landmarks, temple, stupas, bazaar, Momo Mahal, ramps, street dressing); procedural scooter, rider and steamer stack; follow camera with wall avoidance, impact shake, collision pull-in and building fade; procedural sound effects; full Vs-AI match loop with waypoint AI, combat, restock/delivery rotation, scoring, timer, pause and results; hand-drawn "momo shop order counter" UI for the menu, HUD, pause, result receipt and settings (sound, screen shake, rival difficulty, replay tutorial); player-feel pass with hit feedback (wobble, dust, flying momos, hit-stop, floating text), tip warnings, first-delivery tutorial, comeback/VIP bonuses, fair AI mistakes and guarded stuck rescue, and a 6-row receipt with dropped momos; drift with tyre smoke, skid marks and a mini-boost; nitro canisters, boost meter, `Naksha` minimap, AI canister detours/boost, and gamepad + touch boost controls.
- **In progress:** camera angles, gameplay feel and visual effects pass (speed/lens feedback, stronger sense of motion). First-person POV is under consideration as an optional camera mode, not a replacement for the chase camera.
- **Planned:** animation/FX polish for drift and boost (rider lean/counter-steer, boost crouch, canister grab, exhaust flame, FOV kick), adaptive AI from saved match data, more touch controls/remapping, map landmarks, load-shedding district event, full-hand playtest and tuning, multiplayer, web and mobile builds, custom characters and story mode.

## Controls

| Action | Key |
| --- | --- |
| Accelerate | `W` / `Up` |
| Brake / reverse | `S` / `Down` |
| Steer | `A` `D` / `Left` `Right` |
| Handbrake / drift | Hold `Space` + steer at speed to drift (long drifts give a mini-boost on exit); `Space` alone brakes |
| Nitro boost | Hold `Shift` while moving (spends the boost meter filled by canisters) |
| Reset scooter | `R` |
| Kick left | `Q` |
| Kick right | `E` |
| Throw momo | `F` |
| Horn | `H` |
| Pause / resume | `Esc` |
| Skip tutorial | `X` (or the `X · chhodo` slip in the HUD) |
| Menu | Mouse click (or the `Ruko` tag in the HUD) |

Gamepad: left stick steers and drives with `A`/`B` for accelerate/brake, `LB` handbrake/drift, `RB` or `RT` nitro boost, `X`/`Y` kick, right-stick click throws a momo, left-stick click honks, `Start` pauses and `Back` resets. On touch screens the HUD's round `Boost` button (bottom-right) holds nitro while pressed.

## Run it

Requires [Godot 4.8](https://godotengine.org/) (standard build, not .NET). No Node.js, npm or Python is needed just to play.

1. Clone the repository (the default branch is `main`) and open the folder in Godot 4.8, or run it from the command line:

   ```bash
   godot --path .
   ```

2. Press **F5** if you opened it in the editor. The main scene is `main.tscn`.
3. Click **Khelo** on the counter to start a match, pick a difficulty stamp first if you like.

The project uses the Compatibility renderer and is tuned on Windows; Linux and macOS should work with Godot 4.8 as well. The optional editor addon in `addons/godot_mcp/` is only for AI-assisted editing and can be disabled in **Project Settings → Plugins**.

### Screenshots and dev scenes

- `docs/map.png` shows an overview of the Momo Chowk map.
- `scenes/dev_map_preview.tscn` and `scenes/dev_scooter_preview.tscn` are small preview scenes used for render checks.

![Momo Chowk map overview](docs/map.png)

## Tests

Headless scripted checks live in `tests/`. Run them from the project root with Godot 4.8 (replace `godot` with your Godot executable path):

```bash
godot --headless --path . --fixed-fps 60 --script tests/test_smoke_match.gd
godot --headless --path . --fixed-fps 60 --script tests/test_match_rules.gd
godot --headless --path . --fixed-fps 60 --script tests/test_full_match.gd
godot --headless --path . --fixed-fps 60 --script tests/test_ui_controls.gd
```

- `test_smoke_match.gd` boots `main.tscn`, starts a match and drives the player a short distance.
- `test_match_rules.gd` checks 216 gameplay rules: driving, drift/mini-boost, restock, delivery, kick/throw/horn, crash loss, pause/resume, finish, outcomes, difficulty presets, restart, hit feedback, tip warning, comeback/VIP bonuses, fair AI mistakes/guarded rescue, tutorial steps and prefs, camera collision/fade, nitro canisters/boost meter/minimap, input bindings (`device: -1`), drift+nitro stacking and AI canister pickups/boost.
- `test_full_match.gd` simulates three full 120-second matches (easy, normal, hard) and checks that the AI plays and each match produces one result.
- `test_ui_controls.gd` drives the menu, settings, pause, result and HUD screens with simulated mouse clicks, touch taps and keyboard input (108 checks: focus, signals, sound/shake/difficulty wiring, tutorial replay/skip, pause safety, minimap/boost HUD state and the touch boost button hold/release).
- Note: Godot may print a harmless "ObjectDB instances were leaked at exit" warning because the tests quit without freeing the scene tree.

## Tuning and data

Every gameplay number is an `@export` property, editable in the Inspector on the nodes in `main.tscn`:

- **Main** (`scripts/game.gd`): match length, steamer count, restock/delivery radii and intervals, kick/throw/horn tuning, scoring, spawn, difficulty.
- **Player / Rival** (`scripts/scooter.gd`): speed, acceleration, braking, steering, gravity, knockback, visual colours.
- **AI** (`scripts/ai_driver.gd`): easy/normal/hard speed, route and combat presets, plus nitro/canister tunables (boost thresholds, detour radius, extra-distance budget, seek meter, timeouts).
- **Feel / drift / nitro** (`scripts/feel_config.gd`): drift grip, steering, drag, mini-boost window and strength, smoke and skid-mark pools, sound levels; nitro boost meter drain/speed/impulse, canister refill/radius/respawn and canister colours.
- **Camera** (`scripts/follow_camera.gd`): distance, height, follow smoothing, wall avoidance, collision sweep margin, fade timing/alpha.

Other places to change things:

- `scripts/map_data.gd` — grid dimensions, delivery points, canister spots (`CANISTER_SPOTS`), spawns, match constants.
- `scripts/feel_config.gd` — hit feedback, tip warning, tutorial, comeback/VIP and fair-AI constants.
- `data/hinglish.json` — every UI string (`ui` dict) and meme line (`memes`), in one place.
- `scripts/ui_style.gd` / `scripts/counter_menu.gd` / `scripts/counter_hud.gd` / `scripts/counter_pause.gd` / `scripts/counter_result.gd` / `scripts/counter_settings.gd` — the hand-drawn order-counter UI screens, palette and helpers.
- `tools/gen_ui_art.py` — regenerates the hand-drawn UI PNGs in `assets/ui/` (needs Python 3 with Pillow).

## Project layout

| Path | What's there |
| --- | --- |
| `main.tscn` | Main scene: `Main` (Game) wiring `World`, `Player`, `Rival`, `Camera`, `Sfx`, `AI`, `Beacon`, `Projectiles`, `UI` |
| `scripts/game.gd` | Match state machine (menu / playing / paused / result), rules, combat, scoring, HUD payload |
| `scripts/scooter.gd`, `scripts/vehicle_visual.gd`, `scripts/follow_camera.gd` | Scooter controller, procedural scooter/rider/steamer visuals, chase camera |
| `scripts/map_data.gd`, `scripts/world_builder.gd`, `scripts/city_builder.gd`, `scripts/street_builder.gd`, `scripts/boundary_city.gd`, `scripts/dressing_builder.gd` | Map layout and builders for the Kathmandu neighbourhood, sky and distant Himalaya |
| `scripts/modules/`, `scenes/modules/` | Modular map pieces (house, temple, stupa, Momo Mahal, bazaar stall, chautara, ramp, gate, lamp, prayer flags, tree, prop, parked vehicle) |
| `scripts/mesh_builder.gd`, `scripts/palette.gd`, `scripts/toon_materials.gd`, `scripts/fonts.gd` | Hand-built mesh helpers, warm palette, toon materials, cached fonts |
| `scripts/waypoint_graph.gd`, `scripts/ai_driver.gd` | Road-graph routing with turn penalties, and the rival rider AI (deliver / restock / recover, combat, stuck rescue) |
| `scripts/momo_projectile.gd`, `scripts/sfx.gd` | Thrown steamer projectile and fully procedural sound kit |
| `scripts/ui.gd`, `scripts/counter_*.gd`, `scripts/ui_style.gd` | UI shell ("order counter" menu, HUD, pause, result receipt and settings) |
| `scripts/feel_config.gd`, `scripts/feel_fx.gd` | Player-feel tunables and pooled dust / flying-momo hit effects |
| `assets/ui/`, `tools/gen_ui_art.py` | Hand-drawn UI art and its generator |
| `assets/fonts/`, `assets/third_party/` | OFL fonts and credited CC0 3D assets |
| `data/` | Hinglish strings/memes (`hinglish.json`; old unused `neplish.json` kept for reference) |
| `tests/`, `docs/` | Headless checks and README screenshots |
| `addons/godot_mcp/` | Optional Godot editor MCP addon used during development |

## Art direction

- **World:** warm golden-hour sky, filmic tonemap and glow, toon shading with real inverted-hull ink outlines, low-poly buildings and a snow-capped Himalaya backdrop. Keep draw calls and materials batched/shared for the 60 FPS target.
- **UI:** a momo shop's order counter — hand-painted tin signboard, torn paper order slips, tape, rubber stamps, a kitchen clock timer, drawn steamer icons and a hand-drawn compass arrow for the delivery target. Ink black, paper cream, one red and one blue. Slightly uneven edges and rotations; no gradients, glows, pill shapes, card grids, emojis or default Godot theme.
- **Language:** Hinglish only (Latin letters, so the Latin subsets of Kalam and Mukta are enough). All text lives in `data/hinglish.json`.

## Credits and licence

- Code and original content are **MIT licensed** — see [`LICENSE`](LICENSE).
- Third-party models, fonts and tools are CC0 or SIL OFL and listed with sources and licence files in [`CREDITS.md`](CREDITS.md). Licence files for fonts and third-party packs are kept next to the assets.
- Project docs: [`AGENTS.md`](AGENTS.md) (working rules and constraints), [`PROGRESS.md`](PROGRESS.md) (what is built and verified), [`HANDOFF.md`](HANDOFF.md) (current state and next steps), [`CONTRIBUTING.md`](CONTRIBUTING.md), [`CREDITS.md`](CREDITS.md).
