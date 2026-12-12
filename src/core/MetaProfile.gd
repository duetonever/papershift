class_name MetaProfile
extends RefCounted

const SCHEMA_VERSION: int = 1
const DEFAULT_PROFILE_PATH: String = "user://meta_profile_v1.json"
const DEFAULT_ACHIEVEMENTS_PATH: String = "res://data/achievements.json"
const STANDARD_CAMPAIGN_DAYS: int = 8
const ENDLESS_START_DAY: int = 9
const ENDLESS_BASE_TARGET: int = 58
const ENDLESS_TARGET_STEP: int = 10
const ENDLESS_BOSS_INTERVAL: int = 4
const ENDLESS_BOSS_SHIELDS: int = 2
const BOOKED_RUN_LIMIT: int = 48
const ARCHETYPES: Array[String] = ["AUDIT", "COMPLY", "SEC", "PANTRY", "ARCHIVE"]
const ENDLESS_INTERFERENCE_CYCLE: Array[String] = ["STRIKE_SLOT_1", "STRIKE_LAST_SLOT", "MEDIA_AUDIT", "STRIKE_ALL_SLOTS", "TAX_BUDGET"]

var total_runs: int = 0
var total_victories: int = 0
var total_impostors_caught: int = 0
var total_false_rejects: int = 0
var highest_single_day_score: int = 0
var highest_endless_day: int = 0
var archetype_clears: Dictionary = {}
var unlocked_achievements: Array[String] = []
var booked_runs: Dictionary = {}


func _init() -> void:
	reset()


func reset() -> void:
	total_runs = 0
	total_victories = 0
	total_impostors_caught = 0
	total_false_rejects = 0
	highest_single_day_score = 0
	highest_endless_day = 0
	archetype_clears.clear()
	for arch: String in ARCHETYPES:
		archetype_clears[arch] = 0
	unlocked_achievements.clear()
	booked_runs.clear()


static func _safe_int(val: Variant, fallback: int = 0) -> int:
	return int(val) if (val is int or val is float) else fallback


static func _safe_string(val: Variant, fallback: String = "") -> String:
	return val as String if val is String else fallback


static func _read_json_dict(path: String, log_err: bool = false) -> Dictionary:
	if not FileAccess.file_exists(path):
		if log_err:
			push_error("MetaProfile: missing file " + path)
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		if log_err:
			push_error("MetaProfile: failed to open " + path)
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		if log_err:
			push_error("MetaProfile: invalid JSON in " + path)
		return {}
	return parser.data as Dictionary


func to_dict() -> Dictionary:
	var clears_copy: Dictionary = {}
	for arch: String in ARCHETYPES:
		clears_copy[arch] = maxi(0, _safe_int(archetype_clears.get(arch, 0), 0))
	var unlocks_copy: Array[String] = []
	for ach_id: String in unlocked_achievements:
		unlocks_copy.append(ach_id)
	return {
		"schema_version": SCHEMA_VERSION, "total_runs": total_runs, "total_victories": total_victories,
		"total_impostors_caught": total_impostors_caught, "total_false_rejects": total_false_rejects,
		"highest_single_day_score": highest_single_day_score, "highest_endless_day": highest_endless_day,
		"archetype_clears": clears_copy, "unlocked_achievements": unlocks_copy,
		"booked_runs": _copy_booked_runs(),
	}


func from_dict(raw_data: Dictionary) -> bool:
	if _safe_int(raw_data.get("schema_version", 0), 0) != SCHEMA_VERSION:
		return false
	reset()
	total_runs = maxi(0, _safe_int(raw_data.get("total_runs", 0), 0))
	total_victories = maxi(0, _safe_int(raw_data.get("total_victories", 0), 0))
	total_impostors_caught = maxi(0, _safe_int(raw_data.get("total_impostors_caught", 0), 0))
	total_false_rejects = maxi(0, _safe_int(raw_data.get("total_false_rejects", 0), 0))
	highest_single_day_score = maxi(0, _safe_int(raw_data.get("highest_single_day_score", 0), 0))
	highest_endless_day = maxi(0, _safe_int(raw_data.get("highest_endless_day", 0), 0))

	var raw_clears: Variant = raw_data.get("archetype_clears", {})
	if raw_clears is Dictionary:
		for arch: String in ARCHETYPES:
			archetype_clears[arch] = maxi(0, _safe_int((raw_clears as Dictionary).get(arch, 0), 0))

	var raw_unlocks: Variant = raw_data.get("unlocked_achievements", [])
	if raw_unlocks is Array:
		for item: Variant in raw_unlocks as Array:
			if item is String:
				var ach_id: String = (item as String).strip_edges()
				if ach_id != "" and not unlocked_achievements.has(ach_id):
					unlocked_achievements.append(ach_id)
	_load_booked_runs(raw_data.get("booked_runs", {}))
	return true


func save_to_file(path: String = DEFAULT_PROFILE_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func load_from_file(path: String = DEFAULT_PROFILE_PATH) -> bool:
	var raw: Dictionary = _read_json_dict(path)
	return from_dict(raw) if not raw.is_empty() else false


static func load_achievements_catalog(json_path: String = DEFAULT_ACHIEVEMENTS_PATH) -> Array[Dictionary]:
	var catalog: Array[Dictionary] = []
	var root_dict: Dictionary = _read_json_dict(json_path, true)
	if root_dict.is_empty() or _safe_int(root_dict.get("schema_version", 0), 0) != SCHEMA_VERSION:
		return catalog
	var raw_list: Variant = root_dict.get("achievements", [])
	if raw_list is Array:
		for item: Variant in raw_list as Array:
			if item is Dictionary:
				catalog.append((item as Dictionary).duplicate(true))
	return catalog


func is_achievement_unlocked(ach_id: String) -> bool:
	return unlocked_achievements.has(ach_id)


func get_cleared_archetype_count() -> int:
	var count: int = 0
	for arch: String in ARCHETYPES:
		if _safe_int(archetype_clears.get(arch, 0), 0) > 0:
			count += 1
	return count


func record_run_outcome(summary: Dictionary, ach_catalog: Array[Dictionary]) -> Array[String]:
	total_runs += 1
	var victory: bool = bool(summary.get("victory", false))
	var day_reached: int = maxi(1, _safe_int(summary.get("day_reached", 1), 1))
	var endless_day_val: int = maxi(0, _safe_int(summary.get("endless_day", 0), 0))
	var false_rejects: int = maxi(0, _safe_int(summary.get("false_rejects", 0), 0))
	var max_day_score: int = maxi(maxi(0, _safe_int(summary.get("max_single_day_score", 0), 0)), maxi(0, _safe_int(summary.get("final_score", 0), 0)))
	var tamed_count: int = _summary_tamed(summary)

	var rep_lost: int = _summary_reputation_lost(summary)

	if victory:
		total_victories += 1
		_record_archetype_clears(summary)
	total_impostors_caught += maxi(0, _safe_int(summary.get("impostors_caught", 0), 0))
	total_false_rejects += false_rejects
	highest_single_day_score = maxi(highest_single_day_score, max_day_score)

	var eff_endless: int = maxi(endless_day_val, day_reached if day_reached >= ENDLESS_START_DAY else 0)
	if eff_endless >= ENDLESS_START_DAY:
		highest_endless_day = maxi(highest_endless_day, eff_endless)

	var run_ctx: Dictionary = {
		"victory": victory, "reputation_lost": rep_lost, "false_rejects": false_rejects,
		"final_budget": maxi(0, _safe_int(summary.get("final_budget", 0), 0)), "impostors_tamed": tamed_count,
	}
	return _unlock_matching(ach_catalog, run_ctx)


func commit_run_progress(summary: Dictionary, ach_catalog: Array[Dictionary]) -> Array[String]:
	var run_key: String = str(_safe_int(summary.get("run_id", 0), 0))
	if run_key == "0":
		return []
	var seen: bool = booked_runs.has(run_key) and booked_runs[run_key] is Dictionary
	var prior: Dictionary = (booked_runs[run_key] as Dictionary) if seen else {}
	var victory: bool = bool(summary.get("victory", false))
	var prior_victory: bool = bool(prior.get("victory", false))
	var day_reached: int = maxi(1, _safe_int(summary.get("day_reached", 1), 1))
	var endless_day_val: int = maxi(0, _safe_int(summary.get("endless_day", 0), 0))
	var false_rejects: int = maxi(0, _safe_int(summary.get("false_rejects", 0), 0))
	var impostors: int = maxi(0, _safe_int(summary.get("impostors_caught", 0), 0))
	var tamed_count: int = _summary_tamed(summary)
	var max_day_score: int = maxi(maxi(0, _safe_int(summary.get("max_single_day_score", 0), 0)), maxi(0, _safe_int(summary.get("final_score", 0), 0)))
	var base_imp: int = _safe_int(prior.get("impostors", 0), 0) if seen else 0
	var base_false: int = _safe_int(prior.get("false_rejects", 0), 0) if seen else 0
	var base_tamed: int = _safe_int(prior.get("tamed", 0), 0) if seen else 0
	if not seen:
		total_runs += 1
	if victory and not prior_victory:
		total_victories += 1
		_record_archetype_clears(summary)
	total_impostors_caught += maxi(0, impostors - base_imp)
	total_false_rejects += maxi(0, false_rejects - base_false)
	highest_single_day_score = maxi(highest_single_day_score, max_day_score)
	var eff_endless: int = maxi(endless_day_val, day_reached if day_reached >= ENDLESS_START_DAY else 0)
	if eff_endless >= ENDLESS_START_DAY:
		highest_endless_day = maxi(highest_endless_day, eff_endless)
	var run_ctx: Dictionary = {
		"victory": victory,
		"reputation_lost": _summary_reputation_lost(summary),
		"false_rejects": false_rejects,
		"final_budget": maxi(0, _safe_int(summary.get("final_budget", 0), 0)),
		"impostors_tamed": tamed_count,
	}
	var newly: Array[String] = _unlock_matching(ach_catalog, run_ctx)
	booked_runs.erase(run_key)
	booked_runs[run_key] = {
		"impostors": maxi(base_imp, impostors),
		"false_rejects": maxi(base_false, false_rejects),
		"tamed": maxi(base_tamed, tamed_count),
		"victory": victory or prior_victory,
		"endless_day": maxi(_safe_int(prior.get("endless_day", 0), 0), eff_endless),
	}
	_trim_booked_runs()
	return newly


func _unlock_matching(ach_catalog: Array[Dictionary], run_ctx: Dictionary) -> Array[String]:
	var newly_unlocked: Array[String] = []
	for ach: Dictionary in ach_catalog:
		var ach_id: String = _safe_string(ach.get("id", "")).strip_edges()
		if ach_id != "" and not unlocked_achievements.has(ach_id) and _evaluate_achievement(ach, run_ctx):
			unlocked_achievements.append(ach_id)
			newly_unlocked.append(ach_id)
	return newly_unlocked


static func _summary_tamed(summary: Dictionary) -> int:
	var tamed_count: int = maxi(0, _safe_int(summary.get("impostors_tamed", 0), 0))
	if bool(summary.get("tamed_impostor", false)) and tamed_count < 1:
		tamed_count = 1
	return tamed_count


static func _summary_reputation_lost(summary: Dictionary) -> int:
	if summary.has("reputation_lost"):
		return maxi(0, _safe_int(summary.get("reputation_lost", 1), 1))
	if summary.has("final_reputation"):
		return maxi(0, GameState.MAX_REPUTATION - _safe_int(summary.get("final_reputation", 0), 0))
	return 1


func _copy_booked_runs() -> Dictionary:
	var copy: Dictionary = {}
	for key: Variant in booked_runs.keys():
		if booked_runs[key] is Dictionary:
			copy[str(key)] = (booked_runs[key] as Dictionary).duplicate(true)
	return copy


func _load_booked_runs(raw: Variant) -> void:
	booked_runs.clear()
	if not (raw is Dictionary):
		return
	var loaded: int = 0
	for key: Variant in (raw as Dictionary).keys():
		if loaded >= BOOKED_RUN_LIMIT:
			break
		var entry: Variant = (raw as Dictionary)[key]
		var key_s: String = str(key).strip_edges()
		if key_s != "" and entry is Dictionary:
			booked_runs[key_s] = (entry as Dictionary).duplicate(true)
			loaded += 1


func _trim_booked_runs() -> void:
	while booked_runs.size() > BOOKED_RUN_LIMIT:
		var oldest: Variant = booked_runs.keys()[0]
		booked_runs.erase(oldest)


func _record_archetype_clears(summary: Dictionary) -> void:
	var recorded: Dictionary = {}
	if summary.has("primary_archetype"):
		var primary: String = _safe_string(summary.get("primary_archetype", "")).strip_edges().to_upper()
		if archetype_clears.has(primary):
			recorded[primary] = true
	elif summary.has("cleared_archetypes") and summary["cleared_archetypes"] is Array:
		for item: Variant in summary["cleared_archetypes"] as Array:
			var a_key: String = _safe_string(item).strip_edges().to_upper()
			if archetype_clears.has(a_key):
				recorded[a_key] = true
	elif summary.has("synergy_counts") and summary["synergy_counts"] is Dictionary:
		var detected: String = detect_primary_archetype_from_counts(summary["synergy_counts"] as Dictionary)
		if archetype_clears.has(detected):
			recorded[detected] = true
	for k_var: Variant in recorded.keys():
		var k: String = _safe_string(k_var)
		archetype_clears[k] = _safe_int(archetype_clears.get(k, 0), 0) + 1


func _evaluate_achievement(ach: Dictionary, run_ctx: Dictionary) -> bool:
	var thr: int = _safe_int(ach.get("threshold", 1), 1)
	var vic: bool = bool(run_ctx.get("victory", false))
	match _safe_string(ach.get("condition_type", "")):
		"TOTAL_IMPOSTORS_CAUGHT": return total_impostors_caught >= thr
		"TOTAL_VICTORIES": return total_victories >= thr
		"FLAWLESS_VICTORY": return vic and _safe_int(run_ctx.get("reputation_lost", 1), 1) == 0 and thr <= 1
		"IMPOSTOR_TAMED": return _safe_int(run_ctx.get("impostors_tamed", 0), 0) >= thr
		"HIGHEST_SINGLE_DAY_SCORE": return highest_single_day_score >= thr
		"SURPLUS_BUDGET_WIN": return vic and _safe_int(run_ctx.get("final_budget", 0), 0) >= thr
		"HIGHEST_ENDLESS_DAY": return highest_endless_day >= thr
		"ALL_ARCHETYPES_CLEARED": return get_cleared_archetype_count() >= thr
		"CLEAN_VICTORY": return vic and _safe_int(run_ctx.get("false_rejects", 1), 1) == 0 and thr <= 1
		_: return false


static func detect_primary_archetype(slots: Array) -> String:
	return detect_primary_archetype_from_counts(BattleSimulator.count_synergies(slots))


static func detect_primary_archetype_from_counts(syn_counts: Dictionary) -> String:
	var best_arch: String = ""
	var best_count: int = 0
	for arch: String in ARCHETYPES:
		var c: int = _safe_int(syn_counts.get(arch, 0), 0)
		if c > best_count:
			best_count = c
			best_arch = arch
	return best_arch if best_count >= 2 else ""


static func build_endless_encounter(day: int) -> Dictionary:
	var safe_day: int = maxi(ENDLESS_START_DAY, day)
	var overtime_day: int = safe_day - STANDARD_CAMPAIGN_DAYS
	var i_type: String = ENDLESS_INTERFERENCE_CYCLE[(safe_day - ENDLESS_START_DAY) % ENDLESS_INTERFERENCE_CYCLE.size()]
	var tier: int = int((overtime_day - 1) / ENDLESS_INTERFERENCE_CYCLE.size())
	var i_val: int = 0
	match i_type:
		"STRIKE_SLOT_1": i_val = 6 + tier * 2
		"STRIKE_LAST_SLOT": i_val = 5 + tier * 2
		"MEDIA_AUDIT": i_val = 2
		"STRIKE_ALL_SLOTS": i_val = 3 + tier
		"TAX_BUDGET": i_val = 2 + tier
	return {
		"day": safe_day, "milestone": 3, "id": "enc_endless_day_%d" % safe_day,
		"title_key": "META_ENDLESS_TITLE", "desc_key": "META_ENDLESS_DESC",
		"detail_key": "META_ENDLESS_FX_%s" % i_type,
		"target_score": ENDLESS_BASE_TARGET + overtime_day * ENDLESS_TARGET_STEP,
		"interference_type": i_type, "interference_value": i_val,
		"boss_rule_shields": ENDLESS_BOSS_SHIELDS if (safe_day % ENDLESS_BOSS_INTERVAL == 0) else 0,
		"is_endless": true,
	}
