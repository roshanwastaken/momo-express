# HANDOFF — Momo Express (Godot 4.8 rebuild)

_Last updated: 2026-12-30._

## Current state

The hand-drawn "momo shop order counter" UI and the player-experience pass are
**complete on `main`** (UI commits `288adf3`, `1c3e820`, `de40519`; player-experience
pass added after `545d1a0`). It covers:

- **Menu** (`scripts/counter_menu.gd`): tin signboard, plaster wall, taped order slip
  with difficulty stamps, `Khelo` slip, Settings slip, steamer stack + momo plate.
- **HUD** (`scripts/counter_hud.gd`): corner paper slips (you/rival score stamps +
  steamers), kitchen clock, delivery slip with compass arrow, prompt, restock chip,
  controls/cooldown slip, toast, banner, clickable `Ruko` pause tag.
- **Pause** (`scripts/counter_pause.gd`): taped shop notice with Resume, Restart,
  Main menu, Settings.
- **Result** (`scripts/counter_result.gd`): torn receipt with outcome title, red/blue
  score stamps, two-column stats table, Phir khelo / Main menu.
- **Settings** (`scripts/counter_settings.gd`): 5-row modal slip for sound On/Off,
  screen shake On/Off, rival difficulty (Aasan/Normal/Mushkil), replay tutorial and
  "Ho gaya", opened from the menu or pause screen. Uses `paper_settings.png`.
- All screens are custom drawn with `assets/ui/*.png` + `CounterStyle`
  (`scripts/ui_style.gd`): ink black, paper cream, one red, one blue, Kalam Bold
  display + Mukta body, no default Godot theme controls. Every string comes from
  `data/hinglish.json` (`ui` / `memes`); `neplish.json` and `Lang` stay unused.

Player-experience pass (six parts), tunables in `scripts/feel_config.gd`:
- Hit feedback: `scripts/feel_fx.gd` pools dust puffs and flying momo meshes;
  `Game._apply_hit()` adds weighted hit-stop/shake, wobble, FX and HUD floating text
  (`hud.floatLost`, `+score`). Crash feedback shares the FX and wobble.
- Tip warning: `Scooter.tip_warning()` / `VehicleVisual` lean + shell pulse + creak
  sound before steamers drop; the top steamer stays visible for `TIP_WARN_SECONDS`.
  Player sees `hud.tipWarning` edge frame and tag; HUD state exposes `tip_warning`.
- First-delivery tutorial: five steps (drive, restock, deliver, kick, throw), `X` or
  HUD skip slip (`tutorial.skip`), seen flag in `user://momo_prefs.cfg`
  (`[tutorial] seen=true`). Replay from Settings forces a fresh tutorial match.
- Comeback bonus (+2 on the trailing rider's next delivery) and final-30 s golden VIP
  order (+5, gold beacon, banner, `vip` chime, HUD order slip line).
- Fair AI: difficulty-scaled mistakes and a visibility-guarded stuck teleport.
- Result receipt: 6 rows incl. `result.momosDropped` ("Gire momos").

Verified after the UI + player-experience work:
- `tests/test_smoke_match.gd` passes.
- `tests/test_match_rules.gd`: 112/112 PASS.
- `tests/test_full_match.gd`: 3 full 120 s matches, failures=0.
- `tests/test_ui_controls.gd`: 86/86 PASS (mouse clicks, touch tap via mouse
  emulation, keyboard focus/activation, Esc/Enter safety, signals, sound/shake/
  difficulty/tutorial wiring, tutorial replay + HUD skip, pause/result transitions).
- Rendered movie frames inspected for menu, HUD (normal / toast+banner / low steamers /
  comeback+VIP / floating hit text / tip-warning edge frame), tutorial (+ skip slip),
  pause, settings (5 rows), result win/lose/draw (6 rows).
- Not yet done: real hand playtest of the full window.

## Repo / rules

- Project: Godot 4.8, GDScript, Compatibility renderer, `1152x648` base viewport
  (stretch `canvas_items`, aspect `expand`), Jolt physics. Godot binary here:
  `~/.local/bin/godot`.
- Git `origin`: `https://github.com/roshanwastaken/momo-express.git`.
  - `main` — active Godot 4.8 project. Work here only.
  - `master` — old Three.js web prototype, untouched; never push Godot commits there.
  - Never touch `D:\momo`, `private/`, or the old dirty `/home/rk/momo` clone.
- Every UI string must come from `data/hinglish.json` (`ui` + `memes`). Hinglish only.
- Input actions in `project.godot` must keep `"device": -1` (Godot editor/MCP quirk).
- Tuning values stay exported on `Game` / `Scooter` / `AiDriver` / `MapData`.
- Commit style: Conventional Commits, imperative, under 72 chars, no emojis. Run
  `tests` before committing. Push to `origin main` only when appropriate/explicitly OK.
- `main.tscn`: `Main` (Game) → `World`, `Player`, `Rival`, `Camera`, `Sfx`, `AI`,
  `Beacon`, `Projectiles`, `UI`.

## UI contracts (keep stable)

`scripts/ui.gd` (`GameUI extends CanvasLayer`):
- Signals: `play_pressed`, `difficulty_selected(difficulty)`, `resume_pressed`,
  `restart_pressed`, `menu_pressed`, `play_again_pressed`, `pause_pressed`,
  `sound_toggled(enabled)`, `shake_toggled(enabled)`, `tutorial_requested`,
  `tutorial_skip_pressed`, `settings_closed`.
- Methods: `show_menu(meta)`, `show_hud()`, `show_pause()`, `show_result(result)`,
  `show_settings(meta)`, `hide_settings()`, `is_settings_open()`, `update_hud(state)`,
  `show_toast(text)`, `show_banner(text)`, `spawn_float_text(text, anchor, color)`,
  `set_difficulty(diff)`, `set_settings(sound_enabled, difficulty, shake_enabled=true)`,
  `set_shake_enabled(enabled)`, `get_settings()`.
- `_screen` is one of `menu`, `hud`, `pause`, `result`; settings is an overlay on top
  and clears `input_enabled` on the screen underneath.

`scripts/sfx.gd`: `enabled`, `set_enabled(value)`, `is_enabled()` master switch.
`scripts/game.gd`: `sound_enabled` / `shake_enabled` exports + `_on_ui_sound_toggled` /
`_on_ui_shake_toggled`, difficulty via `_on_ui_difficulty_selected`, tutorial replay
`start_match(null, true)`, tutorial skip on `X`, HUD state keys `tip_warning`,
`tutorial_active`, `tutorial_step`, `tutorial_skip`, `vip_active`, `vip_bonus`,
`comeback_player`, `comeback_rival`, `comeback_text`; `_unhandled_input` ignores
gameplay keys while settings is open.
`scripts/ui_style.gd`: palette, fonts, cached textures, `fit_size`, `wrap_lines`,
`draw_text_left`, `draw_text_centered`, `wobble_line`, `draw_stamp_frame`, `key_code`,
`draw_bar`.
`tools/gen_ui_art.py`: regenerates all 35 `assets/ui/*.png` (Python 3 + Pillow). After
regenerating run `godot --headless --path . --import`. Do not reintroduce raw
`ImageDraw` alpha-replace: use the `AlphaDraw` wrapper.

## Test / render commands

```bash
godot --headless --path . --fixed-fps 60 --script tests/test_smoke_match.gd
godot --headless --path . --fixed-fps 60 --script tests/test_match_rules.gd
godot --headless --path . --fixed-fps 60 --script tests/test_full_match.gd
godot --headless --path . --fixed-fps 60 --script tests/test_ui_controls.gd
```

- A harmless "ObjectDB instances were leaked at exit" warning may appear; judge results
  from PASS/FAIL lines.
- `tests/test_ui_controls.gd` sets `root.size = Vector2i(1152, 648)` first because the
  headless window defaults to 64x64.
- UI render check (movie mode; last numbered frame is the final image):
  `godot --path . --write-movie /tmp/momo_render/<name>.png --resolution 1152x648 --fixed-fps 30 --audio-driver Dummy --quit-after N`
  or with a capture driver script (`--script ...`). With `--script` + `--write-movie`
  the 2D UI renders fine but the 3D background may appear dark; verify world lighting
  with a normal run.
- Keep `/tmp` usage small (tmpfs); delete old frames/wav files.

## Next task — camera angles, gameplay feel and visual effects

User direction (2026-12-30): after UI, work on **camera angles, gameplay experience
and visual effects such as speed feedback** — "currently it's boring". The user asked
whether to add **first-person POV**.

Recommended direction to confirm with the user before large changes:
- Keep the third-person chase camera as the default because the 5-tier steamer stack is
  the core visual/gameplay readout and first-person hides it.
- Add an optional **cockpit/handlebar POV** camera mode (cycle with `C` or similar)
  rather than replacing chase — visible handlebar/speedometer/mirror, steamers/stack
  peeking at the edge, wobbly head bob, reduced FOV.
- Make the default chase camera feel faster and livelier: stronger speed-based FOV
  kick, lower/wider chase framing, turn lean/roll + look-ahead into corners, throttle
  squat/brake dive, ramp/air tilt, drift/handbrake swing, speed streaks/wind lines,
  near-miss/close-call feedback, stronger hit/kick/horn camera punches, engine/vibration
  feel, richer exhaust/steam particles, maybe sun flare / dust.
- Keep gameplay tuning and existing controls/meanings intact unless the user asks.
- Files to inspect first: `scripts/follow_camera.gd`, `scripts/scooter.gd`,
  `scripts/vehicle_visual.gd`, `scripts/game.gd` (camera hookup / `_process`),
  `scripts/world_builder.gd` (`Environment` post settings), `scripts/map_data.gd`.

Deferred (explicitly after this pass): **Navigation** (route arrow trail to delivery,
minimap, full map on `M`, distance, reroute), **Map** (landmarks, district names, no
dead ends) and **Load shedding** (district power loss, warning, headlight, candles,
readability) — build one at a time, test, commit, wait for OK after each.

## Notes

- Deferred/unused files kept on disk (do not delete): `scripts/lang.gd`,
  `data/neplish.json`, `scripts/palette.gd` (still used by 3D builders), Baloo fonts.
- `gitignore` excludes `.godot/`, `private/`, `*.local`, logs. If Godot creates stray
  `docs/*.import` files, remove them before committing.
- `CREDITS.md` lists all third-party assets (CC0 models, OFL fonts); new external assets
  need a source + licence entry. Generated `assets/ui` art is made by
  `tools/gen_ui_art.py`.
