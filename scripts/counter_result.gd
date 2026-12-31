class_name CounterResult
extends Control
## Result screen drawn as a torn paper receipt taped over the dimmed street:
## outcome kicker + title, score rubber stamps (red for you, blue for rival),
## a two-column stats table, and "play again" / "main menu" paper buttons.
## Mouse, touch and keyboard (left/right / Tab / Enter / Space) all work.

signal play_again_pressed
signal menu_pressed

const STAGE := Vector2(1152.0, 648.0)
const PANEL_CENTER := Vector2(576.0, 324.0)
const PANEL_ROT_DEG := -0.8
const PANEL_VISIBLE := Vector2(540.0, 500.0)

const AGAIN_POS := Vector2(-104.0, 198.0)
const AGAIN_SCALE := 0.68
const AGAIN_VISIBLE := Vector2(286.0, 84.0)
const AGAIN_ROT_DEG := 1.4

const MENU_POS := Vector2(98.0, 198.0)
const BTN_VISIBLE := Vector2(176.0, 46.0)
const BTN_HALF := Vector2(88.0, 23.0)
const MENU_ROT_DEG := -1.2

const STAMP_X := 98.0
const STAMP_Y := -82.0
const STAMP_SCALE := 0.62

const ROW_START_Y := 32.0
const ROW_STEP := 22.0

var _strings: Dictionary = {}
var _result: Dictionary = {}
var _focus_id := "again"
var _pressed_id := ""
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


func show_result(result: Dictionary) -> void:
	_result = result
	_focus_id = "again"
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
	var again_half := AGAIN_VISIBLE * AGAIN_SCALE * 0.5
	if _in_item(panel_pos, AGAIN_POS, again_half, AGAIN_ROT_DEG):
		return "again"
	if _in_item(panel_pos, MENU_POS, BTN_HALF, MENU_ROT_DEG):
		return "menu"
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
		if code == KEY_LEFT or code == KEY_RIGHT or code == KEY_A or code == KEY_D or code == KEY_TAB or code == KEY_UP or code == KEY_DOWN or code == KEY_BACKTAB:
			get_viewport().set_input_as_handled()
			_focus_id = "menu" if _focus_id == "again" else "again"
			_pressed_id = ""
			queue_redraw()
		elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_pressed_id = ""
			_activate(_focus_id)


func _activate(id: String) -> void:
	if id == "again":
		play_again_pressed.emit()
	elif id == "menu":
		menu_pressed.emit()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if _result.is_empty():
		return
	var st := _stage_offset()
	draw_rect(Rect2(Vector2.ZERO, size), Color(CounterStyle.INK, 0.62), true)

	var panel_abs := PANEL_CENTER + st
	var prot := deg_to_rad(PANEL_ROT_DEG)
	var panel_tex := CounterStyle.tex("paper_receipt")
	var panel_ts := CounterStyle.tex_size("paper_receipt")
	draw_set_transform(panel_abs, prot, Vector2.ONE)
	if panel_tex != null:
		draw_texture_rect(panel_tex, Rect2(-panel_ts * 0.5, panel_ts), false)

	# two tape strips across the top corners
	var tape := CounterStyle.tex("tape")
	if tape != null:
		var top := -PANEL_VISIBLE.y * 0.5 + 4.0
		draw_set_transform(panel_abs + Vector2(-186.0, top).rotated(prot), prot + deg_to_rad(-7.0), Vector2.ONE)
		draw_texture_rect(tape, Rect2(-38.0, -12.0, 76.0, 24.0), false)
		draw_set_transform(panel_abs + Vector2(186.0, top).rotated(prot), prot + deg_to_rad(6.5), Vector2.ONE)
		draw_texture_rect(tape, Rect2(-33.0, -10.5, 66.0, 21.0), false)

	draw_set_transform(panel_abs, prot, Vector2.ONE)
	_draw_content(panel_abs, prot)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_content(panel_abs: Vector2, prot: float) -> void:
	var f_disp := CounterStyle.display_bold()
	var f_body := CounterStyle.body_semibold()
	var f_body_bold := CounterStyle.body_bold()
	var outcome := str(_result.get("outcome", "draw"))
	var pstats: Dictionary = _result.get("player", {})
	var rstats: Dictionary = _result.get("rival", {})
	var p_score := int(_result.get("player_score", pstats.get("score", 0)))
	var r_score := int(_result.get("rival_score", rstats.get("score", 0)))
	var p_name := _t("hud.you")
	var r_name := _t("hud.rival")

	# outcome kicker
	var kicker_key := "result.kickerDraw"
	if outcome == "win":
		kicker_key = "result.kickerWin"
	elif outcome == "lose":
		kicker_key = "result.kickerLose"
	var kicker := _t(kicker_key).replace("{player}", p_name)
	CounterStyle.draw_text_centered(self, f_disp, kicker, Vector2(0.0, -212.0), 21, CounterStyle.RED)

	# "Time up!" scrawled at the top-left corner
	var time_txt := _t("result.timeUp")
	draw_set_transform(panel_abs + Vector2(-202.0, -213.0).rotated(prot), prot + deg_to_rad(-5.0), Vector2.ONE)
	CounterStyle.draw_text_centered(self, f_disp, time_txt, Vector2.ZERO, 17, CounterStyle.RED)
	CounterStyle.wobble_line(self, Vector2(-32.0, 11.0), Vector2(32.0, 10.4), Color(CounterStyle.RED, 0.8), 1.6, 0.7, 1.2)
	draw_set_transform(panel_abs, prot, Vector2.ONE)

	# title
	var title := _t("result.title" + outcome.capitalize())
	var fs_title := CounterStyle.fit_size(f_disp, title, 470.0, 36, 24)
	CounterStyle.draw_text_centered(self, f_disp, title, Vector2(0.0, -176.0), fs_title, CounterStyle.INK)

	# compact score line
	var subtitle := _t("result.subtitle")
	subtitle = subtitle.replace("{player}", p_name)
	subtitle = subtitle.replace("{ps}", str(p_score))
	subtitle = subtitle.replace("{rs}", str(r_score))
	subtitle = subtitle.replace("{rival}", r_name)
	subtitle = subtitle.replace("{deliveries}", str(int(pstats.get("deliveries", 0))))
	var fs_sub := CounterStyle.fit_size(f_body, subtitle, 460.0, 15, 11)
	CounterStyle.draw_text_centered(self, f_body, subtitle, Vector2(0.0, -146.0), fs_sub, CounterStyle.INK_SOFT)

	CounterStyle.wobble_line(self, Vector2(-212.0, -128.0), Vector2(212.0, -128.6), Color(CounterStyle.INK, 0.3), 1.8, 1.0, 0.4)

	# rubber-stamped scores: red for you, blue for rival
	_draw_score_stamp(panel_abs + Vector2(-STAMP_X, STAMP_Y).rotated(prot), prot + deg_to_rad(-9.0), STAMP_SCALE, p_score, CounterStyle.RED)
	_draw_score_stamp(panel_abs + Vector2(STAMP_X, STAMP_Y).rotated(prot), prot + deg_to_rad(8.0), STAMP_SCALE, r_score, CounterStyle.BLUE)
	draw_set_transform(panel_abs, prot, Vector2.ONE)
	CounterStyle.draw_text_centered(self, f_body_bold, _t("result.score"), Vector2(0.0, STAMP_Y), 14, CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, _t("result.columnYou"), Vector2(-STAMP_X, -30.0), 23, CounterStyle.RED)
	CounterStyle.draw_text_centered(self, f_disp, _t("result.columnRival"), Vector2(STAMP_X, -30.0), 23, CounterStyle.BLUE)

	CounterStyle.wobble_line(self, Vector2(-212.0, -10.0), Vector2(212.0, -10.5), Color(CounterStyle.INK, 0.3), 1.8, 1.0, 1.6)

	# stats table
	CounterStyle.draw_text_left(self, f_body_bold, _t("result.stats"), Vector2(-212.0, 8.0), 13, CounterStyle.BLUE)
	CounterStyle.wobble_line(self, Vector2(-212.0, 20.0), Vector2(212.0, 19.6), Color(CounterStyle.INK, 0.16), 1.4, 0.8, 2.1)
	var rows := [
		["result.deliveries", "deliveries"],
		["result.kicks", "kicks"],
		["result.momosDropped", "steamers_lost"],
		["result.momoHits", "momo_hits"],
		["result.momoThrown", "throws"],
		["result.steamersLeft", ""],
	]
	for i in rows.size():
		var row: Array = rows[i]
		var y := ROW_START_Y + float(i) * ROW_STEP
		var label := _t(str(row[0]))
		var fs_row := CounterStyle.fit_size(f_body, label, 100.0, 16, 12)
		CounterStyle.draw_text_left(self, f_body, label, Vector2(-212.0, y), fs_row, CounterStyle.INK)
		var pv := 0
		var rv := 0
		if str(row[1]) == "":
			pv = int(_result.get("player_steamers", 0))
			rv = int(_result.get("rival_steamers", 0))
		else:
			pv = int(pstats.get(str(row[1]), 0))
			rv = int(rstats.get(str(row[1]), 0))
		CounterStyle.draw_text_centered(self, f_body_bold, str(pv), Vector2(-STAMP_X, y), 18, CounterStyle.INK)
		CounterStyle.draw_text_centered(self, f_body_bold, str(rv), Vector2(STAMP_X, y), 18, CounterStyle.INK)

	CounterStyle.wobble_line(self, Vector2(-212.0, 158.0), Vector2(212.0, 157.4), Color(CounterStyle.INK, 0.3), 1.8, 1.0, 2.8)

	_draw_again(panel_abs, prot)
	_draw_menu_btn(panel_abs, prot)


func _draw_score_stamp(center: Vector2, rot: float, scale: float, score: int, color: Color) -> void:
	draw_set_transform(center, rot, Vector2.ONE)
	var ring := CounterStyle.tex("stamp_ring")
	var d := 124.0 * scale
	if ring != null:
		draw_texture_rect(ring, Rect2(-d * 0.5, -d * 0.5, d, d), false, color)
	var f := CounterStyle.display_bold()
	var s := str(maxi(score, 0))
	var fs := int(round(64.0 * scale))
	var inner := 88.0 * scale
	while fs > 10 and CounterStyle.text_w(f, s, fs) > inner:
		fs -= 1
	CounterStyle.draw_text_centered(self, f, s, Vector2(0.0, -1.0), fs, color)


func _draw_again(panel_abs: Vector2, prot: float) -> void:
	var id := "again"
	var focused := _focus_id == id
	var pressed := _pressed_id == id and focused
	var lift := -2.2 if focused and not pressed else (1.8 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (AGAIN_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(AGAIN_ROT_DEG + rot_add)
	var tex := CounterStyle.tex("paper_play")
	var ts := CounterStyle.tex_size("paper_play") * AGAIN_SCALE
	draw_set_transform(c, rot, Vector2.ONE)
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	var tape := CounterStyle.tex("tape")
	if tape != null:
		var tsz := Vector2(76.0, 26.0) * 0.85 * AGAIN_SCALE
		draw_set_transform(c + (Vector2(10.0, -36.0) * AGAIN_SCALE).rotated(rot), rot + deg_to_rad(-4.0), Vector2.ONE)
		draw_texture_rect(tape, Rect2(-tsz * 0.5, tsz), false)

	draw_set_transform(c, rot, Vector2.ONE)
	if focused:
		var fh := AGAIN_VISIBLE * AGAIN_SCALE * 0.5 - Vector2(4.0, 4.0)
		CounterStyle.draw_stamp_frame(self, fh, Color(CounterStyle.BLUE, 0.95), 0.7, 2.4)

	var f_disp := CounterStyle.display_bold()
	var label := _t("button.playAgain")
	var arrow_w := 23.0
	var arrow_h := 29.0
	var gap := 7.0
	var max_text_w := AGAIN_VISIBLE.x * AGAIN_SCALE - 44.0 - arrow_w - gap
	var fs := CounterStyle.fit_size(f_disp, label, max_text_w, 28, 16)
	var tw := CounterStyle.text_w(f_disp, label, fs)
	var total := tw + gap + arrow_w
	var start_x := -total * 0.5
	var col := CounterStyle.RED if not pressed else Color(CounterStyle.RED, 0.85)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(start_x + tw * 0.5, -1.0), fs, col)
	CounterStyle.wobble_line(self, Vector2(start_x - 2.0, fs * 0.55 - 1.0), Vector2(start_x + tw + 4.0, fs * 0.52 - 1.0), Color(CounterStyle.RED, 0.9), 2.4, 1.0, 0.7)
	var arrow_tex := CounterStyle.tex("arrow_hand")
	if arrow_tex != null:
		var ac := Vector2(start_x + tw + gap + arrow_w * 0.5 + (2.5 if focused and not pressed else 0.0), -1.0)
		draw_set_transform(c + ac.rotated(rot), rot + PI * 0.5, Vector2.ONE)
		draw_texture_rect(arrow_tex, Rect2(-arrow_w * 0.5, -arrow_h * 0.5, arrow_w, arrow_h), false, col)


func _draw_menu_btn(panel_abs: Vector2, prot: float) -> void:
	var id := "menu"
	var focused := _focus_id == id
	var pressed := _pressed_id == id and focused
	var lift := -2.0 if focused and not pressed else (1.5 if pressed else 0.0)
	var rot_add := 0.8 if focused and not pressed else (0.5 if pressed else 0.0)
	var c := panel_abs + (MENU_POS + Vector2(0.0, lift)).rotated(prot)
	var rot := prot + deg_to_rad(MENU_ROT_DEG + rot_add)
	draw_set_transform(c, rot, Vector2.ONE)
	var tex := CounterStyle.tex("paper_button")
	var ts := CounterStyle.tex_size("paper_button")
	if tex != null:
		draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false)
	if focused:
		CounterStyle.draw_stamp_frame(self, BTN_HALF - Vector2(4.0, 4.0), Color(CounterStyle.BLUE, 0.95), 1.9, 2.4)
	var f_disp := CounterStyle.display_bold()
	var label := _t("button.mainMenu")
	var fs := CounterStyle.fit_size(f_disp, label, 136.0, 24, 15)
	var col := CounterStyle.BLUE if focused and not pressed else (CounterStyle.INK if not pressed else CounterStyle.INK_SOFT)
	CounterStyle.draw_text_centered(self, f_disp, label, Vector2(0.0, -1.0), fs, col)
