class_name PropBuilder
extends StaticBody3D
## Generic street prop. For third-party models, set `model_path` and `model_scale`.
## Procedural `kind` options: barrel, crate, bench, signpost, post, flowerpot, milkcan, tyrestack, ladder.

@export var kind := "crate"
@export var model_path := ""
@export var model_scale := 1.0
@export var model_yaw_degrees := 0.0
@export var tint := Color.WHITE
@export var seed := 1
@export var sign_text := ""


func _ready() -> void:
	if model_path != "":
		_build_model()
	else:
		_build_procedural()


func _build_model() -> void:
	var res: PackedScene = load(model_path) as PackedScene
	if res == null:
		_build_procedural()
		return
	var inst := res.instantiate() as Node3D
	if inst == null:
		_build_procedural()
		return
	inst.name = "Model"
	inst.scale = Vector3.ONE * model_scale
	inst.rotation_degrees.y = model_yaw_degrees
	add_child(inst)
	# A compact box collider scaled from the model name.
	var half := _model_collider_half(model_path)
	if half.x > 0.01:
		var shape := BoxShape3D.new()
		shape.size = Vector3(half.x * 2.0, half.y * 2.0, half.z * 2.0) * model_scale
		var col := CollisionShape3D.new()
		col.name = "Collider"
		col.shape = shape
		col.position = Vector3(0.0, half.y * model_scale, 0.0)
		add_child(col)


func _model_collider_half(path: String) -> Vector3:
	# Raw (unscaled) half extents, multiplied by model_scale by the caller.
	if path.contains("construction-cone"):
		return Vector3(0.04, 0.047, 0.04)
	if path.contains("planter"):
		return Vector3(0.2, 0.09, 0.15)
	if path.contains("dumpster"):
		return Vector3(0.2, 0.125, 0.2)
	if path.contains("parasol"):
		return Vector3(0.045, 0.23, 0.045)
	if path.contains("tree-"):
		return Vector3(0.05, 0.38, 0.05)
	return Vector3.ZERO


func _build_procedural() -> void:
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 613 + 11
	var collider_size := Vector3.ZERO
	var collider_y := 0.0
	var collider_radius := 0.0
	match kind:
		"barrel":
			var col: Color = [Palette.CLOTH_RED, Palette.PATINA, Color("#c88a3d")][seed % 3]
			mb.cylinder(Vector3(0.0, 0.48, 0.0), 0.34, 0.38, 0.96, col, 12, Vector3.ZERO, "toon", 0.04)
			for y in [0.16, 0.5, 0.84]:
				mb.cylinder(Vector3(0.0, y, 0.0), 0.375, 0.375, 0.07, Palette.METAL, 12, Vector3.ZERO, "toon", 0.02)
			mb.cylinder(Vector3(0.0, 0.97, 0.0), 0.34, 0.34, 0.05, Palette.WOOD, 12, Vector3.ZERO, "toon", 0.02)
			collider_radius = 0.4
			collider_size = Vector3(0.72, 1.0, 0.72)
			collider_y = 0.5
		"crate":
			var cs := 0.72
			mb.box_base(Vector3.ZERO, Vector3(cs, cs, cs), Palette.WOOD_LIGHT, Vector3.ZERO, "toon", 0.045)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					mb.box(Vector3(sx * (cs * 0.5 - 0.02), cs * 0.5, sz * (cs * 0.5 - 0.02)), Vector3(0.1, cs + 0.03, 0.1), Palette.WOOD_DARK, Vector3.ZERO, "toon")
			mb.box(Vector3(0.0, cs * 0.5, cs * 0.5 + 0.01), Vector3(cs - 0.1, 0.1, 0.06), Palette.WOOD_DARK, Vector3.ZERO, "toon")
			mb.box(Vector3(0.0, cs * 0.5, -cs * 0.5 - 0.01), Vector3(cs - 0.1, 0.1, 0.06), Palette.WOOD_DARK, Vector3.ZERO, "toon")
			collider_size = Vector3(cs, cs, cs)
			collider_y = cs * 0.5
		"bench":
			var y := 0.5
			mb.box(Vector3(0.0, y, 0.0), Vector3(2.2, 0.12, 0.55), Palette.WOOD_WARM, Vector3.ZERO, "toon", 0.035)
			mb.box(Vector3(0.0, y + 0.52, 0.26), Vector3(2.2, 0.42, 0.1), Palette.WOOD_WARM, Vector3(9.0, 0.0, 0.0), "toon", 0.03)
			for sx in [-0.9, 0.9]:
				mb.box(Vector3(sx, 0.25, 0.18), Vector3(0.14, 0.5, 0.14), Palette.STONE_DARK, Vector3.ZERO, "toon", 0.025)
				mb.box(Vector3(sx, 0.25, -0.18), Vector3(0.14, 0.5, 0.14), Palette.STONE_DARK, Vector3.ZERO, "toon", 0.025)
				mb.box(Vector3(sx, 0.78, 0.29), Vector3(0.13, 0.62, 0.13), Palette.STONE_DARK, Vector3.ZERO, "toon", 0.025)
			collider_size = Vector3(2.2, 1.0, 0.65)
			collider_y = 0.5
		"signpost":
			mb.cylinder(Vector3(0.0, 1.25, 0.0), 0.065, 0.09, 2.5, Palette.WOOD_DARK, 8, Vector3.ZERO, "toon", 0.035)
			mb.box(Vector3(0.16, 2.28, 0.02), Vector3(1.25, 0.48, 0.1), Palette.ROOF_TILE_WARM, Vector3.ZERO, "toon", 0.035)
			mb.cone(Vector3(-0.5, 2.28, 0.03), 0.22, 0.34, Palette.ROOF_TILE_WARM, 4, Vector3(0.0, 0.0, 90.0), "toon", 0.025)
			mb.box(Vector3(-0.36, 1.68, 0.02), Vector3(0.86, 0.36, 0.09), Palette.PLASTER_CREAM, Vector3.ZERO, "toon", 0.03)
			collider_size = Vector3(0.3, 2.5, 0.3)
			collider_y = 1.25
		"flowerpot":
			mb.cylinder(Vector3(0.0, 0.08, 0.0), 0.42, 0.52, 0.16, Palette.STONE, 10, Vector3.ZERO, "toon", 0.03)
			mb.cylinder(Vector3(0.0, 0.34, 0.0), 0.52, 0.4, 0.4, Palette.BRICK_WARM, 12, Vector3.ZERO, "toon", 0.04)
			mb.cylinder(Vector3(0.0, 0.55, 0.0), 0.58, 0.58, 0.08, Palette.BRICK_DARK, 12, Vector3.ZERO, "toon", 0.03)
			mb.sphere(Vector3(0.0, 0.72, 0.0), 0.56, Palette.LEAF, Vector3(1.0, 0.6, 1.0), 10, 5, "toon", 0.04)
			for i in range(7):
				var a := TAU * float(i) / 7.0
				var r := 0.25 + (i % 2) * 0.12
				var col: Color = [Palette.MARIGOLD_LIGHT, Palette.CLOTH_RED, Palette.MARIGOLD][(i + seed) % 3]
				mb.sphere(Vector3(cos(a) * r, 0.92 + (i % 2) * 0.06, sin(a) * r), 0.16, col, Vector3(1.0, 0.8, 1.0), 7, 4, "toon", 0.025)
			collider_radius = 0.55
			collider_size = Vector3(1.0, 1.0, 1.0)
			collider_y = 0.5
		"milkcan":
			mb.cylinder(Vector3(0.0, 0.35, 0.0), 0.27, 0.31, 0.7, Palette.METAL, 12, Vector3.ZERO, "toon", 0.035)
			mb.cylinder(Vector3(0.0, 0.76, 0.0), 0.16, 0.27, 0.16, Palette.METAL, 12, Vector3.ZERO, "toon", 0.03)
			mb.cylinder(Vector3(0.0, 0.9, 0.0), 0.2, 0.2, 0.1, Palette.HUB, 12, Vector3.ZERO, "toon", 0.025)
			collider_size = Vector3(0.62, 0.95, 0.62)
			collider_y = 0.475
		"tyrestack":
			for i in range(3):
				var c: Color = [Palette.TIRE, Color("#3a3438"), Color("#202228")][i]
				mb.cylinder(Vector3(0.0, 0.14 + float(i) * 0.26, 0.0), 0.46, 0.46, 0.24, c, 14, Vector3.ZERO, "toon", 0.035)
				mb.cylinder(Vector3(0.0, 0.14 + float(i) * 0.26, 0.0), 0.23, 0.23, 0.26, Color("#17171b"), 12, Vector3.ZERO, "toon")
			collider_size = Vector3(0.95, 0.8, 0.95)
			collider_y = 0.4
		"ladder":
			for sx in [-0.26, 0.26]:
				mb.limb(Vector3(sx, 0.0, 0.1), Vector3(sx, 2.6, -0.15), 0.045, Palette.WOOD_WARM, 6, "toon", 0.02)
			for i in range(8):
				var t := (float(i) + 0.5) / 8.0
				var y := lerpf(0.0, 2.6, t)
				var z := lerpf(0.1, -0.15, t)
				mb.limb(Vector3(-0.26, y, z), Vector3(0.26, y, z), 0.032, Palette.WOOD_LIGHT, 6, "toon", 0.015)
			collider_size = Vector3(0.7, 2.6, 0.3)
			collider_y = 1.3
		_:
			mb.box_base(Vector3.ZERO, Vector3(0.7, 0.7, 0.7), Palette.WOOD_LIGHT, Vector3.ZERO, "toon", 0.04)
			collider_size = Vector3(0.7, 0.7, 0.7)
			collider_y = 0.35

	# Small painted accent stripe or label on some props
	if kind == "barrel" and seed % 2 == 0:
		mb.cylinder(Vector3(0.0, 0.5, 0.0), 0.36, 0.36, 0.22, Palette.PLASTER_CREAM, 12, Vector3.ZERO, "toon")
	if sign_text != "":
		var label := Label3D.new()
		label.text = sign_text
		label.font = Fonts.baloo_bold()
		label.font_size = 48
		label.pixel_size = 0.006
		label.modulate = Palette.GOLD_BRIGHT if kind == "signpost" else Palette.INK
		label.outline_modulate = Palette.INK
		label.outline_size = 8
		label.shaded = false
		label.position = Vector3(0.16, 2.28, 0.08) if kind == "signpost" else Vector3(0.0, 0.45, 0.37)
		if kind == "signpost":
			label.width = 500.0
		add_child(label)

	add_child(mb.build_instance("PropMesh"))
	if collider_radius > 0.0:
		var cs := CylinderShape3D.new()
		cs.radius = collider_radius
		cs.height = collider_size.y
		var col := CollisionShape3D.new()
		col.name = "Collider"
		col.shape = cs
		col.position = Vector3(0.0, collider_size.y * 0.5, 0.0)
		add_child(col)
	elif collider_size.x > 0.0:
		var shape := BoxShape3D.new()
		shape.size = collider_size
		var col := CollisionShape3D.new()
		col.name = "Collider"
		col.shape = shape
		col.position = Vector3(0.0, collider_y, 0.0)
		add_child(col)
