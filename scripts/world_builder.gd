class_name WorldBuilder
extends Node3D
## Builds the golden-hour sky, lighting, Himalaya backdrop and colliders, then
## assembles the Kathmandu map ("Momo Chowk") from the modular builder nodes.

const STREET_BUILDER := preload("res://scripts/street_builder.gd")
const CITY_BUILDER := preload("res://scripts/city_builder.gd")
const BOUNDARY_CITY := preload("res://scripts/boundary_city.gd")

var _env: Environment
var _sun: DirectionalLight3D
var _mountains: MeshInstance3D


func _ready() -> void:
	_build_environment()
	_build_mountains()
	_add_builder(STREET_BUILDER, "Street")
	_add_builder(CITY_BUILDER, "City")
	_add_builder(BOUNDARY_CITY, "BoundaryCity")
	_build_colliders()


func _add_builder(script_res: Script, node_name: String) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.set_script(script_res)
	add_child(node)


# ---------------------------------------------------------------------------
# Environment: warm golden hour
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	_env = Environment.new()

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3f6fa8")
	sky_mat.sky_horizon_color = Color("#ffc58e")
	sky_mat.sky_curve = 0.12
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_horizon_color = Color("#ffbf88")
	sky_mat.ground_bottom_color = Color("#5b403c")
	sky_mat.ground_curve = 0.06
	sky_mat.sun_angle_max = 16.0
	sky_mat.sun_curve = 0.06
	sky_mat.use_debanding = true

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#ffd5b5")
	_env.ambient_light_energy = 0.34
	_env.ambient_light_sky_contribution = 0.25
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.tonemap_white = 5.0

	_env.glow_enabled = true
	_env.glow_normalized = false
	_env.glow_intensity = 0.65
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.12
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.glow_hdr_threshold = 0.95
	_env.glow_hdr_scale = 2.0
	_env.set_glow_level(1, 0.3)
	_env.set_glow_level(2, 0.8)
	_env.set_glow_level(3, 1.0)
	_env.set_glow_level(4, 0.7)
	_env.set_glow_level(5, 0.4)

	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = Color("#f2bb93")
	_env.fog_light_energy = 0.55
	_env.fog_sun_scatter = 0.22
	_env.fog_density = 0.0009
	_env.fog_aerial_perspective = 0.3
	_env.fog_sky_affect = 0.0

	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.04
	_env.adjustment_saturation = 1.1

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = _env
	add_child(world_env)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = Color("#ffd2a0")
	_sun.light_energy = 1.22
	_sun.light_specular = 0.2
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_max_distance = 115.0
	_sun.directional_shadow_split_1 = 0.07
	_sun.directional_shadow_split_2 = 0.2
	_sun.directional_shadow_split_3 = 0.46
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_fade_start = 0.85
	_sun.shadow_bias = 0.045
	_sun.shadow_normal_bias = 1.7
	_sun.shadow_blur = 1.3
	add_child(_sun)
	# Low sun in the north-west: long warm shadows and a visible sunset glow.
	_sun.look_at_from_position(Vector3(-64.0, 42.0, -58.0), Vector3.ZERO, Vector3.UP)


# ---------------------------------------------------------------------------
# Himalaya backdrop
# ---------------------------------------------------------------------------

func _build_mountains() -> void:
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229

	# Far snow-capped giants: tall to the north, lower behind the southern haze.
	for i in range(22):
		var angle := (float(i) / 22.0) * TAU + rng.randf_range(-0.06, 0.06)
		var northness := clampf(-sin(angle), 0.0, 1.0)
		var eastness := clampf(cos(angle), 0.0, 1.0)
		var radius := rng.randf_range(370.0, 450.0) - northness * 45.0
		var height := rng.randf_range(125.0, 180.0) * (0.72 + 0.42 * northness + 0.08 * eastness)
		var base_r := rng.randf_range(78.0, 118.0) * (0.85 + 0.25 * northness)
		_add_peak(mb, angle, radius, base_r, height, 7, rng, Color("#71819f"), Color("#7d8aa6"), Color("#f7ece2"), 0.56)
	# A second, slightly nearer row fills gaps and adds depth.
	for i in range(16):
		var angle := (float(i) / 16.0) * TAU + rng.randf_range(0.12, 0.3)
		var northness := clampf(-sin(angle), 0.0, 1.0)
		var radius := rng.randf_range(310.0, 355.0) - northness * 15.0
		var height := rng.randf_range(80.0, 125.0) * (0.78 + 0.32 * northness)
		var base_r := rng.randf_range(52.0, 82.0)
		_add_peak(mb, angle, radius, base_r, height, 6, rng, Color("#66758f"), Color("#72809a"), Color("#f2dfd4"), 0.68)

	# Green-blue foothills closer in.
	for i in range(26):
		var angle := (float(i) / 26.0) * TAU + rng.randf_range(-0.07, 0.07)
		var radius := rng.randf_range(205.0, 255.0)
		var height := rng.randf_range(26.0, 58.0)
		var base_r := rng.randf_range(42.0, 68.0)
		var body := Color("#4f6d67").lerp(Color("#66745f"), rng.randf())
		_add_peak(mb, angle, radius, base_r, height, 6, rng, body, body.lightened(0.04), Color("#a9a58a"), 1.2)

	_mountains = mb.build_instance("Himalayas")
	_mountains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mountains.extra_cull_margin = 80.0
	add_child(_mountains)


func _add_peak(mb: MeshBuilder, angle: float, radius: float, base_r: float, height: float, sides: int, rng: RandomNumberGenerator, body: Color, body_top: Color, snow: Color, snow_fraction: float) -> void:
	var cx := cos(angle) * radius
	var cz := sin(angle) * radius
	var apex := Vector3(cx + rng.randf_range(-0.18, 0.18) * base_r, height - 6.0, cz + rng.randf_range(-0.18, 0.18) * base_r)
	var hint := Vector3(-cx, base_r * 0.3, -cz).normalized()
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var snow_pts: Array[Vector3] = []
	var has_snow := snow_fraction < 1.0
	var snow_y := lerpf(height - 6.0, 0.0, clampf(1.0 - snow_fraction, 0.15, 0.9))
	var snow_r := base_r * clampf(1.0 - snow_fraction, 0.12, 0.55)
	var ring_offset := rng.randf_range(0.0, TAU)
	for i in range(sides):
		var a := ring_offset + TAU * float(i) / float(sides)
		var br := base_r * rng.randf_range(0.78, 1.18)
		var mid_frac := 0.45
		var mid_r := br * (1.0 - mid_frac) * rng.randf_range(0.85, 1.1)
		var mid_y := height * mid_frac * rng.randf_range(0.88, 1.1) - 6.0
		base_pts.append(Vector3(cx + cos(a) * br, -6.0, cz + sin(a) * br))
		mid_pts.append(Vector3(cx + cos(a) * mid_r, mid_y, cz + sin(a) * mid_r))
		if has_snow:
			var sr := snow_r * rng.randf_range(0.85, 1.15)
			var sy := snow_y + rng.randf_range(-0.05, 0.05) * height
			snow_pts.append(Vector3(cx + cos(a) * sr, sy, cz + sin(a) * sr))
	for i in range(sides):
		var j := (i + 1) % sides
		var shade := rng.randf_range(-0.035, 0.035)
		var c_low := Palette.vary(body, 0.05, i * 13 + int(angle * 100.0))
		var c_mid := Palette.vary(body_top, 0.04, i * 7 + 3).lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		# Lower skirt
		mb.tri(base_pts[i], base_pts[j], mid_pts[j], c_low, "toon", hint)
		mb.tri(base_pts[i], mid_pts[j], mid_pts[i], c_low.darkened(0.03), "toon", hint)
		if has_snow:
			var c_upper := c_mid
			mb.tri(mid_pts[i], mid_pts[j], snow_pts[j], c_upper, "toon", hint)
			mb.tri(mid_pts[i], snow_pts[j], snow_pts[i], c_upper.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0)), "toon", hint)
			var snow_col := Palette.vary(snow, 0.035, i * 5 + 11)
			mb.tri(snow_pts[i], snow_pts[j], apex, snow_col, "toon", hint)
		else:
			var c_top := Palette.vary(body_top, 0.04, i * 7 + 3)
			mb.tri(mid_pts[i], mid_pts[j], apex, c_top, "toon", hint)


# ---------------------------------------------------------------------------
# Static world colliders (flat ground + outer boundary walls)
# ---------------------------------------------------------------------------

func _build_colliders() -> void:
	var body := StaticBody3D.new()
	body.name = "WorldColliders"
	# Layer 2 lets the chase camera stay in front of the outer boundary walls.
	# It is not in the camera_occluder group, so it never fades.
	body.set_collision_layer_value(2, true)
	add_child(body)

	# Driving ground: top surface exactly at y = 0.
	_add_box_shape(body, "Ground", Vector3(0.0, -0.5, 0.0), Vector3(360.0, 1.0, 360.0))
	# Outer boundary walls: inner faces at x = +-72.5, z = +-56.5.
	var half_x := MapData.DRIVE_HALF_X
	var half_z := MapData.DRIVE_HALF_Z
	var h := MapData.BOUND_HEIGHT
	var t := 1.0
	_add_box_shape(body, "WallWest", Vector3(-(half_x + t * 0.5), h * 0.5, 0.0), Vector3(t, h, (half_z + t) * 2.0))
	_add_box_shape(body, "WallEast", Vector3(half_x + t * 0.5, h * 0.5, 0.0), Vector3(t, h, (half_z + t) * 2.0))
	_add_box_shape(body, "WallNorth", Vector3(0.0, h * 0.5, -(half_z + t * 0.5)), Vector3(half_x * 2.0 + t * 2.0, h, t))
	_add_box_shape(body, "WallSouth", Vector3(0.0, h * 0.5, half_z + t * 0.5), Vector3(half_x * 2.0 + t * 2.0, h, t))


func _add_box_shape(body: StaticBody3D, shape_name: String, pos: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.name = shape_name
	col.shape = shape
	col.position = pos
	body.add_child(col)
