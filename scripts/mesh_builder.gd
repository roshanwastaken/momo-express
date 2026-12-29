class_name MeshBuilder
extends RefCounted
## Low-poly procedural mesh kit used by the modular buildings and props.
## Everything is merged into one ArrayMesh with a surface per material key.
## Outlines are real inverted-hull geometry so they work in the Compatibility renderer.

const OUTLINE_KEY := "outline"
const OUTLINE_COLOR := Color("#2a1b24")
const DEG := PI / 180.0

var _surfaces: Dictionary = {}  # key -> {v: Array, n: Array, c: Array}
var _surface_order: Array[String] = []


func is_empty() -> bool:
	return _surface_order.is_empty()


func triangle_count() -> int:
	var total := 0
	for key in _surface_order:
		total += int(_surfaces[key]["v"].size() / 3)
	return total


# ---------------------------------------------------------------------------
# Primitive helpers
# ---------------------------------------------------------------------------

## Axis-aligned (or rotated) box. `center` is the box centre.
func box(center: Vector3, size: Vector3, color: Color, rot_deg := Vector3.ZERO, key := "toon", outline := 0.0) -> void:
	var b := _basis(rot_deg)
	_box_geo(center, size, color, b, key, false)
	if outline > 0.0:
		_box_geo(center, size + Vector3.ONE * (outline * 2.0), OUTLINE_COLOR, b, OUTLINE_KEY, true)


## Box positioned by its bottom face (handy for buildings, plinths and furniture).
func box_base(base_center: Vector3, size: Vector3, color: Color, rot_deg := Vector3.ZERO, key := "toon", outline := 0.0) -> void:
	box(base_center + Vector3(0.0, size.y * 0.5, 0.0), size, color, rot_deg, key, outline)


## Vertical cylinder centred at `center`, local Y axis, with separate top/bottom radii.
func cylinder(center: Vector3, top_radius: float, bottom_radius: float, height: float, color: Color, segments := 12, rot_deg := Vector3.ZERO, key := "toon", outline := 0.0) -> void:
	var b := _basis(rot_deg)
	_cylinder_geo(center, top_radius, bottom_radius, height, color, segments, b, key, false)
	if outline > 0.0:
		_cylinder_geo(center, top_radius + outline, bottom_radius + outline, height + outline * 2.0, OUTLINE_COLOR, segments, b, OUTLINE_KEY, true)


## Cone with its base at `base_center` pointing up (+Y) by default.
func cone(base_center: Vector3, radius: float, height: float, color: Color, segments := 10, rot_deg := Vector3.ZERO, key := "toon", outline := 0.0) -> void:
	var b := _basis(rot_deg)
	var center := base_center + b * Vector3(0.0, height * 0.5, 0.0)
	_cylinder_geo(center, 0.0, radius, height, color, segments, b, key, false)
	if outline > 0.0:
		_cylinder_geo(center, 0.0, radius + outline, height + outline * 2.0, OUTLINE_COLOR, segments, b, OUTLINE_KEY, true)


## Low-poly ellipsoid. `scale` stretches it after the radius (e.g. Vector3(1, 0.9, 1.1)).
func sphere(center: Vector3, radius: float, color: Color, scale := Vector3.ONE, segments := 12, rings := 7, key := "toon", outline := 0.0) -> void:
	_sphere_geo(center, radius, color, scale, segments, rings, key, false)
	if outline > 0.0:
		var o_scale := Vector3(scale.x + outline / radius, scale.y + outline / radius, scale.z + outline / radius)
		_sphere_geo(center, radius, OUTLINE_COLOR, o_scale, segments, rings, OUTLINE_KEY, true)


## A cylinder between two points (limbs, handlebars, rails, wires).
func limb(from: Vector3, to: Vector3, radius: float, color: Color, segments := 8, key := "toon", outline := 0.0, round_ends := false) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 0.0001:
		return
	var mid := (from + to) * 0.5
	var up := dir / length
	var basis := _basis_from_up(up)
	_cylinder_geo(mid, radius, radius, length, color, segments, basis, key, false)
	if outline > 0.0:
		_cylinder_geo(mid, radius + outline, radius + outline, length + outline, OUTLINE_COLOR, segments, basis, OUTLINE_KEY, true)
	if round_ends:
		sphere(from, radius, color, Vector3.ONE, segments, 5, key, outline)
		sphere(to, radius, color, Vector3.ONE, segments, 5, key, outline)


## Gable roof: ridge runs along local X, base at `base_center`, rises by `height`.
func gable_roof(base_center: Vector3, width: float, depth: float, height: float, color: Color, rot_deg := Vector3.ZERO, outline := 0.0, ridge_along_x := true) -> void:
	var b := _basis(rot_deg)
	var geo_w := width
	var geo_d := depth
	if not ridge_along_x:
		# Rotate the ridge onto Z; swap extents so world X still spans `width`.
		b = b * Basis(Vector3.UP, PI * 0.5)
		geo_w = depth
		geo_d = width
	_gable_geo(base_center, geo_w, geo_d, height, color, b, "toon", false)
	if outline > 0.0:
		_gable_geo(base_center + Vector3(0.0, 0.0, 0.0), geo_w + outline * 2.0, geo_d + outline * 2.0, height + outline, OUTLINE_COLOR, b, OUTLINE_KEY, true)


## Four-sided pyramid roof with base at `base_center`.
func pyramid(base_center: Vector3, width: float, depth: float, height: float, color: Color, rot_deg := Vector3.ZERO, outline := 0.0) -> void:
	var b := _basis(rot_deg)
	_pyramid_geo(base_center, width, depth, height, color, b, "toon", false)
	if outline > 0.0:
		_pyramid_geo(base_center, width + outline * 2.0, depth + outline * 2.0, height + outline, OUTLINE_COLOR, b, OUTLINE_KEY, true)


## Flat quad facing `normal_hint`. No outline; cloth uses the double-sided material.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, key := "toon", normal_hint := Vector3.UP, outline := 0.0) -> void:
	_quad_geo(a, b, c, d, color, key, normal_hint, false)
	if outline > 0.0:
		var mid := (a + b + c + d) * 0.25
		var n := ((b - a).cross(c - a)).normalized()
		if n.dot(normal_hint) < 0.0:
			n = -n
		var push := n * outline
		_quad_geo(a + push - n * 0.02, b + push - n * 0.02, c + push - n * 0.02, d + push - n * 0.02, OUTLINE_COLOR, OUTLINE_KEY, normal_hint, true)


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, key := "cloth", normal_hint := Vector3(0.0, 0.0, 1.0)) -> void:
	_tri_facing(key, a, b, c, color, normal_hint, false)


## Single-sided flat triangle facing `normal_hint` (used by mountain peaks and tiny details).
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, key := "toon", normal_hint := Vector3.UP) -> void:
	_tri_facing(key, a, b, c, color, normal_hint, false)


## Horizontal rectangle on the ground at height y (top face). Corners are centre + half extents.
func ground_rect(center: Vector3, size_x: float, size_z: float, y: float, color: Color, key := "toon", rot_y_deg := 0.0, outline := 0.0) -> void:
	var hx := size_x * 0.5
	var hz := size_z * 0.5
	var b := _basis(Vector3(0.0, rot_y_deg, 0.0))
	var base := Vector3(center.x, y, center.z)
	var p0 := base + b * Vector3(-hx, 0.0, hz)
	var p1 := base + b * Vector3(hx, 0.0, hz)
	var p2 := base + b * Vector3(hx, 0.0, -hz)
	var p3 := base + b * Vector3(-hx, 0.0, -hz)
	_quad_geo(p0, p1, p2, p3, color, key, Vector3.UP, false)
	if outline > 0.0:
		# Ground decals get an ink border made of four thin strips.
		var t := outline
		var c := OUTLINE_COLOR
		var corners := [p0, p1, p2, p3]
		for i in range(4):
			var a: Vector3 = corners[i]
			var nxt: Vector3 = corners[(i + 1) % 4]
			var dir := (nxt - a).normalized()
			var side := Vector3(-dir.z, 0.0, dir.x) * t
			_quad_geo(a + side, nxt + side, nxt - side, a - side, c, OUTLINE_KEY, Vector3.UP, false)


## Flat ring (with optional inner disc) lying on the ground, for pickup/drop pads.
func flat_ring(center: Vector3, radius_outer: float, radius_inner: float, color: Color, key := "glow_gold", segments := 32, y_offset := 0.04) -> void:
	var c := Vector3(center.x, center.y + y_offset, center.z)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var o0 := c + Vector3(cos(a0), 0.0, sin(a0)) * radius_outer
		var o1 := c + Vector3(cos(a1), 0.0, sin(a1)) * radius_outer
		var i0 := c + Vector3(cos(a0), 0.0, sin(a0)) * radius_inner
		var i1 := c + Vector3(cos(a1), 0.0, sin(a1)) * radius_inner
		_quad_geo(o0, o1, i1, i0, color, key, Vector3.UP, false)


func flat_disc(center: Vector3, radius: float, color: Color, key := "toon", segments := 24, y_offset := 0.04) -> void:
	var c := Vector3(center.x, center.y + y_offset, center.z)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := c + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1 := c + Vector3(cos(a1), 0.0, sin(a1)) * radius
		_tri_facing(key, c, p0, p1, color, Vector3.UP, false)


## Cylinder with both ends, useful for beams and barrels.
func bar(center: Vector3, radius: float, height: float, color: Color, rot_deg := Vector3.ZERO, segments := 10, key := "toon", outline := 0.0) -> void:
	cylinder(center, radius, radius, height, color, segments, rot_deg, key, outline)


# ---------------------------------------------------------------------------
# Commit
# ---------------------------------------------------------------------------

func build_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key in _surface_order:
		var s: Dictionary = _surfaces[key]
		if s["v"].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array(s["v"])
		var normals := PackedVector3Array(s["n"])
		var colors := PackedColorArray(s["c"])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var idx := mesh.get_surface_count() - 1
		mesh.surface_set_material(idx, ToonMaterials.get_material(key))
		mesh.surface_set_name(idx, key)
	return mesh


func build_instance(node_name := "Mesh") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = build_mesh()
	return instance


# ---------------------------------------------------------------------------
# Geometry internals
# ---------------------------------------------------------------------------

func _surface(key: String) -> Dictionary:
	if not _surfaces.has(key):
		_surfaces[key] = {"v": [], "n": [], "c": []}
		_surface_order.append(key)
	return _surfaces[key]


func _basis(rot_deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(rot_deg.x * DEG, rot_deg.y * DEG, rot_deg.z * DEG))


func _basis_from_up(up: Vector3) -> Basis:
	var u := up.normalized()
	var ref := Vector3.FORWARD if absf(u.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(u).normalized()
	var z := x.cross(u).normalized()
	return Basis(x, u, z)


func _emit_ccw(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color, flip := false) -> void:
	# Input triangle is counter-clockwise around n; Godot front faces are clockwise.
	var s := _surface(key)
	if flip:
		s["v"].append(a); s["v"].append(b); s["v"].append(c)
		var inv := -n
		s["n"].append(inv); s["n"].append(inv); s["n"].append(inv)
	else:
		s["v"].append(a); s["v"].append(c); s["v"].append(b)
		s["n"].append(n); s["n"].append(n); s["n"].append(n)
	s["c"].append(color); s["c"].append(color); s["c"].append(color)


func _tri_out(key: String, a: Vector3, b: Vector3, c: Vector3, color: Color, center: Vector3, flip := false) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var mid := (a + b + c) / 3.0
	if n.dot(mid - center) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	_emit_ccw(key, a, b, c, n, color, flip)


func _tri_facing(key: String, a: Vector3, b: Vector3, c: Vector3, color: Color, hint: Vector3, flip := false) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot(hint) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	_emit_ccw(key, a, b, c, n, color, flip)


func _quad_geo(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, key: String, hint: Vector3, flip := false) -> void:
	_tri_facing(key, a, b, c, color, hint, flip)
	_tri_facing(key, a, c, d, color, hint, flip)


func _box_geo(center: Vector3, size: Vector3, color: Color, basis: Basis, key: String, flip: bool) -> void:
	var h := size * 0.5
	var dirs := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	for f in dirs:
		var n_local: Vector3 = f[0]
		var u_axis: Vector3 = f[1]
		var v_axis: Vector3 = f[2]
		var u_len: float = absf(u_axis.dot(h))
		var v_len: float = absf(v_axis.dot(h))
		var p_local: Vector3 = n_local * h
		var a := p_local - u_axis * u_len - v_axis * v_len
		var b := p_local + u_axis * u_len - v_axis * v_len
		var c := p_local + u_axis * u_len + v_axis * v_len
		var d := p_local - u_axis * u_len + v_axis * v_len
		var n := (basis * n_local).normalized()
		var ca := center + basis * a
		var cb := center + basis * b
		var cc := center + basis * c
		var cd := center + basis * d
		_emit_ccw(key, ca, cb, cc, n, color, flip)
		_emit_ccw(key, ca, cc, cd, n, color, flip)


func _cylinder_geo(center: Vector3, top_r: float, bot_r: float, height: float, color: Color, segments: int, basis: Basis, key: String, flip: bool) -> void:
	var hh := height * 0.5
	var top_c := center + basis * Vector3(0.0, hh, 0.0)
	var bot_c := center + basis * Vector3(0.0, -hh, 0.0)
	var top_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		var x := cos(a)
		var z := sin(a)
		top_pts.append(top_c + basis * Vector3(x * top_r, 0.0, z * top_r))
		bot_pts.append(bot_c + basis * Vector3(x * bot_r, 0.0, z * bot_r))
	for i in range(segments):
		var j := (i + 1) % segments
		# Side
		if top_r > 0.0001 and bot_r > 0.0001:
			_tri_out(key, bot_pts[i], top_pts[i], top_pts[j], color, center, flip)
			_tri_out(key, bot_pts[i], top_pts[j], bot_pts[j], color, center, flip)
		elif top_r <= 0.0001:
			# Cone: base ring to apex
			_tri_out(key, bot_pts[i], top_c, bot_pts[j], color, center, flip)
		else:
			_tri_out(key, bot_c, top_pts[i], top_pts[j], color, center, flip)
		# Caps
		if top_r > 0.0001:
			_tri_out(key, top_c, top_pts[i], top_pts[j], color, center, flip)
		if bot_r > 0.0001:
			_tri_out(key, bot_c, bot_pts[i], bot_pts[j], color, center, flip)


func _sphere_geo(center: Vector3, radius: float, color: Color, scale: Vector3, segments: int, rings: int, key: String, flip: bool) -> void:
	var pts: Array = []
	for r in range(rings + 1):
		var phi := PI * float(r) / float(rings)  # 0 = top
		var y := cos(phi)
		var ring_r := sin(phi)
		var row: Array[Vector3] = []
		for s in range(segments):
			var theta := TAU * float(s) / float(segments)
			row.append(center + Vector3(cos(theta) * ring_r * scale.x, y * scale.y, sin(theta) * ring_r * scale.z) * radius)
		pts.append(row)
	for r in range(rings):
		for s in range(segments):
			var s2 := (s + 1) % segments
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r][s2]
			var c: Vector3 = pts[r + 1][s2]
			var d: Vector3 = pts[r + 1][s]
			if r > 0:
				_tri_out(key, a, b, d, color, center, flip)
			if r < rings - 1:
				_tri_out(key, b, c, d, color, center, flip)


func _gable_geo(base_center: Vector3, width: float, depth: float, height: float, color: Color, basis: Basis, key: String, flip: bool) -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	# Local points: ridge along X at z=0,y=height; eaves at y=0,z=+-hd.
	var p := [
		Vector3(-hw, 0.0, -hd), Vector3(hw, 0.0, -hd),      # 0,1 north eave
		Vector3(-hw, 0.0, hd), Vector3(hw, 0.0, hd),        # 2,3 south eave
		Vector3(-hw, height, 0.0), Vector3(hw, height, 0.0), # 4,5 ridge
	]
	for i in range(p.size()):
		p[i] = base_center + basis * p[i]
	var center := base_center + basis * Vector3(0.0, height * 0.32, 0.0)
	# Slopes
	_tri_out(key, p[2], p[3], p[5], color, center, flip)
	_tri_out(key, p[2], p[5], p[4], color, center, flip)
	_tri_out(key, p[0], p[1], p[5], color, center, flip)
	_tri_out(key, p[0], p[5], p[4], color, center, flip)
	# Gable ends
	_tri_out(key, p[0], p[4], p[2], color, center, flip)
	_tri_out(key, p[1], p[5], p[3], color, center, flip)
	# Bottom
	_tri_out(key, p[0], p[1], p[3], color, center, flip)
	_tri_out(key, p[0], p[3], p[2], color, center, flip)


func _pyramid_geo(base_center: Vector3, width: float, depth: float, height: float, color: Color, basis: Basis, key: String, flip: bool) -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var pts := [
		base_center + basis * Vector3(-hw, 0.0, -hd),
		base_center + basis * Vector3(hw, 0.0, -hd),
		base_center + basis * Vector3(hw, 0.0, hd),
		base_center + basis * Vector3(-hw, 0.0, hd),
		base_center + basis * Vector3(0.0, height, 0.0),
	]
	var center := base_center + basis * Vector3(0.0, height * 0.22, 0.0)
	for i in range(4):
		_tri_out(key, pts[i], pts[(i + 1) % 4], pts[4], color, center, flip)
	_tri_out(key, pts[0], pts[1], pts[2], color, center, flip)
	_tri_out(key, pts[0], pts[2], pts[3], color, center, flip)
