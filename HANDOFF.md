# HANDOFF — Momo Express (Godot 4.8 rebuild)

_Last updated: 2026-12-31._

## Current state

Branch `main` is synced with `origin/main` at `d0b2549` (plus any later docs-only
commits). The hand-drawn "momo shop order counter" UI (`288adf3`, `1c3e820`, `de40519`),
the earlier player-experience pass (`69b6b55`), Task 1 Drift (`f833f56`) and Task 2
Camera (`d0b2549`) are **complete and pushed**; Task 2 awaits the user's hand-test.

- **Menu / HUD / Pause / Result / Settings**: all custom drawn with `assets/ui/*.png` +
  `CounterStyle` (`scripts/ui_style.gd`): ink black, paper cream, one red, one blue,
  Kalam Bold display + Mukta body, no default Godot theme controls. Every string comes
  from `data/hinglish.json` (`ui` / `memes`); `neplish.json` and `Lang` stay unused.
- **Player-experience pass** (tunables in `scripts/feel_config.gd`): hit feedback
  (`scripts/feel_fx.gd` dust + flying momo pools, `Game._apply_hit()` hit-stop/shake/
  wobble/HUD float text), tip warning before steamers drop, five-step first-delivery
  tutorial with skip + persisted prefs + replay, comeback +2 / final-30 s VIP +5,
  fair AI mistakes + guarded stuck teleport, 6-row result receipt. Details in
  `PROGRESS.md`.

### Current 5-task pass (2026-12-31, in progress)

Working rules for this pass:
- Do tasks **one at a time**. After each task: run the tests, commit
  (Conventional Commits, imperative subject <72 chars, no emojis), push `origin main`,
  then stop and let the user hand-test before starting the next one.
- The user tests each task on their PC. Only continue after they confirm.
- Keep normal driving tuning and existing controls unchanged unless the task asks.
- Put new tunables in `scripts/feel_config.gd`; keep screen shake subtle.
- User also asked for suitable sounds and FX for new features: prefer CC0 audio/Easy
  Godot Compatibility effects (`CPUParticles3D`, `MultiMesh`, `Tween`/`AnimationPlayer`,
  simple shaders). Keep loops as `.ogg` and short one-shots as `.wav` in
  `assets/audio/`, and record every source + licence in `CREDITS.md`. Only add assets
  with a clear CC0 licence (Kenney packs, Freesound CC0 with licence verified on the
  page, or self-made). All other sounds are synthesized in `scripts/sfx.gd`.

**Task 1 — Drift: DONE, pushed (`f833f56`).**
- Existing handbrake improved rather than duplicated: `Space` + steer at speed >=
  3.5 m/s drifts; straight or low-speed `Space` still brakes hard.
- `Scooter` (`scripts/scooter.gd`): yaw turns the body and travel direction lags via
  `drift_angle` (capped at `DRIFT_MAX_SLIP_DEG`), grip pulls it straight while sliding
  and snaps it back on exit. Exposes `drifting`, `drift_angle`, `drift_slip`,
  `drift_time`, `drift_boost_timer`, `drift_boost_charged`, `is_drifting()`,
  `is_drift_boosted()`, `drift_intensity()` and signal `drift_boosted`. Reset, pause
  (`set_racing(false)`) and wall crashes clear drift/boost state.
- 0.8 s+ drift charges a mini-boost on release: `DRIFT_BOOST_DURATION` 0.9 s, extra
  top speed +2.2, exit impulse +1.8. Separate from the nitro meter planned in Task 3.
- FX/audio: pooled `CPUParticles3D` tyre smoke + `MultiMesh` fading skid marks in
  `scripts/feel_fx.gd` (`update_drift`, `active_skid_count`, `stop_drift_emitters`);
  skid loop + boost one-shot in `scripts/sfx.gd` (`set_drift`, `is_drift_active`,
  `_load_external_streams`). `Game._update_drift_visual` drives both riders in
  `_process` while playing and stops them on pause/menu/finish.
- Audio files: `assets/audio/skid_loop.ogg` (RutgerMuller, Freesound 104026, CC0) and
  `assets/audio/drift_boost.wav` (CogFireStudios, Freesound 420998, CC0), both edited
  and credited in `CREDITS.md`. Their `.import` files are tracked.
- Tests: `tests/test_match_rules.gd` now 129/129 PASS (17 new drift checks);
  `test_ui_controls.gd` 86/86 PASS; `test_full_match.gd` three matches failures=0;
  `test_smoke_match.gd` passes. A rendered windowed drift frame showed twin skid marks
  and smoke.
- User hand-tested Task 1 and confirmed; Task 2 was started next.

**Task 2 — Camera collision / fade: DONE, pushed (`d0b2549`), awaiting hand-test.**
- `scripts/follow_camera.gd` now keeps the smoothed unobstructed camera in `_base_pos`
  and places the real camera on a boom from the look pivot (`target + look_height`).
  A `SphereShape3D` (`collision_margin`, default 0.35 m) is swept with `cast_motion`
  from the pivot to the boom end against camera-occluder layer 2; pull-in is fast and
  hard-clamped to the safe fraction (so the smoothed camera can never lag into a wall),
  pull-out eases back with `pull_out_smooth`. Shake offsets are re-clamped with the
  same sweep. New exported tunables live under Collision / Occlusion Fade on
  `FollowCamera` (`pull_in_smooth`, `pull_out_smooth`, `fade_blocking_buildings`,
  `fade_alpha`, `fade_to_ghost_speed`, `fade_to_solid_speed`, `fade_linger`).
- Buildings/landmarks (`HouseBuilder`, `TempleBuilder`, `StupaBuilder`,
  `MomoMahalBuilder`, `GateBuilder`, `ChautaraBuilder`, `BazaarStallBuilder`,
  `RampBuilder`) keep driving layer 1 and add layer 2 + group `camera_occluder`.
  `WorldColliders` (ground + outer boundary walls) adds layer 2 only, so the camera
  stays in front of the boundary without fading. Thin props/lamps/trees are ignored
  by the camera mask.
- Fade: pull-in blocker, line-of-sight rays (camera to pivot/head) and a near-camera
  overlap check while squeezed feed the fade set. Building meshes get per-surface
  duplicated `StandardMaterial3D` copies with `TRANSPARENCY_ALPHA` (shadows off while
  ghosted; `Label3D` signs fade too; colliders stay solid); the original surface
  overrides/shadows/labels are restored when alpha returns to 1, with a `fade_linger`
  hold to avoid flicker. All fades restore on `snap()`, `set_menu_view(true)` and
  `_exit_tree()`. `add_shake`, `set_shake_enabled`, `set_menu_view`, `snap()` and
  `set_menu_view(false)` kept working; additive helpers `get_occlusion_fraction()`,
  `get_active_fade_count()`, `get_fade_alpha(node)`, `is_node_faded(node)`.
- Tests: `tests/test_match_rules.gd` now 151/151 PASS (22 new camera checks: occluder
  registration/layers, gully pull-in, ghost material, 8-yaw overlap sweep at two tight
  spots, corner snap, boundary wall pull-in without fade, fade restore, menu orbit,
  shake offset); `test_ui_controls.gd` 86/86 PASS; `test_full_match.gd` three matches
  failures=0; `test_smoke_match.gd` passes. Rendered windowed frames verified in the
  gully (fade on vs off), gap corners, diagonal and flyover.
- User has been asked to hand-test Task 2 before Task 3 begins. Do not start Task 3
  until they say continue.

**Task 3 — Nitro canisters / boost meter: NEXT (not started).**
- Requirements: gas-canister pickups placed around the map (not boost pads) refill a
  boost meter; `Shift` spends it for boost. Canisters respawn. The task says they show
  on the minimap and risky gullies have more. AI riders can collect and use boost too.
  Add touch and gamepad inputs.
- Current state: no boost meter, canisters, or minimap exist yet. The only boost is
  Task 1's drift mini-boost in `scooter.gd`; decide how it coexists with the meter.
  HUD currently has only the delivery-slip compass arrow (navigation/minimap was
  deferred earlier) — confirm with the user whether Task 3 should add a small map /
  minimap in counter style or a simpler canister indicator, since the handoff says
  "show on the minimap".
- Inputs are in `project.godot` (`accelerate`, `brake_reverse`, `steer_left/right`,
  `handbrake`, `reset_scooter`, `kick_left/right`, `throw_momo`, `horn`, etc.) and all
  must keep `"device": -1` (editor/MCP quirk). Add keyboard/gamepad/touch bindings and
  UI touch controls in counter style without breaking `test_ui_controls.gd`. AI logic
  lives in `scripts/ai_driver.gd` (`_apply_inputs` sets `handbrake_input = _brake`);
  pickup/boost state should live on `Scooter` or a new small module owned by `Game`.
  Keep HUD state keys + `GameUI` signals in the UI contracts below stable and add new
  ones additively; new strings in `data/hinglish.json`.

**Task 4 — Drift / boost / grab animations and FX (not started).**
- Requirements: rider leans and counter-steers in drifts, foot out, boost crouch,
  canister grab animation, exhaust flame, FOV kick.
- Hooks already available from Task 1: `Scooter.drifting`, `drift_angle`,
  `drift_slip`, `drift_intensity()`, `drift_boosted` signal, `drift_boost_timer`;
  signals are connected in `Game` (`_on_scooter_drift_boosted` plays the boost sound).
- `scripts/vehicle_visual.gd` already handles wheel spin, rider lean, kick leg, tip
  lean, bob, scarf and steamer steam puffs in `update_visual(delta)`; extend it rather
  than replacing. `FollowCamera._update_fov` currently only reacts to speed; add boost
  FOV kick there. Keep outlines/steamer stack and existing `VehicleVisual` API intact.
  Use Tween/AnimationPlayer/simple particles/shaders for Compatibility renderer; add
  any needed CC0 sounds under `assets/audio/` with credits.

**Task 5 — Local adaptive AI from saved match data (not started).**
- Requirements: after each match, save locally the player's routes/shortcuts, kick
  and boost timing, delivery times and result; bots use this data to pick better
  routes and timing while staying within easy/normal/hard limits and still making
  small mistakes. Add a reset option. Test and document how to inspect what it
  learned. No neural training.
- `scripts/ai_driver.gd` owns bot difficulty presets, mistakes, waypoint teleport and
  route behavior; `scripts/game.gd` owns match start/end, result stats
  (`player_state.stats`, `rival_state.stats`, `get_last_result()`) and settings
  wiring. Existing prefs pattern: `FeelConfig.TUTORIAL_PREFS_PATH` points at
  `user://momo_prefs.cfg` (ConfigFile) — mirror or extend that for adaptive data.
  Settings UI (`scripts/counter_settings.gd`) currently has 5 rows and is covered by
  86 UI checks; add the reset option additively in Hinglish/counter style. Keep bots
  capped by difficulty (easy/normal/hard) and preserve fair-play tests.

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

`scripts/sfx.gd`: `enabled`, `set_enabled(value)`, `is_enabled()` master switch;
`set_drift(active, intensity)`, `is_drift_active()`; external streams are loaded in
`_load_external_streams()`; `set_engine_active(false)` stops engine + drift loop.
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

## Repo / rules

- Project: Godot 4.8, GDScript, Compatibility renderer, `1152x648` base viewport
  (stretch `canvas_items`, aspect `expand`), Jolt physics. Godot binary here:
  `~/.local/bin/godot`.
- Git `origin`: `https://github.com/roshanwastaken/momo-express.git`.
  - `main` — active Godot 4.8 project. Work here only.
  - `master` — old Three.js web prototype, untouched; never push Godot commits there.
  - Never touch `D:\momo`, `private/`, or the old dirty `/home/rk/momo` clone.
- Every UI string must come from `data/hinglish.json` (`ui` + `memes`). Hinglish only.
- Input actions in `project.godot` must keep `"device": -1`.
- Tuning values stay exported on `Game` / `Scooter` / `AiDriver` / `MapData`; new
  pass tunables go in `scripts/feel_config.gd`.
- Commit style: Conventional Commits, imperative, under 72 chars, no emojis. Run tests
  before committing. Push to `origin main` after each completed task in this pass.
- `main.tscn`: `Main` (Game) → `World`, `Player`, `Rival`, `Camera`, `Sfx`, `AI`,
  `Beacon`, `Projectiles`, `UI`.
- Deferred/unused files kept on disk (do not delete): `scripts/lang.gd`,
  `data/neplish.json`, `scripts/palette.gd` (still used by 3D builders), Baloo fonts.
- `gitignore` excludes `.godot/`, `private/`, `*.local`, logs. If Godot creates stray
  `docs/*.import` files, remove them before committing.
- `CREDITS.md` lists all third-party assets (CC0 models + audio, OFL fonts); new
  external assets need a source + licence entry. Generated `assets/ui` art is made by
  `tools/gen_ui_art.py`.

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
- Current expectations: `test_match_rules.gd` 129/129 PASS, `test_ui_controls.gd`
  86/86 PASS, `test_full_match.gd` three 120 s matches failures=0, `test_smoke_match`
  passes.
- Windowed capture check (uses the real X display/GPU, fast): run a small
  `--script` driver that boots `main.tscn`, drives the scenario with
  `await physics_frame`, then saves
  `root.get_texture().get_image().save_png("/tmp/opencode/xxx.png")` after
  `await RenderingServer.frame_post_draw`, using
  `DISPLAY=:0 godot --path . --resolution 1152x648 --fixed-fps 60 --audio-driver Dummy --script /tmp/opencode/<driver>.gd`.
  Under `xvfb-run` llvmpipe it is much slower. Keep `/tmp` usage small (tmpfs 1.9 GB)
  and delete temp frames/scripts/wav files afterwards.
- If Godot creates stray `docs/*.png.import` files, delete them before committing.
- UI movie-mode rendering is noted in git history; with `--script` + `--write-movie`
  the 2D UI renders but the 3D background can appear dark, so prefer normal windowed
  runs for world/FX checks.
