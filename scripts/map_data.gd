class_name MapData
extends RefCounted
## Layout and gameplay coordinates for the Kathmandu map ("Momo Chowk").
## Grid columns (X): every 17 m from -68 to +68.
## Grid rows (Z): every 13 m from -52 to +52.
## Main roads: x = +-68, x = 0, z = +-52, z = 0 (9 m wide).
## Gullies: x = +-34, z = +-26 (6 m wide).

const XS := [-68.0, -51.0, -34.0, -17.0, 0.0, 17.0, 34.0, 51.0, 68.0]
const ZS := [-52.0, -39.0, -26.0, -13.0, 0.0, 13.0, 26.0, 39.0, 52.0]
const ROAD_COLS := [0, 2, 4, 6, 8]
const ROAD_ROWS := [0, 2, 4, 6, 8]

const MAIN_ROAD_WIDTH := 9.0
const GULLY_WIDTH := 6.0
const DRIVE_HALF_X := 72.5
const DRIVE_HALF_Z := 56.5
const BOUND_HALF_X := 73.0
const BOUND_HALF_Z := 57.0
const BOUND_HEIGHT := 5.0

const MATCH_SECONDS := 120.0
const MAX_STEAMERS := 5
const PLAYER_START_STEAMERS := 5

const PLAYER_SPAWN_POS := Vector3(-8.2, 0.04, -7.0)
const PLAYER_SPAWN_YAW_DEG := 52.0
const RIVAL_SPAWN_POS := Vector3(-15.8, 0.04, -7.2)
const RIVAL_SPAWN_YAW_DEG := 30.0

const RESTOCK_POS := Vector3(-10.5, 0.0, -10.5)
const RESTOCK_RADIUS := 3.4
const RESTOCK_MAX_SPEED := 2.6
const RESTOCK_INTERVAL := 0.5
const DELIVERY_RADIUS := 3.3
const DELIVERY_MAX_SPEED := 3.0
const DELIVERY_INTERVAL := 0.85
const DELIVERY_ROTATE_SECONDS := 14.0
const DELIVERY_POINTS_PER_STEAMER := 3

const DELIVERY_POINTS := [
	{
		"id": "temple",
		"name": "Temple Square",
		"short": "TEMPLE",
		"pos": Vector3(17.75, 0.0, -32.4),
		"node": "temple",
		"color": Color("#ffb000"),
	},
	{
		"id": "bazaar",
		"name": "Thamel Bazaar",
		"short": "BAZAAR",
		"pos": Vector3(51.75, 0.0, 38.25),
		"node": "bazaar",
		"color": Color("#0fa3a3"),
	},
	{
		"id": "north_gate",
		"name": "North Gate",
		"short": "NORTH GATE",
		"pos": Vector3(-17.0, 0.0, -52.0),
		"node": "n:3,0",
		"color": Color("#e8432e"),
	},
	{
		"id": "chai_corner",
		"name": "Gully Chai Stop",
		"short": "CHAI STOP",
		"pos": Vector3(-17.0, 0.0, 26.0),
		"node": "n:3,6",
		"color": Color("#ff7a59"),
	},
]

## Extra waypoints beyond the road grid (Vector2 = x, z).
const EXTRA_NODES := {
	"restock": Vector2(-10.5, -10.5),
	"temple": Vector2(17.75, -32.4),
	"bazaar": Vector2(51.75, 38.25),
}

## Connections that are not part of the regular 4-way road grid.
## Each entry: [from_key, to_key, ai_allowed]
const EXTRA_EDGES := [
	["restock", "n:4,4", true],
	["restock", "n:3,4", true],
	["restock", "n:2,4", true],
	["temple", "n:5,2", true],
	["temple", "n:4,2", true],
	["temple", "n:6,2", true],
	["bazaar", "n:7,6", true],
	["bazaar", "n:7,8", true],
	["bazaar", "n:8,7", true],
	["bazaar", "n:6,7", true],
	# Drivable gully shortcut through the block at column 1, row 2.
	["n:3,4", "n:3,6", true],
	# Ramp flyover shortcut through the block at column 0, row 0 (player route / optional).
	["n:1,0", "n:1,2", true],
]


static func node_key(col: int, row: int) -> String:
	return "n:%d,%d" % [col, row]


static func half_width_x(x: float) -> float:
	if is_equal_approx(x, -34.0) or is_equal_approx(x, 34.0):
		return GULLY_WIDTH * 0.5
	return MAIN_ROAD_WIDTH * 0.5


static func half_width_z(z: float) -> float:
	if is_equal_approx(z, -26.0) or is_equal_approx(z, 26.0):
		return GULLY_WIDTH * 0.5
	return MAIN_ROAD_WIDTH * 0.5


static func road_width_x(x: float) -> float:
	return half_width_x(x) * 2.0


static func road_width_z(z: float) -> float:
	return half_width_z(z) * 2.0


## Interior of a city block bounded by road columns `col`..`col+2` and rows `row`..`row+2`.
## `col` and `row` are even grid indices (0, 2, 4 or 6) naming the road to the north/west.
static func block_rect(col: int, row: int) -> Rect2:
	var x0: float = float(XS[col]) + half_width_x(float(XS[col]))
	var x1: float = float(XS[col + 2]) - half_width_x(float(XS[col + 2]))
	var z0: float = float(ZS[row]) + half_width_z(float(ZS[row]))
	var z1: float = float(ZS[row + 2]) - half_width_z(float(ZS[row + 2]))
	return Rect2(x0, z0, x1 - x0, z1 - z0)


static func block_center(col: int, row: int) -> Vector2:
	var r := block_rect(col, row)
	return r.position + r.size * 0.5


static func delivery_point_by_id(id: String) -> Dictionary:
	for d in DELIVERY_POINTS:
		if d["id"] == id:
			return d
	return DELIVERY_POINTS[0]
