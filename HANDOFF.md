# HANDOFF — Momo Express (Godot 4.8 rebuild)

_Last updated: 2026-12-30. Written to continue on another machine._

## DIRECTIVE FOR THE NEXT AI — finish the WIP momo-counter UI

_The user has explicitly confirmed (2026-12-30) that the incomplete WIP UI is pushed on
purpose. Finish it and push the finished work to `main`._

1. Read this entire file, `AGENTS.md` and `README.md` first. Work on `main` (current HEAD
   `52f6f6f`, on top of WIP UI commit `288adf3`). Never touch `master` (old Three.js
   prototype) and do not touch `D:\momo` or `private/`.
2. **Fix the UI art alpha bug first** — see "FIRST THING TO FIX" below. Translucent
   `ImageDraw` strokes on RGBA currently replace pixels instead of alpha-compositing, so
   `wall_plaster.png` is see-through and slips/wood/tin have transparent marks. Add an
   alpha-compositing draw wrapper to `tools/gen_ui_art.py`, run
   `python -X utf8 tools/gen_ui_art.py`, then
   `godot --headless --path . --import`. Check
   `wall_plaster.png` alpha is 255 everywhere and inspect the regenerated sheets.
3. **Render, inspect and polish menu + HUD.** Follow "How to render / test" and the
   checklists below. The HUD has never been rendered yet (only parsed), so expect
   layout/centering fixes. Fix the known overlap of the selected-difficulty check stamp
   with the "Normal" label, verify Kalam/Mukta vertical centering, auto-fit sizes,
   compass arrow direction, toast/banner animation, and that menu clicks, difficulty
   stamps, `Khelo`, and HUD `Ruko` pause all work.
4. **Run all headless tests** (see commands below): `test_smoke_match.gd`,
   `test_match_rules.gd` (59 PASS), `test_full_match.gd` (0 failures). Keep the old
   `GameUI` signals/methods contract working.
5. **Finish the remaining screens in the same counter style**: replace the temporary
   default-Godot pause and result placeholders in `scripts/ui.gd`, then build settings
   (sound on/off etc.; check `scripts/sfx.gd` for what is controllable and add a clean
   UI contract in `game.gd` / `ui.gd`). Use `paper_panel.png`, existing `CounterStyle`,
   `stamp_ring`, `stamp_check`, `paper_choice`, `paper_play`, `paper_tag`, tape and
   steamer/plate art. **Hinglish only** — every string comes from `data/hinglish.json`
   `ui` / `memes` (add missing keys there, never `neplish.json`/`Lang`). Hard UI rules:
   order-counter style, hand-drawn art, ink black + paper cream + ONE red + ONE blue,
   no gradients, glows, pill shapes, neat card grids, emojis or default Godot theme.
   Pause, results and settings must be fully mouse/touch usable and keyboard-safe.
6. **Verify + render every screen** (menu, HUD during play, pause, result, settings),
   re-run all tests, update `PROGRESS.md`, `HANDOFF.md` and `CREDITS.md` (if assets
   change). Commit each logical step with Conventional Commits (no emojis) and
   `git push origin main`. Update this file so it no longer describes the UI as WIP.
   Print concise notes on what changed, what you verified, and any remaining gaps.

## Where things are

- Project: Godot 4.8, GDScript, Compatibility renderer, `1152x648` base viewport
  (stretch `canvas_items`, aspect `expand`), Jolt physics.
- Git: branch **`main`** is the default branch on GitHub, pushed to `origin` =
  `https://github.com/roshanwastaken/momo-express.git` (project at repo root).
  - `main` is the active Godot project (includes the new README, LICENSE, CONTRIBUTING,
    screenshots in `docs/` and repo polish commit).
  - `master` (`ac0df53`) is the old Three.js web prototype, kept untouched for reference;
    do not work on it or push Godot commits to it.
  - `big-build` was the earlier working branch (same history up to `288adf3`); it may lag
    behind `main` from now on.
  - The older `godot-rebuild` branch on GitHub is an old snapshot with the project under
    `godot/`; it was left untouched.
  - Do not touch `D:\momo` (old web reference, read-only) or `private/`.
- Confirmed steps already committed on `main` (earlier on `big-build`):
  - `43b6b6c` scooter base · `66f933c` golden-hour map · `4cbb7d2` procedural
    scooter/rider/steamer visuals · `90ff2cf` waypoint graph / sfx / combat plumbing
  - `e4c8443` **playable Vs-AI match** (game.gd, ai_driver.gd, momo_projectile.gd,
    main.tscn, placeholder HUD). Verified: 59/59 scripted rules checks and three full
    120 s matches (easy/normal/hard) finishing with a result.
  - `288adf3` **WIP momo-counter UI (menu + HUD first pass)** — see below. It is NOT
    finished and NOT user-approved yet. Do not judge `main` as UI-complete until the
    alpha bug below is fixed and the screenshots are approved.
  - Repo polish commit on `main` after `288adf3`: new `README.md`, `LICENSE`,
    `CONTRIBUTING.md`, `docs/screenshot.png` + `docs/map.png`, updated `PROGRESS.md`,
    `CREDITS.md`, `.gitignore` (no code changes).

## Immediate task (what the user is waiting for)

The user asked for the new **"momo shop order counter" UI** for **main menu + HUD only**
first, with screenshots shown for approval BEFORE building pause, results, settings.

Rules for the UI (from the user):
- Menu = hand-painted tin signboard + torn paper order slips on a wooden counter;
  buttons = rubber-stamped / taped paper; HUD score = stamps/tally; timer = kitchen
  clock; steamer count = drawn steamers; delivery target = order slip with an arrow.
- Hand-drawn textures/icons (ours or CC0, credited in `CREDITS.md`).
- Hand-lettered display font (Kalam Bold) + very readable body font (Mukta), OFL,
  checked for Latin (Hinglish uses Latin letters).
- Palette: ink black, paper cream, ONE red, ONE blue (`CounterStyle`).
- Slightly uneven edges/rotations. **No** gradients, glows, pill shapes, neat card
  grids, emojis or default Godot theme in the new UI.
- HUD small, in corners, readable while driving, touch-usable later.
- **Hinglish only**: no language toggle, no Neplish, no translation system; all text
  comes from `data/hinglish.json` (`ui` dict + `memes` arrays).
- When menu + HUD look good: render screenshots, show the user, and STOP / wait for OK.
  Only then build pause, result and settings screens in the same style.
- Commit with Conventional Commits only after the user confirms a step works. Work on
  `main` and push there only with explicit user OK (never to the old `master` branch).

## State of the WIP counter UI (in `288adf3`)

### Files
- `scripts/ui_style.gd` (`CounterStyle`): UI palette (`INK`, `INK_SOFT`, `CREAM`,
  `CREAM_LIGHT`, `RED`, `BLUE`), `tex(name)` cache for `res://assets/ui/<name>.png`,
  `tex_size` (textures are authored at 2x design px; `TEX_SCALE = 0.5`), `slip_size`
  (subtract `SLIP_PAD = 12` baked transparent pad), fonts via `Fonts.kalam_bold()`,
  `Fonts.mukta_*()`, `fit_size`, `wrap_lines`, `draw_text_centered`, `wobble_line`,
  `wobble_circle`, `draw_bar`. Flat colours only.
- `scripts/counter_menu.gd` (`CounterMenu extends Control`): full custom `_draw()` menu.
  Signals `play_pressed`, `difficulty_selected(difficulty)`. Methods `set_strings(dict)`,
  `show_menu({"difficulty": ...})`. Mouse/touch hit testing in `_hit_test(stage_pos)` and
  `_gui_input`; hover/pressed ids `"play"`, `"easy"`, `"normal"`, `"hard"`.
  Layout constants (1152x648 design stage centred in the control, background wall +
  wood counter are full-bleed):
  - tin signboard centre `(347,140)` rot `-1.1°`; title "MOMO EXPRESS" (split from
    `ui["app.title"]`: first word ink, second red), tagline blue inside the tin.
  - main order slip centre `(299,407)` rot `-1.4°` (visible 430x318): `menu.vsAiBadge`
    red, `menu.playVsAiName`, wrapped `menu.playVsAiDesc`, hand divider, `difficulty`
    label, 3 choice slips (`paper_choice`, 112x48, local x `-129, 0, 129`, y `59`),
    `difficultyHelp`. Selected choice = blue rubber-stamp frame + red `stamp_check` +
    blue text; hover = blue pencil underline.
  - play slip centre `(270,588)` rot `+1.6°` (visible 286x84, `paper_play` + tape, red
    "Khelo" from `button.play` + red brush arrow pointing right, nudges on hover).
  - hint tag centre `(492,588)` rot `-3.2°` (`paper_tag`, `menu.startHint`).
  - feature slips at `(958,64)`, `(1006,120)`, `(950,176)` with `menu.featClock`,
    `menu.featStack`, `menu.featSpots` and a small red check.
  - steamer stack art centre `(930,346)`, momo plate art centre `(704,470)`.
- `scripts/counter_hud.gd` (`CounterHud extends Control`): full custom `_draw()` HUD.
  `strings` dict property, `update_hud(state)`, `show_toast(text)`,
  `show_banner(text)`, `reset_animations()`, signal `pause_pressed`. Animates in
  `_process` (clock hands, compass arrow lerp, toast/banner ages) and redraws each frame
  while visible. Only clickable element: "Ruko" pause tag at `(57,152)` (86x36).
  Layout (anchored to W=size.x, H=size.y, margins 14/12/16):
  - you slip (`paper_hud_you`, 256x118) centre `(142,71)` rot `-1.6°`: `hud.you`,
    up to `max_steamers` drawn steamers (`steamer_full/empty`), red `stamp_ring` with the
    score number, caption `hud.matchScore` + faint rule.
  - rival slip (`paper_hud_rival`, 232x108) centre `(W-130, 66)` rot `1.6°`: `hud.rival`,
    steamers, red stamp score, `hud.matchScore`.
  - clock: `clock_face` at `(W/2, 58)` scale 0.78 (texture design 128x146, face centre
    offset `(0, 7*0.78)`), blue short progress hand (blue = remaining/total),
    red long seconds hand, both sweep counter-clockwise as time runs out; digital tag
    `paper_clock_tag` at `(W/2, 122)`, `M:SS`, turns red at <=10 s.
  - order slip (`paper_hud_order`, 212x172) centre `(W-120, 218)` rot `1.3°`:
    `hud.deliveryTarget` blue, `delivery_name`, hand-drawn compass ring + 4 ticks at
    local `(-42,36)` r=25.5, red `arrow_hand` rotated to `_arrow_angle`, distance in
    `hud.meters` (`{n} m`), blue delivery progress bar (local y=71) when
    `delivery_progress > 0`.
  - prompt slip (`paper_hud_prompt`, 476x58) centre `(W/2, H-45)` rot `-0.6°`,
    auto-fit Kalam 26→18.
  - restock chip (`paper_hud_chip`, 150x38) centre `(W/2, H-105)`, shown when
    `restock_progress > 0.004`: `hud.restockTitle` + blue bar.
  - controls slip (`paper_hud_controls`, 276x34) centre `(14+138, H-33)`: `hud.kick`,
    `hud.throw`, `hud.horn` in Mukta Bold 13 with cooldown underline (red fill grows as
    `cooldown_*` goes 1→0; dimmed while cooling).
  - toast slip (`paper_hud_toast`, 540x52) centre `(W/2, 168)`, slam-in scale/rot
    animation, 2.4 s life, auto-fit 26→16.
  - banner ("CHALO!"): Kalam 134→60 auto-fit, red fill with ink outline + cream halo,
    rot `-4.5°`, pop-in + drift + fade, 1.0 s life.
  - Arrow math in `update_hud`: `ahead = d.dot(Vector2(-sin(yaw), -cos(yaw)))`,
    `right = d.dot(Vector2(cos(yaw), -sin(yaw)))`, `_arrow_target = atan2(right, ahead)`.
    Double-check visually that the arrow points toward the beacon when the target is
    ahead/right/left.
- `scripts/ui.gd` (`GameUI extends CanvasLayer`): rewritten. Keeps the old contract
  signals `play_pressed`, `difficulty_selected(difficulty)`, `resume_pressed`,
  `restart_pressed`, `menu_pressed`, `play_again_pressed` and methods `show_menu(meta)`,
  `show_hud()`, `show_pause()`, `show_result(result)`, `update_hud(state)`,
  `show_toast(text)`, `show_banner(text)`. Adds signal `pause_pressed`.
  Pause + result screens are still the TEMPORARY default-Godot placeholder Controls
  (deliberately: counter design for them comes after user OK). HUD is hidden while
  paused (`_hud.visible = _screen == "hud"`).
- `scripts/game.gd`: connects `ui.pause_pressed` → `_on_ui_pause_pressed()` (plays `ui`
  sfx, `pause_match()`); `build_hud_state()` now also returns `"time_left_exact"` and
  `"match_seconds"` (used by the clock hands). Nothing else changed.
- `scripts/fonts.gd`: added `kalam_bold()` (`assets/fonts/kalam-latin-700-normal.woff2`)
  and `kalam()` (`kalam-latin-400-normal.woff2`), downloaded from fontsource
  (Latin subset); licence `assets/fonts/OFL-Kalam.txt` (SIL OFL 1.1, Indian Type
  Foundry). Credits updated.
- `assets/ui/` (32 PNGs + `.import`): `paper_main`, `paper_diff` (unused yet),
  `paper_play`, `paper_choice`, `paper_feat_a/b/c`, `paper_tag`, `paper_hint` (unused),
  `paper_hud_you/rival/order/prompt/toast/controls/chip/pause`, `paper_clock_tag`,
  `paper_panel` (unused yet, for pause/result), `tape`, `tin_sign`, `wall_plaster`,
  `wood_counter`, `steamer_full`, `steamer_empty`, `momo_icon` (unused so far),
  `clock_face`, `arrow_hand`, `stamp_ring`, `stamp_check`, `steamer_stack_art`,
  `plate_momos_art`. All authored at 2x design px by `tools/gen_ui_art.py`.
- `tools/gen_ui_art.py`: Pillow generator for all of the above (run with repo root /
  any cwd; it writes to `../assets/ui` relative to itself).
- `data/hinglish.json`: added `"hud.meters": "{n} m"` under `ui`. Everything else in
  the new menu/HUD uses existing keys.
- `tests/`: copied from the previous machine's temp folder — `test_smoke_match.gd`,
  `test_match_rules.gd`, `test_full_match.gd` (SceneTree headless scripts, portable).

### Verified so far
- All new/changed scripts pass `godot --headless --path . --check-only --script res://...`.
- `tests/test_smoke_match.gd` passes headless with the new UI (boots menu, starts match,
  scooters move, no script errors).
- Menu renders in a real window/movie mode; layout/composition is visible.
- **NOT YET VERIFIED:**
  - HUD has never been rendered (only parsed)! Expect layout/centering tweaks.
  - Menu screenshot currently broken by the art bug below.
  - Menu click hit tests, difficulty switching, play click, HUD "Ruko" → pause.
  - Rerun `tests/test_match_rules.gd` and `tests/test_full_match.gd` after UI changes
    (they passed before the UI work).

## FIRST THING TO FIX — `tools/gen_ui_art.py` alpha bug

PIL's `ImageDraw` on an `RGBA` image **replaces** pixel values (colour *and* alpha)
instead of alpha-blending. The generator draws many semi-transparent strokes/fills
(alpha < 255) directly onto `ImageDraw.Draw(img)`, so those pixels end up translucent
or fully transparent instead of blended:

- `wall_plaster.png`: all mottle blobs (alpha 46–92), brush sweeps and specks punch
  holes → the 3D city shows through the whole menu background. (Seen in the menu
  screenshot: the menu was drawn over the live 3D world.)
- Paper slips: creases (alpha 46) and edge strokes (alpha 96) are translucent lines.
- Wood counter: grain/highlight/seam-highlight strokes (alpha) are translucent.
- Tin sign: dry-brush scratches and second border passes are translucent.
- Steamer stack / plate: weave bands, hatch lines, steam curls, enamel specks are
  translucent.

**Fix:** make translucent drawing alpha-composite. Easiest is a small wrapper around
`ImageDraw` used everywhere in place of `ImageDraw.Draw(img)` for RGBA art images:
- keep a lazily created full-size transparent overlay + its `ImageDraw`;
- if a fill/outline colour is an RGBA tuple with alpha < 255, draw on the overlay;
- before any opaque draw (or when the overlay is non-empty) `img.alpha_composite(overlay)`
  and reset it;
- expose `flush_img(img)` and call it in `save(img, name)` and before any direct
  `img.alpha_composite(...)` (`make_slip` tape pasting, `grain_on_paper`, etc.).
  (Direct `ImageDraw.Draw` on `mask` (mode L) and `hole`/`layer` scratch images is fine.)
- `ImageDraw.Draw(img)` call sites: the `make_slip`, `build_tin_sign`, `build_wall`,
  `build_wood`, `build_steamer_icons`, `build_momo_icon`, `build_clock_face`,
  `build_arrow`, `build_stamps`, `build_counter_art` builders (and `draw_tape_layer`).
  `grain_on_paper`'s `ImageDraw.Draw(layer)` is an overlay already — keep raw.
- Fallback if wrapper is annoying: for `wall_plaster` use opaque pre-blended colours,
  and for the rest composite translucent runs manually — but the wrapper is cleaner.

Then:
```powershell
python -X utf8 tools/gen_ui_art.py
& 'D:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe' --headless --path . --import
# sanity: wall_plaster alpha must be 255 everywhere
python -X utf8 -c "from PIL import Image; im=Image.open('assets/ui/wall_plaster.png'); print(im.mode, im.getextrema()[3])"
```

## How to render / test (Windows, Godot 4.8 at `D:\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe`)

Headless tests (use `--fixed-fps 60`, harmless "ObjectDB instances were leaked" warning
at exit):
```powershell
& $godot --headless --path . --fixed-fps 60 --script tests/test_smoke_match.gd
& $godot --headless --path . --fixed-fps 60 --script tests/test_match_rules.gd   # expect 59 PASS
& $godot --headless --path . --fixed-fps 60 --script tests/test_full_match.gd     # 3 full 120 s matches
```
(Note `test_match_rules.gd` ends with `quit(0/1)` and the leaked warning makes the
process exit code 1 in PowerShell — check the printed PASS/FAIL lines.)

Menu screenshot via movie maker (last frame is the final image):
```powershell
& $godot --path . --write-movie 'C:\temp\render_ui\menu.png' --resolution 1152x648 --fixed-fps 30 --quit-after 6
# read C:\temp\render_ui\menu00000005.png
```
(Hover/pressed states: simulate mouse in a dev SceneTree script or temporarily force
`_hover_id` to check visuals.)

HUD screenshot (NOT DONE YET): `--write-movie` with a `--script` SceneTree script that
loads `res://main.tscn`, awaits a frame, calls `game.start_match("normal")`, optionally
`game.debug_set_ai_paused(true)`, `game.debug_force_delivery(1)` (Thamel Bazaar),
`game.debug_place_rider(true, Vector2(0, 20), 0.0)`, `game.debug_set_time(...)`, awaits
~20 frames, then lets `--quit-after N` stop it. Verify that `--script` + `--write-movie`
works in non-headless; if it does not, add a small `scenes/dev_ui_preview.tscn` (there
are already `scenes/dev_map_preview.tscn` / `dev_scooter_preview.tscn` dev scenes) or
drive `CounterHud` directly with a fake state dict for fast layout iteration.
- Banner "CHALO!" shows automatically for the first ~1 s of `start_match` (30 frames at
  30 fps → `--quit-after 10` captures it; `--quit-after 40` captures normal HUD).
- Toast: `game.ui.show_toast(game.meme_text("kick", {"rival": game.ui_text("hud.rival")}))`.
- Restock chip: needs `in_shop` + speed <= restock_max_speed near `(-10.5, -10.5)` and
  `restock_progress > 0.004`; delivery bar: be inside delivery radius handing over.
- Ready-made state dict keys (from `Game.build_hud_state`): `time_left`,
  `time_left_exact`, `match_seconds`, `elapsed`, `player_score`, `rival_score`,
  `player_steamers`, `rival_steamers`, `max_steamers`, `delivery_id/name/short/color/pos`,
  `player_pos`, `player_yaw`, `rival_pos`, `rival_yaw`, `prompt`, `restock_progress`,
  `delivery_progress`, `cooldown_kick/throw/horn`, `in_shop`, `in_delivery`, `ai_state`,
  `difficulty`.

## Things to check in the first menu screenshot (after the art fix)

The pre-fix screenshot (layout underneath the transparency bug) showed the composition
works: tin sign top-left with "MOMO EXPRESS" (MOMO ink, EXPRESS red) + blue tagline,
order slip below with badge/name/desc/difficulty/choices, "Khelo →" taped slip and
"Enter dabao" tag on the wood, 3 feature tags top-right, steamer stack + momo plate on
the counter right. Things to review / polish:
- Wall + slips must be opaque cream paper/plaster (art fix).
- Selected difficulty "Normal": the red check stamp (`Rect2(vis_half.x - 27,
  -vis_half.y + 3, 17, 13)`) slightly collides with the last letter; shift choice text
  left a bit (e.g. `Vector2(-4, -1.5)`) or move the check up-right.
- Check text vertical centring (`CounterStyle.draw_text_centered`): Kalam/Mukta
  ascent/descent midpoint may look 1–2 px off; tweak offsets if needed.
- Description wraps as "…chowk / jeeto." — fine, or widen text a little.
- Tin sign title/tagline sizes (66 px / 21 px) vs starbursts/rivets; adjust if crowded.
- Steamer stack art overlaps nothing; plate sits on counter top.
- Menu hover/pressed states: choice slips lift & tilt, blue underline; play slip lifts,
  arrow nudges right, red colour slightly dims when pressed; cursor becomes pointing hand.
- Feature tags: check text fits (auto-fit 18→13 px, box 42..178 px inside 200 px slip).

## Things to check in the first HUD screenshots

- Every element's placement/readability at 1152x648 over the bright street scene;
  text baseline centring (Kalam/Mukta), stamp numbers inside the ring, steamer icons
  (5 icons fit: you slip starts x=102 width 136; rival starts x=92 width 126).
- Clock: hands inside the face ring, digital tag readable; at <=10 s turns red.
- Order slip: compass arrow direction sign (verify against the 3D beacon), distance
  text, delivery progress bar.
- Prompt slip: longest string `prompt.deliverRestock` auto-shrinks to fit 414 px.
- Controls slip: three labels + cooldown underlines fit 276 px; check dim alpha.
- Pause tag "Ruko" below the "Tum" slip at `(57,152)`; click must call
  `game.pause_match()` (placeholder pause screen appears). Resume via Esc.
- Toast & banner animations, overlap with clock tag (toast centre y=168, clock tag
  bottom ≈141).
- Performance: HUD redraws every frame (`queue_redraw` in `_process`); it is ~25
  textures + text — check it doesn't hurt FPS while driving.

## After the user approves menu + HUD (do NOT start before explicit OK)

1. Build the **pause** and **result** screens in the same counter style inside
   `scripts/ui.gd` (replace the temporary Controls), using `paper_panel.png` (visible
   420x340, unused so far), `paper_choice`/`paper_play`/`paper_tag` slips, `stamp_ring`,
   `stamp_check`, `tape`, `steamer_stack_art` / `plate_momos_art`. Existing Hinglish keys:
   `pause.title`, `pause.desc`, `pause.kicker`, `pause.resume`, `pause.restart`,
   `pause.quit`; `result.kicker`, `result.kickerWin/Lose/Draw`, `result.timeUp`,
   `result.titleWin/Lose/Draw`, `result.score`, `result.stats`, `result.columnYou`,
   `result.columnRival`, `result.deliveries`, `result.kicks`, `result.momoHits`,
   `result.momoThrown`, `result.steamersLeft`, `result.subtitle`
   (`{player} {ps} — {rs} {rival} · {deliveries} deliveries`), `button.playAgain`,
   `button.mainMenu`. Signals already wired: `resume_pressed`, `restart_pressed`,
   `menu_pressed`, `play_again_pressed`.
   Result dict from `game._finish()`: `outcome`, `player_score`, `rival_score`,
   `time_left`, `player`/`rival` stat dicts (`score`, `deliveries`, `kicks`, `throws`,
   `momo_hits`, `steamers_lost`), `player_steamers`, `rival_steamers`, `difficulty`.
2. Then **settings** (not built in Godot yet; no settings signal/method exists in
   `game.gd`/`GameUI` yet — design a small counter-styled settings screen/slip and add
   contract: e.g. sound on/off if `sfx.gd` supports it, difficulty; keys `settings.*`,
   `sound`, `soundHelp`, `setting.on/off`, `quality*` exist in `hinglish.json`).
3. Update `PROGRESS.md`, `CREDITS.md` and commit each approved step
   (`feat(ui): ...`). Never push without explicit OK.

## Other known notes / lower-priority follow-ups

- Gameplay tuning note: with 5 steamers the throw origin is high (y≈1.74) and the arc
  clears flat targets between ~4–10 m (peak ≈2.64 m vs `throw_hit_height` 2.4);
  reference-faithful, all exported on Game if it needs tuning after playtesting.
- Old unused files kept on disk (do not delete): `scripts/lang.gd`, `data/neplish.json`,
  `scripts/palette.gd` (still used by 3D world builders), Baloo fonts.
- `PROGRESS.md` still has the old "In progress" header from before `e4c8443`; tidy it.
- Minor cleanups: no-op branch in `city_builder.gd`, unused branch in
  `street_builder._add_wall_pillar`.
- Project input actions all need `"device": -1` for keyboard events.
- `main.tscn` stays the main scene. Tuning values stay `@export` on Game / Scooter /
  AiDriver.
