class_name Fonts
extends RefCounted
## Cached OFL font loaders. Momo-counter UI: Kalam (hand-lettered display) and
## Mukta (readable body text). Baloo 2 stays for older 3D preview helpers.

static var _cache: Dictionary = {}


static func _load_font(path: String) -> Font:
	if _cache.has(path):
		return _cache[path]
	var res: Resource = load(path)
	var font: Font = res as Font
	if font == null:
		font = ThemeDB.fallback_font
	_cache[path] = font
	return font


static func kalam_bold() -> Font:
	return _load_font("res://assets/fonts/kalam-latin-700-normal.woff2")


static func kalam() -> Font:
	return _load_font("res://assets/fonts/kalam-latin-400-normal.woff2")


static func baloo_bold() -> Font:
	return _load_font("res://assets/fonts/baloo-2-latin-800-normal.woff2")


static func baloo() -> Font:
	return _load_font("res://assets/fonts/baloo-2-latin-700-normal.woff2")


static func mukta() -> Font:
	return _load_font("res://assets/fonts/mukta-latin-400-normal.woff2")


static func mukta_medium() -> Font:
	return _load_font("res://assets/fonts/mukta-latin-500-normal.woff2")


static func mukta_semibold() -> Font:
	return _load_font("res://assets/fonts/mukta-latin-600-normal.woff2")


static func mukta_bold() -> Font:
	return _load_font("res://assets/fonts/mukta-latin-700-normal.woff2")
