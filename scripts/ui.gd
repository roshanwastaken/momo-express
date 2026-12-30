class_name GameUI
extends CanvasLayer
## UI shell for Momo Express.
##
## Menu and in-match HUD use the hand-drawn "momo shop order counter" style
## (CounterMenu / CounterHud, Hinglish text from data/hinglish.json). Pause and
## result screens are still temporary plain placeholders until their counter
## design is built.

signal play_pressed
signal difficulty_selected(difficulty: String)
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal play_again_pressed
signal pause_pressed

const BUNDLE_PATH := "res://data/hinglish.json"

var _strings: Dictionary = {}
var _root: Control
var _menu: CounterMenu
var _hud: CounterHud
var _pause_root: Control
var _result_root: Control

var _screen := "menu"
var _result_label: Label


func _ready() -> void:
	layer = 10
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLE_PATH))
	if parsed is Dictionary:
		_strings = ((parsed as Dictionary).get("ui", {}) as Dictionary).duplicate()
	_build()


func _t(key: String) -> String:
	return str(_strings.get(key, key))


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- Menu (momo counter) ---
	_menu = CounterMenu.new()
	_menu.name = "CounterMenu"
	_menu.set_strings(_strings)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_menu)
	_menu.play_pressed.connect(func() -> void: play_pressed.emit())
	_menu.difficulty_selected.connect(func(diff: String) -> void: difficulty_selected.emit(diff))

	# --- HUD (order rail) ---
	_hud = CounterHud.new()
	_hud.name = "CounterHud"
	_hud.strings = _strings
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.visible = false
	_root.add_child(_hud)
	_hud.pause_pressed.connect(func() -> void: pause_pressed.emit())

	# --- TEMP placeholder pause (counter design comes next) ---
	_pause_root = ColorRect.new()
	(_pause_root as ColorRect).color = Color(0, 0, 0, 0.6)
	_root.add_child(_pause_root)
	_pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.visible = false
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

	# --- TEMP placeholder result (counter design comes next) ---
	_result_root = ColorRect.new()
	(_result_root as ColorRect).color = Color(0, 0, 0, 0.65)
	_root.add_child(_result_root)
	_result_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_root.visible = false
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
	_menu.visible = _screen == "menu"
	_hud.visible = _screen == "hud"
	_pause_root.visible = _screen == "pause"
	_result_root.visible = _screen == "result"


func show_menu(meta: Dictionary = {}) -> void:
	_screen = "menu"
	_menu.show_menu({"difficulty": str(meta.get("difficulty", "normal"))})
	_apply_screen()


func show_hud() -> void:
	_screen = "hud"
	_hud.reset_animations()
	_apply_screen()


func show_pause() -> void:
	_screen = "pause"
	_apply_screen()


func show_result(result: Dictionary) -> void:
	_screen = "result"
	_apply_screen()
	var outcome := str(result.get("outcome", "draw"))
	_result_label.text = "%s  %d - %d\n%s" % [
		_t("result.title" + outcome.capitalize()),
		int(result.get("player_score", 0)),
		int(result.get("rival_score", 0)),
		_t("result.stats"),
	]


func update_hud(state: Dictionary) -> void:
	if _hud != null:
		_hud.update_hud(state)


func show_toast(text: String) -> void:
	if _hud != null:
		_hud.show_toast(text)


func show_banner(text: String) -> void:
	if _hud != null:
		_hud.show_banner(text)
