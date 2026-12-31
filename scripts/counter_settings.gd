class_name CounterSettings
extends Control
## Settings overlay drawn as a taped shop slip over whichever screen opened it:
## sound on/off, screen shake on/off, rival difficulty stamps, a replay-tutorial
## slip and a "Ho gaya" button. Mouse, touch and keyboard (Up/Down rows,
## Left/Right values, Enter/Space, Esc) all work.

signal closed
signal sound_changed(enabled: bool)
signal shake_changed(enabled: bool)
signal difficulty_selected(difficulty: String)
signal tutorial_requested

const STAGE := Vector2(1152.0, 648.0)
const PANEL_CENTER := Vector2(576.0, 324.0)
const PANEL_ROT_DEG := 1.1
const PANEL_VISIBLE := Vector2(420.0, 520.0)

const CHOICE_VISIBLE := Vector2(112.0, 48.0)
const CHOICE_HALF := Vector2(56.0, 24.0)
const DIFFS: Array[String] = ["easy", "normal", "hard"]
const DIFF_X: Array[float] = [-126.0, 0.0, 126.0]
const DIFF_Y := 56.0
const DIFF_SCALE := 0.86
const DIFF_ROT_DEG: Array[float] = [-1.8, 1.2, -1.4]

const SOUND_SCALE := 0.78
const SOUND_ON_POS := Vector2(42.0, -143.0)
const SOUND_OFF_POS := Vector2(140.0, -143.0)
const SOUND_ON_ROT_DEG := -1.5
const SOUND_OFF_ROT_DEG := 1.2
const SOUND_HALF := Vector2(46.0, 21.0)

const SHAKE_ON_POS := Vector2(42.0, -73.0)
const SHAKE_OFF_POS := Vector2(140.0, -73.0)
const SHAKE_ON_ROT_DEG := 1.4
const SHAKE_OFF_ROT_DEG := -1.3

const TUTORIAL_POS := Vector2(114.0, 126.0)
const TUTORIAL_SCALE := 0.78
const TUTORIAL_ROT_DEG := 1.2
const TUTORIAL_HALF := Vector2(72.0, 21.0)

const DONE_POS := Vector2(0.0, 212.0)
const DONE_ROT_DEG := -1.2
const DONE_SCALE := 0.94
const BTN_VISIBLE := Vector2(176.0, 46.0)
const BTN_HALF := Vector2(88.0, 23.0)

const ROW_COUNT := 5

var _strings: Dictionary = {}
var _sound_enabled := true
var _shake_enabled := true
var _difficulty := "normal"
var _focus_row := 0
var _keyboard_focus := false
var _hover_id := ""
var _pressed_id := ""
## Cleared while another modal sits above this overlay.
var input_enabled := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	resized.connect(queue_redraw)
	mouse_exited.connect(_on_mouse_exited)


func _t(key: String) -> String:
	return str(_strings.get(key, key))


func set_strings(strings: Dictionary) -> void:
	_strings = strings
	if is_inside_tree():
		queue_redraw()


func set_state(sound_enabled: bool, difficulty: String, shake_enabled: bool = true) -> void:
	_sound_enabled = sound_enabled
	_shake_enabled = shake_enabled
	if DIFFS.has(difficulty):
		_difficulty = difficulty
	if is_inside_tree():
		queue_redraw()


func open() -> void:
	_focus_row = 0
	_keyboard_focus = false
	_hover_id = ""
	_pressed_id = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _stage_offset() -> Vector2:
	return Vector2((size.x - STAGE.x) * 0.5, (size.y - STAGE.y) * 0.5)


func _to_panel(stage_pos: Vector2) -> Vector2:
	return (stage_pos - PANEL_CENTER).rotated(-deg_to_rad(PANEL_ROT_DEG))


func _in_item(panel_pos: Vector2, center: Vector2, half: Vector2, rot_deg: float) -> bool:
	var d := (panel_pos - center).rotated(-deg_to_rad(rot_deg))
	return absf(d.x) <= half.x and absf(d.y) <= half.y


func _hit_item(panel_pos: Vector2) -> String:
	if _in_item(panel_pos, SOUND_ON_POS, SOUND_HALF, SOUND_ON_ROT_DEG):
		return "sound_on"
	if _in_item(panel_pos, SOUND_OFF_POS, SOUND_HALF, SOUND_OFF_ROT_DEG):
		return "sound_off"
	if _in_item(panel_pos, SHAKE_ON_POS, SOUND_HALF, SHAKE_ON_ROT_DEG):
		return "shake_on"
	if _in_item(panel_pos, SHAKE_OFF_POS, SOUND_HALF, SHAKE_OFF_ROT_DEG):
		return "shake_off"
	var diff_half := CHOICE_VISIBLE * DIFF_SCALE * 0.5 + Vector2(2.0, 3.0)
	for i in DIFFS.size():
		var c := Vector2(DIFF_X[i], DIFF_Y)
		if _in_item(panel_pos, c, diff_half, DIFF_ROT_DEG[i]):
			return "diff_" + DIFFS[i]
	if _in_item(panel_pos, TUTORIAL_POS, TUTORIAL_HALF + Vector2(2.0, 3.0), TUTORIAL_ROT_DEG):
		return "tutorial"
	if _in_item(panel_pos, DONE_POS, BTN_HALF * DONE_SCALE + Vector2(2.0, 3.0), DONE_ROT_DEG):
		return "done"
	return ""


func _gui_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit := _hit_item(_to_panel(mm.position - _stage_offset()))
		_keyboard_focus = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit != "" else Control.CURSOR_ARROW
		if hit != _hover_id:
			_hover_id = hit
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var hit := _hit_item(_to_panel(mb.position - _stage_offset()))
		if mb.pressed:
			if hit != "":
				_pressed_id = hit
				_hover_id = hit
				_keyboard_focus = false
				accept_event()
				queue_redraw()
		else:
			var was := _pressed_id
			_pressed_id = ""
			if was != "" and was == hit:
				accept_event()
				queue_redraw()
				_activate(was)
			elif was != "" or hit != "":
				_hover_id = hit
				queue_redraw()


func _on_mouse_exited() -> void:
	_pressed_id = ""
	_hover_id = ""
	if is_inside_tree():
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not input_enabled:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		var code := CounterStyle.key_code(key)
		if code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
		elif code == KEY_UP or code == KEY_DOWN or code == KEY_TAB or code == KEY_BACKTAB:
			get_viewport().set_input_as_handled()
			_keyboard_focus = true
			_hover_id = ""
			_pressed_id = ""
			var dir := -1 if (code == KEY_UP or code == KEY_BACKTAB or (code == KEY_TAB and key.shift_pressed)) else 1
			_focus_row = (_focus_row + dir + ROW_COUNT) % ROW_COUNT
			queue_redraw()
		elif code == KEY_LEFT or code == KEY_RIGHT or code == KEY_A or code == KEY_D or code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_keyboard_focus = true
			_hover_id = ""
			_pressed_id = ""
			_keyboard_activate(code)
			queue_redraw()


func _keyboard_activate(code: int) -> void:
	var left := code == KEY_LEFT or code == KEY_A
	var right := code == KEY_RIGHT or code == KEY_D
	var confirm := code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE
	if _focus_row == 0:
		if left:
			_set_sound(true)
		elif right:
			_set_sound(false)
		elif confirm:
			_set_sound(not _sound_enabled)
	elif _focus_row == 1:
		if left:
			_set_shake(true)
		elif right:
			_set_shake(false)
		elif confirm:
			_set_shake(not _shake_enabled)
	elif _focus_row == 2:
		var idx := DIFFS.find(_difficulty)
		if idx < 0:
			idx = 1
		if left:
			_set_difficulty(DIFFS[(idx - 1 + DIFFS.size()) % DIFFS.size()])
		else:
			_set_difficulty(DIFFS[(idx + 1) % DIFFS.size()])
	elif _focus_row == 3:
		if confirm:
			_request_tutorial()
	elif _focus_row == 4:
		if confirm:
			closed.emit()


func _activate(id: String) -> void:
	if id == "sound_on":
		_set_sound(true)
	elif id == "sound_off":
		_set_sound(false)
	elif id == "shake_on":
		_set_shake(true)
	elif id == "shake_off":
		_set_shake(false)
	elif id.begins_with("diff_"):
		_set_difficulty(id.trim_prefix("diff_"))
	elif id == "tutorial":
		_request_tutorial()
	elif id == "done":
		closed.emit()


func _set_sound(value: bool) -> void:
	_focus_row = 0
	if value == _sound_enabled:
		return
	_sound_enabled = value
	sound_changed.emit(value)
	queue_redraw()


func _set_shake(value: bool) -> void:
	_focus_row = 1
	if value == _shake_enabled:
		return
	_shake_enabled = value
	shake_changed.emit(value)
	queue_redraw()


func _set_difficulty(diff: String) -> void:
	_focus_row = 2
	if not DIFFS.has(diff) or diff == _difficulty:
		return
	_difficulty = diff
	difficulty_selected.emit(diff)
	queue_redraw()


func _request_tutorial() -> void:
	_focus_row = 3
	tutorial_requested.emit()
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var st := _stage_offset()
	draw_rect(Rect2(Vector2.ZERO, size), Color(CounterStyle.INK, 0.52), true)

	var panel_abs := PANEL_CENTER + st
	var prot := deg_to_rad(PANEL_ROT_DEG)
	var panel_tex := CounterStyle.tex("paper_settings")
	var panel_ts := CounterStyle.tex_size("paper_settings")
	draw_set_transform(panel_abs, prot, Vector2.ONE)
	if panel_tex != null:
		draw_texture_rect(panel_tex, Rect2(-panel_ts * 0.5, panel_ts), false)

	var tape := CounterStyle.tex("tape")
	if tape != null:
		draw_set_transform(
			panel_abs + Vector2(0.0, -PANEL_VISIBLE.y * 0.5 + 2.0).rotated(prot),
			prot + deg_to_rad(-2.0),
			Vector2.ONE
		)
		draw_texture_rect(tape, Rect2(-42.0, -13.5, 84.0, 27.0), false)

	draw_set_transform(panel_abs, prot, Vector2.ONE)
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_medium()

	CounterStyle.draw_text_centered(self, f_disp, _t("settings.kicker"), Vector2(0.0, -228.0), 18, CounterStyle.RED)
	var title := _t("settings.title")
	var fs_title := CounterStyle.fit_size(f_disp, title, 320.0, 32, 22)
	CounterStyle.draw_text_centered(self, f_disp, title, Vector2(0.0, -198.0), fs_title, CounterStyle.INK)
	CounterStyle.wobble_line(self, Vector2(-162.0, -176.0), Vector2(162.0, -176.6), Color(CounterStyle.INK, 0.3), 1.6, 0.9, 0.6)

	# --- Sound row (focus 0) ---
	_draw_row_label("sound", "soundHelp", -149.0, -139.0, -130.0, 0, 172.0, 0.9)
	_draw_choice("sound_on", SOUND_ON_POS, SOUND_SCALE, SOUND_ON_ROT_DEG, _t("setting.on"), _sound_enabled, 0.0, panel_abs, prot)
	_draw_choice("sound_off", SOUND_OFF_POS, SOUND_SCALE, SOUND_OFF_ROT_DEG, _t("setting.off"), not _sound_enabled, 1.0, panel_abs, prot)
	CounterStyle.wobble_line(self, Vector2(-162.0, -110.0), Vector2(162.0, -110.6), Color(CounterStyle.INK, 0.3), 1.6, 0.9, 1.3)

	# --- Screen shake row (focus 1) ---
	_draw_row_label("shake", "shakeHelp", -79.0, -69.0, -60.0, 1, 172.0, 1.4)
	_draw_choice("shake_on", SHAKE_ON_POS, SOUND_SCALE, SHAKE_ON_ROT_DEG, _t("setting.on"), _shake_enabled, 2.0, panel_abs, prot)
	_draw_choice("shake_off", SHAKE_OFF_POS, SOUND_SCALE, SHAKE_OFF_ROT_DEG, _t("setting.off"), not _shake_enabled, 3.0, panel_abs, prot)
	CounterStyle.wobble_line(self, Vector2(-162.0, -40.0), Vector2(162.0, -40.6), Color(CounterStyle.INK, 0.3), 1.6, 0.9, 1.9)

	# --- Difficulty row (focus 2) ---
	_draw_row_label("difficulty", "difficultyHelp", -6.0, 4.0, 14.0, 2, 392.0, 2.1)
	for i in DIFFS.size():
		var diff: String = DIFFS[i]
		var c := Vector2(DIFF_X[i], DIFF_Y)
		_draw_choice("diff_" + diff, c, DIFF_SCALE, DIFF_ROT_DEG[i], _t("diff." + diff), diff == _difficulty, 4.0 + float(i), panel_abs, prot)
	CounterStyle.wobble_line(self, Vector2(-162.0, 94.0), Vector2(162.0, 93.4), Color(CounterStyle.INK, 0.3), 1.6, 0.9, 2.4)

	# --- Replay tutorial row (focus 3) ---
	_draw_row_label("tutorial.setting", "tutorial.settingHelp", 120.0, 130.0, 141.0, 3, 204.0, 2.8)
	_draw_tutorial_btn(panel_abs, prot)
	CounterStyle.wobble_line(self, Vector2(-162.0, 164.0), Vector2(162.0, 163.4), Color(CounterStyle.INK, 0.3), 1.6, 0.9, 3.1)

	# --- Close button (focus 4) ---
	_draw_done(panel_abs, prot)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_row_label(label_key: String, help_key: String, label_y: float, underline_y: float, help_y: float, row: int, help_width: float, phase: float) -> void:
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_medium()
	var label := _t(label_key)
	CounterStyle.draw_text_left(self, f_disp, label, Vector2(-182.0, label_y), 21, CounterStyle.INK)
	if _keyboard_focus and _focus_row == row:
		var tw := CounterStyle.text_w(f_disp, label, 21)
		CounterStyle.wobble_line(self, Vector2(-182.0, underline_y), Vector2(-182.0 + tw, underline_y - 0.6), Color(CounterStyle.BLUE, 0.9), 2.2, 0.8, phase)
	var help := _t(help_key)
	var fs_help := CounterStyle.fit_size(f_body, help, help_width, 12, 10)
	CounterStyle.draw_text_left(self, f_body, help, Vector2(-182.0, help_y), fs_help, CounterStyle.INK_SOFT)


func _draw_choice(id: String, pos: Vector2, scale: float, base_rot_deg: float, label: String, selected: bool, seed_i: float, panel_abs: Vector2, prot: float) -> void:
	var hovered := _hover_id == id
	var pressed := _pressed_id == id and hovered
	var lift := -2.0 if hovered and not pressed else (1.5 if pressed else 0.0)
	var rot_add := 0.8 if hovered and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (pos + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(base_rot_deg + rot_add)
	var vis := CHOICE_VISIBLE * scale
	var half := vis * 0.5
	var tex := CounterStyle.tex("paper_choice")
	var ts := CounterStyle.tex_size("paper_choice") * scale
	draw_set_transform(c, rot, Vector2.ONE)
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)

	var check_tex := CounterStyle.tex("stamp_check")
	if selected:
		CounterStyle.draw_stamp_frame(self, half - Vector2(5.0, 4.0), Color(CounterStyle.BLUE, 0.95), 0.3 + seed_i, 2.2)
		if check_tex != null:
			var cw := 15.0 * maxf(scale + 0.08, 0.86)
			var ch := 12.0 * maxf(scale + 0.08, 0.86)
			draw_texture_rect(check_tex, Rect2(half.x - cw + 1.0, -half.y - 1.0, cw, ch), false, CounterStyle.RED)
	elif hovered:
		CounterStyle.wobble_line(self, Vector2(-vis.x * 0.28, half.y - 4.0), Vector2(vis.x * 0.28, half.y - 4.6), Color(CounterStyle.BLUE, 0.8), 2.0, 0.7, 0.8 + seed_i)

	var f_disp := CounterStyle.display_bold()
	var max_fs := 24 if scale < 0.99 else 26
	var fs := CounterStyle.fit_size(f_disp, label, vis.x * 0.70, max_fs, 14)
	var col := CounterStyle.BLUE if selected else (CounterStyle.INK if hovered else Color(CounterStyle.INK, 0.72))
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(-3.0 if selected else 0.0, -1.5), fs, col)
	draw_set_transform(panel_abs, prot, Vector2.ONE)


func _draw_tutorial_btn(panel_abs: Vector2, prot: float) -> void:
	var id := "tutorial"
	var hovered := _hover_id == id
	var kb_focus := _keyboard_focus and _focus_row == 3
	var focused := hovered or kb_focus
	var pressed := _pressed_id == id and hovered
	var lift := -2.0 if focused and not pressed else (1.5 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (TUTORIAL_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(TUTORIAL_ROT_DEG + rot_add)
	var tex := CounterStyle.tex("paper_button")
	var ts := CounterStyle.tex_size("paper_button") * TUTORIAL_SCALE
	draw_set_transform(c, rot, Vector2.ONE)
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	var vis_half := BTN_VISIBLE * TUTORIAL_SCALE * 0.5
	if focused:
		CounterStyle.draw_stamp_frame(self, vis_half - Vector2(4.0, 4.0), Color(CounterStyle.BLUE, 0.95), 2.2, 2.2)
	var f_disp := CounterStyle.display_bold()
	var label := _t("tutorial.settingButton")
	var fs := CounterStyle.fit_size(f_disp, label, vis_half.x * 2.0 - 18.0, 21, 13)
	var col := CounterStyle.BLUE if focused and not pressed else (CounterStyle.INK if not pressed else CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(0.0, -1.0), fs, col)
	draw_set_transform(panel_abs, prot, Vector2.ONE)


func _draw_done(panel_abs: Vector2, prot: float) -> void:
	var hovered := _hover_id == "done"
	var kb_focus := _keyboard_focus and _focus_row == 4
	var focused := hovered or kb_focus
	var pressed := _pressed_id == "done" and hovered
	var lift := -2.0 if focused and not pressed else (1.5 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (DONE_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(DONE_ROT_DEG + rot_add)
	draw_set_transform(c, rot, Vector2.ONE)
	var tex := CounterStyle.tex("paper_button")
	var ts := CounterStyle.tex_size("paper_button") * DONE_SCALE
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	if focused:
		CounterStyle.draw_stamp_frame(self, BTN_HALF * DONE_SCALE - Vector2(4.0, 4.0), Color(CounterStyle.BLUE, 0.95), 1.4, 2.4)
	var f_disp := CounterStyle.display_bold()
	var label := _t("button.done")
	var fs := CounterStyle.fit_size(f_disp, label, 136.0, 24, 15)
	var col := CounterStyle.BLUE if focused and not pressed else (CounterStyle.INK if not pressed else CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(0.0, -1.0), fs, col)
	draw_set_transform(panel_abs, prot, Vector2.ONE)
