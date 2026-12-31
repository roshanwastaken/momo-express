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

func camera_overlap_count() -> int:
	# Query the building/camera-occluder layer around the camera position.
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, game.camera.global_position)
	query.collision_mask = FollowCamera.OCCLUDER_LAYER_MASK
	query.collide_with_bodies = true
	return game.get_world_3d().direct_space_state.intersect_shape(query, 4).size()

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

	# --- Camera collision & building fade ---
	await fresh_match()
	var occluders := get_nodes_in_group("camera_occluder")
	check(occluders.size() > 20, "city buildings register as camera occluders (%d)" % occluders.size())
	var gully_e0: Node3D = null
	for o in occluders:
		if str(o.name).begins_with("House_GullyE0"):
			gully_e0 = o as Node3D
			break
	check(gully_e0 != null, "gully test house is present")
	if gully_e0 != null:
		check((gully_e0.collision_layer & 1) != 0 and (gully_e0.collision_layer & 2) != 0, "occluder stays solid on layer 1 and adds camera layer 2")

	# Player in the narrow gully with the camera boom pointing into the east house.
	game.debug_place_rider(true, Vector2(-17.75, 11.0), PI * 0.5)
	game.camera.snap()
	await frames(30)
	var player_pos := game.player.global_position
	var cam_pos := game.camera.global_position
	var flat_cam_dist := Vector2(cam_pos.x - player_pos.x, cam_pos.z - player_pos.z).length()
	check(game.camera.get_occlusion_fraction() < 0.85, "camera pulls in when a building blocks the boom (fraction %.2f)" % game.camera.get_occlusion_fraction())
	check(flat_cam_dist < game.camera.distance - 1.5, "pulled-in camera sits closer behind the rider (%.2f m)" % flat_cam_dist)
	check(camera_overlap_count() == 0, "camera stays outside the wall in the narrow gully")
	check(game.camera.is_node_faded(gully_e0), "blocking house fades while the camera is pulled in")
	check(absf(game.camera.get_fade_alpha(gully_e0) - game.camera.fade_alpha) < 0.05, "fade alpha eases to the configured ghost alpha")
	var gully_mesh := gully_e0.get_node_or_null("HouseMesh") as MeshInstance3D if gully_e0 != null else null
	var ghost_mat: Material = gully_mesh.get_surface_override_material(0) if gully_mesh != null else null
	var ghost_standard := ghost_mat as StandardMaterial3D
	check(
		ghost_standard != null
		and ghost_standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and ghost_standard.albedo_color.a < 0.5,
		"faded house uses an alpha-blended ghost material"
	)

	# Spin through 8 yaw angles at two tight spots: the camera must never overlap a wall.
	var overlap_total := 0
	for spot in [Vector2(-17.75, 11.0), Vector2(-17.75, 13.0)]:
		for a in range(8):
			game.debug_place_rider(true, spot, TAU * float(a) / 8.0)
			await frames(5)
			overlap_total += camera_overlap_count()
	check(overlap_total == 0, "camera never sits inside walls through a tight gully/corner sweep")

	game.debug_place_rider(true, Vector2(-17.75, 13.0), PI * 0.5)
	game.camera.snap()
	check(camera_overlap_count() == 0 and game.camera.get_occlusion_fraction() < 1.0, "snap in a tight corner clamps the camera in front of the wall")
	await frames(2)
	check(camera_overlap_count() == 0, "camera stays outside the wall after snapping in a corner")

	# Open road: camera eases back out and the faded house returns to solid.
	game.debug_place_rider(true, Vector2(-30.0, 0.0), -PI * 0.5)
	await frames(140)
	check(game.camera.get_occlusion_fraction() > 0.98, "camera eases back out once the view is clear")
	check(game.camera.get_active_fade_count() == 0 and not game.camera.is_node_faded(gully_e0), "building fades back to solid after the view clears")
	var restored_override: Material = gully_mesh.get_surface_override_material(0) if gully_mesh != null else null
	check(restored_override == null, "fade restore removes the temporary material override")
	check(camera_overlap_count() == 0, "camera is clear on the open road")

	# Outer boundary wall (WorldColliders) blocks the camera without fading.
	game.debug_place_rider(true, Vector2(70.0, 0.0), PI * 0.5)
	game.camera.snap()
	await frames(5)
	check(game.camera.get_occlusion_fraction() < 0.9, "camera pulls in at the outer boundary wall")
	check(camera_overlap_count() == 0, "camera stays inside the boundary wall")
	check(game.camera.get_active_fade_count() == 0, "boundary wall stops the camera without creating a fade state")
	game.debug_place_rider(true, Vector2(-30.0, 0.0), -PI * 0.5)
	game.camera.snap()
	await frames(5)

	# Menu orbit / leaving menu still snap cleanly, and shake still moves the camera.
	game.camera.set_menu_view(true)
	await frames(2)
	check(game.camera.is_menu_view(), "menu orbit mode still works")
	game.camera.set_menu_view(false)
	await frames(2)
	check(not game.camera.is_menu_view() and camera_overlap_count() == 0, "leaving menu orbit snaps back to a safe chase view")
	game.camera.set_shake_enabled(true)
	game.camera.add_shake(0.8)
	await frames(2)
	check(game.camera._shake_offset.length() > 0.01, "camera shake still offsets the view position")
	game.camera.set_shake_enabled(false)
	game.camera.set_shake_enabled(true)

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

	# --- Nitro canisters & boost meter ---
	game.debug_set_tutorial_seen(true)
	var game_actions := [
		"accelerate", "brake_reverse", "steer_left", "steer_right",
		"handbrake", "kick_left", "kick_right", "throw_momo", "horn", "boost",
		"reset_scooter", "pause_game",
	]
	var boost_events := InputMap.action_get_events("boost")
	check(InputMap.has_action("boost") and boost_events.size() >= 3, "boost action exists with keyboard + gamepad bindings")
	var boost_has_key := false
	var boost_has_joy_btn := false
	var boost_has_joy_axis := false
	for ev in boost_events:
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_SHIFT:
			boost_has_key = true
		elif ev is InputEventJoypadButton:
			boost_has_joy_btn = true
		elif ev is InputEventJoypadMotion:
			boost_has_joy_axis = true
	check(boost_has_key and boost_has_joy_btn and boost_has_joy_axis, "boost is bound to Shift, a gamepad button and a gamepad axis")
	var all_device_free := true
	var all_have_gamepad := true
	for action in game_actions:
		if not InputMap.has_action(action):
			all_device_free = false
			continue
		var evs := InputMap.action_get_events(action)
		var has_pad := false
		for ev in evs:
			if ev.device != -1:
				all_device_free = false
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
		if not has_pad:
			all_have_gamepad = false
	check(all_device_free, "every gameplay input event keeps device -1")
	check(all_have_gamepad, "every gameplay action has a gamepad binding")

	# Canister layout: more in risky gullies than on main roads, all clear of walls.
	await fresh_match()
	check(game.canisters != null and game.canisters.total_count() == MapData.CANISTER_SPOTS.size(), "canister field builds every MapData spot (%d)" % game.canisters.total_count())
	var risky_count := game.canisters.count_active(true)
	var main_count := game.canisters.count_active(false) - risky_count
	check(risky_count > main_count and main_count > 0, "risky lanes carry more canisters than main roads (%d vs %d)" % [risky_count, main_count])
	var blocked_spots: Array[String] = []
	var probe := SphereShape3D.new()
	probe.radius = 0.45
	for spot in MapData.CANISTER_SPOTS:
		var sp: Vector3 = spot["pos"]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.transform = Transform3D(Basis.IDENTITY, sp + Vector3(0.0, 0.9, 0.0))
		q.collision_mask = 1
		q.collide_with_bodies = true
		if not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty():
			blocked_spots.append(str(spot["id"]))
	check(blocked_spots.is_empty(), "every canister spot is clear of walls (%s)" % ", ".join(blocked_spots))

	# Hinglish strings + sounds for the boost feature.
	check(game.ui_text("hud.boost") != "hud.boost" and game.ui_text("hud.map") != "hud.map", "boost and map labels come from hinglish.json")
	check(game.ui_text("hud.floatBoost", {"n": 45}).contains("45"), "float boost string fills in the amount")
	check(game.meme_text("canister") != "" and game.meme_text("boost") != "", "canister and boost meme lines load")
	check(game.sfx._streams.has("boost") and game.sfx._streams.has("canister"), "boost and canister sounds are synthesized")

	# Pickup: riding through a canister refills the meter, hides it and toasts.
	await fresh_match()
	check(is_zero_approx(game.player.boost_meter), "new match starts with an empty boost meter")
	var pick_id := "road_north"
	var pick_pos: Vector2 = game.canisters.spot_pos(pick_id)
	game.debug_place_rider(true, pick_pos, 0.0)
	await frames(3)
	check(is_equal_approx(game.player.boost_meter, FeelConfig.CANISTER_REFILL), "canister pickup refills the meter by %d" % int(FeelConfig.CANISTER_REFILL))
	check(int(game.player_state.stats["canisters"]) == 1, "pickup counts on the player stats")
	check(not game.canisters.is_spot_active(pick_id), "collected canister disappears")
	check(game.canisters.respawn_left(pick_id) > FeelConfig.CANISTER_RESPAWN_SECONDS - 1.0, "collected canister starts its respawn timer")
	var hud_toast := str(game.ui._hud._toast_text)
	check(hud_toast != "" and (game._memes.get("canister", []) as Array).has(hud_toast), "pickup shows a Hinglish canister toast")
	var float_spawned := false
	for ft in game.ui._hud._float_texts:
		if ft is Dictionary and str((ft as Dictionary).get("text", "")).begins_with("+"):
			float_spawned = true
	check(float_spawned, "pickup spawns a floating boost number")
	var can_node := game.canisters.get_node_or_null("Canister_" + pick_id) as Node3D
	check(can_node != null and not can_node.visible, "collected canister mesh is hidden")

	# Proximity only, vertical tolerance, full meter refusal and partial cap.
	await fresh_match()
	var near_id := "road_west"
	var near_pos: Vector2 = game.canisters.spot_pos(near_id)
	game.debug_place_rider(true, near_pos + Vector2(3.0, 0.0), 0.0)
	await frames(3)
	check(is_zero_approx(game.player.boost_meter) and game.canisters.is_spot_active(near_id), "canister needs proximity to pick up")
	check(game.canisters.collect_at(Vector3(near_pos.x, 12.0, near_pos.y), 0.0).is_empty(), "canister ignores riders far above or below (y tolerance)")
	check(game.canisters.is_spot_active(near_id), "failed y check leaves the canister active")
	check(game.canisters.collect_at(Vector3(near_pos.x, 0.0, near_pos.y), FeelConfig.BOOST_MAX).is_empty(), "collect_at refuses when the meter is full")
	game.player.add_boost(FeelConfig.BOOST_MAX)
	game.debug_place_rider(true, near_pos, 0.0)
	await frames(3)
	check(is_equal_approx(game.player.boost_meter, FeelConfig.BOOST_MAX) and int(game.player_state.stats["canisters"]) == 0, "full meter leaves the canister untouched")
	await fresh_match()
	game.player.add_boost(80.0)
	game.debug_place_rider(true, game.canisters.spot_pos("gully_w_mid"), 0.0)
	await frames(3)
	check(is_equal_approx(game.player.boost_meter, FeelConfig.BOOST_MAX), "partial pickup caps the meter at BOOST_MAX")
	check(int(game.player_state.stats["canisters"]) == 1, "partial pickup still counts")

	# Respawn timer + reset_all.
	await fresh_match()
	var rp_id := "gully_e_mid"
	game.debug_place_rider(true, game.canisters.spot_pos(rp_id), 0.0)
	await frames(3)
	check(not game.canisters.is_spot_active(rp_id), "canister offline after pickup")
	game.debug_place_rider(true, Vector2(-20.0, 0.0), -PI * 0.5)
	game.player.clear_boost()
	await frames(1)
	game.canisters.step(FeelConfig.CANISTER_RESPAWN_SECONDS - 2.0)
	check(not game.canisters.is_spot_active(rp_id), "canister stays offline before the respawn time")
	game.canisters.step(2.1)
	check(game.canisters.is_spot_active(rp_id), "canister respawns after %d s" % int(FeelConfig.CANISTER_RESPAWN_SECONDS))
	check(game.canisters.hud_snapshots().size() == game.canisters.total_count(), "HUD snapshots include respawning canisters")
	game.canisters.collect_at(Vector3(near_pos.x, 0.0, near_pos.y), 0.0)
	game.canisters.reset_all()
	check(game.canisters.count_active(false) == game.canisters.total_count(), "reset_all reactivates every canister")

	# HUD state carries boost + minimap keys and keeps the existing keys.
	await fresh_match()
	var hud_state := game.build_hud_state()
	var hud_keys_ok := (
		hud_state.has("boost_meter")
		and hud_state.has("boost_max")
		and hud_state.has("boost_active")
		and hud_state.has("rival_boost_meter")
		and hud_state.has("rival_boost_active")
		and hud_state.has("map_half_x")
		and hud_state.has("map_half_z")
		and hud_state.has("canisters")
	)
	check(hud_keys_ok, "HUD state carries boost + minimap keys")
	check(
		is_equal_approx(float(hud_state.get("boost_max", 0.0)), FeelConfig.BOOST_MAX)
		and float(hud_state.get("map_half_x", 0.0)) > 0.0
		and float(hud_state.get("map_half_z", 0.0)) > 0.0,
		"HUD boost max and minimap bounds are filled"
	)
	var snap: Array = hud_state.get("canisters", [])
	var snap_ok := snap.size() == game.canisters.total_count()
	for entry in snap:
		if entry is Dictionary:
			var e := entry as Dictionary
			snap_ok = snap_ok and e.has("id") and e.has("pos") and e.has("active") and e.has("risky") and (e["pos"] is Vector2)
		else:
			snap_ok = false
	check(snap_ok, "HUD canister snapshots carry id/pos/active/risky for the minimap")
	check(
		hud_state.has("player_score") and hud_state.has("time_left") and hud_state.has("delivery_pos") and hud_state.has("prompt"),
		"existing HUD state keys remain (additive change)"
	)

	# Shift boost: hold drains the meter, raises speed and counts a boost.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	await frames(60)
	var plain_speed := game.player.speed
	Input.action_release("accelerate")

	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(60.0)
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(60)
	check(game.player.is_boosting(), "holding Shift fires the nitro boost")
	check(game.player.boost_meter < 42.0 and game.player.boost_meter > 10.0, "holding Shift drains the meter (%.1f left)" % game.player.boost_meter)
	check(game.player.speed > plain_speed + 1.0, "nitro boost raises speed (%.1f vs %.1f)" % [game.player.speed, plain_speed])
	check(int(game.player_state.stats.get("boosts", 0)) == 1, "boost activation counts on the stats")
	var boost_toast := str(game.ui._hud._toast_text)
	check(boost_toast != "" and (game._memes.get("boost", []) as Array).has(boost_toast), "first boost shows a Hinglish boost meme")
	Input.action_release("boost")
	Input.action_release("accelerate")
	var meter_at_release := game.player.boost_meter
	await frames(2)
	check(not game.player.is_boosting(), "releasing Shift stops the boost")
	await frames(20)
	check(is_equal_approx(game.player.boost_meter, meter_at_release), "meter stops draining once Shift is released")

	# Empty meter: no boost, same speed as plain riding.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(60)
	check(not game.player.is_boosting() and is_zero_approx(game.player.boost_meter), "empty meter gives no boost")
	check(absf(game.player.speed - plain_speed) < 0.25, "empty meter speed matches plain riding")
	check(int(game.player_state.stats.get("boosts", 0)) == 0, "empty meter never counts a boost")
	Input.action_release("boost")
	Input.action_release("accelerate")

	# Running dry stops the boost by itself.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(6.0)
	Input.action_press("accelerate")
	await frames(15)
	Input.action_press("boost")
	await frames(30)
	check(is_zero_approx(game.player.boost_meter), "holding boost empties the meter")
	check(not game.player.is_boosting(), "boost stops when the meter runs dry")
	check(int(game.player_state.stats.get("boosts", 0)) == 1, "short burst still counted one boost")
	Input.action_release("boost")
	Input.action_release("accelerate")

	# Drift mini-boost stays separate and stacks on top of nitro.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(100.0)
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(150)
	var boost_only_speed := game.player.speed
	Input.action_release("boost")
	Input.action_release("accelerate")

	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(100.0)
	game.player.drift_boost_timer = 12.0
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(150)
	check(game.player.is_drift_boosted() and game.player.is_boosting(), "drift mini-boost and nitro boost run together")
	check(game.player.speed > boost_only_speed + 0.35, "drift mini-boost stacks extra speed on top of nitro (%.1f vs %.1f)" % [game.player.speed, boost_only_speed])
	Input.action_release("boost")
	Input.action_release("accelerate")

	# Cap check: the same boost impulse reaches a higher top speed while the
	# drift mini-boost is still running.
	var nitro_cap := game.player.max_speed * game.player.speed_scale + FeelConfig.BOOST_EXTRA_SPEED
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(100.0)
	game.player.speed = nitro_cap
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(2)
	var boost_only_cap_speed := game.player.speed
	check(boost_only_cap_speed <= nitro_cap + 0.2, "nitro alone tops out at the boost cap (%.2f)" % boost_only_cap_speed)
	Input.action_release("boost")
	Input.action_release("accelerate")

	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(100.0)
	game.player.drift_boost_timer = 12.0
	game.player.speed = nitro_cap
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(2)
	check(game.player.speed > boost_only_cap_speed + 1.0, "drift mini-boost lifts the nitro top-speed cap (%.2f vs %.2f)" % [game.player.speed, boost_only_cap_speed])
	Input.action_release("boost")
	Input.action_release("accelerate")

	# Pause keeps the meter but drops the held boost; menu/restart clear it.
	await fresh_match()
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.player.add_boost(70.0)
	Input.action_press("accelerate")
	Input.action_press("boost")
	await frames(30)
	check(game.player.is_boosting(), "boosting before pause")
	game.pause_match()
	await frames(2)
	check(not game.player.is_boosting() and not game.player.boost_input, "pause stops an active boost")
	check(game.player.boost_meter > 0.0, "pause keeps the stored boost meter")
	Input.action_release("boost")
	Input.action_release("accelerate")
	game.resume_match()
	await frames(2)
	check(game.player.boost_meter > 0.0 and not game.player.is_boosting(), "resume keeps the meter without auto-boosting")
	game.go_to_menu()
	await frames(2)
	check(is_zero_approx(game.player.boost_meter) and game.canisters.count_active(false) == game.canisters.total_count(), "returning to menu clears the meter and refills canisters")
	await fresh_match()
	game.player.add_boost(80.0)
	game.canisters.collect_at(Vector3(0.0, 0.0, -39.0), 0.0)
	game.start_match()
	game.debug_set_ai_paused(true)
	await frames(2)
	check(is_zero_approx(game.player.boost_meter) and int(game.player_state.stats.get("canisters", -1)) == 0, "restart clears the boost meter and stats")
	check(game.canisters.count_active(false) == game.canisters.total_count(), "restart brings every canister back")

	# AI detour picker: only on-the-way canisters when low on boost.
	await fresh_match("normal")
	var dgate: Dictionary = MapData.DELIVERY_POINTS[2]
	var dpos := Vector2(dgate["pos"].x, dgate["pos"].z)
	var from_pos := Vector2(0.0, -30.0)
	var dist_delivery := from_pos.distance_to(dpos)
	var test_cans := [{"id": "c1", "pos": Vector2(12.0, -30.0), "risky": false}]
	game.ai.canister_detour_radius = 14.0
	game.ai.canister_seek_meter = 65.0
	game.ai.canister_detour_extra = 9.0
	check(game.ai._pick_canister_detour(from_pos, test_cans, 0.0, dpos, dist_delivery).is_empty(), "AI skips a canister that adds too much distance to the delivery")
	game.ai.canister_detour_extra = 25.0
	var on_way: Dictionary = game.ai._pick_canister_detour(from_pos, test_cans, 0.0, dpos, dist_delivery)
	check(not on_way.is_empty() and str(on_way.get("id", "")) == "c1", "AI picks a canister within its detour budget when low on meter")
	check(game.ai._pick_canister_detour(from_pos, test_cans, 80.0, dpos, dist_delivery).is_empty(), "AI ignores canisters when its meter is already high enough")
	game.ai.canister_detour_extra = 9.0

	# AI live: detours onto a canister ahead, picks it up and spends the nitro.
	await fresh_match("normal")
	game.debug_force_delivery(2)
	game.debug_place_rider(true, Vector2(-60.0, 0.0), -PI * 0.5)
	game.debug_place_rider(false, Vector2(0.0, -35.0), 0.0)
	game.rival.clear_boost()
	game.debug_set_ai_paused(false)
	var ai_canister := false
	var ai_boost := false
	for i in range(420):
		await physics_frame
		if int(game.rival_state.stats.get("canisters", 0)) >= 1:
			ai_canister = true
		if int(game.rival_state.stats.get("boosts", 0)) >= 1:
			ai_boost = true
		if ai_canister and ai_boost:
			break
	game.debug_set_ai_paused(true)
	check(ai_canister, "AI rider detours to collect a canister (canisters=%d)" % int(game.rival_state.stats.get("canisters", 0)))
	check(ai_boost, "AI rider spends collected nitro boost (boosts=%d)" % int(game.rival_state.stats.get("boosts", 0)))
	check(game.rival.boost_meter < FeelConfig.CANISTER_REFILL, "AI boost drains its refilled meter")

	game.go_to_menu()
	await frames(2)
	game.debug_clear_tutorial_prefs()

	print("[rules] done, failures=", fails)
	quit(0 if fails == 0 else 1)
