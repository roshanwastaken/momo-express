class_name CounterMenu
extends Control
## Main menu drawn as a momo-shop counter: painted tin signboard on a plaster
## wall, order slip with difficulty stamps, taped "Khelo" slip, steamer stack
## and a plate of momos on the wooden counter. Everything is custom drawn in
## _draw() with the hand-made art in assets/ui (no default Godot theme).

signal play_pressed
signal difficulty_selected(difficulty: String)
signal settings_pressed

const STAGE := Vector2(1152.0, 648.0)
const DIFFS: Array[String] = ["easy", "normal", "hard"]

# --- Layout (design pixels, stage is centred inside the real viewport) ---
const TIN_CENTER := Vector2(347.0, 140.0)
const TIN_ROT_DEG := -1.1
const TIN_VISIBLE := Vector2(590.0, 236.0)

const SLIP_CENTER := Vector2(299.0, 407.0)
const SLIP_ROT_DEG := -1.4
const SLIP_VISIBLE := Vector2(430.0, 318.0)

const CHOICE_X: Array[float] = [-129.0, 0.0, 129.0]
const CHOICE_Y := 59.0
const CHOICE_ROT_DEG: Array[float] = [-2.2, 1.3, -1.5]
const CHOICE_HALF := Vector2(58.0, 27.0)

const PLAY_CENTER := Vector2(270.0, 588.0)
const PLAY_ROT_DEG := 1.6
const PLAY_VISIBLE := Vector2(286.0, 84.0)

const HINT_CENTER := Vector2(492.0, 588.0)
const HINT_ROT_DEG := -3.2

const SETTINGS_CENTER := Vector2(1000.0, 588.0)
const SETTINGS_ROT_DEG := 2.4
const SETTINGS_HALF := Vector2(84.0, 32.0)

const STACK_CENTER := Vector2(930.0, 346.0)
const PLATE_CENTER := Vector2(704.0, 470.0)

const FEATURES: Array[Dictionary] = [
	{"tex": "paper_feat_a", "center": Vector2(958.0, 64.0), "rot": 2.0, "key": "menu.featClock"},
	{"tex": "paper_feat_b", "center": Vector2(1006.0, 120.0), "rot": -1.8, "key": "menu.featStack"},
	{"tex": "paper_feat_c", "center": Vector2(950.0, 176.0), "rot": 1.4, "key": "menu.featSpots"},
]

var _strings: Dictionary = {}
var _difficulty := "normal"
var _hover_id := ""
var _pressed_id := ""
## Cleared while a modal overlay (Settings) sits above the menu.
var input_enabled := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)
	mouse_exited.connect(_on_mouse_exited)


func set_strings(strings: Dictionary) -> void:
	_strings = strings
	if is_inside_tree():
		queue_redraw()


func _t(key: String) -> String:
	return str(_strings.get(key, key))


func show_menu(meta: Dictionary = {}) -> void:
	_difficulty = str(meta.get("difficulty", _difficulty))
	_hover_id = ""
	_pressed_id = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


func set_difficulty(diff: String) -> void:
	if not DIFFS.has(diff) or diff == _difficulty:
		return
	_difficulty = diff
	queue_redraw()


# ---------------------------------------------------------------------------
# Input (mouse + emulated touch, plain hit testing in stage coordinates)
# ---------------------------------------------------------------------------

func _stage_offset() -> Vector2:
	return Vector2((size.x - STAGE.x) * 0.5, (size.y - STAGE.y) * 0.5)


func _hit_test(stage_pos: Vector2) -> String:
	# Play slip
	var play_local := (stage_pos - PLAY_CENTER).rotated(-deg_to_rad(PLAY_ROT_DEG))
	if absf(play_local.x) <= PLAY_VISIBLE.x * 0.5 and absf(play_local.y) <= PLAY_VISIBLE.y * 0.5:
		return "play"
	# Order slip's settings tag
	var settings_local := (stage_pos - SETTINGS_CENTER).rotated(-deg_to_rad(SETTINGS_ROT_DEG))
	if absf(settings_local.x) <= SETTINGS_HALF.x and absf(settings_local.y) <= SETTINGS_HALF.y:
		return "settings"
	# Order slip's difficulty slips live in the slip's local frame
	var slip_local := (stage_pos - SLIP_CENTER).rotated(-deg_to_rad(SLIP_ROT_DEG))
	for i in DIFFS.size():
		var d := slip_local - Vector2(CHOICE_X[i], CHOICE_Y)
		if absf(d.x) <= CHOICE_HALF.x and absf(d.y) <= CHOICE_HALF.y:
			return DIFFS[i]
	return ""


func _set_hover(id: String) -> void:
	if id == _hover_id:
		return
	_hover_id = id
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_set_hover(_hit_test(mm.position - _stage_offset()))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var hit := _hit_test(mb.position - _stage_offset())
		if mb.pressed:
			_set_hover(hit)
			_pressed_id = hit
			if hit != "":
				accept_event()
			queue_redraw()
		else:
			var was := _pressed_id
			_pressed_id = ""
			_set_hover(hit)
			queue_redraw()
			if was != "" and was == hit:
				accept_event()
				_activate(was)


func _on_mouse_exited() -> void:
	if not input_enabled:
		return
	_pressed_id = ""
	_set_hover("")


func _cycle_difficulty(dir: int) -> void:
	var idx := DIFFS.find(_difficulty)
	if idx < 0:
		idx = 1
	var next: String = DIFFS[(idx + dir + DIFFS.size()) % DIFFS.size()]
	difficulty_selected.emit(next)


func _activate(id: String) -> void:
	if id == "play":
		play_pressed.emit()
	elif id == "settings":
		settings_pressed.emit()
	elif DIFFS.has(id):
		difficulty_selected.emit(id)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not input_enabled:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		var code := CounterStyle.key_code(key)
		if code == KEY_S:
			get_viewport().set_input_as_handled()
			settings_pressed.emit()
		elif code == KEY_LEFT or code == KEY_A:
			get_viewport().set_input_as_handled()
			_cycle_difficulty(-1)
		elif code == KEY_RIGHT or code == KEY_D:
			get_viewport().set_input_as_handled()
			_cycle_difficulty(1)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _paper(name: String, center: Vector2, rot: float, mod: Color = Color.WHITE) -> void:
	var ts := CounterStyle.tex_size(name)
	draw_set_transform(center, rot, Vector2.ONE)
	draw_texture_rect(CounterStyle.tex(name), Rect2(-ts * 0.5, ts), false, mod)


func _draw() -> void:
	var st := _stage_offset()

	# --- room: plaster wall + wooden counter along the bottom ---
	var wall := CounterStyle.tex("wall_plaster")
	if wall != null:
		draw_texture_rect(wall, Rect2(Vector2.ZERO, size), false)
	var wood := CounterStyle.tex("wood_counter")
	if wood != null:
		draw_texture_rect(wood, Rect2(-8.0, size.y - 214.0, size.x + 16.0, 222.0), false)

	_draw_features(st)
	_draw_tin_sign(st)
	_draw_counter_props(st)
	_draw_order_slip(st)
	_draw_play_slip(st)
	_draw_hint_tag(st)
	_draw_settings_slip(st)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_features(st: Vector2) -> void:
	var f_disp := CounterStyle.display_bold()
	var check_tex := CounterStyle.tex("stamp_check")
	var vis := CounterStyle.slip_size("paper_feat_a")
	for f in FEATURES:
		var center: Vector2 = (f["center"] as Vector2) + st
		_paper(str(f["tex"]), center, deg_to_rad(float(f["rot"])))
		if check_tex != null:
			draw_texture_rect(check_tex, Rect2(-vis.x * 0.5 + 10.0, -10.0, 24.0, 18.0), false, CounterStyle.RED)
		var text := _t(str(f["key"]))
		var fs := CounterStyle.fit_size(f_disp, text, 132.0, 18, 13)
		draw_string(f_disp, Vector2(-vis.x * 0.5 + 42.0, 6.5), text, HORIZONTAL_ALIGNMENT_CENTER, 136.0, fs, CounterStyle.INK)


func _draw_tin_sign(st: Vector2) -> void:
	var center := TIN_CENTER + st
	var rot := deg_to_rad(TIN_ROT_DEG)
	_paper("tin_sign", center, rot)
	var f_title := CounterStyle.display_bold()
	var title_size := 66
	var line := _t("app.title")
	var parts := line.split(" ", true, 1)
	var total_w := CounterStyle.text_w(f_title, line, title_size)
	var x0 := -total_w * 0.5
	var baseline := 8.0
	if parts.size() == 2:
		var w_first_space := CounterStyle.text_w(f_title, parts[0] + " ", title_size)
		draw_string(f_title, Vector2(x0, baseline), parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, CounterStyle.INK)
		draw_string(f_title, Vector2(x0 + w_first_space, baseline), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, CounterStyle.RED)
	else:
		draw_string(f_title, Vector2(x0, baseline), line, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, CounterStyle.INK)
	# tagline painted in blue inside the sign
	var tagline := _t("brand.tagline")
	draw_set_transform(center, rot, Vector2.ONE)
	CounterStyle.draw_text_centered(self, f_title, tagline, Vector2(0.0, 42.0), 21, CounterStyle.BLUE)
	# tiny hand-painted underline between title and tagline
	CounterStyle.wobble_line(self, Vector2(-118.0, 25.0), Vector2(118.0, 24.0), Color(CounterStyle.RED, 0.85), 2.6, 1.6, 0.9)


func _draw_counter_props(st: Vector2) -> void:
	# steamer stack sitting on the counter
	var stack_c := STACK_CENTER + st
	var stack_sz := CounterStyle.tex_size("steamer_stack_art")
	draw_set_transform(stack_c, deg_to_rad(-1.2), Vector2.ONE)
	draw_texture_rect(CounterStyle.tex("steamer_stack_art"), Rect2(-stack_sz * 0.5, stack_sz), false)
	# plate of momos in front, toward the middle
	var plate_c := PLATE_CENTER + st
	var plate_sz := CounterStyle.tex_size("plate_momos_art")
	draw_set_transform(plate_c, deg_to_rad(-1.0), Vector2.ONE)
	draw_texture_rect(CounterStyle.tex("plate_momos_art"), Rect2(-plate_sz * 0.5, plate_sz), false)


func _draw_order_slip(st: Vector2) -> void:
	var sc := SLIP_CENTER + st
	var slip_rot := deg_to_rad(SLIP_ROT_DEG)
	_paper("paper_main", sc, slip_rot)

	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_medium()
	var f_body_bold := CounterStyle.body_bold()
	var half := SLIP_VISIBLE * 0.5
	var left := -half.x

	# header: badge, name, description
	draw_string(f_disp, Vector2(left + 36.0, -half.y + 56.0), _t("menu.vsAiBadge"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CounterStyle.RED)
	var name := _t("menu.playVsAiName")
	var fs_name := CounterStyle.fit_size(f_disp, name, 356.0, 36, 26)
	draw_string(f_disp, Vector2(left + 34.0, -half.y + 96.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name, CounterStyle.INK)
	var desc_lines := CounterStyle.wrap_lines(f_body, _t("menu.playVsAiDesc"), 15, 356.0)
	var y := -half.y + 122.0
	for i in mini(desc_lines.size(), 2):
		draw_string(f_body, Vector2(left + 36.0, y), desc_lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CounterStyle.INK_SOFT)
		y += 21.0

	# hand-ruled divider
	CounterStyle.wobble_line(self, Vector2(left + 34.0, -2.0), Vector2(half.x - 34.0, -3.0), Color(CounterStyle.INK, 0.35), 1.6, 0.9, 0.5)

	# difficulty label + help
	draw_string(f_body_bold, Vector2(left + 36.0, 23.0), _t("difficulty"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CounterStyle.INK_SOFT)
	draw_string(f_body, Vector2(left + 36.0, 117.0), _t("difficultyHelp"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CounterStyle.INK_SOFT)

	# difficulty slips (rubber-stamped paper buttons)
	var choice_tex := CounterStyle.tex("paper_choice")
	var choice_full := CounterStyle.tex_size("paper_choice")
	var check_tex := CounterStyle.tex("stamp_check")
	for i in DIFFS.size():
		var diff: String = DIFFS[i]
		var selected: bool = diff == _difficulty
		var hovered: bool = _hover_id == diff
		var pressed: bool = _pressed_id == diff and hovered
		var c_rot := deg_to_rad(CHOICE_ROT_DEG[i] + (-0.7 if selected else 0.0) + (0.9 if hovered and not pressed else 0.0) + (1.3 if pressed else 0.0))
		var c_off := Vector2(0.0, -2.0 if hovered and not pressed else (1.6 if pressed else 0.0))
		var local_c := Vector2(CHOICE_X[i], CHOICE_Y) + c_off
		var abs_c := sc + local_c.rotated(slip_rot)
		var child_rot := slip_rot + c_rot
		draw_set_transform(abs_c, child_rot, Vector2.ONE)
		draw_texture_rect(choice_tex, Rect2(-choice_full * 0.5, choice_full), false)
		var vis_half := CHOICE_HALF
		if selected:
			# blue rubber-stamp frame, slightly overshooting like a real stamp
			var frame := Color(CounterStyle.BLUE, 0.95)
			var fx := vis_half.x - 6.0
			var fy := vis_half.y - 5.5
			CounterStyle.wobble_line(self, Vector2(-fx - 2.0, -fy), Vector2(fx + 2.0, -fy - 0.5), frame, 2.4, 0.7, 0.3 + i)
			CounterStyle.wobble_line(self, Vector2(fx, -fy - 2.0), Vector2(fx + 0.5, fy + 2.0), frame, 2.4, 0.7, 1.7 + i)
			CounterStyle.wobble_line(self, Vector2(fx + 2.0, fy), Vector2(-fx - 2.0, fy + 0.5), frame, 2.4, 0.7, 2.6 + i)
			CounterStyle.wobble_line(self, Vector2(-fx, fy + 2.0), Vector2(-fx - 0.5, -fy - 2.0), frame, 2.4, 0.7, 3.9 + i)
			if check_tex != null:
				draw_texture_rect(check_tex, Rect2(vis_half.x - 20.0, -vis_half.y - 2.0, 17.0, 13.0), false, CounterStyle.RED)
		elif hovered:
			# blue pencil underline for hover
			CounterStyle.wobble_line(self, Vector2(-30.0, vis_half.y - 4.0), Vector2(30.0, vis_half.y - 4.6), Color(CounterStyle.BLUE, 0.8), 2.2, 0.8, 0.8 + i)
		var label := _t("diff." + diff)
		var fs_c := CounterStyle.fit_size(f_disp, label, 88.0, 26, 18)
		var col := CounterStyle.BLUE if selected else (CounterStyle.INK if hovered else Color(CounterStyle.INK, 0.72))
		CounterStyle.draw_text_centered(self, f_disp, label, Vector2(-4.0, -1.5), fs_c, col)


func _draw_play_slip(st: Vector2) -> void:
	var hovered := _hover_id == "play"
	var pressed := _pressed_id == "play" and hovered
	var rot_add := 1.0 if hovered and not pressed else (0.5 if pressed else 0.0)
	var off := Vector2(0.0, -3.0 if hovered and not pressed else (2.6 if pressed else 0.0))
	var pc := PLAY_CENTER + st + off
	var prot := deg_to_rad(PLAY_ROT_DEG + rot_add)
	_paper("paper_play", pc, prot)

	# strip of tape holding it to the counter
	var tape := CounterStyle.tex("tape")
	if tape != null:
		var tape_sz := Vector2(76.0, 26.0) * 0.85
		draw_set_transform(pc + Vector2(10.0, -36.0).rotated(prot), prot + deg_to_rad(-4.0), Vector2.ONE)
		draw_texture_rect(tape, Rect2(-tape_sz * 0.5, tape_sz), false)
	draw_set_transform(pc, prot, Vector2.ONE)

	var f_p := CounterStyle.display_bold()
	var label := _t("button.play")
	var fs := 44
	var tw := CounterStyle.text_w(f_p, label, fs)
	var arrow_w := 34.0
	var arrow_h := 41.5
	var gap := 12.0
	var total := tw + gap + arrow_w
	var start_x := -total * 0.5
	var col := CounterStyle.RED if not pressed else Color(CounterStyle.RED, 0.85)
	draw_string(f_p, Vector2(start_x, 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	# brushed red underline
	CounterStyle.wobble_line(self, Vector2(start_x - 2.0, 23.0), Vector2(start_x + tw + 5.0, 22.0), Color(CounterStyle.RED, 0.9), 3.2, 1.3, 0.6)

	# hand-drawn arrow pointing forward (nudges right on hover)
	var arrow_tex := CounterStyle.tex("arrow_hand")
	if arrow_tex != null:
		var ac := Vector2(start_x + tw + gap + arrow_w * 0.5 + (3.5 if hovered and not pressed else 0.0), -1.0)
		draw_set_transform(pc + ac.rotated(prot), prot + PI * 0.5, Vector2.ONE)
		draw_texture_rect(arrow_tex, Rect2(-arrow_w * 0.5, -arrow_h * 0.5, arrow_w, arrow_h), false, col)


func _draw_hint_tag(st: Vector2) -> void:
	var c := HINT_CENTER + st
	_paper("paper_tag", c, deg_to_rad(HINT_ROT_DEG))
	var hint := _t("menu.startHint")
	var f_h := CounterStyle.display_bold()
	var fs := CounterStyle.fit_size(f_h, hint, 122.0, 20, 14)
	CounterStyle.draw_text_centered(self, f_h, hint, Vector2(0.0, -1.0), fs, CounterStyle.INK_SOFT)


func _draw_settings_slip(st: Vector2) -> void:
	var hovered := _hover_id == "settings"
	var pressed := _pressed_id == "settings" and hovered
	var off := Vector2(0.0, -2.0 if hovered and not pressed else (1.6 if pressed else 0.0))
	var rot_add := 0.8 if hovered and not pressed else (0.6 if pressed else 0.0)
	var c := SETTINGS_CENTER + st + off
	var rot := deg_to_rad(SETTINGS_ROT_DEG + rot_add)
	_paper("paper_tag", c, rot)
	var f := CounterStyle.display_bold()
	var label := _t("menu.settings")
	var fs := CounterStyle.fit_size(f, label, 132.0, 24, 16)
	var col := CounterStyle.BLUE if hovered else CounterStyle.INK
	CounterStyle.draw_text_centered(self, f, label, Vector2(0.0, -1.0), fs, col)
	if hovered:
		CounterStyle.wobble_line(self, Vector2(-44.0, 14.0), Vector2(44.0, 13.4), Color(CounterStyle.BLUE, 0.8), 2.0, 0.8, 1.1)
