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
	game.debug_advance_clock(500.0)
	check(game.state == Game.State.RESULT, "clock expiry finishes the match")
	var res := game.get_last_result()
	check(str(res.get("outcome", "")) == "win", "higher player score => win")
	check(int(res.get("player_score", -1)) == 7 and int(res.get("rival_score", -1)) == 3, "result carries both scores")
	check((res.get("player", {}) as Dictionary).size() >= 6, "result carries player stats")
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

	print("[rules] done, failures=", fails)
	quit(0 if fails == 0 else 1)
