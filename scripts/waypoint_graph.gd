class_name WaypointGraph
extends RefCounted
## Road-grid waypoint graph for the AI rider (and debug/tests).
## Grid nodes sit at every (col,row) intersection of MapData.XS / MapData.ZS.
## Edges run along the road lines (even columns/rows) plus the hand-placed
## extra links in MapData.EXTRA_EDGES (restock forecourt, delivery pads,
## gully shortcut and the flyover ramp).

var nodes: Dictionary = {}      ## key -> Vector2(x, z)
var edges: Dictionary = {}      ## key -> Array[String] neighbour keys
## Off-grid pad nodes (restock forecourt, temple, bazaar). Routes may start or
## end on a pad, but never use one as a through-waypoint.
var pads: Dictionary = {}


func _init() -> void:
	build()


func build() -> void:
	nodes.clear()
	edges.clear()
	pads.clear()
	# Grid nodes: every combination of column and row coordinate.
	for col in range(MapData.XS.size()):
		for row in range(MapData.ZS.size()):
			add_node(MapData.node_key(col, row), Vector2(MapData.XS[col], MapData.ZS[row]))
	# Horizontal road lines (even rows) connect all columns left-to-right.
	for row in MapData.ROAD_ROWS:
		for col in range(MapData.XS.size() - 1):
			_connect(MapData.node_key(col, row), MapData.node_key(col + 1, row))
	# Vertical road lines (even columns) connect all rows north-to-south.
	for col in MapData.ROAD_COLS:
		for row in range(MapData.ZS.size() - 1):
			_connect(MapData.node_key(col, row), MapData.node_key(col, row + 1))
	# Extra nodes (restock pad, temple pad, bazaar pad).
	for key in MapData.EXTRA_NODES.keys():
		var p: Vector2 = MapData.EXTRA_NODES[key]
		add_node(key, p)
		pads[key] = true
	# Extra edges: [from_key, to_key, ai_allowed].
	for e in MapData.EXTRA_EDGES:
		if bool(e[2]):
			_connect(str(e[0]), str(e[1]))


func add_node(key: String, p: Vector2) -> void:
	nodes[key] = p
	if not edges.has(key):
		edges[key] = []


func _connect(a: String, b: String) -> void:
	if not nodes.has(a) or not nodes.has(b):
		push_warning("WaypointGraph: unknown node in edge %s -> %s" % [a, b])
		return
	if not edges[a].has(b):
		edges[a].append(b)
	if not edges[b].has(a):
		edges[b].append(a)


func has_node(key: String) -> bool:
	return nodes.has(key)


func pos(key: String) -> Vector2:
	return nodes[key]


func nearest_key(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for key in nodes.keys():
		var q: Vector2 = nodes[key]
		var d := q.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = key
	return best


func nearest_key_xyz(p: Vector3) -> String:
	return nearest_key(Vector2(p.x, p.z))


func path_length(keys: Array) -> float:
	var total := 0.0
	for i in range(keys.size() - 1):
		if nodes.has(keys[i]) and nodes.has(keys[i + 1]):
			total += (nodes[keys[i]] as Vector2).distance_to(nodes[keys[i + 1]])
	return total


## Direction-aware A*/Dijkstra route. Returns an Array of node keys from start
## to end (or just []] when start == end). `yaw` is the rider's current yaw in
## radians (forward = (-sin yaw, -cos yaw)); `skip_first` mimics a rolling start
## where the first node is skipped when within `look_ahead`.
func find_path(start_key: String, end_key: String, from_pos: Vector2, yaw: float, look_ahead: float) -> Array:
	if not nodes.has(start_key) or not nodes.has(end_key):
		return []
	if start_key == end_key:
		return []
	var start_p: Vector2 = nodes[start_key]
	# State key: "prev|cur"; prev "@" is the scooter's current position.
	var start_state := "@|" + start_key
	var dist: Dictionary = {start_state: 0.0}
	var prev: Dictionary = {start_state: ""}
	var visited: Dictionary = {}
	var d0 := from_pos.distance_to(start_p)
	while true:
		var best_key := ""
		var best_val := INF
		for k in dist.keys():
			if not visited.has(k) and float(dist[k]) < best_val:
				best_val = float(dist[k])
				best_key = k
		if best_key == "":
			break
		visited[best_key] = true
		var parts := (best_key as String).split("|")
		var prev_id := parts[0]
		var cur_id := parts[1]
		if cur_id == end_key:
			return _reconstruct(best_key, prev, start_state)
		var cur_p: Vector2 = nodes[cur_id]
		for next_id in edges[cur_id]:
			if not nodes.has(next_id):
				continue
			# Pads are dead ends: only enter one when it is the destination.
			if pads.has(next_id) and next_id != end_key:
				continue
			var next_p: Vector2 = nodes[next_id]
			var yaw_in := 0.0
			var yaw_out := atan2(-(next_p.x - cur_p.x), -(next_p.y - cur_p.y))
			if prev_id == "@":
				if d0 < look_ahead:
					yaw_in = atan2(-(next_p.x - from_pos.x), -(next_p.y - from_pos.y))
					yaw_out = yaw_in
				else:
					yaw_in = atan2(-(cur_p.x - from_pos.x), -(cur_p.y - from_pos.y))
			else:
				var pp: Vector2 = nodes[prev_id]
				yaw_in = atan2(-(cur_p.x - pp.x), -(cur_p.y - pp.y))
			# First move is compared against the rider's current heading,
			# matching the reference AI route planner.
			var turn := wrapf(yaw_out - yaw_in, -PI, PI)
			if prev_id == "@":
				turn = wrapf(yaw_out - yaw, -PI, PI)
			var leg := 0.0
			if prev_id == "@" and d0 < look_ahead:
				leg = from_pos.distance_to(next_p)
			else:
				leg = cur_p.distance_to(next_p)
			var cost := best_val + leg + _turn_penalty(turn)
			var next_state: String = cur_id + "|" + next_id
			if not visited.has(next_state) and cost < float(dist.get(next_state, INF)):
				dist[next_state] = cost
				prev[next_state] = best_key
	return []


func _turn_penalty(turn: float) -> float:
	var a := absf(turn)
	var cost := 0.9 * a * a
	if a > 1.85:
		cost += 30.0 * (a - 1.85)
	return cost


## Builds the full route including the start node (when start != end),
## matching the reference planner: the caller then skips the start node when
## it is already within `look_ahead`.
func _reconstruct(end_state: String, prev: Dictionary, _start_state: String) -> Array:
	var path_keys: Array = []
	var cur := end_state
	while cur != "":
		var parts := cur.split("|")
		path_keys.push_front(parts[1])
		cur = str(prev.get(cur, ""))
	return path_keys
