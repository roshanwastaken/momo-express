class_name ChautaraBuilder
extends StaticBody3D
## A traditional chautara: raised stone rest platform under a broad banyan tree,
## with tiny chaityas, a brass bell and marigold garlands.


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9081
	var mb := MeshBuilder.new()

	# Stepped round stone platform
	mb.cylinder(Vector3(0.0, 0.22, 0.0), 2.45, 2.62, 0.44, Palette.STONE_DARK, 20, Vector3.ZERO, "toon", 0.06)
	mb.cylinder(Vector3(0.0, 0.62, 0.0), 2.05, 2.2, 0.36, Palette.STONE, 20, Vector3.ZERO, "toon", 0.055)
	mb.cylinder(Vector3(0.0, 0.84, 0.0), 1.7, 1.85, 0.16, Palette.STONE_LIGHT, 20, Vector3.ZERO, "toon", 0.04)
	# A front step
	mb.box_base(Vector3(0.0, 0.0, 2.65), Vector3(2.0, 0.3, 0.7), Palette.STONE, Vector3.ZERO, "toon", 0.045)

	# Banyan trunk with flared roots
	mb.cylinder(Vector3(0.0, 2.9, 0.0), 0.42, 0.7, 4.2, Color("#6a4531"), 12, Vector3.ZERO, "toon", 0.06)
	for i in range(6):
		var a := TAU * float(i) / 6.0 + 0.3
		var root_end := Vector3(cos(a) * 1.45, 0.95, sin(a) * 1.45)
		mb.limb(Vector3(cos(a) * 0.35, 1.45, sin(a) * 0.35), root_end, 0.22, Color("#5d3b2a"), 7, "toon", 0.04)
	# Main branches
	var branch_targets := [
		Vector3(2.4, 6.5, 1.0), Vector3(-2.6, 6.7, 0.6), Vector3(0.8, 7.0, -2.5),
		Vector3(-0.7, 6.8, 2.6), Vector3(1.5, 7.3, -1.8), Vector3(-1.8, 7.2, -1.4),
	]
	for bt in branch_targets:
		mb.limb(Vector3(0.0, 4.6, 0.0), bt, 0.26, Color("#5d3b2a"), 8, "toon", 0.045)
	# Hanging aerial roots / vines
	for i in range(7):
		var a := TAU * float(i) / 7.0 + 0.4
		var rr := 2.4 + rng.randf_range(-0.5, 0.7)
		var top := Vector3(cos(a) * rr, 6.6, sin(a) * rr)
		var drop := rng.randf_range(1.6, 3.2)
		mb.limb(top, top + Vector3(rng.randf_range(-0.15, 0.15), -drop, rng.randf_range(-0.15, 0.15)), 0.05, Color("#704c34"), 5, "toon")

	# Broad layered canopy
	var leaf_cols := [Palette.LEAF, Palette.LEAF_DARK, Palette.LEAF_WARM, Color("#5d9258")]
	var blobs := [
		[Vector3(0.0, 8.1, 0.0), 2.75],
		[Vector3(2.7, 7.45, 0.9), 2.05],
		[Vector3(-2.8, 7.5, 0.5), 2.1],
		[Vector3(0.7, 7.4, -2.7), 2.0],
		[Vector3(-0.6, 7.5, 2.85), 1.95],
		[Vector3(1.8, 7.9, -1.9), 1.75],
		[Vector3(-2.0, 7.85, -1.7), 1.8],
		[Vector3(2.4, 8.1, 2.0), 1.65],
		[Vector3(0.2, 9.35, 0.4), 1.9],
		[Vector3(-1.9, 8.7, 1.9), 1.55],
	]
	for i in range(blobs.size()):
		var pos: Vector3 = blobs[i][0]
		var r: float = blobs[i][1]
		var col: Color = leaf_cols[i % leaf_cols.size()]
		mb.sphere(pos, r, col, Vector3(1.05, 0.78, 1.0), 10, 6, "toon", 0.065)
	# Warm marigold / blossom flecks in the canopy
	for i in range(16):
		var a := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(0.6, 3.5)
		var pos := Vector3(cos(a) * rr, rng.randf_range(7.2, 9.1), sin(a) * rr)
		mb.sphere(pos, 0.16, Palette.MARIGOLD_LIGHT if i % 2 == 0 else Color("#f6b26b"), Vector3.ONE, 6, 4, "toon")

	# Small stone chaityas on the platform edge (front and sides)
	var shrines := [
		[Vector3(-1.25, 0.92, 1.15), 15.0], [Vector3(1.3, 0.92, 1.1), -15.0],
		[Vector3(1.65, 0.92, -0.5), -80.0], [Vector3(-1.65, 0.92, -0.55), 80.0],
	]
	for s in shrines:
		_add_chaitya(mb, s[0], s[1])

	# Brass bell hanging from the front branch
	mb.limb(Vector3(0.0, 5.6, 1.25), Vector3(0.0, 4.25, 1.25), 0.035, Palette.WOOD_DARK, 5, "toon")
	mb.cylinder(Vector3(0.0, 3.98, 1.25), 0.18, 0.33, 0.48, Palette.GOLD, 11, Vector3.ZERO, "toon", 0.035)
	mb.sphere(Vector3(0.0, 3.72, 1.25), 0.12, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 5, "toon")

	# Marigold garland wrapped around the trunk
	for i in range(18):
		var a := TAU * float(i) / 18.0
		var r := 0.74 - float(i % 3) * 0.02
		mb.sphere(Vector3(cos(a) * r, 1.95 + sin(a * 2.0) * 0.05, sin(a) * r), 0.13, Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD, Vector3.ONE, 6, 4, "toon")

	add_child(mb.build_instance("ChautaraMesh"))

	var shape := CylinderShape3D.new()
	shape.radius = 2.55
	shape.height = 9.0
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, 4.5, 0.0)
	add_child(col)
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _add_chaitya(mb: MeshBuilder, base: Vector3, yaw_deg: float) -> void:
	mb.box_base(base, Vector3(0.52, 0.3, 0.52), Palette.STONE_DARK, Vector3(0.0, yaw_deg, 0.0), "toon", 0.035)
	mb.box_base(base + Vector3(0.0, 0.3, 0.0), Vector3(0.4, 0.16, 0.4), Palette.STONE_LIGHT, Vector3(0.0, yaw_deg, 0.0), "toon", 0.03)
	mb.sphere(base + Vector3(0.0, 0.55, 0.0), 0.26, Palette.WHITE, Vector3(1.0, 0.95, 1.0), 9, 5, "toon", 0.03)
	mb.box_base(base + Vector3(0.0, 0.75, 0.0), Vector3(0.2, 0.2, 0.2), Palette.GOLD, Vector3(0.0, yaw_deg, 0.0), "toon", 0.022)
	mb.cone(base + Vector3(0.0, 0.95, 0.0), 0.16, 0.46, Palette.GOLD_BRIGHT, 8, Vector3.ZERO, "toon", 0.022)
