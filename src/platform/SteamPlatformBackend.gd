class_name SteamPlatformBackend
extends PlatformBackend

const STEAM_SINGLETON_NAME: String = "Steam"

var _steam: Object = null
var _injected_mock: bool = false
var _initialized: bool = false

func _init(steam_override: Object = null) -> void:
	if steam_override != null:
		_steam = steam_override
		_injected_mock = true

func get_backend_id() -> String: return "steam"
func is_initialized() -> bool: return _initialized

func _resolve_singleton() -> Object:
	if _steam != null: return _steam
	if not OS.has_feature("web") and Engine.has_singleton(STEAM_SINGLETON_NAME):
		_steam = Engine.get_singleton(STEAM_SINGLETON_NAME)
	return _steam

func is_available() -> bool:
	return (not OS.has_feature("web") or _injected_mock) and _resolve_singleton() != null

func is_cloud_enabled() -> bool:
	if not _initialized or _steam == null: return false
	if not _steam.has_method("isCloudEnabledForAccount") or not _steam.has_method("isCloudEnabledForApp"): return false
	return bool(_steam.call("isCloudEnabledForAccount")) and bool(_steam.call("isCloudEnabledForApp"))

static func _eval_init_raw(raw: Variant, ok_codes: Array[int]) -> Dictionary:
	if raw is Dictionary:
		var st: int = int((raw as Dictionary).get("status", -1))
		var ok: bool = ok_codes.has(st)
		return {"ok": ok, "code": "OK" if ok else ("STEAM_STATUS_" + str(st))}
	if raw is bool:
		return {"ok": raw as bool, "code": "OK" if (raw as bool) else "STEAM_INIT_FALSE"}
	return {"ok": false, "code": "STEAM_INIT_FAILED"}

func initialize(app_id: int = 0) -> Dictionary:
	_initialized = false
	if OS.has_feature("web") and not _injected_mock:
		return {"ok": false, "backend": "steam", "code": "WEB_UNSUPPORTED"}
	var api: Object = _resolve_singleton()
	if api == null:
		return {"ok": false, "backend": "steam", "code": "STEAM_SINGLETON_MISSING"}
	var parsed: Dictionary = {"ok": false, "code": "STEAM_INIT_METHOD_MISSING"}
	if api.has_method("steamInitEx"):
		var raw: Variant = api.call("steamInitEx", app_id) if app_id > 0 else api.call("steamInitEx")
		parsed = _eval_init_raw(raw, [0])
	elif api.has_method("steamInit"):
		parsed = _eval_init_raw(api.call("steamInit"), [0, 1])
	_initialized = bool(parsed["ok"])
	if _initialized and api.has_method("requestCurrentStats"):
		api.call("requestCurrentStats")
	return {"ok": _initialized, "backend": "steam", "code": String(parsed["code"])}

func shutdown() -> void:
	if _initialized and _steam != null and _steam.has_method("steamShutdown"):
		_steam.call("steamShutdown")
	_initialized = false

func run_callbacks() -> void:
	if _initialized and _steam != null and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")

func _can_ach(method: String, api_name: String) -> bool:
	return _initialized and _steam != null and api_name.strip_edges() != "" and _steam.has_method(method)

func unlock_achievement(api_name: String) -> bool:
	return _can_ach("setAchievement", api_name) and bool(_steam.call("setAchievement", api_name.strip_edges()))

func is_achievement_unlocked(api_name: String) -> bool:
	if not _can_ach("getAchievement", api_name): return false
	var raw: Variant = _steam.call("getAchievement", api_name.strip_edges())
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		return bool(d.get("ret", false)) and bool(d.get("achieved", false))
	return raw is bool and (raw as bool)

func clear_achievement(api_name: String) -> bool:
	return _can_ach("clearAchievement", api_name) and bool(_steam.call("clearAchievement", api_name.strip_edges()))

func store_stats() -> bool:
	return _initialized and _steam != null and _steam.has_method("storeStats") and bool(_steam.call("storeStats"))

func _can_cloud(method: String, filename: String) -> bool:
	return is_cloud_enabled() and is_safe_filename(filename) and _steam.has_method(method)

func write_cloud_file(filename: String, data: PackedByteArray) -> bool:
	return _can_cloud("fileWrite", filename) and bool(_steam.call("fileWrite", filename.strip_edges(), data, data.size()))

func read_cloud_file(filename: String) -> PackedByteArray:
	if not _can_cloud("fileRead", filename): return PackedByteArray()
	var clean: String = filename.strip_edges()
	var sz: int = get_cloud_file_size(clean)
	if sz <= 0: return PackedByteArray()
	var raw: Variant = _steam.call("fileRead", clean, sz)
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		return d["buf"] as PackedByteArray if (bool(d.get("ret", false)) and d.get("buf", null) is PackedByteArray) else PackedByteArray()
	return raw as PackedByteArray if raw is PackedByteArray else PackedByteArray()

func cloud_file_exists(filename: String) -> bool:
	return _can_cloud("fileExists", filename) and bool(_steam.call("fileExists", filename.strip_edges()))

func delete_cloud_file(filename: String) -> bool:
	return _can_cloud("fileDelete", filename) and bool(_steam.call("fileDelete", filename.strip_edges()))

func get_cloud_file_size(filename: String) -> int:
	return maxi(0, int(_steam.call("getFileSize", filename.strip_edges()))) if _can_cloud("getFileSize", filename) else 0
