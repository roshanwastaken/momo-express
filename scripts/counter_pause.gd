class_name CounterPause
extends Control
## Pause screen drawn as a hand-taped shop notice pinned over the dimmed street:
## a torn cream panel with kicker, title, description, a big red "continue" slip
## plus restart / main-menu paper buttons and a small Settings tag.
## Mouse, touch and keyboard (arrows / Tab / Enter / Space / Esc) all work.

signal resume_pressed
signal restart_pressed
signal menu_pressed
signal settings_pressed

const STAGE := Vector2(1152.0, 648.0)
const PANEL_CENTER := Vector2(576.0, 324.0)
const PANEL_ROT_DEG := -1.2
const PANEL_VISIBLE := Vector2(420.0, 340.0)

const RESUME_POS := Vector2(0.0, 8.0)
const RESUME_SCALE := 0.74
const RESUME_VISIBLE := Vector2(286.0, 84.0)
const RESUME_ROT_DEG := 1.4

const RESTART_POS := Vector2(-97.0, 84.0)
const MENU_POS := Vector2(97.0, 84.0)
const BTN_VISIBLE := Vector2(176.0, 46.0)
const BTN_HALF := Vector2(88.0, 23.0)
const RESTART_ROT_DEG := -1.6
const MENU_ROT_DEG := 1.2

const SETTINGS_POS := Vector2(0.0, 134.0)
const TAG_VISIBLE := Vector2(150.0, 42.0)
const TAG_HALF := Vector2(75.0, 21.0)
const SETTINGS_ROT_DEG := -1.8

const ITEM_ORDER: Array[String] = ["resume", "restart", "menu", "settings"]

var _strings: Dictionary = {}
var _focus_id := "resume"
var _pressed_id := ""
## Cleared while the Settings overlay sits above the pause screen.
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


func open() -> void:
	_focus_id = "resume"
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
	var resume_half := RESUME_VISIBLE * RESUME_SCALE * 0.5
	if _in_item(panel_pos, RESUME_POS, resume_half, RESUME_ROT_DEG):
		return "resume"
	if _in_item(panel_pos, RESTART_POS, BTN_HALF, RESTART_ROT_DEG):
		return "restart"
	if _in_item(panel_pos, MENU_POS, BTN_HALF, MENU_ROT_DEG):
		return "menu"
	if _in_item(panel_pos, SETTINGS_POS, TAG_HALF, SETTINGS_ROT_DEG):
		return "settings"
	return ""


func _gui_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit := _hit_item(_to_panel(mm.position - _stage_offset()))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit != "" else Control.CURSOR_ARROW
		if hit != "" and hit != _focus_id:
			_focus_id = hit
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var hit := _hit_item(_to_panel(mb.position - _stage_offset()))
		if mb.pressed:
			if hit != "":
				_pressed_id = hit
				_focus_id = hit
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
				if hit != "":
					_focus_id = hit
				queue_redraw()


func _on_mouse_exited() -> void:
	_pressed_id = ""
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
			resume_pressed.emit()
		elif code == KEY_RIGHT or code == KEY_DOWN or code == KEY_TAB:
			get_viewport().set_input_as_handled()
			_move_focus(1 if code != KEY_TAB or not key.shift_pressed else -1)
		elif code == KEY_LEFT or code == KEY_UP or code == KEY_BACKTAB:
			get_viewport().set_input_as_handled()
			_move_focus(-1)
		elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_pressed_id = ""
			_activate(_focus_id)


func _move_focus(dir: int) -> void:
	var idx := ITEM_ORDER.find(_focus_id)
	if idx < 0:
		idx = 0
	_focus_id = ITEM_ORDER[(idx + dir + ITEM_ORDER.size()) % ITEM_ORDER.size()]
	_pressed_id = ""
	queue_redraw()


func _activate(id: String) -> void:
	match id:
		"resume":
			resume_pressed.emit()
		"restart":
			restart_pressed.emit()
		"menu":
			menu_pressed.emit()
		"settings":
			settings_pressed.emit()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var st := _stage_offset()
	# Flat ink scrim over the frozen 3D street.
	draw_rect(Rect2(Vector2.ZERO, size), Color(CounterStyle.INK, 0.58), true)

	var panel_abs := PANEL_CENTER + st
	var prot := deg_to_rad(PANEL_ROT_DEG)
	var panel_ts := CounterStyle.tex_size("paper_panel")
	draw_set_transform(panel_abs, prot, Vector2.ONE)
	var panel_tex := CounterStyle.tex("paper_panel")
	if panel_tex != null:
		draw_texture_rect(panel_tex, Rect2(-panel_ts * 0.5, panel_ts), false)

	# strip of tape across the top edge, like a notice taped to the counter glass
	var tape := CounterStyle.tex("tape")
	if tape != null:
		var tsz := Vector2(86.0, 27.0)
		draw_set_transform(
			panel_abs + Vector2(0.0, -PANEL_VISIBLE.y * 0.5 + 2.0).rotated(prot),
			prot + deg_to_rad(-2.4),
			Vector2.ONE
		)
		draw_texture_rect(tape, Rect2(-tsz * 0.5, tsz), false)

	draw_set_transform(panel_abs, prot, Vector2.ONE)
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_medium()

	CounterStyle.draw_text_centered(self, f_disp, _t("pause.kicker"), Vector2(0.0, -136.0), 20, CounterStyle.RED)

	var title := _t("pause.title")
	var fs_title := CounterStyle.fit_size(f_disp, title, 340.0, 34, 22)
	CounterStyle.draw_text_centered(self, f_disp, title, Vector2(0.0, -101.0), fs_title, CounterStyle.INK)

	var desc := _t("pause.desc")
	var lines := CounterStyle.wrap_lines(f_body, desc, 15, 340.0)
	var n := mini(lines.size(), 3)
	for i in n:
		var y := -60.0 + (float(i) - float(n - 1) * 0.5) * 19.0
		CounterStyle.draw_text_centered(self, f_body, lines[i], Vector2(0.0, y), 15, CounterStyle.INK_SOFT)

	CounterStyle.wobble_line(self, Vector2(-150.0, -33.0), Vector2(150.0, -33.6), Color(CounterStyle.INK, 0.28), 1.6, 0.9, 0.5)

	_draw_resume(panel_abs, prot)
	_draw_secondary(panel_abs, prot, "restart", RESTART_POS, RESTART_ROT_DEG, _t("pause.restart"))
	_draw_secondary(panel_abs, prot, "menu", MENU_POS, MENU_ROT_DEG, _t("pause.quit"))
	_draw_settings_tag(panel_abs, prot)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_resume(panel_abs: Vector2, prot: float) -> void:
	var focused := _focus_id == "resume"
	var pressed := _pressed_id == "resume" and focused
	var lift := -2.2 if focused and not pressed else (1.6 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (RESUME_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(RESUME_ROT_DEG + rot_add)
	var tex := CounterStyle.tex("paper_play")
	var ts := CounterStyle.tex_size("paper_play") * RESUME_SCALE
	draw_set_transform(c, rot, Vector2.ONE)
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	var tape := CounterStyle.tex("tape")
	if tape != null:
		var tsz := Vector2(76.0, 26.0) * 0.85 * RESUME_SCALE
		draw_set_transform(c + (Vector2(10.0, -36.0) * RESUME_SCALE).rotated(rot), rot + deg_to_rad(-4.0), Vector2.ONE)
		draw_texture_rect(tape, Rect2(-tsz * 0.5, tsz), false)

	draw_set_transform(c, rot, Vector2.ONE)
	if focused:
		var fh := RESUME_VISIBLE * RESUME_SCALE * 0.5 - Vector2(4.0, 4.0)
		CounterStyle.draw_stamp_frame(self, fh, Color(CounterStyle.BLUE, 0.95), 0.4, 2.4)

	var f_disp := CounterStyle.display_bold()
	var label := _t("pause.resume")
	var fs := 27
	var arrow_w := 25.0
	var arrow_h := 31.0
	var gap := 8.0
	var max_text_w := RESUME_VISIBLE.x * RESUME_SCALE - 46.0 - arrow_w - gap
	fs = CounterStyle.fit_size(f_disp, label, max_text_w, fs, 16)
	var tw := CounterStyle.text_w(f_disp, label, fs)
	var total := tw + gap + arrow_w
	var start_x := -total * 0.5
	var col := CounterStyle.RED if not pressed else Color(CounterStyle.RED, 0.85)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(start_x + tw * 0.5, -1.0), fs, col)
	CounterStyle.wobble_line(self, Vector2(start_x - 2.0, fs * 0.55 - 1.0), Vector2(start_x + tw + 4.0, fs * 0.52 - 1.0), Color(CounterStyle.RED, 0.9), 2.6, 1.1, 0.6)
	var arrow_tex := CounterStyle.tex("arrow_hand")
	if arrow_tex != null:
		var ac := Vector2(start_x + tw + gap + arrow_w * 0.5 + (2.5 if focused and not pressed else 0.0), -1.0)
		draw_set_transform(c + ac.rotated(rot), rot + PI * 0.5, Vector2.ONE)
		draw_texture_rect(arrow_tex, Rect2(-arrow_w * 0.5, -arrow_h * 0.5, arrow_w, arrow_h), false, col)


func _draw_secondary(panel_abs: Vector2, prot: float, id: String, pos: Vector2, base_rot_deg: float, label: String) -> void:
	var focused := _focus_id == id
	var pressed := _pressed_id == id and focused
	var lift := -2.0 if focused and not pressed else (1.5 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (pos + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(base_rot_deg + rot_add)
	draw_set_transform(c, rot, Vector2.ONE)
	var tex := CounterStyle.tex("paper_button")
	var ts := CounterStyle.tex_size("paper_button")
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	if focused:
		CounterStyle.draw_stamp_frame(self, BTN_HALF - Vector2(4.0, 4.0), Color(CounterStyle.BLUE, 0.95), 1.1, 2.4)
	var f_disp := CounterStyle.display_bold()
	var fs := CounterStyle.fit_size(f_disp, label, 136.0, 24, 15)
	var col := CounterStyle.BLUE if focused and not pressed else (CounterStyle.INK if not pressed else CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(0.0, -1.0), fs, col)


func _draw_settings_tag(panel_abs: Vector2, prot: float) -> void:
	var id := "settings"
	var focused := _focus_id == id
	var pressed := _pressed_id == id and focused
	var lift := -1.6 if focused and not pressed else (1.4 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (SETTINGS_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(SETTINGS_ROT_DEG + rot_add)
	draw_set_transform(c, rot, Vector2.ONE)
	var tex := CounterStyle.tex("paper_tag")
	var ts := CounterStyle.tex_size("paper_tag")
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	if focused:
		CounterStyle.draw_stamp_frame(self, TAG_HALF - Vector2(4.0, 4.0), Color(CounterStyle.BLUE, 0.95), 2.3, 2.2)
	var f_disp := CounterStyle.display_bold()
	var label := _t("menu.settings")
	var fs := CounterStyle.fit_size(f_disp, label, 118.0, 22, 15)
	var col := CounterStyle.BLUE if focused and not pressed else (CounterStyle.INK if not pressed else CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(0.0, -1.0), fs, col)
