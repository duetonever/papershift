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

const ARCHETYPES: Array[String] = [
	"AUDIT",
	"COMPLY",
	"SEC",
	"PANTRY",
	"ARCHIVE"
]

const ENDLESS_INTERFERENCE_CYCLE: Array[String] = [
	"STRIKE_SLOT_1",
	"STRIKE_LAST_SLOT",
	"MEDIA_AUDIT",
	"STRIKE_ALL_SLOTS",
	"TAX_BUDGET"
]

var total_runs: int = 0
var total_victories: int = 0
var total_impostors_caught: int = 0
var total_false_rejects: int = 0
var highest_single_day_score: int = 0
var highest_endless_day: int = 0
var archetype_clears: Dictionary = {}
var unlocked_achievements: Array[String] = []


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


static func _safe_int(val: Variant, fallback: int = 0) -> int:
	if val is int or val is float:
		return int(val)
	return fallback


static func _safe_string(val: Variant, fallback: String = "") -> String:
	if val is String:
		return val as String
	return fallback


func to_dict() -> Dictionary:
	var clears_copy: Dictionary = {}
	for arch: String in ARCHETYPES:
		clears_copy[arch] = maxi(0, _safe_int(archetype_clears.get(arch, 0), 0))
	var unlocks_copy: Array[String] = []
	for ach_id: String in unlocked_achievements:
		unlocks_copy.append(ach_id)
	return {
		"schema_version": SCHEMA_VERSION,
		"total_runs": total_runs,
		"total_victories": total_victories,
		"total_impostors_caught": total_impostors_caught,
		"total_false_rejects": total_false_rejects,
		"highest_single_day_score": highest_single_day_score,
		"highest_endless_day": highest_endless_day,
		"archetype_clears": clears_copy,
		"unlocked_achievements": unlocks_copy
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
		var clears_dict: Dictionary = raw_clears as Dictionary
		for arch: String in ARCHETYPES:
			archetype_clears[arch] = maxi(0, _safe_int(clears_dict.get(arch, 0), 0))

	var raw_unlocks: Variant = raw_data.get("unlocked_achievements", [])
	if raw_unlocks is Array:
		for item: Variant in raw_unlocks as Array:
			if item is String:
				var ach_id: String = (item as String).strip_edges()
				if ach_id != "" and not unlocked_achievements.has(ach_id):
					unlocked_achievements.append(ach_id)

	return true


func save_to_file(path: String = DEFAULT_PROFILE_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func load_from_file(path: String = DEFAULT_PROFILE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return false
	if not (parser.data is Dictionary):
		return false
	return from_dict(parser.data as Dictionary)


static func load_achievements_catalog(json_path: String = DEFAULT_ACHIEVEMENTS_PATH) -> Array[Dictionary]:
	var catalog: Array[Dictionary] = []
	if not FileAccess.file_exists(json_path):
		push_error("MetaProfile: missing achievements catalog " + json_path)
		return catalog
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("MetaProfile: failed to open achievements catalog " + json_path)
		return catalog
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		push_error("MetaProfile: corrupt JSON in " + json_path)
		return catalog
	if not (parser.data is Dictionary):
		push_error("MetaProfile: invalid JSON root in " + json_path)
		return catalog
	var root_dict: Dictionary = parser.data as Dictionary
	if _safe_int(root_dict.get("schema_version", 0), 0) != SCHEMA_VERSION:
		push_error("MetaProfile: unsupported achievements schema_version in " + json_path)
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
	var impostors_caught: int = maxi(0, _safe_int(summary.get("impostors_caught", 0), 0))
	var false_rejects: int = maxi(0, _safe_int(summary.get("false_rejects", 0), 0))
	var max_day_score: int = maxi(
		maxi(0, _safe_int(summary.get("max_single_day_score", 0), 0)),
		maxi(0, _safe_int(summary.get("final_score", 0), 0))
	)
	var final_budget: int = maxi(0, _safe_int(summary.get("final_budget", 0), 0))
	var tamed_count: int = maxi(0, _safe_int(summary.get("impostors_tamed", 0), 0))
	if bool(summary.get("tamed_impostor", false)) and tamed_count < 1:
		tamed_count = 1

	var reputation_lost: int = 1
	if summary.has("reputation_lost"):
		reputation_lost = maxi(0, _safe_int(summary.get("reputation_lost", 1), 1))
	elif summary.has("final_reputation"):
		reputation_lost = maxi(0, GameState.MAX_REPUTATION - _safe_int(summary.get("final_reputation", 0), 0))

	if victory:
		total_victories += 1
	total_impostors_caught += impostors_caught
	total_false_rejects += false_rejects

	if max_day_score > highest_single_day_score:
		highest_single_day_score = max_day_score

	var effective_endless: int = endless_day_val
	if day_reached >= ENDLESS_START_DAY and day_reached > effective_endless:
		effective_endless = day_reached
	if effective_endless >= ENDLESS_START_DAY and effective_endless > highest_endless_day:
		highest_endless_day = effective_endless

	if victory:
		_record_archetype_clears(summary)

	var run_ctx: Dictionary = {
		"victory": victory,
		"reputation_lost": reputation_lost,
		"false_rejects": false_rejects,
		"final_budget": final_budget,
		"impostors_tamed": tamed_count
	}

	var newly_unlocked: Array[String] = []
	for ach: Dictionary in ach_catalog:
		var ach_id: String = _safe_string(ach.get("id", "")).strip_edges()
		if ach_id == "" or unlocked_achievements.has(ach_id):
			continue
		if _evaluate_achievement(ach, run_ctx):
			unlocked_achievements.append(ach_id)
			newly_unlocked.append(ach_id)

	return newly_unlocked


func _record_archetype_clears(summary: Dictionary) -> void:
	var recorded_this_run: Dictionary = {}
	if summary.has("primary_archetype"):
		var primary: String = _safe_string(summary.get("primary_archetype", "")).strip_edges().to_upper()
		if archetype_clears.has(primary):
			recorded_this_run[primary] = true
	elif summary.has("cleared_archetypes") and summary["cleared_archetypes"] is Array:
		for item: Variant in summary["cleared_archetypes"] as Array:
			var a_key: String = _safe_string(item).strip_edges().to_upper()
			if archetype_clears.has(a_key):
				recorded_this_run[a_key] = true
	elif summary.has("synergy_counts") and summary["synergy_counts"] is Dictionary:
		var detected: String = detect_primary_archetype_from_counts(summary["synergy_counts"] as Dictionary)
		if archetype_clears.has(detected):
			recorded_this_run[detected] = true

	for arch_key: Variant in recorded_this_run.keys():
		var k: String = _safe_string(arch_key)
		if archetype_clears.has(k):
			archetype_clears[k] = _safe_int(archetype_clears.get(k, 0), 0) + 1


func _evaluate_achievement(ach: Dictionary, run_ctx: Dictionary) -> bool:
	var cond: String = _safe_string(ach.get("condition_type", ""))
	var threshold: int = _safe_int(ach.get("threshold", 1), 1)
	var victory: bool = bool(run_ctx.get("victory", false))
	match cond:
		"TOTAL_IMPOSTORS_CAUGHT":
			return total_impostors_caught >= threshold
		"TOTAL_VICTORIES":
			return total_victories >= threshold
		"FLAWLESS_VICTORY":
			return victory and _safe_int(run_ctx.get("reputation_lost", 1), 1) == 0 and threshold <= 1
		"IMPOSTOR_TAMED":
			return _safe_int(run_ctx.get("impostors_tamed", 0), 0) >= threshold
		"HIGHEST_SINGLE_DAY_SCORE":
			return highest_single_day_score >= threshold
		"SURPLUS_BUDGET_WIN":
			return victory and _safe_int(run_ctx.get("final_budget", 0), 0) >= threshold
		"HIGHEST_ENDLESS_DAY":
			return highest_endless_day >= threshold
		"ALL_ARCHETYPES_CLEARED":
			return get_cleared_archetype_count() >= threshold
		"CLEAN_VICTORY":
			return victory and _safe_int(run_ctx.get("false_rejects", 1), 1) == 0 and threshold <= 1
		_:
			return false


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
	var target_score: int = ENDLESS_BASE_TARGET + overtime_day * ENDLESS_TARGET_STEP
	var cycle_idx: int = (safe_day - ENDLESS_START_DAY) % ENDLESS_INTERFERENCE_CYCLE.size()
	var interference_type: String = ENDLESS_INTERFERENCE_CYCLE[cycle_idx]
	var tier: int = int((overtime_day - 1) / ENDLESS_INTERFERENCE_CYCLE.size())

	var interference_value: int = 0
	match interference_type:
		"STRIKE_SLOT_1":
			interference_value = 6 + tier * 2
		"STRIKE_LAST_SLOT":
			interference_value = 5 + tier * 2
		"MEDIA_AUDIT":
			interference_value = 2
		"STRIKE_ALL_SLOTS":
			interference_value = 3 + tier
		"TAX_BUDGET":
			interference_value = 2 + tier

	var boss_rule_shields: int = ENDLESS_BOSS_SHIELDS if (safe_day % ENDLESS_BOSS_INTERVAL == 0) else 0

	return {
		"day": safe_day,
		"milestone": 3,
		"id": "enc_endless_day_%d" % safe_day,
		"title_key": "META_ENDLESS_TITLE",
		"desc_key": "META_ENDLESS_DESC",
		"target_score": target_score,
		"interference_type": interference_type,
		"interference_value": interference_value,
		"boss_rule_shields": boss_rule_shields,
		"is_endless": true
	}
