extends Node3D
## Builds the detailed modular city blocks, landmarks and plaza furniture.

const HOUSE_SCENE := preload("res://scenes/modules/house.tscn")
const TEMPLE_SCENE := preload("res://scenes/modules/temple.tscn")
const STUPA_SCENE := preload("res://scenes/modules/stupa.tscn")
const MOMO_MAHAL_SCENE := preload("res://scenes/modules/momo_mahal.tscn")
const BAZAAR_STALL_SCENE := preload("res://scenes/modules/bazaar_stall.tscn")
const RAMP_SCENE := preload("res://scenes/modules/ramp.tscn")
const PRAYER_FLAGS_SCENE := preload("res://scenes/modules/prayer_flags.tscn")
const LAMP_SCENE := preload("res://scenes/modules/street_lamp.tscn")
const CHAUTARA_SCENE := preload("res://scenes/modules/chautara.tscn")
const PROP_SCENE := preload("res://scenes/modules/prop.tscn")
const GATE_SCENE := preload("res://scenes/modules/gate.tscn")
const DRESSING_SCRIPT := preload("res://scripts/dressing_builder.gd")

const WALLS := [
	Palette.BRICK, Palette.PLASTER_CREAM, Palette.PLASTER_TEAL, Palette.BRICK_WARM,
	Palette.PLASTER_OCHRE, Palette.PLASTER_ROSE, Palette.PLASTER_BLUE, Palette.PLASTER_MINT,
	Palette.BRICK_DARK, Palette.PLASTER_CREAM, Palette.BRICK,
]
const ROOFS := [
	Palette.ROOF_TILE, Palette.ROOF_TILE_DARK, Palette.ROOF_TILE_WARM,
	Palette.ROOF_TILE, Palette.PATINA, Palette.ROOF_TILE_WARM,
]
const ACCENTS := [
	Palette.PLASTER_TEAL, Palette.CLOTH_RED, Palette.PATINA, Palette.CLOTH_GREEN,
	Palette.MARIGOLD, Palette.BRICK_DARK, Palette.CLOTH_BLUE,
]
const AWNINGS := [
	Palette.CLOTH_RED, Palette.CLOTH_GREEN, Palette.MARIGOLD, Palette.PATINA,
	Palette.CLOTH_RED, Palette.CLOTH_BLUE, Palette.CLOTH_ORANGE, Palette.CLOTH_GREEN,
]
const SIGNS := [
	"MOMO CORNER", "CHAI PASSAL", "NEWARI KITCHEN", "THAKALI BHANCHA",
	"MITHO SWEETS", "HOT TEA", "KIRANA STORE", "EVEREST CAFE",
	"HIMAL BAKERY", "MUSTANG GIFTS", "TAILOR", "ANNAPURNA HOTEL",
	"MOMO & MORE", "JUJU DHAU", "SEKUWA GRILL", "PUJA STORE",
	"MOUNTAIN GEAR", "BOOKS & CHAI", "DAL BHAT GHAR", "TEA HOUSE",
	"MOMO GALLERY", "HANDICRAFTS", "SPICE MARKET", "SILVER SHOP",
]
const REGULAR_BLOCKS := [
	Vector2i(2, 0), Vector2i(6, 0), Vector2i(0, 2), Vector2i(4, 2), Vector2i(6, 2),
	Vector2i(0, 4), Vector2i(6, 4), Vector2i(0, 6), Vector2i(2, 6), Vector2i(4, 6),
]

var _house_seq := 0


func _ready() -> void:
	_build_regular_blocks()
	_build_flyover_block()
	_build_gully_block()
	_build_temple_block()
	_build_momo_mahal_block()
	_build_bazaar_block()
	_build_chowk_block()
	_build_gate()
	# Street dressing (lamps, parked vehicles, cones, trees) is added last.
	var dressing := Node3D.new()
	dressing.name = "Dressing"
	dressing.set_script(DRESSING_SCRIPT)
	add_child(dressing)


# ---------------------------------------------------------------------------
# Generic helpers
# ---------------------------------------------------------------------------

func _spawn(scene: PackedScene, pos: Vector3, yaw: float, node_name: String, props: Dictionary = {}) -> Node3D:
	var node := scene.instantiate() as Node3D
	node.name = node_name
	for key in props.keys():
		node.set(key, props[key])
	node.position = pos
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	add_child(node)
	return node


func _next_house(pos: Vector3, yaw: float, w: float, d: float, floors: int, shop: bool, name_tag: String, floors_override: int = -1) -> Node3D:
	var ci := _house_seq * 7 + 3
	_house_seq += 1
	var wall: Color = WALLS[ci % WALLS.size()]
	var roof: Color = ROOFS[(ci * 3 + 1) % ROOFS.size()]
	var accent: Color = ACCENTS[(ci * 5 + 2) % ACCENTS.size()]
	var awning: Color = AWNINGS[(ci * 7 + 1) % AWNINGS.size()]
	var band: Color = Palette.WOOD_WARM if ci % 3 != 0 else Palette.WOOD_DARK
	var trim: Color = Palette.WOOD_DARK if ci % 4 != 1 else Color("#4a2c22")
	var roof_style := (ci * 2 + 1) % 3
	var f := floors if floors_override < 0 else floors_override
	var sign_text: String = SIGNS[(ci * 3 + 5) % SIGNS.size()] if shop else ""
	var props := {
		"width": w,
		"depth": d,
		"floors": f,
		"wall_color": wall,
		"trim_color": trim,
		"roof_color": roof,
		"accent_color": accent,
		"roof_style": roof_style,
		"shopfront": shop,
		"has_balcony": true,
		"side_windows": true,
		"seed": _house_seq * 13 + 7,
		"sign_text": sign_text,
		"awning_color": awning,
		"wall_band_color": band,
		"is_landmark": false,
	}
	var node := _spawn(HOUSE_SCENE, pos, yaw, "House_%s_%d" % [name_tag, _house_seq], props)
	return node


func _floors_for(index: int) -> int:
	var seq := [3, 4, 3, 2, 4, 3, 3, 2, 4, 3]
	return seq[index % seq.size()]


# ---------------------------------------------------------------------------
# Regular residential / shop blocks
# ---------------------------------------------------------------------------

func _build_regular_blocks() -> void:
	for bidx in range(REGULAR_BLOCKS.size()):
		var b: Vector2i = REGULAR_BLOCKS[bidx]
		var r := MapData.block_rect(b.x, b.y)
		var cx := r.position.x + r.size.x * 0.5
		var cz := r.position.y + r.size.y * 0.5
		var tag := "%d_%d" % [b.x, b.y]
		var mode: int = [0, 1, 2, 0, 1, 2, 0, 1, 2, 0][bidx]
		if mode == 0:
			# Two houses facing north, two facing south.
			for side in [-1.0, 1.0]:
				var x: float = cx + side * 6.7
				var shop_n := (_house_seq % 4) != 0
				_next_house(Vector3(x, 0.0, r.position.y + 4.1), 0.0, 10.4, 6.8, 3, shop_n, tag + "_N" + str(side))
				var shop_s := (_house_seq % 5) != 0
				_next_house(Vector3(x, 0.0, r.position.y + r.size.y - 4.1), 180.0, 10.4, 6.8, 3, shop_s, tag + "_S" + str(side))
		elif mode == 1:
			# One grand shopfront facing north, two smaller houses facing south.
			_next_house(Vector3(cx, 0.0, r.position.y + 4.2), 0.0, 15.2, 7.0, 4, true, tag + "_Nbig", 4)
			for side in [-1.0, 1.0]:
				var x: float = cx + side * 6.6
				_next_house(Vector3(x, 0.0, r.position.y + r.size.y - 3.9), 180.0, 10.6, 6.4, 3, (_house_seq % 3) != 0, tag + "_S" + str(side))
		else:
			# Two houses facing north, one wide shopfront facing south.
			for side in [-1.0, 1.0]:
				var x: float = cx + side * 6.7
				_next_house(Vector3(x, 0.0, r.position.y + 4.1), 0.0, 10.4, 6.8, 3, (_house_seq % 3) != 0, tag + "_N" + str(side))
			_next_house(Vector3(cx, 0.0, r.position.y + r.size.y - 4.1), 180.0, 15.2, 6.8, 3, true, tag + "_Sbig", 3)
		# Use the block position so the central gap and skyline stay varied.
		if cz > 100.0:
			pass


func _build_flyover_block() -> void:
	# Block (0,0): houses flank the elevated shortcut corridor (x = -51).
	var z_centers := [-43.1, -34.9]
	for i in range(z_centers.size()):
		var z: float = z_centers[i]
		_next_house(Vector3(-59.3, 0.0, z), -90.0, 7.8, 6.9, 2 + (i % 2), true, "FlyW%d" % i)
		_next_house(Vector3(-42.7, 0.0, z), 90.0, 7.8, 6.9, 3 - (i % 2), true, "FlyE%d" % i)

	# The ramp itself.
	_spawn(RAMP_SCENE, Vector3(-51.0, 0.0, -39.0), 0.0, "FlyoverRamp")
	# Construction cones guard the ramp ends (Kenney CC0, scaled up from kit units).
	var cone_path := "res://assets/third_party/kenney/city-kit-roads/construction-cone.glb"
	var cone_pos := [Vector2(-54.6, -46.5), Vector2(-47.4, -46.5), Vector2(-54.6, -31.5), Vector2(-47.4, -31.5)]
	for i in range(cone_pos.size()):
		var cp: Vector2 = cone_pos[i]
		_spawn(PROP_SCENE, Vector3(cp.x, 0.0, cp.y), 0.0, "RampCone%d" % i, {"model_path": cone_path, "model_scale": 8.0})


func _build_gully_block() -> void:
	# Block (2,4): a 5 m narrow gully at x = -17.75 between two rows of shop houses.
	var z_centers := [9.0, 17.2]
	for i in range(z_centers.size()):
		var z: float = z_centers[i]
		_next_house(Vector3(-25.2, 0.0, z), -90.0, 7.8, 6.9, 3 - (i % 2), true, "GullyW%d" % i)
		_next_house(Vector3(-9.5, 0.0, z), 90.0, 7.8, 6.9, 3, true, "GullyE%d" % i)
	# A string of prayer flags across the gully.
	_spawn(PRAYER_FLAGS_SCENE, Vector3(-17.75, 0.0, 13.0), 0.0, "GullyFlags",
		{"span": 5.3, "pole_height": 5.0, "strings": 3, "rows": 2, "sag": 0.45, "seed": 11})


# ---------------------------------------------------------------------------
# Temple Square (block 4,0)
# ---------------------------------------------------------------------------

func _build_temple_block() -> void:
	_spawn(TEMPLE_SCENE, Vector3(17.0, 0.0, -41.6), 0.0, "Temple")
	var stupa_pos := [Vector2(8.1, -44.5), Vector2(25.9, -44.5)]
	for i in range(stupa_pos.size()):
		var sp: Vector2 = stupa_pos[i]
		var st := _spawn(STUPA_SCENE, Vector3(sp.x, 0.0, sp.y), 180.0 * float(i), "TempleStupa%d" % i)
		st.scale = Vector3.ONE * 0.86
	# Offering stalls either side of the approach.
	_spawn(BAZAAR_STALL_SCENE, Vector3(7.9, 0.0, -33.0), 0.0, "TempleStallW",
		{"canopy_color": Palette.MARIGOLD, "trim_color": Palette.CLOTH_RED, "goods_theme": 0, "seed": 4})
	_spawn(BAZAAR_STALL_SCENE, Vector3(26.1, 0.0, -33.0), 0.0, "TempleStallE",
		{"canopy_color": Palette.CLOTH_RED, "trim_color": Palette.MARIGOLD, "goods_theme": 2, "seed": 6})
	# Grand prayer flag canopy across the square.
	_spawn(PRAYER_FLAGS_SCENE, Vector3(17.0, 0.0, -34.4), 0.0, "TempleFlags",
		{"span": 11.6, "pole_height": 5.45, "strings": 3, "rows": 2, "sag": 0.8, "seed": 3})
	# Twin glowing lamps at the plaza mouth.
	for side in [-1.0, 1.0]:
		var lx: float = 17.0 + side * 5.8
		_spawn(LAMP_SCENE, Vector3(lx, 0.0, -30.95), 90.0, "TempleLamp" + ("W" if side < 0 else "E"),
			{"style": 1, "height": 4.7, "light_enabled": true, "light_energy": 1.3, "light_range": 9.0})
		_spawn(PROP_SCENE, Vector3(17.0 + side * 11.4, 0.0, -36.8), 0.0, "TemplePot" + ("W" if side < 0 else "E"),
			{"kind": "flowerpot", "seed": 2 + int(side)})


# ---------------------------------------------------------------------------
# Momo Mahal (block 2,2)
# ---------------------------------------------------------------------------

func _build_momo_mahal_block() -> void:
	_spawn(MOMO_MAHAL_SCENE, Vector3(-17.0, 0.0, -17.3), 0.0, "MomoMahal")
	# Two festive lamps at the southern corners of the forecourt.
	for side in [-1.0, 1.0]:
		var lx: float = -17.0 + side * 7.0
		_spawn(LAMP_SCENE, Vector3(lx, 0.0, -5.7), 0.0, "MahalLamp" + ("W" if side < 0 else "E"),
			{"style": 1, "height": 4.8, "light_enabled": true, "light_energy": 1.35, "light_range": 9.5})
	_spawn(PRAYER_FLAGS_SCENE, Vector3(-17.0, 0.0, -5.7), 0.0, "MahalFlags",
		{"span": 13.0, "pole_height": 5.1, "strings": 3, "rows": 2, "sag": 0.7, "seed": 5, "has_poles": false})
	_spawn(PROP_SCENE, Vector3(-26.0, 0.0, -12.6), 0.0, "MahalPotW", {"kind": "flowerpot", "seed": 5})
	_spawn(PROP_SCENE, Vector3(-7.0, 0.0, -14.8), 0.0, "MahalPotE", {"kind": "flowerpot", "seed": 8})


# ---------------------------------------------------------------------------
# Thamel Bazaar (block 6,6)
# ---------------------------------------------------------------------------

func _build_bazaar_block() -> void:
	var canopies := [
		Palette.CLOTH_RED, Palette.CLOTH_GREEN, Palette.MARIGOLD, Palette.CLOTH_BLUE,
		Palette.CLOTH_GREEN, Palette.CLOTH_RED, Palette.PATINA, Palette.MARIGOLD,
		Palette.CLOTH_RED, Palette.CLOTH_YELLOW,
	]
	var trims := [
		Palette.MARIGOLD, Palette.CLOTH_WHITE, Palette.CLOTH_RED, Palette.CLOTH_WHITE,
		Palette.CLOTH_YELLOW, Palette.CLOTH_WHITE, Palette.CLOTH_RED, Palette.PATINA,
		Palette.MARIGOLD, Palette.CLOTH_RED,
	]
	var stalls := [
		[Vector2(42.2, 32.1), 0.0], [Vector2(47.1, 32.1), 0.0], [Vector2(56.0, 32.1), 0.0], [Vector2(61.15, 32.1), 0.0],
		[Vector2(42.2, 45.9), 180.0], [Vector2(47.1, 45.9), 180.0], [Vector2(56.0, 45.9), 180.0], [Vector2(61.15, 45.9), 180.0],
		[Vector2(40.45, 39.7), 90.0], [Vector2(61.55, 39.7), -90.0],
	]
	for i in range(stalls.size()):
		var p: Vector2 = stalls[i][0]
		var yaw: float = stalls[i][1]
		_spawn(BAZAAR_STALL_SCENE, Vector3(p.x, 0.0, p.y), yaw, "BazaarStall%d" % i, {
			"canopy_color": canopies[i % canopies.size()],
			"trim_color": trims[i % trims.size()],
			"goods_theme": i % 3,
			"seed": i + 1,
		})
	# Four tall bunting lamps marking the bazaar corners.
	var lamp_pos := [Vector2(40.0, 34.3), Vector2(63.1, 34.3), Vector2(40.0, 43.9), Vector2(63.1, 43.9)]
	for i in range(lamp_pos.size()):
		var lp: Vector2 = lamp_pos[i]
		var yaw := 0.0 if lp.x < 51.0 else 180.0
		_spawn(LAMP_SCENE, Vector3(lp.x, 0.0, lp.y), yaw, "BazaarLamp%d" % i, {
			"style": 0, "height": 5.62, "light_enabled": i < 2, "light_energy": 1.25, "light_range": 10.0,
		})
	# Two tiers of colourful bunting criss-crossing the market.
	_spawn(PRAYER_FLAGS_SCENE, Vector3(51.55, 0.0, 34.3), 0.0, "BazaarBuntingN", {
		"span": 21.2, "pole_height": 5.7, "strings": 3, "rows": 2, "sag": 0.8, "seed": 7, "has_poles": false,
	})
	_spawn(PRAYER_FLAGS_SCENE, Vector3(51.55, 0.0, 43.9), 0.0, "BazaarBuntingS", {
		"span": 21.2, "pole_height": 5.7, "strings": 3, "rows": 2, "sag": 0.8, "seed": 9, "has_poles": false,
	})


# ---------------------------------------------------------------------------
# Momo Chowk plaza (block 4,4)
# ---------------------------------------------------------------------------

func _build_chowk_block() -> void:
	_spawn(CHAUTARA_SCENE, Vector3(17.0, 0.0, 13.0), 0.0, "ChowkChautara")
	# Four benches facing the banyan.
	_spawn(PROP_SCENE, Vector3(17.0, 0.0, 8.75), 180.0, "ChowkBenchN", {"kind": "bench"})
	_spawn(PROP_SCENE, Vector3(17.0, 0.0, 17.25), 0.0, "ChowkBenchS", {"kind": "bench"})
	_spawn(PROP_SCENE, Vector3(11.75, 0.0, 13.0), -90.0, "ChowkBenchW", {"kind": "bench"})
	_spawn(PROP_SCENE, Vector3(22.25, 0.0, 13.0), 90.0, "ChowkBenchE", {"kind": "bench"})
	# Lamps, flower pots and signpost.
	for side in [-1.0, 1.0]:
		_spawn(LAMP_SCENE, Vector3(17.0 + side * 5.8, 0.0, 7.4), 0.0, "ChowkLamp" + ("W" if side < 0 else "E"),
			{"style": 1, "height": 4.5, "light_enabled": true, "light_energy": 1.3, "light_range": 9.0})
	var pots := [Vector2(6.2, 6.2), Vector2(27.8, 6.2), Vector2(6.2, 19.8), Vector2(27.8, 19.8)]
	for i in range(pots.size()):
		var pp: Vector2 = pots[i]
		_spawn(PROP_SCENE, Vector3(pp.x, 0.0, pp.y), 0.0, "ChowkPot%d" % i, {"kind": "flowerpot", "seed": i + 3})
	_spawn(PROP_SCENE, Vector3(22.3, 0.0, 18.9), -35.0, "ChowkSign", {"kind": "signpost", "sign_text": "MOMO CHOWK"})
	# CC0 Kenney planter boxes and a little parasol.
	var planter_path := "res://assets/third_party/kenney/city-kit-suburban/planter.glb"
	_spawn(PROP_SCENE, Vector3(8.3, 0.0, 8.2), 0.0, "ChowkPlanterW", {"model_path": planter_path, "model_scale": 3.4})
	_spawn(PROP_SCENE, Vector3(25.7, 0.0, 17.9), 90.0, "ChowkPlanterE", {"model_path": planter_path, "model_scale": 3.4})
	var parasol_path := "res://assets/third_party/kenney/city-kit-commercial/detail-parasol-a.glb"
	_spawn(PROP_SCENE, Vector3(9.9, 0.0, 19.0), 25.0, "ChowkParasol", {"model_path": parasol_path, "model_scale": 5.0})


# ---------------------------------------------------------------------------
# North Gate arch
# ---------------------------------------------------------------------------

func _build_gate() -> void:
	_spawn(GATE_SCENE, Vector3(-17.0, 0.0, -56.05), 0.0, "NorthGate", {
		"gate_width": 13.0, "passage_width": 9.6, "height": 7.2, "sign_text": "NORTH GATE",
	})
