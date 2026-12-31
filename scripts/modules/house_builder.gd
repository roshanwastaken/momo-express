class_name HouseBuilder
extends StaticBody3D
## Reusable modular Kathmandu house / shop. Front faces local -Z.
## One merged toon mesh (plus a few Label3D signs) and one box collider.

@export var width := 9.0
@export var depth := 8.0
@export var floors := 3
@export var wall_color := Palette.BRICK
@export var trim_color := Palette.WOOD_DARK
@export var roof_color := Palette.ROOF_TILE
@export var accent_color := Palette.PLASTER_TEAL
## 0 = pitched (ridge along X), 1 = flat parapet with water tank, 2 = pitched (ridge along Z).
@export_range(0, 2, 1) var roof_style := 0
@export var shopfront := false
@export var has_balcony := true
@export var side_windows := true
@export var seed := 1
@export var sign_text := ""
@export var awning_color := Palette.CLOTH_RED
@export var wall_band_color := Palette.WOOD_WARM
@export var is_landmark := false

const GROUND_H := 3.25
const UPPER_H := 2.85
const BASE_H := 0.36
const OUTLINE := 0.055

var _mb: MeshBuilder
var _rng := RandomNumberGenerator.new()
var _body_h := 0.0
var _top_y := 0.0


func _ready() -> void:
	_rng.seed = seed * 7919 + 13
	_body_h = GROUND_H + float(maxi(floors - 1, 0)) * UPPER_H
	_top_y = BASE_H + _body_h

	_mb = MeshBuilder.new()
	_build_plinth_and_walls()
	if shopfront:
		_build_shopfront()
	else:
		_build_plain_front()
	_build_upper_windows()
	if has_balcony and floors >= 3 and width >= 7.0:
		_build_balcony()
	_build_roof()
	_build_side_windows()

	var mesh_instance := _mb.build_instance("HouseMesh")
	add_child(mesh_instance)

	if sign_text != "":
		_add_sign_label()

	_add_collider()
	_mark_camera_occluder()


func _mark_camera_occluder() -> void:
	# Layer 1 stays solid for driving; layer 2 lets the chase camera avoid/fade it.
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _add_collider() -> void:
	var shape := BoxShape3D.new()
	var col_h := _top_y + 2.6
	shape.size = Vector3(maxf(width - 0.1, 0.5), col_h, maxf(depth - 0.1, 0.5))
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, col_h * 0.5, 0.0)
	add_child(col)


# ---------------------------------------------------------------------------
# Structure
# ---------------------------------------------------------------------------

func _build_plinth_and_walls() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5

	# Stone plinth
	_mb.box_base(Vector3.ZERO, Vector3(width + 0.18, BASE_H, depth + 0.18), Palette.STONE_DARK.lightened(0.08), Vector3.ZERO, "toon", OUTLINE)
	# Main wall volume
	_mb.box_base(Vector3(0.0, BASE_H, 0.0), Vector3(width, _body_h, depth), wall_color, Vector3.ZERO, "toon", OUTLINE)

	# Floor bands
	for f in range(1, floors):
		var y := BASE_H + GROUND_H + float(f - 1) * UPPER_H
		_mb.box(Vector3(0.0, y, 0.0), Vector3(width + 0.1, 0.16, depth + 0.1), wall_band_color.darkened(0.08), Vector3.ZERO, "toon", 0.028)
	# Top cornice
	_mb.box(Vector3(0.0, _top_y - 0.12, 0.0), Vector3(width + 0.24, 0.24, depth + 0.24), trim_color, Vector3.ZERO, "toon", 0.035)

	# Exposed brick / wood corner posts on the facade
	var post_x := hw - 0.14
	var post_h := _body_h - 0.2
	_mb.box(Vector3(-post_x, BASE_H + post_h * 0.5 + 0.05, -hd - 0.025), Vector3(0.26, post_h, 0.14), trim_color, Vector3.ZERO, "toon", 0.022)
	_mb.box(Vector3(post_x, BASE_H + post_h * 0.5 + 0.05, -hd - 0.025), Vector3(0.26, post_h, 0.14), trim_color, Vector3.ZERO, "toon", 0.022)
	# Subtle brick courses on the front (thin lines between upper floors)
	if floors >= 3:
		var courses := 3
		for i in range(courses):
			var y := BASE_H + GROUND_H + 0.45 + float(i) * 0.42
			if y < _top_y - 0.3:
				var seg_w := width * 0.26
				_mb.box(Vector3(-hw + 0.55 + seg_w * 0.5, y, -hd - 0.015), Vector3(seg_w, 0.055, 0.04), wall_color.darkened(0.22), Vector3.ZERO, "toon")
				_mb.box(Vector3(hw - 0.55 - seg_w * 0.5, y, -hd - 0.015), Vector3(seg_w, 0.055, 0.04), wall_color.darkened(0.22), Vector3.ZERO, "toon")


func _build_plain_front() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var count := clampi(int(width / 2.7), 2, 4)
	var spacing := width / float(count)
	# Door in the middle bay
	var door_x := -hw + spacing * float(count / 2) + spacing * 0.5
	if count % 2 == 0:
		door_x = -hw + spacing * float(count / 2)
	_mb.box(Vector3(door_x, BASE_H + 1.18, -hd - 0.05), Vector3(1.28, 2.36, 0.16), trim_color, Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(door_x, BASE_H + 1.12, -hd - 0.125), Vector3(0.96, 2.1, 0.08), Color("#6b3e2a"), Vector3.ZERO, "toon")
	# Door panels and brass handle
	_mb.box(Vector3(door_x, BASE_H + 1.72, -hd - 0.17), Vector3(0.7, 0.72, 0.04), Color("#7d4c33"), Vector3.ZERO, "toon")
	_mb.box(Vector3(door_x, BASE_H + 0.78, -hd - 0.17), Vector3(0.7, 0.62, 0.04), Color("#7d4c33"), Vector3.ZERO, "toon")
	_mb.sphere(Vector3(door_x + 0.34, BASE_H + 1.16, -hd - 0.2), 0.055, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 4, "toon")
	# Door step
	_mb.box(Vector3(door_x, 0.16, -hd - 0.45), Vector3(1.6, 0.2, 0.7), Palette.STONE, Vector3.ZERO, "toon", 0.035)

	for i in range(count):
		var x := -hw + spacing * (float(i) + 0.5)
		if absf(x - door_x) < spacing * 0.48:
			# Transom window above the door
			_add_window(x, BASE_H + 2.68, -hd, 0.8, 0.42, true, false)
			continue
		_add_window(x, BASE_H + 1.72, -hd, 1.05, 1.35, true, i % 3 == 0)
		if i % 2 == 0:
			_add_flower_box(x, BASE_H + 0.86, -hd - 0.16)


func _build_shopfront() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var shop_w := minf(width * 0.58, 6.4)
	var shop_x := -width * 0.08
	var door_x := minf(shop_x + shop_w * 0.5 + 1.05, hw - 0.85)

	# Big timber shop window with warm glowing panes
	_mb.box(Vector3(shop_x, 1.52, -hd - 0.045), Vector3(shop_w + 0.26, 1.92, 0.14), trim_color, Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(shop_x, 1.52, -hd - 0.125), Vector3(shop_w, 1.64, 0.08), Color("#ffcf78"), Vector3.ZERO, "glow_warm")
	# Wooden mullions
	for i in range(1, 3):
		var mx := shop_x - shop_w * 0.5 + shop_w * float(i) / 3.0
		_mb.box(Vector3(mx, 1.52, -hd - 0.18), Vector3(0.09, 1.64, 0.06), trim_color, Vector3.ZERO, "toon")
	_mb.box(Vector3(shop_x, 1.52, -hd - 0.18), Vector3(shop_w, 0.09, 0.06), trim_color, Vector3.ZERO, "toon")
	# Counter sill
	_mb.box(Vector3(shop_x, 0.62, -hd - 0.24), Vector3(shop_w + 0.45, 0.16, 0.45), Palette.STONE_LIGHT, Vector3.ZERO, "toon", 0.03)
	# Display silhouettes in the window: steamer stack + jars
	for i in range(3):
		var sx := shop_x - shop_w * 0.3 + float(i) * 0.55
		_mb.cylinder(Vector3(sx, 1.02, -hd - 0.2), 0.3, 0.3, 0.2, Palette.STACK_BASKET, 10, Vector3.ZERO, "toon")
		_mb.cylinder(Vector3(sx, 1.23, -hd - 0.2), 0.25, 0.25, 0.18, Palette.STACK_BASKET.lightened(0.1), 10, Vector3.ZERO, "toon")
	# Door
	_mb.box(Vector3(door_x, BASE_H + 1.14, -hd - 0.05), Vector3(1.2, 2.28, 0.16), trim_color, Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(door_x, BASE_H + 1.08, -hd - 0.125), Vector3(0.9, 2.04, 0.08), Color("#6b3e2a"), Vector3.ZERO, "toon")
	_mb.box(Vector3(door_x, BASE_H + 1.6, -hd - 0.17), Vector3(0.62, 0.7, 0.05), Color("#ffd58a"), Vector3.ZERO, "glow_warm")
	_mb.box(Vector3(door_x, BASE_H + 0.74, -hd - 0.17), Vector3(0.62, 0.56, 0.05), Color("#7d4c33"), Vector3.ZERO, "toon")
	_mb.sphere(Vector3(door_x - 0.34, BASE_H + 1.08, -hd - 0.2), 0.055, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 4, "toon")

	# Striped awning sloping over the shop
	var aw_w := minf(width * 0.86, 8.4)
	var stripes := int(maxf(6.0, round(aw_w / 0.55)))
	if stripes % 2 == 1:
		stripes += 1
	var stripe_w := aw_w / float(stripes)
	var awning_out := 1.65
	var awning_y := 2.62
	var tilt := -15.0
	for i in range(stripes):
		var sx := -aw_w * 0.5 + stripe_w * (float(i) + 0.5)
		var col := awning_color if i % 2 == 0 else Palette.CLOTH_WHITE
		_mb.box(Vector3(sx, awning_y, -hd - awning_out * 0.5 + 0.14), Vector3(stripe_w + 0.004, 0.075, awning_out), col, Vector3(tilt, 0.0, 0.0), "cloth", 0.028)
		# Scalloped valance at the outer edge
		_mb.box(Vector3(sx, awning_y - 0.36, -hd - awning_out + 0.12), Vector3(stripe_w * 0.82, 0.24, 0.045), col.darkened(0.05), Vector3.ZERO, "cloth", 0.022)
	# Awning frame rods
	for side in [-1.0, 1.0]:
		var rx: float = side * (aw_w * 0.5 - 0.08)
		_mb.limb(Vector3(rx, awning_y + 0.12, -hd - 0.06), Vector3(rx, awning_y - 0.46, -hd - awning_out + 0.06), 0.035, Palette.METAL, 6, "toon", 0.015)

	# Signboard above the awning
	var sign_w := minf(width * 0.76, 8.4) if is_landmark else minf(width * 0.72, 6.8)
	_mb.box(Vector3(0.0, 3.14, -hd - 0.12), Vector3(sign_w, 0.76, 0.16), trim_color, Vector3.ZERO, "toon", 0.035)
	_mb.box(Vector3(0.0, 3.14, -hd - 0.205), Vector3(sign_w - 0.24, 0.56, 0.04), accent_color.darkened(0.12), Vector3.ZERO, "toon")


func _build_upper_windows() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var count := clampi(int(width / 2.55), 2, 4)
	var spacing := width / float(count)
	for f in range(1, floors):
		var row_center_y := BASE_H + GROUND_H + (float(f - 1) + 0.52) * UPPER_H
		for i in range(count):
			var x := -hw + spacing * (float(i) + 0.5)
			# Leave the balcony door bay clear on the first upper floor.
			if has_balcony and f == 1 and floors >= 3 and absf(x) < 0.9 and count >= 3:
				continue
			var glow := _rng.randf() > 0.34
			_add_window(x, row_center_y, -hd, 1.02, 1.28, glow, _rng.randf() > 0.55)
			if _rng.randf() > 0.62:
				_add_flower_box(x, row_center_y - 0.8, -hd - 0.16)
		# Small decorative ventilation / carved window in the middle
		if floors >= 3 and count == 2:
			_add_window(0.0, row_center_y, -hd, 0.72, 0.95, false, true)


func _add_window(x: float, y: float, front_z: float, w: float, h: float, glow: bool, lattice: bool) -> void:
	# Frame
	_mb.box(Vector3(x, y, front_z - 0.045), Vector3(w + 0.24, h + 0.26, 0.12), trim_color, Vector3.ZERO, "toon", 0.022)
	# Pane
	var pane_col := Color("#ffd27a") if glow else Palette.GLASS.lightened(0.08)
	_mb.box(Vector3(x, y, front_z - 0.115), Vector3(w, h, 0.06), pane_col, Vector3.ZERO, "glow_warm" if glow else "glass")
	# Sill and lintel
	_mb.box(Vector3(x, y - h * 0.5 - 0.17, front_z - 0.18), Vector3(w + 0.4, 0.13, 0.28), trim_color.lightened(0.08), Vector3.ZERO, "toon", 0.02)
	_mb.box(Vector3(x, y + h * 0.5 + 0.18, front_z - 0.13), Vector3(w + 0.38, 0.14, 0.18), trim_color.lightened(0.05), Vector3.ZERO, "toon", 0.02)
	if lattice:
		# Newari-style wooden lattice grid
		var bars := 3
		for i in range(1, bars):
			var bx := x - w * 0.5 + w * float(i) / float(bars)
			_mb.box(Vector3(bx, y, front_z - 0.16), Vector3(0.055, h, 0.05), trim_color, Vector3.ZERO, "toon")
		for j in range(1, 3):
			var by := y - h * 0.5 + h * float(j) / 3.0
			_mb.box(Vector3(x, by, front_z - 0.16), Vector3(w, 0.055, 0.05), trim_color, Vector3.ZERO, "toon")


func _add_flower_box(x: float, y: float, front_z: float) -> void:
	_mb.box(Vector3(x, y, front_z - 0.1), Vector3(1.05, 0.2, 0.28), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.022)
	for i in range(4):
		var fx := x - 0.36 + float(i) * 0.24
		var leaf := Palette.LEAF if i % 2 == 0 else Palette.LEAF_DARK
		_mb.sphere(Vector3(fx, y + 0.15, front_z - 0.11), 0.13, leaf, Vector3(1.15, 0.8, 0.9), 7, 4, "toon")
		var bloom := Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD
		_mb.sphere(Vector3(fx + 0.04, y + 0.25, front_z - 0.2), 0.09, bloom, Vector3.ONE, 7, 4, "toon")


func _build_balcony() -> void:
	var hd := depth * 0.5
	var bal_w := minf(width * 0.6, 4.6)
	var bal_y := BASE_H + GROUND_H + 0.08
	var slab_z := -hd - 0.44
	# Slab
	_mb.box(Vector3(0.0, bal_y, slab_z), Vector3(bal_w, 0.16, 0.98), trim_color.lightened(0.06), Vector3.ZERO, "toon", 0.04)
	# Front and side railing
	var rail_y := bal_y + 0.92
	var rail_z := -hd - 0.88
	_mb.box(Vector3(0.0, rail_y, rail_z), Vector3(bal_w + 0.06, 0.1, 0.12), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.022)
	for side in [-1.0, 1.0]:
		var sx: float = side * (bal_w * 0.5 - 0.03)
		_mb.box(Vector3(sx, rail_y, -hd - 0.46), Vector3(0.12, 0.1, 0.94), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.022)
		for k in range(4):
			var z := -hd - 0.18 - float(k) * 0.22
			_mb.box(Vector3(sx, bal_y + 0.52, z), Vector3(0.075, 0.8, 0.075), Palette.WOOD, Vector3.ZERO, "toon")
	var posts := 6
	for i in range(posts):
		var px := -bal_w * 0.5 + bal_w * float(i) / float(posts - 1)
		_mb.box(Vector3(px, bal_y + 0.52, rail_z), Vector3(0.075, 0.86, 0.075), Palette.WOOD, Vector3.ZERO, "toon", 0.012)
	# Balcony door with glowing glass
	_mb.box(Vector3(0.0, bal_y + 1.25, -hd - 0.045), Vector3(1.12, 2.2, 0.14), trim_color, Vector3.ZERO, "toon", 0.028)
	_mb.box(Vector3(0.0, bal_y + 1.38, -hd - 0.125), Vector3(0.82, 1.42, 0.06), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
	_mb.box(Vector3(0.0, bal_y + 0.56, -hd - 0.125), Vector3(0.82, 0.62, 0.06), Color("#6b3e2a"), Vector3.ZERO, "toon")
	_mb.box(Vector3(0.0, bal_y + 1.38, -hd - 0.165), Vector3(0.06, 1.42, 0.04), trim_color, Vector3.ZERO, "toon")
	# A couple of marigold pots on the balcony
	for side in [-1.0, 1.0]:
		var px: float = side * (bal_w * 0.5 - 0.48)
		_mb.cylinder(Vector3(px, bal_y + 0.28, rail_z + 0.2), 0.18, 0.14, 0.26, Palette.BRICK_WARM, 8, Vector3.ZERO, "toon", 0.02)
		_mb.sphere(Vector3(px, bal_y + 0.5, rail_z + 0.2), 0.22, Palette.LEAF, Vector3(1.0, 0.85, 1.0), 8, 5, "toon")
		_mb.sphere(Vector3(px + 0.05, bal_y + 0.62, rail_z + 0.24), 0.12, Palette.MARIGOLD_LIGHT, Vector3.ONE, 7, 4, "toon")


func _build_roof() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	match roof_style:
		0:
			_build_pitched_roof(true)
		1:
			_build_flat_roof()
		_:
			_build_pitched_roof(false)


func _build_pitched_roof(ridge_along_x: bool) -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var overhang := 0.72
	var roof_w := width + overhang * 2.0
	var roof_d := depth + overhang * 2.0
	if not ridge_along_x:
		# When the ridge runs along Z, the slopes overhang the gable sides a bit less.
		roof_w = width + overhang * 1.1
		roof_d = depth + overhang * 2.0
	var roof_h := clampf((roof_w if ridge_along_x else roof_d) * 0.3, 1.8, 3.1)
	var eave_y := _top_y + 0.04
	# Deep timber eave
	_mb.box(Vector3(0.0, eave_y, 0.0), Vector3(roof_w - 0.15, 0.18, roof_d - 0.15), trim_color, Vector3.ZERO, "toon", 0.04)
	# Rafter ends peeking out under the front eave
	var rafters := maxi(4, int(width / 1.3))
	for i in range(rafters):
		var rx := -hw + width * float(i) / float(rafters - 1)
		_mb.box(Vector3(rx, eave_y - 0.04, -roof_d * 0.5 + 0.12), Vector3(0.14, 0.17, 0.38), Palette.WOOD, Vector3.ZERO, "toon", 0.018)
	# Roof body
	_mb.gable_roof(Vector3(0.0, eave_y + 0.08, 0.0), roof_w, roof_d, roof_h, roof_color, Vector3.ZERO, 0.07, ridge_along_x)
	var ridge_y := eave_y + 0.08 + roof_h
	if ridge_along_x:
		_mb.box(Vector3(0.0, ridge_y + 0.02, 0.0), Vector3(roof_w + 0.08, 0.17, 0.3), Palette.ROOF_TILE_DARK.darkened(0.08), Vector3.ZERO, "toon", 0.03)
		# Tile ridges running down the visible slopes
		var ribs := maxi(4, int(roof_w / 1.25))
		for i in range(ribs):
			var rx := -roof_w * 0.5 + roof_w * (float(i) + 0.5) / float(ribs)
			for side in [-1.0, 1.0]:
				var slope_len := sqrt(pow(roof_d * 0.5, 2.0) + roof_h * roof_h)
				var ang: float = rad_to_deg(atan2(roof_h, roof_d * 0.5)) * float(side)
				var mid_y := eave_y + 0.08 + roof_h * 0.5 + 0.035
				var mid_z: float = roof_d * 0.25 * float(side)
				_mb.box(Vector3(rx, mid_y + 0.02, mid_z), Vector3(0.075, 0.07, slope_len * 0.96), Palette.ROOF_TILE_DARK if i % 2 == 0 else Palette.ROOF_TILE.lightened(0.08), Vector3(ang, 0.0, 0.0), "toon")
		# Small round attic window in the front gable
		_add_attic_window(Vector3(0.0, eave_y + 0.16 + roof_h * 0.34, -roof_d * 0.5 - 0.02))
	else:
		_mb.box(Vector3(0.0, ridge_y + 0.02, 0.0), Vector3(0.3, 0.17, roof_d + 0.08), Palette.ROOF_TILE_DARK.darkened(0.08), Vector3.ZERO, "toon", 0.03)
		# Central front dormer box with a little tiled cap
		var dormer_y := eave_y + 0.55
		_mb.box(Vector3(0.0, dormer_y + 0.38, -hd - 0.34), Vector3(2.0, 1.3, 1.1), wall_color, Vector3.ZERO, "toon", 0.045)
		_mb.gable_roof(Vector3(0.0, dormer_y + 1.03, -hd - 0.34), 1.1, 2.4, 0.7, roof_color, Vector3.ZERO, 0.045, false)
		_add_window(0.0, dormer_y + 0.34, -hd - 0.89, 0.85, 0.72, true, false)


func _add_attic_window(pos: Vector3) -> void:
	# Round wood-rimmed attic vent / window on the front gable.
	_mb.cylinder(pos, 0.36, 0.36, 0.12, trim_color, 12, Vector3(90.0, 0.0, 0.0), "toon", 0.025)
	_mb.cylinder(pos + Vector3(0.0, 0.0, -0.075), 0.25, 0.25, 0.06, Color("#ffd27a"), 12, Vector3(90.0, 0.0, 0.0), "glow_warm")
	_mb.box(pos + Vector3(0.0, 0.0, -0.11), Vector3(0.06, 0.5, 0.04), trim_color, Vector3.ZERO, "toon")
	_mb.box(pos + Vector3(0.0, 0.0, -0.11), Vector3(0.5, 0.06, 0.04), trim_color, Vector3.ZERO, "toon")


func _build_flat_roof() -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var slab_y := _top_y + 0.06
	# Roof slab
	_mb.box(Vector3(0.0, slab_y, 0.0), Vector3(width + 0.26, 0.2, depth + 0.26), trim_color.lightened(0.05), Vector3.ZERO, "toon", 0.045)
	# Parapet
	var par_h := 0.6
	var par_t := 0.22
	var top_par_y := slab_y + 0.1 + par_h * 0.5
	_mb.box(Vector3(0.0, top_par_y, -hd - 0.02), Vector3(width + 0.26, par_h, par_t), wall_color.lightened(0.04), Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(0.0, top_par_y, hd + 0.02), Vector3(width + 0.26, par_h, par_t), wall_color.lightened(0.04), Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(-hw - 0.02, top_par_y, 0.0), Vector3(par_t, par_h, depth + 0.26), wall_color.lightened(0.04), Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(hw + 0.02, top_par_y, 0.0), Vector3(par_t, par_h, depth + 0.26), wall_color.lightened(0.04), Vector3.ZERO, "toon", 0.03)
	# Parapet cap
	var cap_y := slab_y + 0.1 + par_h + 0.04
	_mb.box(Vector3(0.0, cap_y, -hd - 0.02), Vector3(width + 0.36, 0.09, 0.32), Palette.STONE_LIGHT, Vector3.ZERO, "toon", 0.02)
	_mb.box(Vector3(0.0, cap_y, hd + 0.02), Vector3(width + 0.36, 0.09, 0.32), Palette.STONE_LIGHT, Vector3.ZERO, "toon", 0.02)
	# Rooftop stairwell / storeroom
	var room_w := 2.3
	var room_h := 2.15
	var room_d := 2.0
	var rx := -width * 0.22
	var rz := depth * 0.12
	_mb.box_base(Vector3(rx, slab_y + 0.1, rz), Vector3(room_w, room_h, room_d), wall_color.lightened(0.06), Vector3.ZERO, "toon", 0.045)
	_mb.box(Vector3(rx, slab_y + 0.1 + room_h + 0.08, rz), Vector3(room_w + 0.3, 0.16, room_d + 0.3), roof_color, Vector3.ZERO, "toon", 0.035)
	# Roof room door
	_mb.box(Vector3(rx, slab_y + 0.1 + 0.9, rz - room_d * 0.5 - 0.03), Vector3(0.86, 1.72, 0.1), trim_color, Vector3.ZERO, "toon", 0.022)
	_mb.box(Vector3(rx, slab_y + 0.1 + 0.86, rz - room_d * 0.5 - 0.085), Vector3(0.66, 1.5, 0.05), Color("#6b3e2a"), Vector3.ZERO, "toon")
	# Water tank on a little stand
	var tx := width * 0.24
	var tz := depth * 0.14
	var stand_h := 0.45
	var tank_y := slab_y + 0.1 + stand_h
	for dx in [-0.38, 0.38]:
		for dz in [-0.38, 0.38]:
			_mb.box(Vector3(tx + dx, slab_y + 0.1 + stand_h * 0.5, tz + dz), Vector3(0.09, stand_h, 0.09), Palette.METAL, Vector3.ZERO, "toon")
	var tank_color := Color("#3f7ca6") if seed % 3 != 0 else Color("#2f333a")
	_mb.cylinder(Vector3(tx, tank_y + 0.62, tz), 0.6, 0.6, 1.15, tank_color, 12, Vector3.ZERO, "toon", 0.04)
	_mb.cylinder(Vector3(tx, tank_y + 1.22, tz), 0.66, 0.66, 0.1, tank_color.lightened(0.15), 12, Vector3.ZERO, "toon", 0.03)
	_mb.box(Vector3(tx, tank_y + 0.02, tz), Vector3(1.24, 0.1, 1.24), Palette.METAL, Vector3.ZERO, "toon", 0.025)
	# Clothesline with a few bright cloths on the open side
	if width >= 8.5:
		var line_z := hd - 0.8
		var line_x0 := 0.9
		var line_x1 := hw - 1.0
		_mb.limb(Vector3(line_x0, slab_y + 1.55, line_z), Vector3(line_x1, slab_y + 1.55, line_z), 0.025, Palette.WOOD_DARK, 5, "toon")
		_mb.limb(Vector3(line_x0, slab_y + 0.1, line_z), Vector3(line_x0, slab_y + 1.6, line_z), 0.04, Palette.WOOD_DARK, 5, "toon")
		_mb.limb(Vector3(line_x1, slab_y + 0.1, line_z), Vector3(line_x1, slab_y + 1.6, line_z), 0.04, Palette.WOOD_DARK, 5, "toon")
		var cloth_colors := [Palette.CLOTH_RED, Palette.CLOTH_BLUE, Palette.CLOTH_YELLOW, Palette.CLOTH_WHITE]
		var n_cloths := clampi(int((line_x1 - line_x0) / 0.7), 2, 4)
		for i in range(n_cloths):
			var cx := lerpf(line_x0 + 0.35, line_x1 - 0.35, float(i) / float(maxi(n_cloths - 1, 1)))
			var col: Color = cloth_colors[(seed + i) % cloth_colors.size()]
			_mb.box(Vector3(cx, slab_y + 1.22, line_z), Vector3(0.5, 0.62, 0.04), col, Vector3(0.0, 0.0, 2.0), "cloth", 0.02)


func _build_side_windows() -> void:
	if not side_windows:
		return
	var hw := width * 0.5
	var hd := depth * 0.5
	var positions := [-depth * 0.24, depth * 0.24]
	for f in range(1, floors):
		var y := BASE_H + GROUND_H + (float(f - 1) + 0.52) * UPPER_H
		for z in positions:
			for side in [-1.0, 1.0]:
				if _rng.randf() < 0.25:
					continue
				var sx: float = side * (hw + 0.045)
				var glow := _rng.randf() > 0.55
				_mb.box(Vector3(sx, y, z), Vector3(0.12, 1.5, 1.25), trim_color, Vector3.ZERO, "toon", 0.02)
				_mb.box(Vector3(sx + side * 0.07, y, z), Vector3(0.06, 1.16, 0.9), Color("#ffd27a") if glow else Palette.GLASS.lightened(0.08), Vector3.ZERO, "glow_warm" if glow else "glass")
	# A side door on one side for lanes
	var door_side := 1.0 if seed % 2 == 0 else -1.0
	var dz := -hd * 0.1
	var dx := door_side * (hw + 0.05)
	_mb.box(Vector3(dx, BASE_H + 1.1, dz), Vector3(0.14, 2.2, 1.16), trim_color, Vector3.ZERO, "toon", 0.025)
	_mb.box(Vector3(dx + door_side * 0.08, BASE_H + 1.05, dz), Vector3(0.07, 1.96, 0.9), Color("#6b3e2a"), Vector3.ZERO, "toon")


func _add_sign_label() -> void:
	var label := Label3D.new()
	label.name = "SignLabel"
	label.text = sign_text
	label.font = Fonts.baloo_bold()
	label.font_size = 64
	label.pixel_size = 0.0082
	label.modulate = Color("#fff1cf")
	label.outline_modulate = Palette.INK
	label.outline_size = 12
	label.shaded = false
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.width = 1000.0
	label.position = Vector3(0.0, 3.14, -depth * 0.5 - 0.25)
	label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(label)
