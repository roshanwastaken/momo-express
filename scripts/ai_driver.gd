class_name AiDriver
extends Node
## Waypoint-graph driver for the AI rival (ported from the web prototype's ai.ts).
## It drives the same Scooter as the player: it only sets throttle / steer /
## handbrake and queues the same kick / throw / horn actions the player can use.
##
## Difficulty presets fill the exported tunables below; after a preset is applied
## (or if you just edit the values in the Inspector) every number stays live.

const PRESETS := {
	"easy": {
		"speed_scale": 0.78,
		"steer_gain": 1.25,
		"throttle": 0.78,
		"restock_at": 1,
		"kick_every": 3.2,
		"throw_every": 4.8,
		"aggression": 0.3,
		"stuck_time": 2.4,
		"look_ahead": 2.4,
		"boost_start_meter": 80.0,
		"canister_detour_radius": 7.0,
		"canister_seek_meter": 45.0,
	},
	"normal": {
		"speed_scale": 0.92,
		"steer_gain": 1.65,
		"throttle": 0.92,
		"restock_at": 1,
		"kick_every": 2.1,
		"throw_every": 3.4,
		"aggression": 0.6,
		"stuck_time": 1.6,
		"look_ahead": 3.0,
		"boost_start_meter": 45.0,
		"canister_detour_radius": 12.0,
		"canister_seek_meter": 65.0,
	},
	"hard": {
		"speed_scale": 1.0,
		"steer_gain": 2.05,
		"throttle": 1.0,
		"restock_at": 2,
		"kick_every": 1.3,
		"throw_every": 2.2,
		"aggression": 0.95,
		"stuck_time": 1.15,
		"look_ahead": 3.6,
		"boost_start_meter": 20.0,
		"canister_detour_radius": 18.0,
		"canister_seek_meter": 75.0,
	},
}

@export_group("Difficulty")
## Active preset name (shown in the menu). Changing it via set_difficulty() loads
## that preset into the tunables below.
@export_enum("easy", "normal", "hard") var difficulty: String = "normal"

@export_group("Preset Tunables")
## Top-speed multiplier applied to the rival scooter.
@export_range(0.3, 1.5, 0.01) var speed_scale: float = 0.92
## How hard the rival steers toward the next waypoint.
@export_range(0.2, 4.0, 0.05) var steer_gain: float = 1.65
## Max throttle fraction the rival dares to use.
@export_range(0.3, 1.0, 0.01) var throttle: float = 0.92
## Head to Momo Mahal to restock once this many (or fewer) steamers remain.
@export_range(0, 5, 1) var restock_at: int = 1
## Average seconds between kick attempts.
@export_range(0.2, 10.0, 0.05) var kick_every: float = 2.1
## Average seconds between throw attempts.
@export_range(0.2, 10.0, 0.05) var throw_every: float = 3.4
## 0..1: higher = attacks more readily and throws the last steamer.
@export_range(0.0, 1.0, 0.01) var aggression: float = 0.6
## Seconds without speed before the rival tries to reverse out.
@export_range(0.3, 6.0, 0.05) var stuck_time: float = 1.6
## Waypoint reach radius for the route follower (metres).
@export_range(1.0, 8.0, 0.1) var look_ahead: float = 3.0

@export_group("Route & Speed Plan")
## Cruise speed = top speed * speed_scale * this factor.
@export_range(0.3, 1.0, 0.01) var cruise_factor: float = 0.72
## Never plan to roll slower than this while following the route.
@export var min_cruise_speed: float = 2.4
## Heading error (radians) that starts easing the speed down.
@export var error_slow_start: float = 0.16
## Fraction of cruise speed removed at a 1.5 rad heading error.
@export_range(0.1, 1.0, 0.01) var error_slow_factor: float = 0.86
## Upcoming bends sharper than this (radians) are taken slowly.
@export var corner_start_angle: float = 0.45
## Speed at the sharpest corner before corner_brake is applied.
@export var corner_speed: float = 4.0
## How much further the corner speed drops at a full 1.25 rad extra turn.
@export var corner_brake: float = 1.25
## Braking distance before a bend: base + |speed| * multiplier.
@export var corner_lookahead_base: float = 2.8
@export var corner_lookahead_speed: float = 1.0
## Slow-approach easing: start at this distance, ease over 2.8 m to 1.8 m/s.
@export var slow_approach_distance: float = 3.4
@export var slow_approach_min: float = 1.8
@export var slow_approach_gain: float = 4.5
## Parked-hold radius from the final restock apron point / delivery point.
@export var restock_hold_radius: float = 1.0
@export var delivery_hold_radius: float = 0.55
## Seconds between route replans for the same goal.
@export var replan_interval: float = 0.55
## Seconds spent reversing out when stuck.
@export var recover_time: float = 1.15

@export_group("Restock Apron")
## If knocked further than this from the shop, re-aim the apron point...
@export var restock_reaim_distance: float = 8.0
## ...when the new bearing differs by more than this many radians.
@export var restock_reaim_angle: float = 0.6

@export_group("Combat")
## Only kick when the victim is at most kick_range * this far away.
@export_range(0.5, 1.0, 0.01) var kick_reach_factor: float = 0.94
## Throwing is considered only inside this distance band (metres).
@export var throw_min_distance: float = 2.8
@export var throw_max_distance: float = 16.0
## Forward-dot threshold before throwing.
@export_range(0.0, 1.0, 0.01) var throw_facing_dot: float = 0.82
## Harass-steering window: nudge toward a rival closer than kick_range * this.
@export_range(1.0, 2.0, 0.01) var harass_range_factor: float = 1.15
## Initial combat timers after a reset (seconds).
@export var kick_start_delay: float = 1.5
@export var throw_start_delay: float = 2.5
@export var horn_start_delay: float = 4.0

@export_group("Nitro & Canisters")
## Meter level at which the AI starts spending its nitro boost.
@export_range(0.0, 100.0, 1.0) var boost_start_meter: float = 45.0
## While boosting, keep going until the meter drops below this.
@export_range(0.0, 100.0, 1.0) var boost_stop_meter: float = 4.0
## Minimum forward speed (m/s) before the AI dares to boost.
@export var boost_min_speed: float = 3.2
## Largest heading error (radians) allowed while boosting.
@export var boost_max_heading_error: float = 0.35
## Detour radius for an active canister while low on boost (0 = never detour).
@export var canister_detour_radius: float = 12.0
## Only look for a canister detour while the boost meter is at or below this.
@export_range(0.0, 100.0, 1.0) var canister_seek_meter: float = 65.0
## Only detour when the canister adds at most this many metres to the trip to
## the delivery point (keeps detours "on the way" instead of zig-zagging).
@export var canister_detour_extra: float = 9.0
## Seconds to keep trying for one canister before ignoring it for a while.
@export var canister_detour_timeout: float = 3.5
## Seconds a timed-out canister is ignored before the AI tries again.
@export var canister_ignore_seconds: float = 8.0

var state: String = "deliver"
var pending_actions: Array[String] = []

var _self: Scooter
var _opponent: Scooter
var _graph: WaypointGraph

var _path: Array = []
var _path_index: int = 0
var _goal_key: String = ""
var _goal := Vector2.ZERO
var _has_goal: bool = false
var _replan_timer: float = 0.0
var _restock_angle: float = 0.0

var _stuck_timer: float = 0.0
var _recover_timer: float = 0.0
var _recover_steer: float = 1.0
var _recover_count: int = 0
var _clean_timer: float = 0.0

var _kick_timer: float = 0.0
var _throw_timer: float = 0.0
var _horn_timer: float = 0.0

var _throttle: float = 0.0
var _steer: float = 0.0
var _brake: bool = false
var _boost: bool = false
var _detour_id: String = ""
var _detour_left: float = 0.0
var _detour_blocked: Dictionary = {}

var _mistake_timer: float = 0.0
var _mistake_left: float = 0.0
var _mistake_steer: float = 0.0
var _mistake_whiff: bool = false
var _teleport_blocked_count: int = 0


func configure(self_scooter: Scooter, opponent_scooter: Scooter, graph: WaypointGraph) -> void:
	_self = self_scooter
	_opponent = opponent_scooter
	_graph = graph
	reset()


## Load one of the three difficulty presets into the exported tunables.
func set_difficulty(preset_name: String) -> void:
	if not PRESETS.has(preset_name):
		preset_name = "normal"
	difficulty = preset_name
	var p: Dictionary = PRESETS[preset_name]
	speed_scale = float(p["speed_scale"])
	steer_gain = float(p["steer_gain"])
	throttle = float(p["throttle"])
	restock_at = int(p["restock_at"])
	kick_every = float(p["kick_every"])
	throw_every = float(p["throw_every"])
	aggression = float(p["aggression"])
	stuck_time = float(p["stuck_time"])
	look_ahead = float(p["look_ahead"])
	boost_start_meter = float(p.get("boost_start_meter", boost_start_meter))
	canister_detour_radius = float(p.get("canister_detour_radius", canister_detour_radius))
	canister_seek_meter = float(p.get("canister_seek_meter", canister_seek_meter))


func reset() -> void:
	_throttle = 0.0
	_steer = 0.0
	_brake = false
	_boost = false
	_detour_id = ""
	_detour_left = 0.0
	_detour_blocked.clear()
	pending_actions.clear()
	state = "deliver"
	_path = []
	_path_index = 0
	_goal_key = ""
	_replan_timer = 0.0
	_has_goal = false
	_stuck_timer = 0.0
	_recover_timer = 0.0
	_recover_steer = 1.0
	_recover_count = 0
	_clean_timer = 0.0
	_kick_timer = kick_start_delay
	_throw_timer = throw_start_delay
	_horn_timer = horn_start_delay
	_mistake_timer = _next_mistake_interval()
	_mistake_left = 0.0
	_mistake_steer = 0.0
	_mistake_whiff = false
	_teleport_blocked_count = 0
	_apply_inputs()


func press(action: String) -> void:
	pending_actions.append(action)


func clear_actions() -> void:
	pending_actions.clear()


## Take the queued actions for this tick and clear the buffer.
func take_actions() -> Array[String]:
	var out: Array[String] = pending_actions.duplicate()
	pending_actions.clear()
	return out


## One AI decision tick. `ctx` carries the live match context:
## delivery ({pos, id}), shop_inner, shop_outer, delivery_radius,
## kick_range, kick_forward_reach, kick_ready, throw_ready, horn_ready,
## boost_meter and canisters ([{id, pos: Vector2, risky}]).
func think(dt: float, ctx: Dictionary) -> void:
	if _self == null or _opponent == null or _graph == null:
		return
	var boost_prev := _boost
	_boost = false
	var delivery: Dictionary = ctx["delivery"]
	var delivery_pos: Vector3 = delivery["pos"]
	var dlx := delivery_pos.x
	var dlz := delivery_pos.z
	var shop_inner := float(ctx.get("shop_inner", 0.0))
	var shop_outer := float(ctx.get("shop_outer", MapData.RESTOCK_RADIUS))
	var delivery_radius := float(ctx.get("delivery_radius", MapData.DELIVERY_RADIUS))
	var kick_range := float(ctx.get("kick_range", 2.9))
	var kick_forward_reach := float(ctx.get("kick_forward_reach", 2.4))
	var kick_ready := bool(ctx.get("kick_ready", true))
	var throw_ready := bool(ctx.get("throw_ready", true))
	var horn_ready := bool(ctx.get("horn_ready", true))
	var boost_meter := float(ctx.get("boost_meter", 0.0))
	var canisters: Array = ctx.get("canisters", [])

	_kick_timer = maxf(0.0, _kick_timer - dt)
	_throw_timer = maxf(0.0, _throw_timer - dt)
	_horn_timer = maxf(0.0, _horn_timer - dt)

	for blocked_id in _detour_blocked.keys():
		var blocked_left := float(_detour_blocked[blocked_id]) - dt
		if blocked_left <= 0.0:
			_detour_blocked.erase(blocked_id)
		else:
			_detour_blocked[blocked_id] = blocked_left
	if _detour_id != "":
		_detour_left -= dt
		if _detour_left <= 0.0:
			_detour_blocked[_detour_id] = canister_ignore_seconds
			_detour_id = ""
			_goal_key = ""
			_replan_timer = 0.0

	# Fair-play mistakes: short, occasional steering wobble / lift-off and
	# the odd whiffed kick. Paused while reversing out of a stuck spot.
	if _mistake_left > 0.0:
		_mistake_left = maxf(_mistake_left - dt, 0.0)
		if _mistake_left <= 0.0:
			_mistake_whiff = false
	elif state != "recover":
		_mistake_timer = maxf(_mistake_timer - dt, 0.0)
		if _mistake_timer <= 0.0:
			_begin_mistake()

	var pos := _self_pos()
	var yaw := _self.rotation.y
	var shop := Vector2(MapData.RESTOCK_POS.x, MapData.RESTOCK_POS.z)

	# --- State transitions ---
	var dist_to_delivery := pos.distance_to(Vector2(dlx, dlz))
	var at_delivery := dist_to_delivery <= delivery_radius
	var empty := _self.steamer_count == 0
	var low_cargo := _self.steamer_count <= restock_at
	var needs_restock := empty or (low_cargo and not at_delivery)

	if state == "recover":
		_recover_timer -= dt
		if _recover_timer <= 0.0:
			var still_stuck := absf(_self.ground_speed) < 0.7
			if still_stuck or _recover_count >= 3:
				if _teleport_to_waypoint():
					return
				# The teleport would be visible to the player: keep reversing
				# and swing the bars the other way, retrying with a longer beat.
				_teleport_blocked_count += 1
				var retry_delay := minf(
					FeelConfig.AI_RECOVER_RETRY_TIME + FeelConfig.AI_RECOVER_RETRY_GROWTH * float(_teleport_blocked_count - 1),
					FeelConfig.AI_RECOVER_RETRY_MAX
				)
				_recover_timer = retry_delay
				_recover_steer = -_recover_steer
				_stuck_timer = 0.0
				state = "recover"
				_throttle = -1.0
				_brake = false
				_steer = _recover_steer
				_apply_inputs()
				return
			state = "restock" if needs_restock else "deliver"
			_stuck_timer = 0.0
			_clean_timer = 0.0
			_path = []
			_replan_timer = 0.0
			_goal_key = ""
	elif needs_restock:
		if state != "restock":
			state = "restock"
			_replan_timer = 0.0
			_goal_key = ""
			# Latch the apron point on the bearing we arrive from; re-aiming every
			# frame would orbit the kiosk instead of pulling in to restock.
			var d0 := pos - shop
			_restock_angle = atan2(d0.y, d0.x)
	elif state != "deliver":
		state = "deliver"
		_replan_timer = 0.0

	if state == "recover":
		_throttle = -1.0
		_brake = false
		# Reverse while swinging the bars to break free of a wall or corner.
		_steer = _recover_steer
		_apply_inputs()
		return

	# --- Pick destination ---
	var shop_delta := pos - shop
	var dist_to_shop := shop_delta.length()
	if state == "restock":
		# If a hit sent us far around the kiosk, re-aim the apron point from the
		# new bearing; small corrections keep the latched point.
		if dist_to_shop > restock_reaim_distance:
			var bearing := atan2(shop_delta.y, shop_delta.x)
			if absf(wrapf(bearing - _restock_angle, -PI, PI)) > restock_reaim_angle:
				_restock_angle = bearing
				_goal_key = ""
		var r := (shop_inner + shop_outer) * 0.5
		var px := shop.x + cos(_restock_angle) * r
		var pz := shop.y + sin(_restock_angle) * r
		_detour_id = ""
		_set_goal(px, pz, "shop", dt)
	else:
		var detour: Dictionary = {}
		if dist_to_delivery > delivery_radius + 6.0:
			detour = _pick_canister_detour(
				pos, canisters, boost_meter, Vector2(dlx, dlz), dist_to_delivery
			)
		if not detour.is_empty():
			var detour_id := str(detour["id"])
			if detour_id != _detour_id:
				_detour_id = detour_id
				_detour_left = canister_detour_timeout
			var cpos: Vector2 = detour["pos"]
			_set_goal(cpos.x, cpos.y, "canister:" + detour_id, dt)
		else:
			_detour_id = ""
			_set_goal(dlx, dlz, "delivery:" + str(delivery.get("id", "")), dt)

	# --- Follow route / steer to goal ---
	var target := _next_waypoint_target()
	var tdx := target.x - pos.x
	var tdz := target.y - pos.y
	var dist := Vector2(tdx, tdz).length()

	var desired_steer := 0.0
	var heading_error := 0.0
	if dist > 0.25:
		# Forward is (-sin yaw, -cos yaw); steering right lowers yaw.
		var desired_yaw := atan2(-tdx, -tdz)
		heading_error = wrapf(desired_yaw - yaw, -PI, PI)
		desired_steer = clampf(-heading_error * steer_gain, -1.0, 1.0)

	# Corner-aware speed plan: hard heading errors and bends are taken slowly so
	# the stack stays upright and the scooter never pushes into a wall.
	var abs_error := absf(heading_error)
	var cruise := _self.max_speed * _self.speed_scale * cruise_factor
	var target_speed := maxf(min_cruise_speed, cruise * (1.0 - error_slow_factor * minf(1.0, abs_error / 1.5)))
	var upcoming := _upcoming_turn()
	if float(upcoming["turn"]) > corner_start_angle:
		var reach := corner_lookahead_base + absf(_self.speed) * corner_lookahead_speed
		if float(upcoming["dist"]) < reach:
			var sharp := clampf((float(upcoming["turn"]) - corner_start_angle) / 1.25, 0.0, 1.0)
			var corner_speed_now := corner_speed - sharp * corner_brake
			target_speed = minf(target_speed, corner_speed_now)

	# Fight-steer: when the opponent is close and we're not parked, close in.
	var new_throttle := throttle
	var brake := false
	var opp_delta := _opponent_pos() - pos
	var opp_dist := opp_delta.length()
	var in_restock_apron := dist_to_shop >= shop_inner - 0.08 and dist_to_shop <= shop_outer + 0.12
	var in_restock_hold := state == "restock" and _has_goal and in_restock_apron and dist < restock_hold_radius
	var in_delivery_hold := state == "deliver" and _has_goal and dist < delivery_hold_radius

	if in_restock_hold or in_delivery_hold:
		if _self.speed > 1.2:
			new_throttle = -0.7
		elif _self.speed > 0.35:
			new_throttle = 0.0
		else:
			new_throttle = 0.0
			brake = true
	elif dist < slow_approach_distance:
		# Slow approach: ease off early so the tower doesn't tip in a corner.
		var ratio := clampf((dist - 0.6) / 2.8, 0.0, 1.0)
		target_speed = minf(target_speed, slow_approach_gain * ratio + slow_approach_min)

	if not (in_restock_hold or in_delivery_hold):
		var cap := throttle
		var speed_err := target_speed - _self.speed
		if _self.speed < -0.35:
			# Never keep reversing after a recovery finishes.
			new_throttle = cap
		elif speed_err < -0.55:
			new_throttle = -0.9
		elif speed_err > 0.55:
			new_throttle = minf(cap, 0.45 + speed_err * 0.22)
		else:
			new_throttle = minf(cap, 0.14)

	# Fair-play mistake: wobble the steering and lift off the throttle a bit.
	if _mistake_left > 0.0 and not in_restock_hold and not in_delivery_hold:
		desired_steer = clampf(desired_steer + _mistake_steer, -1.0, 1.0)
		if new_throttle > 0.0:
			new_throttle *= 1.0 - FeelConfig.AI_MISTAKE_THROTTLE_CUT

	# Combat decisions: opportunistic, timer-gated by difficulty.
	if opp_dist > 0.01 and not in_restock_hold and not in_delivery_hold:
		var fwd := _forward()
		var left := _left()
		var ux := opp_delta.x / opp_dist
		var uz := opp_delta.y / opp_dist
		var f_dot := fwd.x * ux + fwd.y * uz
		var l_dot := left.x * ux + left.y * uz

		# Occasional deliberate whiff: swing the boot out on the empty side.
		if (
			_mistake_left > 0.0
			and _mistake_whiff
			and _kick_timer <= 0.0
			and kick_ready
			and opp_dist <= kick_range * kick_reach_factor
			and f_dot * opp_dist <= kick_forward_reach
		):
			press("kick_right" if l_dot >= 0.0 else "kick_left")
			_kick_timer = kick_every * (0.75 + randf() * 0.5)
			_mistake_whiff = false

		# Kick on either side when close enough and facing the victim.
		if (
			_kick_timer <= 0.0
			and kick_ready
			and opp_dist <= kick_range * kick_reach_factor
			and f_dot * opp_dist <= kick_forward_reach
			and (f_dot > -0.1 or opp_dist < 1.7)
			and randf() < 0.35 + aggression * 0.65
		):
			press("kick_left" if l_dot >= 0.0 else "kick_right")
			_kick_timer = kick_every * (0.75 + randf() * 0.5)

		# Throw a momo at mid-range when the opponent is in front. Throwing the
		# last steamer is allowed by the rules (and by this AI on hard).
		var can_throw := _self.steamer_count > 0 and (
			_self.steamer_count > 1 or aggression > 0.7 or opp_dist < 5.0
		)
		if (
			can_throw
			and _throw_timer <= 0.0
			and throw_ready
			and opp_dist > throw_min_distance
			and opp_dist < throw_max_distance
			and f_dot > throw_facing_dot
			and randf() < 0.3 + aggression * 0.6
		):
			press("throw_momo")
			_throw_timer = throw_every * (0.8 + randf() * 0.4)

		# Harass steering: nudge toward the opponent for a side-kick chance,
		# but only on gentle route sections so the AI never steers into a wall.
		if (
			opp_dist < kick_range * harass_range_factor
			and kick_ready
			and _kick_timer < 0.45
			and absf(heading_error) < 0.7
		):
			var opp_yaw := atan2(-opp_delta.x, -opp_delta.y)
			var opp_error := wrapf(opp_yaw - yaw, -PI, PI)
			if absf(opp_error) < 1.1:
				desired_steer = clampf(-opp_error * steer_gain, -1.0, 1.0)

	# Nitro boost: spend the meter on straights when the route is clear, but
	# never charge into a bend (the extra speed would spill the steamer stack).
	var upcoming_turn := float(upcoming.get("turn", 0.0))
	var upcoming_dist := float(upcoming.get("dist", INF))
	var near_turn := (
		upcoming_turn > corner_start_angle
		and upcoming_dist < corner_lookahead_base + absf(_self.speed) * corner_lookahead_speed + 4.0
	)
	var boost_wanted := (
		boost_meter > 0.0
		and _self.speed >= boost_min_speed
		and absf(heading_error) <= boost_max_heading_error
		and _mistake_left <= 0.0
		and not in_restock_hold
		and not in_delivery_hold
		and not brake
		and not near_turn
		and new_throttle > 0.25
		and dist > 6.0
	)
	if boost_prev:
		_boost = boost_wanted and boost_meter > boost_stop_meter
	else:
		_boost = boost_wanted and boost_meter >= boost_start_meter

	# Occasional horn, more often when recovering.
	if _horn_timer <= 0.0 and horn_ready:
		press("horn")
		_horn_timer = 9.0 + randf() * 9.0

	_steer = desired_steer
	_throttle = new_throttle
	_brake = brake
	_apply_inputs()

	# --- Stuck detection ---
	var holding := in_restock_hold or in_delivery_hold
	var trying_to_move := _throttle > 0.25 and not _brake and not holding
	var measured_speed := absf(_self.ground_speed)
	if trying_to_move and measured_speed < 0.55:
		_stuck_timer += dt
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - dt * 1.5)
	if trying_to_move and measured_speed > 1.5:
		_clean_timer += dt
		if _clean_timer > 3.0 and _recover_count > 0:
			_recover_count = 0
			_clean_timer = 0.0
	if _stuck_timer > stuck_time:
		_recover_count += 1
		_stuck_timer = 0.0
		_recover_timer = recover_time
		_recover_steer = -1.0 if randf() < 0.5 else 1.0
		state = "recover"
		press("horn")


# ---------------------------------------------------------------------------
# Fair-play mistakes & guarded teleport
# ---------------------------------------------------------------------------

func _next_mistake_interval() -> float:
	var span: Vector2 = FeelConfig.AI_MISTAKE_INTERVAL.get(difficulty, Vector2(3.8, 7.2))
	return randf_range(span.x, span.y)


func _begin_mistake() -> void:
	_mistake_timer = _next_mistake_interval()
	var dur_span: Vector2 = FeelConfig.AI_MISTAKE_DURATION.get(difficulty, Vector2(0.35, 0.65))
	_mistake_left = randf_range(dur_span.x, dur_span.y)
	var bias: float = float(FeelConfig.AI_MISTAKE_STEER_BIAS.get(difficulty, 0.24))
	_mistake_steer = bias * (1.0 if randf() < 0.5 else -1.0)
	var chance: float = float(FeelConfig.AI_MISTAKE_WHIFF_CHANCE.get(difficulty, 0.25))
	_mistake_whiff = randf() < chance


func _is_in_player_view(world_pos: Vector3) -> bool:
	if not is_inside_tree():
		if _opponent == null:
			return false
		return world_pos.distance_to(_opponent.global_position) < FeelConfig.AI_TELEPORT_HIDDEN_RADIUS
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			if cam.is_position_behind(world_pos) or not cam.is_position_in_frustum(world_pos):
				return false
			var vp_size := vp.get_visible_rect().size
			if vp_size.x > 0.0 and vp_size.y > 0.0:
				var screen := cam.unproject_position(world_pos)
				var margin := FeelConfig.AI_TELEPORT_SCREEN_MARGIN
				return (
					screen.x >= -margin
					and screen.y >= -margin
					and screen.x <= vp_size.x + margin
					and screen.y <= vp_size.y + margin
				)
			return true
	if _opponent == null:
		return false
	return world_pos.distance_to(_opponent.global_position) < FeelConfig.AI_TELEPORT_HIDDEN_RADIUS


# ---------------------------------------------------------------------------
# Route planning helpers
# ---------------------------------------------------------------------------

func _self_pos() -> Vector2:
	return Vector2(_self.global_position.x, _self.global_position.z)


func _opponent_pos() -> Vector2:
	return Vector2(_opponent.global_position.x, _opponent.global_position.z)


func _forward() -> Vector2:
	var yaw := _self.rotation.y
	return Vector2(-sin(yaw), -cos(yaw))


func _left() -> Vector2:
	var yaw := _self.rotation.y
	return Vector2(-cos(yaw), sin(yaw))


func _apply_inputs() -> void:
	if _self == null:
		return
	_self.throttle_input = _throttle
	_self.steer_input = _steer
	_self.handbrake_input = _brake
	_self.boost_input = _boost


## Nearest unblocked active canister worth a small on-the-way detour while low
## on boost. Candidates that add more than `canister_detour_extra` metres to
## the trip (or whose spot node is not on the waypoint graph) are skipped.
func _pick_canister_detour(
	pos: Vector2,
	canisters: Array,
	boost_meter: float,
	delivery_pos: Vector2,
	dist_to_delivery: float
) -> Dictionary:
	if canister_detour_radius <= 0.0 or boost_meter > canister_seek_meter:
		return {}
	if _self.steamer_count <= 0:
		return {}
	var best: Dictionary = {}
	var best_d := canister_detour_radius
	for entry in canisters:
		if not (entry is Dictionary):
			continue
		var c := entry as Dictionary
		var id := str(c.get("id", ""))
		if id == "" or _detour_blocked.has(id):
			continue
		var cpos: Vector2 = c.get("pos", Vector2.ZERO)
		var key := _graph.nearest_key(cpos)
		if not _graph.nodes.has(key) or _graph.edges.get(key, []).is_empty():
			continue
		var d := pos.distance_to(cpos)
		if d > best_d:
			continue
		var extra := d + cpos.distance_to(delivery_pos) - dist_to_delivery
		if extra > canister_detour_extra:
			continue
		best_d = d
		best = {"id": id, "pos": cpos}
	return best


## Distance to the waypoint we are steering toward and how sharply the route
## bends once we pass it (radians, 0 = straight).
func _upcoming_turn() -> Dictionary:
	if _path_index >= _path.size() - 1:
		return {"dist": INF, "turn": 0.0}
	var cur_key := str(_path[_path_index])
	var next_key := str(_path[_path_index + 1])
	if not _graph.nodes.has(cur_key) or not _graph.nodes.has(next_key):
		return {"dist": INF, "turn": 0.0}
	var cur: Vector2 = _graph.pos(cur_key)
	var nxt: Vector2 = _graph.pos(next_key)
	var pos := _self_pos()
	var in_yaw := atan2(-(cur.x - pos.x), -(cur.y - pos.y))
	var out_yaw := atan2(-(nxt.x - cur.x), -(nxt.y - cur.y))
	return {"dist": pos.distance_to(cur), "turn": absf(wrapf(out_yaw - in_yaw, -PI, PI))}


func _set_goal(x: float, z: float, key: String, dt: float) -> void:
	_goal = Vector2(x, z)
	_has_goal = true
	_replan_timer -= dt
	if _goal_key == key and _replan_timer > 0.0:
		return
	_goal_key = key
	_replan_timer = replan_interval
	_plan_route()


func _plan_route() -> void:
	var pos := _self_pos()
	var start_key := _graph.nearest_key(pos)
	var end_key := _graph.nearest_key(_goal)
	var nodes := _graph.find_path(start_key, end_key, pos, _self.rotation.y, look_ahead)
	if nodes.is_empty():
		_path = []
		_path_index = 0
		return
	var start_pos: Vector2 = _graph.pos(start_key)
	var d0 := start_pos.distance_to(pos)
	_path = nodes
	# Skip the start node when we're already near it, or when we have clearly
	# passed it on the way to the next waypoint (replans happen mid-leg).
	var passed := d0 >= look_ahead and (start_pos - pos).dot(_forward()) < 0.0
	_path_index = 1 if ((d0 < look_ahead or passed) and _path.size() > 1) else 0


func _next_waypoint_target() -> Vector2:
	var pos := _self_pos()
	while _path_index < _path.size():
		var key := str(_path[_path_index])
		if not _graph.nodes.has(key):
			_path_index += 1
			continue
		var node: Vector2 = _graph.pos(key)
		var d := node.distance_to(pos)
		var is_last := _path_index == _path.size() - 1
		var reach := minf(look_ahead, 2.2) if is_last else look_ahead
		if not is_last and _turn_at_index(_path_index) > 0.7:
			# Reach sharp corners late so the scooter does not cut the corner
			# through a building (e.g. entering the narrow gully shortcut).
			reach = minf(reach, 1.5)
		if d <= reach:
			_path_index += 1
			continue
		return node
	return _goal


## Turn angle (radians, 0 = straight) at path waypoint `index`.
func _turn_at_index(index: int) -> float:
	if index < 0 or index >= _path.size() - 1:
		return 0.0
	var cur_key := str(_path[index])
	var next_key := str(_path[index + 1])
	if not _graph.nodes.has(cur_key) or not _graph.nodes.has(next_key):
		return 0.0
	var cur: Vector2 = _graph.pos(cur_key)
	var nxt: Vector2 = _graph.pos(next_key)
	var prev_pos := _self_pos()
	if index > 0 and _graph.nodes.has(str(_path[index - 1])):
		prev_pos = _graph.pos(str(_path[index - 1]))
	var in_yaw := atan2(-(cur.x - prev_pos.x), -(cur.y - prev_pos.y))
	var out_yaw := atan2(-(nxt.x - cur.x), -(nxt.y - cur.y))
	return absf(wrapf(out_yaw - in_yaw, -PI, PI))


## Teleport the rival out of a permanent stuck spot on the next waypoint.
## Returns false when either end of the jump would be visible on the player's
## screen (or too close); the caller then keeps reversing instead.
func _teleport_to_waypoint() -> bool:
	var pos := _self_pos()
	var key := _graph.nearest_key(pos)
	var wp: Vector2 = _graph.pos(key)
	var from_world := _self.global_position + Vector3(0.0, 0.6, 0.0)
	var to_world := Vector3(wp.x, 0.6, wp.y)
	if _is_in_player_view(from_world) or _is_in_player_view(to_world):
		return false
	# Face toward the next route node (or goal) so it doesn't immediately re-stick.
	var target := _goal
	if _path_index < _path.size() and _graph.nodes.has(str(_path[_path_index])):
		target = _graph.pos(str(_path[_path_index]))
	var yaw := atan2(-(target.x - wp.x), -(target.y - wp.y))
	_self.teleport_to(wp, yaw)
	_recover_count = 0
	_stuck_timer = 0.0
	_recover_timer = 0.0
	_replan_timer = 0.0
	_teleport_blocked_count = 0
	state = "restock" if (_self.steamer_count == 0 or _self.steamer_count <= restock_at) else "deliver"
	pending_actions.clear()
	_throttle = 0.0
	_steer = 0.0
	_brake = false
	_boost = false
	_apply_inputs()
	return true
