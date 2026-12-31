extends SceneTree
## Headless UI contract test: mouse/touch-like clicks and keyboard flow through
## the menu, settings overlay, HUD pause button, pause screen, result receipt
## and their signals. Run:
##   godot --headless --path . --fixed-fps 60 --script tests/test_ui_controls.gd

var game: Game
var fails := 0
var closed_count := 0
var sound_events: Array[bool] = []
var shake_events: Array[bool] = []
var diff_events: Array[String] = []
var tutorial_events := 0


func _initialize() -> void:
	call_deferred("_run")


func check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		fails += 1
		print("[FAIL] ", label)


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _key(code: int, shift: bool = false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		ev.shift_pressed = shift
		Input.parse_input_event(ev)
		await process_frame
		await process_frame


func _mouse_click(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	await process_frame
	for pressed in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.position = pos
		mb.global_position = pos
		Input.parse_input_event(mb)
		await process_frame
	await frames(2)


func _touch_tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = pos
		Input.parse_input_event(ev)
		await process_frame
	await frames(2)


func _mouse_move(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	await process_frame


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = pressed
	mb.position = pos
	mb.global_position = pos
	Input.parse_input_event(mb)
	await process_frame


func _menu_point(stage_pos: Vector2) -> Vector2:
	return game.ui._menu._stage_offset() + stage_pos


func _menu_button_point(stage_pos: Vector2, center: Vector2, rot_deg: float) -> Vector2:
	return _menu_point(center + stage_pos.rotated(deg_to_rad(rot_deg)))


func _pause_point(local: Vector2) -> Vector2:
	var c := game.ui._pause
	return c._stage_offset() + CounterPause.PANEL_CENTER + local.rotated(deg_to_rad(CounterPause.PANEL_ROT_DEG))


func _settings_point(local: Vector2) -> Vector2:
	var c := game.ui._settings
	return c._stage_offset() + CounterSettings.PANEL_CENTER + local.rotated(deg_to_rad(CounterSettings.PANEL_ROT_DEG))


func _result_point(local: Vector2) -> Vector2:
	var c := game.ui._result
	return c._stage_offset() + CounterResult.PANEL_CENTER + local.rotated(deg_to_rad(CounterResult.PANEL_ROT_DEG))


func _fresh_match(diff: String = "normal") -> void:
	game.start_match(diff)
	game.debug_set_ai_paused(true)
	await frames(3)


func _finish_match(outcome: String = "win") -> void:
	await _fresh_match()
	game.player_state.stats["score"] = 9
	game.rival_state.stats["score"] = 4
	if outcome == "lose":
		game.player_state.stats["score"] = 2
	elif outcome == "draw":
		game.rival_state.stats["score"] = 9
	game.debug_advance_clock(500.0)
	await frames(2)


func _run() -> void:
	root.size = Vector2i(1152, 648)
	await process_frame
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate() as Game
	root.add_child(game)
	game.ui.settings_closed.connect(func() -> void: closed_count += 1)
	game.ui.sound_toggled.connect(func(v: bool) -> void: sound_events.append(v))
	game.ui.shake_toggled.connect(func(v: bool) -> void: shake_events.append(v))
	game.ui.difficulty_selected.connect(func(d: String) -> void: diff_events.append(d))
	game.ui.tutorial_requested.connect(func() -> void: tutorial_events += 1)
	# Keep UI tests independent of any prefs left by earlier runs; the tutorial
	# itself is tested explicitly below and in test_match_rules.
	game.debug_clear_tutorial_prefs()
	game.debug_set_tutorial_seen(true)
	await process_frame
	await frames(2)

	# --- Initial menu ---
	check(game.state == Game.State.MENU, "starts in MENU")
	check(game.ui._menu.visible and not game.ui._hud.visible and not game.ui._pause.visible and not game.ui._result.visible and not game.ui._settings.visible, "only menu visible at boot")
	check(game.difficulty == "normal" and game.sfx.is_enabled(), "default settings normal + sound on")
	check(bool(game.ui.get_settings().get("shake_enabled", false)) and game.camera.shake_enabled, "default settings screen shake on")

	# --- Menu mouse: settings slip, overlay controls ---
	await _mouse_click(_menu_point(CounterMenu.SETTINGS_CENTER))
	check(game.ui.is_settings_open() and game.ui._settings.visible, "menu Settings slip opens settings")
	check(not game.ui._menu.input_enabled, "menu input disabled under settings modal")
	await _mouse_click(_settings_point(CounterSettings.SOUND_OFF_POS))
	check(not game.sfx.is_enabled() and not game.sound_enabled, "settings Off click mutes sfx and updates game")
	check(not game.ui.get_settings()["sound_enabled"], "settings state records sound off")
	check(sound_events.size() == 1 and sound_events[0] == false, "sound_toggled emitted once with false")
	await _mouse_click(_settings_point(CounterSettings.SOUND_ON_POS))
	check(game.sfx.is_enabled() and game.sound_enabled, "settings On click restores sound")
	await _mouse_click(_settings_point(CounterSettings.SHAKE_OFF_POS))
	check(not game.shake_enabled and not game.camera.shake_enabled, "settings shake Off updates game + camera")
	check(not game.ui.get_settings()["shake_enabled"], "settings state records shake off")
	check(shake_events.size() == 1 and shake_events[0] == false, "shake_toggled emitted once with false")
	await _mouse_click(_settings_point(CounterSettings.SHAKE_ON_POS))
	check(game.shake_enabled and game.camera.shake_enabled, "settings shake On restores shake")
	check(bool(game.ui.get_settings()["shake_enabled"]) and shake_events.size() == 2 and shake_events[1] == true, "shake_toggled emitted true")
	await _mouse_click(_settings_point(Vector2(CounterSettings.DIFF_X[2], CounterSettings.DIFF_Y)))
	check(game.difficulty == "hard" and game.ai.difficulty == "hard", "settings Mushkil click sets hard difficulty")
	check(game.ui._settings._difficulty == "hard" and game.ui._menu._difficulty == "hard", "settings + menu reflect hard difficulty")
	check(diff_events.size() == 1 and diff_events[0] == "hard", "difficulty_selected emitted once with hard")
	await _mouse_click(_settings_point(CounterSettings.DONE_POS))
	check(not game.ui.is_settings_open() and closed_count == 1, "Ho gaya closes settings + emits settings_closed")
	check(game.ui._menu.visible and game.ui._menu.input_enabled, "closing settings returns to menu input")

	# --- Settings keyboard ---
	await _key(KEY_S)
	check(game.ui.is_settings_open(), "S opens settings from menu")
	await _key(KEY_RIGHT)
	check(not game.sfx.is_enabled(), "settings Right on sound row turns sound off")
	await _key(KEY_LEFT)
	check(game.sfx.is_enabled(), "settings Left on sound row turns sound on")
	await _key(KEY_DOWN)
	check(game.ui._settings._focus_row == 1, "settings Down moves focus to screen shake")
	await _key(KEY_RIGHT)
	check(not game.shake_enabled and not game.camera.shake_enabled, "settings Right on shake row turns shake off")
	await _key(KEY_LEFT)
	check(game.shake_enabled and game.camera.shake_enabled, "settings Left on shake row turns shake back on")
	await _key(KEY_DOWN)
	check(game.ui._settings._focus_row == 2, "settings Down moves focus to difficulty")
	await _key(KEY_RIGHT)
	check(game.difficulty == "easy", "settings Right cycles hard -> easy")
	await _key(KEY_LEFT)
	check(game.difficulty == "hard", "settings Left cycles easy -> hard")
	await _key(KEY_DOWN)
	check(game.ui._settings._focus_row == 3, "settings Down moves focus to replay tutorial")
	await _key(KEY_DOWN)
	check(game.ui._settings._focus_row == 4, "settings Down moves focus to Ho gaya")
	await _key(KEY_ENTER)
	check(not game.ui.is_settings_open() and closed_count == 2, "Enter on focused Ho gaya closes settings")
	await _key(KEY_S)
	await _key(KEY_ESCAPE)
	check(not game.ui.is_settings_open() and closed_count == 3, "Esc closes settings")

	# --- Replay tutorial from settings ---
	await _key(KEY_S)
	check(game.ui.is_settings_open(), "settings opened for tutorial replay")
	await _mouse_click(_settings_point(CounterSettings.TUTORIAL_POS))
	await frames(2)
	check(not game.ui.is_settings_open() and closed_count == 4, "tutorial button closes settings")
	check(tutorial_events == 1, "tutorial_requested emitted once")
	check(game.state == Game.State.PLAYING and game.is_tutorial_active(), "tutorial button starts match with tutorial active")
	check(game.get_tutorial_step_id() == "drive", "tutorial starts on drive step")
	check(str(game.ui._hud._state.get("prompt", "")) == game.ui_text("tutorial.drive"), "HUD prompt shows tutorial drive line")
	check(bool(game.ui._hud._state.get("tutorial_active", false)) and str(game.ui._hud._state.get("tutorial_skip", "")) != "", "HUD exposes tutorial skip notice")
	game.debug_set_ai_paused(true)
	await frames(2)
	var hud_skip_pos: Vector2 = game.ui._hud.position + game.ui._hud._skip_pos()
	await _mouse_click(hud_skip_pos)
	await frames(2)
	check(not game.is_tutorial_active(), "HUD skip tag ends the tutorial")
	check(game.state == Game.State.PLAYING, "skipping tutorial keeps the match running")
	check(not bool(game.ui._hud._state.get("tutorial_active", true)), "HUD clears tutorial state after skip")
	game.go_to_menu()
	await frames(2)
	check(game.state == Game.State.MENU and game.ui._screen == "menu", "menu restored after tutorial replay test")

	# --- Menu difficulty keyboard + mouse ---
	await _key(KEY_LEFT)
	check(game.difficulty == "normal", "menu Left cycles hard -> normal")
	await _key(KEY_RIGHT)
	check(game.difficulty == "hard", "menu Right cycles normal -> hard")
	await _key(KEY_LEFT)
	check(game.difficulty == "normal", "menu Left cycles hard -> normal again")
	var slip_rot := deg_to_rad(CounterMenu.SLIP_ROT_DEG)
	await _mouse_click(_menu_point(CounterMenu.SLIP_CENTER + Vector2(CounterMenu.CHOICE_X[2], CounterMenu.CHOICE_Y).rotated(slip_rot)))
	check(game.difficulty == "hard", "menu Mushkil slip click sets hard")
	await _mouse_click(_menu_point(CounterMenu.SLIP_CENTER + Vector2(CounterMenu.CHOICE_X[1], CounterMenu.CHOICE_Y).rotated(slip_rot)))
	check(game.difficulty == "normal", "menu Normal slip click sets normal")
	await _key(KEY_S)
	check(game.ui.is_settings_open(), "settings opened for touch test")
	await _touch_tap(_settings_point(CounterSettings.DONE_POS))
	check(not game.ui.is_settings_open(), "touch tap activates settings Done (mouse emulation)")

	# --- Menu Play (mouse) -> HUD; HUD pause tag -> pause ---
	await _mouse_click(_menu_point(CounterMenu.PLAY_CENTER))
	await frames(2)
	check(game.state == Game.State.PLAYING and game.ui._screen == "hud", "menu Khelo click starts match on HUD")
	check(game.ui._hud.visible and not game.ui._menu.visible, "HUD replaces menu after start")
	var hud_pause_pos: Vector2 = game.ui._hud.position + game.ui._hud._pause_pos()
	await _mouse_click(hud_pause_pos)
	check(game.state == Game.State.PAUSED and game.ui._screen == "pause", "HUD Ruko click pauses match")
	check(game.ui._pause.visible, "pause notice visible")

	# --- Pause mouse buttons ---
	await _mouse_click(_pause_point(CounterPause.RESUME_POS))
	check(game.state == Game.State.PLAYING and game.ui._screen == "hud", "pause resume click resumes match")
	game.pause_match()
	await frames(1)
	game.player_state.stats["score"] = 5
	check(game.state == Game.State.PAUSED, "pause_match exposes pause notice")
	await _mouse_click(_pause_point(CounterPause.RESTART_POS))
	check(game.state == Game.State.PLAYING and int(game.player_state.stats["score"]) == 0, "pause restart click restarts match")
	check(game.ui._screen == "hud", "restart returns to HUD")
	game.pause_match()
	await frames(1)
	await _mouse_click(_pause_point(CounterPause.MENU_POS))
	check(game.state == Game.State.MENU and game.ui._screen == "menu", "pause Main menu click returns to menu")

	# --- Pause keyboard ---
	await _fresh_match()
	game.pause_match()
	await frames(1)
	await _key(KEY_ESCAPE)
	check(game.state == Game.State.PLAYING and game.ui._screen == "hud", "Esc resumes from pause exactly once")
	await frames(5)
	check(game.time_left < game.match_seconds, "match clock runs after Esc resume")
	game.pause_match()
	await frames(1)
	await _key(KEY_ENTER)
	check(game.state == Game.State.PLAYING and game.ui._screen == "hud", "Enter on focused resume resumes match")
	game.pause_match()
	await frames(1)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	check(game.state == Game.State.PLAYING and int(game.player_state.stats["score"]) == 0, "Right + Enter activates pause restart")
	game.pause_match()
	await frames(1)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await _key(KEY_SPACE)
	check(game.state == Game.State.MENU and game.ui._screen == "menu", "Space on focused pause Main menu returns to menu")

	# --- Settings from pause ---
	await _fresh_match()
	game.pause_match()
	await frames(1)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	check(game.ui.is_settings_open() and game.state == Game.State.PAUSED, "pause Settings opens modal without unpausing")
	check(game.ui._pause.visible and not game.ui._pause.input_enabled, "pause stays visible + inert under settings")
	await _key(KEY_ESCAPE)
	check(not game.ui.is_settings_open() and game.state == Game.State.PAUSED, "Esc closes settings but keeps match paused")
	check(game.ui._pause.input_enabled and game.ui._screen == "pause", "pause input restored after settings close")
	await _mouse_click(_pause_point(CounterPause.SETTINGS_POS))
	check(game.ui.is_settings_open(), "pause Settings tag click opens settings")
	await _mouse_click(_settings_point(CounterSettings.SOUND_OFF_POS))
	check(not game.sfx.is_enabled(), "sound can be muted from pause settings")
	await _mouse_click(_settings_point(CounterSettings.SOUND_ON_POS))
	check(game.sfx.is_enabled(), "sound can be restored from pause settings")
	check(game.state == Game.State.PAUSED, "toggling sound does not unpause match")
	await _mouse_click(_settings_point(CounterSettings.SHAKE_OFF_POS))
	check(not game.camera.shake_enabled and game.state == Game.State.PAUSED, "shake can be disabled from pause settings")
	await _mouse_click(_settings_point(CounterSettings.SHAKE_ON_POS))
	check(game.camera.shake_enabled, "shake can be restored from pause settings")
	await _mouse_click(_settings_point(CounterSettings.DONE_POS))
	check(not game.ui.is_settings_open() and game.state == Game.State.PAUSED, "Done closes pause settings still paused")

	# --- Result receipt ---
	await _fresh_match()
	game.player_state.stats["score"] = 9
	game.rival_state.stats["score"] = 4
	game.debug_advance_clock(500.0)
	await frames(2)
	check(game.state == Game.State.RESULT and game.ui._screen == "result", "clock expiry shows result receipt")
	check(game.ui._result.visible and game.ui._result._focus_id == "again", "result defaults focus to Phir khelo")
	await _key(KEY_RIGHT)
	check(game.ui._result._focus_id == "menu", "result Right moves focus to Main menu")
	await _key(KEY_ENTER)
	check(game.state == Game.State.MENU and game.ui._screen == "menu", "Enter on focused Main menu returns to menu (not restart)")
	await _finish_match("lose")
	check(str(game.get_last_result()["outcome"]) == "lose", "lose result still shown")
	await _key(KEY_ENTER)
	check(game.state == Game.State.PLAYING and game.time_left > 119.0, "Enter on Phir khelo restarts match")
	check(int(game.player_state.stats["score"]) == 0 and game.ui._screen == "hud", "restart from result resets stats and HUD")
	await _finish_match("draw")
	await _key(KEY_RIGHT)
	await _key(KEY_SPACE)
	check(game.state == Game.State.MENU, "Space on focused result Main menu returns to menu")
	await _finish_match("win")
	await _mouse_click(_result_point(CounterResult.MENU_POS))
	check(game.state == Game.State.MENU, "result Main menu click returns to menu")
	await _finish_match("win")
	await _mouse_click(_result_point(CounterResult.AGAIN_POS))
	check(game.state == Game.State.PLAYING and game.time_left > 119.0, "result Phir khelo click restarts match")

	# --- Task 3: minimap, boost chip and touch boost button ---
	await _fresh_match()
	await frames(5)
	var hud = game.ui._hud
	check(hud.strings.has("hud.boost") and hud.strings.has("hud.map") and hud.strings.has("hud.floatBoost"), "HUD exposes Hinglish boost/map strings")
	check(hud._state.has("canisters") and (hud._state["canisters"] as Array).size() == game.canisters.total_count(), "HUD state carries every canister for the minimap")
	check(float(hud._state.get("map_half_x", 0.0)) > 0.0 and float(hud._state.get("map_half_z", 0.0)) > 0.0, "HUD minimap bounds are set")
	check(is_equal_approx(float(hud._state.get("boost_max", 0.0)), FeelConfig.BOOST_MAX), "HUD knows the boost meter maximum")
	var bpos: Vector2 = hud._boost_button_pos()
	check(bpos.distance_to(Vector2(hud.size.x - 64.0, hud.size.y - 64.0)) < 1.0, "boost touch button sits in the bottom-right corner")
	check(hud._boost_hit(bpos) and not hud._boost_hit(bpos + Vector2(-140.0, -140.0)), "boost button hit test matches its circle")

	# Minimap snapshot reflects a collected canister as respawning.
	var cid := "road_west"
	var cpos: Vector2 = game.canisters.spot_pos(cid)
	game.canisters.collect_at(Vector3(cpos.x, 0.0, cpos.y), 0.0)
	await frames(5)
	var off_in_state := false
	for entry in hud._state.get("canisters", []):
		if entry is Dictionary and str((entry as Dictionary).get("id", "")) == cid:
			off_in_state = not bool((entry as Dictionary).get("active", true))
	check(off_in_state, "minimap state marks a collected canister as respawning")

	# Boost chip follows a pickup.
	game.debug_place_rider(true, game.canisters.spot_pos("gully_e_mid"), 0.0)
	await frames(6)
	check(game.player.boost_meter > 0.0 and float(hud._state.get("boost_meter", 0.0)) > 0.0, "HUD boost chip follows a canister pickup")

	# Touch boost button: press and hold boosts, release stops.
	await _fresh_match()
	await frames(4)
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(60.0)
	Input.action_press("accelerate")
	await frames(30)
	var held_events: Array[bool] = []
	game.ui.boost_held_changed.connect(func(held: bool) -> void: held_events.append(held))
	bpos = hud._boost_button_pos()
	var boost_screen_pos: Vector2 = hud.position + bpos
	await _mouse_move(boost_screen_pos)
	await _mouse_button(boost_screen_pos, true)
	await frames(3)
	check(held_events.size() == 1 and held_events[0] and hud._pressed_boost, "holding the HUD boost button emits boost_held_changed(true)")
	check(game.player.touch_boost, "held boost button reaches the player scooter")
	await frames(15)
	check(game.player.is_boosting() and game.player.boost_meter < 59.0, "touch boost drains meter and fires nitro")
	await _mouse_button(boost_screen_pos, false)
	await frames(2)
	check(held_events.size() == 2 and not held_events[1] and not hud._pressed_boost, "releasing the HUD boost button emits boost_held_changed(false)")
	check(not game.player.touch_boost and not game.player.is_boosting(), "releasing the touch button stops the boost")
	Input.action_release("accelerate")

	# Dragging off the button before releasing still releases the hold.
	await _fresh_match()
	await frames(4)
	await _mouse_move(boost_screen_pos)
	await _mouse_button(boost_screen_pos, true)
	await frames(1)
	check(game.player.touch_boost, "second hold starts touch boost")
	var off_pos := boost_screen_pos + Vector2(-160.0, -160.0)
	await _mouse_move(off_pos)
	await _mouse_button(off_pos, false)
	await frames(2)
	check(not game.player.touch_boost and not hud._pressed_boost, "dragging off the boost button releases the hold")

	# Tapping the button leaves no stuck hold.
	await _touch_tap(boost_screen_pos)
	await frames(1)
	check(not game.player.touch_boost and not hud._pressed_boost, "tapping the touch boost button leaves no stuck hold")

	# Holding boost and pressing pause releases boost, then pauses.
	await _fresh_match()
	await frames(4)
	game.player.add_boost(50.0)
	await _mouse_move(boost_screen_pos)
	await _mouse_button(boost_screen_pos, true)
	await frames(2)
	check(game.player.touch_boost, "boost held before pause click")
	held_events.clear()
	await _mouse_click(hud.position + hud._pause_pos())
	await frames(2)
	check(game.state == Game.State.PAUSED and not game.player.touch_boost and not hud._pressed_boost, "pressing pause releases the held boost button")
	check(held_events.has(false), "pressing pause emits boost_held_changed(false)")
	game.resume_match()
	await frames(2)

	# Pause via keyboard while holding touch boost also releases it.
	await _fresh_match()
	await frames(4)
	await _mouse_move(boost_screen_pos)
	await _mouse_button(boost_screen_pos, true)
	await frames(2)
	check(game.player.touch_boost, "boost held before keyboard pause")
	game.pause_match()
	await frames(2)
	check(not game.player.touch_boost and not hud._pressed_boost and not game.player.boost_active, "pause_match releases the touch boost hold")
	await _mouse_button(boost_screen_pos, false)
	await frames(1)
	game.go_to_menu()
	await frames(2)
	check(not game.player.touch_boost and game.state == Game.State.MENU, "leaving to menu clears any held boost")
	await _fresh_match()
	await frames(3)

	game.debug_clear_tutorial_prefs()
	print("[ui] done, failures=", fails)
	quit(0 if fails == 0 else 1)
