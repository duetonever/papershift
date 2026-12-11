class_name PlatformBridge
extends RefCounted

## High-level platform abstraction for Paper Shift: Impostor Desk.
## Decouples core game logic (MetaProfile, GameState) from Steamworks/GodotSteam
## so WebGL2 (itch.io), offline Desktop, and headless tests work with zero plugin dependencies.

const SAVE_SCHEMA_VERSION: int = 1
const CLOUD_RUN_SAVE_FILE: String = "save_v1.json"
const CLOUD_META_PROFILE_FILE: String = "meta_profile_v1.json"

## Canonical 1-to-1 mapping between data/achievements.json IDs and Steamworks API Names.
const ACHIEVEMENT_API_MAP: Dictionary = {
	"ach_first_impostor": "ACH_FIRST_IMPOSTOR",
	"ach_impostor_hunter_10": "ACH_IMPOSTOR_HUNTER_10",
	"ach_first_victory": "ACH_FIRST_VICTORY",
	"ach_flawless_victory": "ACH_FLAWLESS_VICTORY",
	"ach_tame_impostor": "ACH_TAME_IMPOSTOR",
	"ach_score_100": "ACH_SCORE_100",
	"ach_surplus_budget_50": "ACH_SURPLUS_BUDGET_50",
	"ach_endless_day_10": "ACH_ENDLESS_DAY_10",
	"ach_all_archetypes": "ACH_ALL_ARCHETYPES",
	"ach_clean_victory": "ACH_CLEAN_VICTORY"
}

var _backend: PlatformBackend = null
var _steam_backend: SteamPlatformBackend = null
var _local_backend: LocalPlatformBackend = null
var _last_init_result: Dictionary = {}


func _init(steam_backend: SteamPlatformBackend = null, local_backend: LocalPlatformBackend = null) -> void:
	_steam_backend = steam_backend if steam_backend != null else SteamPlatformBackend.new()
	_local_backend = local_backend if local_backend != null else LocalPlatformBackend.new()


func initialize(app_id: int = 0, force_local: bool = false) -> Dictionary:
	if not force_local and _steam_backend.is_available():
		var steam_res: Dictionary = _steam_backend.initialize(app_id)
		if bool(steam_res.get("ok", false)):
			_backend = _steam_backend
			_last_init_result = steam_res.duplicate(true)
			return _last_init_result

	var local_res: Dictionary = _local_backend.initialize(app_id)
	_backend = _local_backend
	_last_init_result = local_res.duplicate(true)
	if not force_local:
		_last_init_result["fallback_from_steam"] = true
	return _last_init_result


func shutdown() -> void:
	if _backend != null:
		_backend.shutdown()


func poll_callbacks() -> void:
	if _backend != null:
		_backend.run_callbacks()


func get_active_backend_id() -> String:
	if _backend == null:
		return "uninitialized"
	return _backend.get_backend_id()


func is_steam_active() -> bool:
	return _backend != null and _backend.get_backend_id() == "steam" and _backend.is_initialized()


func is_cloud_enabled() -> bool:
	return _backend != null and _backend.is_cloud_enabled()


func get_last_init_result() -> Dictionary:
	return _last_init_result.duplicate(true)


static func to_steam_api_name(ach_id: String) -> String:
	var clean: String = ach_id.strip_edges()
	if ACHIEVEMENT_API_MAP.has(clean):
		return String(ACHIEVEMENT_API_MAP[clean])
	return ""


static func is_valid_slot_name(slot_name: String) -> bool:
	var clean: String = slot_name.strip_edges()
	if clean == "" or clean == "." or clean.contains("..") or clean.contains("/") or clean.contains("\\"):
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[A-Za-z0-9_.-]+$")
	return regex.search(clean) != null


func unlock_achievement(ach_id: String, commit_immediately: bool = true) -> bool:
	if _backend == null or not _backend.is_initialized():
		return false
	var api_name: String = to_steam_api_name(ach_id)
	if api_name == "":
		return false
	if _backend.is_achievement_unlocked(api_name):
		return true
	var set_ok: bool = _backend.unlock_achievement(api_name)
	if not set_ok:
		return false
	if commit_immediately:
		return _backend.store_stats()
	return true


func is_achievement_unlocked(ach_id: String) -> bool:
	if _backend == null or not _backend.is_initialized():
		return false
	var api_name: String = to_steam_api_name(ach_id)
	if api_name == "":
		return false
	return _backend.is_achievement_unlocked(api_name)


func sync_achievements_from_profile(profile: MetaProfile) -> Dictionary:
	var synced: Array[String] = []
	var skipped: Array[String] = []
	var failed: Array[String] = []
	var stored: bool = false

	if _backend == null or not _backend.is_initialized() or profile == null:
		return {
			"ok": false,
			"synced": synced,
			"skipped": skipped,
			"failed": failed,
			"stored": false
		}

	for ach_id: String in profile.unlocked_achievements:
		var api_name: String = to_steam_api_name(ach_id)
		if api_name == "":
			failed.append(ach_id)
			continue
		if _backend.is_achievement_unlocked(api_name):
			skipped.append(ach_id)
			continue
		if _backend.unlock_achievement(api_name):
			synced.append(ach_id)
		else:
			failed.append(ach_id)

	if not synced.is_empty():
		stored = _backend.store_stats()

	return {
		"ok": failed.is_empty() and (synced.is_empty() or stored),
		"synced": synced,
		"skipped": skipped,
		"failed": failed,
		"stored": stored
	}


static func _write_local_text(local_path: String, text: String) -> bool:
	if local_path.strip_edges() == "":
		return false
	var file: FileAccess = FileAccess.open(local_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


static func _read_local_json(local_path: String) -> Dictionary:
	if local_path.strip_edges() == "" or not FileAccess.file_exists(local_path):
		return {}
	var file: FileAccess = FileAccess.open(local_path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	return _parse_schema_v1_json(text)


static func _parse_schema_v1_json(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return {}
	if not (parser.data is Dictionary):
		return {}
	var d: Dictionary = parser.data as Dictionary
	var ver_val: Variant = d.get("schema_version", 0)
	if not (ver_val is int or ver_val is float) or int(ver_val) != SAVE_SCHEMA_VERSION:
		return {}
	return d


func save_json_slot(slot_name: String, payload: Dictionary, local_path: String = "") -> Dictionary:
	if not is_valid_slot_name(slot_name):
		return {"ok": false, "local_ok": false, "cloud_ok": false, "code": "INVALID_SLOT_NAME"}
	var ver_val: Variant = payload.get("schema_version", 0)
	if not (ver_val is int or ver_val is float) or int(ver_val) != SAVE_SCHEMA_VERSION:
		return {"ok": false, "local_ok": false, "cloud_ok": false, "code": "INVALID_SCHEMA"}

	var json_text: String = JSON.stringify(payload, "\t")
	var local_ok: bool = false
	if local_path.strip_edges() != "":
		local_ok = _write_local_text(local_path, json_text)

	var cloud_ok: bool = false
	if is_cloud_enabled():
		cloud_ok = _backend.write_cloud_file(slot_name.strip_edges(), json_text.to_utf8_buffer())

	var overall_ok: bool = local_ok or cloud_ok
	var code: String = "OK" if overall_ok else "WRITE_FAILED"
	return {
		"ok": overall_ok,
		"local_ok": local_ok,
		"cloud_ok": cloud_ok,
		"code": code
	}


func load_json_slot(slot_name: String, local_path: String = "") -> Dictionary:
	if not is_valid_slot_name(slot_name):
		return {"ok": false, "source": "none", "data": {}, "code": "INVALID_SLOT_NAME"}

	if is_cloud_enabled() and _backend.cloud_file_exists(slot_name.strip_edges()):
		var raw_bytes: PackedByteArray = _backend.read_cloud_file(slot_name.strip_edges())
		if not raw_bytes.is_empty():
			var cloud_dict: Dictionary = _parse_schema_v1_json(raw_bytes.get_string_from_utf8())
			if not cloud_dict.is_empty():
				return {"ok": true, "source": "cloud", "data": cloud_dict, "code": "OK"}

	var local_dict: Dictionary = _read_local_json(local_path)
	if not local_dict.is_empty():
		return {"ok": true, "source": "local", "data": local_dict, "code": "OK"}

	return {"ok": false, "source": "none", "data": {}, "code": "NOT_FOUND"}


func sync_meta_profile_to_cloud(profile: MetaProfile, local_path: String = MetaProfile.DEFAULT_PROFILE_PATH) -> Dictionary:
	if profile == null:
		return {"ok": false, "code": "NULL_PROFILE"}
	var save_res: Dictionary = save_json_slot(CLOUD_META_PROFILE_FILE, profile.to_dict(), local_path)
	var ach_res: Dictionary = sync_achievements_from_profile(profile)
	return {
		"ok": bool(save_res.get("ok", false)) and bool(ach_res.get("ok", false)),
		"save": save_res,
		"achievements": ach_res
	}


func load_meta_profile_with_cloud(profile: MetaProfile, local_path: String = MetaProfile.DEFAULT_PROFILE_PATH) -> Dictionary:
	if profile == null:
		return {"ok": false, "source": "none", "code": "NULL_PROFILE"}

	var local_dict: Dictionary = _read_local_json(local_path)
	var cloud_dict: Dictionary = {}
	if is_cloud_enabled() and _backend.cloud_file_exists(CLOUD_META_PROFILE_FILE):
		var raw_bytes: PackedByteArray = _backend.read_cloud_file(CLOUD_META_PROFILE_FILE)
		if not raw_bytes.is_empty():
			cloud_dict = _parse_schema_v1_json(raw_bytes.get_string_from_utf8())

	if local_dict.is_empty() and cloud_dict.is_empty():
		return {"ok": false, "source": "none", "code": "NOT_FOUND"}

	var source: String = "local"
	var merged: Dictionary = {}
	if not local_dict.is_empty() and not cloud_dict.is_empty():
		merged = merge_meta_profile_dicts(local_dict, cloud_dict)
		source = "merged"
	elif not cloud_dict.is_empty():
		merged = cloud_dict
		source = "cloud"
	else:
		merged = local_dict
		source = "local"

	var loaded_ok: bool = profile.from_dict(merged)
	return {
		"ok": loaded_ok,
		"source": source,
		"code": "OK" if loaded_ok else "PARSE_FAILED"
	}


static func merge_meta_profile_dicts(a: Dictionary, b: Dictionary) -> Dictionary:
	var clears: Dictionary = {}
	var raw_a_clears: Variant = a.get("archetype_clears", {})
	var raw_b_clears: Variant = b.get("archetype_clears", {})
	var a_clears: Dictionary = raw_a_clears as Dictionary if raw_a_clears is Dictionary else {}
	var b_clears: Dictionary = raw_b_clears as Dictionary if raw_b_clears is Dictionary else {}
	for arch: String in MetaProfile.ARCHETYPES:
		clears[arch] = maxi(
			maxi(0, int(a_clears.get(arch, 0))),
			maxi(0, int(b_clears.get(arch, 0)))
		)

	var merged_achs: Array[String] = []
	for src: Dictionary in [a, b]:
		var raw_list: Variant = src.get("unlocked_achievements", [])
		if raw_list is Array:
			for item: Variant in raw_list as Array:
				if item is String:
					var ach_id: String = (item as String).strip_edges()
					if ach_id != "" and not merged_achs.has(ach_id):
						merged_achs.append(ach_id)

	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"total_runs": maxi(int(a.get("total_runs", 0)), int(b.get("total_runs", 0))),
		"total_victories": maxi(int(a.get("total_victories", 0)), int(b.get("total_victories", 0))),
		"total_impostors_caught": maxi(int(a.get("total_impostors_caught", 0)), int(b.get("total_impostors_caught", 0))),
		"total_false_rejects": maxi(int(a.get("total_false_rejects", 0)), int(b.get("total_false_rejects", 0))),
		"highest_single_day_score": maxi(int(a.get("highest_single_day_score", 0)), int(b.get("highest_single_day_score", 0))),
		"highest_endless_day": maxi(int(a.get("highest_endless_day", 0)), int(b.get("highest_endless_day", 0))),
		"archetype_clears": clears,
		"unlocked_achievements": merged_achs
	}
