class_name BazaarStallBuilder
extends StaticBody3D
## Reusable Kathmandu bazaar stall: striped canopy, wooden counter and goods. Front is +Z.

@export var canopy_color := Palette.CLOTH_RED
@export var trim_color := Palette.CLOTH_GREEN
@export var goods_theme := 0
@export var seed := 1

const W := 4.6
const D := 2.5


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 3571 + 7
	var mb := MeshBuilder.new()
	# Counter body and timber top
	mb.box_base(Vector3(0.0, 0.0, -0.05), Vector3(W - 0.15, 0.92, D - 0.35), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.05)
	mb.box(Vector3(0.0, 0.97, -0.05), Vector3(W, 0.12, D - 0.15), Palette.WOOD_LIGHT, Vector3.ZERO, "toon", 0.035)
	# Front skirt: striped cloth panels
	var panels := 8
	var pw := (W - 0.2) / float(panels)
	for i in range(panels):
		var px := -(W - 0.2) * 0.5 + pw * (float(i) + 0.5)
		var col := trim_color if i % 2 == 0 else Palette.CLOTH_WHITE
		mb.box(Vector3(px, 0.48, D * 0.5 - 0.3), Vector3(pw - 0.02, 0.82, 0.06), col, Vector3.ZERO, "cloth", 0.022)
	# Four canopy posts
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.box(Vector3(sx * (W * 0.5 - 0.16), 1.65, sz * (D * 0.5 - 0.12)), Vector3(0.13, 2.55, 0.13), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.025)
	# Gable canopy in bright cloth
	var canopy_y := 2.62
	mb.gable_roof(Vector3(0.0, canopy_y, 0.0), W + 0.5, D + 0.7, 0.82, canopy_color, Vector3.ZERO, 0.04, true)
	# Ridge cap
	mb.box(Vector3(0.0, canopy_y + 0.82, 0.0), Vector3(W + 0.56, 0.12, 0.22), trim_color, Vector3.ZERO, "toon", 0.022)
	# Scalloped valance on the front and back eaves
	var strips := 8
	var sw := (W + 0.42) / float(strips)
	for i in range(strips):
		var sx := -(W + 0.42) * 0.5 + sw * (float(i) + 0.5)
		var col := trim_color if i % 2 == 0 else Palette.CLOTH_WHITE
		mb.box(Vector3(sx, canopy_y - 0.17, (D + 0.7) * 0.5 - 0.02), Vector3(sw * 0.86, 0.3, 0.05), col, Vector3.ZERO, "cloth", 0.022)
		mb.box(Vector3(sx, canopy_y - 0.17, -(D + 0.7) * 0.5 + 0.02), Vector3(sw * 0.86, 0.3, 0.05), col, Vector3.ZERO, "cloth", 0.022)
	# Hanging lanterns
	for sx in [-1.0, 1.0]:
		var lx: float = sx * (W * 0.5 - 0.1)
		mb.limb(Vector3(lx, canopy_y, (D + 0.7) * 0.5 - 0.08), Vector3(lx, canopy_y - 0.42, (D + 0.7) * 0.5 - 0.08), 0.025, Palette.WOOD_DARK, 5, "toon")
		mb.sphere(Vector3(lx, canopy_y - 0.6, (D + 0.7) * 0.5 - 0.08), 0.2, Color("#ffb84d"), Vector3(1.0, 1.15, 1.0), 9, 5, "glow_warm", 0.025)
		mb.cylinder(Vector3(lx, canopy_y - 0.39, (D + 0.7) * 0.5 - 0.08), 0.09, 0.13, 0.08, Palette.GOLD, 8, Vector3.ZERO, "toon")
	# Marigold garland along the front eave
	for i in range(13):
		var gx := -(W + 0.25) * 0.5 + float(i) * (W + 0.25) / 12.0
		var gy := canopy_y - 0.38 - sin(float(i) / 12.0 * PI) * 0.16
		var col := Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD
		mb.sphere(Vector3(gx, gy, (D + 0.7) * 0.5 - 0.02), 0.11, col, Vector3.ONE, 6, 4, "toon")

	# Goods on the counter top (y = 1.03)
	_build_goods(mb, rng)

	add_child(mb.build_instance("StallMesh"))

	var shape := BoxShape3D.new()
	shape.size = Vector3(W, 2.9, D)
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, 1.45, 0.0)
	add_child(col)
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _build_goods(mb: MeshBuilder, rng: RandomNumberGenerator) -> void:
	var top := 1.03
	# Left: woven basket of fruit / vegetables
	var bx := -1.45
	mb.cylinder(Vector3(bx, top + 0.16, 0.15), 0.46, 0.34, 0.32, Palette.STACK_BASKET, 10, Vector3.ZERO, "toon", 0.03)
	var fruit_cols: Array[Color]
	if goods_theme == 0:
		fruit_cols = [Color("#f28c28"), Palette.CLOTH_RED, Palette.MARIGOLD_LIGHT]
	elif goods_theme == 1:
		fruit_cols = [Palette.LEAF, Palette.MARIGOLD_LIGHT, Palette.CLOTH_GREEN.lightened(0.15)]
	else:
		fruit_cols = [Color("#f26d7d"), Color("#ffd56b"), Palette.CLOTH_RED]
	for i in range(7):
		var a := TAU * float(i) / 7.0
		var r := 0.2 if i > 0 else 0.0
		var c: Color = fruit_cols[(i + seed) % fruit_cols.size()]
		mb.sphere(Vector3(bx + cos(a) * r, top + 0.41 + (0.05 if i == 0 else 0.0), 0.15 + sin(a) * r * 0.7), 0.16, c, Vector3(1.0, 0.92, 1.0), 8, 5, "toon", 0.025)
	# Second smaller basket of greens / spices
	mb.cylinder(Vector3(bx + 1.15, top + 0.13, 0.28), 0.36, 0.27, 0.26, Palette.WOOD_LIGHT, 9, Vector3.ZERO, "toon", 0.03)
	mb.sphere(Vector3(bx + 1.15, top + 0.32, 0.28), 0.36, Palette.LEAF_WARM, Vector3(1.0, 0.55, 1.0), 9, 5, "toon", 0.03)
	mb.sphere(Vector3(bx + 1.05, top + 0.42, 0.24), 0.17, Palette.MARIGOLD, Vector3.ONE, 7, 4, "toon")
	# Centre: fresh momo steamer stack
	var sx := 0.35
	for tier in range(4):
		var r := 0.42 - float(tier) * 0.025
		mb.cylinder(Vector3(sx, top + 0.16 + float(tier) * 0.25, -0.05), r, r, 0.23, Palette.STACK_BASKET if tier < 3 else Palette.STACK_LID, 12, Vector3.ZERO, "toon", 0.03)
		mb.cylinder(Vector3(sx, top + 0.16 + float(tier) * 0.25, -0.05), r + 0.012, r + 0.012, 0.035, Palette.WOOD_DARK, 12, Vector3.ZERO, "toon")
	mb.sphere(Vector3(sx, top + 1.15, -0.05), 0.11, Palette.WOOD_DARK, Vector3(1.0, 0.7, 1.0), 8, 4, "toon")
	# Right: brass pots and stacked jars
	var rx := 1.55
	mb.cylinder(Vector3(rx, top + 0.2, -0.1), 0.36, 0.3, 0.4, Palette.BRASS, 11, Vector3.ZERO, "toon", 0.03)
	mb.cylinder(Vector3(rx, top + 0.44, -0.1), 0.26, 0.36, 0.12, Palette.GOLD, 11, Vector3.ZERO, "toon", 0.022)
	mb.sphere(Vector3(rx, top + 0.53, -0.1), 0.11, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 4, "toon")
	if goods_theme == 2:
		# A tray of bright juju dhau (king curd) clay pots
		for i in range(3):
			var px := rx - 0.7 + float(i) * 0.45
			mb.cylinder(Vector3(px, top + 0.13, 0.5), 0.17, 0.13, 0.24, Palette.BRICK_WARM, 8, Vector3.ZERO, "toon", 0.02)
			mb.cylinder(Vector3(px, top + 0.26, 0.5), 0.18, 0.18, 0.04, Palette.WHITE, 8, Vector3.ZERO, "toon")
	else:
		for i in range(3):
			var px := rx - 0.68 + float(i) * 0.42
			var jar_col: Color = [Palette.PATINA, Palette.CLOTH_RED, Palette.CLOTH_YELLOW][(i + seed) % 3]
			mb.cylinder(Vector3(px, top + 0.2, 0.45), 0.15, 0.13, 0.4, jar_col, 8, Vector3.ZERO, "toon", 0.025)
			mb.cylinder(Vector3(px, top + 0.43, 0.45), 0.1, 0.12, 0.08, Palette.WOOD_DARK, 8, Vector3.ZERO, "toon")
