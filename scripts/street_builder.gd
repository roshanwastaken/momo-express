extends Node3D
## Builds the flat ground, block paving, asphalt road grid, lane markings,
## zebra crossings, decorative plaza paving and the low boundary wall.
## Everything visual is merged into two meshes (flat ground + walls) for speed.

const ROAD_XS := [-68.0, -34.0, 0.0, 34.0, 68.0]
const ROAD_ZS := [-52.0, -26.0, 0.0, 26.0, 52.0]
const HALF_X := 72.5
const HALF_Z := 56.5
const FIELD_COLORS := [Color("#7f9452"), Color("#b39a54"), Color("#6f8c58"), Color("#a88856"), Color("#8c9b58")]


func _ready() -> void:
	var ground := MeshBuilder.new()
	_build_terrain(ground)
	_build_blocks(ground)
	_build_roads(ground)
	_build_road_markings(ground)
	_build_plaza_paving(ground)
	var ground_inst := ground.build_instance("GroundAndRoads")
	ground_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_inst)

	var walls := MeshBuilder.new()
	_build_boundary_wall(walls)
	var wall_inst := walls.build_instance("BoundaryWall")
	add_child(wall_inst)


static func vertical_road_width(x: float) -> float:
	return 6.0 if (is_equal_approx(x, -34.0) or is_equal_approx(x, 34.0)) else 9.0


static func horizontal_road_width(z: float) -> float:
	return 6.0 if (is_equal_approx(z, -26.0) or is_equal_approx(z, 26.0)) else 9.0


# ---------------------------------------------------------------------------
# Ground and fields
# ---------------------------------------------------------------------------

func _build_terrain(mb: MeshBuilder) -> void:
	# Base earth plane extends far past the playable city to the foothills.
	mb.ground_rect(Vector3.ZERO, 1200.0, 1200.0, -0.06, Color("#9c8a62"))
	# Patchwork terraced fields outside the city walls for depth.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var placed := 0
	var guard := 0
	while placed < 40 and guard < 400:
		guard += 1
		var wx := rng.randf_range(2.0, 22.0)
		var wz := rng.randf_range(2.0, 18.0)
		var cx := rng.randf_range(-240.0, 240.0)
		var cz := rng.randf_range(-200.0, 200.0)
		# Keep fields out of the city footprint and the near ring of skyline buildings.
		if absf(cx) - wx * 0.5 < 96.0 and absf(cz) - wz * 0.5 < 82.0:
			continue
		var col: Color = FIELD_COLORS[placed % FIELD_COLORS.size()]
		mb.ground_rect(Vector3(cx, 0.0, cz), wx, wz, -0.03, Palette.vary(col, 0.035, placed))
		placed += 1


# ---------------------------------------------------------------------------
# Block paving
# ---------------------------------------------------------------------------

func _build_blocks(mb: MeshBuilder) -> void:
	for col in [0, 2, 4, 6]:
		for row in [0, 2, 4, 6]:
			var r := MapData.block_rect(col, row)
			var cx := r.position.x + r.size.x * 0.5
			var cz := r.position.y + r.size.y * 0.5
			var salt := int(cx * 3.0 + cz * 7.0)
			# Dark base edge
			mb.ground_rect(Vector3(cx, 0.0, cz), r.size.x, r.size.y, 0.002, Palette.PAVER_DARK.darkened(0.08))
			# Sidewalk border
			mb.ground_rect(Vector3(cx, 0.0, cz), r.size.x, r.size.y, 0.006, Palette.vary(Palette.PAVER_LIGHT, 0.025, salt))
			# Inner paving
			var inner := mb_inner(r, 0.85)
			mb.ground_rect(Vector3(inner.position.x + inner.size.x * 0.5, 0.0, inner.position.y + inner.size.y * 0.5), inner.size.x, inner.size.y, 0.010, Palette.vary(Palette.PAVER, 0.03, salt + 5))
			# Tile variation grid (3 rows x 7 columns) with very close tones.
			var cols := 7
			var rows := 3
			var tw := inner.size.x / float(cols)
			var td := inner.size.y / float(rows)
			for ix in range(cols):
				for iz in range(rows):
					if (ix * 3 + iz * 5 + salt) % 3 == 0:
						continue
					var tcx := inner.position.x + tw * (float(ix) + 0.5)
					var tcz := inner.position.y + td * (float(iz) + 0.5)
					var base: Color = Palette.PAVER if (ix + iz) % 2 == 0 else Palette.PAVER_DARK.lightened(0.12)
					var c := Palette.vary(base, 0.028, salt + ix * 11 + iz * 17)
					mb.ground_rect(Vector3(tcx, 0.0, tcz), tw - 0.05, td - 0.05, 0.012, c)
			# Sidewalk edge accent lines
			mb.ground_rect(Vector3(cx, 0.0, r.position.y + 0.85), r.size.x, 0.08, 0.013, Palette.PAVER_DARK.darkened(0.15))
			mb.ground_rect(Vector3(cx, 0.0, r.position.y + r.size.y - 0.85), r.size.x, 0.08, 0.013, Palette.PAVER_DARK.darkened(0.15))


func mb_inner(r: Rect2, margin: float) -> Rect2:
	return Rect2(r.position.x + margin, r.position.y + margin, r.size.x - margin * 2.0, r.size.y - margin * 2.0)


# ---------------------------------------------------------------------------
# Roads
# ---------------------------------------------------------------------------

func _build_roads(mb: MeshBuilder) -> void:
	var span_z := (HALF_Z + 2.0) * 2.0
	var span_x := (HALF_X + 2.0) * 2.0
	for x in ROAD_XS:
		var w: float = vertical_road_width(x)
		var col := Palette.vary(Palette.ASPHALT, 0.018, int(x * 3.0) + 40)
		mb.ground_rect(Vector3(x, 0.0, 0.0), w, span_z, 0.016, col)
		# Worn wheel tracks, slightly lighter strips
		for side in [-1.0, 1.0]:
			mb.ground_rect(Vector3(x + side * (w * 0.18), 0.0, 0.0), w * 0.12, span_z - 4.0, 0.017, col.lightened(0.035))
	for z in ROAD_ZS:
		var w: float = horizontal_road_width(z)
		var col := Palette.vary(Palette.ASPHALT_LIGHT, 0.02, int(z * 3.0) + 80)
		mb.ground_rect(Vector3(0.0, 0.0, z), span_x, w, 0.020, col)
		for side in [-1.0, 1.0]:
			mb.ground_rect(Vector3(0.0, 0.0, z + side * (w * 0.18)), span_x - 4.0, w * 0.12, 0.021, col.lightened(0.035))
	# Manhole covers scattered on lanes
	var manholes := [
		Vector3(2.4, 0.0, 13.0), Vector3(-2.2, 0.0, -13.0), Vector3(36.0, 0.0, -12.5),
		Vector3(-36.2, 0.0, 39.0), Vector3(15.0, 0.0, 54.0), Vector3(-19.0, 0.0, -54.0),
		Vector3(65.0, 0.0, 11.0), Vector3(-70.0, 0.0, -12.0), Vector3(20.0, 0.0, -24.0),
		Vector3(-22.0, 0.0, 24.0),
	]
	for p in manholes:
		mb.flat_disc(p, 0.46, Color("#39343b"), "toon", 14, 0.032)
		mb.flat_ring(p, 0.36, 0.27, Color("#514a50"), "toon", 14, 0.033)


# ---------------------------------------------------------------------------
# Lane markings and zebra crossings
# ---------------------------------------------------------------------------

func _build_road_markings(mb: MeshBuilder) -> void:
	var line_col := Palette.ROAD_LINE.darkened(0.04)
	var dim_line := Palette.ROAD_LINE.darkened(0.22)
	for x in ROAD_XS:
		var w: float = vertical_road_width(x)
		var half := w * 0.5
		var z_ext := [-HALF_Z - 0.5, -52.0, -26.0, 0.0, 26.0, 52.0, HALF_Z + 0.5]
		for i in range(z_ext.size() - 1):
			var a: float = z_ext[i]
			var b: float = z_ext[i + 1]
			var a_gap: float = horizontal_road_width(a) * 0.5 if i > 0 else 0.0
			var b_gap: float = horizontal_road_width(b) * 0.5 if i < z_ext.size() - 2 else 0.0
			var z0 := a + a_gap + 0.85
			var z1 := b - b_gap - 0.85
			var seg := z1 - z0
			if seg < 1.0:
				continue
			var mid := (z0 + z1) * 0.5
			# Edge lines
			for side in [-1.0, 1.0]:
				mb.ground_rect(Vector3(x + side * (half - 0.34), 0.0, mid), 0.12, seg, 0.029, line_col)
			# Centre dashes
			var dash := 2.0 if w > 8.0 else 1.2
			var gap := 2.2 if w > 8.0 else 2.5
			var count := int((seg + gap) / (dash + gap))
			if count > 0:
				var total := float(count) * dash + float(count - 1) * gap
				var start := z0 + (seg - total) * 0.5 + dash * 0.5
				for k in range(count):
					var dz := start + float(k) * (dash + gap)
					mb.ground_rect(Vector3(x, 0.0, dz), 0.15, dash, 0.030, line_col if w > 8.0 else dim_line)
	for z in ROAD_ZS:
		var w: float = horizontal_road_width(z)
		var half := w * 0.5
		var x_ext := [-HALF_X - 0.5, -68.0, -34.0, 0.0, 34.0, 68.0, HALF_X + 0.5]
		for i in range(x_ext.size() - 1):
			var a: float = x_ext[i]
			var b: float = x_ext[i + 1]
			var a_gap: float = vertical_road_width(a) * 0.5 if i > 0 else 0.0
			var b_gap: float = vertical_road_width(b) * 0.5 if i < x_ext.size() - 2 else 0.0
			var x0 := a + a_gap + 0.85
			var x1 := b - b_gap - 0.85
			var seg := x1 - x0
			if seg < 1.0:
				continue
			var mid := (x0 + x1) * 0.5
			for side in [-1.0, 1.0]:
				mb.ground_rect(Vector3(mid, 0.0, z + side * (half - 0.34)), seg, 0.12, 0.031, line_col)
			var dash := 2.0 if w > 8.0 else 1.2
			var gap := 2.2 if w > 8.0 else 2.5
			var count := int((seg + gap) / (dash + gap))
			if count > 0:
				var total := float(count) * dash + float(count - 1) * gap
				var start := x0 + (seg - total) * 0.5 + dash * 0.5
				for k in range(count):
					var dx := start + float(k) * (dash + gap)
					mb.ground_rect(Vector3(dx, 0.0, z), dash, 0.15, 0.032, line_col if w > 8.0 else dim_line)

	# Zebra crossings on every arm of every junction
	var zebra_col := Color("#ead9b6")
	for x in ROAD_XS:
		for z in ROAD_ZS:
			var vw: float = vertical_road_width(x)
			var hw: float = horizontal_road_width(z)
			if z - hw * 0.5 - 2.75 > -HALF_Z:
				_zebra_ns(mb, x, z - hw * 0.5 - 1.75, vw, zebra_col)
			if z + hw * 0.5 + 2.75 < HALF_Z:
				_zebra_ns(mb, x, z + hw * 0.5 + 1.75, vw, zebra_col)
			if x - vw * 0.5 - 2.75 > -HALF_X:
				_zebra_ew(mb, x - vw * 0.5 - 1.75, z, hw, zebra_col)
			if x + vw * 0.5 + 2.75 < HALF_X:
				_zebra_ew(mb, x + vw * 0.5 + 1.75, z, hw, zebra_col)


func _zebra_ns(mb: MeshBuilder, xc: float, zc: float, road_w: float, col: Color) -> void:
	var count := 5
	var usable := road_w - 1.7
	var step := usable / float(count)
	for i in range(count):
		var sx := xc - usable * 0.5 + step * (float(i) + 0.5)
		mb.ground_rect(Vector3(sx, 0.0, zc), 0.48, 1.85, 0.033, col)


func _zebra_ew(mb: MeshBuilder, xc: float, zc: float, road_w: float, col: Color) -> void:
	var count := 5
	var usable := road_w - 1.7
	var step := usable / float(count)
	for i in range(count):
		var sz := zc - usable * 0.5 + step * (float(i) + 0.5)
		mb.ground_rect(Vector3(xc, 0.0, sz), 1.85, 0.48, 0.033, col)


# ---------------------------------------------------------------------------
# Decorative plaza paving on top of block paving
# ---------------------------------------------------------------------------

func _build_plaza_paving(mb: MeshBuilder) -> void:
	# Temple Square apron
	var temple := Vector3(17.75, 0.0, -32.4)
	mb.flat_disc(temple, 5.0, Palette.STONE_LIGHT, "toon", 36, 0.014)
	mb.flat_ring(temple, 5.0, 4.45, Palette.STONE, "toon", 36, 0.016)
	mb.flat_ring(temple, 4.45, 4.15, Palette.MARIGOLD.darkened(0.08), "toon", 36, 0.017)
	mb.ground_rect(Vector3(17.0, 0.0, -34.2), 8.4, 2.0, 0.015, Palette.STONE.lightened(0.08))
	for side in [-1.0, 1.0]:
		mb.ground_rect(Vector3(17.0 + side * 4.05, 0.0, -34.2), 0.16, 2.0, 0.018, Palette.STONE_DARK.lightened(0.1))

	# Bazaar courtyard
	var bazaar := Vector3(51.75, 0.0, 38.25)
	mb.ground_rect(Vector3(bazaar.x, 0.0, bazaar.z), 22.0, 13.0, 0.013, Palette.PAVER_DARK.lightened(0.06))
	mb.flat_disc(bazaar, 7.6, Palette.PAVER_LIGHT, "toon", 40, 0.015)
	mb.flat_ring(bazaar, 7.6, 7.05, Palette.PATINA.lightened(0.16), "toon", 40, 0.017)
	mb.flat_ring(bazaar, 7.05, 6.75, Palette.MARIGOLD, "toon", 40, 0.018)
	mb.flat_ring(bazaar, 5.2, 4.9, Palette.PATINA.lightened(0.2), "toon", 40, 0.019)
	# Radial coloured wedges (muted, textured look)
	for i in range(8):
		var ang := TAU * float(i) / 8.0 + 0.2
		if i % 2 == 0:
			var ox := cos(ang) * 3.2
			var oz := sin(ang) * 3.2
			mb.ground_rect(Vector3(bazaar.x + ox, 0.0, bazaar.z + oz), 0.9, 1.7, 0.020, Palette.PATINA.lightened(0.24), "toon", rad_to_deg(ang))

	# Chowk plaza around the chautara
	var chowk := Vector3(17.0, 0.0, 13.0)
	mb.flat_disc(chowk, 8.65, Palette.PAVER_DARK.darkened(0.1), "toon", 44, 0.014)
	mb.flat_disc(chowk, 8.15, Palette.PAVER_LIGHT, "toon", 44, 0.016)
	mb.flat_ring(chowk, 6.9, 6.45, Palette.PATINA.lightened(0.12), "toon", 44, 0.018)
	mb.flat_ring(chowk, 5.1, 4.75, Palette.MARIGOLD.lightened(0.02), "toon", 44, 0.019)
	mb.flat_disc(chowk, 4.25, Palette.STONE, "toon", 36, 0.020)
	mb.flat_ring(chowk, 4.25, 3.95, Palette.CLOTH_RED.lightened(0.12), "toon", 36, 0.021)
	mb.flat_disc(chowk, 3.3, Palette.STONE_LIGHT, "toon", 32, 0.022)
	for i in range(8):
		var ang := TAU * float(i) / 8.0
		var p := chowk + Vector3(cos(ang) * 5.9, 0.0, sin(ang) * 5.9)
		mb.ground_rect(p, 0.5, 1.35, 0.022, Palette.PAVER_DARK, "toon", rad_to_deg(-ang))

	# Momo Mahal forecourt
	var mahal := Vector3(-10.5, 0.0, -10.5)
	mb.ground_rect(mahal, 9.8, 8.6, 0.014, Palette.PAVER_LIGHT)
	mb.ground_rect(mahal, 9.2, 8.0, 0.015, Palette.STONE_LIGHT)
	for side in [-1.0, 1.0]:
		mb.ground_rect(Vector3(mahal.x + side * 4.5, 0.0, mahal.z), 0.12, 8.0, 0.017, Palette.STONE_DARK)
		mb.ground_rect(Vector3(mahal.x, 0.0, mahal.z + side * 3.9), 9.0, 0.12, 0.017, Palette.STONE_DARK)
	mb.flat_ring(mahal, 4.35, 3.95, Palette.BRICK.lightened(0.08), "toon", 36, 0.018)
	mb.flat_disc(mahal, 2.6, Palette.PAVER, "toon", 30, 0.019)

	# Brick-paved narrow gully through block (2,4) at x = -17.75.
	mb.ground_rect(Vector3(-17.75, 0.0, 13.0), 5.2, 17.2, 0.013, Palette.PAVER_DARK.darkened(0.04))
	mb.ground_rect(Vector3(-17.75, 0.0, 13.0), 4.3, 17.0, 0.014, Palette.PAVER_LIGHT.darkened(0.02))
	for side in [-1.0, 1.0]:
		mb.ground_rect(Vector3(-17.75 + side * 2.0, 0.0, 13.0), 0.12, 17.0, 0.016, Palette.PAVER_DARK)
	for i in range(5):
		mb.ground_rect(Vector3(-17.75, 0.0, 7.0 + float(i) * 3.0), 3.9, 0.12, 0.016, Palette.PAVER_DARK.lightened(0.05))
	# North Gate and Chai Stop turnaround medallions painted on the road
	for pad in [Vector3(-17.0, 0.0, -52.0), Vector3(-17.0, 0.0, 26.0)]:
		mb.flat_disc(pad, 5.15, Color("#5d545d"), "toon", 36, 0.034)
		mb.flat_ring(pad, 5.15, 4.75, Palette.MARIGOLD, "toon", 36, 0.036)
		mb.flat_ring(pad, 4.25, 4.05, Palette.CLOTH_RED.lightened(0.08), "toon", 36, 0.036)


# ---------------------------------------------------------------------------
# Boundary wall visual (colliders are built by WorldBuilder)
# ---------------------------------------------------------------------------

func _build_boundary_wall(mb: MeshBuilder) -> void:
	var hx := MapData.DRIVE_HALF_X + 0.5   # 73.0
	var hz := MapData.DRIVE_HALF_Z + 0.5   # 57.0
	var wall_h := 0.96
	var body_col := Palette.PAVER_DARK.darkened(0.12)
	var cap_col := Palette.STONE_LIGHT.darkened(0.04)
	# Long side walls (run along Z at x = +-hx)
	for side in [-1.0, 1.0]:
		var wx: float = side * hx
		mb.box(Vector3(wx, wall_h * 0.5, 0.0), Vector3(0.9, wall_h, hz * 2.0), body_col, Vector3.ZERO, "toon")
		mb.box(Vector3(wx, wall_h + 0.07, 0.0), Vector3(1.1, 0.14, hz * 2.0 + 0.15), cap_col, Vector3.ZERO, "toon")
	# End walls (run along X at z = +-hz)
	for side in [-1.0, 1.0]:
		var wz: float = side * hz
		mb.box(Vector3(0.0, wall_h * 0.5, wz), Vector3(hx * 2.0, wall_h, 0.9), body_col, Vector3.ZERO, "toon")
		mb.box(Vector3(0.0, wall_h + 0.07, wz), Vector3(hx * 2.0 + 0.15, 0.14, 1.1), cap_col, Vector3.ZERO, "toon")
	# Pillars along the long sides, including corners.
	for side in [-1.0, 1.0]:
		var px: float = side * hx
		for i in range(13):
			var pz := -hz + float(i) * (hz * 2.0 / 12.0)
			_add_wall_pillar(mb, Vector3(px, 0.0, pz), side == 1.0)
	# Pillars along end sides, skipping corners already placed.
	for side in [-1.0, 1.0]:
		var pz2: float = side * hz
		for i in range(1, 15):
			var px2 := -hx + float(i) * (hx * 2.0 / 15.0)
			_add_wall_pillar(mb, Vector3(px2, 0.0, pz2), false)


func _add_wall_pillar(mb: MeshBuilder, pos: Vector3, with_lamp_glow: bool) -> void:
	mb.box_base(Vector3(pos.x, 0.0, pos.z), Vector3(1.05, 1.36, 1.05), Palette.STONE.lightened(0.04), Vector3.ZERO, "toon", 0.045)
	mb.box(Vector3(pos.x, 1.42, pos.z), Vector3(1.24, 0.14, 1.24), Palette.PAVER_LIGHT, Vector3.ZERO, "toon", 0.025)
	mb.box_base(Vector3(pos.x, 1.49, pos.z), Vector3(0.62, 0.34, 0.62), Palette.PLASTER_CREAM, Vector3.ZERO, "toon", 0.03)
	mb.cone(Vector3(pos.x, 1.83, pos.z), 0.5, 0.46, Palette.ROOF_TILE_WARM, 4, Vector3(0.0, 45.0, 0.0), "toon", 0.035)
	mb.sphere(Vector3(pos.x, 2.36, pos.z), 0.16, Palette.GOLD_BRIGHT, Vector3(1.0, 1.15, 1.0), 8, 5, "toon", 0.025)
	if with_lamp_glow:
		# Small brass lantern facing the road on every third pillar on the east wall.
		pass
