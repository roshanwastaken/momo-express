class_name MomoMahalBuilder
extends StaticBody3D
## The hero restaurant of Momo Chowk: brick-and-timber facade, striped awning,
## glowing shop windows and a big MOMO MAHAL sign. Front faces local +Z.

const W := 14.4
const D := 7.0
const BASE_H := 0.42
const GROUND_H := 3.5
const UPPER_H := 3.05
const OUTLINE := 0.06


func _ready() -> void:
	var mb := MeshBuilder.new()
	var body_h := GROUND_H + UPPER_H
	var top_y := BASE_H + body_h

	# Plinth and main brick volume
	mb.box_base(Vector3.ZERO, Vector3(W + 0.7, BASE_H, D + 0.8), Palette.STONE_LIGHT.darkened(0.08), Vector3.ZERO, "toon", OUTLINE)
	mb.box_base(Vector3(0.0, BASE_H, 0.0), Vector3(W, body_h, D), Palette.BRICK, Vector3.ZERO, "toon", OUTLINE)
	# Floor band and top cornice
	var band_y := BASE_H + GROUND_H
	mb.box(Vector3(0.0, band_y, 0.0), Vector3(W + 0.16, 0.22, D + 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.035)
	mb.box(Vector3(0.0, band_y + 0.16, 0.0), Vector3(W + 0.2, 0.09, D + 0.2), Palette.GOLD, Vector3.ZERO, "toon", 0.018)
	mb.box(Vector3(0.0, top_y - 0.13, 0.0), Vector3(W + 0.34, 0.26, D + 0.34), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.04)

	# Corner posts and a few exposed brick accent bands
	for side in [-1.0, 1.0]:
		var px: float = side * (W * 0.5 - 0.2)
		mb.box(Vector3(px, BASE_H + body_h * 0.5, D * 0.5 + 0.03), Vector3(0.36, body_h - 0.2, 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.028)
		mb.box(Vector3(px, BASE_H + body_h * 0.5, -D * 0.5 - 0.03), Vector3(0.36, body_h - 0.2, 0.16), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.028)
	for i in range(4):
		var bx: float = -W * 0.5 + 1.4 + float(i) * 3.85
		mb.box(Vector3(bx, band_y + 0.72, D * 0.5 + 0.015), Vector3(0.55, 0.5, 0.05), Palette.BRICK_DARK, Vector3.ZERO, "toon")
		mb.box(Vector3(bx, band_y + 0.9, D * 0.5 + 0.02), Vector3(0.37, 0.5, 0.05), Palette.BRICK_WARM, Vector3.ZERO, "toon")

	_build_ground_front(mb, band_y)
	_build_awning(mb)
	_build_sign(mb)
	_build_upper_floor(mb)
	_build_sides(mb)
	_build_back(mb)
	_build_roof(mb, top_y)

	add_child(mb.build_instance("MomoMahalMesh"))

	var label := Label3D.new()
	label.name = "MahalSign"
	label.text = "MOMO MAHAL"
	label.font = Fonts.baloo_bold()
	label.font_size = 112
	label.pixel_size = 0.0078
	label.modulate = Color("#ffe08a")
	label.outline_modulate = Palette.INK
	label.outline_size = 16
	label.shaded = false
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.width = 1440.0
	label.position = Vector3(0.0, 4.02, D * 0.5 + 0.285)
	add_child(label)

	var shape := BoxShape3D.new()
	shape.size = Vector3(W + 0.7, 10.2, D + 1.0)
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, 5.1, 0.0)
	add_child(col)
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _build_ground_front(mb: MeshBuilder, band_y: float) -> void:
	var z := D * 0.5
	# Central double door with warm glowing transom
	mb.box(Vector3(0.0, BASE_H + 1.3, z + 0.06), Vector3(2.55, 2.6, 0.2), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.045)
	mb.box(Vector3(0.0, BASE_H + 2.56, z + 0.19), Vector3(1.95, 0.42, 0.08), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
	for side in [-1.0, 1.0]:
		mb.box(Vector3(side * 0.52, BASE_H + 1.16, z + 0.19), Vector3(0.92, 2.1, 0.09), Color("#6e3b26"), Vector3.ZERO, "toon", 0.025)
		mb.box(Vector3(side * 0.52, BASE_H + 1.58, z + 0.245), Vector3(0.68, 0.72, 0.04), Color("#84492d"), Vector3.ZERO, "toon")
		mb.box(Vector3(side * 0.52, BASE_H + 0.68, z + 0.245), Vector3(0.68, 0.58, 0.04), Color("#84492d"), Vector3.ZERO, "toon")
		mb.sphere(Vector3(side * 0.14, BASE_H + 1.1, z + 0.28), 0.065, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 4, "toon")
		mb.box(Vector3(side * 1.26, BASE_H + 1.32, z + 0.15), Vector3(0.16, 2.5, 0.22), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, BASE_H + 2.78, z + 0.15), Vector3(2.9, 0.2, 0.26), Palette.GOLD, Vector3.ZERO, "toon", 0.035)
	# A little torana-style gold crest over the door
	mb.sphere(Vector3(0.0, BASE_H + 3.05, z + 0.24), 0.28, Palette.GOLD_BRIGHT, Vector3(1.2, 0.85, 0.5), 9, 5, "toon", 0.03)
	# Door step
	mb.box_base(Vector3(0.0, 0.0, z + 0.48), Vector3(3.1, 0.36, 0.8), Palette.STONE, Vector3.ZERO, "toon", 0.04)
	# Marigold garlands across the door frame
	for i in range(9):
		var gx := -1.32 + float(i) * 0.33
		var col := Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD
		mb.sphere(Vector3(gx, BASE_H + 2.17 - absf(gx) * 0.12, z + 0.32), 0.115, col, Vector3.ONE, 7, 4, "toon")

	# Big glowing shop windows either side of the door
	for side in [-1.0, 1.0]:
		var wx: float = side * 4.65
		var ww := 4.35
		var wh := 1.92
		var wy := BASE_H + 1.72
		# Timber frame
		mb.box(Vector3(wx, wy, z + 0.05), Vector3(ww + 0.34, wh + 0.38, 0.18), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.04)
		# Warm glass
		mb.box(Vector3(wx, wy, z + 0.15), Vector3(ww, wh, 0.08), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		# Mullions
		for i in range(1, 4):
			var mx := wx - ww * 0.5 + ww * float(i) / 4.0
			mb.box(Vector3(mx, wy, z + 0.205), Vector3(0.09, wh, 0.06), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		mb.box(Vector3(wx, wy, z + 0.205), Vector3(ww, 0.1, 0.06), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		# Bottom timber panel + thick counter sill
		mb.box(Vector3(wx, BASE_H + 0.42, z + 0.12), Vector3(ww + 0.2, 0.55, 0.16), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.03)
		mb.box(Vector3(wx, wy - wh * 0.5 - 0.22, z + 0.27), Vector3(ww + 0.55, 0.16, 0.46), Palette.STONE_LIGHT, Vector3.ZERO, "toon", 0.035)
		# Steamer stacks and jars in the window display
		for i in range(3):
			var sx := wx - ww * 0.32 + float(i) * 1.28
			for tier in range(3):
				var r := 0.34 - float(tier) * 0.035
				mb.cylinder(Vector3(sx, wy - 0.62 + float(tier) * 0.22, z + 0.26), r, r, 0.2, Palette.STACK_BASKET if tier < 2 else Palette.STACK_LID, 10, Vector3.ZERO, "toon")
		# Brass hanging lamps
		mb.limb(Vector3(wx, band_y - 0.08, z + 0.28), Vector3(wx, band_y - 0.52, z + 0.28), 0.03, Palette.WOOD_DARK, 5, "toon")
		mb.cylinder(Vector3(wx, band_y - 0.7, z + 0.28), 0.16, 0.25, 0.32, Palette.GOLD, 9, Vector3.ZERO, "toon", 0.025)
		mb.sphere(Vector3(wx, band_y - 0.86, z + 0.28), 0.14, Palette.GOLD_BRIGHT, Vector3(1.0, 0.8, 1.0), 8, 5, "glow_cream")

	# Flanking brass wall lamps
	for side in [-1.0, 1.0]:
		var lx: float = side * 7.05
		mb.box(Vector3(lx, BASE_H + 2.2, z + 0.08), Vector3(0.24, 0.5, 0.14), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		mb.sphere(Vector3(lx, BASE_H + 2.5, z + 0.22), 0.2, Color("#ffd27a"), Vector3.ONE, 9, 5, "glow_warm")


func _build_awning(mb: MeshBuilder) -> void:
	var z_front := D * 0.5
	var aw_w := W - 0.2
	var stripes := 18
	var sw := aw_w / float(stripes)
	var out := 2.15
	var attach_y := BASE_H + GROUND_H - 0.08
	var tilt := 15.0
	var ang := deg_to_rad(tilt)
	# Centre so the high edge meets the wall at attach_y.
	var center_y := attach_y - sin(ang) * out * 0.5
	var center_z := z_front + 0.08 + cos(ang) * out * 0.5
	var outer_y := attach_y - sin(ang) * out
	var outer_z := z_front + 0.08 + cos(ang) * out
	for i in range(stripes):
		var sx := -aw_w * 0.5 + sw * (float(i) + 0.5)
		var col := Palette.MARIGOLD if i % 2 == 0 else Palette.CLOTH_RED
		mb.box(Vector3(sx, center_y, center_z), Vector3(sw + 0.004, 0.08, out), col, Vector3(tilt, 0.0, 0.0), "cloth", 0.028)
		# Scalloped valance along the outer edge
		mb.box(Vector3(sx, outer_y - 0.19, outer_z - 0.01), Vector3(sw * 0.82, 0.3, 0.05), col.darkened(0.05), Vector3.ZERO, "cloth", 0.024)
	# Gold fringe under the valance
	mb.box(Vector3(0.0, outer_y - 0.37, outer_z - 0.01), Vector3(aw_w, 0.06, 0.06), Palette.GOLD_BRIGHT, Vector3.ZERO, "toon", 0.02)
	# Slender iron support rods
	for side in [-1.0, 1.0]:
		var rx: float = side * (aw_w * 0.5 - 0.25)
		mb.limb(Vector3(rx, attach_y + 0.55, z_front + 0.06), Vector3(rx, outer_y + 0.02, outer_z - 0.05), 0.04, Palette.WOOD_DARK, 6, "toon", 0.015)
	# A string of marigold lights across the eave
	for i in range(25):
		var gx := -aw_w * 0.5 + aw_w * float(i) / 24.0
		var gz := z_front + 0.28
		var gy := attach_y + 0.06
		var col := Palette.MARIGOLD_LIGHT if i % 3 == 0 else Palette.MARIGOLD
		mb.sphere(Vector3(gx, gy, gz), 0.1, col, Vector3.ONE, 6, 4, "toon")


func _build_sign(mb: MeshBuilder) -> void:
	var z := D * 0.5
	var board_w := 11.8
	var board_h := 1.16
	var board_y := 4.04
	# Backing board with gold frame
	mb.box(Vector3(0.0, board_y, z + 0.14), Vector3(board_w, board_h, 0.18), Color("#5b1c2a"), Vector3.ZERO, "toon", 0.045)
	mb.box(Vector3(0.0, board_y + board_h * 0.5 + 0.08, z + 0.17), Vector3(board_w + 0.34, 0.15, 0.24), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, board_y - board_h * 0.5 - 0.08, z + 0.17), Vector3(board_w + 0.34, 0.15, 0.24), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
	for side in [-1.0, 1.0]:
		mb.box(Vector3(side * (board_w * 0.5 + 0.09), board_y, z + 0.17), Vector3(0.18, board_h + 0.1, 0.24), Palette.GOLD, Vector3.ZERO, "toon", 0.03)
		# Round marigold lamp medallions flanking the sign
		var lx: float = side * (board_w * 0.5 + 0.75)
		mb.cylinder(Vector3(lx, board_y, z + 0.14), 0.42, 0.42, 0.18, Palette.GOLD, 12, Vector3(90.0, 0.0, 0.0), "toon", 0.035)
		mb.cylinder(Vector3(lx, board_y, z + 0.25), 0.31, 0.31, 0.06, Palette.CLOTH_RED, 12, Vector3(90.0, 0.0, 0.0), "toon")
		mb.sphere(Vector3(lx, board_y, z + 0.3), 0.19, Palette.GOLD_BRIGHT, Vector3.ONE, 9, 5, "glow_cream")
	# A crown of little gold triangles like a torana
	for i in range(7):
		var tx := -2.4 + float(i) * 0.8
		var th := 0.34 if i % 2 == 0 else 0.24
		mb.triangle(
			Vector3(tx - 0.24, board_y + board_h * 0.5 + 0.2, z + 0.2),
			Vector3(tx + 0.24, board_y + board_h * 0.5 + 0.2, z + 0.2),
			Vector3(tx, board_y + board_h * 0.5 + 0.2 + th, z + 0.2),
			Palette.GOLD_BRIGHT, "toon", Vector3(0.0, 0.0, 1.0))


func _build_upper_floor(mb: MeshBuilder) -> void:
	var z := D * 0.5
	var row_y := BASE_H + GROUND_H + 1.62
	var xs := [-5.25, -2.65, 0.0, 2.65, 5.25]
	for i in range(xs.size()):
		var wx: float = xs[i]
		mb.box(Vector3(wx, row_y, z + 0.05), Vector3(1.52, 1.86, 0.14), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.035)
		mb.box(Vector3(wx, row_y, z + 0.135), Vector3(1.16, 1.5, 0.07), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		# Newari lattice
		for k in range(1, 3):
			mb.box(Vector3(wx - 0.58 + 1.16 * float(k) / 3.0, row_y, z + 0.18), Vector3(0.06, 1.5, 0.05), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		for k in range(1, 3):
			mb.box(Vector3(wx, row_y - 0.75 + 1.5 * float(k) / 3.0, z + 0.18), Vector3(1.16, 0.06, 0.05), Palette.WOOD_DARK, Vector3.ZERO, "toon")
		mb.box(Vector3(wx, row_y - 1.0, z + 0.2), Vector3(1.82, 0.14, 0.34), Palette.STONE_LIGHT.darkened(0.08), Vector3.ZERO, "toon", 0.025)
		# Little marigold pot on alternating sills
		if i % 2 == 0:
			mb.sphere(Vector3(wx + 0.35, row_y - 0.8, z + 0.33), 0.16, Palette.LEAF, Vector3(1.2, 0.8, 0.9), 7, 4, "toon")
			mb.sphere(Vector3(wx + 0.4, row_y - 0.68, z + 0.4), 0.11, Palette.MARIGOLD_LIGHT, Vector3.ONE, 7, 4, "toon")

	# Central timber balcony over the sign
	var bal_y := BASE_H + GROUND_H + 0.98
	var bal_w := 7.0
	mb.box(Vector3(0.0, bal_y, z + 0.5), Vector3(bal_w, 0.16, 1.05), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.045)
	for side in [-1.0, 1.0]:
		mb.box(Vector3(side * (bal_w * 0.5 - 0.08), bal_y + 0.52, z + 0.95), Vector3(0.14, 0.95, 0.14), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.022)
		mb.box(Vector3(side * (bal_w * 0.5 - 0.08), bal_y + 0.98, z + 0.53), Vector3(0.12, 0.12, 0.95), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.022)
	mb.box(Vector3(0.0, bal_y + 0.98, z + 1.0), Vector3(bal_w, 0.12, 0.14), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.025)
	mb.box(Vector3(0.0, bal_y + 0.5, z + 1.0), Vector3(bal_w, 0.08, 0.09), Palette.WOOD, Vector3.ZERO, "toon")
	for i in range(11):
		var bx := -bal_w * 0.5 + 0.2 + float(i) * (bal_w - 0.4) / 10.0
		mb.box(Vector3(bx, bal_y + 0.55, z + 1.0), Vector3(0.075, 0.86, 0.075), Palette.WOOD, Vector3.ZERO, "toon", 0.012)
	# A marigold garland along the balcony rail
	for i in range(19):
		var gx := -bal_w * 0.5 + 0.2 + float(i) * (bal_w - 0.4) / 18.0
		var col := Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD
		mb.sphere(Vector3(gx, bal_y + 0.7 - sin(float(i) / 18.0 * PI) * 0.25, z + 1.07), 0.105, col, Vector3.ONE, 6, 4, "toon")


func _build_sides(mb: MeshBuilder) -> void:
	var hw := W * 0.5
	var row_y := BASE_H + GROUND_H + 1.62
	for side in [-1.0, 1.0]:
		var x: float = side * hw
		for z in [-1.7, 0.0, 1.7]:
			mb.box(Vector3(x + side * 0.05, row_y, z), Vector3(0.14, 1.72, 1.25), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
			mb.box(Vector3(x + side * 0.13, row_y, z), Vector3(0.07, 1.36, 0.94), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		# Ground floor side window and a service door
		mb.box(Vector3(x + side * 0.05, BASE_H + 1.72, 0.6), Vector3(0.14, 1.75, 2.0), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
		mb.box(Vector3(x + side * 0.13, BASE_H + 1.72, 0.6), Vector3(0.07, 1.4, 1.65), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		mb.box(Vector3(x + side * 0.05, BASE_H + 1.25, -1.9), Vector3(0.14, 2.35, 1.1), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
		mb.box(Vector3(x + side * 0.13, BASE_H + 1.2, -1.9), Vector3(0.07, 2.08, 0.84), Color("#6e3b26"), Vector3.ZERO, "toon")
		# Downpipe
		mb.limb(Vector3(x + side * 0.1, BASE_H, -D * 0.5 + 0.25), Vector3(x + side * 0.1, BASE_H + GROUND_H + UPPER_H - 0.1, -D * 0.5 + 0.25), 0.06, Palette.PATINA.darkened(0.2), 6, "toon")


func _build_back(mb: MeshBuilder) -> void:
	var z := -D * 0.5
	# Back door + a couple of windows so the building reads from the flyover/north.
	mb.box(Vector3(0.0, BASE_H + 1.25, z - 0.06), Vector3(1.25, 2.3, 0.14), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, BASE_H + 1.2, z - 0.14), Vector3(0.92, 2.0, 0.06), Color("#6e3b26"), Vector3.ZERO, "toon")
	for side in [-1.0, 1.0]:
		for bx in [3.6, 5.6]:
			var px: float = side * bx
			mb.box(Vector3(px, BASE_H + 2.45, z - 0.05), Vector3(1.35, 1.45, 0.12), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.03)
			mb.box(Vector3(px, BASE_H + 2.45, z - 0.12), Vector3(1.0, 1.1, 0.06), Color("#ffd27a"), Vector3.ZERO, "glow_warm")


func _build_roof(mb: MeshBuilder, top_y: float) -> void:
	var roof_w := W + 1.9
	var roof_d := D + 1.9
	var roof_h := 2.85
	var eave_y := top_y + 0.05
	mb.box(Vector3(0.0, eave_y, 0.0), Vector3(roof_w - 0.18, 0.22, roof_d - 0.18), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.05)
	# Rafter ends across the front eave
	for i in range(11):
		var rx := -W * 0.5 + 0.55 + float(i) * (W - 1.1) / 10.0
		mb.box(Vector3(rx, eave_y - 0.06, roof_d * 0.5 - 0.12), Vector3(0.17, 0.2, 0.46), Palette.WOOD, Vector3.ZERO, "toon", 0.02)
	mb.gable_roof(Vector3(0.0, eave_y + 0.1, 0.0), roof_w, roof_d, roof_h, Palette.ROOF_TILE, Vector3.ZERO, 0.08, true)
	var ridge_y := eave_y + 0.1 + roof_h
	mb.box(Vector3(0.0, ridge_y + 0.02, 0.0), Vector3(roof_w + 0.1, 0.2, 0.36), Palette.ROOF_TILE_DARK, Vector3.ZERO, "toon", 0.04)
	# Tile ribs on both slopes
	var ribs := 12
	var slope_len := sqrt(pow(roof_d * 0.5, 2.0) + roof_h * roof_h)
	var ang := rad_to_deg(atan2(roof_h, roof_d * 0.5))
	for i in range(ribs):
		var rx := -roof_w * 0.5 + roof_w * (float(i) + 0.5) / float(ribs)
		for side in [-1.0, 1.0]:
			var mid_y := eave_y + 0.1 + roof_h * 0.5 + 0.035
			var mid_z: float = roof_d * 0.25 * side
			mb.box(Vector3(rx, mid_y + 0.02, mid_z), Vector3(0.08, 0.08, slope_len * 0.96), Palette.ROOF_TILE_DARK if i % 2 == 0 else Palette.ROOF_TILE_WARM, Vector3(ang * side, 0.0, 0.0), "toon")
	# Gold ridge finials at both ends and the centre
	for side in [-1.0, 1.0]:
		var fx: float = side * (roof_w * 0.5 - 0.15)
		mb.cylinder(Vector3(fx, ridge_y + 0.25, 0.0), 0.18, 0.25, 0.5, Palette.GOLD, 9, Vector3.ZERO, "toon", 0.03)
		mb.cone(Vector3(fx, ridge_y + 0.5, 0.0), 0.18, 0.72, Palette.GOLD_BRIGHT, 9, Vector3.ZERO, "toon", 0.025)
	mb.sphere(Vector3(0.0, ridge_y + 0.42, 0.0), 0.36, Palette.GOLD_BRIGHT, Vector3(1.0, 1.15, 1.0), 10, 6, "toon", 0.035)
	mb.cone(Vector3(0.0, ridge_y + 0.7, 0.0), 0.2, 0.75, Palette.GOLD, 9, Vector3.ZERO, "toon", 0.025)
	# Round attic window in the front gable
	mb.cylinder(Vector3(0.0, eave_y + 1.1, roof_d * 0.5 - 0.02), 0.46, 0.46, 0.14, Palette.WOOD_DARK, 14, Vector3(90.0, 0.0, 0.0), "toon", 0.035)
	mb.cylinder(Vector3(0.0, eave_y + 1.1, roof_d * 0.5 + 0.07), 0.32, 0.32, 0.06, Color("#ffd27a"), 14, Vector3(90.0, 0.0, 0.0), "glow_warm")
	mb.box(Vector3(0.0, eave_y + 1.1, roof_d * 0.5 + 0.12), Vector3(0.06, 0.62, 0.04), Palette.WOOD_DARK, Vector3.ZERO, "toon")
	mb.box(Vector3(0.0, eave_y + 1.1, roof_d * 0.5 + 0.12), Vector3(0.62, 0.06, 0.04), Palette.WOOD_DARK, Vector3.ZERO, "toon")
