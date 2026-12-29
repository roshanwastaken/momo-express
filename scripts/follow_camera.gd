class_name FollowCamera
extends Camera3D
## Smooth chase camera. Framing and smoothing numbers are exported for tuning.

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

var _target: Node3D
var _smoothed_look := Vector3.ZERO
var _snapped := false


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("FollowCamera: target_path '%s' did not resolve." % target_path)
		return
	if _target.has_signal("respawned"):
		_target.connect("respawned", Callable(self, "_on_target_respawned"))
	snap()


func _process(delta: float) -> void:
	if _target == null:
		return
	if not _snapped:
		snap()
		return

	var target_pos := _target.global_position
	var back := _flat_back_direction()
	var desired_pos := target_pos + back * distance + Vector3.UP * height
	var desired_look := target_pos + Vector3.UP * look_height - back * look_ahead

	var pos_weight := 1.0 - exp(-position_smooth * delta)
	var look_weight := 1.0 - exp(-target_smooth * delta)
	global_position = global_position.lerp(desired_pos, pos_weight)
	_smoothed_look = _smoothed_look.lerp(desired_look, look_weight)

	_apply_look()
	_update_fov(delta)


## Jump straight to the framing behind the scooter. Also called on respawn.
func snap() -> void:
	if _target == null:
		return
	var target_pos := _target.global_position
	var back := _flat_back_direction()
	global_position = target_pos + back * distance + Vector3.UP * height
	_smoothed_look = target_pos + Vector3.UP * look_height - back * look_ahead
	_snapped = true
	fov = base_fov
	_apply_look()


func _on_target_respawned() -> void:
	snap()


func _flat_back_direction() -> Vector3:
	# Scooter forward is -Z, so local +Z points behind it.
	var back := _target.global_transform.basis.z
	back.y = 0.0
	if back.length_squared() < 0.0001:
		return Vector3.BACK
	return back.normalized()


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
