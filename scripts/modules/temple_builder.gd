class_name TempleBuilder
extends StaticBody3D
## Multi-tier Newari pagoda for Temple Square. Front faces local +Z.

const OUTLINE := 0.065


func _ready() -> void:
	var mb := MeshBuilder.new()
	_build_plinth(mb)
	_build_ground_sanctum(mb)
	_build_tier(mb, 1, 4.08, 4.60, 6.60, 4.9, 9.8, 1.55, Palette.PLASTER_CREAM, Palette.PATINA)
	_build_tier(mb, 2, 6.60, 7.00, 8.75, 3.3, 7.7, 1.30, Palette.PLASTER_OCHRE, Palette.PATINA.darkened(0.08))
	_build_top_roof(mb, 8.75)
	_build_finial(mb, 10.2)
	_build_corner_bells(mb)
	var inst := mb.build_instance("TempleMesh")
	add_child(inst)

	var shape := BoxShape3D.new()
	shape.size = Vector3(10.8, 12.0, 10.8)
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, 6.0, 0.0)
	add_child(col)
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _build_plinth(mb: MeshBuilder) -> void:
	# Three stepped stone terraces.
	var sizes := [10.8, 9.8, 8.8]
	var cols := [Palette.STONE_DARK, Palette.STONE, Palette.STONE_LIGHT]
	for i in range(3):
		var s: float = sizes[i]
		mb.box_base(Vector3(0.0, float(i) * 0.36, 0.0), Vector3(s, 0.36, s), cols[i], Vector3.ZERO, "toon", 0.06)
	# A band of marigold / vermilion offering along the south terrace edge.
	mb.box(Vector3(0.0, 0.72, 4.92), Vector3(6.0, 0.16, 0.12), Palette.MARIGOLD, Vector3.ZERO, "toon", 0.025)
	for i in range(7):
		var x := -2.7 + float(i) * 0.9
		mb.sphere(Vector3(x, 0.9, 4.94), 0.15, Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.CLOTH_RED, Vector3.ONE, 7, 4, "toon")
	# Stone lions / guardian posts at the foot of the front steps.
	for side in [-1.0, 1.0]:
		var lx: float = side * 3.9
		mb.box_base(Vector3(lx, 0.0, 5.25), Vector3(0.95, 0.7, 0.95), Palette.STONE_DARK, Vector3.ZERO, "toon", 0.04)
		mb.box(Vector3(lx, 0.98, 5.25), Vector3(0.62, 0.62, 0.72), Palette.GOLD.darkened(0.28), Vector3.ZERO, "toon", 0.035)
		mb.sphere(Vector3(lx, 1.42, 5.32), 0.36, Palette.GOLD.darkened(0.15), Vector3(1.0, 0.95, 1.05), 9, 6, "toon", 0.035)
		mb.box(Vector3(lx, 1.36, 5.64), Vector3(0.3, 0.2, 0.18), Palette.GOLD_BRIGHT, Vector3.ZERO, "toon", 0.02)


func _build_ground_sanctum(mb: MeshBuilder) -> void:
	var y0 := 1.08
	# Main brick sanctum
	mb.box_base(Vector3(0.0, y0, 0.0), Vector3(6.6, 3.0, 6.6), Palette.BRICK, Vector3.ZERO, "toon", OUTLINE)
	# Plaster band
	mb.box(Vector3(0.0, y0 + 0.28, 0.0), Vector3(6.74, 0.24, 6.74), Palette.PLASTER_CREAM.darkened(0.05), Vector3.ZERO, "toon", 0.03)
	# Timber corner posts
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.box(Vector3(sx * 3.16, y0 + 1.52, sz * 3.16), Vector3(0.38, 2.95, 0.38), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.035)
	# Carved wooden frieze along the top
	mb.box(Vector3(0.0, y0 + 2.82, 3.38), Vector3(6.3, 0.32, 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, y0 + 2.82, -3.38), Vector3(6.3, 0.32, 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(3.38, y0 + 2.82, 0.0), Vector3(0.16, 0.32, 6.3), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(-3.38, y0 + 2.82, 0.0), Vector3(0.16, 0.32, 6.3), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)

	# Grand doorway facing +Z
	var z := 3.32
	mb.box(Vector3(0.0, y0 + 1.42, z), Vector3(2.95, 2.82, 0.18), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.045)
	mb.box(Vector3(0.0, y0 + 1.34, z + 0.11), Vector3(1.75, 2.3, 0.08), Color("#ffcf78"), Vector3.ZERO, "glow_warm")
	# Double doors, opened slightly
	mb.box(Vector3(-0.72, y0 + 1.32, z + 0.18), Vector3(0.64, 2.16, 0.1), Color("#6e3b26"), Vector3(0.0, 0.0, 0.0), "toon", 0.025)
	mb.box(Vector3(0.72, y0 + 1.32, z + 0.18), Vector3(0.64, 2.16, 0.1), Color("#6e3b26"), Vector3.ZERO, "toon", 0.025)
	# Gold door frame and torana arch
	for side in [-1.0, 1.0]:
		mb.box(Vector3(side * 0.98, y0 + 1.42, z + 0.16), Vector3(0.17, 2.62, 0.2), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
		mb.sphere(Vector3(side * 0.72, y0 + 1.36, z + 0.3), 0.075, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 5, "toon")
	mb.box(Vector3(0.0, y0 + 2.76, z + 0.17), Vector3(2.3, 0.2, 0.22), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
	mb.sphere(Vector3(0.0, y0 + 2.98, z + 0.22), 0.27, Palette.GOLD_BRIGHT, Vector3(1.2, 0.85, 0.6), 9, 5, "toon", 0.03)
	mb.box(Vector3(0.0, y0 + 3.14, z + 0.22), Vector3(1.5, 0.16, 0.2), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
	# Carved lattice windows on the other three sides
	_side_window(mb, Vector3(0.0, y0 + 1.65, -3.34), Vector3(2.0, 1.45, 0.14), Vector3.ZERO)
	_side_window(mb, Vector3(3.34, y0 + 1.65, 0.0), Vector3(0.14, 1.45, 2.0), Vector3.ZERO)
	_side_window(mb, Vector3(-3.34, y0 + 1.65, 0.0), Vector3(0.14, 1.45, 2.0), Vector3.ZERO)


func _side_window(mb: MeshBuilder, pos: Vector3, size: Vector3, _rot: Vector3) -> void:
	# Wood frame, glowing pane and carved lattice bars.
	var is_side := size.x < size.z
	var w := size.z if is_side else size.x
	var h := size.y
	if is_side:
		var dir := signf(pos.x)
		mb.box(pos, Vector3(0.16, h + 0.24, w + 0.24), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
		mb.box(pos + Vector3(dir * 0.09, 0.0, 0.0), Vector3(0.06, h, w), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		for i in range(1, 3):
			mb.box(pos + Vector3(dir * 0.13, 0.0, -w * 0.5 + w * float(i) / 3.0), Vector3(0.05, h, 0.065), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		mb.box(pos + Vector3(dir * 0.13, 0.0, 0.0), Vector3(0.05, 0.065, w), Palette.WOOD_DARK, Vector3.ZERO, "toon")
	else:
		var dir := signf(pos.z)
		mb.box(pos, Vector3(w + 0.24, h + 0.24, 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
		mb.box(pos + Vector3(0.0, 0.0, dir * 0.09), Vector3(w, h, 0.06), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		for i in range(1, 3):
			mb.box(pos + Vector3(-w * 0.5 + w * float(i) / 3.0, 0.0, dir * 0.13), Vector3(0.065, h, 0.05), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		mb.box(pos + Vector3(0.0, 0.0, dir * 0.13), Vector3(w, 0.065, 0.05), Palette.WOOD_DARK, Vector3.ZERO, "toon")


func _build_tier(mb: MeshBuilder, tier: int, roof_base_y: float, body_base_y: float, roof_next_y: float, body_size: float, roof_w: float, roof_h: float, wall_col: Color, roof_col: Color) -> void:
	# Wide pagoda roof with an eave slab
	mb.box(Vector3(0.0, roof_base_y + 0.1, 0.0), Vector3(roof_w + 0.35, 0.22, roof_w + 0.35), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.055)
	mb.pyramid(Vector3(0.0, roof_base_y + 0.2, 0.0), roof_w, roof_w, roof_h, roof_col, Vector3.ZERO, 0.075)
	# Gold eave trim strips
	for side in [-1.0, 1.0]:
		var z: float = side * (roof_w * 0.5 - 0.15)
		mb.box(Vector3(0.0, roof_base_y + 0.22, z), Vector3(roof_w * 0.82, 0.12, 0.16), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		var x: float = side * (roof_w * 0.5 - 0.15)
		mb.box(Vector3(x, roof_base_y + 0.22, 0.0), Vector3(0.16, 0.12, roof_w * 0.82), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
	# Rafter ends peeking out at the front eave
	for i in range(7):
		var rx := -roof_w * 0.36 + roof_w * 0.72 * float(i) / 6.0
		mb.box(Vector3(rx, roof_base_y + 0.02, roof_w * 0.5 - 0.1), Vector3(0.16, 0.14, 0.42), Palette.WOOD, Vector3.ZERO, "toon", 0.018)

	# Upper body rising through the roof
	var body_h := roof_next_y - body_base_y
	mb.box_base(Vector3(0.0, body_base_y, 0.0), Vector3(body_size, body_h, body_size), wall_col, Vector3.ZERO, "toon", OUTLINE)
	# Timber belt
	mb.box(Vector3(0.0, body_base_y + 0.18, 0.0), Vector3(body_size + 0.14, 0.2, body_size + 0.14), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, roof_next_y - 0.2, 0.0), Vector3(body_size + 0.14, 0.22, body_size + 0.14), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
	var h := body_size * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.box(Vector3(sx * (h - 0.12), body_base_y + body_h * 0.5, sz * (h - 0.12)), Vector3(0.26, body_h, 0.26), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
	# Glowing lattice windows on all four sides
	var win_w := body_size * 0.34
	for side in [-1.0, 1.0]:
		_lattice(mb, Vector3(0.0, body_base_y + body_h * 0.52, side * (h + 0.04)), Vector3(win_w, 0.95, 0.1), side > 0.0)
		_lattice(mb, Vector3(side * (h + 0.04), body_base_y + body_h * 0.52, 0.0), Vector3(0.1, 0.95, win_w), side > 0.0, true)
	# Small gold corner knobs on the roof
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.sphere(Vector3(sx * roof_w * 0.36, roof_base_y + 0.55, sz * roof_w * 0.36), 0.16, Palette.GOLD_BRIGHT, Vector3.ONE, 7, 4, "toon", 0.025)


func _lattice(mb: MeshBuilder, pos: Vector3, size: Vector3, outward_pos: bool, side_axis := false) -> void:
	var is_side := size.x < size.z
	if is_side:
		var dir := signf(pos.x)
		mb.box(pos, Vector3(0.14, size.y + 0.22, size.z + 0.22), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
		mb.box(pos + Vector3(dir * 0.08, 0.0, 0.0), Vector3(0.06, size.y, size.z), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		for i in range(1, 3):
			mb.box(pos + Vector3(dir * 0.115, 0.0, -size.z * 0.5 + size.z * float(i) / 3.0), Vector3(0.05, size.y, 0.055), Palette.WOOD_DARK, Vector3.ZERO, "toon")
	else:
		var dir := signf(pos.z)
		mb.box(pos, Vector3(size.x + 0.22, size.y + 0.22, 0.14), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
		mb.box(pos + Vector3(0.0, 0.0, dir * 0.08), Vector3(size.x, size.y, 0.06), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		for i in range(1, 3):
			mb.box(pos + Vector3(-size.x * 0.5 + size.x * float(i) / 3.0, 0.0, dir * 0.115), Vector3(0.055, size.y, 0.05), Palette.WOOD_DARK, Vector3.ZERO, "toon")


func _build_top_roof(mb: MeshBuilder, roof_base_y: float) -> void:
	var roof_w := 5.7
	var roof_h := 1.5
	mb.box(Vector3(0.0, roof_base_y + 0.1, 0.0), Vector3(roof_w + 0.35, 0.22, roof_w + 0.35), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.055)
	mb.pyramid(Vector3(0.0, roof_base_y + 0.2, 0.0), roof_w, roof_w, roof_h, Palette.PATINA.darkened(0.14), Vector3.ZERO, 0.075)
	for side in [-1.0, 1.0]:
		mb.box(Vector3(0.0, roof_base_y + 0.22, side * (roof_w * 0.5 - 0.15)), Vector3(roof_w * 0.82, 0.12, 0.16), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		mb.box(Vector3(side * (roof_w * 0.5 - 0.15), roof_base_y + 0.22, 0.0), Vector3(0.16, 0.12, roof_w * 0.82), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		mb.sphere(Vector3(side * roof_w * 0.36, roof_base_y + 0.55, side * roof_w * 0.36), 0.16, Palette.GOLD_BRIGHT, Vector3.ONE, 7, 4, "toon", 0.025)
	# Front rafter ends
	for i in range(6):
		var rx := -roof_w * 0.34 + roof_w * 0.68 * float(i) / 5.0
		mb.box(Vector3(rx, roof_base_y + 0.02, roof_w * 0.5 - 0.08), Vector3(0.16, 0.14, 0.4), Palette.WOOD, Vector3.ZERO, "toon", 0.018)


func _build_finial(mb: MeshBuilder, base_y: float) -> void:
	# Gold spire with stacked rings and a tall pointed jewel.
	mb.cylinder(Vector3(0.0, base_y + 0.16, 0.0), 0.42, 0.5, 0.32, Palette.GOLD, 12, Vector3.ZERO, "toon", 0.04)
	var ring_ys := [0.46, 0.68, 0.9, 1.12, 1.34]
	for i in range(ring_ys.size()):
		var ry: float = base_y + ring_ys[i]
		var rr := 0.34 - float(i) * 0.04
		mb.cylinder(Vector3(0.0, ry, 0.0), rr, rr, 0.1, Palette.GOLD_BRIGHT, 12, Vector3.ZERO, "toon", 0.022)
	mb.cone(Vector3(0.0, base_y + 1.46, 0.0), 0.2, 1.35, Palette.GOLD_BRIGHT, 10, Vector3.ZERO, "toon", 0.03)
	mb.sphere(Vector3(0.0, base_y + 2.86, 0.0), 0.2, Palette.GOLD_BRIGHT, Vector3.ONE, 9, 5, "glow_cream")


func _build_corner_bells(mb: MeshBuilder) -> void:
	# Small brass bells hanging from the lower roof corners.
	var roof_w := 9.8
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * (roof_w * 0.5 - 0.12)
			var z: float = sz * (roof_w * 0.5 - 0.12)
			var top := Vector3(x, 4.26, z)
			mb.limb(top, top + Vector3(0.0, -0.85, 0.0), 0.03, Palette.WOOD_DARK, 5, "toon")
			mb.cylinder(top + Vector3(0.0, -1.02, 0.0), 0.12, 0.22, 0.34, Palette.GOLD, 9, Vector3.ZERO, "toon", 0.03)
			mb.sphere(top + Vector3(0.0, -1.24, 0.0), 0.09, Palette.GOLD_BRIGHT, Vector3.ONE, 7, 4, "toon")
