class_name RampBuilder
extends StaticBody3D
## Drivable elevated shortcut: up-ramp, flat deck and down-ramp with side
## parapets. Local Z runs north (-Z) to south (+Z), origin at centre.

@export var width := 5.6
@export var ramp_length := 6.5
@export var deck_length := 5.5
@export var height := 2.0
@export var rail_height := 0.62
@export var surface_color := Color("#d59a58")
@export var rail_color := Palette.PLASTER_CREAM
@export var pillar_color := Palette.BRICK
@export var trim_color := Palette.MARIGOLD
@export var accent_color := Palette.BRICK_DARK

const THICK := 0.24


func _ready() -> void:
	var total := deck_length + ramp_length * 2.0
	var angle := atan2(height, ramp_length)
	var mb := MeshBuilder.new()

	# Main driving surfaces + colliders (top surface sits exactly at the slope line)
	var up_mid := Vector3(0.0, height * 0.5, -deck_length * 0.5 - ramp_length * 0.5)
	_add_slope(mb, up_mid, -angle, ramp_length, THICK, "road")
	var down_mid := Vector3(0.0, height * 0.5, deck_length * 0.5 + ramp_length * 0.5)
	_add_slope(mb, down_mid, angle, ramp_length, THICK, "road")
	var deck_mid := Vector3(0.0, height, 0.0)
	_add_slope(mb, deck_mid, 0.0, deck_length, THICK, "road")

	# Side parapets with colliders
	var rail_thick := 0.24
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - rail_thick * 0.5 + 0.04)
		_add_rail(mb, Vector3(x, height * 0.5, up_mid.z), -angle, ramp_length)
		_add_rail(mb, Vector3(x, height, deck_mid.z), 0.0, deck_length)
		_add_rail(mb, Vector3(x, height * 0.5, down_mid.z), angle, ramp_length)

	# Painted racing chevrons on the deck (visual only)
	for i in range(3):
		var cz := -1.4 + float(i) * 1.4
		for side in [-1.0, 1.0]:
			mb.box(Vector3(side * 0.62, height + 0.015, cz), Vector3(1.1, 0.025, 0.22), trim_color, Vector3(0.0, side * 28.0, 0.0), "toon")
	# Gold edge lines on the deck
	for side in [-1.0, 1.0]:
		mb.box(Vector3(side * (width * 0.5 - 0.42), height + 0.015, 0.0), Vector3(0.12, 0.025, deck_length - 0.3), Palette.GOLD_BRIGHT, Vector3.ZERO, "toon")

	# Supports under the deck
	var pillar_h := height - THICK - 0.1
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = sx * (width * 0.5 - 0.85)
			var pz: float = sz * (deck_length * 0.5 - 0.55)
			mb.box_base(Vector3(px, 0.0, pz), Vector3(0.56, pillar_h, 0.56), pillar_color, Vector3.ZERO, "toon", 0.05)
			mb.box(Vector3(px, pillar_h * 0.5, pz), Vector3(0.62, 0.16, 0.62), Palette.STONE_LIGHT, Vector3.ZERO, "toon", 0.03)
			mb.box(Vector3(px, pillar_h - 0.18, pz), Vector3(0.8, 0.26, 0.8), Palette.WOOD_DARK, Vector3.ZERO, "toon", 0.035)
			_add_collider(Vector3(px, pillar_h * 0.5, pz), Vector3(0.56, pillar_h, 0.56), 0.0)

	# Labels at both ends facing the approaching driver.
	_add_label("FLYOVER", Vector3(0.0, height + 1.06, -deck_length * 0.5 - 0.5), 180.0)
	_add_label("FLYOVER", Vector3(0.0, height + 1.06, deck_length * 0.5 + 0.5), 0.0)

	add_child(mb.build_instance("RampMesh"))
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")


func _add_slope(mb: MeshBuilder, surf_mid: Vector3, rot_x: float, seg_len: float, thick: float, kind: String) -> void:
	var basis := Basis(Vector3.RIGHT, rot_x)
	var up := basis * Vector3.UP
	var center := surf_mid - up * (thick * 0.5)
	# road surface
	var road_col := surface_color
	mb.box(center, Vector3(width, thick, seg_len), road_col, Vector3(rad_to_deg(rot_x), 0.0, 0.0), "toon", 0.055)
	# supporting underside beam
	var beam_center := surf_mid - up * (thick + 0.14)
	mb.box(beam_center, Vector3(width - 0.5, 0.28, seg_len - 0.1), Palette.WOOD_DARK, Vector3(rad_to_deg(rot_x), 0.0, 0.0), "toon", 0.035)
	_add_collider(center, Vector3(width, thick, seg_len), rot_x)


func _add_rail(mb: MeshBuilder, surface_mid: Vector3, rot_x: float, seg_len: float) -> void:
	var basis := Basis(Vector3.RIGHT, rot_x)
	var up := basis * Vector3.UP
	var rh := rail_height + 0.32
	var rt := 0.24
	var center := surface_mid + up * ((rh * 0.5) - 0.04)
	mb.box(center, Vector3(rt, rh, seg_len + 0.1), rail_color, Vector3(rad_to_deg(rot_x), 0.0, 0.0), "toon", 0.045)
	# painted top strip
	var cap_center := surface_mid + up * (rh - 0.04) + Vector3(0.0, 0.0, 0.0)
	mb.box(cap_center, Vector3(rt + 0.08, 0.1, seg_len + 0.14), trim_color, Vector3(rad_to_deg(rot_x), 0.0, 0.0), "toon", 0.025)
	_add_collider(center, Vector3(rt, rh, seg_len + 0.1), rot_x)


func _add_collider(center: Vector3, size: Vector3, rot_x: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(Basis(Vector3.RIGHT, rot_x), center)
	add_child(col)


func _add_label(text: String, pos: Vector3, rot_y_deg: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = Fonts.baloo_bold()
	label.font_size = 64
	label.pixel_size = 0.0058
	label.modulate = Palette.GOLD_BRIGHT
	label.outline_modulate = Palette.INK
	label.outline_size = 12
	label.shaded = false
	label.position = pos
	label.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(label)
