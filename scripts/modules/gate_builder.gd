class_name GateBuilder
extends StaticBody3D
## Ceremonial Newari gateway arch: carved timber posts, stepped plinths, triple
## lintel and a patina pagoda cap. Passage runs under the arch along local Z.

@export var gate_width := 13.0      # distance between outer faces of the posts
@export var passage_width := 9.6
@export var height := 7.2
@export var sign_text := "NORTH GATE"
@export var post_color := Palette.BRICK
@export var wood_color := Palette.WOOD_DARK
@export var roof_color := Palette.PATINA


func _ready() -> void:
	var mb := MeshBuilder.new()
	var half_pass := passage_width * 0.5
	var post_w := maxf((gate_width - passage_width) * 0.5, 1.25)
	var post_cx := half_pass + post_w * 0.5
	for side in [-1.0, 1.0]:
		var px: float = side * post_cx
		# Stepped stone plinth + brick pier
		mb.box_base(Vector3(px, 0.0, 0.0), Vector3(post_w + 0.5, 0.55, 2.3), Palette.STONE_DARK, Vector3.ZERO, "toon", 0.055)
		mb.box_base(Vector3(px, 0.55, 0.0), Vector3(post_w, 1.6, 1.9), Palette.STONE, Vector3.ZERO, "toon", 0.05)
		mb.box_base(Vector3(px, 2.15, 0.0), Vector3(post_w - 0.14, height - 2.15, 1.55), post_color, Vector3.ZERO, "toon", 0.055)
		# Timber collar bands
		for y in [2.3, height - 0.4]:
			mb.box(Vector3(px, y, 0.0), Vector3(post_w + 0.1, 0.22, 1.68), wood_color, Vector3.ZERO, "toon", 0.035)
		# Carved glowing niche on each pier front/back
		for sz in [-1.0, 1.0]:
			mb.box(Vector3(px, 3.75, sz * 0.8), Vector3(post_w * 0.55, 1.15, 0.14), wood_color, Vector3.ZERO, "toon", 0.03)
			mb.box(Vector3(px, 3.75, sz * 0.885), Vector3(post_w * 0.38, 0.9, 0.06), Color("#ffd27a"), Vector3.ZERO, "glow_warm")
		# Collider for the whole pier
		var shape := BoxShape3D.new()
		shape.size = Vector3(post_w + 0.4, height + 1.0, 2.3)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(px, (height + 1.0) * 0.5, 0.0)
		add_child(col)

	var beam_span := gate_width + 2.6
	var beam_y := height - 0.15
	# Triple lintel beams
	mb.box(Vector3(0.0, beam_y, 0.0), Vector3(beam_span - 0.5, 0.62, 1.5), wood_color, Vector3.ZERO, "toon", 0.06)
	mb.box(Vector3(0.0, beam_y + 0.62, 0.0), Vector3(beam_span, 0.42, 1.72), wood_color.lightened(0.08), Vector3.ZERO, "toon", 0.055)
	mb.box(Vector3(0.0, beam_y + 1.05, 0.0), Vector3(beam_span - 1.0, 0.38, 1.38), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.05)
	# Gold trim lines
	mb.box(Vector3(0.0, beam_y + 0.86, 0.0), Vector3(beam_span - 0.1, 0.1, 1.78), Palette.GOLD, Vector3.ZERO, "toon", 0.02)
	# Carved struts at the corners
	for side in [-1.0, 1.0]:
		var x: float = side * (half_pass + post_w * 0.45)
		mb.box(Vector3(x, beam_y - 0.56, 0.0), Vector3(0.28, 0.72, 0.4), Palette.WOOD_WARM, Vector3(0.0, 0.0, side * 28.0), "toon", 0.03)

	# Pagoda cap over the lintel
	var cap_y := beam_y + 1.26
	mb.box(Vector3(0.0, cap_y, 0.0), Vector3(beam_span - 0.3, 0.22, 2.1), wood_color, Vector3.ZERO, "toon", 0.05)
	mb.gable_roof(Vector3(0.0, cap_y + 0.12, 0.0), beam_span + 0.4, 2.7, 0.86, roof_color, Vector3.ZERO, 0.065, true)
	mb.box(Vector3(0.0, cap_y + 1.02, 0.0), Vector3(beam_span + 0.6, 0.16, 0.3), Palette.ROOF_TILE_DARK, Vector3.ZERO, "toon", 0.035)
	for side in [-1.0, 1.0]:
		var fx: float = side * (beam_span * 0.5 + 0.08)
		mb.sphere(Vector3(fx, cap_y + 1.16, 0.0), 0.24, Palette.GOLD_BRIGHT, Vector3(1.0, 1.2, 1.0), 9, 5, "toon", 0.035)
		mb.cone(Vector3(fx, cap_y + 1.3, 0.0), 0.14, 0.55, Palette.GOLD, 8, Vector3.ZERO, "toon", 0.025)
	# Centre gold medallion
	mb.cylinder(Vector3(0.0, cap_y + 1.2, 0.0), 0.34, 0.34, 0.2, Palette.GOLD, 12, Vector3(90.0, 0.0, 0.0), "toon", 0.035)
	mb.sphere(Vector3(0.0, cap_y + 1.5, 0.0), 0.22, Palette.GOLD_BRIGHT, Vector3.ONE, 9, 5, "toon", 0.03)

	# Signboard facing both directions
	for sz in [-1.0, 1.0]:
		mb.box(Vector3(0.0, beam_y + 0.2, sz * 0.88), Vector3(6.6, 1.0, 0.14), Color("#5b1c2a"), Vector3.ZERO, "toon", 0.045)
		mb.box(Vector3(0.0, beam_y + 0.76, sz * 0.9), Vector3(6.9, 0.12, 0.18), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		mb.box(Vector3(0.0, beam_y - 0.36, sz * 0.9), Vector3(6.9, 0.12, 0.18), Palette.GOLD, Vector3.ZERO, "toon", 0.025)
		if sign_text != "":
			var label := Label3D.new()
			label.name = "GateSign"
			label.text = sign_text
			label.font = Fonts.baloo_bold()
			label.font_size = 96
			label.pixel_size = 0.0072
			label.modulate = Color("#ffe08a")
			label.outline_modulate = Palette.INK
			label.outline_size = 14
			label.shaded = false
			label.double_sided = false
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.width = 900.0
			label.position = Vector3(0.0, beam_y + 0.2, sz * 0.97)
			if sz > 0.0:
				label.rotation_degrees.y = 180.0
			add_child(label)

	# Hanging marigold garlands under the lintel
	for g in range(2):
		var gz := -0.55 + float(g) * 1.1
		for i in range(17):
			var t := float(i) / 16.0
			var gx := lerpf(-half_pass + 0.3, half_pass - 0.3, t)
			var gy := beam_y - 0.36 - sin(t * PI) * 0.42
			mb.sphere(Vector3(gx, gy, gz), 0.115, Palette.MARIGOLD_LIGHT if i % 2 == 0 else Palette.MARIGOLD, Vector3.ONE, 6, 4, "toon")

	add_child(mb.build_instance("GateMesh"))
	set_collision_layer_value(2, true)
	add_to_group("camera_occluder")
