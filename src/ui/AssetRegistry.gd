class_name AssetRegistry
extends RefCounted

const UI_DIR: String = "res://assets/third_party/kenney-ui-pack/"
const ICON_DIR: String = "res://assets/third_party/kenney-board-game-icons/"
const SFX_UI_DIR: String = "res://assets/third_party/kenney-interface-sounds/"
const SFX_IMP_DIR: String = "res://assets/third_party/kenney-impact-sounds/"

const DEPT_ICON_FILES: Dictionary = {
	"AUDIT": "dept_audit.png",
	"COMPLY": "dept_comply.png",
	"SEC": "dept_sec.png",
	"PANTRY": "dept_pantry.png",
	"ARCHIVE": "dept_archive.png"
}

const HUD_ICON_FILES: Dictionary = {
	"day": "icon_day.png",
	"budget": "dept_audit.png",
	"rep": "icon_rep.png",
	"stamp": "icon_stamp.png",
	"impostor": "icon_impostor.png",
	"crisis": "icon_crisis.png",
	"boss_shield": "icon_boss_shield.png",
	"reroll": "icon_reroll.png"
}

const BUTTON_TEX_FILES: Dictionary = {
	"green": "button_green.png",
	"red": "button_red.png",
	"blue": "button_blue.png",
	"yellow": "button_yellow.png",
	"grey": "button_grey.png"
}

const SFX_PATHS: Dictionary = {
	"hire": SFX_UI_DIR + "hire.ogg",
	"stamp_hit": SFX_IMP_DIR + "stamp_hit.ogg",
	"stamp_miss": SFX_UI_DIR + "stamp_miss.ogg",
	"swap": SFX_UI_DIR + "swap.ogg",
	"tick": SFX_UI_DIR + "tick.ogg",
	"betrayal": SFX_UI_DIR + "betrayal.ogg",
	"victory": SFX_UI_DIR + "victory.ogg"
}

static var _tex_cache: Dictionary = {}
static var _sfx_cache: Dictionary = {}


static func get_dept_icon(dept: String) -> Texture2D:
	if not DEPT_ICON_FILES.has(dept):
		return null
	return _load_texture(ICON_DIR + String(DEPT_ICON_FILES[dept]))


static func get_hud_icon(key: String) -> Texture2D:
	if not HUD_ICON_FILES.has(key):
		return null
	return _load_texture(ICON_DIR + String(HUD_ICON_FILES[key]))


static func get_button_texture(color_key: String) -> Texture2D:
	if not BUTTON_TEX_FILES.has(color_key):
		return null
	return _load_texture(UI_DIR + String(BUTTON_TEX_FILES[color_key]))


static func get_sfx_stream(clip_name: String) -> AudioStream:
	if not SFX_PATHS.has(clip_name):
		return null
	var path: String = String(SFX_PATHS[clip_name])
	if _sfx_cache.has(path):
		return _sfx_cache[path] as AudioStream
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStream:
			_sfx_cache[path] = res
			return res as AudioStream
	return null


static func _load_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_tex_cache[path] = res
			return res as Texture2D
	return null
