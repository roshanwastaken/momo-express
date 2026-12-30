class_name GameUI
extends CanvasLayer
## TEMPORARY bare placeholder UI used to verify the match wiring end to end.
## Will be replaced by the momo-counter UI.

signal play_pressed
signal difficulty_selected(difficulty: String)
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal play_again_pressed

const BUNDLE_PATH := "res://data/hinglish.json"

var _strings: Dictionary = {}
var _root: Control
var _menu_root: Control
var _hud_root: Control
var _pause_root: Control
var _result_root: Control

var _score_label: Label
var _timer_label: Label
var _delivery_label: Label
var _prompt_label: Label
var _toast_label: Label
var _banner_label: Label
var _toast_time := 0.0
var _banner_time := 0.0
var _difficulty_label: Label
var _result_label: Label
var _menu_meta := {"difficulty": "normal"}


func _ready() -> void:
	layer = 10
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLE_PATH))
	if parsed is Dictionary:
		_strings = (parsed as Dictionary).get("ui", {}) as Dictionary
	_build()


func _t(key: String) -> String:
	return str(_strings.get(key, key))


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# --- Placeholder menu ---
	_menu_root = ColorRect.new()
	(_menu_root as ColorRect).color = Color(0.08, 0.06, 0.14, 0.78)
	_root.add_child(_menu_root)
	_menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu_box := VBoxContainer.new()
	menu_box.position = Vector2(60, 80)
	_menu_root.add_child(menu_box)
	var title := Label.new()
	title.text = _t("app.title")
	title.add_theme_font_size_override("font_size", 56)
	menu_box.add_child(title)
	var tagline := Label.new()
	tagline.text = _t("brand.tagline")
	menu_box.add_child(tagline)
	var play_btn := Button.new()
	play_btn.text = _t("menu.playVsAiCta")
	play_btn.custom_minimum_size = Vector2(240, 56)
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	menu_box.add_child(play_btn)
	var diff_row := HBoxContainer.new()
	menu_box.add_child(diff_row)
	for diff in ["easy", "normal", "hard"]:
		var b := Button.new()
		b.text = _t("diff." + diff)
		var d: String = diff
		b.pressed.connect(func() -> void: difficulty_selected.emit(d))
		diff_row.add_child(b)
	_difficulty_label = Label.new()
	menu_box.add_child(_difficulty_label)

	# --- Placeholder HUD ---
	_hud_root = Control.new()
	_root.add_child(_hud_root)
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_score_label = Label.new()
	_score_label.position = Vector2(20, 16)
	_hud_root.add_child(_score_label)
	_timer_label = Label.new()
	_timer_label.position = Vector2(540, 16)
	_timer_label.add_theme_font_size_override("font_size", 32)
	_hud_root.add_child(_timer_label)
	_delivery_label = Label.new()
	_delivery_label.position = Vector2(860, 16)
	_hud_root.add_child(_delivery_label)
	_prompt_label = Label.new()
	_prompt_label.position = Vector2(440, 580)
	_hud_root.add_child(_prompt_label)
	_toast_label = Label.new()
	_toast_label.position = Vector2(420, 150)
	_hud_root.add_child(_toast_label)
	_banner_label = Label.new()
	_banner_label.position = Vector2(520, 250)
	_banner_label.add_theme_font_size_override("font_size", 80)
	_hud_root.add_child(_banner_label)

	# --- Placeholder pause ---
	_pause_root = ColorRect.new()
	(_pause_root as ColorRect).color = Color(0, 0, 0, 0.6)
	_root.add_child(_pause_root)
	_pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pause_box := VBoxContainer.new()
	pause_box.position = Vector2(480, 220)
	_pause_root.add_child(pause_box)
	var pause_title := Label.new()
	pause_title.text = _t("pause.title")
	pause_box.add_child(pause_title)
	for pair in [["pause.resume", "resume"], ["pause.restart", "restart"], ["pause.quit", "menu"]]:
		var pb := Button.new()
		pb.text = _t(str(pair[0]))
		var which: String = str(pair[1])
		pb.pressed.connect(func() -> void:
			if which == "resume":
				resume_pressed.emit()
			elif which == "restart":
				restart_pressed.emit()
			else:
				menu_pressed.emit()
		)
		pause_box.add_child(pb)

	# --- Placeholder result ---
	_result_root = ColorRect.new()
	(_result_root as ColorRect).color = Color(0, 0, 0, 0.65)
	_root.add_child(_result_root)
	_result_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var result_box := VBoxContainer.new()
	result_box.position = Vector2(420, 180)
	_result_root.add_child(result_box)
	_result_label = Label.new()
	_result_label.add_theme_font_size_override("font_size", 32)
	result_box.add_child(_result_label)
	var again := Button.new()
	again.text = _t("button.playAgain")
	again.pressed.connect(func() -> void: play_again_pressed.emit())
	result_box.add_child(again)
	var to_menu := Button.new()
	to_menu.text = _t("button.mainMenu")
	to_menu.pressed.connect(func() -> void: menu_pressed.emit())
	result_box.add_child(to_menu)

	_apply_screen()


func _apply_screen() -> void:
	_menu_root.visible = _screen == "menu"
	_hud_root.visible = _screen == "hud" or _screen == "pause"
	_pause_root.visible = _screen == "pause"
	_result_root.visible = _screen == "result"


var _screen := "menu"


func show_menu(meta: Dictionary = {}) -> void:
	_menu_meta = meta.duplicate()
	_screen = "menu"
	_difficulty_label.text = _t("difficulty") + ": " + _t("diff." + str(_menu_meta.get("difficulty", "normal")))
	_apply_screen()


func show_hud() -> void:
	_screen = "hud"
	_apply_screen()


func show_pause() -> void:
	_screen = "pause"
	_apply_screen()


func show_result(result: Dictionary) -> void:
	_screen = "result"
	var outcome := str(result.get("outcome", "draw"))
	_result_label.text = "%s  %d - %d\n%s" % [
		_t("result.title" + outcome.capitalize()),
		int(result.get("player_score", 0)),
		int(result.get("rival_score", 0)),
		_t("result.stats"),
	]
	_apply_screen()


func update_hud(state: Dictionary) -> void:
	if _score_label == null:
		return
	_score_label.text = "%s %d (%d/%d)   %s %d (%d/%d)" % [
		_t("hud.you"), int(state.get("player_score", 0)), int(state.get("player_steamers", 0)), int(state.get("max_steamers", 5)),
		_t("hud.rival"), int(state.get("rival_score", 0)), int(state.get("rival_steamers", 0)), int(state.get("max_steamers", 5)),
	]
	var t := int(state.get("time_left", 0))
	_timer_label.text = "%d:%02d" % [int(t / 60.0), t % 60]
	_delivery_label.text = _t("hud.deliveryTarget") + ": " + str(state.get("delivery_name", ""))
	_prompt_label.text = str(state.get("prompt", ""))


func show_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_time = 2.2


func show_banner(text: String) -> void:
	if _banner_label == null:
		return
	_banner_label.text = text
	_banner_time = 0.9


func _process(delta: float) -> void:
	if _toast_label != null:
		_toast_time = maxf(_toast_time - delta, 0.0)
		_toast_label.visible = _toast_time > 0.0
	if _banner_label != null:
		_banner_time = maxf(_banner_time - delta, 0.0)
		_banner_label.visible = _banner_time > 0.0
