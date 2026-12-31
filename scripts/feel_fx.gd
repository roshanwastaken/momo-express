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


func _ready() -> void:
	_rng.randomize()
	_build_dust_pool()
	_build_momo_pool()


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


## Clear every active particle (match start / menu).
func reset() -> void:
	for fx in _dust:
		fx.life = 0.0
		fx.node.visible = false
	for fx in _momos:
		fx.life = 0.0
		fx.node.visible = false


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
