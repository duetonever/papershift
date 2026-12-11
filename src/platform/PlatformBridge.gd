class_name PlatformBridge
extends RefCounted

const SAVE_SCHEMA_VERSION: int = 1
const CLOUD_RUN_SAVE_FILE: String = "save_v1.json"
const CLOUD_META_PROFILE_FILE: String = "meta_profile_v1.json"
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
const MERGE_INT_KEYS: Array[String] = [
	"total_runs", "total_victories", "total_impostors_caught",
	"total_false_rejects", "highest_single_day_score", "highest_endless_day"
]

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
	_backend = _local_backend
	_last_init_result = _local_backend.initialize(app_id).duplicate(true)
	if not force_local:
		_last_init_result["fallback_from_steam"] = true
	return _last_init_result

func shutdown() -> void:
	if _backend != null: _backend.shutdown()
func poll_callbacks() -> void:
	if _backend != null: _backend.run_callbacks()
func get_active_backend_id() -> String:
	return _backend.get_backend_id() if _backend != null else "uninitialized"
func is_steam_active() -> bool:
	return _backend != null and _backend.get_backend_id() == "steam" and _backend.is_initialized()
func is_cloud_enabled() -> bool:
	return _backend != null and _backend.is_cloud_enabled()
func get_last_init_result() -> Dictionary:
	return _last_init_result.duplicate(true)

static func to_steam_api_name(ach_id: String) -> String:
	return String(ACHIEVEMENT_API_MAP.get(ach_id.strip_edges(), ""))

static func is_valid_slot_name(slot_name: String) -> bool:
	if not PlatformBackend.is_safe_filename(slot_name): return false
	var rx: RegEx = RegEx.new()
	rx.compile("^[A-Za-z0-9_.-]+$")
	return rx.search(slot_name.strip_edges()) != null

static func _has_valid_schema(d: Dictionary) -> bool:
	var v: Variant = d.get("schema_version", 0)
	return (v is int or v is float) and int(v) == SAVE_SCHEMA_VERSION

static func _parse_schema_v1_json(text: String) -> Dictionary:
	if text.strip_edges() == "": return {}
	var p: JSON = JSON.new()
	if p.parse(text) != OK or not (p.data is Dictionary): return {}
	var d: Dictionary = p.data as Dictionary
	return d if _has_valid_schema(d) else {}

static func _read_local_json(local_path: String) -> Dictionary:
	if local_path.strip_edges() == "" or not FileAccess.file_exists(local_path): return {}
	var f: FileAccess = FileAccess.open(local_path, FileAccess.READ)
	if f == null: return {}
	var text: String = f.get_as_text()
	f.close()
	return _parse_schema_v1_json(text)

func _read_cloud_json(slot_name: String) -> Dictionary:
	if not is_cloud_enabled() or not _backend.cloud_file_exists(slot_name): return {}
	var raw: PackedByteArray = _backend.read_cloud_file(slot_name)
	return _parse_schema_v1_json(raw.get_string_from_utf8()) if not raw.is_empty() else {}

func unlock_achievement(ach_id: String, commit_immediately: bool = true) -> bool:
	var api: String = to_steam_api_name(ach_id)
	if _backend == null or not _backend.is_initialized() or api == "": return false
	if _backend.is_achievement_unlocked(api): return true
	if not _backend.unlock_achievement(api): return false
	return _backend.store_stats() if commit_immediately else true

func is_achievement_unlocked(ach_id: String) -> bool:
	var api: String = to_steam_api_name(ach_id)
	return _backend != null and _backend.is_initialized() and api != "" and _backend.is_achievement_unlocked(api)

func sync_achievements_from_profile(profile: MetaProfile) -> Dictionary:
	var synced: Array[String] = []
	var skipped: Array[String] = []
	var failed: Array[String] = []
	if _backend == null or not _backend.is_initialized() or profile == null:
		return {"ok": false, "synced": synced, "skipped": skipped, "failed": failed, "stored": false}
	for ach_id: String in profile.unlocked_achievements:
		var api: String = to_steam_api_name(ach_id)
		if api == "": failed.append(ach_id)
		elif _backend.is_achievement_unlocked(api): skipped.append(ach_id)
		elif _backend.unlock_achievement(api): synced.append(ach_id)
		else: failed.append(ach_id)
	var stored: bool = _backend.store_stats() if not synced.is_empty() else false
	return {"ok": failed.is_empty() and (synced.is_empty() or stored), "synced": synced, "skipped": skipped, "failed": failed, "stored": stored}

func save_json_slot(slot_name: String, payload: Dictionary, local_path: String = "") -> Dictionary:
	if not is_valid_slot_name(slot_name):
		return {"ok": false, "local_ok": false, "cloud_ok": false, "code": "INVALID_SLOT_NAME"}
	if not _has_valid_schema(payload):
		return {"ok": false, "local_ok": false, "cloud_ok": false, "code": "INVALID_SCHEMA"}
	var text: String = JSON.stringify(payload, "\t")
	var local_ok: bool = false
	if local_path.strip_edges() != "":
		var f: FileAccess = FileAccess.open(local_path, FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
			local_ok = true
	var cloud_ok: bool = is_cloud_enabled() and _backend.write_cloud_file(slot_name.strip_edges(), text.to_utf8_buffer())
	var ok: bool = local_ok or cloud_ok
	return {"ok": ok, "local_ok": local_ok, "cloud_ok": cloud_ok, "code": "OK" if ok else "WRITE_FAILED"}

func load_json_slot(slot_name: String, local_path: String = "") -> Dictionary:
	if not is_valid_slot_name(slot_name):
		return {"ok": false, "source": "none", "data": {}, "code": "INVALID_SLOT_NAME"}
	var cloud_d: Dictionary = _read_cloud_json(slot_name.strip_edges())
	if not cloud_d.is_empty():
		return {"ok": true, "source": "cloud", "data": cloud_d, "code": "OK"}
	var local_d: Dictionary = _read_local_json(local_path)
	if not local_d.is_empty():
		return {"ok": true, "source": "local", "data": local_d, "code": "OK"}
	return {"ok": false, "source": "none", "data": {}, "code": "NOT_FOUND"}

func sync_meta_profile_to_cloud(profile: MetaProfile, local_path: String = MetaProfile.DEFAULT_PROFILE_PATH) -> Dictionary:
	if profile == null: return {"ok": false, "code": "NULL_PROFILE"}
	var save_res: Dictionary = save_json_slot(CLOUD_META_PROFILE_FILE, profile.to_dict(), local_path)
	var ach_res: Dictionary = sync_achievements_from_profile(profile)
	return {"ok": bool(save_res.get("ok", false)) and bool(ach_res.get("ok", false)), "save": save_res, "achievements": ach_res}

func load_meta_profile_with_cloud(profile: MetaProfile, local_path: String = MetaProfile.DEFAULT_PROFILE_PATH) -> Dictionary:
	if profile == null: return {"ok": false, "source": "none", "code": "NULL_PROFILE"}
	var local_d: Dictionary = _read_local_json(local_path)
	var cloud_d: Dictionary = _read_cloud_json(CLOUD_META_PROFILE_FILE)
	if local_d.is_empty() and cloud_d.is_empty():
		return {"ok": false, "source": "none", "code": "NOT_FOUND"}
	var src: String = "merged" if (not local_d.is_empty() and not cloud_d.is_empty()) else ("cloud" if not cloud_d.is_empty() else "local")
	var merged: Dictionary = merge_meta_profile_dicts(local_d, cloud_d) if src == "merged" else (cloud_d if src == "cloud" else local_d)
	var ok: bool = profile.from_dict(merged)
	return {"ok": ok, "source": src, "code": "OK" if ok else "PARSE_FAILED"}

static func merge_meta_profile_dicts(a: Dictionary, b: Dictionary) -> Dictionary:
	var clears: Dictionary = {}
	var ac: Dictionary = a.get("archetype_clears", {}) as Dictionary if a.get("archetype_clears", {}) is Dictionary else {}
	var bc: Dictionary = b.get("archetype_clears", {}) as Dictionary if b.get("archetype_clears", {}) is Dictionary else {}
	for arch: String in MetaProfile.ARCHETYPES:
		clears[arch] = maxi(0, maxi(int(ac.get(arch, 0)), int(bc.get(arch, 0))))
	var achs: Array[String] = []
	for d: Dictionary in [a, b]:
		if d.get("unlocked_achievements", []) is Array:
			for it: Variant in d["unlocked_achievements"] as Array:
				if it is String:
					var aid: String = (it as String).strip_edges()
					if aid != "" and not achs.has(aid): achs.append(aid)
	var out: Dictionary = {"schema_version": SAVE_SCHEMA_VERSION, "archetype_clears": clears, "unlocked_achievements": achs}
	for k: String in MERGE_INT_KEYS:
		out[k] = maxi(0, maxi(int(a.get(k, 0)), int(b.get(k, 0))))
	return out
