class_name StupaBuilder
extends StaticBody3D
## Whitewashed Nepali stupa with Buddha eyes and a golden spire.


func _ready() -> void:
	var mb := MeshBuilder.new()
	_build(mb)
	add_child(mb.build_instance("StupaMesh"))
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 5.6, 3.2)
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, 2.8, 0.0)
	add_child(col)
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _build(mb: MeshBuilder) -> void:
	# Stepped square base
	mb.box_base(Vector3.ZERO, Vector3(3.5, 0.34, 3.5), Palette.STONE, Vector3.ZERO, "toon", 0.045)
	mb.box_base(Vector3(0.0, 0.34, 0.0), Vector3(2.9, 0.36, 2.9), Palette.WHITE, Vector3.ZERO, "toon", 0.045)
	mb.box_base(Vector3(0.0, 0.7, 0.0), Vector3(2.25, 0.34, 2.25), Palette.WHITE.darkened(0.05), Vector3.ZERO, "toon", 0.04)
	# Dome
	mb.sphere(Vector3(0.0, 1.04, 0.0), 1.32, Palette.WHITE, Vector3(1.0, 0.82, 1.0), 16, 8, "toon", 0.045)
	# Marigold garland around the dome base
	for i in range(14):
		var a := TAU * float(i) / 14.0
		var col := Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD
		mb.sphere(Vector3(cos(a) * 1.25, 1.08 + sin(a * 2.0) * 0.025, sin(a) * 1.25), 0.13, col, Vector3.ONE, 6, 4, "toon")
	# Harmika (square tower with Buddha eyes)
	mb.box_base(Vector3(0.0, 1.9, 0.0), Vector3(1.05, 1.18, 1.05), Palette.WHITE.darkened(0.03), Vector3.ZERO, "toon", 0.045)
	mb.box(Vector3(0.0, 2.74, 0.0), Vector3(1.25, 0.16, 1.25), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
	# Eyes on all four faces
	for side in range(4):
		var ang := float(side) * PI * 0.5
		var outward := Vector3(sin(ang), 0.0, cos(ang))
		var right := Vector3(cos(ang), 0.0, -sin(ang))
		var base := Vector3(0.0, 2.42, 0.0) + outward * 0.545
		# Eyes (white + dark pupil) and the gold "third eye" curl
		for sx in [-0.22, 0.22]:
			mb.sphere(base + right * sx, 0.155, Palette.WHITE, Vector3(1.0, 0.62, 0.3), 8, 4, "toon")
			mb.sphere(base + right * sx + outward * 0.04 + Vector3(0.0, 0.0, 0.0), 0.085, Palette.INK, Vector3(0.8, 0.8, 0.4), 7, 4, "toon")
		# Nose / third eye mark
		mb.box(base + Vector3(0.0, 0.12, 0.0), Vector3(0.12, 0.28, 0.12), Palette.GOLD, Vector3(0.0, rad_to_deg(ang), 0.0), "toon")
		mb.sphere(base + Vector3(0.0, 0.36, 0.0), 0.075, Palette.CLOTH_RED, Vector3(1.0, 1.3, 0.5), 7, 4, "toon")
	# Spire: 13 golden rings simplified into a stack
	mb.cylinder(Vector3(0.0, 2.92, 0.0), 0.62, 0.72, 0.18, Palette.BRASS, 12, Vector3.ZERO, "toon", 0.03)
	for i in range(8):
		var y := 3.05 + float(i) * 0.2
		var r := 0.5 - float(i) * 0.045
		mb.cylinder(Vector3(0.0, y, 0.0), r, r + 0.02, 0.09, Palette.GOLD, 12, Vector3.ZERO, "toon", 0.022)
	mb.cone(Vector3(0.0, 4.68, 0.0), 0.22, 0.95, Palette.GOLD_BRIGHT, 10, Vector3.ZERO, "toon", 0.028)
	mb.sphere(Vector3(0.0, 5.7, 0.0), 0.13, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 5, "glow_cream")
	# Small offering bowls at the base
	for side in [-1.0, 1.0]:
		mb.cylinder(Vector3(side * 1.35, 0.62, 1.2), 0.26, 0.18, 0.2, Palette.BRASS, 9, Vector3.ZERO, "toon", 0.025)
		mb.sphere(Vector3(side * 1.35, 0.77, 1.2), 0.2, Palette.MARIGOLD, Vector3(1.0, 0.6, 1.0), 8, 5, "toon")
