# HANDOFF — Momo Express (Godot 4.8 rebuild)

_Last updated: 2026-12-31._

## Current state

Branch `main` is synced with `origin/main` at `f7d0697` (plus any later docs-only
commits). The hand-drawn "momo shop order counter" UI (`288adf3`, `1c3e820`, `de40519`),
the earlier player-experience pass (`69b6b55`), Task 1 Drift (`f833f56`), Task 2
Camera (`d0b2549`) and Task 3 Nitro (`f7d0697`) are **complete and pushed**; Tasks 2
and 3 await the user's hand-test. Do not start Task 4 until the user confirms.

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

**Task 3 — Nitro canisters / boost meter: DONE, pushed (`f7d0697`), awaiting hand-test.**
- `scripts/canister_field.gd` (`CanisterField`, `class_name`) is created by `Game`
  as child node `Canisters` (not in `main.tscn`). It draws procedural red/cream/yellow
  gas canisters (`Canister_<id>`) with a pulsing ground ring and faint beam; pure
  proximity pickup (radius 1.45 m, y tolerance 1.6 m), refuses when the meter is full,
  hides the canister, respawns after 18 s. API: `collect_at(world_pos, boost_meter)`,
  `step(dt)`, `reset_all()`, `hud_snapshots()`, `active_spots()`, `total_count()`,
  `count_active(risky_only)`, `is_spot_active(id)`, `spot_pos(id)`, `respawn_left(id)`.
  Spots live in `MapData.CANISTER_SPOTS`: 14 total, 10 risky (gullies + `shortcut_gully`
  + `flyover_ramp`), 4 main-road (`road_north/west/east/south`). All reset on
  menu/start/restart.
- `Scooter` gained the meter: `boost_meter` (0..100), `boost_active`, `boost_input`,
  `touch_boost`, signal `boosted`; `add_boost()`, `clear_boost()`, `set_touch_boost()`,
  `is_boosting()`, `boost_ratio()`. Holding boost drains 32/s while moving
  (speed >= 1.2) and not handbraking. Drift mini-boost stays separate
  (`drift_boost_timer`, from Task 1) and stacks with nitro. Tunables/colours in
  `scripts/feel_config.gd` (`BOOST_*`, `CANISTER_*`, `CANISTER_*_COLOR`); AI tunables
  exported on `AiDriver` (`canister_detour_radius`, `canister_seek_meter`,
  `canister_detour_extra` 9.0, `boost_start_meter`, `boost_stop_meter`,
  `boost_min_speed`, `boost_max_heading_error`, etc.).
- Inputs: new `boost` action (`Shift` physical, gamepad RB button 10 + RT axis 5);
  all 12 gameplay actions now have gamepad bindings, every event keeps
  `"device": -1` (checked in tests). Touch: round `Boost` button bottom-right on
  `CounterHUD`, holds via `boost_held_changed(held)` on `GameUI`, released by drag-off,
  mouse exit, focus/visibility loss, pause, menu and `clear_touch_boost()`; touch taps
  never stick.
- HUD: `Naksha` minimap slip (`assets/ui/paper_hud_map.png`, added in
  `tools/gen_ui_art.py` -> 36 PNGs total) with roads, dashed risky shortcuts, delivery
  marker, canister dots (risky red ringed, main amber, hollow while respawning) and
  red/blue rider arrows; boost chip with refill ticks; float `+N boost` text and
  `memes.canister` / `memes.boost` toasts (boost toast has 7 s cooldown). New Hinglish
  strings: `hud.boost`, `hud.map`, `hud.floatBoost`, `memes.canister`, `memes.boost`.
  New additive HUD state keys: `boost_meter`, `boost_max`, `boost_active`,
  `rival_boost_meter`, `rival_boost_active`, `map_half_x`, `map_half_z`, `canisters`
  (list of `{id, pos (Vector2), active, risky}`). Existing keys kept.
- AI: `AiDriver` picks only canisters reachable on the graph within its detour budget
  when its meter is low, and boosts on straights (guarded near upcoming corners).
  `MapData.EXTRA_EDGES` now splits the gully and ramp shortcuts at mid nodes
  (`n:3,4`–`n:3,5`–`n:3,6`, `n:1,0`–`n:1,1`–`n:1,2`) so those canisters sit on the
  graph; sharp-turn waypoint reach is tightened so hard AI stops wedging.
- Tests: `tests/test_match_rules.gd` 216/216 PASS (65 new); `test_ui_controls.gd`
  108/108 PASS (22 new); `test_full_match.gd` easy/normal/hard failures=0 (repeated);
  `test_smoke_match.gd` passes. Windowed frames verified the canisters, minimap,
  boost chip/button and toasts.

**Task 4 — Drift / boost / grab animations and FX: NEXT (not started).**
- Requirements: rider leans and counter-steers in drifts, foot out, boost crouch,
  canister grab animation, exhaust flame, FOV kick. Deferred from Tasks 1 and 3 until
  now; only start after the user confirms Task 3 (and Task 2) in hand-test.
- Hooks already available: `Scooter.drifting`, `drift_angle`, `drift_slip`,
  `drift_intensity()`, `drift_boosted` signal, `drift_boost_timer` (Task 1);
  `Scooter.is_boosting()`, `boost_active`, `boost_meter`, `boost_ratio()`, `boosted`
  signal, `touch_boost` (Task 3); canister pickup happens in `Game._try_pickup_canister`
  via `CanisterField.collect_at` (hook a one-shot grab animation there); signals are
  connected in `Game` (`_on_scooter_drift_boosted` / boosted toast + sound).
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
  `tutorial_skip_pressed`, `settings_closed`, `boost_held_changed(held)` (Task 3).
- Methods: `show_menu(meta)`, `show_hud()`, `show_pause()`, `show_result(result)`,
  `show_settings(meta)`, `hide_settings()`, `is_settings_open()`, `update_hud(state)`,
  `show_toast(text)`, `show_banner(text)`, `spawn_float_text(text, anchor, color)`,
  `set_difficulty(diff)`, `set_settings(sound_enabled, difficulty, shake_enabled=true)`,
  `set_shake_enabled(enabled)`, `get_settings()`, `clear_touch_boost()` (Task 3).
- `_screen` is one of `menu`, `hud`, `pause`, `result`; settings is an overlay on top
  and clears `input_enabled` on the screen underneath.
- `CounterHUD` (inner class) location helpers used by tests: `_boost_button_pos()`,
  `_boost_hit(pos)`, `_pause_pos()`; button flags `_pressed_boost`; toast text
  `_toast_text`; float text pool `_float_texts`.

`scripts/sfx.gd`: `enabled`, `set_enabled(value)`, `is_enabled()` master switch;
`set_drift(active, intensity)`, `is_drift_active()`; external streams are loaded in
`_load_external_streams()`; `set_engine_active(false)` stops engine + drift loop;
synthesized `boost` and `canister` streams exist in `_streams`.
`scripts/game.gd`: `sound_enabled` / `shake_enabled` exports + `_on_ui_sound_toggled` /
`_on_ui_shake_toggled`, difficulty via `_on_ui_difficulty_selected`, tutorial replay
`start_match(null, true)`, tutorial skip on `X`, HUD state keys `tip_warning`,
`tutorial_active`, `tutorial_step`, `tutorial_skip`, `vip_active`, `vip_bonus`,
`comeback_player`, `comeback_rival`, `comeback_text`, plus Task 3's `boost_meter`,
`boost_max`, `boost_active`, `rival_boost_meter`, `rival_boost_active`, `map_half_x`,
`map_half_z`, `canisters`; `_unhandled_input` ignores gameplay keys while settings is
open. Owns `canisters` (`CanisterField` node `Canisters`); test helpers
`debug_place_rider(is_player, pos, yaw)`, `debug_force_delivery(index)`,
`debug_set_ai_paused(bool)`; memes loaded in `_memes`.
`scripts/ui_style.gd`: palette, fonts, cached textures, `fit_size`, `wrap_lines`,
`draw_text_left`, `draw_text_centered`, `wobble_line`, `draw_stamp_frame`, `key_code`,
`draw_bar`.
`tools/gen_ui_art.py`: regenerates all 36 `assets/ui/*.png` (Python 3 + Pillow). After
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
  `Beacon`, `Projectiles`, `UI`; `Game` also creates `Canisters` (`CanisterField`)
  dynamically.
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
- Current expectations: `test_match_rules.gd` 216/216 PASS, `test_ui_controls.gd`
  108/108 PASS, `test_full_match.gd` three 120 s matches failures=0, `test_smoke_match`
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
