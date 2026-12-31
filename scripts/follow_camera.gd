class_name FollowCamera
extends Camera3D
## Smooth chase camera with wall avoidance, impact shake and a slow orbit for
## the main menu. Framing and smoothing numbers are exported for tuning.

@export_group("Target")
## Node the camera follows (the Scooter).
@export var target_path: NodePath

@export_group("Framing")
## How far behind the scooter the camera sits (metres). Web game: 7.5.
@export var distance := 7.5
## How far above the scooter's ground origin the camera sits. Web game: 3.4.
@export var height := 3.4
## Height above the scooter's origin that the camera aims at. Web game: 1.35.
@export var look_height := 1.35
## How far ahead of the scooter the camera aims. Web game: 2.0.
@export var look_ahead := 2.0

@export_group("Smoothing")
## Higher = tighter position follow. Web game: 5.5.
@export var position_smooth := 5.5
## Higher = tighter aim follow. Web game: 8.0.
@export var target_smooth := 8.0

@export_group("Speed FOV")
## Field of view at standstill, in degrees. Web game: 60.
@export var base_fov := 60.0
## Extra degrees of FOV at top speed. Web game: 10.
@export var fov_speed_gain := 10.0
## Speed (m/s) at which the full FOV gain is reached. Web game top speed: 13.
@export var fov_reference_speed := 13.0
## Higher = faster FOV easing. Web game: 4.5.
@export var fov_smooth := 4.5

@export_group("Collision")
## When on, the camera pulls in front of walls/roofs instead of clipping through.
@export var avoid_obstacles := true
## Gap kept between the camera and an obstacle in metres.
@export var collision_margin := 0.35

@export_group("Impact Shake")
## Master camera shake switch from Settings. When off, add_shake() is ignored.
@export var shake_enabled := true
## How fast shake fades per second.
@export var shake_decay := 5.5
## Max camera offset in metres at shake amount 1.0.
@export var shake_max_offset := 0.55

@export_group("Menu Orbit")
## Radius of the slow menu fly-around around the map.
@export var menu_orbit_radius := 74.0
## Height of the menu camera above the map.
@export var menu_orbit_height := 34.0
## Orbit speed in radians per second.
@export var menu_orbit_speed := 0.09
## Point the menu orbit circles and looks at.
@export var menu_look_target := Vector3(-6.0, 3.0, -4.0)

var _target: Node3D
var _smoothed_look := Vector3.ZERO
var _snapped := false
var _menu_mode := false
var _menu_angle := 0.55
var _shake := 0.0
var _shake_time := 0.0
var _shake_offset := Vector3.ZERO


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("FollowCamera: target_path '%s' did not resolve." % target_path)
		return
	if _target.has_signal("respawned"):
		_target.connect("respawned", Callable(self, "_on_target_respawned"))
	snap()


func _process(delta: float) -> void:
	if _menu_mode:
		_update_menu_orbit(delta)
		return
	if _target == null:
		return
	if not _snapped:
		snap()
		return

	var target_pos := _target.global_position
	var back := _flat_back_direction()
	var desired_pos := target_pos + back * distance + Vector3.UP * height
	var desired_look := target_pos + Vector3.UP * look_height - back * look_ahead

	_apply_shake_offset()
	if avoid_obstacles:
		desired_pos = _avoid_walls(target_pos + Vector3.UP * look_height, desired_pos)

	var pos_weight := 1.0 - exp(-position_smooth * delta)
	var look_weight := 1.0 - exp(-target_smooth * delta)
	global_position = global_position.lerp(desired_pos, pos_weight)
	_smoothed_look = _smoothed_look.lerp(desired_look, look_weight)

	_apply_look()
	_update_fov(delta)
	_update_shake(delta)


## Jump straight to the framing behind the scooter. Also called on respawn.
func snap() -> void:
	if _target == null:
		return
	var target_pos := _target.global_position
	var back := _flat_back_direction()
	var desired_pos := target_pos + back * distance + Vector3.UP * height
	if avoid_obstacles:
		desired_pos = _avoid_walls(target_pos + Vector3.UP * look_height, desired_pos)
	global_position = desired_pos + _shake_offset
	_smoothed_look = target_pos + Vector3.UP * look_height - back * look_ahead
	_snapped = true
	fov = base_fov
	_apply_look()


## Slowly orbit the city behind the main menu title card.
func set_menu_view(enabled: bool) -> void:
	_menu_mode = enabled
	if enabled:
		_update_menu_orbit(0.0)
	else:
		snap()


func is_menu_view() -> bool:
	return _menu_mode


## Add a temporary camera shake. `amount` 0.12 for a delivery, 0.42+ for a big hit.
func add_shake(amount: float) -> void:
	if not shake_enabled:
		return
	_shake = clampf(maxf(_shake, amount), 0.0, 1.6)


## Settings toggle: when turned off, any active shake is cleared immediately.
func set_shake_enabled(enabled: bool) -> void:
	if shake_enabled == enabled:
		return
	shake_enabled = enabled
	if not shake_enabled:
		global_position -= _shake_offset
		_shake_offset = Vector3.ZERO
		_shake = 0.0


func _on_target_respawned() -> void:
	if not _menu_mode:
		snap()


func _flat_back_direction() -> Vector3:
	# Scooter forward is -Z, so local +Z points behind it.
	var back := _target.global_transform.basis.z
	back.y = 0.0
	if back.length_squared() < 0.0001:
		return Vector3.BACK
	return back.normalized()


func _update_menu_orbit(delta: float) -> void:
	_menu_angle = fmod(_menu_angle + menu_orbit_speed * delta, TAU)
	var cam_pos := Vector3(
		menu_look_target.x + cos(_menu_angle) * menu_orbit_radius,
		menu_orbit_height,
		menu_look_target.z + sin(_menu_angle) * menu_orbit_radius
	)
	global_position = cam_pos
	look_at(menu_look_target, Vector3.UP)
	fov = 58.0
	_snapped = false
	_smoothed_look = menu_look_target
	_update_shake(delta)


func _apply_look() -> void:
	if global_position.distance_squared_to(_smoothed_look) > 0.0001:
		look_at(_smoothed_look, Vector3.UP)


func _update_fov(delta: float) -> void:
	var speed := 0.0
	if _target is Scooter:
		speed = absf((_target as Scooter).speed)
	var ratio := clampf(speed / maxf(fov_reference_speed, 0.01), 0.0, 1.0)
	var target_fov := base_fov + fov_speed_gain * ratio
	fov = lerpf(fov, target_fov, 1.0 - exp(-fov_smooth * delta))


# ---------------------------------------------------------------------------
# Obstacle avoidance & shake
# ---------------------------------------------------------------------------

func _avoid_walls(from: Vector3, desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return desired
	var query := PhysicsRayQueryParameters3D.create(from, desired)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if _target is CollisionObject3D:
		query.exclude = [(_target as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return desired
	var hit_pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var safe := hit_pos + normal * collision_margin
	# Stay on the target's side of the obstruction so the rider is never hidden.
	if safe.distance_to(from) < 1.2:
		return from + (desired - from).normalized() * 1.2
	return safe


func _apply_shake_offset() -> void:
	# The stored offset is the shake from the previous frame; remove it so the
	# base position stays clean, then the new offset is added after smoothing.
	global_position -= _shake_offset
	_shake_offset = Vector3.ZERO


func _update_shake(delta: float) -> void:
	if not shake_enabled:
		if _shake_offset != Vector3.ZERO:
			global_position -= _shake_offset
			_shake_offset = Vector3.ZERO
		_shake = 0.0
		return
	_shake = maxf(_shake - _shake * shake_decay * delta - 0.02 * delta, 0.0)
	if _shake <= 0.001:
		_shake = 0.0
		_shake_offset = Vector3.ZERO
		return
	_shake_time += delta
	var amp := _shake * shake_max_offset
	_shake_offset = Vector3(
		sin(_shake_time * 61.0) * amp + sin(_shake_time * 37.0 + 1.3) * amp * 0.4,
		sin(_shake_time * 73.0 + 0.7) * amp * 0.7,
		cos(_shake_time * 53.0) * amp * 0.35
	)
	global_position += _shake_offset
