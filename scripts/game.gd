class_name Game
extends Node3D
## Full Vs-AI match for Momo Express: menu -> race -> pause -> result.
## Owns both scooters, the AI driver, shared Momo Mahal restock apron, rotating
## delivery points, kick / throw / horn combat, hit-stop / slow-mo / shake,
## scoring, HUD state and the match clock. All tuning numbers are exported below.

signal hud_updated(state: Dictionary)
signal match_started
signal match_finished(result: Dictionary)
signal toast_shown(text: String)
signal hit_landed(attacker_is_player: bool, kind: String, stolen: int)
signal difficulty_changed(difficulty: String)
signal paused
signal resumed

const BUNDLE_PATH := "res://data/hinglish.json"

enum State { MENU, PLAYING, PAUSED, RESULT }

const PLAYER_ID := 0
const RIVAL_ID := 1
const HUD_INTERVAL := 0.04
const IMPACT_POOL_SIZE := 8
const IMPACT_LIFE := 0.3
const THROW_GRACE := 0.16

class RiderState:
	var id: int = PLAYER_ID
	var is_player: bool = true
	var scooter: Scooter
	var cooldowns := {"kick": 0.0, "throw": 0.0, "horn": 0.0}
	var invulnerable: float = 0.0
	var restock_progress: float = 0.0
	var delivery_progress: float = 0.0
	var was_in_shop: bool = false
	var stats := {
		"score": 0,
		"deliveries": 0,
		"kicks": 0,
		"throws": 0,
		"momo_hits": 0,
		"steamers_lost": 0,
		"canisters": 0,
		"boosts": 0,
	}


class ImpactFx:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var life: float = 0.0


@export_group("Scene Wiring")
@export var player_path: NodePath = ^"Player"
@export var rival_path: NodePath = ^"Rival"
@export var camera_path: NodePath = ^"Camera"
@export var sfx_path: NodePath = ^"Sfx"
@export var ui_path: NodePath = ^"UI"
@export var ai_path: NodePath = ^"AI"
@export var beacon_path: NodePath = ^"Beacon"
@export var projectiles_path: NodePath = ^"Projectiles"
@export var canisters_path: NodePath = ^"Canisters"

@export_group("Match")
## Length of one Vs-AI match in seconds. Web game: 120.
@export var match_seconds: float = MapData.MATCH_SECONDS
## Steamers carried when a match starts (0-5). Web game: 5.
@export_range(1, 5, 1) var max_steamers: int = MapData.MAX_STEAMERS
## Rival difficulty chosen in the menu. Loads the matching AiDriver preset.
@export_enum("easy", "normal", "hard") var difficulty: String = "normal"
## Master sound switch from the Settings screen.
@export var sound_enabled: bool = true
## Screen shake switch from the Settings screen.
@export var shake_enabled: bool = true

@export_group("Restock (Momo Mahal)")
## Outer radius of the restock apron around MapData.RESTOCK_POS.
@export var restock_outer_radius: float = MapData.RESTOCK_RADIUS
## Inner radius of the restock apron (0 = a full disc).
@export var restock_inner_radius: float = 0.0
## Must be rolling at or below this speed (m/s) to load steamers.
@export var restock_max_speed: float = MapData.RESTOCK_MAX_SPEED
## Seconds per steamer while parked in the apron.
@export var restock_interval: float = MapData.RESTOCK_INTERVAL

@export_group("Delivery")
## Radius of the active delivery drop point.
@export var delivery_radius: float = MapData.DELIVERY_RADIUS
## Seconds per steamer handed over while inside the drop point.
@export var delivery_interval: float = MapData.DELIVERY_INTERVAL
## The drop point moves on after this many seconds.
@export var delivery_rotate_seconds: float = MapData.DELIVERY_ROTATE_SECONDS
## Points scored per steamer delivered (a full 5-steamer stack = 15).
@export var delivery_points_per_steamer: int = MapData.DELIVERY_POINTS_PER_STEAMER

@export_group("Combat: Kick")
@export var kick_range: float = 2.9
@export var kick_side_dot: float = 0.15
@export var kick_forward_reach: float = 2.4
@export var kick_forward_min: float = -0.45
@export var kick_cooldown: float = 0.85
@export var kick_knock_speed: float = 9.5
@export_range(0, 5, 1) var kick_steamers_lost: int = 1

@export_group("Combat: Throw")
@export var throw_cooldown: float = 1.35
## Horizontal launch speed (m/s).
@export var throw_speed: float = 16.5
## Vertical launch speed (m/s).
@export var throw_lift: float = 4.2
## Share of scooter velocity carried by the thrown momo.
@export var throw_inherit: float = 0.35
## Seconds a thrown steamer stays live.
@export var throw_life: float = 1.8
@export var throw_hit_radius: float = 1.25
@export var throw_hit_height: float = 2.4
## Knockback speed = throw_hit_radius * this.
@export var throw_knock_factor: float = 5.6
@export_range(0, 5, 1) var throw_steamers_lost: int = 1
## Marker pulse speed on live projectiles.
@export var projectile_marker_pulse: float = 2.6

@export_group("Combat: Horn")
@export var horn_cooldown: float = 0.8

@export_group("Combat: Feel")
## Freeze-frame length on impact (seconds).
@export var hit_stop: float = 0.065
## Simulation time scale during slow-mo (0.35 = 35% speed).
@export_range(0.05, 1.0, 0.01) var slow_mo_scale: float = 0.35
## Slow-mo length on big hits (seconds).
@export var slow_mo_duration: float = 0.34
## Camera shake strength on impact.
@export var hit_shake: float = 0.42
## Grace window after a hit so one kick cannot drain the whole stack (seconds).
@export var invulnerability_time: float = 0.6

@export_group("Scoring & Crash Loss")
## Points for landing a kick.
@export var score_kick: int = 1
## Points for landing a thrown momo.
@export var score_momo_hit: int = 1
## Steamers knocked off by slamming a wall.
@export_range(0, 5, 1) var crash_steamers_lost: int = 1

var state: State = State.MENU
var time_left: float = MapData.MATCH_SECONDS
var elapsed: float = 0.0
var hit_stop_timer: float = 0.0
var slow_mo_timer: float = 0.0
var delivery_index: int = 0
var delivery_timer: float = MapData.DELIVERY_ROTATE_SECONDS
var graph: WaypointGraph
var ai: AiDriver
var player: Scooter
var rival: Scooter
var camera: FollowCamera
var sfx: Sfx
var ui: GameUI
var player_state: RiderState
var rival_state: RiderState
var canisters: CanisterField

var _beacon: Node3D
var _projectiles_root: Node3D
var _impacts_root: Node3D
var _feel_fx: FeelFx
var _beacon_beam: MeshInstance3D
var _beacon_ring: MeshInstance3D
var _beacon_gem: MeshInstance3D
var _beacon_beam_mat: StandardMaterial3D
var _beacon_ring_mat: StandardMaterial3D
var _beacon_gem_mat: StandardMaterial3D
var _beacon_color := Color("#ffb000")
var _projectiles: Array[MomoProjectile] = []
var _projectile_serial: int = 0
var _impacts: Array[ImpactFx] = []
var _player_actions: Array[String] = []
var _hud_timer: float = 0.0
var _toast_cooldown: float = 0.0
var _boost_toast_cooldown: float = 0.0
var _fx_time: float = 0.0
var _finished: bool = false
var _debug_ai_paused: bool = false
var _rng := RandomNumberGenerator.new()
var _last_hud_state: Dictionary = {}
var _last_result: Dictionary = {}
var _last_toast: String = ""
var _ui_strings: Dictionary = {}
var _memes: Dictionary = {}

var _tutorial_seen: bool = false
var _tutorial_active: bool = false
var _tutorial_step: int = 0
var _tutorial_step_time: float = 0.0
var _tutorial_total_time: float = 0.0
var _tutorial_drive_hold: float = 0.0
var _tutorial_apron_hold: float = 0.0
var _tutorial_event: bool = false

var _vip_active: bool = false
var _vip_announced: bool = false
var _comeback_ready_player: bool = false
var _comeback_ready_rival: bool = false
var _comeback_prev_trailing_player: bool = false
var _comeback_prev_trailing_rival: bool = false


func _ready() -> void:
	_rng.randomize()
	_load_texts()
	_tutorial_seen = _load_tutorial_seen()
	_resolve_nodes()
	if sfx != null:
		sfx.set_enabled(sound_enabled)
	_setup_scooters()
	_setup_ai()
	_build_beacon()
	_build_impacts()
	_build_feel_fx()
	_setup_ui()
	_enter_menu()


## UI text and meme lines come from data/hinglish.json (single source, Hinglish only for now).
func _load_texts() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLE_PATH))
	if parsed is Dictionary:
		var bundle := parsed as Dictionary
		_ui_strings = bundle.get("ui", {}) as Dictionary
		_memes = bundle.get("memes", {}) as Dictionary
	else:
		push_warning("Game: could not load %s" % BUNDLE_PATH)
		_ui_strings = {}
		_memes = {}


## Look up a UI string by key and fill {placeholders}.
func ui_text(key: String, vars: Dictionary = {}) -> String:
	var raw: Variant = _ui_strings.get(key, key)
	var out := str(raw)
	for k in vars.keys():
		out = out.replace("{" + str(k) + "}", str(vars[k]))
	return out


## Random meme line for `key` (kick, hit, horn, deliver, ...), placeholders filled.
func meme_text(key: String, vars: Dictionary = {}) -> String:
	var raw: Variant = _memes.get(key, "")
	var line := ""
	if raw is Array:
		var lines := raw as Array
		if not lines.is_empty():
			line = str(lines[randi() % lines.size()])
	elif raw is String:
		line = str(raw)
	for k in vars.keys():
		line = line.replace("{" + str(k) + "}", str(vars[k]))
	return line


# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func _resolve_nodes() -> void:
	player = get_node_or_null(player_path) as Scooter
	rival = get_node_or_null(rival_path) as Scooter
	camera = get_node_or_null(camera_path) as FollowCamera
	sfx = get_node_or_null(sfx_path) as Sfx
	ui = get_node_or_null(ui_path) as GameUI
	ai = get_node_or_null(ai_path) as AiDriver
	_beacon = get_node_or_null(beacon_path) as Node3D
	_projectiles_root = get_node_or_null(projectiles_path) as Node3D
	canisters = get_node_or_null(canisters_path) as CanisterField

	if player == null:
		player = _spawn_fallback_scooter(MapData.PLAYER_SPAWN_POS, true)
		player.name = "Player"
	if rival == null:
		rival = _spawn_fallback_scooter(MapData.RIVAL_SPAWN_POS, false)
		rival.name = "Rival"
		rival.body_color = Palette.BODY_TEAL
		rival.accent_color = Palette.GOLD_BRIGHT
		rival.jacket_color = Color("#6d2f45")
		rival.helmet_color = Color("#f4e6c8")
	if sfx == null:
		sfx = Sfx.new()
		sfx.name = "Sfx"
		add_child(sfx)
	if camera == null:
		camera = FollowCamera.new()
		camera.name = "Camera"
		add_child(camera)
		camera.target_path = camera.get_path_to(player)
		camera.current = true
	if ui == null:
		ui = GameUI.new()
		ui.name = "UI"
		add_child(ui)
	if _beacon == null:
		_beacon = Node3D.new()
		_beacon.name = "Beacon"
		add_child(_beacon)
	if _projectiles_root == null:
		_projectiles_root = Node3D.new()
		_projectiles_root.name = "Projectiles"
		add_child(_projectiles_root)
	if canisters == null:
		canisters = CanisterField.new()
		canisters.name = "Canisters"
		add_child(canisters)


func _spawn_fallback_scooter(spawn_pos: Vector3, is_player: bool) -> Scooter:
	var scene: PackedScene = load("res://scenes/scooter.tscn") as PackedScene
	var sc := scene.instantiate() as Scooter
	sc.is_player_controlled = is_player
	sc.spawn_position = spawn_pos
	sc.spawn_yaw_degrees = MapData.PLAYER_SPAWN_YAW_DEG if is_player else MapData.RIVAL_SPAWN_YAW_DEG
	add_child(sc)
	return sc


func _setup_scooters() -> void:
	player.is_player_controlled = true
	player.spawn_position = MapData.PLAYER_SPAWN_POS
	player.spawn_yaw_degrees = MapData.PLAYER_SPAWN_YAW_DEG
	player.auto_simulate = false
	player.set_physics_process(false)
	player.steamer_count = max_steamers
	player.reset_to_spawn()
	player.clear_boost()

	rival.is_player_controlled = false
	rival.spawn_position = MapData.RIVAL_SPAWN_POS
	rival.spawn_yaw_degrees = MapData.RIVAL_SPAWN_YAW_DEG
	rival.auto_simulate = false
	rival.set_physics_process(false)
	rival.steamer_count = max_steamers
	rival.reset_to_spawn()
	rival.clear_boost()

	player_state = _make_rider(PLAYER_ID, true, player)
	rival_state = _make_rider(RIVAL_ID, false, rival)
	player.crashed.connect(_on_scooter_crashed.bind(player_state))
	rival.crashed.connect(_on_scooter_crashed.bind(rival_state))
	player.drift_boosted.connect(_on_scooter_drift_boosted.bind(player_state))
	rival.drift_boosted.connect(_on_scooter_drift_boosted.bind(rival_state))
	player.boosted.connect(_on_scooter_boosted.bind(player_state))
	rival.boosted.connect(_on_scooter_boosted.bind(rival_state))


func _make_rider(id: int, is_player: bool, scooter: Scooter) -> RiderState:
	var rs := RiderState.new()
	rs.id = id
	rs.is_player = is_player
	rs.scooter = scooter
	return rs


func _setup_ai() -> void:
	graph = WaypointGraph.new()
	if ai == null:
		ai = AiDriver.new()
		ai.name = "AI"
		add_child(ai)
	if ai.difficulty != difficulty:
		ai.set_difficulty(difficulty)
	ai.configure(rival, player, graph)
	rival.speed_scale = ai.speed_scale


func _setup_ui() -> void:
	ui.play_pressed.connect(_on_ui_play_pressed)
	ui.difficulty_selected.connect(_on_ui_difficulty_selected)
	ui.resume_pressed.connect(_on_ui_resume_pressed)
	ui.restart_pressed.connect(_on_ui_restart_pressed)
	ui.menu_pressed.connect(_on_ui_menu_pressed)
	ui.play_again_pressed.connect(_on_ui_play_again_pressed)
	ui.pause_pressed.connect(_on_ui_pause_pressed)
	ui.sound_toggled.connect(_on_ui_sound_toggled)
	ui.shake_toggled.connect(_on_ui_shake_toggled)
	ui.tutorial_requested.connect(_on_ui_tutorial_requested)
	ui.tutorial_skip_pressed.connect(_on_ui_tutorial_skip_pressed)
	ui.boost_held_changed.connect(_on_ui_boost_held_changed)
	ui.set_settings(sound_enabled, difficulty, shake_enabled)
	if camera != null:
		camera.set_shake_enabled(shake_enabled)


func _build_beacon() -> void:
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.78
	beam_mesh.bottom_radius = 1.35
	beam_mesh.height = 6.4
	beam_mesh.radial_segments = 18
	beam_mesh.rings = 1
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	_beacon_beam_mat = _unshaded_mat(Color(1.0, 0.69, 0.0, 0.16), false, true)
	_beacon_beam = MeshInstance3D.new()
	_beacon_beam.name = "Beam"
	_beacon_beam.mesh = beam_mesh
	_beacon_beam.material_override = _beacon_beam_mat
	_beacon_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_beam.position = Vector3(0.0, 3.2, 0.0)
	_beacon.add_child(_beacon_beam)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.1
	ring_mesh.outer_radius = 2.35
	ring_mesh.rings = 36
	ring_mesh.ring_segments = 6
	_beacon_ring_mat = _unshaded_mat(Color(1.0, 0.69, 0.0, 0.85), false, true)
	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.name = "Ring"
	_beacon_ring.mesh = ring_mesh
	_beacon_ring.material_override = _beacon_ring_mat
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_ring.position = Vector3(0.0, 0.07, 0.0)
	_beacon.add_child(_beacon_ring)

	var gem_mesh := SphereMesh.new()
	gem_mesh.radius = 0.46
	gem_mesh.height = 0.92
	gem_mesh.radial_segments = 4
	gem_mesh.rings = 2
	_beacon_gem_mat = _unshaded_mat(Color(1.0, 0.69, 0.0, 0.95), false, true)
	_beacon_gem = MeshInstance3D.new()
	_beacon_gem.name = "Gem"
	_beacon_gem.mesh = gem_mesh
	_beacon_gem.material_override = _beacon_gem_mat
	_beacon_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_gem.position = Vector3(0.0, 4.5, 0.0)
	_beacon.add_child(_beacon_gem)


func _unshaded_mat(color: Color, double_sided: bool = false, no_depth_write: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if no_depth_write:
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


func _build_impacts() -> void:
	_impacts_root = Node3D.new()
	_impacts_root.name = "Impacts"
	add_child(_impacts_root)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.35
	ring_mesh.outer_radius = 0.62
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6
	for i in range(IMPACT_POOL_SIZE):
		var mat := _unshaded_mat(Color(1.0, 0.69, 0.0, 0.0), true, true)
		var node := MeshInstance3D.new()
		node.name = "Impact%d" % i
		node.mesh = ring_mesh
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		_impacts_root.add_child(node)
		var fx := ImpactFx.new()
		fx.node = node
		fx.mat = mat
		_impacts.append(fx)


func _build_feel_fx() -> void:
	if _feel_fx != null:
		return
	_feel_fx = FeelFx.new()
	_feel_fx.name = "FeelFx"
	add_child(_feel_fx)


# ---------------------------------------------------------------------------
# Menu / pause / result flow
# ---------------------------------------------------------------------------

func _enter_menu() -> void:
	state = State.MENU
	_finished = false
	hit_stop_timer = 0.0
	slow_mo_timer = 0.0
	_player_actions.clear()
	_cleanup_projectiles()
	_clear_impacts()
	if _feel_fx != null:
		_feel_fx.reset()
	_tutorial_active = false
	_vip_active = false
	_vip_announced = false
	_comeback_ready_player = false
	_comeback_ready_rival = false
	_comeback_prev_trailing_player = false
	_comeback_prev_trailing_rival = false
	if ai != null:
		ai.clear_actions()
	if canisters != null:
		canisters.reset_all()
	if player != null:
		player.set_racing(false)
		player.reset_to_spawn()
		player.clear_boost()
		player.steamer_count = max_steamers
	if rival != null:
		rival.set_racing(false)
		rival.reset_to_spawn()
		rival.clear_boost()
		rival.steamer_count = max_steamers
	if ui != null:
		ui.clear_touch_boost()
	if _beacon != null:
		_beacon.visible = false
	if camera != null:
		camera.set_menu_view(true)
		camera.set_shake_enabled(shake_enabled)
	if sfx != null:
		sfx.set_engine_active(false)
	if ui != null:
		ui.show_menu({"difficulty": difficulty})


## Start (or restart) a match from the menu, pause or result screen.
## `force_tutorial` replays the first-delivery tutorial even if already seen.
func start_match(difficulty_override: Variant = null, force_tutorial: bool = false) -> void:
	if difficulty_override is String:
		set_difficulty(str(difficulty_override))
	if ai.difficulty != difficulty:
		set_difficulty(difficulty)
	_cleanup_projectiles()
	_clear_impacts()
	if _feel_fx != null:
		_feel_fx.reset()
	_finished = false
	state = State.PLAYING
	time_left = match_seconds
	elapsed = 0.0
	_fx_time = 0.0
	hit_stop_timer = 0.0
	slow_mo_timer = 0.0
	_hud_timer = 0.0
	_toast_cooldown = 0.0
	_boost_toast_cooldown = 0.0
	_player_actions.clear()
	_debug_ai_paused = false
	if canisters != null:
		canisters.reset_all()
	_reset_rider(player_state, true)
	_reset_rider(rival_state, true)
	rival.speed_scale = ai.speed_scale
	ai.reset()
	delivery_index = _rng.randi_range(0, MapData.DELIVERY_POINTS.size() - 1)
	delivery_timer = delivery_rotate_seconds
	_vip_active = false
	_vip_announced = false
	_comeback_ready_player = false
	_comeback_ready_rival = false
	_comeback_prev_trailing_player = false
	_comeback_prev_trailing_rival = false
	_begin_tutorial(force_tutorial)
	_update_beacon()
	if _beacon != null:
		_beacon.visible = true
	camera.set_menu_view(false)
	camera.set_shake_enabled(shake_enabled)
	camera.snap()
	sfx.set_engine_active(true)
	sfx.play("go")
	ui.show_hud()
	ui.show_banner(ui_text("prompt.go"))
	_emit_hud()
	match_started.emit()


func _reset_rider(rs: RiderState, reset_cargo: bool) -> void:
	var sc := rs.scooter
	sc.reset_to_spawn()
	sc.clear_boost()
	if reset_cargo:
		sc.steamer_count = max_steamers
	sc.set_racing(true)
	rs.cooldowns["kick"] = 0.0
	rs.cooldowns["throw"] = 0.0
	rs.cooldowns["horn"] = 0.0
	rs.invulnerable = 0.0
	rs.restock_progress = 0.0
	rs.delivery_progress = 0.0
	rs.was_in_shop = false
	rs.stats = {
		"score": 0,
		"deliveries": 0,
		"kicks": 0,
		"throws": 0,
		"momo_hits": 0,
		"steamers_lost": 0,
		"canisters": 0,
		"boosts": 0,
	}


func pause_match() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	_player_actions.clear()
	ai.clear_actions()
	if player != null:
		player.set_touch_boost(false)
		player.boost_input = false
		player.boost_active = false
	if ui != null:
		ui.clear_touch_boost()
	sfx.set_engine_active(false)
	ui.show_pause()
	paused.emit()


func resume_match() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	camera.snap()
	sfx.set_engine_active(true)
	ui.show_hud()
	_emit_hud()
	resumed.emit()


func restart_match() -> void:
	start_match()


func go_to_menu() -> void:
	_enter_menu()


func set_difficulty(new_difficulty: String) -> void:
	if not AiDriver.PRESETS.has(new_difficulty):
		new_difficulty = "normal"
	if difficulty == new_difficulty and ai != null and ai.difficulty == new_difficulty:
		return
	difficulty = new_difficulty
	if ai != null:
		ai.set_difficulty(new_difficulty)
	if rival != null and ai != null:
		rival.speed_scale = ai.speed_scale
	difficulty_changed.emit(difficulty)


func _on_ui_play_pressed() -> void:
	sfx.play("ui")
	start_match()


func _on_ui_difficulty_selected(diff: String) -> void:
	sfx.play("ui")
	set_difficulty(diff)
	if ui != null:
		ui.set_difficulty(difficulty)


func _on_ui_sound_toggled(enabled: bool) -> void:
	sound_enabled = enabled
	if sfx != null:
		sfx.set_enabled(enabled)
		if enabled:
			sfx.play("ui")
	if ui != null:
		ui.set_settings(sound_enabled, difficulty, shake_enabled)


func _on_ui_shake_toggled(enabled: bool) -> void:
	shake_enabled = enabled
	if camera != null:
		camera.set_shake_enabled(enabled)
	if sfx != null:
		sfx.play("ui")
	if ui != null:
		ui.set_settings(sound_enabled, difficulty, shake_enabled)


func _on_ui_tutorial_requested() -> void:
	if sfx != null:
		sfx.play("ui")
	if ui != null:
		ui.hide_settings()
	start_match(null, true)


func _on_ui_tutorial_skip_pressed() -> void:
	if sfx != null:
		sfx.play("ui")
	_end_tutorial(true)


func _on_ui_resume_pressed() -> void:
	sfx.play("ui")
	resume_match()


func _on_ui_restart_pressed() -> void:
	sfx.play("ui")
	restart_match()


func _on_ui_menu_pressed() -> void:
	sfx.play("ui")
	go_to_menu()


func _on_ui_play_again_pressed() -> void:
	sfx.play("ui")
	start_match()


func _on_ui_pause_pressed() -> void:
	sfx.play("ui")
	pause_match()


func _on_ui_boost_held_changed(held: bool) -> void:
	if player != null and state == State.PLAYING:
		player.set_touch_boost(held)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if ui != null and ui.is_settings_open():
		return
	if _tutorial_active and state == State.PLAYING and event is InputEventKey:
		var tkey := event as InputEventKey
		if (
			tkey.pressed
			and not tkey.echo
			and (tkey.keycode == FeelConfig.TUTORIAL_SKIP_KEY or tkey.physical_keycode == FeelConfig.TUTORIAL_SKIP_KEY)
		):
			get_viewport().set_input_as_handled()
			_end_tutorial(true)
			return
	if event.is_action_pressed("pause_game"):
		if state == State.PLAYING or state == State.PAUSED:
			get_viewport().set_input_as_handled()
			if state == State.PLAYING:
				pause_match()
			else:
				resume_match()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if state == State.MENU:
			if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				start_match()
		elif state == State.RESULT:
			if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
				start_match()


func _capture_player_actions() -> void:
	for action in ["kick_left", "kick_right", "throw_momo", "horn"]:
		if Input.is_action_just_pressed(action):
			_player_actions.append(action)


# ---------------------------------------------------------------------------
# Simulation tick (manual fixed-step so hit-stop and slow-mo are exact)
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	_capture_player_actions()
	_tick_match(delta)


func _tick_match(delta: float) -> void:
	elapsed += delta
	_toast_cooldown = maxf(_toast_cooldown - delta, 0.0)
	_boost_toast_cooldown = maxf(_boost_toast_cooldown - delta, 0.0)

	if hit_stop_timer > 0.0:
		hit_stop_timer = maxf(hit_stop_timer - delta, 0.0)
		_tick_hud(delta)
		return

	var time_scale := slow_mo_scale if slow_mo_timer > 0.0 else 1.0
	if slow_mo_timer > 0.0:
		slow_mo_timer = maxf(slow_mo_timer - delta, 0.0)
	var sim_dt := delta * time_scale
	time_left = maxf(time_left - delta, 0.0)
	_update_vip_state()

	# AI decides against the current delivery target.
	if not _debug_ai_paused:
		ai.think(sim_dt, _ai_context())
	else:
		rival.throttle_input = 0.0
		rival.steer_input = 0.0
		rival.handbrake_input = true
		rival.boost_input = false

	# Consume edge-triggered actions before the scooters move.
	var player_actions := _player_actions.duplicate()
	_player_actions.clear()
	_handle_action_list(player_state, rival_state, player_actions)
	_handle_action_list(rival_state, player_state, ai.take_actions())

	_tick_rider(player_state, sim_dt)
	_tick_rider(rival_state, sim_dt)

	player.simulate(sim_dt)
	rival.simulate(sim_dt)

	_update_canisters(sim_dt)
	_update_projectiles(sim_dt)
	_update_restock(player_state, sim_dt)
	_update_restock(rival_state, sim_dt)
	_update_delivery(player_state, sim_dt)
	_update_delivery(rival_state, sim_dt)

	delivery_timer -= sim_dt
	if delivery_timer <= 0.0:
		_rotate_delivery()

	_tick_tutorial(delta)
	_tick_hud(delta)

	if time_left <= 0.0:
		_finish()


func _ai_context() -> Dictionary:
	return {
		"delivery": current_delivery(),
		"shop_inner": restock_inner_radius,
		"shop_outer": restock_outer_radius,
		"delivery_radius": delivery_radius,
		"kick_range": kick_range,
		"kick_forward_reach": kick_forward_reach,
		"kick_ready": float(rival_state.cooldowns["kick"]) <= 0.0,
		"throw_ready": float(rival_state.cooldowns["throw"]) <= 0.0,
		"horn_ready": float(rival_state.cooldowns["horn"]) <= 0.0,
		"boost_meter": rival.boost_meter,
		"canisters": canisters.active_spots() if canisters != null else [],
	}


func _tick_rider(rs: RiderState, dt: float) -> void:
	for key in ["kick", "throw", "horn"]:
		rs.cooldowns[key] = maxf(float(rs.cooldowns[key]) - dt, 0.0)
	rs.invulnerable = maxf(rs.invulnerable - dt, 0.0)


# ---------------------------------------------------------------------------
# Combat
# ---------------------------------------------------------------------------

func _handle_action_list(attacker: RiderState, victim: RiderState, actions: Array) -> void:
	if actions.is_empty():
		return
	var kick_left := actions.has("kick_left")
	var kick_right := actions.has("kick_right")
	if (kick_left or kick_right) and float(attacker.cooldowns["kick"]) <= 0.0:
		attacker.cooldowns["kick"] = kick_cooldown
		_resolve_kick(attacker, victim, "kick_left" if kick_left else "kick_right")

	if actions.has("throw_momo") and float(attacker.cooldowns["throw"]) <= 0.0:
		attacker.cooldowns["throw"] = throw_cooldown
		_throw_momo(attacker, victim)

	if actions.has("horn") and float(attacker.cooldowns["horn"]) <= 0.0:
		attacker.cooldowns["horn"] = horn_cooldown
		sfx.play("horn")
		_toast(meme_text("horn"))


func _resolve_kick(attacker: RiderState, victim: RiderState, action: String) -> void:
	var ap := attacker.scooter.global_position
	var vp := victim.scooter.global_position
	var dx := vp.x - ap.x
	var dz := vp.z - ap.z
	var dist := sqrt(dx * dx + dz * dz)
	attacker.scooter.play_kick(-1 if action == "kick_left" else 1)
	if dist < 0.001:
		sfx.play("kick")
		return
	var ux := dx / dist
	var uz := dz / dist
	var fwd := _forward_2d(attacker.scooter)
	var left := _left_2d(attacker.scooter)
	var left_dot := ux * left.x + uz * left.y
	var side_dot := left_dot if action == "kick_left" else -left_dot
	var forward := dx * fwd.x + dz * fwd.y

	var landed := (
		dist <= kick_range
		and side_dot >= kick_side_dot
		and forward <= kick_forward_reach
		and forward >= kick_forward_min
	)
	if not landed:
		sfx.play("kick")
		return
	sfx.play("kick")
	# Kick the victim away from the attacker plus a little of the attacker's
	# forward momentum.
	var nx := ux * 0.78 + fwd.x * 0.22
	var nz := uz * 0.78 + fwd.y * 0.22
	_apply_hit(attacker, victim, nx, nz, kick_knock_speed, "kick")
	_spawn_impact(Vector3(vp.x + ux * 0.4, vp.y + 1.15, vp.z + uz * 0.4), Color("#ffb000"))


func _throw_momo(attacker: RiderState, victim: RiderState) -> void:
	var sc := attacker.scooter
	var n_before := sc.steamer_count
	if n_before <= 0:
		return
	var xf := sc.global_transform
	var local_origin := Vector3(0.0, 1.00 + float(maxi(n_before - 1, 0)) * 0.185, 0.80)
	var origin := xf * local_origin
	var fwd3 := -xf.basis.z
	fwd3.y = 0.0
	if fwd3.length_squared() < 0.0001:
		fwd3 = Vector3.FORWARD
	fwd3 = fwd3.normalized()
	var vel := Vector3(
		fwd3.x * throw_speed + sc.velocity.x * throw_inherit,
		throw_lift,
		fwd3.z * throw_speed + sc.velocity.z * throw_inherit
	)
	var spin := Vector3(5.5, 1.2, -4.2).rotated(Vector3.UP, atan2(fwd3.x, fwd3.z))

	sc.steamer_count = n_before - 1
	attacker.stats["throws"] = int(attacker.stats["throws"]) + 1
	if attacker.is_player:
		_tutorial_note_event("throw")

	var proj := MomoProjectile.new()
	proj.name = "Momo%d" % _projectile_serial
	_projectile_serial += 1
	proj.marker_pulse = projectile_marker_pulse
	_projectiles_root.add_child(proj)
	proj.launch(origin, vel, spin, attacker.id, victim.id, throw_life, THROW_GRACE)
	_projectiles.append(proj)

	sfx.play("throw")
	_toast(meme_text("momoThrow"))
	_emit_hud()


func _update_projectiles(dt: float) -> void:
	var i := _projectiles.size() - 1
	while i >= 0:
		var p := _projectiles[i]
		p.step(dt)
		if p.alive and p.grace <= 0.0:
			var victim := _rider_by_id(p.victim_id)
			if victim != null:
				var vpos := victim.scooter.global_position
				var ppos := p.global_position
				var dx := ppos.x - vpos.x
				var dz := ppos.z - vpos.z
				var horizontal := sqrt(dx * dx + dz * dz)
				var dy := ppos.y - vpos.y
				if horizontal <= throw_hit_radius and dy >= -0.5 and dy <= throw_hit_height:
					var lv := p.velocity
					var hlen := sqrt(lv.x * lv.x + lv.z * lv.z)
					if hlen < 0.001:
						hlen = 1.0
					var hx := lv.x / hlen
					var hz := lv.z / hlen
					if horizontal > 0.001:
						hx = dx / horizontal
						hz = dz / horizontal
					var nx := hx * 0.65 + (lv.x / hlen) * 0.35
					var nz := hz * 0.65 + (lv.z / hlen) * 0.35
					_apply_hit(_rider_by_id(p.owner_id), victim, nx, nz, throw_hit_radius * throw_knock_factor, "throw")
					_spawn_impact(ppos, Color("#ffe08a"))
					p.alive = false
		if not p.alive:
			_projectiles.remove_at(i)
			p.queue_free()
		i -= 1


func _apply_hit(attacker: RiderState, victim: RiderState, nx: float, nz: float, knock_speed: float, kind: String) -> void:
	if attacker == null:
		return
	var safe := victim.invulnerable <= 0.0
	victim.scooter.apply_knock(nx, nz, knock_speed)
	if not safe:
		victim.scooter.jolt_visual(FeelConfig.HIT_WOBBLE_SMALL)
		sfx.play("hit")
		return
	victim.invulnerable = invulnerability_time

	var score_gain := score_kick if kind == "kick" else score_momo_hit
	if kind == "kick":
		attacker.stats["kicks"] = int(attacker.stats["kicks"]) + 1
	else:
		attacker.stats["momo_hits"] = int(attacker.stats["momo_hits"]) + 1
	attacker.stats["score"] = int(attacker.stats["score"]) + score_gain

	var stolen := 0
	if victim.scooter.steamer_count > 0:
		var lost: int = kick_steamers_lost if kind == "kick" else throw_steamers_lost
		if lost > 0:
			# Creak + flash + edge warning play while the top steamer is still
			# shown; the visual drops it when the warning timer runs out.
			_trigger_tip_warning(victim)
		for _k in range(lost):
			if victim.scooter.steamer_count > 0:
				victim.scooter.steamer_count -= 1
				victim.stats["steamers_lost"] = int(victim.stats["steamers_lost"]) + 1
				stolen += 1

	# Fight feel: wobble, hit-stop, slow-mo on the big hits, camera shake.
	var big := kind == "throw" or victim.is_player or victim.scooter.steamer_count == 0
	victim.scooter.jolt_visual(FeelConfig.HIT_WOBBLE_BIG if big else FeelConfig.HIT_WOBBLE_SMALL)
	sfx.play("hit")
	hit_stop_timer = maxf(
		hit_stop_timer,
		hit_stop * (FeelConfig.HIT_STOP_BIG_SCALE if big else FeelConfig.HIT_STOP_SMALL_SCALE)
	)
	if big:
		slow_mo_timer = maxf(slow_mo_timer, slow_mo_duration)
	camera.add_shake(hit_shake * (FeelConfig.HIT_SHAKE_BIG_SCALE if big else FeelConfig.HIT_SHAKE_SMALL_SCALE))

	# World-space dust + flying momos and HUD floating text.
	if _feel_fx != null:
		_feel_fx.spawn_hit(
			victim.scooter.global_position,
			Vector3(nx, 0.0, nz),
			stolen,
			victim.scooter.velocity
		)
	if ui != null:
		var victim_anchor := "player" if victim.is_player else "rival"
		var victim_color := "red" if victim.is_player else "blue"
		if stolen > 0:
			ui.spawn_float_text(ui_text("hud.floatLost", {"n": stolen}), victim_anchor, victim_color)
		var attacker_anchor := "player" if attacker.is_player else "rival"
		var attacker_color := "red" if attacker.is_player else "blue"
		ui.spawn_float_text("+%d" % score_gain, attacker_anchor, attacker_color)

	if kind == "kick" and attacker.is_player:
		_tutorial_note_event("kick")
	_update_comeback_ready()
	var victim_name := ui_text("hud.you") if victim.is_player else ui_text("hud.rival")
	_toast(meme_text("kick" if kind == "kick" else "hit", {"rival": victim_name}))
	hit_landed.emit(attacker.is_player, kind, stolen)
	_emit_hud()


func _trigger_tip_warning(rider: RiderState) -> void:
	if rider == null or rider.scooter == null:
		return
	rider.scooter.tip_warning(FeelConfig.TIP_WARN_SECONDS)
	if sfx != null:
		if rider.is_player:
			sfx.play("creak", FeelConfig.CREAK_PITCH)
		else:
			sfx.play("creak", FeelConfig.CREAK_RIVAL_PITCH, FeelConfig.CREAK_RIVAL_VOLUME_DB)


func _on_scooter_drift_boosted(rider: RiderState) -> void:
	if state != State.PLAYING or sfx == null:
		return
	if rider.is_player:
		sfx.play("drift_boost", 1.0, FeelConfig.DRIFT_BOOST_VOLUME_DB)
	else:
		sfx.play("drift_boost", 0.86, FeelConfig.DRIFT_BOOST_VOLUME_DB - 5.0)


func _on_scooter_boosted(rider: RiderState) -> void:
	if state != State.PLAYING:
		return
	if rider != null:
		rider.stats["boosts"] = int(rider.stats.get("boosts", 0)) + 1
	if sfx != null:
		if rider != null and rider.is_player:
			sfx.play("boost", 1.0, FeelConfig.BOOST_SOUND_VOLUME_DB)
		else:
			sfx.play("boost", 0.86, FeelConfig.BOOST_SOUND_VOLUME_DB - 6.0)
	if rider != null and rider.is_player and _boost_toast_cooldown <= 0.0:
		_toast(meme_text("boost"))
		_boost_toast_cooldown = 7.0
	_emit_hud()


# ---------------------------------------------------------------------------
# Gas canisters / boost meter pickups
# ---------------------------------------------------------------------------

func _update_canisters(dt: float) -> void:
	if canisters != null:
		canisters.step(dt)
	_try_pickup_canister(player_state)
	_try_pickup_canister(rival_state)


func _try_pickup_canister(rider: RiderState) -> void:
	if rider == null or rider.scooter == null or canisters == null:
		return
	var sc := rider.scooter
	if sc.boost_meter >= FeelConfig.BOOST_MAX - 0.01:
		return
	var picked := canisters.collect_at(sc.global_position, sc.boost_meter)
	if picked.is_empty():
		return
	var added := sc.add_boost(FeelConfig.CANISTER_REFILL)
	if added <= 0.0:
		return
	rider.stats["canisters"] = int(rider.stats.get("canisters", 0)) + 1
	var pos: Vector3 = picked["pos"]
	_spawn_impact(Vector3(pos.x, pos.y + 0.9, pos.z), FeelConfig.CANISTER_RING_COLOR)
	if rider.is_player:
		if sfx != null:
			sfx.play("canister", 1.0, FeelConfig.CANISTER_SOUND_VOLUME_DB)
		if ui != null:
			ui.spawn_float_text(
				ui_text("hud.floatBoost", {"n": int(round(added))}),
				"player",
				"red"
			)
		_toast(meme_text("canister"))
	else:
		if sfx != null:
			sfx.play("canister", 0.9, FeelConfig.CANISTER_SOUND_VOLUME_DB - 7.0)
	_emit_hud()


func _on_scooter_crashed(intensity: float, rider: RiderState) -> void:
	if state != State.PLAYING:
		return
	if rider.scooter.steamer_count > 0 and crash_steamers_lost > 0:
		_trigger_tip_warning(rider)
	var lost := 0
	for _i in range(crash_steamers_lost):
		if rider.scooter.steamer_count > 0:
			rider.scooter.steamer_count -= 1
			rider.stats["steamers_lost"] = int(rider.stats["steamers_lost"]) + 1
			lost += 1
	var back := -_forward_2d(rider.scooter)
	if _feel_fx != null:
		_feel_fx.spawn_hit(
			rider.scooter.global_position,
			Vector3(back.x, 0.0, back.y),
			lost,
			rider.scooter.velocity
		)
	if lost > 0:
		rider.scooter.jolt_visual(FeelConfig.HIT_WOBBLE_BIG)
		sfx.play("crash")
		camera.add_shake(0.18 + 0.22 * clampf(intensity, 0.0, 1.0))
		if ui != null:
			var anchor := "player" if rider.is_player else "rival"
			var color := "red" if rider.is_player else "blue"
			ui.spawn_float_text(ui_text("hud.floatLost", {"n": lost}), anchor, color)
	else:
		sfx.play("crash", 0.85, -6.0)
		camera.add_shake(0.08)
	if rider.is_player and _toast_cooldown <= 0.0:
		if lost > 0:
			_toast(meme_text("fall", {"time": int(ceil(time_left))}))
		else:
			_toast(meme_text("crash"))
		_toast_cooldown = 1.2
	_emit_hud()


# ---------------------------------------------------------------------------
# Restock & delivery loop
# ---------------------------------------------------------------------------

func _update_restock(rider: RiderState, dt: float) -> void:
	var sc := rider.scooter
	var dx := sc.global_position.x - MapData.RESTOCK_POS.x
	var dz := sc.global_position.z - MapData.RESTOCK_POS.z
	var d := sqrt(dx * dx + dz * dz)
	var in_shop := d >= restock_inner_radius and d <= restock_outer_radius
	var slow := absf(sc.speed) <= restock_max_speed
	var can_stock := in_shop and slow and sc.steamer_count < max_steamers

	if in_shop and slow and sc.steamer_count >= max_steamers:
		rider.restock_progress = 0.0

	if can_stock:
		rider.restock_progress += dt
		if not rider.was_in_shop:
			sfx.play("restock")
		while rider.restock_progress >= restock_interval and sc.steamer_count < max_steamers:
			rider.restock_progress -= restock_interval
			sc.steamer_count += 1
			if rider.is_player and sc.steamer_count >= max_steamers:
				_toast(meme_text("restock"))
		if sc.steamer_count >= max_steamers:
			rider.restock_progress = 0.0
	else:
		rider.restock_progress = maxf(0.0, rider.restock_progress - dt * 2.0)
	rider.was_in_shop = in_shop and slow


func _update_delivery(rider: RiderState, dt: float) -> void:
	if state != State.PLAYING:
		return
	var target := current_delivery()
	var tpos: Vector3 = target["pos"]
	var sc := rider.scooter
	var dx := sc.global_position.x - tpos.x
	var dz := sc.global_position.z - tpos.z
	var d := sqrt(dx * dx + dz * dz)
	if d <= delivery_radius and sc.steamer_count > 0:
		rider.delivery_progress += dt
		if rider.delivery_progress >= delivery_interval:
			rider.delivery_progress -= delivery_interval
			sc.steamer_count -= 1
			rider.stats["deliveries"] = int(rider.stats["deliveries"]) + 1
			var gained := delivery_points_per_steamer
			var comeback := false
			if rider.is_player and _comeback_ready_player:
				_comeback_ready_player = false
				comeback = true
			elif not rider.is_player and _comeback_ready_rival:
				_comeback_ready_rival = false
				comeback = true
			if comeback:
				gained += FeelConfig.COMEBACK_BONUS_POINTS
			if _vip_active:
				gained += FeelConfig.VIP_BONUS_POINTS
			rider.stats["score"] = int(rider.stats["score"]) + gained
			_update_comeback_ready()
			sfx.play("delivery")
			if rider.is_player:
				_toast(meme_text("deliver", {"points": gained}))
				camera.add_shake(0.12)
				_tutorial_note_event("deliver")
				if ui != null:
					ui.spawn_float_text(ui_text("hud.floatDelivery", {"points": gained}), "player", "red")
			elif ui != null:
				ui.spawn_float_text(ui_text("hud.floatDelivery", {"points": gained}), "rival", "blue")
			# Shared drop point: one handover and the drop moves on.
			_rotate_delivery()
	else:
		rider.delivery_progress = 0.0


func _rotate_delivery() -> void:
	var n := MapData.DELIVERY_POINTS.size()
	if n > 1:
		var next := delivery_index
		while next == delivery_index:
			next = _rng.randi_range(0, n - 1)
		delivery_index = next
	delivery_timer = delivery_rotate_seconds
	player_state.delivery_progress = 0.0
	rival_state.delivery_progress = 0.0
	_update_beacon()
	_emit_hud()


func current_delivery() -> Dictionary:
	var points: Array = MapData.DELIVERY_POINTS
	return points[clampi(delivery_index, 0, points.size() - 1)]


func _update_beacon() -> void:
	var dp := current_delivery()
	var p: Vector3 = dp["pos"]
	_beacon_color = FeelConfig.VIP_COLOR if _vip_active else dp["color"]
	if _beacon != null:
		_beacon.position = Vector3(p.x, 0.0, p.z)
	if _beacon_beam_mat != null:
		_beacon_beam_mat.albedo_color = Color(_beacon_color.r, _beacon_color.g, _beacon_color.b, 0.16)
	if _beacon_ring_mat != null:
		_beacon_ring_mat.albedo_color = Color(_beacon_color.r, _beacon_color.g, _beacon_color.b, 0.85)
	if _beacon_gem_mat != null:
		_beacon_gem_mat.albedo_color = Color(_beacon_color.r, _beacon_color.g, _beacon_color.b, 0.95)
	var base_scale := FeelConfig.VIP_BEACON_SCALE if _vip_active else 1.0
	if _beacon_ring != null:
		_beacon_ring.scale = Vector3(base_scale, 1.0, base_scale)
	if _beacon_beam != null:
		_beacon_beam.scale = Vector3(base_scale, 1.0, base_scale)
	if _beacon_gem != null:
		_beacon_gem.scale = Vector3.ONE * base_scale


func _update_vip_state() -> void:
	if _vip_active or time_left <= 0.0 or time_left > FeelConfig.VIP_WINDOW_SECONDS:
		return
	_vip_active = true
	_update_beacon()
	if not _vip_announced:
		_vip_announced = true
		if sfx != null:
			sfx.play("vip")
		if ui != null:
			ui.show_banner(ui_text("banner.vipOrder", {"points": FeelConfig.VIP_BONUS_POINTS}))
	_emit_hud()


func _update_comeback_ready() -> void:
	var p_score := int(player_state.stats["score"])
	var r_score := int(rival_state.stats["score"])
	var p_trailing := p_score < r_score
	var r_trailing := r_score < p_score
	if p_trailing and not _comeback_prev_trailing_player:
		_comeback_ready_player = true
	if r_trailing and not _comeback_prev_trailing_rival:
		_comeback_ready_rival = true
	if not p_trailing:
		_comeback_ready_player = false
	if not r_trailing:
		_comeback_ready_rival = false
	_comeback_prev_trailing_player = p_trailing
	_comeback_prev_trailing_rival = r_trailing


# ---------------------------------------------------------------------------
# Finish / result
# ---------------------------------------------------------------------------

func _finish() -> void:
	if _finished:
		return
	_finished = true
	state = State.RESULT
	_player_actions.clear()
	ai.clear_actions()
	hit_stop_timer = 0.0
	slow_mo_timer = 0.0
	time_left = 0.0
	_tutorial_active = false
	player.set_racing(false)
	rival.set_racing(false)
	if ui != null:
		ui.clear_touch_boost()
	_cleanup_projectiles()
	if _beacon != null:
		_beacon.visible = false
	sfx.set_engine_active(false)
	sfx.play("result")
	camera.add_shake(0.2)

	var p_score := int(player_state.stats["score"])
	var r_score := int(rival_state.stats["score"])
	var outcome := "win" if p_score > r_score else ("lose" if p_score < r_score else "draw")
	var result := {
		"outcome": outcome,
		"player_score": p_score,
		"rival_score": r_score,
		"time_left": time_left,
		"player": player_state.stats.duplicate(),
		"rival": rival_state.stats.duplicate(),
		"player_steamers": player.steamer_count,
		"rival_steamers": rival.steamer_count,
		"difficulty": difficulty,
	}
	_last_result = result
	ui.show_result(result)
	_emit_hud()
	match_finished.emit(result)


# ---------------------------------------------------------------------------
# Per-frame visuals & audio (unaffected by hit-stop)
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_fx_time += delta
	_update_beacon_anim(delta)
	_update_impacts(delta)
	if _feel_fx != null:
		_feel_fx.update_fx(delta)
	if state == State.PLAYING and player != null:
		if _feel_fx != null:
			_update_drift_visual("player", player)
			if rival != null:
				_update_drift_visual("rival", rival)
		if sfx != null:
			var ratio := clampf(absf(player.speed) / maxf(player.current_max_speed(), 0.01), 0.0, 1.0)
			sfx.update_engine(ratio, player.throttle_input)
			sfx.set_drift(player.is_drifting(), player.drift_intensity())
	else:
		if _feel_fx != null:
			_feel_fx.stop_drift_emitters()
		if sfx != null:
			sfx.set_drift(false, 0.0)


func _update_drift_visual(key: String, sc: Scooter) -> void:
	var active := sc.racing and sc.is_drifting() and sc.drift_intensity() > 0.05
	var rear := sc.global_transform * Vector3(0.0, 0.0, 0.56)
	var front := sc.global_transform * Vector3(0.0, 0.0, -0.58)
	rear.y = sc.global_position.y + FeelConfig.SKID_Y_OFFSET
	front.y = sc.global_position.y + FeelConfig.SKID_Y_OFFSET
	_feel_fx.update_drift(key, active, rear, front, sc.drift_intensity())


func _update_beacon_anim(delta: float) -> void:
	if _beacon == null or not _beacon.visible:
		return
	var vip := _vip_active
	var pulse_speed := FeelConfig.VIP_BEACON_PULSE_SPEED if vip else 3.1
	var vip_scale := FeelConfig.VIP_BEACON_SCALE if vip else 1.0
	if _beacon_gem != null:
		_beacon_gem.rotation.y += delta * (3.0 if vip else 2.1)
		_beacon_gem.position.y = 4.4 + sin(_fx_time * pulse_speed) * 0.22
		_beacon_gem.scale = Vector3.ONE * vip_scale * (1.0 + sin(_fx_time * pulse_speed) * 0.07)
	if _beacon_ring != null:
		var s := vip_scale * (1.0 + sin(_fx_time * pulse_speed) * 0.06)
		_beacon_ring.scale = Vector3(s, 1.0, s)
	if _beacon_beam_mat != null:
		var alpha := 0.13 + sin(_fx_time * pulse_speed) * 0.05 + (0.07 if vip else 0.0)
		_beacon_beam_mat.albedo_color = Color(_beacon_color.r, _beacon_color.g, _beacon_color.b, alpha)


func _spawn_impact(pos: Vector3, color: Color) -> void:
	if _impacts.is_empty():
		return
	var fx: ImpactFx = null
	for candidate in _impacts:
		if candidate.life <= 0.0:
			fx = candidate
			break
	if fx == null:
		fx = _impacts[_rng.randi_range(0, _impacts.size() - 1)]
	fx.node.global_position = pos
	fx.node.rotation.y = _rng.randf() * PI
	fx.mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	fx.node.visible = true
	fx.node.scale = Vector3.ONE * 0.4
	fx.life = IMPACT_LIFE


func _update_impacts(delta: float) -> void:
	for fx in _impacts:
		if fx.life <= 0.0:
			continue
		fx.life = maxf(fx.life - delta, 0.0)
		var t := 1.0 - fx.life / IMPACT_LIFE
		fx.node.scale = Vector3.ONE * (0.5 + t * 2.6)
		fx.mat.albedo_color.a = (1.0 - t) * 0.9
		if fx.life <= 0.0:
			fx.node.visible = false


func _clear_impacts() -> void:
	for fx in _impacts:
		fx.life = 0.0
		fx.node.visible = false


func _cleanup_projectiles() -> void:
	for p in _projectiles:
		if is_instance_valid(p):
			p.queue_free()
	_projectiles.clear()


# ---------------------------------------------------------------------------
# HUD state / toasts
# ---------------------------------------------------------------------------

func _tick_hud(delta: float) -> void:
	_hud_timer -= delta
	if _hud_timer > 0.0:
		return
	_hud_timer = HUD_INTERVAL
	_emit_hud()


func _emit_hud() -> void:
	_last_hud_state = build_hud_state()
	hud_updated.emit(_last_hud_state)
	if ui != null:
		ui.update_hud(_last_hud_state)


func build_hud_state() -> Dictionary:
	var dp := current_delivery()
	var dp_pos: Vector3 = dp["pos"]
	var ppos := Vector2(player.global_position.x, player.global_position.z)
	var rpos := Vector2(rival.global_position.x, rival.global_position.z)
	var shop := Vector2(MapData.RESTOCK_POS.x, MapData.RESTOCK_POS.z)
	var pd := ppos.distance_to(shop)
	var in_shop := pd >= restock_inner_radius and pd <= restock_outer_radius
	var dd := ppos.distance_to(Vector2(dp_pos.x, dp_pos.z))
	var in_delivery := dd <= delivery_radius
	var tutorial_prompt := ""
	if _tutorial_active and _tutorial_step >= 0 and _tutorial_step < FeelConfig.TUTORIAL_STEP_KEYS.size():
		tutorial_prompt = ui_text(str(FeelConfig.TUTORIAL_STEP_KEYS[_tutorial_step]))
	var prompt := tutorial_prompt if _tutorial_active else _prompt_text(dp, in_shop, in_delivery, dd)
	var tutorial_skip := ""
	if _tutorial_active:
		tutorial_skip = ui_text(
			"tutorial.skip",
			{"key": OS.get_keycode_string(FeelConfig.TUTORIAL_SKIP_KEY)}
		)
	return {
		"time_left": int(ceil(maxf(time_left, 0.0))),
		"time_left_exact": maxf(time_left, 0.0),
		"match_seconds": match_seconds,
		"elapsed": elapsed,
		"player_score": int(player_state.stats["score"]),
		"rival_score": int(rival_state.stats["score"]),
		"player_steamers": player.steamer_count,
		"rival_steamers": rival.steamer_count,
		"max_steamers": max_steamers,
		"delivery_id": str(dp["id"]),
		"delivery_name": str(dp["name"]),
		"delivery_short": str(dp["short"]),
		"delivery_color": dp["color"],
		"delivery_pos": Vector2(dp_pos.x, dp_pos.z),
		"player_pos": ppos,
		"player_yaw": player.rotation.y,
		"rival_pos": rpos,
		"rival_yaw": rival.rotation.y,
		"boost_meter": player.boost_meter,
		"boost_max": FeelConfig.BOOST_MAX,
		"boost_active": player.is_boosting(),
		"rival_boost_meter": rival.boost_meter,
		"rival_boost_active": rival.is_boosting(),
		"map_half_x": MapData.DRIVE_HALF_X,
		"map_half_z": MapData.DRIVE_HALF_Z,
		"canisters": canisters.hud_snapshots() if canisters != null else [],
		"prompt": prompt,
		"tutorial_active": _tutorial_active,
		"tutorial_step": str(FeelConfig.TUTORIAL_STEP_IDS[_tutorial_step]) if _tutorial_active and _tutorial_step < FeelConfig.TUTORIAL_STEP_IDS.size() else "",
		"tutorial_skip": tutorial_skip,
		"tip_warning": player.tip_warning_ratio() if player != null else 0.0,
		"vip_active": _vip_active,
		"vip_bonus": FeelConfig.VIP_BONUS_POINTS,
		"comeback_player": _comeback_ready_player,
		"comeback_rival": _comeback_ready_rival,
		"comeback_text": ui_text("hud.comeback", {"points": FeelConfig.COMEBACK_BONUS_POINTS}),
		"restock_progress": clampf(player_state.restock_progress / maxf(restock_interval, 0.01), 0.0, 1.0),
		"delivery_progress": clampf(player_state.delivery_progress / maxf(delivery_interval, 0.01), 0.0, 1.0),
		"cooldown_kick": clampf(float(player_state.cooldowns["kick"]) / maxf(kick_cooldown, 0.01), 0.0, 1.0),
		"cooldown_throw": clampf(float(player_state.cooldowns["throw"]) / maxf(throw_cooldown, 0.01), 0.0, 1.0),
		"cooldown_horn": clampf(float(player_state.cooldowns["horn"]) / maxf(horn_cooldown, 0.01), 0.0, 1.0),
		"in_shop": in_shop,
		"in_delivery": in_delivery,
		"ai_state": ai.state if ai != null else "",
		"difficulty": difficulty,
	}


func _prompt_text(dp: Dictionary, in_shop: bool, in_delivery: bool, _dist_to_delivery: float) -> String:
	var label := str(dp["name"])
	var handover := ui_text("prompt.handover")
	var deliver := ui_text("prompt.deliver", {"label": label})
	if player.steamer_count >= max_steamers:
		if in_delivery:
			return handover
		return deliver
	if in_shop:
		if absf(player.speed) <= restock_max_speed:
			return ui_text("prompt.restocking")
		return ui_text("prompt.slowDown")
	if player.steamer_count == 0:
		return ui_text("prompt.empty")
	if in_delivery:
		return handover
	return ui_text("prompt.deliverRestock", {"label": label})


func _toast(text: String) -> void:
	if text == "":
		return
	_last_toast = text
	toast_shown.emit(text)
	if ui != null:
		ui.show_toast(text)


# ---------------------------------------------------------------------------
# First-delivery tutorial & preferences
# ---------------------------------------------------------------------------

func _load_tutorial_seen() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(FeelConfig.TUTORIAL_PREFS_PATH) != OK:
		return false
	return bool(cfg.get_value(FeelConfig.TUTORIAL_PREFS_SECTION, FeelConfig.TUTORIAL_PREFS_KEY, false))


func _write_tutorial_seen() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FeelConfig.TUTORIAL_PREFS_PATH)
	cfg.set_value(FeelConfig.TUTORIAL_PREFS_SECTION, FeelConfig.TUTORIAL_PREFS_KEY, true)
	cfg.save(FeelConfig.TUTORIAL_PREFS_PATH)


func _begin_tutorial(force: bool) -> void:
	_tutorial_active = force or not _tutorial_seen
	_tutorial_step = 0
	_tutorial_step_time = 0.0
	_tutorial_total_time = 0.0
	_tutorial_drive_hold = 0.0
	_tutorial_apron_hold = 0.0
	_tutorial_event = false


func _end_tutorial(_skipped: bool = false) -> void:
	if not _tutorial_active:
		return
	_tutorial_active = false
	if not _tutorial_seen:
		_tutorial_seen = true
		_write_tutorial_seen()
	_emit_hud()


func _tick_tutorial(delta: float) -> void:
	if not _tutorial_active:
		return
	_tutorial_step_time += delta
	_tutorial_total_time += delta
	if _tutorial_total_time >= FeelConfig.TUTORIAL_TOTAL_SECONDS:
		_end_tutorial(false)
		return
	var step_id: String = FeelConfig.TUTORIAL_STEP_IDS[clampi(_tutorial_step, 0, FeelConfig.TUTORIAL_STEP_IDS.size() - 1)]
	var completed := false
	match step_id:
		"drive":
			if absf(player.speed) >= FeelConfig.TUTORIAL_DRIVE_SPEED:
				_tutorial_drive_hold += delta
			else:
				_tutorial_drive_hold = 0.0
			completed = _tutorial_drive_hold >= FeelConfig.TUTORIAL_DRIVE_HOLD
		"restock":
			var dx := player.global_position.x - MapData.RESTOCK_POS.x
			var dz := player.global_position.z - MapData.RESTOCK_POS.z
			var in_apron := sqrt(dx * dx + dz * dz) <= restock_outer_radius
			var slow := absf(player.speed) <= restock_max_speed
			if in_apron and slow:
				_tutorial_apron_hold += delta
			else:
				_tutorial_apron_hold = 0.0
			completed = _tutorial_apron_hold >= FeelConfig.TUTORIAL_APRON_HOLD
		"deliver", "kick", "throw":
			completed = _tutorial_event
	if _tutorial_step_time >= FeelConfig.TUTORIAL_STEP_SECONDS or (
		completed and _tutorial_step_time >= FeelConfig.TUTORIAL_MIN_STEP_SECONDS
	):
		_advance_tutorial()


func _advance_tutorial() -> void:
	_tutorial_step += 1
	_tutorial_step_time = 0.0
	_tutorial_drive_hold = 0.0
	_tutorial_apron_hold = 0.0
	_tutorial_event = false
	if _tutorial_step >= FeelConfig.TUTORIAL_STEP_IDS.size() or _tutorial_total_time >= FeelConfig.TUTORIAL_TOTAL_SECONDS:
		_end_tutorial(false)


func _tutorial_note_event(step_id: String) -> void:
	if not _tutorial_active:
		return
	var idx := clampi(_tutorial_step, 0, FeelConfig.TUTORIAL_STEP_IDS.size() - 1)
	if str(FeelConfig.TUTORIAL_STEP_IDS[idx]) == step_id:
		_tutorial_event = true


# ---------------------------------------------------------------------------
# Small helpers & test hooks
# ---------------------------------------------------------------------------

func _forward_2d(sc: Scooter) -> Vector2:
	var yaw := sc.rotation.y
	return Vector2(-sin(yaw), -cos(yaw))


func _left_2d(sc: Scooter) -> Vector2:
	var yaw := sc.rotation.y
	return Vector2(-cos(yaw), sin(yaw))


func _rider_by_id(id: int) -> RiderState:
	if id == PLAYER_ID:
		return player_state
	if id == RIVAL_ID:
		return rival_state
	return null


func get_rider(is_player: bool) -> RiderState:
	return player_state if is_player else rival_state


func get_active_projectile_count() -> int:
	return _projectiles.size()


func get_last_result() -> Dictionary:
	return _last_result


func get_last_toast() -> String:
	return _last_toast


## Test hook: jump the clock forward without waiting two real minutes.
func debug_advance_clock(seconds: float) -> void:
	if state != State.PLAYING:
		return
	time_left = maxf(0.0, time_left - seconds)
	if time_left <= 0.0:
		_finish()


func debug_set_time(seconds: float) -> void:
	time_left = clampf(seconds, 0.0, match_seconds)


func debug_place_rider(is_player: bool, pos: Vector2, yaw_rad: float) -> void:
	var rs := get_rider(is_player)
	if rs != null:
		rs.scooter.teleport_to(pos, yaw_rad)


func debug_press_player_action(action: String) -> void:
	_player_actions.append(action)


func debug_set_ai_paused(is_paused: bool) -> void:
	_debug_ai_paused = is_paused


func debug_force_delivery(index: int) -> void:
	var n := MapData.DELIVERY_POINTS.size()
	delivery_index = clampi(index, 0, n - 1)
	delivery_timer = delivery_rotate_seconds
	player_state.delivery_progress = 0.0
	rival_state.delivery_progress = 0.0
	_update_beacon()
	_emit_hud()


func debug_seed_rng(seed_value: int) -> void:
	_rng.seed = seed_value


func debug_skip_tutorial() -> void:
	_end_tutorial(true)


func debug_clear_tutorial_prefs() -> void:
	var abs_path := ProjectSettings.globalize_path(FeelConfig.TUTORIAL_PREFS_PATH)
	if FileAccess.file_exists(FeelConfig.TUTORIAL_PREFS_PATH):
		DirAccess.remove_absolute(abs_path)
	_tutorial_seen = false


func debug_set_tutorial_seen(seen: bool, save: bool = false) -> void:
	_tutorial_seen = seen
	if save:
		_write_tutorial_seen()


func is_tutorial_active() -> bool:
	return _tutorial_active


func is_tutorial_seen() -> bool:
	return _tutorial_seen


func get_tutorial_step_id() -> String:
	if not _tutorial_active:
		return ""
	return str(FeelConfig.TUTORIAL_STEP_IDS[clampi(_tutorial_step, 0, FeelConfig.TUTORIAL_STEP_IDS.size() - 1)])


func is_vip_active() -> bool:
	return _vip_active


func is_comeback_ready(is_player: bool) -> bool:
	return _comeback_ready_player if is_player else _comeback_ready_rival
