class_name Scooter
extends CharacterBody3D
## Arcade scooter for the grey test street.
## All driving-feel numbers are exported below so they can be tuned in the Inspector.

signal respawned

@export_group("Spawn")
## Where the scooter starts and returns on R. The origin is at ground contact.
@export var spawn_position := Vector3(0.0, 0.03, 20.0)
## Spawn facing in degrees. 0 faces down the street (-Z).
@export_range(-360.0, 360.0, 1.0) var spawn_yaw_degrees := 0.0

@export_group("Speed")
## Top forward speed in metres per second. Web game: 13.
@export var max_speed := 13.0
## Top reverse speed in metres per second. Web game: 5.
@export var reverse_max_speed := 5.0
## Forward acceleration in m/s². Web game: 4.5 (slightly livelier here).
@export var acceleration := 5.5
## Reverse acceleration in m/s². Web game: 4.2.
@export var reverse_acceleration := 4.5
## Braking when pushing against your current direction (m/s²). Web game: 9.0.
@export var brake_deceleration := 9.0
## Space handbrake deceleration (m/s²). Web game: 22.0.
@export var handbrake_deceleration := 22.0
## Slowdown with no throttle and no brake (m/s²). Web game: 1.8.
@export var coast_deceleration := 1.8
## Share of acceleration still available near top speed (0.35 = gentler top end).
@export_range(0.05, 1.0, 0.05) var top_speed_acceleration_scale := 0.35

@export_group("Steering")
## Yaw rate at full steering authority in degrees per second. Web game: ~86 deg/s.
@export var turn_rate_degrees := 105.0
## Below this speed steering eases in, so the scooter does not spin while parked.
@export var steer_full_speed := 5.0
## Steering authority starts easing off at this speed (m/s). Web game: 8.
@export var high_speed_steer_start := 8.0
## Fraction of turn rate kept at max speed. Web game: 0.55.
@export_range(0.05, 1.0, 0.05) var high_speed_steer_factor := 0.65

@export_group("Ground")
## Downward acceleration in m/s².
@export var gravity := 24.0
## How strongly the scooter sticks to the floor on slopes/steps.
@export var ground_snap_length := 0.25

## Current signed speed along the scooter's forward axis (m/s, negative = reverse).
var speed := 0.0
## Last read inputs, exposed for debugging and tests.
var throttle_input := 0.0
var steer_input := 0.0
var handbrake_input := false

var _visual_root: Node3D


func _ready() -> void:
	floor_snap_length = ground_snap_length
	_build_visuals()
	reset_to_spawn()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_scooter"):
		get_viewport().set_input_as_handled()
		reset_to_spawn()


func _physics_process(delta: float) -> void:
	_read_input()
	_update_speed(delta)
	_update_steering(delta)
	_move(delta)

	# Safety net: if anything ever drops the scooter out of the world, respawn it.
	if global_position.y < -5.0:
		reset_to_spawn()


## Teleport back to the spawn point at rest. R calls this too.
func reset_to_spawn() -> void:
	global_position = spawn_position
	rotation = Vector3(0.0, deg_to_rad(spawn_yaw_degrees), 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	throttle_input = 0.0
	steer_input = 0.0
	handbrake_input = false
	reset_physics_interpolation()
	respawned.emit()


func _read_input() -> void:
	# W / Up = forward, S / Down = brake then reverse.
	throttle_input = Input.get_axis("brake_reverse", "accelerate")
	# A / Left = left, D / Right = right. Positive steer_input means right.
	steer_input = Input.get_axis("steer_left", "steer_right")
	handbrake_input = Input.is_action_pressed("handbrake")


func _update_speed(delta: float) -> void:
	if handbrake_input:
		speed = move_toward(speed, 0.0, handbrake_deceleration * delta)
		return

	if throttle_input > 0.01:
		if speed < 0.0:
			# Still rolling backwards: W brakes before it drives forward.
			speed = move_toward(speed, 0.0, brake_deceleration * delta)
		else:
			var ratio := clampf(speed / maxf(max_speed, 0.01), 0.0, 1.0)
			var accel_scale := lerpf(1.0, top_speed_acceleration_scale, ratio * ratio)
			speed = move_toward(speed, max_speed, acceleration * accel_scale * throttle_input * delta)
	elif throttle_input < -0.01:
		if speed > 0.0:
			# Still rolling forwards: S / Down brakes before it reverses.
			speed = move_toward(speed, 0.0, brake_deceleration * delta)
		else:
			var ratio := clampf(-speed / maxf(reverse_max_speed, 0.01), 0.0, 1.0)
			var accel_scale := lerpf(1.0, top_speed_acceleration_scale, ratio * ratio)
			speed = move_toward(speed, -reverse_max_speed, reverse_acceleration * accel_scale * -throttle_input * delta)
	else:
		speed = move_toward(speed, 0.0, coast_deceleration * delta)


func _update_steering(delta: float) -> void:
	var abs_speed := absf(speed)
	if abs_speed < 0.05 or absf(steer_input) < 0.01:
		return

	# Ease steering in from standstill; full authority from steer_full_speed up.
	var speed_authority := clampf(abs_speed / maxf(steer_full_speed, 0.01), 0.0, 1.0)
	# Ease steering off again above high_speed_steer_start.
	var high_speed_blend := smoothstep(
		high_speed_steer_start,
		maxf(max_speed, high_speed_steer_start + 0.01),
		abs_speed
	)
	var turn_rate := deg_to_rad(turn_rate_degrees) * lerpf(1.0, high_speed_steer_factor, high_speed_blend)
	# Forward is -Z, so a right turn (positive steer) is a negative Y rotation.
	# In reverse the sign flips so the scooter backs toward the way you steer.
	rotation.y -= steer_input * turn_rate * speed_authority * signf(speed) * delta


func _move(delta: float) -> void:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized()

	velocity.x = forward.x * speed
	velocity.z = forward.z * speed

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()


# --- Placeholder scooter model (original low-poly boxes/cylinders) ----------

func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)

	var body_mat := _make_material(Color("#d94f3d"), 0.65)
	var deck_mat := _make_material(Color("#3a3f47"), 0.8)
	var seat_mat := _make_material(Color("#3b2d26"), 0.85)
	var metal_mat := _make_material(Color("#9aa1a8"), 0.45)
	var tire_mat := _make_material(Color("#24262b"), 0.9)
	var hub_mat := _make_material(Color("#b8bec6"), 0.5)
	var headlight_mat := _make_emissive_material(Color("#ffe08a"), 1.4)
	var taillight_mat := _make_emissive_material(Color("#ff5a3c"), 0.9)

	_add_box("Deck", Vector3(0.42, 0.10, 1.12), Vector3(0.0, 0.30, 0.02), deck_mat)
	_add_box("Body", Vector3(0.48, 0.34, 0.74), Vector3(0.0, 0.52, 0.22), body_mat)
	_add_box("Seat", Vector3(0.42, 0.10, 0.62), Vector3(0.0, 0.74, 0.24), seat_mat)
	_add_box("FrontShield", Vector3(0.46, 0.56, 0.16), Vector3(0.0, 0.64, -0.52), body_mat)
	_add_box("SteeringColumn", Vector3(0.10, 0.42, 0.10), Vector3(0.0, 0.86, -0.58), metal_mat, Vector3(-12.0, 0.0, 0.0))
	_add_box("Handlebar", Vector3(0.76, 0.07, 0.07), Vector3(0.0, 1.06, -0.62), metal_mat)
	_add_box("Headlight", Vector3(0.20, 0.14, 0.06), Vector3(0.0, 0.92, -0.62), headlight_mat)
	_add_box("TailLight", Vector3(0.20, 0.08, 0.05), Vector3(0.0, 0.62, 0.60), taillight_mat)
	_add_wheel("FrontWheel", Vector3(0.0, 0.28, -0.62), tire_mat, hub_mat)
	_add_wheel("RearWheel", Vector3(0.0, 0.28, 0.60), tire_mat, hub_mat)


func _add_box(node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_degrees := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation_degrees = rot_degrees
	_visual_root.add_child(instance)


func _add_wheel(node_name: String, pos: Vector3, tire_mat: Material, hub_mat: Material) -> void:
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = 0.28
	tire_mesh.bottom_radius = 0.28
	tire_mesh.height = 0.16
	tire_mesh.radial_segments = 16
	var tire := MeshInstance3D.new()
	tire.name = node_name
	tire.mesh = tire_mesh
	tire.material_override = tire_mat
	tire.position = pos
	tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_visual_root.add_child(tire)

	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.13
	hub_mesh.bottom_radius = 0.13
	hub_mesh.height = 0.18
	hub_mesh.radial_segments = 12
	var hub := MeshInstance3D.new()
	hub.name = node_name + "Hub"
	hub.mesh = hub_mesh
	hub.material_override = hub_mat
	hub.position = pos
	hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_visual_root.add_child(hub)


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	return material


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := _make_material(color, 0.4)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
