class_name ToonMaterials
extends RefCounted
## Shared cached toon materials. Meshes use vertex colours plus a separate
## inverted outline surface built by MeshBuilder, so no per-object materials are needed.

const OUTLINE_COLOR := Color("#2a1b24")

static var _cache: Dictionary = {}


static func get_material(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var material: Material
	match key:
		"outline":
			material = _unshaded(OUTLINE_COLOR)
		"cloth":
			material = _toon()
			(material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		"unshaded":
			material = _unshaded(Color.WHITE, true)
		"glass":
			material = _toon()
			(material as StandardMaterial3D).metallic = 0.25
			(material as StandardMaterial3D).roughness = 0.18
		"glow_warm":
			material = _glow(Color("#ffd27a"), 1.8)
		"glow_gold":
			material = _glow(Color("#ffb84d"), 2.3)
		"glow_teal":
			material = _glow(Color("#4fd8cf"), 2.1)
		"glow_red":
			material = _glow(Color("#ff6b4a"), 2.0)
		"glow_cream":
			material = _glow(Color("#fff0c2"), 1.5)
		"beam_gold":
			material = _beam(Color(1.0, 0.72, 0.25, 0.2), 1.2)
		"beam_teal":
			material = _beam(Color(0.31, 0.85, 0.81, 0.22), 1.2)
		"beam_red":
			material = _beam(Color(1.0, 0.42, 0.29, 0.2), 1.2)
		_:
			material = _toon()
	_cache[key] = material
	return material


static func _toon() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 0.95
	m.metallic = 0.0
	m.rim_enabled = true
	m.rim = 0.18
	m.rim_tint = 0.55
	return m


static func _unshaded(color: Color, use_vertex_color := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = use_vertex_color
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.metallic = 0.0
	return m


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.5
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _beam(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = Color(color.r, color.g, color.b)
	m.emission_energy_multiplier = energy
	m.disable_receive_shadows = true
	return m


static func clear_cache() -> void:
	_cache.clear()
