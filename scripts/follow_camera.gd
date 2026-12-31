class_name FollowCamera
extends Camera3D
## Smooth chase camera with wall avoidance, building fade, impact shake and a
## slow orbit for the main menu. Framing and smoothing numbers are exported.

## Physics layer bit used by buildings/landmarks that can block the camera.
## Builders add themselves to this layer (keeping layer 1 for driving).
const OCCLUDER_LAYER_MASK := 1 << 1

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
## Gap kept between the camera and an obstacle in metres (sphere probe radius).
@export var collision_margin := 0.35
## Higher = faster pull-in when a building blocks the view.
@export var pull_in_smooth := 22.0
## Higher = faster (more eager) release once the view is clear again.
@export var pull_out_smooth := 2.8

@export_group("Occlusion Fade")
## When on, buildings blocking the camera or forcing it close turn see-through.
@export var fade_blocking_buildings := true
## Target alpha of a faded building (0 = invisible, 1 = solid).
@export_range(0.05, 0.95, 0.01) var fade_alpha := 0.24
## How fast a blocker turns see-through (alpha per second, exponential rate).
@export var fade_to_ghost_speed := 10.0
## How fast a building turns solid again once the view is clear.
@export var fade_to_solid_speed := 4.0
## Seconds a faded building stays faded after it stops blocking the view.
@export var fade_linger := 0.25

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

# Unobstructed, smoothed camera position. The final camera sits on the boom
# from the look pivot to this point, clamped by _occlusion_fraction.
var _base_pos := Vector3.ZERO
var _base_ready := false
var _occlusion_fraction := 1.0
var _probe_shape := SphereShape3D.new()
var _near_probe_shape := SphereShape3D.new()
var _fade_states: Dictionary = {}
var _fade_cache: Dictionary = {}


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("FollowCamera: target_path '%s' did not resolve." % target_path)
		return
	if _target.has_signal("respawned"):
		_target.connect("respawned", Callable(self, "_on_target_respawned"))
	snap()


func _exit_tree() -> void:
	_restore_all_fades()
	_fade_cache.clear()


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
	var ideal_pos := target_pos + back * distance + Vector3.UP * height
	var ideal_look := target_pos + Vector3.UP * look_height - back * look_ahead
	var pivot := target_pos + Vector3.UP * look_height

	# Smooth the unobstructed "virtual" camera position.
	if not _base_ready:
		_base_pos = ideal_pos
		_base_ready = true
	else:
		var pos_weight := 1.0 - exp(-position_smooth * delta)
		_base_pos = _base_pos.lerp(ideal_pos, pos_weight)
	var look_weight := 1.0 - exp(-target_smooth * delta)
	_smoothed_look = _smoothed_look.lerp(ideal_look, look_weight)

	# Keep the real camera on the boom from the pivot, never behind a wall.
	var final_pos := _base_pos
	var block_node: Object = null
	if avoid_obstacles:
		var cast := _cast_occlusion(pivot, _base_pos)
		var target_fraction: float = cast["fraction"]
		block_node = cast["collider"]
		if target_fraction < _occlusion_fraction:
			# Pull in quickly, then hard-clamp so the smoothed camera can never
			# lag behind the probe and enter a wall.
			_occlusion_fraction = lerpf(_occlusion_fraction, target_fraction, 1.0 - exp(-pull_in_smooth * delta))
			_occlusion_fraction = minf(_occlusion_fraction, target_fraction)
		else:
			# Release slowly so the camera eases back out.
			_occlusion_fraction = lerpf(_occlusion_fraction, target_fraction, 1.0 - exp(-pull_out_smooth * delta))
			if absf(_occlusion_fraction - target_fraction) < 0.002:
				_occlusion_fraction = target_fraction
		final_pos = pivot + (_base_pos - pivot) * _occlusion_fraction
	else:
		_occlusion_fraction = 1.0

	_update_shake(delta)
	var shaken_pos := final_pos + _shake_offset
	if avoid_obstacles and _shake_offset.length_squared() > 0.000001:
		# Keep even the shake displacement outside walls.
		shaken_pos = _clamp_to_safe(pivot, shaken_pos)
	global_position = shaken_pos

	_apply_look()
	_update_fov(delta)
	_update_fade(delta, pivot, final_pos, block_node)


## Jump straight to the framing behind the scooter. Also called on respawn.
func snap() -> void:
	if _target == null:
		return
	var target_pos := _target.global_position
	var back := _flat_back_direction()
	var ideal_pos := target_pos + back * distance + Vector3.UP * height
	var pivot := target_pos + Vector3.UP * look_height
	_restore_all_fades()
	_base_pos = ideal_pos
	_base_ready = true
	_occlusion_fraction = 1.0
	var final_pos := ideal_pos
	if avoid_obstacles:
		var cast := _cast_occlusion(pivot, ideal_pos)
		_occlusion_fraction = float(cast["fraction"])
		final_pos = pivot + (ideal_pos - pivot) * _occlusion_fraction
	global_position = final_pos + _shake_offset
	_smoothed_look = target_pos + Vector3.UP * look_height - back * look_ahead
	_snapped = true
	fov = base_fov
	_apply_look()


## Slowly orbit the city behind the main menu title card.
func set_menu_view(enabled: bool) -> void:
	_menu_mode = enabled
	if enabled:
		_restore_all_fades()
		_update_menu_orbit(0.0)
	else:
		snap()


func is_menu_view() -> bool:
	return _menu_mode


## Current boom length as a fraction of the unobstructed camera distance (1 = clear).
func get_occlusion_fraction() -> float:
	return _occlusion_fraction


## How many buildings are currently faded or fading.
func get_active_fade_count() -> int:
	return _fade_states.size()


## Current fade alpha for a building node (1.0 when not faded).
func get_fade_alpha(node: Node) -> float:
	if node == null:
		return 1.0
	var state: Variant = _fade_states.get(node.get_instance_id())
	if state == null:
		return 1.0
	return float((state as Dictionary).get("alpha", 1.0))


## True while `node` is faded below solid.
func is_node_faded(node: Node) -> bool:
	return get_fade_alpha(node) < 0.999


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
	_update_shake(delta)
	global_position = cam_pos + _shake_offset
	look_at(menu_look_target, Vector3.UP)
	fov = 58.0
	_snapped = false
	_smoothed_look = menu_look_target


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
# Obstacle avoidance
# ---------------------------------------------------------------------------

## Shape-sweep a sphere of radius `collision_margin` from `from` to `to` against
## building/landmark colliders. Returns the safe fraction (0..1) and blocker.
func _cast_occlusion(from: Vector3, to: Vector3) -> Dictionary:
	var result := {"fraction": 1.0, "collider": null}
	if from.distance_squared_to(to) < 0.000001:
		return result
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return result
	_probe_shape.radius = maxf(collision_margin, 0.05)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe_shape
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = OCCLUDER_LAYER_MASK
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = _query_exclude()
	var cast := space.cast_motion(query)
	var fraction := 1.0
	if cast.size() >= 2:
		fraction = clampf(float(cast[0]), 0.0, 1.0)
	result["fraction"] = fraction
	if fraction < 0.9999:
		# The sweep does not report the collider, so grab it with a centre ray
		# for fading. A grazing corner may miss the ray; the camera still stops.
		var ray := PhysicsRayQueryParameters3D.create(from, to, OCCLUDER_LAYER_MASK, _query_exclude())
		ray.collide_with_areas = false
		ray.collide_with_bodies = true
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			result["collider"] = hit.get("collider")
	return result


## Kept for compatibility: clamp `desired` in front of the first blocking wall.
func _avoid_walls(from: Vector3, desired: Vector3) -> Vector3:
	var cast := _cast_occlusion(from, desired)
	return from + (desired - from) * float(cast["fraction"])


## Clamp a point along the boom from `from` so it stays outside walls.
func _clamp_to_safe(from: Vector3, point: Vector3) -> Vector3:
	var cast := _cast_occlusion(from, point)
	var fraction := float(cast["fraction"])
	if fraction >= 0.9999:
		return point
	return from + (point - from) * fraction


func _query_exclude() -> Array[RID]:
	var out: Array[RID] = []
	if _target is CollisionObject3D:
		out.append((_target as CollisionObject3D).get_rid())
	return out


# ---------------------------------------------------------------------------
# Occlusion fade
# ---------------------------------------------------------------------------

func _update_fade(delta: float, pivot: Vector3, cam_pos: Vector3, pull_blocker: Object) -> void:
	if not fade_blocking_buildings:
		_restore_all_fades()
		return
	var blocked: Dictionary = {}
	_add_fade_blocker(blocked, pull_blocker)
	# Also fade anything sitting between the camera and the rider (head/torso).
	var space := get_world_3d().direct_space_state
	if space != null and _target != null:
		var exclude := _query_exclude()
		var targets: Array[Vector3] = [
			pivot,
			_target.global_position + Vector3.UP * 0.75,
		]
		for point in targets:
			if cam_pos.distance_squared_to(point) < 0.001:
				continue
			var ray := PhysicsRayQueryParameters3D.create(cam_pos, point, OCCLUDER_LAYER_MASK, exclude)
			ray.collide_with_areas = false
			ray.collide_with_bodies = true
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				_add_fade_blocker(blocked, hit.get("collider"))
		# While the boom is squeezed, also ghost buildings whose walls/corners
		# sit right beside the camera (covers grazing corners and overhangs).
		if _occlusion_fraction < 0.9995 or pull_blocker != null:
			_near_probe_shape.radius = maxf(collision_margin, 0.05) + 0.15
			var near_query := PhysicsShapeQueryParameters3D.new()
			near_query.shape = _near_probe_shape
			near_query.transform = Transform3D(Basis.IDENTITY, cam_pos)
			near_query.collision_mask = OCCLUDER_LAYER_MASK
			near_query.collide_with_bodies = true
			near_query.collide_with_areas = false
			near_query.exclude = exclude
			for hit_info in space.intersect_shape(near_query, 8):
				_add_fade_blocker(blocked, hit_info.get("collider"))

	for id in blocked.keys():
		var node: Node = blocked[id]
		var state: Variant = _fade_states.get(id)
		if state == null:
			_fade_states[id] = {
				"node": node,
				"alpha": 1.0,
				"target": fade_alpha,
				"hold": fade_linger,
				"applied": 1.0,
			}
		else:
			var st := state as Dictionary
			st["node"] = node
			st["target"] = fade_alpha
			st["hold"] = fade_linger

	for id in _fade_states.keys():
		var st: Dictionary = _fade_states[id]
		var node: Node = st["node"]
		if not is_instance_valid(node):
			_fade_states.erase(id)
			continue
		if not blocked.has(id):
			st["hold"] = float(st["hold"]) - delta
			if float(st["hold"]) <= 0.0:
				st["target"] = 1.0
		var target_alpha := float(st["target"])
		var alpha := float(st["alpha"])
		if alpha > target_alpha:
			alpha = lerpf(alpha, target_alpha, 1.0 - exp(-fade_to_ghost_speed * delta))
			if alpha - target_alpha < 0.006:
				alpha = target_alpha
		elif alpha < target_alpha:
			alpha = lerpf(alpha, target_alpha, 1.0 - exp(-fade_to_solid_speed * delta))
			if target_alpha - alpha < 0.006:
				alpha = target_alpha
		st["alpha"] = alpha
		var data := _get_fade_data(node)
		if absf(alpha - float(st.get("applied", 1.0))) > 0.0005 or alpha >= 0.999:
			_apply_fade_data(data, alpha)
			st["applied"] = alpha
		if target_alpha >= 1.0 and alpha >= 0.999:
			_apply_fade_data(data, 1.0)
			_fade_states.erase(id)


func _add_fade_blocker(blocked: Dictionary, collider: Variant) -> void:
	if not (collider is Node):
		return
	var node := collider as Node
	if not is_instance_valid(node) or not node.is_in_group("camera_occluder"):
		return
	blocked[node.get_instance_id()] = node


func _restore_all_fades() -> void:
	for id in _fade_states.keys():
		var st: Dictionary = _fade_states[id]
		var node: Variant = st.get("node")
		if node != null and is_instance_valid(node):
			_apply_fade_data(_get_fade_data(node as Node), 1.0)
	_fade_states.clear()


func _get_fade_data(node: Node) -> Dictionary:
	var id := node.get_instance_id()
	if _fade_cache.has(id):
		var cached: Dictionary = _fade_cache[id]
		if cached.get("node") != null and is_instance_valid(cached["node"]):
			return cached
	var data := {
		"node": node,
		"meshes": [],
		"labels": [],
	}
	_collect_fade_visuals(node, data)
	_fade_cache[id] = data
	return data


func _collect_fade_visuals(node: Node, data: Dictionary) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				var entries: Array = []
				for i in range(mi.mesh.get_surface_count()):
					var active := mi.get_active_material(i)
					var entry := {
						"index": i,
						"override": mi.get_surface_override_material(i),
						"fade_mat": null,
						"base_alpha": 1.0,
					}
					if active is StandardMaterial3D:
						var dup := (active as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						entry["fade_mat"] = dup
						entry["base_alpha"] = dup.albedo_color.a
					entries.append(entry)
				data["meshes"].append({
					"mesh": mi,
					"entries": entries,
					"cast_shadow": mi.cast_shadow,
					"faded": false,
				})
		elif child is Label3D:
			var label := child as Label3D
			data["labels"].append({
				"label": label,
				"modulate": label.modulate,
				"outline": label.outline_modulate,
				"visible": label.visible,
				"faded": false,
			})
		if child.get_child_count() > 0:
			_collect_fade_visuals(child, data)


func _apply_fade_data(data: Dictionary, alpha: float) -> void:
	var faded := alpha < 0.995
	for m in data["meshes"]:
		var mi: MeshInstance3D = m["mesh"]
		if not is_instance_valid(mi):
			continue
		if faded and not bool(m["faded"]):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m["faded"] = true
		elif not faded and bool(m["faded"]):
			mi.cast_shadow = int(m["cast_shadow"])
			m["faded"] = false
		for e in m["entries"]:
			var dup: StandardMaterial3D = e["fade_mat"]
			if dup != null:
				dup.albedo_color.a = clampf(float(e["base_alpha"]) * alpha, 0.0, 1.0)
			var idx: int = e["index"]
			if faded:
				if dup != null:
					mi.set_surface_override_material(idx, dup)
			else:
				mi.set_surface_override_material(idx, e["override"] as Material)
	for l in data["labels"]:
		var label: Label3D = l["label"]
		if not is_instance_valid(label):
			continue
		if faded:
			var mod: Color = l["modulate"]
			var outline: Color = l["outline"]
			mod.a *= alpha
			outline.a *= alpha
			label.modulate = mod
			label.outline_modulate = outline
			label.visible = alpha > 0.02
			l["faded"] = true
		elif bool(l["faded"]):
			label.modulate = l["modulate"]
			label.outline_modulate = l["outline"]
			label.visible = bool(l["visible"])
			l["faded"] = false


# ---------------------------------------------------------------------------
# Shake
# ---------------------------------------------------------------------------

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
