class_name UserPrefs
extends RefCounted

const SCHEMA_VERSION: int = 1
const DEFAULT_PATH: String = "user://user_prefs_v1.json"
const LOCALES: Array[String] = ["zh_CN", "en", "ja"]

var locale: String = "zh_CN"
var muted: bool = false
var tutorial_dismissed: bool = false


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"locale": locale if LOCALES.has(locale) else "zh_CN",
		"muted": muted,
		"tutorial_dismissed": tutorial_dismissed,
	}


func from_dict(raw: Dictionary) -> bool:
	if int(raw.get("schema_version", 0)) != SCHEMA_VERSION:
		return false
	var loc: String = String(raw.get("locale", "zh_CN"))
	locale = loc if LOCALES.has(loc) else "zh_CN"
	muted = bool(raw.get("muted", false))
	tutorial_dismissed = bool(raw.get("tutorial_dismissed", false))
	return true


func save_to_file(path: String = DEFAULT_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func load_from_file(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	return from_dict(parsed as Dictionary) if parsed is Dictionary else false
