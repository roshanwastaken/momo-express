extends Node3D
## Lightweight skyline ring outside the playable boundary, merged into a single
## mesh for speed, plus a handful of procedural street trees.

const TREE_SCENE := preload("res://scenes/modules/tree.tscn")

const WALLS := [
	Palette.BRICK, Palette.PLASTER_CREAM, Palette.PLASTER_TEAL, Palette.BRICK_WARM,
	Palette.PLASTER_OCHRE, Palette.PLASTER_ROSE, Palette.PLASTER_BLUE, Palette.PLASTER_MINT,
	Palette.BRICK_DARK, Palette.PLASTER_CREAM,
]
const ROOFS := [
	Palette.ROOF_TILE, Palette.ROOF_TILE_DARK, Palette.ROOF_TILE_WARM,
	Palette.ROOF_TILE, Palette.PATINA, Palette.ROOF_TILE_WARM,
]


func _ready() -> void:
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	_build_row(mb, rng, true, -1.0)
	_build_row(mb, rng, true, 1.0)
	_build_row(mb, rng, false, -1.0)
	_build_row(mb, rng, false, 1.0)
	# Four diagonal corner buildings tie the ring together.
	var corners := [
		[Vector3(-77.4, -0.04, -62.6), -135.0],
		[Vector3(77.4, -0.04, -62.6), 135.0],
		[Vector3(-77.4, -0.04, 62.6), -45.0],
		[Vector3(77.4, -0.04, 62.6), 45.0],
	]
	for i in range(corners.size()):
		var cpos: Vector3 = corners[i][0]
		var cyaw: float = corners[i][1]
		_add_skyline_building(mb, cpos, 11.5, 9.0, 4 + (i % 2), cyaw, i + 90)
	var skyline := mb.build_instance("SkylineMesh")
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skyline)
	_build_outer_trees()


func _build_row(mb: MeshBuilder, rng: RandomNumberGenerator, horizontal: bool, side: float) -> void:
	var cursor := -70.5
	var limit := 70.5
	if not horizontal:
		cursor = -47.0
		limit = 47.0
	var index := 0
	while cursor < limit:
		var w := rng.randf_range(10.0, 14.0)
		if cursor + w > limit:
			break
		var d := rng.randf_range(7.2, 8.5)
		var floors := rng.randi_range(2, 5)
		if index % 4 == 1:
			floors = 4
		var gap := rng.randf_range(0.5, 1.3)
		var center: Vector3
		var yaw: float
		if horizontal:
			var facade := 63.9
			var cz := side * (facade + d * 0.5)
			center = Vector3(cursor + w * 0.5, -0.04, cz)
			yaw = 180.0 if side < 0.0 else 0.0
		else:
			var facade := 80.8
			var cx := side * (facade + d * 0.5)
			center = Vector3(cx, -0.04, cursor + w * 0.5)
			yaw = -90.0 if side < 0.0 else 90.0
		var salt := int(absf(center.x) * 13.0 + absf(center.z) * 17.0) + index * 7 + (50 if side > 0.0 else 0)
		_add_skyline_building(mb, center, w, d, floors, yaw, salt)
		cursor += w + gap
		index += 1


func _add_skyline_building(mb: MeshBuilder, center: Vector3, w: float, d: float, floors: int, yaw_deg: float, salt: int) -> void:
	var wall_col: Color = WALLS[salt % WALLS.size()]
	var roof_col: Color = ROOFS[(salt * 3 + 1) % ROOFS.size()]
	var accent_col: Color = Palette.PLASTER_TEAL if salt % 3 == 0 else Palette.WOOD_DARK
	var trim_col := Palette.WOOD_DARK
	var rot := Vector3(0.0, yaw_deg, 0.0)
	var b := Basis.from_euler(Vector3(0.0, deg_to_rad(yaw_deg), 0.0))

	# Local helper: convert a local offset (relative to building centre) to world.
	var ground_h := 3.35
	var floor_h := 2.85
	var base_h := 0.42
	var body_h := ground_h + float(maxi(floors - 1, 0)) * floor_h
	var top_y := base_h + body_h

	mb.box_base(center, Vector3(w + 0.16, base_h, d + 0.16), Palette.STONE_DARK.lightened(0.05), rot, "toon", 0.06)
	mb.box_base(center + Vector3(0.0, base_h, 0.0), Vector3(w, body_h, d), wall_col, rot, "toon", 0.065)
	mb.box_base(center + Vector3(0.0, top_y - 0.14, 0.0), Vector3(w + 0.26, 0.24, d + 0.26), trim_col, rot, "toon", 0.04)

	# Front windows in local space (front is local -Z).
	var bays := clampi(int(w / 2.65), 2, 5)
	var spacing := w / float(bays)
	var front_z := -d * 0.5
	for f in range(floors):
		# Floor band
		if f > 0:
			var band_y := base_h + ground_h + float(f - 1) * floor_h
			mb.box(center + b * Vector3(0.0, band_y, 0.0), Vector3(w + 0.12, 0.16, d + 0.12), Palette.WOOD_WARM.darkened(0.06), rot, "toon", 0.025)
		for i in range(bays):
			var lx := -w * 0.5 + spacing * (float(i) + 0.5)
			var ly: float
			if f == 0:
				ly = base_h + 1.75
			else:
				ly = base_h + ground_h + (float(f - 1) + 0.52) * floor_h
			var big := f == 0 and i == bays / 2
			var ww := 1.08 if not big else 1.25
			var wh := 1.4 if f > 0 else 1.65
			var frame_pos := center + b * Vector3(lx, ly, front_z - 0.045)
			mb.box(frame_pos, Vector3(ww + 0.24, wh + 0.26, 0.12), trim_col, rot, "toon", 0.02)
			var pane_pos := center + b * Vector3(lx, ly, front_z - 0.115)
			var lit := (salt * 7 + f * 5 + i * 3) % 5 < 2
			if lit:
				mb.box(pane_pos, Vector3(ww, wh, 0.07), Color("#ffd27a"), rot, "glow_warm")
			else:
				mb.box(pane_pos, Vector3(ww, wh, 0.07), Color("#41546b") if f > 0 else Color("#4a3a3c"), rot, "glass")
	# Shop awning + signboard on some buildings.
	if salt % 3 != 1:
		var awning_col: Color = [Palette.CLOTH_RED, Palette.CLOTH_GREEN, Palette.MARIGOLD, Palette.PATINA][salt % 4]
		var sign_y := base_h + ground_h - 0.4
		mb.box(center + b * Vector3(0.0, sign_y, front_z - 0.13), Vector3(w * 0.58, 0.62, 0.14), Palette.BRICK_DARK.darkened(0.1), rot, "toon", 0.03)
		mb.box(center + b * Vector3(0.0, sign_y, front_z - 0.21), Vector3(w * 0.52, 0.44, 0.04), accent_col, rot, "toon")
		var stripes := 8
		var aw_w := w * 0.78
		var sw := aw_w / float(stripes)
		for k in range(stripes):
			var sx := -aw_w * 0.5 + sw * (float(k) + 0.5)
			var col := awning_col if k % 2 == 0 else Palette.CLOTH_WHITE
			mb.box(center + b * Vector3(sx, base_h + ground_h - 1.25, front_z - 0.52), Vector3(sw + 0.005, 0.08, 1.05), col, Vector3(-16.0, yaw_deg, 0.0), "cloth", 0.025)

	# Side windows on the side facing the corner (visible on oblique views).
	var side_x := w * 0.5
	for f in range(floors):
		if f == 0:
			continue
		var ly2 := base_h + ground_h + (float(f - 1) + 0.52) * floor_h
		for zz in [-d * 0.24, d * 0.24]:
			mb.box(center + b * Vector3(side_x + 0.04, ly2, zz), Vector3(0.12, 1.55, 1.2), trim_col, rot, "toon", 0.018)
			var lit2 := (salt + f + int(zz * 10.0)) % 3 == 0
			mb.box(center + b * Vector3(side_x + 0.1, ly2, zz), Vector3(0.07, 1.2, 0.9), Color("#ffd27a") if lit2 else Color("#41546b"), rot, "glow_warm" if lit2 else "glass")

	# Roof
	var eave_y := top_y + 0.05
	mb.box(center + Vector3(0.0, eave_y, 0.0), Vector3(w + 1.0, 0.18, d + 1.0), trim_col, rot, "toon", 0.045)
	var roof_h := clampf(w * 0.24, 1.9, 3.0)
	mb.gable_roof(center + Vector3(0.0, eave_y + 0.08, 0.0), w + 1.5, d + 1.5, roof_h, roof_col, rot, 0.07, true)
	# Roof tank / little dormer box for silhouette variety
	if salt % 2 == 0:
		var tx := w * 0.2
		var tz := d * 0.12
		mb.box(center + b * Vector3(tx, eave_y + roof_h * 0.45, tz), Vector3(1.5, 1.9, 1.5), Color("#3f7ca6") if salt % 4 == 0 else Palette.WOOD_WARM, rot, "toon", 0.035)
		mb.box(center + b * Vector3(tx, eave_y + roof_h * 0.45 + 1.0, tz), Vector3(1.7, 0.14, 1.7), Palette.METAL, rot, "toon", 0.025)
	else:
		var dx := -w * 0.16
		mb.box(center + b * Vector3(dx, eave_y + 0.9, front_z + 0.65), Vector3(1.8, 1.25, 1.3), wall_col.lightened(0.05), rot, "toon", 0.04)
		mb.gable_roof(center + b * Vector3(dx, eave_y + 1.55, front_z + 0.65), 2.2, 1.7, 0.7, roof_col, rot, 0.04, true)


func _build_outer_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9921
	var spots := [
		# North strip (between wall and skyline)
		Vector3(-56.0, -0.05, -60.3), Vector3(-29.0, -0.05, -60.6), Vector3(4.0, -0.05, -60.3), Vector3(35.0, -0.05, -60.6), Vector3(59.0, -0.05, -60.3),
		# South strip
		Vector3(-48.0, -0.05, 60.4), Vector3(-18.0, -0.05, 60.6), Vector3(12.0, -0.05, 60.3), Vector3(41.0, -0.05, 60.6), Vector3(61.0, -0.05, 60.4),
		# West strip
		Vector3(-77.0, -0.05, -35.0), Vector3(-77.0, -0.05, -8.0), Vector3(-77.0, -0.05, 20.0), Vector3(-77.0, -0.05, 43.0),
		# East strip
		Vector3(77.0, -0.05, -38.0), Vector3(77.0, -0.05, -10.0), Vector3(77.0, -0.05, 16.0), Vector3(77.0, -0.05, 42.0),
		# Corner accents near the diagonal towers
		Vector3(-76.4, -0.05, 55.6), Vector3(76.4, -0.05, -55.6),
	]
	for i in range(spots.size()):
		var tree := TREE_SCENE.instantiate() as Node3D
		tree.name = "OuterTree%d" % i
		var variant := i % 3
		var size := rng.randf_range(1.05, 1.32)
		if variant == 2:
			size *= 0.86
		tree.set("variant", variant)
		tree.set("size", size)
		tree.set("seed", i + 3)
		tree.set("has_collider", false)
		tree.position = spots[i]
		tree.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		add_child(tree)
		for child in tree.get_children():
			if child is GeometryInstance3D:
				# Outer trees are backdrop only; skip their shadows.
				pass
