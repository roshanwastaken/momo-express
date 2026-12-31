extends SceneTree

var game: Game
var fails := 0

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
		await physics_frame

func fresh_match(diff: String = "normal") -> void:
	game.start_match(diff)
	game.debug_set_ai_paused(true)
	await frames(3)

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate() as Game
	root.add_child(game)
	await process_frame
	game.debug_clear_tutorial_prefs()
	game.debug_set_tutorial_seen(true)
	check(game.state == Game.State.MENU, "starts in MENU")
	game.delivery_rotate_seconds = 9999.0

	await fresh_match("normal")
	check(game.state == Game.State.PLAYING, "start_match enters PLAYING")
	check(is_equal_approx(game.time_left, game.match_seconds - 3.0 / 60.0) or absf(game.time_left - game.match_seconds) < 0.2, "match clock ticking")
	check(game.rival.speed_scale == 0.92, "normal difficulty speed_scale applied to rival")
	check(game.rival.steamer_count == 5 and game.player.steamer_count == 5, "both start with 5 steamers")

	# --- Player driving ---
	var start_pos := game.player.global_position
	Input.action_press("accelerate")
	await frames(40)
	Input.action_release("accelerate")
	check(game.player.global_position.distance_to(start_pos) > 1.0, "accelerate input drives the player scooter")
	check(game.player.speed > 1.0, "player has forward speed")

	# --- Drift: Space + steer slides, charges and awards a mini-boost ---
	check(game.sfx._streams.has("drift") and game.sfx._streams.has("drift_boost"), "skid loop and drift boost sounds loaded")
	await fresh_match()
	game.debug_place_rider(true, Vector2(-20.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	await frames(70)
	var pre_drift_speed := game.player.speed
	Input.action_press("handbrake")
	Input.action_press("steer_left")
	await frames(30)
	check(game.player.is_drifting(), "Space + steer at speed enters a drift")
	check(game.player.speed > pre_drift_speed * 0.45, "drift keeps momentum instead of braking hard (%.1f -> %.1f)" % [pre_drift_speed, game.player.speed])
	check(game.player.drift_angle > 0.08, "drifting left slides the travel direction outward")
	check(game._feel_fx.is_drift_smoke_emitting("player"), "drift emits tyre smoke")
	check(game._feel_fx.active_skid_count() > 0, "drift leaves skid marks")
	check(game.sfx.is_drift_active(), "drift starts the skid sound loop")
	await frames(30)
	check(game.player.drift_boost_charged, "long drift charges the mini-boost")
	var drift_exit_speed := game.player.speed
	Input.action_release("handbrake")
	Input.action_release("steer_left")
	await frames(2)
	check(not game.player.is_drifting(), "releasing Space ends the drift")
	check(game.player.is_drift_boosted() and game.player.drift_boost_timer > 0.5, "ending a charged drift starts the mini-boost")
	check(game.player.speed > drift_exit_speed + 1.0, "mini-boost kicks the exit speed up (%.1f -> %.1f)" % [drift_exit_speed, game.player.speed])
	check(not game._feel_fx.is_drift_smoke_emitting("player") and not game.sfx.is_drift_active(), "drift smoke and skid sound stop after release")
	Input.action_release("accelerate")

	# Short drift: no boost.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-20.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	await frames(70)
	Input.action_press("handbrake")
	Input.action_press("steer_left")
	await frames(14)
	Input.action_release("handbrake")
	Input.action_release("steer_left")
	await frames(2)
	check(not game.player.is_drift_boosted() and game.player.drift_boost_timer <= 0.0, "a short drift earns no mini-boost")
	Input.action_release("accelerate")

	# Straight handbrake still brakes hard, and reset drops drift state.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-20.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	await frames(70)
	var straight_speed := game.player.speed
	Input.action_press("handbrake")
	await frames(12)
	check(not game.player.is_drifting(), "handbrake without steering does not drift")
	check(game.player.speed < straight_speed - 2.5, "straight handbrake still brakes hard (%.1f -> %.1f)" % [straight_speed, game.player.speed])
	Input.action_release("handbrake")
	Input.action_release("accelerate")
	game.debug_place_rider(true, Vector2(-20.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	await frames(70)
	Input.action_press("handbrake")
	Input.action_press("steer_left")
	await frames(15)
	check(game.player.is_drifting(), "drift active before reset")
	game.player.reset_to_spawn()
	check(not game.player.is_drifting() and game.player.drift_angle == 0.0 and not game.player.is_drift_boosted(), "reset clears drift and boost state")
	Input.action_release("handbrake")
	Input.action_release("steer_left")
	Input.action_release("accelerate")

	# --- Restock at Momo Mahal ---
	await fresh_match()
	game.player.steamer_count = 0
	game.debug_place_rider(true, Vector2(-10.5, -10.5), 0.0)
	await frames(5)
	check(game.player.steamer_count == 0, "restock takes time (needs >= interval)")
	await frames(65) # > 1.0 s in apron; 2 steamers expected
	var after_1s := game.player.steamer_count
	check(after_1s == 2, "restock gives 1 steamer per 0.5 s (got %d after ~1 s)" % after_1s)
	await frames(100)
	check(game.player.steamer_count == 5, "restock fills to max 5 steamers")
	check(is_equal_approx(game.player_state.restock_progress, 0.0), "restock progress clears at full stack")
	# Fast pass through apron should not restock.
	await fresh_match()
	game.player.steamer_count = 1
	game.debug_place_rider(true, Vector2(-10.5, -6.0), 0.0) # inside disc, 4.5 m away -> outside
	await frames(10)
	check(game.player.steamer_count == 1, "no restock outside apron radius")

	# --- Delivery ---
	await fresh_match()
	game.debug_force_delivery(0)
	var t0: Dictionary = game.current_delivery()
	var tp: Vector3 = t0["pos"]
	game.debug_place_rider(true, Vector2(tp.x, tp.z), 0.0)
	var before_score := int(game.player_state.stats["score"])
	await frames(55) # 0.916 s > 0.85 interval -> 1 steamer
	check(int(game.player_state.stats["deliveries"]) == 1, "delivery hands over one steamer per interval")
	check(int(game.player_state.stats["score"]) == before_score + 3, "delivery scores 3 per steamer")
	check(game.player.steamer_count == 4, "delivery consumes one steamer")
	var t1: Dictionary = game.current_delivery()
	check(str(t1["id"]) != str(t0["id"]), "delivery point rotates after handover")
	check(is_equal_approx(game.delivery_timer, game.delivery_rotate_seconds), "delivery timer resets after handover")

	# --- Kick hit ---
	await fresh_match()
	# Road x=0 at z=15..25 is open. Player faces north (yaw 0): forward (0,-1),
	# left = (-1, 0).
	var ppos := Vector2(0.0, 20.0)
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(-1.7, 0.0), 0.0) # left flank
	await frames(2)
	var rival_steamers_before := game.rival.steamer_count
	var p_kicks_before := int(game.player_state.stats["kicks"])
	game.debug_press_player_action("kick_left")
	await frames(2)
	check(int(game.player_state.stats["kicks"]) == p_kicks_before + 1, "kick_left lands on rival at left flank")
	check(int(game.player_state.stats["score"]) == 1, "kick scores 1 point")
	check(game.rival.steamer_count == rival_steamers_before - 1, "kick knocks one steamer off rival")
	check(game.hit_stop_timer > 0.0, "kick triggers hit-stop")
	check(float(game.player_state.cooldowns["kick"]) > 0.0, "kick starts cooldown")
	# Invulnerable victim: immediate second kick still shoves but cannot score or steal.
	var score_before := int(game.player_state.stats["score"])
	var rs_before := game.rival.steamer_count
	game.player_state.cooldowns["kick"] = 0.0
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(-1.7, 0.0), 0.0)
	game.debug_press_player_action("kick_left")
	await frames(2)
	check(int(game.player_state.stats["score"]) == score_before, "invulnerable rival takes no score from second kick")
	check(game.rival.steamer_count == rs_before, "invulnerable rival loses no steamer")

	# --- Kick miss (wrong side) ---
	await fresh_match()
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(-1.7, 0.0), 0.0)
	game.debug_press_player_action("kick_right")
	await frames(2)
	check(int(game.player_state.stats["kicks"]) == 0, "kick_right misses rival on the left")
	check(float(game.player_state.cooldowns["kick"]) > 0.0, "missed kick still uses cooldown")

	# --- Kick behind range miss ---
	await fresh_match()
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(-4.0, 0.0), 0.0)
	game.debug_press_player_action("kick_left")
	await frames(2)
	check(int(game.player_state.stats["kicks"]) == 0, "kick out of range misses")

	# --- Throw hit ---
	await fresh_match()
	# 12 m ahead the arc has dropped back into the 2.4 m hit height.
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(0.0, -12.0), 0.0)
	await frames(2)
	var thr_before := int(game.player_state.stats["throws"])
	var hits_before := int(game.player_state.stats["momo_hits"])
	game.debug_press_player_action("throw_momo")
	await frames(2)
	check(int(game.player_state.stats["throws"]) == thr_before + 1, "throw_momo records a throw")
	check(game.player.steamer_count == 4, "throw removes one steamer from the thrower")
	check(game.get_active_projectile_count() == 1, "throw spawns a live projectile")
	await frames(50) # < 0.85 s flight ~ 11.2/16.5 = 0.68 s late in flight
	check(game.get_active_projectile_count() == 0, "thrown momo resolves within a second")
	check(int(game.player_state.stats["momo_hits"]) == hits_before + 1, "thrown momo hits rival 12 m ahead")
	check(int(game.player_state.stats["score"]) == 1, "momo hit scores 1 point")
	check(game.rival.steamer_count == 4, "momo hit knocks one steamer off rival")
	check(game.slow_mo_timer > 0.0 or game.hit_stop_timer > 0.0, "throw hit triggers big-hit feel (slow-mo / hit-stop)")

	# --- Throw with empty stack ---
	await fresh_match()
	game.player.steamer_count = 0
	game.debug_press_player_action("throw_momo")
	await frames(2)
	check(game.get_active_projectile_count() == 0, "empty stack cannot throw")
	check(float(game.player_state.cooldowns["throw"]) > 0.0, "throw input still starts cooldown when empty")

	# --- Throw miss ---
	await fresh_match()
	game.debug_place_rider(true, ppos, -PI * 0.5)
	game.debug_place_rider(false, ppos + Vector2(0.0, 9.0), -PI * 0.5)
	game.debug_press_player_action("throw_momo")
	await frames(130) # > 1.8 s life
	check(int(game.player_state.stats["momo_hits"]) == 0, "thrown momo misses rival off to the side")
	check(game.get_active_projectile_count() == 0, "missed projectile expires after its life")

	# --- Horn ---
	await fresh_match()
	game.debug_press_player_action("horn")
	await frames(2)
	check(float(game.player_state.cooldowns["horn"]) > 0.0, "horn starts cooldown")
	check(game.get_last_toast() != "", "horn shows a meme toast")

	# --- Wall crash loses a steamer ---
	await fresh_match()
	game.player.steamer_count = 5
	# Drive straight north into the boundary wall along the x=0 road.
	game.debug_place_rider(true, Vector2(0.0, -44.0), 0.0)
	Input.action_press("accelerate")
	var crashed := false
	for i in range(220):
		await physics_frame
		if game.player.steamer_count < 5:
			crashed = true
			break
	Input.action_release("accelerate")
	check(crashed, "slamming the boundary wall knocks off a steamer (steamers=%d pos=%s)" % [game.player.steamer_count, str(game.player.global_position)])

	# --- Pause / resume ---
	await fresh_match()
	var t_pause := game.time_left
	game.pause_match()
	check(game.state == Game.State.PAUSED, "pause enters PAUSED")
	await frames(30)
	check(is_equal_approx(game.time_left, t_pause), "clock frozen while paused")
	game.resume_match()
	check(game.state == Game.State.PLAYING, "resume returns to PLAYING")
	await frames(10)
	check(game.time_left < t_pause, "clock resumes after pause")

	# --- Finish & result ---
	await fresh_match("hard")
	check(is_equal_approx(game.rival.speed_scale, 1.0), "hard difficulty speed_scale applied")
	game.player_state.stats["score"] = 7
	game.rival_state.stats["score"] = 3
	game.player_state.stats["steamers_lost"] = 2
	game.rival_state.stats["steamers_lost"] = 1
	game.debug_advance_clock(500.0)
	check(game.state == Game.State.RESULT, "clock expiry finishes the match")
	var res := game.get_last_result()
	check(str(res.get("outcome", "")) == "win", "higher player score => win")
	check(int(res.get("player_score", -1)) == 7 and int(res.get("rival_score", -1)) == 3, "result carries both scores")
	check((res.get("player", {}) as Dictionary).size() >= 6, "result carries player stats")
	check(
		int((res.get("player", {}) as Dictionary).get("steamers_lost", -1)) == 2
		and int((res.get("rival", {}) as Dictionary).get("steamers_lost", -1)) == 1,
		"result carries momos dropped for both riders"
	)
	# Draw / lose outcomes
	await fresh_match()
	game.player_state.stats["score"] = 4
	game.rival_state.stats["score"] = 4
	game.debug_advance_clock(500.0)
	check(str(game.get_last_result()["outcome"]) == "draw", "equal scores => draw")
	await fresh_match()
	game.player_state.stats["score"] = 1
	game.rival_state.stats["score"] = 5
	game.debug_advance_clock(500.0)
	check(str(game.get_last_result()["outcome"]) == "lose", "lower player score => lose")

	# --- Difficulty presets ---
	game.set_difficulty("easy")
	check(game.ai.difficulty == "easy" and is_equal_approx(game.ai.speed_scale, 0.78) and is_equal_approx(game.rival.speed_scale, 0.78), "easy preset loads into AI and rival")
	game.set_difficulty("hard")
	check(game.ai.difficulty == "hard" and game.ai.restock_at == 2 and is_equal_approx(game.ai.aggression, 0.95), "hard preset loads into AI")

	# --- Restart from result ---
	await fresh_match()
	game.debug_advance_clock(500.0)
	game.start_match()
	check(game.state == Game.State.PLAYING and game.time_left > 119.0, "start_match from result resets the match")
	check(int(game.player_state.stats["score"]) == 0 and int(game.rival_state.stats["score"]) == 0, "restart resets stats")
	check(game.get_active_projectile_count() == 0, "restart clears projectiles")


	# --- Hit feedback: wobble, dust, flying momo, tip warning, float text ---
	await fresh_match()
	check(game.sfx._streams.has("creak") and game.sfx._streams.has("vip"), "creak and VIP sound streams synthesized")
	game.debug_place_rider(true, ppos, 0.0)
	game.debug_place_rider(false, ppos + Vector2(-1.7, 0.0), 0.0)
	await frames(2)
	game.debug_press_player_action("kick_left")
	await frames(2)
	check(game.rival.is_tip_warning(), "losing a steamer starts the tip warning")
	check(
		game.rival._visual.get_shown_steamer_count() == 5 and game.rival.steamer_count == 4,
		"warned top steamer stays visible until the tip warning ends"
	)
	check(game._feel_fx.active_dust_count() > 0, "hit spawns dust puffs")
	check(game._feel_fx.active_momo_count() >= 1, "hit spawns a flying momo mesh")
	var saw_lost := false
	var saw_plus := false
	for ft in game.ui._hud._float_texts:
		if str(ft.get("text", "")) == "-1 momo" and str(ft.get("anchor", "")) == "rival":
			saw_lost = true
		if str(ft.get("text", "")) == "+1" and str(ft.get("anchor", "")) == "player":
			saw_plus = true
	check(saw_lost and saw_plus, "hit shows -1 momo on victim slip and +1 on attacker slip")
	await frames(40)
	check(not game.rival.is_tip_warning(), "tip warning clears after its window")
	check(game.rival._visual.get_shown_steamer_count() == 4, "steamer stack visually drops after the warning")
	# Player as victim: HUD edge warning appears.
	await fresh_match()
	game.debug_place_rider(true, ppos, 0.0)
	await frames(1)
	game._apply_hit(game.rival_state, game.player_state, 1.0, 0.0, 5.0, "kick")
	check(game.player.is_tip_warning(), "player scooter plays tip warning before a steamer drops")
	check(float(game.build_hud_state().get("tip_warning", 0.0)) > 0.0, "HUD exposes the player tip warning edge cue")

	# --- Screen shake setting ---
	game._on_ui_shake_toggled(false)
	check(not game.shake_enabled and not game.camera.shake_enabled, "shake setting disables game + camera shake")
	var shake_before: float = game.camera._shake
	game.camera.add_shake(0.8)
	check(is_equal_approx(game.camera._shake, shake_before), "camera ignores add_shake while shake is off")
	game._on_ui_shake_toggled(true)
	game.camera.add_shake(0.8)
	check(game.camera._shake > 0.0, "camera shakes again after enabling the setting")

	# --- Comeback bonus ---
	await fresh_match()
	game.debug_force_delivery(0)
	game.player_state.stats["score"] = 0
	game.rival_state.stats["score"] = 10
	game._update_comeback_ready()
	check(game.is_comeback_ready(true) and not game.is_comeback_ready(false), "trailing player gets comeback ready")
	var cb_hud := game.build_hud_state()
	check(bool(cb_hud.get("comeback_player", false)) and str(cb_hud.get("comeback_text", "")) != "", "HUD shows comeback notice for trailing player")
	var ctp: Vector3 = game.current_delivery()["pos"]
	game.debug_place_rider(true, Vector2(ctp.x, ctp.z), 0.0)
	await frames(55)
	check(int(game.player_state.stats["deliveries"]) == 1, "comeback delivery counted")
	check(int(game.player_state.stats["score"]) == 3 + FeelConfig.COMEBACK_BONUS_POINTS, "comeback delivery earns 3 + 2 bonus")
	check(not game.is_comeback_ready(true), "comeback bonus is consumed by the next delivery")
	check(int(game.player_state.stats["score"]) < int(game.rival_state.stats["score"]), "player still trailing after the bonus")
	check(not game.is_comeback_ready(true), "comeback stays spent while still trailing")
	game.player_state.stats["score"] = 10
	game._update_comeback_ready()
	game.rival_state.stats["score"] = 12
	game._update_comeback_ready()
	check(game.is_comeback_ready(true), "comeback re-arms after catching up and trailing again")
	# Same rule for the rival.
	await fresh_match()
	game.debug_force_delivery(0)
	game.player_state.stats["score"] = 4
	game.rival_state.stats["score"] = 0
	game._update_comeback_ready()
	check(game.is_comeback_ready(false) and not game.is_comeback_ready(true), "trailing rival gets comeback ready")
	var rcbp: Vector3 = game.current_delivery()["pos"]
	game.debug_place_rider(false, Vector2(rcbp.x, rcbp.z), 0.0)
	await frames(55)
	check(int(game.rival_state.stats["score"]) == 3 + FeelConfig.COMEBACK_BONUS_POINTS, "rival comeback delivery earns 3 + 2 bonus")

	# --- Golden VIP order in the last 30 seconds ---
	await fresh_match()
	game.debug_set_time(32.0)
	await frames(2)
	check(not game.is_vip_active(), "VIP order is inactive before the final 30 s")
	game.debug_set_time(29.5)
	await frames(1)
	check(game.is_vip_active(), "VIP order activates in the final 30 s")
	var vip_hud := game.build_hud_state()
	check(
		bool(vip_hud.get("vip_active", false)) and int(vip_hud.get("vip_bonus", 0)) == FeelConfig.VIP_BONUS_POINTS,
		"HUD state carries VIP order flag and bonus"
	)
	check(
		game.ui._hud._banner_text == game.ui_text("banner.vipOrder", {"points": FeelConfig.VIP_BONUS_POINTS}),
		"VIP order shows its banner when it appears"
	)
	check(game._beacon_color.is_equal_approx(FeelConfig.VIP_COLOR), "VIP beacon turns gold")
	game.debug_force_delivery(0)
	var vtp: Vector3 = game.current_delivery()["pos"]
	game.debug_place_rider(true, Vector2(vtp.x, vtp.z), 0.0)
	await frames(55)
	check(int(game.player_state.stats["deliveries"]) == 1, "VIP delivery counted")
	check(
		int(game.player_state.stats["score"]) == 3 + FeelConfig.VIP_BONUS_POINTS,
		"VIP delivery earns 3 + 5 bonus"
	)

	# --- Fair AI: mistakes and guarded teleport ---
	await fresh_match()
	game.ai._begin_mistake()
	check(game.ai._mistake_left > 0.0, "AI starts a small mistake window")
	game.debug_place_rider(true, Vector2(0.0, 20.0), 0.0)
	game.debug_place_rider(false, Vector2(0.0, 15.0), 0.0)
	game.camera.snap()
	await frames(2)
	check(game.ai._is_in_player_view(game.rival.global_position + Vector3(0.0, 0.6, 0.0)), "rival ahead of the player is in view")
	var rival_pos_before := game.rival.global_position
	var teleported_visible: bool = game.ai._teleport_to_waypoint()
	check(not teleported_visible, "AI refuses to teleport while the rival is on screen")
	check(game.rival.global_position.distance_to(rival_pos_before) < 0.05, "blocked teleport leaves the rival in place")
	game.debug_place_rider(true, Vector2(0.0, 20.0), 0.0)
	game.debug_place_rider(false, Vector2(0.0, 46.0), 0.0)
	game.camera.snap()
	await frames(2)
	var rival_hidden_before := game.rival.global_position
	var teleported_hidden: bool = game.ai._teleport_to_waypoint()
	check(teleported_hidden, "AI may teleport when both ends are off screen")
	check(game.rival.global_position.distance_to(rival_hidden_before) > 0.5, "hidden teleport moves the rival to a waypoint")

	# --- Tutorial: first run, skip, persistence, forced replay ---
	game.debug_clear_tutorial_prefs()
	check(not game.is_tutorial_seen(), "clearing prefs resets tutorial seen flag")
	game.set_difficulty("normal")
	game.start_match("normal")
	game.debug_set_ai_paused(true)
	await frames(2)
	check(game.is_tutorial_active(), "first match starts the tutorial automatically")
	check(game.get_tutorial_step_id() == "drive", "tutorial starts on drive step")
	var tut_state := game._last_hud_state
	check(
		str(tut_state.get("prompt", "")) == game.ui_text("tutorial.drive"),
		"tutorial prompt replaces the HUD prompt with drive hint"
	)
	check(
		bool(tut_state.get("tutorial_active", false)) and str(tut_state.get("tutorial_skip", "")) != "",
		"tutorial HUD exposes the skip label"
	)
	var xev := InputEventKey.new()
	xev.keycode = KEY_X
	xev.physical_keycode = KEY_X
	xev.pressed = true
	Input.parse_input_event(xev)
	await process_frame
	await process_frame
	var xev_up := InputEventKey.new()
	xev_up.keycode = KEY_X
	xev_up.physical_keycode = KEY_X
	xev_up.pressed = false
	Input.parse_input_event(xev_up)
	await process_frame
	check(not game.is_tutorial_active(), "X key skips the tutorial")
	check(game.is_tutorial_seen(), "skipping marks tutorial seen")
	var prefs := ConfigFile.new()
	var prefs_err := prefs.load(FeelConfig.TUTORIAL_PREFS_PATH)
	check(
		prefs_err == OK
		and bool(prefs.get_value(FeelConfig.TUTORIAL_PREFS_SECTION, FeelConfig.TUTORIAL_PREFS_KEY, false)),
		"tutorial seen flag persists to user prefs"
	)
	check(
		str(game.build_hud_state().get("prompt", "")) != game.ui_text("tutorial.drive"),
		"normal HUD prompt returns after skipping the tutorial"
	)
	game.start_match()
	await frames(2)
	check(not game.is_tutorial_active(), "tutorial is not shown again on later matches")
	game.start_match(null, true)
	await frames(2)
	check(
		game.is_tutorial_active() and game.get_tutorial_step_id() == "drive",
		"forced tutorial replay starts again at the drive step"
	)
	game._tick_tutorial(FeelConfig.TUTORIAL_STEP_SECONDS + 0.05)
	check(game.get_tutorial_step_id() == "restock", "tutorial advances to restock after step time")
	check(
		str(game.build_hud_state().get("prompt", "")) == game.ui_text("tutorial.restock"),
		"tutorial prompt updates to the next step"
	)
	game._tick_tutorial(FeelConfig.TUTORIAL_STEP_SECONDS + 0.05)
	check(game.get_tutorial_step_id() == "deliver", "tutorial advances to deliver")
	game._tick_tutorial(FeelConfig.TUTORIAL_STEP_SECONDS + 0.05)
	check(game.get_tutorial_step_id() == "kick", "tutorial advances to kick")
	game._tick_tutorial(FeelConfig.TUTORIAL_STEP_SECONDS + 0.05)
	check(game.get_tutorial_step_id() == "throw", "tutorial advances to throw")
	game._tick_tutorial(FeelConfig.TUTORIAL_STEP_SECONDS + 0.05)
	check(not game.is_tutorial_active(), "tutorial ends after all five steps")
	game.debug_clear_tutorial_prefs()

	print("[rules] done, failures=", fails)
	quit(0 if fails == 0 else 1)
