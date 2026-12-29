class_name StreetLampBuilder
extends StaticBody3D
## Traditional Kathmandu street lamp: stone base, iron pole, curled arm and a
## glowing glass lantern. Optional OmniLight3D (keep few enabled for performance).

@export var height := 4.4
@export var style := 0            # 0 = curved arm, 1 = twin lantern gate lamp, 2 = squat
@export var light_enabled := false
@export var light_energy := 1.35
@export var light_range := 8.5
@export var pole_color := Palette.WOOD_DARK
@export var lantern_color := Color("#ffd27a")


func _ready() -> void:
	var mb := MeshBuilder.new()
	var h := height if style != 2 else height * 0.62
	# Stone base
	mb.cylinder(Vector3(0.0, 0.18, 0.0), 0.24, 0.34, 0.36, Palette.STONE, 10, Vector3.ZERO, "toon", 0.035)
	mb.cylinder(Vector3(0.0, 0.46, 0.0), 0.16, 0.23, 0.24, Palette.STONE_LIGHT, 10, Vector3.ZERO, "toon", 0.03)
	# Pole
	mb.cylinder(Vector3(0.0, 0.58 + (h - 0.58) * 0.5, 0.0), 0.065, 0.095, h - 0.58, pole_color, 8, Vector3.ZERO, "toon", 0.03)
	# Decorative rings
	mb.cylinder(Vector3(0.0, 1.25, 0.0), 0.12, 0.12, 0.09, Palette.GOLD, 8, Vector3.ZERO, "toon")
	mb.cylinder(Vector3(0.0, h - 0.25, 0.0), 0.11, 0.11, 0.1, Palette.GOLD, 8, Vector3.ZERO, "toon")

	if style == 1:
		for side in [-1.0, 1.0]:
			var arm_end := Vector3(side * 0.72, h + 0.08, 0.0)
			mb.limb(Vector3(0.0, h - 0.32, 0.0), Vector3(side * 0.45, h + 0.08, 0.0), 0.045, pole_color, 6, "toon", 0.02)
			mb.limb(Vector3(side * 0.45, h + 0.08, 0.0), arm_end, 0.04, pole_color, 6, "toon", 0.02)
			_add_lantern(mb, arm_end + Vector3(0.0, -0.1, 0.0))
	else:
		var reach := 0.95 if style == 0 else 0.0
		var end := Vector3(reach, h + 0.1, 0.0)
		if reach > 0.0:
			mb.limb(Vector3(0.0, h - 0.4, 0.0), Vector3(reach * 0.55, h + 0.12, 0.0), 0.045, pole_color, 6, "toon", 0.02)
			mb.limb(Vector3(reach * 0.55, h + 0.12, 0.0), end, 0.04, pole_color, 6, "toon", 0.02)
			# Scroll bracket
			mb.limb(Vector3(0.0, h - 0.9, 0.0), Vector3(reach * 0.45, h - 0.25, 0.0), 0.03, pole_color, 5, "toon", 0.015)
		_add_lantern(mb, end + Vector3(0.0, -0.12, 0.0))
		mb.sphere(Vector3(0.0, h + 0.3, 0.0), 0.1, Palette.GOLD_BRIGHT, Vector3.ONE, 8, 5, "toon", 0.02)

	add_child(mb.build_instance("LampMesh"))

	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = h + 0.5
	var col := CollisionShape3D.new()
	col.name = "Collider"
	col.shape = shape
	col.position = Vector3(0.0, (h + 0.5) * 0.5, 0.0)
	add_child(col)

	if light_enabled:
		var light := OmniLight3D.new()
		light.name = "LanternLight"
		light.light_color = Color("#ffc27a")
		light.light_energy = light_energy
		light.omni_range = light_range
		light.omni_attenuation = 1.3
		light.shadow_enabled = false
		light.position = Vector3(0.0, h - 0.3, 0.0)
		add_child(light)


func _add_lantern(mb: MeshBuilder, center: Vector3) -> void:
	# Hanging cap, glowing glass box and bottom finial
	mb.box(center + Vector3(0.0, 0.27, 0.0), Vector3(0.42, 0.12, 0.42), pole_color, Vector3(0.0, 45.0, 0.0), "toon", 0.028)
	mb.cylinder(center + Vector3(0.0, 0.38, 0.0), 0.06, 0.2, 0.16, pole_color, 8, Vector3.ZERO, "toon", 0.02)
	mb.box(center, Vector3(0.3, 0.44, 0.3), lantern_color, Vector3.ZERO, "glow_warm", 0.022)
	# Frame bars
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mb.box(center + Vector3(sx * 0.16, 0.0, sz * 0.16), Vector3(0.045, 0.48, 0.045), pole_color, Vector3.ZERO, "toon")
	mb.box(center + Vector3(0.0, -0.25, 0.0), Vector3(0.36, 0.08, 0.36), pole_color, Vector3.ZERO, "toon", 0.02)
	mb.cone(center + Vector3(0.0, -0.45, 0.0), 0.08, 0.2, Palette.GOLD, 8, Vector3(180.0, 0.0, 0.0), "toon")
