extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var failed := 0
	for diff in ["easy", "normal", "hard"]:
		var game: Game = scene.instantiate() as Game
		root.add_child(game)
		await process_frame
		game.debug_set_tutorial_seen(true)
		game.start_match(diff)
		var finished := []
		game.match_finished.connect(func(r: Dictionary) -> void: finished.append(r))
		var frames := 0
		var had_toast := false
		game.toast_shown.connect(func(_t: String) -> void: had_toast = true)
		while game.state == Game.State.PLAYING and frames < 60 * 125:
			await physics_frame
			frames += 1
		var res := game.get_last_result()
		var rival := res.get("rival", {}) as Dictionary
		var player := res.get("player", {}) as Dictionary
		print("[full %s] frames=%d state=%d time_left=%.2f outcome=%s p=%s r=%s finished_signal=%d toast=%s" % [
			diff, frames, game.state, game.time_left, res.get("outcome", "?"),
			str(player), str(rival), finished.size(), str(had_toast)])
		if game.state != Game.State.RESULT or frames >= 60 * 125:
			failed += 1
			print("[FAIL] match did not finish at 120 s for ", diff)
		if int(rival.get("deliveries", 0)) + int(rival.get("kicks", 0)) < 1:
			failed += 1
			print("[FAIL] rival did nothing for ", diff)
		if finished.size() != 1:
			failed += 1
			print("[FAIL] match_finished signal count = ", finished.size())
		game.debug_clear_tutorial_prefs()
		game.queue_free()
		await process_frame
	print("[full] done failures=", failed)
	quit(0 if failed == 0 else 1)
