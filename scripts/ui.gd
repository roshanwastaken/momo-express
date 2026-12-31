class_name GameUI
extends CanvasLayer
## UI shell for Momo Express, drawn as a momo-shop order counter in Hinglish
## (strings from data/hinglish.json). Hosts the custom-drawn menu, in-match
## HUD, pause notice, result receipt and a settings overlay that can open from
## the menu or the pause screen. No default Godot theme controls are used.

signal play_pressed
signal difficulty_selected(difficulty: String)
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal play_again_pressed
signal pause_pressed
signal sound_toggled(enabled: bool)
signal shake_toggled(enabled: bool)
signal tutorial_requested
signal tutorial_skip_pressed
signal settings_closed
## Emitted while the HUD touch boost button is held / released.
signal boost_held_changed(held: bool)

const BUNDLE_PATH := "res://data/hinglish.json"
const DIFFS: Array[String] = ["easy", "normal", "hard"]

var _strings: Dictionary = {}
var _root: Control
var _menu: CounterMenu
var _hud: CounterHud
var _pause: CounterPause
var _result: CounterResult
var _settings: CounterSettings

var _screen := "menu"
var _settings_open := false
var _difficulty := "normal"
var _sound_enabled := true
var _shake_enabled := true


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
	_menu.difficulty_selected.connect(_on_difficulty_requested)
	_menu.settings_pressed.connect(_open_settings)

	# --- HUD (order rail) ---
	_hud = CounterHud.new()
	_hud.name = "CounterHud"
	_hud.strings = _strings
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.visible = false
	_root.add_child(_hud)
	_hud.pause_pressed.connect(func() -> void: pause_pressed.emit())
	_hud.tutorial_skip_pressed.connect(func() -> void: tutorial_skip_pressed.emit())
	_hud.boost_held_changed.connect(func(held: bool) -> void: boost_held_changed.emit(held))

	# --- Pause (taped shop notice) ---
	_pause = CounterPause.new()
	_pause.name = "CounterPause"
	_pause.set_strings(_strings)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	_root.add_child(_pause)
	_pause.resume_pressed.connect(func() -> void: resume_pressed.emit())
	_pause.restart_pressed.connect(func() -> void: restart_pressed.emit())
	_pause.menu_pressed.connect(func() -> void: menu_pressed.emit())
	_pause.settings_pressed.connect(_open_settings)

	# --- Result (taped receipt) ---
	_result = CounterResult.new()
	_result.name = "CounterResult"
	_result.set_strings(_strings)
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.visible = false
	_root.add_child(_result)
	_result.play_again_pressed.connect(func() -> void: play_again_pressed.emit())
	_result.menu_pressed.connect(func() -> void: menu_pressed.emit())

	# --- Settings (modal slip over menu / pause) ---
	_settings = CounterSettings.new()
	_settings.name = "CounterSettings"
	_settings.set_strings(_strings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.visible = false
	_root.add_child(_settings)
	_settings.closed.connect(hide_settings)
	_settings.sound_changed.connect(_on_sound_requested)
	_settings.shake_changed.connect(_on_shake_requested)
	_settings.difficulty_selected.connect(_on_difficulty_requested)
	_settings.tutorial_requested.connect(_on_tutorial_requested)

	_apply_screen()


func _apply_screen() -> void:
	_menu.visible = _screen == "menu"
	_hud.visible = _screen == "hud"
	_pause.visible = _screen == "pause"
	_result.visible = _screen == "result"
	_settings.visible = _settings_open
	_menu.input_enabled = _screen == "menu" and not _settings_open
	_pause.input_enabled = _screen == "pause" and not _settings_open
	_result.input_enabled = _screen == "result" and not _settings_open
	_settings.input_enabled = _settings_open


# ---------------------------------------------------------------------------
# Screen API (contract kept stable from the original GameUI)
# ---------------------------------------------------------------------------

func show_menu(meta: Dictionary = {}) -> void:
	_difficulty = str(meta.get("difficulty", _difficulty))
	if not DIFFS.has(_difficulty):
		_difficulty = "normal"
	_screen = "menu"
	_settings_open = false
	_menu.show_menu({"difficulty": _difficulty})
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)
	_apply_screen()


func show_hud() -> void:
	_screen = "hud"
	_settings_open = false
	_hud.reset_animations()
	_apply_screen()


func show_pause() -> void:
	_screen = "pause"
	_settings_open = false
	_pause.open()
	_apply_screen()


func show_result(result: Dictionary) -> void:
	_screen = "result"
	_settings_open = false
	_result.show_result(result)
	_apply_screen()


func show_settings(meta: Dictionary = {}) -> void:
	if meta.has("sound_enabled"):
		_sound_enabled = bool(meta["sound_enabled"])
	if meta.has("difficulty") and DIFFS.has(str(meta["difficulty"])):
		_difficulty = str(meta["difficulty"])
	if meta.has("shake_enabled"):
		_shake_enabled = bool(meta["shake_enabled"])
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)
	_settings_open = true
	_settings.open()
	_apply_screen()


func hide_settings() -> void:
	if not _settings_open:
		return
	_settings_open = false
	_settings.visible = false
	_apply_screen()
	settings_closed.emit()


func is_settings_open() -> bool:
	return _settings_open


func set_difficulty(diff: String) -> void:
	if not DIFFS.has(diff):
		return
	_difficulty = diff
	_menu.set_difficulty(diff)
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)


func set_settings(sound_enabled: bool, difficulty: String, shake_enabled: bool = true) -> void:
	_sound_enabled = sound_enabled
	_shake_enabled = shake_enabled
	if DIFFS.has(difficulty):
		_difficulty = difficulty
	_menu.set_difficulty(_difficulty)
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)


func set_shake_enabled(enabled: bool) -> void:
	_shake_enabled = enabled
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)


func get_settings() -> Dictionary:
	return {
		"sound_enabled": _sound_enabled,
		"difficulty": _difficulty,
		"shake_enabled": _shake_enabled,
	}


func update_hud(state: Dictionary) -> void:
	if _hud != null:
		_hud.update_hud(state)


func show_toast(text: String) -> void:
	if _hud != null:
		_hud.show_toast(text)


func show_banner(text: String) -> void:
	if _hud != null:
		_hud.show_banner(text)


## Floating feedback near a rider's HUD slip. `anchor`: "player" or "rival";
## `color`: "red", "blue" or "ink".
func spawn_float_text(text: String, anchor: String, color: String = "red") -> void:
	if _hud != null:
		_hud.spawn_float_text(text, anchor, color)


## Release the touch boost hold on the HUD (pause / menu / finish / restart).
func clear_touch_boost() -> void:
	if _hud != null:
		_hud.clear_touch_boost()


# ---------------------------------------------------------------------------
# Screen signal plumbing
# ---------------------------------------------------------------------------

func _on_difficulty_requested(diff: String) -> void:
	if not DIFFS.has(diff):
		return
	_difficulty = diff
	_menu.set_difficulty(diff)
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)
	difficulty_selected.emit(diff)


func _on_sound_requested(enabled: bool) -> void:
	_sound_enabled = enabled
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)
	sound_toggled.emit(enabled)


func _on_shake_requested(enabled: bool) -> void:
	_shake_enabled = enabled
	_settings.set_state(_sound_enabled, _difficulty, _shake_enabled)
	shake_toggled.emit(enabled)


func _on_tutorial_requested() -> void:
	tutorial_requested.emit()


func _open_settings() -> void:
	show_settings()
