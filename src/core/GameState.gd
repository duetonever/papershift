class_name GameState
extends RefCounted

enum Phase {
	DAY_BRIEFING,
	SHOP_AND_ARRANGE,
	BATTLE_SIMULATION,
	DAY_SUMMARY,
	GAME_OVER,
	VICTORY
}

const SAVE_SCHEMA_VERSION: int = 1
const SLOT_COUNT: int = 5
const STARTING_BUDGET: int = 9
const MAX_REPUTATION: int = 3
const BASE_REJECT_STAMPS: int = 2
const REROLL_COST: int = 1
const BOUNTY_REWARD: int = 2
const PASS_STIPEND: int = 6
const FAIL_EMERGENCY_STIPEND: int = 4

var phase: Phase = Phase.SHOP_AND_ARRANGE
var day: int = 1
var max_days: int = 8
var budget: int = STARTING_BUDGET
var reputation: int = MAX_REPUTATION
var reject_stamps_left: int = BASE_REJECT_STAMPS
var reject_stamps_max: int = BASE_REJECT_STAMPS
var rerolls_today: int = 0
var run_seed: int = 1001

var slots: Array[Dictionary] = []
var shop_offers: Array[Dictionary] = []
var active_rules: Array[Dictionary] = []
var current_encounter: Dictionary = {}
var last_battle_result: Dictionary = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _data: DataLoader = null


func start_new_run(data: DataLoader, seed_val: int = 0, run_max_days: int = 8) -> void:
	_data = data
	run_seed = seed_val if seed_val != 0 else int(Time.get_unix_time_from_system())
	_rng.seed = run_seed
	max_days = clampi(run_max_days, 1, 8)
	day = 1
	budget = STARTING_BUDGET
	reputation = MAX_REPUTATION
	last_battle_result = {}
	slots.clear()
	for _i: int in range(SLOT_COUNT):
		slots.append({})
	_begin_day()


func _begin_day() -> void:
	rerolls_today = 0
	var syn_counts: Dictionary = get_active_synergies()
	var archive_bonus: int = 1 if int(syn_counts.get("ARCHIVE", 0)) >= 4 else 0
	reject_stamps_max = BASE_REJECT_STAMPS + archive_bonus
	reject_stamps_left = reject_stamps_max
	active_rules = ShopGenerator.pick_daily_rules(day, _data, _rng)
	current_encounter = _data.get_encounter_for_day(day)
	shop_offers = ShopGenerator.generate_shop(day, true, active_rules, _data, _rng)
	_apply_archive_clues()
	phase = Phase.SHOP_AND_ARRANGE


func _apply_archive_clues() -> void:
	for offer: Dictionary in shop_offers:
		offer["clue_field"] = ""
	var syn_counts: Dictionary = get_active_synergies()
	if int(syn_counts.get("ARCHIVE", 0)) < 2:
		return
	# 2-Archive automatically marks 1 suspicious field red per shop refresh.
	for offer: Dictionary in shop_offers:
		if bool(offer.get("processed", false)):
			continue
		var clue: String = ForgeryValidator.get_clue_field(offer, active_rules, _data.forgery_pools)
		if clue != "":
			offer["clue_field"] = clue
			return


func reroll_shop() -> Dictionary:
	if phase != Phase.SHOP_AND_ARRANGE:
		return {"ok": false, "msg_key": "MSG_INVALID_PHASE"}
	if budget < REROLL_COST:
		return {"ok": false, "msg_key": "MSG_NO_BUDGET"}
	budget -= REROLL_COST
	rerolls_today += 1
	shop_offers = ShopGenerator.generate_shop(day, false, active_rules, _data, _rng)
	_apply_archive_clues()
	return {"ok": true, "msg_key": ""}


func hire_candidate(shop_index: int) -> Dictionary:
	if phase != Phase.SHOP_AND_ARRANGE:
		return {"ok": false, "msg_key": "MSG_INVALID_PHASE"}
	if shop_index < 0 or shop_index >= shop_offers.size():
		return {"ok": false, "msg_key": "MSG_INVALID_INDEX"}
	var offer: Dictionary = shop_offers[shop_index]
	if bool(offer.get("processed", false)):
		return {"ok": false, "msg_key": "CARD_SOLD"}
	var cost: int = int(offer.get("cost", 3))
	if budget < cost:
		return {"ok": false, "msg_key": "MSG_NO_BUDGET"}

	var empty_idx: int = _find_first_empty_slot()
	if empty_idx < 0:
		return {"ok": false, "msg_key": "MSG_ROSTER_FULL"}

	budget -= cost
	offer["processed"] = true
	var hired_unit: Dictionary = offer.duplicate(true)
	hired_unit.erase("shop_index")
	hired_unit.erase("processed")
	hired_unit.erase("clue_field")
	if not hired_unit.has("coffee_bonus"):
		hired_unit["coffee_bonus"] = 0
	slots[empty_idx] = hired_unit
	# Recompute 2-Archive clue immediately if hiring just activated 2-Archive!
	_apply_archive_clues()
	return {
		"ok": true,
		"slot": empty_idx,
		"name_key": String(hired_unit.get("name_key", "")),
		"msg_key": "MSG_HIRED"
	}


func reject_candidate(shop_index: int) -> Dictionary:
	if phase != Phase.SHOP_AND_ARRANGE:
		return {"ok": false, "msg_key": "MSG_INVALID_PHASE"}
	if shop_index < 0 or shop_index >= shop_offers.size():
		return {"ok": false, "msg_key": "MSG_INVALID_INDEX"}
	var offer: Dictionary = shop_offers[shop_index]
	if bool(offer.get("processed", false)):
		return {"ok": false, "msg_key": "CARD_SOLD"}
	if reject_stamps_left <= 0:
		return {"ok": false, "msg_key": "MSG_NO_STAMPS"}

	reject_stamps_left -= 1
	offer["processed"] = true

	var validation: Dictionary = ForgeryValidator.validate_dossier(
		offer,
		active_rules,
		_data.forgery_pools
	)
	var is_valid_employee: bool = bool(validation.get("is_valid", true))
	var reasons: Array[String] = []
	for r: Variant in validation.get("reasons", []):
		reasons.append(String(r))

	if not is_valid_employee:
		budget += BOUNTY_REWARD
		return {
			"ok": true,
			"caught_impostor": true,
			"bounty": BOUNTY_REWARD,
			"reasons": reasons,
			"msg_key": "MSG_REJECT_HIT"
		}
	else:
		reputation = maxi(0, reputation - 1)
		if reputation <= 0:
			phase = Phase.GAME_OVER
		return {
			"ok": true,
			"caught_impostor": false,
			"bounty": 0,
			"reasons": reasons,
			"msg_key": "MSG_REJECT_MISS"
		}


func swap_slots(idx_a: int, idx_b: int) -> bool:
	if phase != Phase.SHOP_AND_ARRANGE:
		return false
	if idx_a < 0 or idx_a >= SLOT_COUNT or idx_b < 0 or idx_b >= SLOT_COUNT:
		return false
	if idx_a == idx_b:
		return false
	var tmp: Dictionary = slots[idx_a]
	slots[idx_a] = slots[idx_b]
	slots[idx_b] = tmp
	return true


func fire_unit(slot_idx: int) -> Dictionary:
	if phase != Phase.SHOP_AND_ARRANGE:
		return {"ok": false, "msg_key": "MSG_INVALID_PHASE"}
	if slot_idx < 0 or slot_idx >= SLOT_COUNT or slots[slot_idx].is_empty():
		return {"ok": false, "msg_key": "MSG_INVALID_INDEX"}
	var name_key: String = String(slots[slot_idx].get("name_key", ""))
	slots[slot_idx] = {}
	_apply_archive_clues()
	return {"ok": true, "name_key": name_key, "msg_key": "MSG_FIRED"}


func start_battle_simulation() -> Dictionary:
	if phase != Phase.SHOP_AND_ARRANGE:
		return {}
	var sim_seed: int = run_seed + day * 97 + rerolls_today * 13
	last_battle_result = BattleSimulator.simulate(
		slots,
		current_encounter,
		budget,
		_data,
		sim_seed
	)
	for rev_idx: Variant in last_battle_result.get("revealed_slots", []):
		var i: int = int(rev_idx)
		if i >= 0 and i < SLOT_COUNT and not slots[i].is_empty():
			slots[i]["revealed_impostor"] = true
	phase = Phase.BATTLE_SIMULATION
	return last_battle_result


func finish_battle_playback() -> void:
	if phase != Phase.BATTLE_SIMULATION:
		return
	var b_delta: int = int(last_battle_result.get("budget_delta", 0))
	var r_delta: int = int(last_battle_result.get("reputation_delta", 0))
	var victory: bool = bool(last_battle_result.get("victory", false))

	# Persist permanent PANTRY coffee bonuses onto the actual roster units!
	var coffee_deltas: Array = last_battle_result.get("slot_coffee_deltas", [])
	for i: int in range(mini(SLOT_COUNT, coffee_deltas.size())):
		var delta_c: int = int(coffee_deltas[i])
		if delta_c > 0 and not slots[i].is_empty():
			slots[i]["coffee_bonus"] = int(slots[i].get("coffee_bonus", 0)) + delta_c
			slots[i]["power"] = int(slots[i].get("power", 0)) + delta_c

	budget = maxi(0, budget + b_delta)
	reputation = maxi(0, reputation + r_delta)

	if victory:
		budget += PASS_STIPEND
	else:
		reputation = maxi(0, reputation - 1)
		budget += FAIL_EMERGENCY_STIPEND

	if reputation <= 0:
		phase = Phase.GAME_OVER
	elif day >= max_days and victory:
		phase = Phase.VICTORY
	else:
		phase = Phase.DAY_SUMMARY


func advance_to_next_day() -> void:
	if phase != Phase.DAY_SUMMARY:
		return
	var last_won: bool = bool(last_battle_result.get("victory", false))
	if day >= max_days:
		if last_won:
			phase = Phase.VICTORY
			return
		if reputation <= 0:
			phase = Phase.GAME_OVER
			return
		# Failed Final Boss with remaining reputation: stay on final day for a retry!
		_begin_day()
		return
	day += 1
	_begin_day()


func get_active_synergies() -> Dictionary:
	return BattleSimulator.count_synergies(slots)


func _find_first_empty_slot() -> int:
	for i: int in range(SLOT_COUNT):
		if slots[i].is_empty():
			return i
	return -1


func to_save_dict() -> Dictionary:
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"phase": int(phase),
		"day": day,
		"max_days": max_days,
		"budget": budget,
		"reputation": reputation,
		"reject_stamps_left": reject_stamps_left,
		"reject_stamps_max": reject_stamps_max,
		"rerolls_today": rerolls_today,
		"run_seed": run_seed,
		"rng_state": _rng.state,
		"slots": slots.duplicate(true),
		"shop_offers": shop_offers.duplicate(true),
		"active_rules": active_rules.duplicate(true),
		"current_encounter": current_encounter.duplicate(true),
		"last_battle_result": last_battle_result.duplicate(true)
	}


func from_save_dict(save_dict: Dictionary, data: DataLoader) -> bool:
	if int(save_dict.get("schema_version", 0)) != SAVE_SCHEMA_VERSION:
		return false
	_data = data
	phase = int(save_dict.get("phase", int(Phase.SHOP_AND_ARRANGE))) as Phase
	day = int(save_dict.get("day", 1))
	max_days = int(save_dict.get("max_days", 8))
	budget = int(save_dict.get("budget", STARTING_BUDGET))
	reputation = int(save_dict.get("reputation", MAX_REPUTATION))
	reject_stamps_left = int(save_dict.get("reject_stamps_left", BASE_REJECT_STAMPS))
	reject_stamps_max = int(save_dict.get("reject_stamps_max", BASE_REJECT_STAMPS))
	rerolls_today = int(save_dict.get("rerolls_today", 0))
	run_seed = int(save_dict.get("run_seed", 1001))
	_rng.seed = run_seed
	if save_dict.has("rng_state"):
		_rng.state = int(save_dict.get("rng_state", 0))

	slots.clear()
	var saved_slots: Array = save_dict.get("slots", [])
	for i: int in range(SLOT_COUNT):
		if i < saved_slots.size() and saved_slots[i] is Dictionary:
			slots.append((saved_slots[i] as Dictionary).duplicate(true))
		else:
			slots.append({})

	shop_offers.clear()
	for o: Variant in save_dict.get("shop_offers", []):
		if o is Dictionary:
			shop_offers.append((o as Dictionary).duplicate(true))

	active_rules.clear()
	for r: Variant in save_dict.get("active_rules", []):
		if r is Dictionary:
			active_rules.append((r as Dictionary).duplicate(true))

	current_encounter = (save_dict.get("current_encounter", {}) as Dictionary).duplicate(true)
	last_battle_result = (save_dict.get("last_battle_result", {}) as Dictionary).duplicate(true)
	return true


func save_to_file(path: String = "user://save_v1.json") -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_save_dict(), "\t"))
	file.close()
	return true


func load_from_file(path: String, data: DataLoader) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return false
	return from_save_dict(parsed as Dictionary, data)
