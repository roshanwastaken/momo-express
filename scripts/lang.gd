class_name Lang
extends RefCounted
## Bilingual text lookup (Neplish = Nepali-flavoured English, Hinglish = Hindi-flavoured).
## Strings live in res://data/neplish.json and res://data/hinglish.json so they
## can be edited without touching code.

const LANGS := ["neplish", "hinglish"]
const FILES := {
	"neplish": "res://data/neplish.json",
	"hinglish": "res://data/hinglish.json",
}

static var _current := "neplish"
static var _bundles: Dictionary = {}


static func set_language(lang: String) -> void:
	if not LANGS.has(lang):
		lang = "neplish"
	_current = lang
	_bundle(lang)


static func language() -> String:
	return _current


static func language_label(lang: String) -> String:
	return t("lang." + lang)


static func _bundle(lang: String) -> Dictionary:
	if _bundles.has(lang):
		return _bundles[lang]
	var path: String = FILES.get(lang, FILES["neplish"])
	var parsed: Variant = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_bundles[lang] = parsed
	else:
		push_warning("Lang: could not load %s" % path)
		_bundles[lang] = {"ui": {}, "memes": {}}
	return _bundles[lang]


static func _active_ui() -> Dictionary:
	var b := _bundle(_current)
	return (b.get("ui", {}) as Dictionary)


static func has_key(key: String) -> bool:
	return _active_ui().has(key)


## UI string for `key`, with optional {placeholder} replacement.
static func t(key: String, vars: Dictionary = {}) -> String:
	var ui := _active_ui()
	var value: Variant = ui.get(key, key)
	var s := str(value)
	# Fall back to Neplish when a language bundle misses this key.
	if s == key and _current != "neplish":
		var nb := _bundle("neplish")
		s = str((nb.get("ui", {}) as Dictionary).get(key, key))
	return format_text(s, vars)


## Random meme line for `key` (kick, hit, horn, deliver, ...).
static func meme(key: String, vars: Dictionary = {}) -> String:
	var b := _bundle(_current)
	var memes: Dictionary = b.get("memes", {})
	var raw: Variant = memes.get(key, "")
	var line := ""
	if raw is Array:
		var lines := raw as Array
		if not lines.is_empty():
			line = str(lines[randi() % lines.size()])
	elif raw is String:
		line = raw
	if line == "":
		return ""
	return format_text(line, vars)


static func format_text(template: String, vars: Dictionary) -> String:
	var out := template
	for k in vars.keys():
		out = out.replace("{" + str(k) + "}", str(vars[k]))
	return out
