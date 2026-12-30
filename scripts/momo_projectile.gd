class_name MomoProjectile
extends Node3D
## A thrown momo steamer: kinematic ballistic arc with a spinning steamer mesh
## and a pulsing gold marker. The match script calls step() at simulation dt and
## checks hits against the victim.

const GRAVITY := 9.81
const GROUND_Y := 0.28
const GROUND_BOUNCE := 0.32
const GROUND_FRICTION := 0.82
const MARKER_COLOR := Color(1.0, 0.83, 0.3, 0.9)

var owner_id := 0
var victim_id := 1
var velocity := Vector3.ZERO
var angular := Vector3.ZERO
var life := 1.8
var grace := 0.16
var alive := true
var marker_pulse := 2.6

var _body: MeshInstance3D
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _built := false
var _time := 0.0
var _bounces := 0


func _ready() -> void:
	_build()


## Launch from `origin` with `initial_velocity` and tumble `spin` (rad/s).
func launch(
	origin: Vector3,
	initial_velocity: Vector3,
	spin: Vector3,
	from_id: int,
	to_id: int,
	life_seconds: float,
	grace_seconds: float
) -> void:
	_build()
	global_position = origin
	velocity = initial_velocity
	angular = spin
	owner_id = from_id
	victim_id = to_id
	life = life_seconds
	grace = grace_seconds
	alive = true
	_time = 0.0
	_bounces = 0


## Advance the arc by `dt` simulation seconds. Returns true while alive.
func step(dt: float) -> bool:
	if not alive:
		return false
	_time += dt
	life -= dt
	grace = maxf(grace - dt, 0.0)

	velocity.y -= GRAVITY * dt
	var pos := global_position + velocity * dt

	if pos.y <= GROUND_Y and velocity.y < 0.0:
		pos.y = GROUND_Y
		velocity.y = -velocity.y * GROUND_BOUNCE
		velocity.x *= GROUND_FRICTION
		velocity.z *= GROUND_FRICTION
		angular *= 0.72
		_bounces += 1
		if absf(velocity.y) < 0.6:
			velocity.y = 0.0
			angular = Vector3.ZERO

	global_position = pos

	if _body != null:
		_body.rotation += angular * dt
		# Once it has settled on the ground, rest the steamer flat.
		if _bounces > 0 and velocity.length_squared() < 0.05:
			_body.rotation.x = lerp_angle(_body.rotation.x, 0.0, 0.25)
			_body.rotation.z = lerp_angle(_body.rotation.z, 0.0, 0.25)

	if _marker != null:
		var pulse := 1.0 + sin(_time * marker_pulse * 2.4) * 0.22
		_marker.scale = Vector3.ONE * pulse
		_marker.rotation.y += dt * 4.2
		_marker.rotation.x += dt * 2.4
		if _marker_mat != null:
			_marker_mat.albedo_color = Color(
				MARKER_COLOR.r,
				MARKER_COLOR.g,
				MARKER_COLOR.b,
				0.72 + sin(_time * marker_pulse * 2.4 + 0.6) * 0.2
			)

	if life <= 0.0:
		alive = false
	return alive


func _build() -> void:
	if _built:
		return
	_built = true

	var mb := MeshBuilder.new()
	# Bamboo basket tier with rim bands and red straps (matches the scooter stack).
	mb.cylinder(Vector3(0.0, -0.05, 0.0), 0.255, 0.26, 0.17, Palette.STACK_BASKET, 14, Vector3.ZERO, "toon", 0.022)
	mb.cylinder(Vector3(0.0, 0.035, 0.0), 0.273, 0.273, 0.032, Palette.WOOD_DARK, 14, Vector3.ZERO, "toon")
	mb.cylinder(Vector3(0.0, -0.11, 0.0), 0.267, 0.267, 0.022, Palette.STACK_LID.darkened(0.1), 14, Vector3.ZERO, "toon")
	for side in [-1.0, 1.0]:
		mb.box(Vector3(0.0, -0.05, 0.268 * float(side)), Vector3(0.045, 0.175, 0.022), Palette.CLOTH_RED, Vector3.ZERO, "toon")
	# Woven lid on top.
	mb.cylinder(Vector3(0.0, 0.075, 0.0), 0.18, 0.245, 0.065, Palette.STACK_LID, 14, Vector3.ZERO, "toon", 0.02)
	mb.sphere(Vector3(0.0, 0.145, 0.0), 0.095, Palette.STACK_LID.darkened(0.06), Vector3(1.0, 0.55, 1.0), 10, 5, "toon", 0.018)
	mb.cylinder(Vector3(0.0, 0.195, 0.0), 0.042, 0.05, 0.045, Palette.WOOD_DARK, 8, Vector3.ZERO, "toon", 0.014)
	_body = mb.build_instance("MomoBody")
	add_child(_body)

	# Spinning octahedron marker floating above the projectile.
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.23
	marker_mesh.height = 0.52
	marker_mesh.radial_segments = 4
	marker_mesh.rings = 2
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.albedo_color = MARKER_COLOR
	_marker_mat.disable_receive_shadows = true
	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	_marker.mesh = marker_mesh
	_marker.material_override = _marker_mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position = Vector3(0.0, 0.62, 0.0)
	add_child(_marker)
