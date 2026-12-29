class_name PrayerFlagsBuilder
extends StaticBody3D
## Colourful Tibetan prayer flags strung between two wooden poles. Spans local X.
## Five traditional colours repeat in order: blue, white, red, green, yellow.

@export var span := 10.0
@export var pole_height := 4.6
@export var strings := 3
@export var rows := 1            # multiple parallel strings hanging down the poles
@export var sag := 0.9
@export var flag_size := 0.46
@export var has_poles := true
@export var seed := 1

const COLORS := [Color("#3f80c2"), Color("#f6f0e2"), Color("#d0453c"), Color("#4c9a58"), Color("#f3c24d")]


func _ready() -> void:
	var mb := MeshBuilder.new()
	var half := span * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 131 + 7

	for r in range(rows):
		var drop := float(r) * 0.62
		var ph := pole_height - drop
		if has_poles:
			for side in [-1.0, 1.0]:
				var px: float = side * half
				mb.cylinder(Vector3(px, ph * 0.5, 0.0), 0.075, 0.11, ph + 0.25, Palette.WOOD_WARM, 8, Vector3.ZERO, "toon", 0.032)
				mb.sphere(Vector3(px, ph + 0.25, 0.0), 0.12, Palette.GOLD_BRIGHT, Vector3(1.0, 0.85, 1.0), 8, 5, "toon", 0.025)
				mb.cylinder(Vector3(px, 0.1, 0.0), 0.2, 0.26, 0.2, Palette.STONE, 8, Vector3.ZERO, "toon", 0.025)
		for s in range(strings):
			var y0 := ph - 0.12 - float(s) * 0.22
			var sag_s := sag * (1.0 + float(s) * 0.12)
			var steps := 10
			var prev := Vector3(-half, y0, 0.0)
			for k in range(1, steps + 1):
				var t := float(k) / float(steps)
				var p := Vector3(lerpf(-half, half, t), y0 - sin(t * PI) * sag_s, 0.0)
				mb.limb(prev, p, 0.018, Palette.INK_SOFT, 4, "toon")
				prev = p
			# Hang flags along the curve
			var flag_count := int(maxf(span / (flag_size * 1.06), 2.0))
			for i in range(flag_count):
				var t := (float(i) + 0.5) / float(flag_count)
				var p := Vector3(lerpf(-half, half, t), y0 - sin(t * PI) * sag_s, 0.0)
				var col: Color = COLORS[(i + s + seed) % COLORS.size()]
				var fw := flag_size * 0.5
				var fh := flag_size * 1.08
				var sway := rng.randf_range(-0.05, 0.07)
				# Slight tilt with the string slope
				var slope := -cos(t * PI) * sag_s * PI / span
				var left := p + Vector3(-fw, -slope * fw + 0.01, sway)
				var right := p + Vector3(fw, slope * fw + 0.01, sway)
				var tip := p + Vector3(slope * 0.1, -fh, sway + 0.05)
				mb.triangle(left, tip, right, col, "cloth", Vector3(0.0, 0.0, 1.0))
				# tiny darker edge at the top hem
				mb.limb(left, right, 0.012, col.darkened(0.2), 4, "toon")

	add_child(mb.build_instance("PrayerFlagsMesh"))

	if has_poles:
		for side in [-1.0, 1.0]:
			var shape := CylinderShape3D.new()
			shape.radius = 0.16
			shape.height = 5.0
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = Vector3(side * half, 2.5, 0.0)
			add_child(col)
