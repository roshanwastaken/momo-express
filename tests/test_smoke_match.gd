extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var game: Game = scene.instantiate() as Game
	root.add_child(game)
	await process_frame
	game.debug_set_tutorial_seen(true)
	await physics_frame
	print("[smoke] state=", game.state, " player=", game.player != null, " rival=", game.rival != null)
	game.start_match()
	await physics_frame
	print("[smoke] after start state=", game.state, " time=", game.time_left, " delivery=", game.current_delivery()["id"])
	var t0 := Time.get_ticks_msec()
	for i in range(300):
		await physics_frame
	var elapsed_ms := Time.get_ticks_msec() - t0
	print("[smoke] 300 physics frames in ", elapsed_ms, " ms; time_left=", snappedf(game.time_left, 0.01), " rival_pos=", game.rival.global_position)
	Input.action_press("accelerate")
	for i in range(120):
		await physics_frame
	Input.action_release("accelerate")
	print("[smoke] player after throttle pos=", game.player.global_position, " speed=", snappedf(game.player.speed, 0.01), " rival_pos=", game.rival.global_position)
	game.debug_clear_tutorial_prefs()
	quit()
