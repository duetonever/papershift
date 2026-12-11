class_name SteamPlatformBackend
extends PlatformBackend

## GodotSteam adapter with zero compile-time dependency on the Steam GDExtension.
## Uses dynamic Engine.get_singleton("Steam") lookup (or an injected mock Object for tests)
## so itch.io WebGL2 and standard Godot builds compile and run with zero errors.

const STEAM_SINGLETON_NAME: String = "Steam"

var _steam: Object = null
var _injected_mock: bool = false
var _initialized: bool = false
var _app_id: int = 0


func _init(steam_override: Object = null) -> void:
	if steam_override != null:
		_steam = steam_override
		_injected_mock = true


func get_backend_id() -> String:
	return "steam"


func _resolve_singleton() -> Object:
	if _steam != null:
		return _steam
	if OS.has_feature("web"):
		return null
	if Engine.has_singleton(STEAM_SINGLETON_NAME):
		_steam = Engine.get_singleton(STEAM_SINGLETON_NAME)
		return _steam
	return null


func is_available() -> bool:
	if OS.has_feature("web") and not _injected_mock:
		return false
	return _resolve_singleton() != null


func is_initialized() -> bool:
	return _initialized


func is_cloud_enabled() -> bool:
	if not _initialized or _steam == null:
		return false
	if not _steam.has_method("isCloudEnabledForAccount") or not _steam.has_method("isCloudEnabledForApp"):
		return false
	var acc_enabled: bool = bool(_steam.call("isCloudEnabledForAccount"))
	var app_enabled: bool = bool(_steam.call("isCloudEnabledForApp"))
	return acc_enabled and app_enabled


func initialize(app_id: int = 0) -> Dictionary:
	if OS.has_feature("web") and not _injected_mock:
		_initialized = false
		return {"ok": false, "backend": get_backend_id(), "code": "WEB_UNSUPPORTED"}

	var api: Object = _resolve_singleton()
	if api == null:
		_initialized = false
		return {"ok": false, "backend": get_backend_id(), "code": "STEAM_SINGLETON_MISSING"}

	_app_id = app_id
	var init_ok: bool = false
	var init_code: String = "STEAM_INIT_FAILED"

	if api.has_method("steamInitEx"):
		var raw: Variant = api.call("steamInitEx", app_id) if app_id > 0 else api.call("steamInitEx")
		if raw is Dictionary:
			var status_val: int = int((raw as Dictionary).get("status", -1))
			init_ok = status_val == 0
			init_code = "OK" if init_ok else ("STEAM_STATUS_" + str(status_val))
		elif raw is bool:
			init_ok = raw as bool
			init_code = "OK" if init_ok else "STEAM_INIT_FALSE"
	elif api.has_method("steamInit"):
		var raw_legacy: Variant = api.call("steamInit")
		if raw_legacy is Dictionary:
			var legacy_status: int = int((raw_legacy as Dictionary).get("status", -1))
			init_ok = legacy_status == 1 or legacy_status == 0
			init_code = "OK" if init_ok else ("STEAM_STATUS_" + str(legacy_status))
		elif raw_legacy is bool:
			init_ok = raw_legacy as bool
			init_code = "OK" if init_ok else "STEAM_INIT_FALSE"
	else:
		init_code = "STEAM_INIT_METHOD_MISSING"

	_initialized = init_ok
	if _initialized and api.has_method("requestCurrentStats"):
		api.call("requestCurrentStats")

	return {
		"ok": _initialized,
		"backend": get_backend_id(),
		"code": init_code
	}


func shutdown() -> void:
	if _initialized and _steam != null and _steam.has_method("steamShutdown"):
		_steam.call("steamShutdown")
	_initialized = false


func run_callbacks() -> void:
	if _initialized and _steam != null and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")


func unlock_achievement(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or _steam == null or key == "":
		return false
	if not _steam.has_method("setAchievement"):
		return false
	return bool(_steam.call("setAchievement", key))


func is_achievement_unlocked(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or _steam == null or key == "":
		return false
	if not _steam.has_method("getAchievement"):
		return false
	var raw: Variant = _steam.call("getAchievement", key)
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		return bool(d.get("ret", false)) and bool(d.get("achieved", false))
	if raw is bool:
		return raw as bool
	return false


func clear_achievement(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or _steam == null or key == "":
		return false
	if not _steam.has_method("clearAchievement"):
		return false
	return bool(_steam.call("clearAchievement", key))


func store_stats() -> bool:
	if not _initialized or _steam == null:
		return false
	if not _steam.has_method("storeStats"):
		return false
	return bool(_steam.call("storeStats"))


static func _is_safe_filename(filename: String) -> bool:
	var clean: String = filename.strip_edges()
	if clean == "" or clean == "." or clean.contains("..") or clean.contains("/") or clean.contains("\\"):
		return false
	return true


func write_cloud_file(filename: String, data: PackedByteArray) -> bool:
	if not is_cloud_enabled() or not _is_safe_filename(filename):
		return false
	if not _steam.has_method("fileWrite"):
		return false
	return bool(_steam.call("fileWrite", filename.strip_edges(), data, data.size()))


func read_cloud_file(filename: String) -> PackedByteArray:
	if not is_cloud_enabled() or not _is_safe_filename(filename):
		return PackedByteArray()
	if not _steam.has_method("fileRead"):
		return PackedByteArray()
	var clean: String = filename.strip_edges()
	var size: int = get_cloud_file_size(clean)
	if size <= 0:
		return PackedByteArray()
	var raw: Variant = _steam.call("fileRead", clean, size)
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if bool(d.get("ret", false)) and d.get("buf", null) is PackedByteArray:
			return d["buf"] as PackedByteArray
		return PackedByteArray()
	if raw is PackedByteArray:
		return raw as PackedByteArray
	return PackedByteArray()


func cloud_file_exists(filename: String) -> bool:
	if not is_cloud_enabled() or not _is_safe_filename(filename):
		return false
	if not _steam.has_method("fileExists"):
		return false
	return bool(_steam.call("fileExists", filename.strip_edges()))


func delete_cloud_file(filename: String) -> bool:
	if not is_cloud_enabled() or not _is_safe_filename(filename):
		return false
	if not _steam.has_method("fileDelete"):
		return false
	return bool(_steam.call("fileDelete", filename.strip_edges()))


func get_cloud_file_size(filename: String) -> int:
	if not is_cloud_enabled() or not _is_safe_filename(filename):
		return 0
	if not _steam.has_method("getFileSize"):
		return 0
	return maxi(0, int(_steam.call("getFileSize", filename.strip_edges())))
