class_name TreeBuilder
extends StaticBody3D
## Procedural low-poly street tree. Variants: 0 = round leafy tree, 1 = tall
## poplar/cypress, 2 = pink blossom tree. One merged mesh + trunk collider.

@export_range(0, 2, 1) var variant := 0
@export var size := 1.0
@export var seed := 1
@export var has_collider := true


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 977 + 3
	var mb := MeshBuilder.new()
	var s := size
	if variant == 1:
		_build_tall(mb, s, rng)
	elif variant == 2:
		_build_blossom(mb, s, rng)
	else:
		_build_round(mb, s, rng)
	add_child(mb.build_instance("TreeMesh"))
	if has_collider:
		var shape := CylinderShape3D.new()
		shape.radius = 0.38 * s
		shape.height = 3.0 * s
		var col := CollisionShape3D.new()
		col.name = "Collider"
		col.shape = shape
		col.position = Vector3(0.0, 1.5 * s, 0.0)
		add_child(col)


func _trunk(mb: MeshBuilder, s: float, h: float, r0: float, r1: float, rng: RandomNumberGenerator) -> void:
	var col := Color("#6a4531").lerp(Color("#55372a"), rng.randf())
	# Root flare
	mb.cylinder(Vector3(0.0, 0.18 * s, 0.0), r0 * 1.1 * s, r0 * 1.7 * s, 0.36 * s, col.darkened(0.08), 9, Vector3.ZERO, "toon", 0.04)
	mb.cylinder(Vector3(0.0, (h + 0.3) * 0.5 * s, 0.0), r1 * s, r0 * s, h * s, col, 9, Vector3.ZERO, "toon", 0.045)


func _build_round(mb: MeshBuilder, s: float, rng: RandomNumberGenerator) -> void:
	var trunk_h := rng.randf_range(2.3, 2.9)
	_trunk(mb, s, trunk_h, 0.24, 0.16, rng)
	# Two main branches
	for i in range(2):
		var a := rng.randf_range(0.0, TAU)
		mb.limb(Vector3(0.0, (trunk_h - 0.3) * s, 0.0), Vector3(cos(a) * 0.9 * s, (trunk_h + 0.7) * s, sin(a) * 0.9 * s), 0.1 * s, Color("#5d3b2a"), 6, "toon", 0.03)
	var palette := [Palette.LEAF, Palette.LEAF_DARK, Palette.LEAF_WARM, Color("#5d9258")]
	var blobs := [
		[Vector3(0.0, 3.35, 0.0), 1.55],
		[Vector3(1.0, 2.95, 0.35), 1.12],
		[Vector3(-1.05, 2.98, 0.15), 1.15],
		[Vector3(0.2, 3.05, -1.0), 1.08],
		[Vector3(-0.2, 3.05, 1.0), 1.05],
		[Vector3(0.45, 4.15, -0.2), 1.05],
	]
	for i in range(blobs.size()):
		var b: Array = blobs[i]
		var p: Vector3 = (b[0] as Vector3) * s + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.12, 0.12))
		var c: Color = palette[(i + seed) % palette.size()]
		mb.sphere(p, float(b[1]) * s, c, Vector3(1.05, 0.82, 1.0), 10, 6, "toon", 0.055 * s)
	# A few marigold-like bright leaves / fruit flecks
	for i in range(5):
		var a := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(0.8, 1.3) * s
		mb.sphere(Vector3(cos(a) * rr, (3.05 + rng.randf_range(-0.2, 0.7)) * s, sin(a) * rr), 0.16 * s, Color("#f6c15a"), Vector3.ONE, 6, 4, "toon")


func _build_tall(mb: MeshBuilder, s: float, rng: RandomNumberGenerator) -> void:
	var trunk_h := 1.2
	_trunk(mb, s, trunk_h, 0.2, 0.14, rng)
	var greens := [Color("#3f6d4a"), Color("#4f7d4f"), Color("#5c8c54")]
	# Layered tapering cypress: stacked squashed spheres
	var layers := 5
	for i in range(layers):
		var t := float(i) / float(layers - 1)
		var y := lerpf(2.2, 6.1, t) * s
		var r := lerpf(1.25, 0.42, t) * s
		var col: Color = greens[(i + seed) % greens.size()]
		mb.sphere(Vector3(0.0, y + 0.9 * s, 0.0), r, col, Vector3(1.0, 1.42, 1.0), 9, 6, "toon", 0.05 * s)


func _build_blossom(mb: MeshBuilder, s: float, rng: RandomNumberGenerator) -> void:
	var trunk_h := rng.randf_range(2.1, 2.6)
	_trunk(mb, s, trunk_h, 0.22, 0.15, rng)
	for i in range(3):
		var a := TAU * float(i) / 3.0 + rng.randf_range(-0.3, 0.3)
		mb.limb(Vector3(0.0, (trunk_h - 0.25) * s, 0.0), Vector3(cos(a) * 1.25 * s, (trunk_h + 0.85) * s, sin(a) * 1.25 * s), 0.095 * s, Color("#5d3b2a"), 6, "toon", 0.03)
	var pinks := [Color("#f3a6b8"), Color("#ea8fa9"), Color("#ffd0d8"), Color("#f7bcc6")]
	var blobs := [
		[Vector3(0.0, 3.35, 0.0), 1.5],
		[Vector3(1.25, 3.05, 0.2), 1.1],
		[Vector3(-1.25, 3.08, 0.15), 1.12],
		[Vector3(0.15, 3.05, -1.15), 1.02],
		[Vector3(-0.1, 3.08, 1.15), 1.04],
		[Vector3(0.35, 4.05, 0.15), 0.95],
	]
	for i in range(blobs.size()):
		var b: Array = blobs[i]
		var p: Vector3 = (b[0] as Vector3) * s + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.1, 0.1))
		var c: Color = pinks[(i + seed) % pinks.size()]
		mb.sphere(p, float(b[1]) * s, c, Vector3(1.05, 0.8, 1.0), 10, 6, "toon", 0.055 * s)
	for i in range(6):
		var a := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(0.7, 1.4) * s
		mb.sphere(Vector3(cos(a) * rr, (3.2 + rng.randf_range(-0.1, 0.7)) * s, sin(a) * rr), 0.15 * s, Color("#fff0f3"), Vector3.ONE, 6, 4, "toon")
