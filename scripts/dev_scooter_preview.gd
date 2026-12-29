extends Node3D
## Dev-only close-up of the procedural scooter/rider/steamer visuals in the real world lighting.
## Usage: SC_VIEW=front|rear|side|stack|ai|drive godot --path . scenes/dev_scooter_preview.tscn

func _ready() -> void:
	var world := Node3D.new()
	world.set_script(WorldBuilder)
	add_child(world)

	var scooter_scene: PackedScene = load("res://scenes/scooter.tscn")
	var hero := scooter_scene.instantiate() as Scooter
	hero.set("spawn_position", Vector3(-8.2, 0.04, -7.0))
	hero.set("spawn_yaw_degrees", 40.0)
	hero.set("start_steamers", 5)
	add_child(hero)

	var rival := scooter_scene.instantiate() as Scooter
	rival.name = "Rival"
	rival.set("is_player_controlled", false)
	rival.set("spawn_position", Vector3(-9.9, 0.04, -5.4))
	rival.set("spawn_yaw_degrees", 40.0)
	rival.set("start_steamers", 3)
	rival.set("body_color", Palette.BODY_TEAL)
	rival.set("accent_color", Color("#ffd56b"))
	rival.set("jacket_color", Color("#b9483c"))
	rival.set("helmet_color", Color("#2f3a4c"))
	add_child(rival)

	var cam := Camera3D.new()
	cam.current = true
	cam.fov = 46.0
	cam.near = 0.05
	add_child(cam)
	var view := OS.get_environment("SC_VIEW")
	if view == "":
		view = "front"
	var yaw := deg_to_rad(40.0)
	var base := hero.global_position
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var cam_pos := base
	var look := base + Vector3(0.0, 0.85, 0.0)
	match view:
		"front":
			cam_pos = base + fwd * 3.4 + right * 1.4 + Vector3(0.0, 1.45, 0.0)
			look = base + Vector3(0.0, 0.82, 0.0) + fwd * 0.2
		"rear":
			cam_pos = base - fwd * 3.3 - right * 1.3 + Vector3(0.0, 1.7, 0.0)
			look = base + Vector3(0.0, 0.9, 0.0) - fwd * 0.2
		"side":
			cam_pos = base + right * 3.6 + fwd * 0.3 + Vector3(0.0, 1.25, 0.0)
			look = base + Vector3(0.0, 0.86, 0.0)
		"stack":
			cam_pos = base - fwd * 1.9 - right * 0.8 + Vector3(0.0, 1.85, 0.0)
			look = base + Vector3(0.0, 1.25, 0.0) - fwd * 0.4
		"ai":
			cam_pos = base + fwd * 2.4 - right * 2.9 + Vector3(0.0, 1.5, 0.0)
			look = (base + rival.global_position) * 0.5 + Vector3(0.0, 0.85, 0.0)
			cam.fov = 50.0
		"chase":
			cam.fov = 60.0
			cam_pos = base - fwd * 7.5 + Vector3(0.0, 3.4, 0.0)
			look = base + Vector3(0.0, 1.35, 0.0) + fwd * 2.0
	cam.look_at_from_position(cam_pos, look, Vector3.UP)
	if view == "drive":
		# let player input drive: used with simulated input in tests
		pass
