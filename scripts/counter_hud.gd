class_name CounterHud
extends Control
## In-match HUD drawn like the momo counter's order rail: your slip and the
## rival's slip (rubber-stamped score + drawn steamers), a kitchen-timer clock
## at the top, the delivery order slip with a hand-drawn compass arrow, the
## prompt strip, cooldown key slip and the "Ruko" pause tag. Corners only,
## small enough to read while riding. All drawn in _draw(), no Godot theme.

signal pause_pressed
signal tutorial_skip_pressed
## Emitted when the touch boost button is pressed (true) or released (false).
signal boost_held_changed(held: bool)

const HUD_MARGIN := 14.0
const TOAST_LIFE := 2.4
const BANNER_LIFE := 1.0
const SKIP_ROT_DEG := 1.4
const BOOST_BTN_RADIUS := 42.0
const BOOST_BTN_HIT_RADIUS := 48.0
const MAP_CANISTER_COLOR := Color("#c77a12")

var strings: Dictionary = {}

var _state: Dictionary = {}
var _has_state := false
var _arrow_angle := 0.0
var _arrow_target := 0.0
var _clock_time_left := 0.0
var _toast_text := ""
var _toast_age := -1.0
var _banner_text := ""
var _banner_age := -1.0
var _hover_pause := false
var _pressed_pause := false
var _hover_skip := false
var _pressed_skip := false
var _hover_boost := false
var _pressed_boost := false
var _edge_time := 0.0
var _float_texts: Array[Dictionary] = []
var _float_rng := RandomNumberGenerator.new()

const YOU_VISIBLE := Vector2(256.0, 118.0)
const RIVAL_VISIBLE := Vector2(232.0, 108.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	resized.connect(queue_redraw)
	mouse_exited.connect(_on_mouse_exited)
	_float_rng.randomize()


func _t(key: String) -> String:
	return str(strings.get(key, key))


func reset_animations() -> void:
	_toast_text = ""
	_toast_age = -1.0
	_banner_text = ""
	_banner_age = -1.0
	_hover_pause = false
	_pressed_pause = false
	_hover_skip = false
	_pressed_skip = false
	clear_touch_boost()
	_hover_boost = false
	_edge_time = 0.0
	_float_texts.clear()
	_has_state = false
	queue_redraw()


## Release the touch boost hold and tell the game if it was held.
func clear_touch_boost() -> void:
	_hover_boost = false
	if _pressed_boost:
		_pressed_boost = false
		boost_held_changed.emit(false)
		queue_redraw()


## Floating score / loss text near a rider's HUD slip. `anchor`: "player" or
## "rival"; `color_name`: "red" or "blue".
func spawn_float_text(text: String, anchor: String, color_name: String = "red") -> void:
	if text == "":
		return
	if _float_texts.size() >= FeelConfig.FLOAT_TEXT_POOL_SIZE:
		_float_texts.remove_at(0)
	_float_texts.append({
		"text": text,
		"anchor": anchor,
		"color": color_name,
		"age": 0.0,
		"drift": _float_rng.randf_range(-FeelConfig.FLOAT_TEXT_DRIFT, FeelConfig.FLOAT_TEXT_DRIFT),
	})
	queue_redraw()


func show_toast(text: String) -> void:
	if text == "":
		return
	_toast_text = text
	_toast_age = 0.0
	queue_redraw()


func show_banner(text: String) -> void:
	if text == "":
		return
	_banner_text = text
	_banner_age = 0.0
	queue_redraw()


func update_hud(state: Dictionary) -> void:
	var first := not _has_state
	_state = state
	_has_state = true
	_clock_time_left = float(state.get("time_left_exact", state.get("time_left", 0)))
	var ppos: Vector2 = state.get("player_pos", Vector2.ZERO)
	var dpos: Vector2 = state.get("delivery_pos", Vector2.ZERO)
	var yaw := float(state.get("player_yaw", 0.0))
	var d := dpos - ppos
	if d.length() > 0.01:
		var ahead := d.dot(Vector2(-sin(yaw), -cos(yaw)))
		var right := d.dot(Vector2(cos(yaw), -sin(yaw)))
		_arrow_target = atan2(right, ahead)
	if first:
		_arrow_angle = _arrow_target
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _has_state:
		return
	_clock_time_left = maxf(_clock_time_left - delta, 0.0)
	_arrow_angle = lerp_angle(_arrow_angle, _arrow_target, clampf(delta * 10.0, 0.0, 1.0))
	if _toast_age >= 0.0:
		_toast_age += delta
		if _toast_age > TOAST_LIFE:
			_toast_age = -1.0
			_toast_text = ""
	if _banner_age >= 0.0:
		_banner_age += delta
		if _banner_age > BANNER_LIFE:
			_banner_age = -1.0
			_banner_text = ""
	_edge_time += delta
	var i := _float_texts.size() - 1
	while i >= 0:
		var ft := _float_texts[i]
		ft["age"] = float(ft["age"]) + delta
		if float(ft["age"]) >= FeelConfig.FLOAT_TEXT_LIFE:
			_float_texts.remove_at(i)
		i -= 1
	queue_redraw()


# ---------------------------------------------------------------------------
# Input: only the little "Ruko" slip is clickable / touchable
# ---------------------------------------------------------------------------

func _pause_pos() -> Vector2:
	return Vector2(HUD_MARGIN + 43.0, 152.0)


func _pause_hit(pos: Vector2) -> bool:
	var d := pos - _pause_pos()
	return absf(d.x) <= 44.0 and absf(d.y) <= 19.0


func _skip_pos() -> Vector2:
	return Vector2(size.x * 0.5 + 207.0, size.y - 108.0)


func _skip_hit(pos: Vector2) -> bool:
	if not bool(_state.get("tutorial_active", false)):
		return false
	var d := (pos - _skip_pos()).rotated(-deg_to_rad(SKIP_ROT_DEG))
	return absf(d.x) <= 70.0 and absf(d.y) <= 24.0


## Centre of the round touch/mouse boost button (bottom-right corner).
func _boost_button_pos() -> Vector2:
	return Vector2(size.x - HUD_MARGIN - 50.0, size.y - HUD_MARGIN - 50.0)


func _boost_hit(pos: Vector2) -> bool:
	return pos.distance_to(_boost_button_pos()) <= BOOST_BTN_HIT_RADIUS


func _release_boost_if_held() -> void:
	if _pressed_boost:
		_pressed_boost = false
		boost_held_changed.emit(false)


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _has_state:
		return
	if event is InputEventMouseMotion:
		var pos := (event as InputEventMouseMotion).position
		var hp := _pause_hit(pos)
		var hs := _skip_hit(pos)
		var hb := _boost_hit(pos)
		if hp != _hover_pause or hs != _hover_skip or hb != _hover_boost:
			_hover_pause = hp
			_hover_skip = hs
			_hover_boost = hb
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (hp or hs or hb) else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var over_pause := _pause_hit(mb.position)
		var over_skip := _skip_hit(mb.position)
		var over_boost := _boost_hit(mb.position)
		if mb.pressed:
			if over_pause:
				_release_boost_if_held()
				_pressed_pause = true
				_pressed_skip = false
				_hover_pause = true
				_hover_skip = false
				_hover_boost = false
				accept_event()
				queue_redraw()
			elif over_skip:
				_release_boost_if_held()
				_pressed_skip = true
				_pressed_pause = false
				_hover_skip = true
				_hover_pause = false
				_hover_boost = false
				accept_event()
				queue_redraw()
			elif over_boost:
				_pressed_pause = false
				_pressed_skip = false
				_hover_pause = false
				_hover_skip = false
				_hover_boost = true
				if not _pressed_boost:
					_pressed_boost = true
					boost_held_changed.emit(true)
				accept_event()
				queue_redraw()
			elif _hover_pause or _hover_skip or _hover_boost:
				_hover_pause = false
				_hover_skip = false
				_hover_boost = false
				queue_redraw()
		else:
			var was_pause := _pressed_pause
			var was_skip := _pressed_skip
			var was_boost := _pressed_boost
			_pressed_pause = false
			_pressed_skip = false
			_pressed_boost = false
			if was_boost:
				boost_held_changed.emit(false)
			_hover_pause = over_pause
			_hover_skip = over_skip
			_hover_boost = over_boost
			if was_pause and over_pause:
				accept_event()
				queue_redraw()
				pause_pressed.emit()
			elif was_skip and over_skip:
				accept_event()
				queue_redraw()
				tutorial_skip_pressed.emit()
			else:
				queue_redraw()


func _on_mouse_exited() -> void:
	_hover_pause = false
	_pressed_pause = false
	_hover_skip = false
	_pressed_skip = false
	_hover_boost = false
	if _pressed_boost:
		_pressed_boost = false
		boost_held_changed.emit(false)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_hover_boost = false
		if _pressed_boost:
			_pressed_boost = false
			boost_held_changed.emit(false)


# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------

func _paper(name: String, center: Vector2, rot: float, mod: Color = Color.WHITE) -> void:
	var ts := CounterStyle.tex_size(name)
	draw_set_transform(center, rot, Vector2.ONE)
	draw_texture_rect(CounterStyle.tex(name), Rect2(-ts * 0.5, ts), false, mod)


func _draw_steamers(origin: Vector2, max_width: float, count: int, filled: int) -> void:
	if count <= 0:
		return
	var full := CounterStyle.tex("steamer_full")
	var empty := CounterStyle.tex("steamer_empty")
	var base_w := 26.0
	var max_step := 27.0
	var step := 0.0
	var icon_w := base_w
	if count > 1:
		step = minf(max_step, (max_width - base_w) / float(count - 1))
		icon_w = minf(base_w, step - 1.0)
	else:
		icon_w = minf(base_w, max_width)
	var icon_h := icon_w * 0.8
	for i in count:
		var t := full if i < filled else empty
		if t != null:
			draw_texture_rect(t, Rect2(origin.x + float(i) * step, origin.y, icon_w, icon_h), false)


func _draw_stamp(center: Vector2, scale: float, rot: float, score: int) -> void:
	draw_set_transform(center, rot, Vector2.ONE)
	var ring := CounterStyle.tex("stamp_ring")
	var d := 124.0 * scale
	if ring != null:
		draw_texture_rect(ring, Rect2(-d * 0.5, -d * 0.5, d, d), false, CounterStyle.RED)
	var f := CounterStyle.display_bold()
	var s := str(maxi(score, 0))
	var fs := int(round(64.0 * scale))
	var inner := 88.0 * scale
	while fs > 10 and CounterStyle.text_w(f, s, fs) > inner:
		fs -= 1
	CounterStyle.draw_text_centered(self, f, s, Vector2(0.0, -1.0), fs, CounterStyle.RED)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if not _has_state:
		return
	var w := size.x
	var h := size.y
	_draw_you()
	_draw_rival(w)
	_draw_clock(w)
	_draw_order_slip(w)
	_draw_minimap(w)
	_draw_prompt(w, h)
	_draw_restock_chip(w, h)
	_draw_controls(h)
	_draw_boost_meter()
	_draw_pause_button()
	_draw_boost_button()
	_draw_tip_warning(w, h)
	_draw_toast(w)
	_draw_banner(w, h)
	_draw_tutorial_skip()
	_draw_float_texts(w)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_you() -> void:
	var c := Vector2(HUD_MARGIN + 128.0, 12.0 + 59.0)
	_paper("paper_hud_you", c, deg_to_rad(-1.6))
	var o := -YOU_VISIBLE * 0.5
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_semibold()
	var max_s := int(_state.get("max_steamers", 5))
	var steamers := int(_state.get("player_steamers", 0))
	draw_string(f_disp, o + Vector2(20.0, 33.0), _t("hud.you"), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, CounterStyle.INK)
	_draw_steamers(o + Vector2(102.0, 11.0), 136.0, max_s, steamers)
	var score := int(_state.get("player_score", 0))
	# rubber-stamped score (slightly off-angle like a real stamp)
	_draw_stamp(c + (o + Vector2(56.0, 80.0)).rotated(deg_to_rad(-1.6)), 0.50, deg_to_rad(-1.6 - 9.0), score)
	# caption + faint hand rule to the right of the stamp
	draw_set_transform(c, deg_to_rad(-1.6), Vector2.ONE)
	draw_string(f_body, o + Vector2(102.0, 84.0), _t("hud.matchScore"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CounterStyle.INK_SOFT)
	CounterStyle.wobble_line(self, o + Vector2(102.0, 94.0), o + Vector2(216.0, 93.0), Color(CounterStyle.INK, 0.3), 1.5, 0.7, 1.1)
	if bool(_state.get("comeback_player", false)):
		var cb := str(_state.get("comeback_text", ""))
		if cb != "":
			var fs_cb := CounterStyle.fit_size(f_body, cb, 132.0, 13, 10)
			draw_string(f_body, o + Vector2(102.0, 105.0), cb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_cb, CounterStyle.RED)


func _draw_rival(w: float) -> void:
	var c := Vector2(w - HUD_MARGIN - 116.0, 12.0 + 54.0)
	var rot := deg_to_rad(1.6)
	_paper("paper_hud_rival", c, rot)
	var o := -RIVAL_VISIBLE * 0.5
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_semibold()
	var max_s := int(_state.get("max_steamers", 5))
	var steamers := int(_state.get("rival_steamers", 0))
	draw_string(f_disp, o + Vector2(18.0, 30.0), _t("hud.rival"), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, CounterStyle.INK)
	_draw_steamers(o + Vector2(92.0, 10.0), 126.0, max_s, steamers)
	var score := int(_state.get("rival_score", 0))
	_draw_stamp(c + (o + Vector2(52.0, 72.0)).rotated(rot), 0.46, rot + deg_to_rad(8.0), score)
	draw_set_transform(c, rot, Vector2.ONE)
	draw_string(f_body, o + Vector2(90.0, 76.0), _t("hud.matchScore"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CounterStyle.INK_SOFT)
	CounterStyle.wobble_line(self, o + Vector2(90.0, 86.0), o + Vector2(194.0, 85.0), Color(CounterStyle.INK, 0.3), 1.5, 0.7, 2.3)
	if bool(_state.get("comeback_rival", false)):
		var cb := str(_state.get("comeback_text", ""))
		if cb != "":
			var fs_cb := CounterStyle.fit_size(f_body, cb, 126.0, 13, 10)
			draw_string(f_body, o + Vector2(90.0, 97.0), cb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_cb, CounterStyle.BLUE)


func _draw_clock(w: float) -> void:
	var c := Vector2(w * 0.5, 58.0)
	var cf := CounterStyle.tex("clock_face")
	var k := 0.78
	var sz := Vector2(128.0, 146.0) * k
	draw_set_transform(c, 0.0, Vector2.ONE)
	if cf != null:
		draw_texture_rect(cf, Rect2(-sz * 0.5, sz), false)
	var face := Vector2(0.0, 7.0 * k)
	var rem := maxf(_clock_time_left, 0.0)
	var total := maxf(float(_state.get("match_seconds", 120.0)), 1.0)
	var sec_in_min := fmod(rem, 60.0)
	var sec_angle := (sec_in_min / 60.0) * TAU
	var min_angle := (rem / total) * TAU
	# both hands count down counter-clockwise: blue = match progress, red = seconds
	draw_line(face, face + Vector2(0.0, -17.0).rotated(min_angle), CounterStyle.BLUE, 6.0, true)
	draw_line(face, face + Vector2(0.0, -27.0).rotated(sec_angle), CounterStyle.RED, 3.6, true)
	draw_circle(face, 3.8, CounterStyle.INK)
	draw_circle(face, 1.6, CounterStyle.CREAM_LIGHT)
	# digital tag under the clock
	var tag_c := Vector2(w * 0.5, 122.0)
	_paper("paper_clock_tag", tag_c, deg_to_rad(-1.0))
	var shown := int(_state.get("time_left", int(ceil(rem))))
	var s := "%d:%02d" % [int(shown / 60.0), shown % 60]
	var f_t := CounterStyle.body_bold()
	var col := CounterStyle.RED if shown <= 10 else CounterStyle.INK
	CounterStyle.draw_text_centered(self, f_t, s, Vector2(0.0, -1.0), 21, col)


func _draw_order_slip(w: float) -> void:
	var c := Vector2(w - HUD_MARGIN - 106.0, 132.0 + 86.0)
	var rot := deg_to_rad(1.3)
	_paper("paper_hud_order", c, rot)
	var f_disp := CounterStyle.display_bold()
	# local coords: visible slip 212x172, top-left (-106,-86)
	var vip := bool(_state.get("vip_active", false))
	var header := _t("hud.deliveryTarget")
	var header_col := CounterStyle.BLUE
	if vip:
		header = _t("hud.vipOrder").replace("{points}", str(int(_state.get("vip_bonus", FeelConfig.VIP_BONUS_POINTS))))
		header_col = CounterStyle.RED
	draw_string(f_disp, Vector2(-84.0, -40.0), header, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, header_col)
	if vip:
		CounterStyle.wobble_line(self, Vector2(-84.0, -31.0), Vector2(26.0, -31.5), Color(CounterStyle.RED, 0.85), 2.0, 0.8, 1.2)
	var dname := str(_state.get("delivery_name", ""))
	var fs_name := CounterStyle.fit_size(f_disp, dname, 170.0, 26, 17)
	draw_string(f_disp, Vector2(-84.0, -8.0), dname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name, CounterStyle.INK)

	# hand-drawn compass ring + ticks + arrow that turns with the player
	var comp := Vector2(-42.0, 36.0)
	CounterStyle.wobble_circle(self, comp, 25.5, Color(CounterStyle.INK, 0.5), 1.8, 0.7, 0.7)
	for i in 4:
		var dir := Vector2(0.0, -1.0).rotated(float(i) * PI * 0.5)
		draw_line(comp + dir * 29.5, comp + dir * 34.0, Color(CounterStyle.INK, 0.45), 2.0, true)
	var arrow_tex := CounterStyle.tex("arrow_hand")
	if arrow_tex != null:
		draw_set_transform(c + comp.rotated(rot), _arrow_angle + rot, Vector2.ONE)
		draw_texture_rect(arrow_tex, Rect2(-16.0, -19.5, 32.0, 39.0), false, CounterStyle.RED)
	draw_set_transform(c, rot, Vector2.ONE)

	# distance to the delivery, in metres (Hinglish key hud.meters)
	var ppos: Vector2 = _state.get("player_pos", Vector2.ZERO)
	var dpos: Vector2 = _state.get("delivery_pos", Vector2.ZERO)
	var meters := int(round(ppos.distance_to(dpos)))
	var dist_text := _t("hud.meters").replace("{n}", str(meters))
	CounterStyle.draw_text_centered(self, f_disp, dist_text, Vector2(43.0, 36.0), 23, CounterStyle.INK_SOFT)

	# handover progress brush line while handing momos over
	var dprog := float(_state.get("delivery_progress", 0.0))
	if dprog > 0.004:
		var fill_col := CounterStyle.RED if vip else CounterStyle.BLUE
		CounterStyle.draw_bar(self, Vector2(-84.0, 71.0), 168.0, 5.5, dprog, fill_col, Color(CounterStyle.INK, 0.14))


# ---------------------------------------------------------------------------
# Minimap (counter-style "Naksha") & nitro boost HUD
# ---------------------------------------------------------------------------

func _minimap_center(w: float) -> Vector2:
	return Vector2(w - HUD_MARGIN - 86.0, 388.0)


func _draw_map_dashes(a: Vector2, b: Vector2, color: Color, width: float = 1.6, dash: float = 3.0, gap: float = 2.6) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return
	var dir := delta / length
	var t := 0.0
	while t < length:
		var t1 := minf(t + dash, length)
		draw_line(a + dir * t, a + dir * t1, color, width, true)
		t += dash + gap


func _draw_map_arrow(center: Vector2, yaw: float, arrow_size: float, fill: Color) -> void:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var pts := PackedVector2Array([
		center + fwd * arrow_size * 1.35,
		center - fwd * arrow_size * 0.85 - right * arrow_size * 0.85,
		center - fwd * arrow_size * 0.85 + right * arrow_size * 0.85,
	])
	draw_colored_polygon(pts, fill)
	draw_polyline(
		PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]),
		CounterStyle.CREAM_LIGHT,
		1.3,
		true
	)


func _draw_minimap(w: float) -> void:
	var c := _minimap_center(w)
	var rot := deg_to_rad(-0.9)
	_paper("paper_hud_map", c, rot)
	draw_set_transform(c, rot, Vector2.ONE)
	var f_disp := CounterStyle.display_bold()
	draw_string(f_disp, Vector2(-73.0, -50.0), _t("hud.map"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CounterStyle.INK_SOFT)

	var half_x := maxf(float(_state.get("map_half_x", MapData.DRIVE_HALF_X)), 1.0)
	var half_z := maxf(float(_state.get("map_half_z", MapData.DRIVE_HALF_Z)), 1.0)
	var rect_w := 144.0
	var rect_h := 106.0
	var scale := minf(rect_w / (half_x * 2.0), rect_h / (half_z * 2.0))
	var center := Vector2(0.0, 16.0)
	var half_w := half_x * scale
	var half_h := half_z * scale

	# Road grid: wider main roads, lighter gullies.
	for row in MapData.ROAD_ROWS:
		var z: float = MapData.ZS[row]
		var width := MapData.road_width_z(z) * scale
		var gully := width < MapData.MAIN_ROAD_WIDTH * scale - 0.01
		var road_col := Color(CounterStyle.INK, 0.17 if gully else 0.25)
		draw_line(center + Vector2(-half_w, z * scale), center + Vector2(half_w, z * scale), road_col, width, true)
	for col in MapData.ROAD_COLS:
		var x: float = MapData.XS[col]
		var width := MapData.road_width_x(x) * scale
		var gully := width < MapData.MAIN_ROAD_WIDTH * scale - 0.01
		var road_col := Color(CounterStyle.INK, 0.17 if gully else 0.25)
		draw_line(center + Vector2(x * scale, -half_h), center + Vector2(x * scale, half_h), road_col, width, true)

	# Risky shortcuts: narrow brick gully and the flyover ramp.
	var risky_col := Color(CounterStyle.RED, 0.62)
	_draw_map_dashes(center + Vector2(-17.75, 4.6) * scale, center + Vector2(-17.75, 21.4) * scale, risky_col)
	_draw_map_dashes(center + Vector2(-51.0, -48.2) * scale, center + Vector2(-51.0, -29.8) * scale, risky_col)

	# Hand-drawn map frame.
	var tl := center + Vector2(-half_w, -half_h)
	var br := center + Vector2(half_w, half_h)
	var border := Color(CounterStyle.INK, 0.42)
	CounterStyle.wobble_line(self, tl, Vector2(br.x, tl.y), border, 1.5, 0.6, 0.4)
	CounterStyle.wobble_line(self, Vector2(br.x, tl.y), br, border, 1.5, 0.6, 1.3)
	CounterStyle.wobble_line(self, br, Vector2(tl.x, br.y), border, 1.5, 0.6, 2.1)
	CounterStyle.wobble_line(self, Vector2(tl.x, br.y), tl, border, 1.5, 0.6, 2.9)

	# Canisters: solid dot when active (red ring = risky lane), hollow ring while respawning.
	var canisters: Array = _state.get("canisters", [])
	for entry in canisters:
		if not (entry is Dictionary):
			continue
		var cdict := entry as Dictionary
		var cpos: Vector2 = cdict.get("pos", Vector2.ZERO)
		if absf(cpos.x) > half_x or absf(cpos.y) > half_z:
			continue
		var p := center + cpos * scale
		if bool(cdict.get("active", true)):
			if bool(cdict.get("risky", false)):
				draw_arc(p, 3.9, 0.0, TAU, 12, Color(CounterStyle.RED, 0.42), 1.3, true)
				draw_circle(p, 2.6, CounterStyle.RED)
			else:
				draw_circle(p, 2.5, MAP_CANISTER_COLOR)
		else:
			draw_arc(p, 2.4, 0.0, TAU, 10, Color(CounterStyle.INK, 0.28), 1.2, true)

	# Delivery target ring (red pulsing while VIP).
	var dp: Vector2 = _state.get("delivery_pos", Vector2.ZERO)
	if absf(dp.x) <= half_x and absf(dp.y) <= half_z:
		var dp_local := center + dp * scale
		var vip := bool(_state.get("vip_active", false))
		var dcol := CounterStyle.RED if vip else CounterStyle.BLUE
		var pulse := 1.0 + (0.14 * sin(_edge_time * 5.0) if vip else 0.0)
		CounterStyle.wobble_circle(self, dp_local, 5.8 * pulse, Color(dcol, 0.9), 2.0, 0.5, 0.8, 26)
		draw_circle(dp_local, 2.5, dcol)
		draw_circle(dp_local, 1.1, CounterStyle.CREAM_LIGHT)

	# Rival marker (blue arrow) and player marker (red arrow, always on top).
	var rpos: Vector2 = _state.get("rival_pos", Vector2.ZERO)
	if absf(rpos.x) <= half_x + 2.0 and absf(rpos.y) <= half_z + 2.0:
		var r_local := center + rpos * scale
		if bool(_state.get("rival_boost_active", false)):
			draw_arc(r_local, 8.0, 0.0, TAU, 14, Color(CounterStyle.BLUE, 0.55), 1.6, true)
		_draw_map_arrow(r_local, float(_state.get("rival_yaw", 0.0)), 4.4, CounterStyle.BLUE)

	var ppos: Vector2 = _state.get("player_pos", Vector2.ZERO)
	var p_clamped := Vector2(clampf(ppos.x, -half_x, half_x), clampf(ppos.y, -half_z, half_z))
	var p_local := center + p_clamped * scale
	if bool(_state.get("boost_active", false)):
		draw_arc(p_local, 8.6, 0.0, TAU, 14, Color(CounterStyle.RED, 0.5), 1.6, true)
	_draw_map_arrow(p_local, float(_state.get("player_yaw", 0.0)), 5.6, CounterStyle.RED)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_boost_meter() -> void:
	var c := Vector2(HUD_MARGIN + 112.0 + 75.0, 152.0)
	var rot := deg_to_rad(0.7)
	_paper("paper_hud_chip", c, rot)
	draw_set_transform(c, rot, Vector2.ONE)
	var f := CounterStyle.display_bold()
	var active := bool(_state.get("boost_active", false))
	var max_m := maxf(float(_state.get("boost_max", FeelConfig.BOOST_MAX)), 0.01)
	var meter := clampf(float(_state.get("boost_meter", 0.0)), 0.0, max_m)
	var ratio := meter / max_m
	var label_col := CounterStyle.RED if active else CounterStyle.INK
	draw_string(f, Vector2(-61.0, 6.5), _t("hud.boost"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, label_col)
	var bar_x := 1.0
	var bar_w := 59.0
	var track := Color(CounterStyle.INK, 0.15)
	var fill := CounterStyle.RED if active else MAP_CANISTER_COLOR
	CounterStyle.draw_bar(self, Vector2(bar_x, 0.0), bar_w, 7.5, ratio, fill, track)
	var tick_col := Color(CounterStyle.INK, 0.36)
	for n in [1, 2]:
		var frac := (FeelConfig.CANISTER_REFILL * float(n)) / max_m
		if frac < 0.97:
			var tx := bar_x + bar_w * frac
			draw_line(Vector2(tx, -5.2), Vector2(tx, 5.2), tick_col, 1.4, true)
	if active:
		var pulse := 0.5 + 0.5 * sin(_edge_time * 16.0)
		draw_rect(
			Rect2(Vector2(bar_x - 2.0, -5.75), Vector2(bar_w + 4.0, 11.5)),
			Color(CounterStyle.RED, 0.45 + 0.35 * pulse),
			false,
			1.6
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_boost_button() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c := _boost_button_pos()
	var active := bool(_state.get("boost_active", false))
	var hovered := _hover_boost and not _pressed_boost
	if hovered:
		c.y -= 2.0
	elif _pressed_boost:
		c.y += 1.5
	var max_m := maxf(float(_state.get("boost_max", FeelConfig.BOOST_MAX)), 0.01)
	var ratio := clampf(float(_state.get("boost_meter", 0.0)) / max_m, 0.0, 1.0)
	var has_meter := ratio > 0.005
	var lit := _pressed_boost or active
	var radius := BOOST_BTN_RADIUS
	draw_circle(c + Vector2(3.0, 4.0), radius + 1.0, Color(0.12, 0.09, 0.08, 0.22))
	var fill := CounterStyle.CREAM_LIGHT if has_meter else Color(CounterStyle.CREAM_LIGHT, 0.74)
	if lit:
		fill = CounterStyle.RED
	draw_circle(c, radius, fill)
	var ring_col := CounterStyle.RED if lit else (CounterStyle.INK if has_meter else Color(CounterStyle.INK, 0.45))
	CounterStyle.wobble_circle(self, c, radius, ring_col, 2.8, 1.1, _edge_time * 0.4 + 1.3)
	CounterStyle.wobble_circle(self, c, radius - 5.0, Color(ring_col, 0.32), 1.3, 0.7, -_edge_time * 0.3, 30)
	var f := CounterStyle.display_bold()
	var text_col := CounterStyle.CREAM_LIGHT if lit else (CounterStyle.INK if has_meter else Color(CounterStyle.INK, 0.45))
	CounterStyle.draw_text_centered(self, f, _t("touch.boost"), c + Vector2(0.0, -6.0), 19, text_col)
	var bar_w := 40.0
	var bar_track := Color(CounterStyle.CREAM_LIGHT, 0.38) if lit else Color(CounterStyle.INK, 0.15)
	var bar_fill := CounterStyle.CREAM_LIGHT if lit else MAP_CANISTER_COLOR
	CounterStyle.draw_bar(self, Vector2(c.x - bar_w * 0.5, c.y + 14.0), bar_w, 5.5, ratio, bar_fill, bar_track)


func _draw_prompt(w: float, h: float) -> void:
	var c := Vector2(w * 0.5, h - 16.0 - 29.0)
	_paper("paper_hud_prompt", c, deg_to_rad(-0.6))
	var text := str(_state.get("prompt", ""))
	var f := CounterStyle.display_bold()
	var fs := CounterStyle.fit_size(f, text, 414.0, 26, 18)
	CounterStyle.draw_text_centered(self, f, text, Vector2(0.0, -1.5), fs, CounterStyle.INK)


func _draw_restock_chip(w: float, h: float) -> void:
	var rp := float(_state.get("restock_progress", 0.0))
	if rp <= 0.004:
		return
	var c := Vector2(w * 0.5, h - 105.0)
	_paper("paper_hud_chip", c, deg_to_rad(0.8))
	var f := CounterStyle.display_bold()
	draw_string(f, Vector2(-61.0, 7.5), _t("hud.restockTitle"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CounterStyle.BLUE)
	CounterStyle.draw_bar(self, Vector2(8.0, -1.0), 52.0, 6.0, rp, CounterStyle.BLUE, Color(CounterStyle.INK, 0.16))


func _draw_controls(h: float) -> void:
	var c := Vector2(HUD_MARGIN + 138.0, h - 16.0 - 17.0)
	_paper("paper_hud_controls", c, deg_to_rad(0.5))
	var f := CounterStyle.body_bold()
	var fs := 13
	var items := [
		[_t("hud.kick"), float(_state.get("cooldown_kick", 0.0))],
		[_t("hud.throw"), float(_state.get("cooldown_throw", 0.0))],
		[_t("hud.horn"), float(_state.get("cooldown_horn", 0.0))],
	]
	var gap := 17.0
	var total := gap * float(items.size() - 1)
	for it in items:
		total += CounterStyle.text_w(f, str(it[0]), fs)
	var x := -total * 0.5
	for it in items:
		var text := str(it[0])
		var cd := clampf(float(it[1]), 0.0, 1.0)
		var tw := CounterStyle.text_w(f, text, fs)
		var cooling := cd > 0.03
		var col := Color(CounterStyle.INK, 0.42) if cooling else CounterStyle.INK
		draw_string(f, Vector2(x, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		var bar_y := 7.5
		draw_line(Vector2(x, bar_y), Vector2(x + tw, bar_y), Color(CounterStyle.INK, 0.15), 2.4, true)
		if cooling:
			var ready := 1.0 - cd
			if ready > 0.02:
				draw_line(Vector2(x, bar_y), Vector2(x + maxf(tw * ready, 2.0), bar_y), CounterStyle.RED, 2.8, true)
		else:
			draw_line(Vector2(x, bar_y), Vector2(x + tw, bar_y), Color(CounterStyle.INK, 0.65), 2.4, true)
		x += tw + gap


func _draw_pause_button() -> void:
	var c := _pause_pos()
	var hovered := _hover_pause and not _pressed_pause
	if hovered:
		c.y -= 2.0
	elif _pressed_pause:
		c.y += 1.5
	var rot := deg_to_rad(-1.5 + (0.8 if hovered else (-0.6 if _pressed_pause else 0.0)))
	_paper("paper_hud_pause", c, rot)
	var f := CounterStyle.display_bold()
	var col := CounterStyle.BLUE if _hover_pause else CounterStyle.INK
	CounterStyle.draw_text_centered(self, f, _t("hud.pause"), Vector2(0.0, -1.0), 20, col)


func _draw_toast(w: float) -> void:
	if _toast_age < 0.0 or _toast_text == "":
		return
	var appear := clampf(_toast_age / 0.14, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - appear, 3.0)
	var sc := lerpf(1.18, 1.0, eased)
	var alpha := clampf(_toast_age / 0.08, 0.0, 1.0)
	if _toast_age > TOAST_LIFE - 0.28:
		alpha = minf(alpha, clampf((TOAST_LIFE - _toast_age) / 0.28, 0.0, 1.0))
	var c := Vector2(w * 0.5, 172.0 + lerpf(-7.0, 0.0, eased))
	draw_set_transform(c, deg_to_rad(-1.2 + (1.0 - eased) * 2.2), Vector2(sc, sc))
	var ts := CounterStyle.tex_size("paper_hud_toast")
	draw_texture_rect(CounterStyle.tex("paper_hud_toast"), Rect2(-ts * 0.5, ts), false, Color(1.0, 1.0, 1.0, alpha))
	var f := CounterStyle.display_bold()
	var fs := CounterStyle.fit_size(f, _toast_text, 474.0, 26, 16)
	CounterStyle.draw_text_centered(self, f, _toast_text, Vector2(0.0, -1.0), fs, Color(CounterStyle.INK, alpha))


func _draw_banner(w: float, h: float) -> void:
	if _banner_age < 0.0 or _banner_text == "":
		return
	var in_t := clampf(_banner_age / 0.16, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - in_t, 3.0)
	var pop := lerpf(1.42, 1.0, eased)
	var alpha := 1.0
	if _banner_age > BANNER_LIFE - 0.22:
		alpha = clampf((BANNER_LIFE - _banner_age) / 0.22, 0.0, 1.0)
	var f := CounterStyle.display_bold()
	var fs := CounterStyle.fit_size(f, _banner_text, w * 0.58, 134, 60)
	var tw := CounterStyle.text_w(f, _banner_text, fs)
	var c := Vector2(w * 0.5, h * 0.48 - 12.0 * clampf(_banner_age / BANNER_LIFE, 0.0, 1.0))
	draw_set_transform(c, deg_to_rad(-4.5), Vector2(pop, pop))
	var base := Vector2(-tw * 0.5, fs * 0.30)
	var outer := int(fs * 0.17)
	var inner := int(fs * 0.09)
	draw_string_outline(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outer, Color(CounterStyle.CREAM_LIGHT, alpha))
	draw_string_outline(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, inner, Color(CounterStyle.INK, alpha))
	draw_string(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CounterStyle.RED, alpha))


func _draw_tutorial_skip() -> void:
	if not bool(_state.get("tutorial_active", false)):
		return
	var label := str(_state.get("tutorial_skip", ""))
	if label == "":
		return
	var c := _skip_pos()
	var hovered := _hover_skip and not _pressed_skip
	if hovered:
		c.y -= 1.5
	elif _pressed_skip:
		c.y += 1.0
	var rot := deg_to_rad(SKIP_ROT_DEG + (1.2 if hovered else (-0.8 if _pressed_skip else 0.0)))
	var ts := CounterStyle.tex_size("paper_hud_pause")
	var paper_scale := Vector2(1.36, 1.04)
	draw_set_transform(c, rot, paper_scale)
	draw_texture_rect(CounterStyle.tex("paper_hud_pause"), Rect2(-ts * 0.5, ts), false)
	draw_set_transform(c, rot, Vector2.ONE)
	var f := CounterStyle.body_bold()
	var fs := 16
	var col := CounterStyle.BLUE if hovered else (CounterStyle.RED if _pressed_skip else CounterStyle.INK)
	CounterStyle.draw_text_centered(self, f, label, Vector2(0.0, -1.0), fs, col)
	var tw := CounterStyle.text_w(f, label, fs)
	CounterStyle.wobble_line(self, Vector2(-tw * 0.5, 11.0), Vector2(tw * 0.5, 10.4), Color(col, 0.75), 1.7, 0.7, 1.3)


func _draw_tip_warning(w: float, h: float) -> void:
	var tw := clampf(float(_state.get("tip_warning", 0.0)), 0.0, 1.0)
	if tw <= 0.001:
		return
	var pulse := 0.5 + 0.5 * sin(_edge_time * FeelConfig.TIP_EDGE_PULSE_SPEED)
	var alpha := tw * lerpf(0.45, 1.0, pulse)
	var col := Color(CounterStyle.RED, alpha)
	var stroke := 4.5 + pulse * 2.5
	var inset := 8.0
	CounterStyle.wobble_line(self, Vector2(inset + 36.0, inset), Vector2(w - inset - 36.0, inset), col, stroke, 1.4, 0.2)
	CounterStyle.wobble_line(self, Vector2(w - inset, inset + 36.0), Vector2(w - inset, h - inset - 36.0), col, stroke, 1.4, 1.1)
	CounterStyle.wobble_line(self, Vector2(w - inset - 36.0, h - inset), Vector2(inset + 36.0, h - inset), col, stroke, 1.4, 2.0)
	CounterStyle.wobble_line(self, Vector2(inset, h - inset - 36.0), Vector2(inset, inset + 36.0), col, stroke, 1.4, 3.0)
	# hand-drawn corner slashes
	for corner in [
		Vector2(inset, inset),
		Vector2(w - inset, inset),
		Vector2(w - inset, h - inset),
		Vector2(inset, h - inset),
	]:
		var cx: float = corner.x
		var cy: float = corner.y
		var sx := 1.0 if cx < w * 0.5 else -1.0
		var sy := 1.0 if cy < h * 0.5 else -1.0
		draw_line(Vector2(cx + sx * 8.0, cy + sy * 8.0), Vector2(cx + sx * 30.0, cy + sy * 30.0), col, stroke, true)

	# Small taped edge tag on the left, like a warning slip stuck to the counter.
	draw_set_transform(Vector2(52.0, h * 0.57), -PI * 0.5, Vector2.ONE)
	var tex := CounterStyle.tex("paper_tag")
	var ts := CounterStyle.tex_size("paper_tag")
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	var f := CounterStyle.display_bold()
	var label := _t("hud.tipWarning")
	var fs := CounterStyle.fit_size(f, label, 128.0, 18, 11)
	CounterStyle.draw_text_centered(self, f, label, Vector2(0.0, -1.0), fs, CounterStyle.RED)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_float_texts(w: float) -> void:
	if _float_texts.is_empty():
		return
	var f := CounterStyle.display_bold()
	for entry in _float_texts:
		var age := float(entry.get("age", 0.0))
		var t := clampf(age / maxf(FeelConfig.FLOAT_TEXT_LIFE, 0.01), 0.0, 1.0)
		if t >= 1.0:
			continue
		var text := str(entry.get("text", ""))
		if text == "":
			continue
		var anchor := str(entry.get("anchor", "player"))
		# Keep floats in the open sky band beside each rider's slip so they do
		# not land on the comeback line, the order slip or the top toast.
		var base := Vector2(HUD_MARGIN + 338.0, 112.0)
		if anchor == "rival":
			base = Vector2(w - HUD_MARGIN - 338.0, 112.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.2)
		var pos := base + Vector2(
			float(entry.get("drift", 0.0)) * ease_t,
			-FeelConfig.FLOAT_TEXT_RISE * ease_t
		)
		var sc := 1.0
		if age < FeelConfig.FLOAT_TEXT_POP_TIME:
			var k := clampf(age / maxf(FeelConfig.FLOAT_TEXT_POP_TIME, 0.001), 0.0, 1.0)
			sc = lerpf(FeelConfig.FLOAT_TEXT_POP_SCALE, 1.0, 1.0 - pow(1.0 - k, 3.0))
		var alpha := 1.0
		if t > 0.72:
			alpha = clampf((1.0 - t) / 0.28, 0.0, 1.0)
		var fs := CounterStyle.fit_size(f, text, 168.0, FeelConfig.FLOAT_TEXT_FONT_SIZE, 18)
		var text_w := CounterStyle.text_w(f, text, fs)
		var asc := f.get_ascent(fs)
		var desc := f.get_descent(fs)
		var origin := Vector2(-text_w * 0.5, (asc - desc) * 0.5)
		var color_name := str(entry.get("color", "red"))
		var fill := CounterStyle.RED if color_name == "red" else CounterStyle.BLUE
		if color_name == "ink":
			fill = CounterStyle.INK
		draw_set_transform(pos, deg_to_rad(-2.5), Vector2(sc, sc))
		draw_string_outline(f, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, FeelConfig.FLOAT_TEXT_OUTLINE_OUTER, Color(CounterStyle.CREAM_LIGHT, alpha))
		draw_string_outline(f, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, FeelConfig.FLOAT_TEXT_OUTLINE_INNER, Color(CounterStyle.INK, alpha))
		draw_string(f, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(fill.r, fill.g, fill.b, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
