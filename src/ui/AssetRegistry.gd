class_name AssetRegistry
extends RefCounted

const UI_DIR: String = "res://assets/third_party/kenney-ui-pack/"
const ICON_DIR: String = "res://assets/third_party/kenney-board-game-icons/"
const SFX_UI_DIR: String = "res://assets/third_party/kenney-interface-sounds/"
const SFX_IMP_DIR: String = "res://assets/third_party/kenney-impact-sounds/"
const KAYKIT_BOARD_DIR: String = "res://assets/third_party/kaykit-board-game-bits/"
const KAYKIT_FURN_DIR: String = "res://assets/third_party/kaykit-furniture-bits/"

const DEPT_COLORS: Dictionary = {
	"AUDIT": Color("#2563EB"), "COMPLY": Color("#C53030"), "SEC": Color("#16A34A"),
	"PANTRY": Color("#D97706"), "ARCHIVE": Color("#7C3AED"),
}
const MODEL_3D_PATHS: Dictionary = {
	"pawn": KAYKIT_BOARD_DIR + "pawn.glb", "tray": KAYKIT_BOARD_DIR + "tile_square.glb",
	"shield": KAYKIT_BOARD_DIR + "shield_token.glb", "mug": KAYKIT_FURN_DIR + "mug.glb",
	"lamp": KAYKIT_FURN_DIR + "desk_lamp.glb",
}
const DEPT_ICON_FILES: Dictionary = {
	"AUDIT": "dept_audit.png", "COMPLY": "dept_comply.png", "SEC": "dept_sec.png",
	"PANTRY": "dept_pantry.png", "ARCHIVE": "dept_archive.png",
}
const HUD_ICON_FILES: Dictionary = {
	"day": "icon_day.png", "budget": "dept_audit.png", "rep": "icon_rep.png",
	"stamp": "icon_stamp.png", "impostor": "icon_impostor.png", "crisis": "icon_crisis.png",
	"boss_shield": "icon_boss_shield.png", "reroll": "icon_reroll.png",
}
const BUTTON_TEX_FILES: Dictionary = {
	"green": "button_green.png", "red": "button_red.png", "blue": "button_blue.png",
	"yellow": "button_yellow.png", "grey": "button_grey.png",
}
const SFX_PATHS: Dictionary = {
	"hire": SFX_UI_DIR + "hire.ogg", "stamp_hit": SFX_IMP_DIR + "stamp_hit.ogg",
	"stamp_miss": SFX_UI_DIR + "stamp_miss.ogg", "swap": SFX_UI_DIR + "swap.ogg",
	"tick": SFX_UI_DIR + "tick.ogg", "betrayal": SFX_UI_DIR + "betrayal.ogg",
	"victory": SFX_UI_DIR + "victory.ogg",
}

static var _cache: Dictionary = {}


static func get_dept_color(dept: String) -> Color:
	return DEPT_COLORS[dept] as Color if DEPT_COLORS.has(dept) else Color("#475569")


static func get_3d_model_scene(key: String) -> PackedScene:
	return _load_cached(String(MODEL_3D_PATHS.get(key, ""))) as PackedScene


static func get_dept_icon(dept: String) -> Texture2D:
	return _load_cached(ICON_DIR + String(DEPT_ICON_FILES[dept])) as Texture2D if DEPT_ICON_FILES.has(dept) else null


static func get_hud_icon(key: String) -> Texture2D:
	return _load_cached(ICON_DIR + String(HUD_ICON_FILES[key])) as Texture2D if HUD_ICON_FILES.has(key) else null


static func get_button_texture(color_key: String) -> Texture2D:
	return _load_cached(UI_DIR + String(BUTTON_TEX_FILES[color_key])) as Texture2D if BUTTON_TEX_FILES.has(color_key) else null


static func get_sfx_stream(clip_name: String) -> AudioStream:
	return _load_cached(String(SFX_PATHS.get(clip_name, ""))) as AudioStream


static func _load_cached(path: String) -> Resource:
	if path == "":
		return null
	if _cache.has(path):
		return _cache[path] as Resource
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res != null:
			_cache[path] = res
			return res
	return null
