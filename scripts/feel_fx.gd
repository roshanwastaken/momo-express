class_name FeelFx
extends Node3D
## Pooled world-space hit feedback: short dust puffs and flying momos that pop
## off a knocked steamer stack. All numbers live in FeelConfig; callers only
## ask for a burst at a position. Driven from Game._process so hit-stop never
## freezes the visuals.

class DustFx:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var vel := Vector3.ZERO
	var life := 0.0
	var duration := 1.0

class MomoFx:
	var node: MeshInstance3D
	var vel := Vector3.ZERO
	var life := 0.0
	var spin := 0.0
	var base_scale := 1.0
	var grounded := false


var _dust: Array[DustFx] = []
var _momos: Array[MomoFx] = []
var _rng := RandomNumberGenerator.new()
var _smoke_emitters: Dictionary = {}
var _skid_mm: MultiMesh
var _skid_life := PackedFloat32Array()
var _skid_alpha := PackedFloat32Array()
var _skid_last: Dictionary = {}
var _skid_next := 0
var _smoke_texture: GradientTexture2D


func _ready() -> void:
	_rng.randomize()
	_build_dust_pool()
	_build_momo_pool()
	_build_skid_marks()


func _build_dust_pool() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	for i in range(FeelConfig.DUST_POOL_SIZE):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(FeelConfig.DUST_COLOR.r, FeelConfig.DUST_COLOR.g, FeelConfig.DUST_COLOR.b, 0.0)
		mat.disable_receive_shadows = true
		var node := MeshInstance3D.new()
		node.name = "Dust%d" % i
		node.mesh = mesh
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var fx := DustFx.new()
		fx.node = node
		fx.mat = mat
		_dust.append(fx)


func _build_momo_pool() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.13
	mesh.height = 0.18
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#f2d4a0")
	mat.roughness = 0.88
	for i in range(FeelConfig.MOMO_FX_POOL_SIZE):
		var node := MeshInstance3D.new()
		node.name = "FlyingMomo%d" % i
		node.mesh = mesh
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var fx := MomoFx.new()
		fx.node = node
		_momos.append(fx)


func _build_skid_marks() -> void:
	_skid_mm = MultiMesh.new()
	_skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	_skid_mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	quad.material = mat
	_skid_mm.mesh = quad
	var count := FeelConfig.SKID_POOL_SIZE
	_skid_mm.instance_count = count
	_skid_life.resize(count)
	_skid_alpha.resize(count)
	for i in range(count):
		_skid_life[i] = 0.0
		_skid_alpha[i] = 0.0
		_skid_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_skid_mm.set_instance_color(i, Color(FeelConfig.SKID_COLOR.r, FeelConfig.SKID_COLOR.g, FeelConfig.SKID_COLOR.b, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SkidMarks"
	mmi.multimesh = _skid_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _make_smoke_texture() -> GradientTexture2D:
	if _smoke_texture != null:
		return _smoke_texture
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_smoke_texture = GradientTexture2D.new()
	_smoke_texture.gradient = g
	_smoke_texture.width = 32
	_smoke_texture.height = 32
	_smoke_texture.fill = GradientTexture2D.FILL_RADIAL
	_smoke_texture.fill_from = Vector2(0.5, 0.5)
	_smoke_texture.fill_to = Vector2(1.0, 0.5)
	return _smoke_texture


func _build_smoke_emitter(key: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "DriftSmoke_" + key
	p.amount = FeelConfig.DRIFT_SMOKE_AMOUNT
	p.lifetime = FeelConfig.DRIFT_SMOKE_LIFE
	p.lifetime_randomness = 0.35
	p.one_shot = false
	p.emitting = false
	p.local_coords = false
	p.explosiveness = 0.05
	p.randomness = 0.45
	p.fixed_fps = 0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.14
	p.direction = Vector3(0.0, 0.65, 0.0)
	p.spread = FeelConfig.DRIFT_SMOKE_SPREAD
	p.gravity = Vector3(0.0, 0.45, 0.0)
	p.initial_velocity_min = FeelConfig.DRIFT_SMOKE_VELOCITY * 0.55
	p.initial_velocity_max = FeelConfig.DRIFT_SMOKE_VELOCITY
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = FeelConfig.DRIFT_SMOKE_SCALE_MIN
	p.scale_amount_max = FeelConfig.DRIFT_SMOKE_SCALE_MAX
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(0.35, 1.0))
	grow.add_point(Vector2(1.0, 1.65))
	p.scale_amount_curve = grow
	var c := FeelConfig.DRIFT_SMOKE_COLOR
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	ramp.colors = PackedColorArray([
		Color(c.r, c.g, c.b, 0.0),
		Color(c.r, c.g, c.b, c.a),
		Color(c.r, c.g, c.b, c.a * 0.6),
		Color(c.r, c.g, c.b, 0.0),
	])
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * FeelConfig.DRIFT_SMOKE_SIZE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _make_smoke_texture()
	mat.albedo_color = Color.WHITE
	mat.disable_receive_shadows = true
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_smoke_emitters[key] = p
	return p


## Drive the tyre smoke emitter and skid marks for one rider. `rear_pos` and
## `front_pos` are world-space ground contact points under the wheels.
func update_drift(key: String, active: bool, rear_pos: Vector3, front_pos: Vector3, intensity: float) -> void:
	var smoke := _smoke_emitters.get(key) as CPUParticles3D
	if smoke == null:
		smoke = _build_smoke_emitter(key)
	smoke.global_position = rear_pos + Vector3(0.0, 0.1, 0.0)
	if active:
		if not smoke.emitting:
			smoke.emitting = true
	else:
		smoke.emitting = false
	var tracks := [
		[key + "_rear", rear_pos],
		[key + "_front", front_pos],
	]
	for entry in tracks:
		var track_key: String = entry[0]
		var pos: Vector3 = entry[1]
		if not active or intensity < 0.04:
			_skid_last.erase(track_key)
			continue
		if not _skid_last.has(track_key):
			_skid_last[track_key] = pos
			continue
		var prev: Vector3 = _skid_last[track_key]
		var dx := pos.x - prev.x
		var dz := pos.z - prev.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist < FeelConfig.SKID_STEP:
			continue
		if dist > FeelConfig.SKID_MAX_JUMP:
			_skid_last[track_key] = pos
			continue
		var alpha := FeelConfig.SKID_ALPHA * clampf(0.45 + 0.55 * intensity, 0.45, 1.0)
		_emit_skid_segment(prev, pos, FeelConfig.SKID_WIDTH, alpha)
		_skid_last[track_key] = pos


func _emit_skid_segment(from: Vector3, to: Vector3, width: float, alpha: float) -> void:
	var count := _skid_life.size()
	if count == 0:
		return
	var dx := to.x - from.x
	var dz := to.z - from.z
	var dist := sqrt(dx * dx + dz * dz)
	if dist < 0.001:
		return
	var dir := Vector3(dx / dist, 0.0, dz / dist)
	var right := dir.cross(Vector3.UP).normalized()
	var length := dist + 0.035
	var basis := Basis(right * width, dir * length, Vector3.UP)
	var mid := (from + to) * 0.5
	var idx := _skid_next
	_skid_next = (idx + 1) % count
	_skid_life[idx] = FeelConfig.SKID_LIFE
	_skid_alpha[idx] = alpha
	_skid_mm.set_instance_transform(idx, Transform3D(basis, mid))
	_skid_mm.set_instance_color(idx, Color(FeelConfig.SKID_COLOR.r, FeelConfig.SKID_COLOR.g, FeelConfig.SKID_COLOR.b, alpha))


func active_skid_count() -> int:
	var n := 0
	for life in _skid_life:
		if life > 0.0:
			n += 1
	return n


func is_drift_smoke_emitting(key: String = "player") -> bool:
	var smoke := _smoke_emitters.get(key) as CPUParticles3D
	return smoke != null and smoke.emitting


func stop_drift_emitters() -> void:
	for key in _smoke_emitters.keys():
		var smoke := _smoke_emitters[key] as CPUParticles3D
		if smoke != null:
			smoke.emitting = false
	_skid_last.clear()


func _clear_skid_marks() -> void:
	_skid_last.clear()
	_skid_next = 0
	for i in range(_skid_life.size()):
		_skid_life[i] = 0.0
		_skid_alpha[i] = 0.0
		_skid_mm.set_instance_color(i, Color(FeelConfig.SKID_COLOR.r, FeelConfig.SKID_COLOR.g, FeelConfig.SKID_COLOR.b, 0.0))


## Clear every active particle (match start / menu).
func reset() -> void:
	for fx in _dust:
		fx.life = 0.0
		fx.node.visible = false
	for fx in _momos:
		fx.life = 0.0
		fx.node.visible = false
	stop_drift_emitters()
	_clear_skid_marks()


## Burst of dust plus one flying momo per stolen steamer.
## `direction` is the horizontal knock direction (from attacker to victim).
func spawn_hit(pos: Vector3, direction: Vector3, stolen: int, inherit_vel: Vector3 = Vector3.ZERO) -> void:
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
		if dir.length_squared() < 0.0001:
			dir = Vector3.FORWARD
	dir = dir.normalized()
	_spawn_dust_burst(pos, dir)
	for _i in range(maxi(stolen, 0)):
		_spawn_momo(pos, dir, inherit_vel)


func _spawn_dust_burst(pos: Vector3, dir: Vector3) -> void:
	var origin := pos + Vector3(0.0, 0.34, 0.0)
	for _i in range(FeelConfig.DUST_PER_HIT):
		var fx: DustFx = null
		for candidate in _dust:
			if candidate.life <= 0.0:
				fx = candidate
				break
		if fx == null:
			fx = _dust[_rng.randi_range(0, _dust.size() - 1)]
		var angle := _rng.randf_range(-1.3, 1.3)
		var drift := dir.rotated(Vector3.UP, angle)
		var side := Vector3(-dir.z, 0.0, dir.x) * _rng.randf_range(-FeelConfig.DUST_SPREAD, FeelConfig.DUST_SPREAD)
		fx.node.global_position = origin + Vector3(
			_rng.randf_range(-0.18, 0.18),
			_rng.randf_range(0.0, 0.28),
			_rng.randf_range(-0.18, 0.18)
		)
		fx.vel = drift * FeelConfig.DUST_DRIFT_SPEED * _rng.randf_range(0.45, 1.0)
		fx.vel += side
		fx.vel.y = FeelConfig.DUST_RISE_SPEED * _rng.randf_range(0.6, 1.15)
		fx.life = FeelConfig.DUST_LIFE * _rng.randf_range(0.75, 1.0)
		fx.duration = fx.life
		fx.node.scale = Vector3.ONE * FeelConfig.DUST_RADIUS
		fx.mat.albedo_color = FeelConfig.DUST_COLOR
		fx.node.visible = true


func _spawn_momo(pos: Vector3, dir: Vector3, inherit_vel: Vector3) -> void:
	var fx: MomoFx = null
	for candidate in _momos:
		if candidate.life <= 0.0:
			fx = candidate
			break
	if fx == null:
		fx = _momos[_rng.randi_range(0, _momos.size() - 1)]
	fx.node.global_position = pos + Vector3(
		_rng.randf_range(-0.16, 0.16),
		1.15 + _rng.randf_range(0.0, 0.42),
		_rng.randf_range(-0.16, 0.16)
	)
	var side := Vector3(-dir.z, 0.0, dir.x)
	fx.vel = dir * FeelConfig.MOMO_FX_SIDE_SPEED * _rng.randf_range(0.6, 1.0)
	fx.vel += side * _rng.randf_range(-FeelConfig.MOMO_FX_RANDOM_SPEED, FeelConfig.MOMO_FX_RANDOM_SPEED)
	fx.vel.y = FeelConfig.MOMO_FX_UP_SPEED * _rng.randf_range(0.75, 1.15)
	fx.vel += inherit_vel * FeelConfig.MOMO_FX_INHERIT
	fx.life = FeelConfig.MOMO_FX_LIFE * _rng.randf_range(0.85, 1.0)
	fx.spin = FeelConfig.MOMO_FX_SPIN * _rng.randf_range(0.6, 1.15)
	fx.base_scale = _rng.randf_range(FeelConfig.MOMO_FX_MIN_SCALE, FeelConfig.MOMO_FX_MAX_SCALE)
	fx.grounded = false
	fx.node.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))
	fx.node.scale = Vector3.ONE * fx.base_scale
	fx.node.visible = true


func active_dust_count() -> int:
	var n := 0
	for fx in _dust:
		if fx.life > 0.0:
			n += 1
	return n


func active_momo_count() -> int:
	var n := 0
	for fx in _momos:
		if fx.life > 0.0:
			n += 1
	return n


func update_fx(delta: float) -> void:
	_update_skid_fade(delta)
	for fx in _dust:
		if fx.life <= 0.0:
			continue
		fx.life = maxf(fx.life - delta, 0.0)
		var t := 1.0 - fx.life / maxf(fx.duration, 0.001)
		fx.vel *= exp(-FeelConfig.DUST_DRAG * delta)
		fx.node.global_position += fx.vel * delta
		var grow := 1.0 + FeelConfig.DUST_GROW * t
		fx.node.scale = Vector3.ONE * (FeelConfig.DUST_RADIUS * grow)
		fx.mat.albedo_color = Color(
			FeelConfig.DUST_COLOR.r,
			FeelConfig.DUST_COLOR.g,
			FeelConfig.DUST_COLOR.b,
			FeelConfig.DUST_COLOR.a * (1.0 - t)
		)
		if fx.life <= 0.0:
			fx.node.visible = false

	for fx in _momos:
		if fx.life <= 0.0:
			continue
		fx.life = maxf(fx.life - delta, 0.0)
		fx.vel.y -= FeelConfig.MOMO_FX_GRAVITY * delta
		fx.node.global_position += fx.vel * delta
		fx.node.rotate_x(fx.spin * delta)
		fx.node.rotate_z(fx.spin * 0.65 * delta)
		if fx.node.global_position.y <= FeelConfig.MOMO_FX_GROUND_Y:
			fx.node.global_position.y = FeelConfig.MOMO_FX_GROUND_Y
			fx.grounded = true
			if fx.vel.y < 0.0:
				fx.vel.y = -fx.vel.y * FeelConfig.MOMO_FX_BOUNCE
				if fx.vel.y < 0.65:
					fx.vel.y = 0.0
		if fx.grounded:
			var drag := exp(-FeelConfig.MOMO_FX_FRICTION * delta)
			fx.vel.x *= drag
			fx.vel.z *= drag
			fx.spin *= drag
		if fx.life <= 0.0:
			fx.node.visible = false
		elif fx.life < 0.25:
			fx.node.scale = Vector3.ONE * fx.base_scale * maxf(fx.life / 0.25, 0.05)


func _update_skid_fade(delta: float) -> void:
	var c := FeelConfig.SKID_COLOR
	for i in range(_skid_life.size()):
		var life := _skid_life[i]
		if life <= 0.0:
			continue
		life = maxf(life - delta, 0.0)
		_skid_life[i] = life
		var alpha := _skid_alpha[i] * clampf(life / maxf(FeelConfig.SKID_FADE, 0.01), 0.0, 1.0)
		_skid_mm.set_instance_color(i, Color(c.r, c.g, c.b, alpha))
