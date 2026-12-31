class_name VehicleVisual
extends Node3D
## Procedural toon scooter, seated rider and momo steamer stack.
## Local space: scooter faces -Z, origin on the ground under the scooter.
## Wheels, rider lean and the steamer stack are animated by update_visual().

@export var body_color := Palette.BODY_RED
@export var accent_color := Palette.GOLD_BRIGHT
@export var jacket_color := Color("#1f706b")
@export var helmet_color := Color("#f4e6c8")
@export var skin_color := Color("#b97850")

const WHEEL_RADIUS := 0.27
const FRONT_AXLE := Vector3(0.0, 0.27, -0.58)
const REAR_AXLE := Vector3(0.0, 0.27, 0.56)
const RACK_CENTER := Vector3(0.0, 0.88, 0.80)
const MAX_TIERS := 5
## Kick swing animation length in seconds.
const KICK_DURATION := 0.34
## Hit-jolt wobble length in seconds.
const JOLT_DURATION := 0.38

var _body_inst: MeshInstance3D
var _rider_inst: MeshInstance3D
var _scarf_inst: MeshInstance3D
var _front_pivot: Node3D
var _front_wheel: MeshInstance3D
var _rear_wheel: MeshInstance3D
var _stack_root: Node3D
var _stack_tiers: Array[MeshInstance3D] = []
var _stack_lid: MeshInstance3D
var _tip_shell: MeshInstance3D
var _tip_shell_mat: StandardMaterial3D
var _steam_puffs: Array[MeshInstance3D] = []
var _kick_leg: Node3D
var _built := false

var _steamer_count := 0
var _shown_count := 0
var _wheel_spin := 0.0
var _steer_visual := 0.0
var _lean := 0.0
var _bob := 0.0
var _time := 0.0
var _kick_t := 0.0
var _kick_side := 1.0
var _jolt_t := 0.0
var _jolt_strength := 0.0
var _tip_warn_t := 0.0
var _tip_warn_duration := 0.0
var _tip_lean := 0.0
var _tip_lean_dir := 1.0


func _ready() -> void:
	if not _built:
		build()


func build() -> void:
	if _built:
		return
	_built = true
	_build_body()
	_build_rider()
	_build_wheels()
	_build_scarf()
	_build_kick_leg()
	_build_steamer_stack()
	set_steamer_count(_steamer_count)


# ---------------------------------------------------------------------------
# Public controls
# ---------------------------------------------------------------------------

func set_steamer_count(count: int) -> void:
	_steamer_count = clampi(count, 0, MAX_TIERS)
	if not _built:
		return
	# During a tip warning the top steamer stays visible while it wobbles and
	# flashes, then drops when the warning finishes (see update_visual).
	if _steamer_count >= _shown_count or _tip_warn_t <= 0.0:
		_shown_count = _steamer_count
		_apply_visible_count()


func _apply_visible_count() -> void:
	for i in range(_stack_tiers.size()):
		_stack_tiers[i].visible = i < _shown_count
	if _stack_lid != null:
		_stack_lid.visible = _shown_count > 0
		_stack_lid.position.y = _stack_tiers[0].position.y + float(maxi(_shown_count - 1, 0)) * 0.185 + 0.10
	for i in range(_steam_puffs.size()):
		_steam_puffs[i].visible = _shown_count > 0


func get_steamer_count() -> int:
	return _steamer_count


func get_shown_steamer_count() -> int:
	return _shown_count


## Swing a boot out to the side for a kick. `side`: -1 = left, +1 = right.
func play_kick(side: int) -> void:
	_kick_side = -1.0 if side < 0 else 1.0
	_kick_t = KICK_DURATION
	if _kick_leg != null:
		_kick_leg.visible = true


## Wobble the rider and steamer stack after a hit. `strength` 0..1.5.
func jolt(strength: float = 1.0) -> void:
	_jolt_t = JOLT_DURATION
	_jolt_strength = maxf(_jolt_strength, strength)


## Start the pre-fall warning on the steamer stack: it leans, flashes a
## warning shell around the carrier and settles after `duration` seconds.
func tip_warning(duration: float = FeelConfig.TIP_WARN_SECONDS) -> void:
	_tip_warn_duration = maxf(duration, 0.01)
	_tip_warn_t = maxf(_tip_warn_t, _tip_warn_duration)
	_tip_lean_dir = -1.0 if _tip_lean_dir > 0.0 else 1.0
	if _tip_shell != null:
		_tip_shell.visible = true


func is_tip_warning() -> bool:
	return _tip_warn_t > 0.0


func tip_warning_ratio() -> float:
	if _tip_warn_t <= 0.0:
		return 0.0
	return clampf(_tip_warn_t / maxf(_tip_warn_duration, 0.01), 0.0, 1.0)


func update_visual(delta: float, speed: float, steer_input: float, throttle: float) -> void:
	if not _built:
		return
	_time += delta
	# Wheels
	_wheel_spin += speed * delta / WHEEL_RADIUS
	_front_wheel.rotation.x = _wheel_spin
	_rear_wheel.rotation.x = _wheel_spin
	# Front fork steering
	_steer_visual = lerpf(_steer_visual, clampf(steer_input, -1.0, 1.0) * 0.42, 1.0 - exp(-12.0 * delta))
	_front_pivot.rotation.y = -_steer_visual
	# Lean into turns, ease back upright when slow
	var speed_ratio := clampf(absf(speed) / 13.0, 0.0, 1.0)
	var target_lean := -clampf(steer_input, -1.0, 1.0) * (0.12 + 0.22 * speed_ratio) * clampf(absf(speed) / 4.0, 0.0, 1.0)
	if speed < -0.2:
		target_lean = -target_lean
	_lean = lerpf(_lean, target_lean, 1.0 - exp(-7.0 * delta))
	rotation.z = _lean
	# Rider settles forward with throttle and bobs with speed
	_bob += delta * (4.0 + absf(speed) * 0.55)
	var rider_pitch := 0.05 * throttle + sin(_bob) * 0.012 * speed_ratio
	_rider_inst.rotation.x = lerpf(_rider_inst.rotation.x, rider_pitch, 1.0 - exp(-8.0 * delta))
	_rider_inst.rotation.z = _lean * -0.45
	_rider_inst.position.y = sin(_bob * 0.5) * 0.008 * speed_ratio
	# Scarf flutter
	_scarf_inst.rotation.x = -0.25 + sin(_time * 9.0) * 0.10 * (0.4 + speed_ratio)
	_scarf_inst.rotation.y = sin(_time * 6.3) * 0.16 * (0.3 + speed_ratio)
	# Kick swing: boot snaps out sideways and slightly forward, then tucks back.
	if _kick_leg != null:
		if _kick_t > 0.0:
			_kick_t = maxf(_kick_t - delta, 0.0)
			var kp := 1.0 - _kick_t / KICK_DURATION
			var swing := sin(clampf(kp, 0.0, 1.0) * PI)
			_kick_leg.visible = true
			_kick_leg.position = Vector3(0.16 * _kick_side, 0.95, 0.20)
			_kick_leg.rotation = Vector3(0.30 + 0.62 * swing, 0.0, _kick_side * (0.25 + 1.30 * swing))
			if _kick_t <= 0.0:
				_kick_leg.visible = false
		else:
			_kick_leg.visible = false
	# Tip warning: leaning carrier + pulsing shell around the stack.
	if _tip_warn_t > 0.0:
		_tip_warn_t = maxf(_tip_warn_t - delta, 0.0)
	if _tip_warn_t <= 0.0 and _shown_count != _steamer_count:
		_shown_count = _steamer_count
		_apply_visible_count()
	var tip_ratio := clampf(_tip_warn_t / maxf(_tip_warn_duration, 0.01), 0.0, 1.0)
	var tip_target := 0.0
	if _tip_warn_t > 0.0:
		tip_target = _tip_lean_dir * FeelConfig.TIP_LEAN_RADIANS * (0.55 + 0.45 * tip_ratio)
	_tip_lean = lerpf(_tip_lean, tip_target, 1.0 - exp(-FeelConfig.TIP_LEAN_BLEND * delta))
	if _tip_shell != null:
		if _tip_warn_t > 0.0:
			_tip_shell.visible = true
			var pulse := 0.5 + 0.5 * sin(_time * FeelConfig.TIP_FLASH_SPEED)
			var alpha := lerpf(FeelConfig.TIP_FLASH_MIN_ALPHA, FeelConfig.TIP_FLASH_MAX_ALPHA, pulse)
			_tip_shell_mat.albedo_color = Color(
				FeelConfig.TIP_SHELL_COLOR.r,
				FeelConfig.TIP_SHELL_COLOR.g,
				FeelConfig.TIP_SHELL_COLOR.b,
				alpha * maxf(tip_ratio, 0.35)
			)
			var shell_scale := 1.0 + 0.035 * sin(_time * FeelConfig.TIP_FLASH_SPEED * 0.5)
			_tip_shell.scale = Vector3(shell_scale, 1.0, shell_scale)
		else:
			_tip_shell.visible = false

	# Hit jolt: quick damped shake on body, rider and the steamer stack.
	var shake := Vector3.ZERO
	var stack_tilt := 0.0
	if _jolt_t > 0.0:
		_jolt_t = maxf(_jolt_t - delta, 0.0)
		var decay := _jolt_t / JOLT_DURATION
		var osc := sin(_jolt_t * 58.0) * decay * _jolt_strength
		shake = Vector3(osc * 0.055, absf(osc) * 0.028, 0.0)
		stack_tilt = osc * 0.19
		if _jolt_t <= 0.0:
			_jolt_strength = 0.0
	_body_inst.position = shake
	_rider_inst.position.x = shake.x * 0.8
	_scarf_inst.position = shake * 0.6
	_stack_root.position = RACK_CENTER + shake * 1.2
	var stack_z := stack_tilt + _tip_lean
	_stack_root.rotation.z = lerpf(_stack_root.rotation.z, stack_z, 1.0 - exp(-18.0 * delta))
	_stack_root.rotation.x = lerpf(_stack_root.rotation.x, stack_tilt * 0.45 + _tip_lean * 0.4, 1.0 - exp(-14.0 * delta))
	# Steam puffs
	if _shown_count > 0:
		for i in range(_steam_puffs.size()):
			var phase := fmod(_time * 0.55 + float(i) / float(_steam_puffs.size()), 1.0)
			var puff := _steam_puffs[i]
			puff.position = Vector3(
				sin(_time * 1.7 + float(i) * 2.1) * 0.07 * phase,
				1.18 + phase * 0.62,
				sin(_time * 1.3 + float(i) * 1.4) * 0.07 * phase
			)
			var s := (0.45 + 0.75 * sin(phase * PI)) * (0.7 + 0.3 * float(i % 2))
			puff.scale = Vector3.ONE * s


# ---------------------------------------------------------------------------
# Scooter body
# ---------------------------------------------------------------------------

func _build_body() -> void:
	var mb := MeshBuilder.new()
	var dark := Color("#33363d")
	var chrome := Palette.METAL
	var hub := Palette.HUB
	var body := body_color
	var accent := accent_color

	# Underbody and footboard
	mb.box(Vector3(0.0, 0.27, 0.05), Vector3(0.30, 0.17, 1.02), dark, Vector3.ZERO, "toon", 0.03)
	mb.box(Vector3(0.0, 0.355, -0.02), Vector3(0.42, 0.07, 0.62), Color("#454952"), Vector3.ZERO, "toon", 0.03)
	for side in [-1.0, 1.0]:
		mb.box(Vector3(0.205 * float(side), 0.355, -0.02), Vector3(0.035, 0.075, 0.60), accent, Vector3.ZERO, "toon")
		# Floorboard grip strips
		for k in range(4):
			mb.box(Vector3(0.0, 0.392, -0.22 + float(k) * 0.12), Vector3(0.34, 0.012, 0.035), Color("#2a2c31"), Vector3.ZERO, "toon")

	# Rear cowl (rounded haunches) and side panels
	mb.sphere(Vector3(0.0, 0.56, 0.48), 0.33, body, Vector3(0.82, 0.74, 1.02), 14, 8, "toon", 0.035)
	for side in [-1.0, 1.0]:
		mb.sphere(Vector3(0.205 * float(side), 0.50, 0.42), 0.23, body, Vector3(0.46, 0.78, 1.06), 12, 7, "toon", 0.03)
		mb.box(Vector3(0.26 * float(side), 0.47, 0.42), Vector3(0.05, 0.10, 0.52), accent, Vector3.ZERO, "toon", 0.02)
		# Round side vent / badge
		mb.cylinder(Vector3(0.275 * float(side), 0.58, 0.46), 0.075, 0.075, 0.035, dark, 10, Vector3(0.0, 0.0, 90.0), "toon")
		mb.cylinder(Vector3(0.295 * float(side), 0.58, 0.46), 0.04, 0.04, 0.02, accent, 8, Vector3(0.0, 0.0, 90.0), "toon")

	# Seat (two-tone saddle)
	mb.sphere(Vector3(0.0, 0.83, 0.30), 0.34, Palette.SEAT, Vector3(0.60, 0.25, 1.04), 12, 7, "toon", 0.03)
	mb.sphere(Vector3(0.0, 0.845, 0.04), 0.26, Palette.SEAT.lightened(0.08), Vector3(0.66, 0.26, 0.72), 10, 6, "toon", 0.025)
	# Seat piping
	mb.box(Vector3(0.0, 0.795, 0.34), Vector3(0.42, 0.045, 0.60), accent, Vector3.ZERO, "toon")

	# Rear rack + grab rail for the steamer stack
	var rack := RACK_CENTER
	mb.box(Vector3(rack.x, rack.y - 0.03, rack.z), Vector3(0.56, 0.055, 0.56), Color("#4a3a30"), Vector3.ZERO, "toon", 0.025)
	for side in [-1.0, 1.0]:
		var sx: float = 0.28 * float(side)
		mb.limb(Vector3(sx, rack.y - 0.05, rack.z - 0.28), Vector3(sx, rack.y - 0.22, rack.z - 0.30), 0.025, chrome, 6, "toon", 0.012)
		mb.limb(Vector3(sx, rack.y - 0.05, rack.z + 0.28), Vector3(sx, rack.y - 0.20, rack.z + 0.22), 0.025, chrome, 6, "toon", 0.012)
		# little side rails
		mb.limb(Vector3(sx, rack.y + 0.015, rack.z - 0.27), Vector3(sx, rack.y + 0.015, rack.z + 0.27), 0.022, chrome, 6, "toon", 0.01)
	# red cargo straps over the rack corners
	for side in [-1.0, 1.0]:
		mb.limb(Vector3(0.19 * float(side), rack.y + 0.01, rack.z - 0.24), Vector3(0.19 * float(side), rack.y + 0.01, rack.z + 0.24), 0.016, Palette.CLOTH_RED, 5, "toon")

	# Front leg shield / apron
	mb.box(Vector3(0.0, 0.70, -0.49), Vector3(0.47, 0.66, 0.11), body, Vector3(-10.0, 0.0, 0.0), "toon", 0.035)
	mb.box(Vector3(0.0, 0.707, -0.553), Vector3(0.30, 0.44, 0.03), accent, Vector3(-10.0, 0.0, 0.0), "toon")
	mb.box(Vector3(0.0, 0.40, -0.49), Vector3(0.49, 0.12, 0.15), body, Vector3(-4.0, 0.0, 0.0), "toon", 0.03)
	# Front nose cowl and fender
	mb.sphere(Vector3(0.0, 0.88, -0.56), 0.21, body, Vector3(1.0, 0.86, 0.80), 12, 7, "toon", 0.035)
	mb.sphere(Vector3(0.0, 0.37, -0.58), 0.30, body, Vector3(0.58, 0.62, 1.10), 12, 7, "toon", 0.03)
	mb.sphere(Vector3(0.0, 0.60, -0.60), 0.15, body, Vector3(0.72, 0.85, 0.80), 10, 6, "toon", 0.025)
	# Front fender accent stripe
	mb.box(Vector3(0.0, 0.485, -0.58), Vector3(0.05, 0.035, 0.45), accent, Vector3.ZERO, "toon")

	# Steering column, handlebar, grips and mirrors
	mb.limb(Vector3(0.0, 0.92, -0.52), Vector3(0.0, 1.16, -0.45), 0.055, dark, 8, "toon", 0.02)
	mb.limb(Vector3(-0.35, 1.165, -0.45), Vector3(0.35, 1.165, -0.45), 0.032, chrome, 8, "toon", 0.018)
	for side in [-1.0, 1.0]:
		var sx2: float = float(side)
		mb.cylinder(Vector3(0.30 * sx2, 1.165, -0.45), 0.048, 0.048, 0.15, dark, 10, Vector3(0.0, 0.0, 90.0), "toon", 0.015)
		# Brake lever
		mb.limb(Vector3(0.27 * sx2, 1.15, -0.47), Vector3(0.36 * sx2, 1.14, -0.52), 0.016, chrome, 6, "toon")
		# Mirror stalks + mirrors
		mb.limb(Vector3(0.27 * sx2, 1.18, -0.45), Vector3(0.38 * sx2, 1.37, -0.47), 0.016, chrome, 6, "toon", 0.008)
		mb.sphere(Vector3(0.39 * sx2, 1.40, -0.47), 0.065, Color("#3c4554"), Vector3(1.15, 0.85, 0.32), 10, 5, "toon", 0.018)
		mb.sphere(Vector3(0.39 * sx2, 1.40, -0.495), 0.048, Palette.GLASS, Vector3(1.1, 0.85, 0.25), 8, 4, "glass")

	# Round headlight (chrome ring + glowing lens) and indicator bulbs
	mb.cylinder(Vector3(0.0, 0.95, -0.68), 0.135, 0.145, 0.09, chrome, 14, Vector3(90.0, 0.0, 0.0), "toon", 0.025)
	mb.cylinder(Vector3(0.0, 0.95, -0.733), 0.105, 0.105, 0.03, Color("#ffe8a8"), 14, Vector3(90.0, 0.0, 0.0), "glow_warm")
	for side in [-1.0, 1.0]:
		mb.sphere(Vector3(0.21 * float(side), 0.86, -0.60), 0.045, Color("#ffb347"), Vector3.ONE, 8, 4, "glow_gold")

	# Tail light and license plate
	mb.box(Vector3(0.0, 0.70, 0.80), Vector3(0.22, 0.085, 0.06), Color("#ff5a3c"), Vector3.ZERO, "glow_red")
	mb.box(Vector3(0.0, 0.70, 0.79), Vector3(0.28, 0.13, 0.05), dark, Vector3.ZERO, "toon", 0.02)
	mb.box(Vector3(0.0, 0.49, 0.84), Vector3(0.22, 0.13, 0.035), Palette.PLASTER_CREAM, Vector3(-10.0, 0.0, 0.0), "toon", 0.015)

	# Exhaust pipe with chrome heat shield
	mb.limb(Vector3(0.19, 0.27, 0.28), Vector3(0.24, 0.32, 0.86), 0.052, dark, 8, "toon", 0.02)
	mb.limb(Vector3(0.215, 0.295, 0.55), Vector3(0.232, 0.312, 0.74), 0.068, chrome, 8, "toon", 0.018)
	mb.sphere(Vector3(0.24, 0.32, 0.87), 0.045, dark, Vector3(1.0, 1.0, 0.5), 8, 4, "toon")

	# Rear mudguard / swingarm hints
	for side in [-1.0, 1.0]:
		mb.box(Vector3(0.11 * float(side), 0.30, 0.56), Vector3(0.04, 0.10, 0.46), dark, Vector3.ZERO, "toon", 0.012)

	# Little Nepali pennant on a short pole at the back (fun detail)
	mb.limb(Vector3(-0.255, 0.90, 0.72), Vector3(-0.255, 1.32, 0.72), 0.015, Palette.WOOD_DARK, 6, "toon")
	mb.triangle(Vector3(-0.255, 1.30, 0.72), Vector3(-0.255, 1.20, 0.72), Vector3(-0.255, 1.25, 0.92), Palette.CLOTH_RED, "cloth", Vector3(1.0, 0.0, 0.0))
	mb.triangle(Vector3(-0.255, 1.30, 0.72), Vector3(-0.255, 1.25, 0.92), Vector3(-0.255, 1.20, 0.72), Palette.CLOTH_RED, "cloth", Vector3(-1.0, 0.0, 0.0))

	_body_inst = mb.build_instance("ScooterBody")
	add_child(_body_inst)


# ---------------------------------------------------------------------------
# Seated rider
# ---------------------------------------------------------------------------

func _build_rider() -> void:
	var mb := MeshBuilder.new()
	var jacket := jacket_color
	var jacket_dark := jacket_color.darkened(0.22)
	var pants := Color("#2c3242")
	var shoe := Color("#5b3a29")
	var skin := skin_color
	var helmet := helmet_color

	# Torso and chest
	mb.limb(Vector3(0.0, 0.96, 0.24), Vector3(0.0, 1.36, 0.12), 0.185, jacket, 12, "toon", 0.035, true)
	mb.sphere(Vector3(0.0, 1.31, 0.10), 0.20, jacket, Vector3(1.05, 0.86, 0.78), 12, 7, "toon", 0.03)
	# Zip + jacket hem stripe
	mb.box(Vector3(0.0, 1.22, -0.055), Vector3(0.035, 0.42, 0.04), jacket_dark, Vector3(-14.0, 0.0, 0.0), "toon")
	mb.box(Vector3(0.0, 0.98, 0.22), Vector3(0.37, 0.075, 0.30), accent_color, Vector3(-8.0, 0.0, 0.0), "toon", 0.018)
	# Shoulder patches
	for side in [-1.0, 1.0]:
		mb.sphere(Vector3(0.19 * float(side), 1.36, 0.11), 0.09, jacket_dark, Vector3(1.0, 0.85, 0.95), 8, 5, "toon")

	# Neck + head + face
	mb.limb(Vector3(0.0, 1.40, 0.09), Vector3(0.0, 1.54, 0.04), 0.07, skin, 8, "toon", 0.02)
	mb.sphere(Vector3(0.0, 1.63, 0.0), 0.165, skin, Vector3(0.95, 1.06, 0.98), 12, 8, "toon", 0.028)
	# Ears
	for side in [-1.0, 1.0]:
		mb.sphere(Vector3(0.155 * float(side), 1.63, 0.01), 0.04, skin, Vector3(0.6, 1.0, 0.8), 7, 4, "toon")
	# Nose
	mb.sphere(Vector3(0.0, 1.615, -0.165), 0.035, skin.darkened(0.05), Vector3(0.85, 1.0, 1.0), 7, 4, "toon")
	# Eyes: dark sunglasses band with glints
	mb.box(Vector3(0.0, 1.665, -0.148), Vector3(0.21, 0.055, 0.045), Color("#26212a"), Vector3.ZERO, "toon", 0.012)
	for side in [-1.0, 1.0]:
		mb.box(Vector3(0.055 * float(side), 1.672, -0.173), Vector3(0.04, 0.018, 0.012), Color("#cfe3ef"), Vector3.ZERO, "toon")
	# Smile
	mb.box(Vector3(0.0, 1.565, -0.148), Vector3(0.075, 0.02, 0.025), Color("#7b3f33"), Vector3(0.0, 0.0, 0.0), "toon")
	# Hair tufts at the back under the helmet
	mb.sphere(Vector3(0.0, 1.62, 0.085), 0.155, Color("#2c1c18"), Vector3(0.98, 0.9, 0.9), 10, 6, "toon")

	# Helmet (open-face with stripe and small peak)
	mb.sphere(Vector3(0.0, 1.72, 0.015), 0.185, helmet, Vector3(1.0, 0.80, 1.04), 14, 8, "toon", 0.03)
	mb.box(Vector3(0.0, 1.795, 0.01), Vector3(0.07, 0.05, 0.34), body_color, Vector3.ZERO, "toon", 0.012)
	mb.box(Vector3(0.0, 1.705, -0.165), Vector3(0.25, 0.035, 0.11), Palette.INK_SOFT, Vector3(14.0, 0.0, 0.0), "toon", 0.015)
	# Helmet strap
	for side in [-1.0, 1.0]:
		mb.limb(Vector3(0.155 * float(side), 1.71, 0.0), Vector3(0.11 * float(side), 1.53, -0.04), 0.018, Palette.INK_SOFT, 5, "toon")

	# Arms: shoulders -> elbows -> hands on the grips
	for side in [-1.0, 1.0]:
		var s: float = float(side)
		var shoulder := Vector3(0.215 * s, 1.34, 0.10)
		var elbow := Vector3(0.30 * s, 1.17, -0.13)
		var wrist := Vector3(0.30 * s, 1.155, -0.42)
		mb.limb(shoulder, elbow, 0.072, jacket, 9, "toon", 0.022, true)
		mb.limb(elbow, wrist, 0.06, jacket_dark, 9, "toon", 0.02, true)
		# Gloves on the handlebar
		mb.sphere(Vector3(0.30 * s, 1.16, -0.455), 0.075, Color("#3a2a24"), Vector3(1.0, 0.9, 1.1), 9, 5, "toon", 0.018)

	# Legs: hips -> knees -> ankles, feet on the footboard
	for side in [-1.0, 1.0]:
		var s2: float = float(side)
		var hip := Vector3(0.135 * s2, 0.95, 0.24)
		var knee := Vector3(0.21 * s2, 0.83, -0.10)
		var ankle := Vector3(0.20 * s2, 0.46, -0.06)
		mb.limb(hip, knee, 0.095, pants, 10, "toon", 0.025, true)
		mb.limb(knee, ankle, 0.075, pants, 9, "toon", 0.022, true)
		# Sneakers resting on the footboard
		mb.sphere(Vector3(0.20 * s2, 0.425, -0.14), 0.085, shoe, Vector3(0.85, 0.62, 1.75), 9, 5, "toon", 0.02)
		mb.box(Vector3(0.20 * s2, 0.388, -0.14), Vector3(0.13, 0.03, 0.27), Palette.CLOTH_WHITE, Vector3.ZERO, "toon")

	_rider_inst = mb.build_instance("Rider")
	add_child(_rider_inst)


# ---------------------------------------------------------------------------
# Wheels (separate meshes so they can spin and steer)
# ---------------------------------------------------------------------------

func _build_wheels() -> void:
	_front_pivot = Node3D.new()
	_front_pivot.name = "FrontFork"
	_front_pivot.position = FRONT_AXLE
	add_child(_front_pivot)
	_front_wheel = _build_wheel_mesh("FrontWheel")
	_front_pivot.add_child(_front_wheel)
	# Fork legs (rotate with the steering)
	var fork_mb := MeshBuilder.new()
	for side in [-1.0, 1.0]:
		fork_mb.limb(Vector3(0.11 * float(side), 0.05, 0.0), Vector3(0.075 * float(side), 0.42, 0.10), 0.03, Palette.METAL, 7, "toon", 0.016)
		fork_mb.limb(Vector3(0.11 * float(side), 0.02, 0.0), Vector3(0.11 * float(side), 0.05, 0.0), 0.05, Palette.METAL, 7, "toon", 0.016)
	var fork_inst := fork_mb.build_instance("Fork")
	_front_pivot.add_child(fork_inst)

	_rear_wheel = _build_wheel_mesh("RearWheel")
	_rear_wheel.position = REAR_AXLE
	add_child(_rear_wheel)


func _build_wheel_mesh(node_name: String) -> MeshInstance3D:
	var mb := MeshBuilder.new()
	var spin_rot := Vector3(0.0, 0.0, 90.0)
	mb.cylinder(Vector3.ZERO, WHEEL_RADIUS, WHEEL_RADIUS, 0.15, Palette.TIRE, 16, spin_rot, "toon", 0.03)
	mb.cylinder(Vector3.ZERO, 0.155, 0.155, 0.16, Palette.HUB, 12, spin_rot, "toon")
	mb.cylinder(Vector3.ZERO, 0.075, 0.075, 0.175, Palette.GOLD, 10, spin_rot, "toon")
	# Spokes (for visible spin) and tread blocks
	for i in range(5):
		var ang := TAU * float(i) / 5.0
		var dir := Vector3(0.0, cos(ang), sin(ang))
		mb.box(dir * 0.105, Vector3(0.175, 0.032, 0.032), Palette.PLASTER_CREAM, Vector3(rad_to_deg(ang), 0.0, 0.0), "toon")
	for i in range(8):
		var a2 := TAU * float(i) / 8.0
		var p := Vector3(0.0, cos(a2) * WHEEL_RADIUS, sin(a2) * WHEEL_RADIUS)
		mb.box(p, Vector3(0.165, 0.055, 0.075), Palette.TIRE.lightened(0.08), Vector3(rad_to_deg(a2), 0.0, 0.0), "toon")
	var inst := mb.build_instance(node_name)
	return inst


# ---------------------------------------------------------------------------
# Fluttering scarf
# ---------------------------------------------------------------------------

func _build_scarf() -> void:
	var mb := MeshBuilder.new()
	var scarf_col := accent_color
	# Knot around the neck
	mb.sphere(Vector3(0.0, 1.455, 0.055), 0.11, accent_color, Vector3(1.08, 0.42, 0.92), 10, 5, "toon", 0.018)
	# Hanging tail blowing behind (+Z is behind the rider)
	mb.box(Vector3(0.075, 1.38, 0.27), Vector3(0.095, 0.03, 0.40), accent_color, Vector3(14.0, -12.0, 8.0), "toon", 0.016)
	mb.box(Vector3(-0.065, 1.40, 0.23), Vector3(0.08, 0.03, 0.30), accent_color.darkened(0.1), Vector3(20.0, 10.0, -6.0), "toon", 0.014)
	_scarf_inst = mb.build_instance("Scarf")
	add_child(_scarf_inst)


# ---------------------------------------------------------------------------
# Kick leg (hidden; swings out during play_kick)
# ---------------------------------------------------------------------------

func _build_kick_leg() -> void:
	_kick_leg = Node3D.new()
	_kick_leg.name = "KickLeg"
	_kick_leg.visible = false
	_kick_leg.position = Vector3(0.16, 0.95, 0.20)
	add_child(_kick_leg)
	var mb := MeshBuilder.new()
	var pants := Color("#2c3242")
	var shoe := Color("#5b3a29")
	var hip := Vector3.ZERO
	var knee := Vector3(0.0, -0.245, 0.0)
	var ankle := Vector3(0.0, -0.50, 0.0)
	mb.limb(hip, knee, 0.098, pants, 10, "toon", 0.025, true)
	mb.limb(knee, ankle, 0.078, pants, 9, "toon", 0.022, true)
	# Sneaker stepping out with a pale sole and toe cap.
	mb.sphere(Vector3(0.0, -0.545, -0.06), 0.09, shoe, Vector3(0.88, 0.66, 1.85), 9, 5, "toon", 0.02)
	mb.box(Vector3(0.0, -0.59, -0.06), Vector3(0.135, 0.032, 0.28), Palette.CLOTH_WHITE, Vector3.ZERO, "toon")
	mb.sphere(Vector3(0.0, -0.535, -0.20), 0.055, Palette.CLOTH_RED, Vector3(1.0, 0.75, 0.9), 8, 4, "toon", 0.012)
	var inst := mb.build_instance("KickLegMesh")
	_kick_leg.add_child(inst)


# ---------------------------------------------------------------------------
# Momo steamer stack (5 tiers + lid + steam puffs)
# ---------------------------------------------------------------------------

func _build_steamer_stack() -> void:
	_stack_root = Node3D.new()
	_stack_root.name = "SteamerStack"
	_stack_root.position = RACK_CENTER
	add_child(_stack_root)

	for i in range(MAX_TIERS):
		var mb := MeshBuilder.new()
		var col := Palette.STACK_BASKET if i % 2 == 0 else Palette.STACK_BASKET.lightened(0.05)
		var r := 0.255 - float(i) * 0.006
		mb.cylinder(Vector3.ZERO, r, r * 1.02, 0.17, col, 14, Vector3.ZERO, "toon", 0.022)
		# Bamboo rim bands
		mb.cylinder(Vector3(0.0, 0.085, 0.0), r + 0.018, r + 0.018, 0.032, Palette.WOOD_DARK, 14, Vector3.ZERO, "toon")
		mb.cylinder(Vector3(0.0, -0.06, 0.0), r + 0.012, r + 0.012, 0.022, Palette.STACK_LID.darkened(0.1), 14, Vector3.ZERO, "toon")
		# Rope tie bands (cross straps visible on the sides)
		mb.box(Vector3(0.0, 0.0, r + 0.012), Vector3(0.045, 0.175, 0.022), Palette.CLOTH_RED, Vector3.ZERO, "toon")
		mb.box(Vector3(0.0, 0.0, -r - 0.012), Vector3(0.045, 0.175, 0.022), Palette.CLOTH_RED, Vector3.ZERO, "toon")
		var tier := mb.build_instance("Tier%d" % i)
		tier.position = Vector3(0.0, 0.105 + float(i) * 0.185, 0.0)
		_stack_root.add_child(tier)
		_stack_tiers.append(tier)
		tier.visible = false

	# Lid sits on the topmost visible tier.
	var lid_mb := MeshBuilder.new()
	lid_mb.cylinder(Vector3(0.0, 0.0, 0.0), 0.18, 0.245, 0.065, Palette.STACK_LID, 14, Vector3.ZERO, "toon", 0.02)
	lid_mb.sphere(Vector3(0.0, 0.07, 0.0), 0.095, Palette.STACK_LID.darkened(0.06), Vector3(1.0, 0.55, 1.0), 10, 5, "toon", 0.018)
	lid_mb.cylinder(Vector3(0.0, 0.125, 0.0), 0.042, 0.05, 0.045, Palette.WOOD_DARK, 8, Vector3.ZERO, "toon", 0.014)
	_stack_lid = lid_mb.build_instance("SteamerLid")
	_stack_lid.position = Vector3(0.0, 0.21, 0.0)
	_stack_root.add_child(_stack_lid)

	# Pre-fall warning shell around the stack (hidden until tip_warning()).
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = FeelConfig.TIP_SHELL_RADIUS
	shell_mesh.bottom_radius = FeelConfig.TIP_SHELL_RADIUS
	shell_mesh.height = FeelConfig.TIP_SHELL_HEIGHT
	shell_mesh.radial_segments = 16
	shell_mesh.rings = 1
	shell_mesh.cap_top = false
	shell_mesh.cap_bottom = false
	_tip_shell_mat = StandardMaterial3D.new()
	_tip_shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tip_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tip_shell_mat.albedo_color = Color(FeelConfig.TIP_SHELL_COLOR.r, FeelConfig.TIP_SHELL_COLOR.g, FeelConfig.TIP_SHELL_COLOR.b, 0.0)
	_tip_shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tip_shell_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_tip_shell_mat.disable_receive_shadows = true
	_tip_shell = MeshInstance3D.new()
	_tip_shell.name = "TipWarningShell"
	_tip_shell.mesh = shell_mesh
	_tip_shell.material_override = _tip_shell_mat
	_tip_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tip_shell.position = Vector3(0.0, 0.55, 0.0)
	_tip_shell.visible = false
	_stack_root.add_child(_tip_shell)

	# Soft steam puffs
	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.albedo_color = Color(1.0, 0.97, 0.9, 0.42)
	steam_mat.disable_receive_shadows = true
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.13
	puff_mesh.height = 0.26
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	for i in range(4):
		var puff := MeshInstance3D.new()
		puff.name = "SteamPuff%d" % i
		puff.mesh = puff_mesh
		puff.material_override = steam_mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(0.0, 1.2 + float(i) * 0.12, 0.0)
		_stack_root.add_child(puff)
		_steam_puffs.append(puff)
