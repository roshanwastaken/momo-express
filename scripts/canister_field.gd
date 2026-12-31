class_name CanisterField
extends Node3D
## Gas-canister pickups scattered around the map (more in risky gullies).
## Each active canister refills the boost meter on touch, then disappears and
## respawns after FeelConfig.CANISTER_RESPAWN_SECONDS. Pure proximity pickups:
## there is no boost-pad surface, the rider just rides through the canister.

var _items: Array[Dictionary] = []
var _time := 0.0

var _mat_body: StandardMaterial3D
var _mat_band: StandardMaterial3D
var _mat_cap: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_ring: StandardMaterial3D
var _mat_beam: StandardMaterial3D
var _body_mesh: CylinderMesh
var _band_mesh: CylinderMesh
var _cap_mesh: CylinderMesh
var _valve_mesh: BoxMesh
var _ring_mesh: TorusMesh
var _beam_mesh: CylinderMesh


func _ready() -> void:
	if _items.is_empty():
		_build()


func _build() -> void:
	_build_shared_resources()
	var index := 0
	for spot in MapData.CANISTER_SPOTS:
		var pos: Vector3 = spot["pos"]
		var id := str(spot["id"])
		var risky := bool(spot.get("risky", false))
		var node := _make_visual(id, risky)
		if node == null:
			continue
		node.position = pos
		add_child(node)
		_items.append({
			"id": id,
			"pos": pos,
			"risky": risky,
			"active": true,
			"respawn": 0.0,
			"node": node,
			"phase": float(index) * 0.83,
		})
		index += 1


func _build_shared_resources() -> void:
	_mat_body = StandardMaterial3D.new()
	_mat_body.albedo_color = FeelConfig.CANISTER_BODY_COLOR
	_mat_body.roughness = 0.55
	_mat_band = StandardMaterial3D.new()
	_mat_band.albedo_color = FeelConfig.CANISTER_BAND_COLOR
	_mat_band.roughness = 0.7
	_mat_cap = StandardMaterial3D.new()
	_mat_cap.albedo_color = FeelConfig.CANISTER_CAP_COLOR
	_mat_cap.roughness = 0.35
	_mat_cap.metallic = 0.25
	_mat_cap.emission_enabled = true
	_mat_cap.emission = FeelConfig.CANISTER_CAP_COLOR
	_mat_cap.emission_energy_multiplier = 0.45
	_mat_dark = StandardMaterial3D.new()
	_mat_dark.albedo_color = Color("#2a211c")
	_mat_dark.roughness = 0.8
	_mat_ring = StandardMaterial3D.new()
	_mat_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_ring.albedo_color = Color(
		FeelConfig.CANISTER_RING_COLOR.r,
		FeelConfig.CANISTER_RING_COLOR.g,
		FeelConfig.CANISTER_RING_COLOR.b,
		0.82
	)
	_mat_ring.disable_receive_shadows = true
	_mat_beam = StandardMaterial3D.new()
	_mat_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_beam.albedo_color = Color(
		FeelConfig.CANISTER_RING_COLOR.r,
		FeelConfig.CANISTER_RING_COLOR.g,
		FeelConfig.CANISTER_RING_COLOR.b,
		0.14
	)
	_mat_beam.disable_receive_shadows = true
	_mat_beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_beam.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_body_mesh = CylinderMesh.new()
	_body_mesh.top_radius = 0.24
	_body_mesh.bottom_radius = 0.29
	_body_mesh.height = 0.72
	_body_mesh.radial_segments = 10
	_body_mesh.rings = 1
	_band_mesh = CylinderMesh.new()
	_band_mesh.top_radius = 0.30
	_band_mesh.bottom_radius = 0.30
	_band_mesh.height = 0.15
	_band_mesh.radial_segments = 10
	_band_mesh.rings = 1
	_cap_mesh = CylinderMesh.new()
	_cap_mesh.top_radius = 0.12
	_cap_mesh.bottom_radius = 0.21
	_cap_mesh.height = 0.14
	_cap_mesh.radial_segments = 10
	_cap_mesh.rings = 1
	_valve_mesh = BoxMesh.new()
	_valve_mesh.size = Vector3(0.13, 0.11, 0.13)
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.62
	_ring_mesh.outer_radius = 0.78
	_ring_mesh.rings = 18
	_ring_mesh.ring_segments = 5
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.10
	_beam_mesh.bottom_radius = 0.24
	_beam_mesh.height = 2.4
	_beam_mesh.radial_segments = 10
	_beam_mesh.rings = 1
	_beam_mesh.cap_top = false
	_beam_mesh.cap_bottom = false


func _make_mesh(mesh: Mesh, mat: Material, mesh_name: String, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_visual(id: String, _risky: bool) -> Node3D:
	var node := Node3D.new()
	node.name = "Canister_" + id

	var ring := _make_mesh(_ring_mesh, _mat_ring, "Ring", false)
	ring.position = Vector3(0.0, 0.055, 0.0)
	node.add_child(ring)

	var beam := _make_mesh(_beam_mesh, _mat_beam, "Beam", false)
	beam.position = Vector3(0.0, 1.25, 0.0)
	node.add_child(beam)

	var prop := Node3D.new()
	prop.name = "Prop"
	node.add_child(prop)

	var body := _make_mesh(_body_mesh, _mat_body, "Body")
	body.position = Vector3(0.0, 0.62, 0.0)
	prop.add_child(body)

	var band := _make_mesh(_band_mesh, _mat_band, "Band")
	band.position = Vector3(0.0, 0.66, 0.0)
	prop.add_child(band)

	var cap := _make_mesh(_cap_mesh, _mat_cap, "Cap")
	cap.position = Vector3(0.0, 1.05, 0.0)
	prop.add_child(cap)

	var valve := _make_mesh(_valve_mesh, _mat_dark, "Valve")
	valve.position = Vector3(0.0, 1.165, 0.0)
	prop.add_child(valve)
	return node


func _process(delta: float) -> void:
	_time += delta
	for item in _items:
		if not bool(item["active"]):
			continue
		var node := item["node"] as Node3D
		if node == null:
			continue
		var phase := float(item.get("phase", 0.0))
		var prop := node.get_node_or_null("Prop") as Node3D
		if prop != null:
			prop.position.y = sin(_time * 2.3 + phase) * 0.07
		var ring := node.get_node_or_null("Ring") as Node3D
		if ring != null:
			var pulse := 1.0 + sin(_time * 3.1 + phase) * 0.08
			ring.scale = Vector3(pulse, 1.0, pulse)
			ring.rotation.y = _time * 0.9 + phase


## Respawn clock for collected canisters (called with simulation time).
func step(dt: float) -> void:
	if dt <= 0.0:
		return
	for item in _items:
		if bool(item["active"]):
			continue
		var left := maxf(float(item["respawn"]) - dt, 0.0)
		item["respawn"] = left
		if left <= 0.0:
			item["active"] = true
			var node := item["node"] as Node3D
			if node != null:
				node.visible = true


## Try to pick up an active canister at `world_pos`. Returns {} if none is in
## reach or the meter is already full; otherwise the picked spot's info.
func collect_at(world_pos: Vector3, boost_meter: float) -> Dictionary:
	if boost_meter >= FeelConfig.BOOST_MAX - 0.01:
		return {}
	var r2 := FeelConfig.CANISTER_RADIUS * FeelConfig.CANISTER_RADIUS
	var best: Dictionary = {}
	var best_d2 := INF
	for item in _items:
		if not bool(item["active"]):
			continue
		var p: Vector3 = item["pos"]
		if absf(world_pos.y - p.y) > FeelConfig.CANISTER_Y_TOLERANCE:
			continue
		var dx := world_pos.x - p.x
		var dz := world_pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 <= r2 and d2 < best_d2:
			best = item
			best_d2 = d2
	if best.is_empty():
		return {}
	best["active"] = false
	best["respawn"] = FeelConfig.CANISTER_RESPAWN_SECONDS
	var node := best["node"] as Node3D
	if node != null:
		node.visible = false
	var pos: Vector3 = best["pos"]
	return {"id": str(best["id"]), "pos": pos, "risky": bool(best["risky"])}


## Re-activate every canister (match start / menu).
func reset_all() -> void:
	for item in _items:
		item["active"] = true
		item["respawn"] = 0.0
		var node := item["node"] as Node3D
		if node != null:
			node.visible = true


## Lightweight snapshot for the HUD minimap (positions are Vector2 x,z).
func hud_snapshots() -> Array:
	var out: Array = []
	for item in _items:
		var p: Vector3 = item["pos"]
		out.append({
			"id": str(item["id"]),
			"pos": Vector2(p.x, p.z),
			"active": bool(item["active"]),
			"risky": bool(item["risky"]),
		})
	return out


## Active canisters for the AI driver.
func active_spots() -> Array:
	var out: Array = []
	for item in _items:
		if not bool(item["active"]):
			continue
		var p: Vector3 = item["pos"]
		out.append({
			"id": str(item["id"]),
			"pos": Vector2(p.x, p.z),
			"risky": bool(item["risky"]),
		})
	return out


func total_count() -> int:
	return _items.size()


func count_active(risky_only: bool = false) -> int:
	var n := 0
	for item in _items:
		if not bool(item["active"]):
			continue
		if risky_only and not bool(item["risky"]):
			continue
		n += 1
	return n


func is_spot_active(id: String) -> bool:
	for item in _items:
		if str(item["id"]) == id:
			return bool(item["active"])
	return false


func spot_pos(id: String) -> Vector2:
	for item in _items:
		if str(item["id"]) == id:
			var p: Vector3 = item["pos"]
			return Vector2(p.x, p.z)
	return Vector2.ZERO


func respawn_left(id: String) -> float:
	for item in _items:
		if str(item["id"]) == id:
			return float(item["respawn"]) if not bool(item["active"]) else 0.0
	return 0.0
