class_name Scooter
extends CharacterBody3D
## Arcade scooter for the grey test street.
## All driving-feel numbers are exported below so they can be tuned in the Inspector.

signal respawned
## Emitted on hard wall hits (natural steamer loss). `intensity` is 0..1.
signal crashed(intensity: float)

@export_group("Spawn")
## Where the scooter starts and returns on R. The origin is at ground contact.
@export var spawn_position := Vector3(0.0, 0.03, 20.0)
## Spawn facing in degrees. 0 faces down the street (-Z).
@export_range(-360.0, 360.0, 1.0) var spawn_yaw_degrees := 0.0

@export_group("Speed")
## Top forward speed in metres per second. Web game: 13.
@export var max_speed := 13.0
## Speed multiplier (AI difficulty uses 0.78 - 1.0). 1.0 = full player speed.
@export_range(0.3, 1.5, 0.01) var speed_scale := 1.0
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
## How fast knockback (from kicks / momo hits) fades away per second.
@export var knock_decay := 4.2
## Minimum speed lost into a wall in one frame to count as a crash.
@export var crash_speed_loss := 4.6
## Speed kept after slamming into a wall at speed.
@export_range(0.1, 1.0, 0.05) var crash_speed_keep := 0.55

@export_group("Rider & Look")
## Player-controlled scooters read the keyboard; AI scooters take inputs set by ai_driver.gd.
@export var is_player_controlled := true
## Steamer tiers carried at the start (0-5).
@export_range(0, 5, 1) var start_steamers := 5
## Scooter paint colour.
@export var body_color := Palette.BODY_RED
## Trim / scarf / stripe colour.
@export var accent_color := Palette.GOLD_BRIGHT
## Rider jacket colour.
@export var jacket_color := Color("#1f706b")
## Rider helmet colour.
@export var helmet_color := Color("#f4e6c8")
## Rider skin tone.
@export var skin_color := Color("#b97850")

## Current signed speed along the scooter's forward axis (m/s, negative = reverse).
## This is the throttle-integrated driving speed; it stays high if pushing a wall.
var speed := 0.0
## Measured forward speed along the ground from actual displacement (m/s).
## Drops to ~0 when wedged against a wall, so the AI can detect being stuck.
var ground_speed := 0.0
## Last read inputs, exposed for debugging and tests.
var throttle_input := 0.0
var steer_input := 0.0
var handbrake_input := false
## Steamers currently carried (mirrored on the visual steamer stack).
var steamer_count := 0:
	set(value):
		steamer_count = clampi(value, 0, 5)
		if _visual != null:
			_visual.set_steamer_count(steamer_count)

## Extra sideways/backward push from combat hits; decays over time.
var knock_velocity := Vector3.ZERO
## True while a match is running. Menus/pause/result set this false to freeze the scooter.
var racing := true
## When true the scooter steps itself in _physics_process (tests, previews).
## The match script turns this off and calls simulate() so it can run hit-stop and slow-mo.
var auto_simulate := true

var _visual: VehicleVisual
var _crash_cooldown := 0.0


func _ready() -> void:
	floor_snap_length = ground_snap_length
	_build_visuals()
	steamer_count = start_steamers
	reset_to_spawn()


func _unhandled_input(event: InputEvent) -> void:
	if not is_player_controlled or not racing:
		return
	if event.is_action_pressed("reset_scooter"):
		get_viewport().set_input_as_handled()
		reset_to_spawn()


func _process(delta: float) -> void:
	if _visual != null:
		_visual.update_visual(delta, speed, steer_input, throttle_input)


func _physics_process(delta: float) -> void:
	if auto_simulate:
		simulate(delta)


## Advance one driven step. Called from _physics_process when auto_simulate is on,
## or directly by the match script (so it can scale/freeze simulation time).
func simulate(delta: float) -> void:
	if not racing:
		return
	_crash_cooldown = maxf(_crash_cooldown - delta, 0.0)
	_read_input()
	_update_speed(delta)
	_update_steering(delta)
	_move(delta)

	# Safety net: if anything ever drops the scooter out of the world, respawn it.
	if global_position.y < -5.0:
		reset_to_spawn()


## Enable/disable driving physics (countdown, pause and result screens freeze the scooter).
func set_racing(active: bool) -> void:
	racing = active
	set_physics_process(active and auto_simulate)
	if not active:
		throttle_input = 0.0
		steer_input = 0.0
		handbrake_input = false
		velocity = Vector3.ZERO
		knock_velocity = Vector3.ZERO
		speed = 0.0
		ground_speed = 0.0


## Teleport back to the spawn point at rest. R calls this too.
func reset_to_spawn() -> void:
	global_position = spawn_position
	rotation = Vector3(0.0, deg_to_rad(spawn_yaw_degrees), 0.0)
	velocity = Vector3.ZERO
	knock_velocity = Vector3.ZERO
	speed = 0.0
	throttle_input = 0.0
	steer_input = 0.0
	handbrake_input = false
	reset_physics_interpolation()
	respawned.emit()


## Teleport an AI rider to a waypoint without wiping its steamers.
func teleport_to(pos: Vector2, yaw_rad: float) -> void:
	global_position = Vector3(pos.x, 0.04, pos.y)
	rotation = Vector3(0.0, yaw_rad, 0.0)
	velocity = Vector3.ZERO
	knock_velocity = Vector3.ZERO
	speed = 0.0
	ground_speed = 0.0
	throttle_input = 0.0
	steer_input = 0.0
	handbrake_input = false
	reset_physics_interpolation()


## Combat hit knockback: push the scooter along (nx, nz) at knock_speed m/s.
func apply_knock(nx: float, nz: float, knock_speed: float) -> void:
	knock_velocity += Vector3(nx, 0.0, nz) * knock_speed
	if knock_velocity.length() > 19.0:
		knock_velocity = knock_velocity.normalized() * 19.0


func play_kick(side: int) -> void:
	if _visual != null:
		_visual.play_kick(side)


func jolt_visual(strength: float = 1.0) -> void:
	if _visual != null:
		_visual.jolt(strength)


## Flash/lean the steamer stack as a pre-fall warning.
func tip_warning(duration: float = FeelConfig.TIP_WARN_SECONDS) -> void:
	if _visual != null:
		_visual.tip_warning(duration)


func is_tip_warning() -> bool:
	return _visual != null and _visual.is_tip_warning()


func tip_warning_ratio() -> float:
	return _visual.tip_warning_ratio() if _visual != null else 0.0


## Current top forward speed including speed_scale.
func current_max_speed() -> float:
	return max_speed * speed_scale


func _read_input() -> void:
	if not is_player_controlled:
		return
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
			var ratio := clampf(speed / maxf(max_speed * speed_scale, 0.01), 0.0, 1.0)
			var accel_scale := lerpf(1.0, top_speed_acceleration_scale, ratio * ratio)
			speed = move_toward(speed, max_speed * speed_scale, acceleration * accel_scale * throttle_input * delta)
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

	knock_velocity *= exp(-knock_decay * delta)
	if knock_velocity.length_squared() < 0.0004:
		knock_velocity = Vector3.ZERO
	var intended := Vector3(forward.x * speed + knock_velocity.x, 0.0, forward.z * speed + knock_velocity.z)
	velocity.x = intended.x
	velocity.z = intended.z

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	ground_speed = 0.0
	var before_x := global_position.x
	var before_z := global_position.z
	move_and_slide()
	var moved_x := global_position.x - before_x
	var moved_z := global_position.z - before_z
	ground_speed = (moved_x * forward.x + moved_z * forward.z) / maxf(delta, 0.0001)

	# Natural stack loss on hard wall hits: if the scooter lost a lot of its
	# intended speed against a wall this frame, emit crashed().
	if _crash_cooldown <= 0.0 and intended.length() > 5.0:
		var hit_wall := false
		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			if col != null and absf(col.get_normal().y) < 0.5:
				hit_wall = true
				break
		if hit_wall:
			var actual := Vector3(velocity.x, 0.0, velocity.z)
			var lost := intended.length() - actual.dot(intended.normalized())
			if lost >= crash_speed_loss:
				_crash_cooldown = 0.9
				speed *= crash_speed_keep
				crashed.emit(clampf(lost / 10.0, 0.0, 1.0))


# --- Procedural toon scooter, rider and steamer stack ------------------------

func _build_visuals() -> void:
	_visual = VehicleVisual.new()
	_visual.name = "Visual"
	_visual.body_color = body_color
	_visual.accent_color = accent_color
	_visual.jacket_color = jacket_color
	_visual.helmet_color = helmet_color
	_visual.skin_color = skin_color
	add_child(_visual)
