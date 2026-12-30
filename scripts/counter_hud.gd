class_name CounterHud
extends Control
## In-match HUD drawn like the momo counter's order rail: your slip and the
## rival's slip (rubber-stamped score + drawn steamers), a kitchen-timer clock
## at the top, the delivery order slip with a hand-drawn compass arrow, the
## prompt strip, cooldown key slip and the "Ruko" pause tag. Corners only,
## small enough to read while riding. All drawn in _draw(), no Godot theme.

signal pause_pressed

const HUD_MARGIN := 14.0
const TOAST_LIFE := 2.4
const BANNER_LIFE := 1.0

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

const YOU_VISIBLE := Vector2(256.0, 118.0)
const RIVAL_VISIBLE := Vector2(232.0, 108.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	resized.connect(queue_redraw)
	mouse_exited.connect(_on_mouse_exited)


func _t(key: String) -> String:
	return str(strings.get(key, key))


func reset_animations() -> void:
	_toast_text = ""
	_toast_age = -1.0
	_banner_text = ""
	_banner_age = -1.0
	_hover_pause = false
	_pressed_pause = false
	_has_state = false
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
	queue_redraw()


# ---------------------------------------------------------------------------
# Input: only the little "Ruko" slip is clickable / touchable
# ---------------------------------------------------------------------------

func _pause_pos() -> Vector2:
	return Vector2(HUD_MARGIN + 43.0, 152.0)


func _pause_hit(pos: Vector2) -> bool:
	var d := pos - _pause_pos()
	return absf(d.x) <= 44.0 and absf(d.y) <= 19.0


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _has_state:
		return
	if event is InputEventMouseMotion:
		var hovered := _pause_hit((event as InputEventMouseMotion).position)
		if hovered != _hover_pause:
			_hover_pause = hovered
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var inside := _pause_hit(mb.position)
		if mb.pressed:
			if inside:
				_pressed_pause = true
				accept_event()
				queue_redraw()
			elif _hover_pause:
				_hover_pause = false
				queue_redraw()
		else:
			var was := _pressed_pause
			_pressed_pause = false
			if was and inside:
				accept_event()
				pause_pressed.emit()
			queue_redraw()


func _on_mouse_exited() -> void:
	_hover_pause = false
	_pressed_pause = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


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
	_draw_prompt(w, h)
	_draw_restock_chip(w, h)
	_draw_controls(h)
	_draw_pause_button()
	_draw_toast(w)
	_draw_banner(w, h)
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
	draw_string(f_disp, Vector2(-84.0, -40.0), _t("hud.deliveryTarget"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CounterStyle.BLUE)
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
		CounterStyle.draw_bar(self, Vector2(-84.0, 71.0), 168.0, 5.5, dprog, CounterStyle.BLUE, Color(CounterStyle.INK, 0.14))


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
	var fs := CounterStyle.fit_size(f, _banner_text, w * 0.72, 134, 60)
	var tw := CounterStyle.text_w(f, _banner_text, fs)
	var c := Vector2(w * 0.5, h * 0.48 - 12.0 * clampf(_banner_age / BANNER_LIFE, 0.0, 1.0))
	draw_set_transform(c, deg_to_rad(-4.5), Vector2(pop, pop))
	var base := Vector2(-tw * 0.5, fs * 0.30)
	var outer := int(fs * 0.17)
	var inner := int(fs * 0.09)
	draw_string_outline(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outer, Color(CounterStyle.CREAM_LIGHT, alpha))
	draw_string_outline(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, inner, Color(CounterStyle.INK, alpha))
	draw_string(f, base, _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(CounterStyle.RED, alpha))
