class_name GameState
extends RefCounted

enum Phase {DAY_BRIEFING, SHOP_AND_ARRANGE, BATTLE_SIMULATION, DAY_SUMMARY, GAME_OVER, VICTORY}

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
var run_id: int = 0
var run_impostors_caught: int = 0
var run_false_rejects: int = 0
var run_impostors_tamed: int = 0
var run_best_score: int = 0
var run_campaign_cleared: bool = false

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
	run_impostors_caught = 0
	run_false_rejects = 0
	run_impostors_tamed = 0
	run_best_score = 0
	run_campaign_cleared = false
	_assign_run_id()
	slots.clear()
	for _i: int in range(SLOT_COUNT):
		slots.append({})
	_begin_day()


func _begin_day() -> void:
	rerolls_today = 0
	reject_stamps_max = BASE_REJECT_STAMPS + (1 if int(get_active_synergies().get("ARCHIVE", 0)) >= 4 else 0)
	reject_stamps_left = reject_stamps_max
	active_rules = ShopGenerator.pick_daily_rules(day, _data, _rng)
	current_encounter = _data.get_encounter_for_day(day)
	shop_offers = ShopGenerator.generate_shop(day, true, active_rules, _data, _rng)
	_apply_archive_clues()
	phase = Phase.SHOP_AND_ARRANGE


func _apply_archive_clues() -> void:
	for offer: Dictionary in shop_offers:
		offer["clue_field"] = ""
	if int(get_active_synergies().get("ARCHIVE", 0)) < 2:
		return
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


func _validate_offer(shop_index: int) -> String:
	if phase != Phase.SHOP_AND_ARRANGE:
		return "MSG_INVALID_PHASE"
	if shop_index < 0 or shop_index >= shop_offers.size():
		return "MSG_INVALID_INDEX"
	return "CARD_SOLD" if bool(shop_offers[shop_index].get("processed", false)) else ""


func hire_candidate(shop_index: int) -> Dictionary:
	var err: String = _validate_offer(shop_index)
	if err != "":
		return {"ok": false, "msg_key": err}
	var offer: Dictionary = shop_offers[shop_index]
	var cost: int = int(offer.get("cost", 3))
	if budget < cost:
		return {"ok": false, "msg_key": "MSG_NO_BUDGET"}
	var empty_idx: int = _find_first_empty_slot()
	if empty_idx < 0:
		return {"ok": false, "msg_key": "MSG_ROSTER_FULL"}

	budget -= cost
	offer["processed"] = true
	var hired: Dictionary = offer.duplicate(true)
	for k: String in ["shop_index", "processed", "clue_field"]:
		hired.erase(k)
	if not hired.has("coffee_bonus"):
		hired["coffee_bonus"] = 0
	slots[empty_idx] = hired
	_apply_archive_clues()
	return {"ok": true, "slot": empty_idx, "name_key": String(hired.get("name_key", "")), "msg_key": "MSG_HIRED"}


func reject_candidate(shop_index: int) -> Dictionary:
	var err: String = _validate_offer(shop_index)
	if err != "":
		return {"ok": false, "msg_key": err}
	if reject_stamps_left <= 0:
		return {"ok": false, "msg_key": "MSG_NO_STAMPS"}

	var offer: Dictionary = shop_offers[shop_index]
	reject_stamps_left -= 1
	offer["processed"] = true

	var validation: Dictionary = ForgeryValidator.validate_dossier(offer, active_rules, _data.forgery_pools)
	var reasons: Array[String] = []
	for r: Variant in validation.get("reasons", []):
		reasons.append(String(r))

	if not bool(validation.get("is_valid", true)):
		budget += BOUNTY_REWARD
		run_impostors_caught += 1
		return {"ok": true, "caught_impostor": true, "bounty": BOUNTY_REWARD, "reasons": reasons, "msg_key": "MSG_REJECT_HIT"}
	run_false_rejects += 1
	reputation = maxi(0, reputation - 1)
	if reputation <= 0:
		phase = Phase.GAME_OVER
	return {"ok": true, "caught_impostor": false, "bounty": 0, "reasons": reasons, "msg_key": "MSG_REJECT_MISS"}


func swap_slots(idx_a: int, idx_b: int) -> bool:
	if phase != Phase.SHOP_AND_ARRANGE or idx_a == idx_b or idx_a < 0 or idx_a >= SLOT_COUNT or idx_b < 0 or idx_b >= SLOT_COUNT:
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
	last_battle_result = BattleSimulator.simulate(slots, current_encounter, budget, _data, run_seed + day * 97 + rerolls_today * 13)
	for rev_idx: Variant in last_battle_result.get("revealed_slots", []):
		var i: int = int(rev_idx)
		if i >= 0 and i < SLOT_COUNT and not slots[i].is_empty():
			slots[i]["revealed_impostor"] = true
	phase = Phase.BATTLE_SIMULATION
	return last_battle_result


func finish_battle_playback() -> void:
	if phase != Phase.BATTLE_SIMULATION:
		return
	var coffee_deltas: Array = last_battle_result.get("slot_coffee_deltas", [])
	for i: int in range(mini(SLOT_COUNT, coffee_deltas.size())):
		var delta_c: int = int(coffee_deltas[i])
		if delta_c > 0 and not slots[i].is_empty():
			slots[i]["coffee_bonus"] = int(slots[i].get("coffee_bonus", 0)) + delta_c
			slots[i]["power"] = int(slots[i].get("power", 0)) + delta_c

	budget = maxi(0, budget + int(last_battle_result.get("budget_delta", 0)))
	reputation = maxi(0, reputation + int(last_battle_result.get("reputation_delta", 0)))
	var victory: bool = bool(last_battle_result.get("victory", false))
	if victory:
		budget += PASS_STIPEND
	else:
		reputation = maxi(0, reputation - 1)
		budget += FAIL_EMERGENCY_STIPEND

	phase = Phase.GAME_OVER if reputation <= 0 else (Phase.VICTORY if (day >= max_days and victory) else Phase.DAY_SUMMARY)
	run_best_score = maxi(run_best_score, int(last_battle_result.get("final_score", 0)))
	run_impostors_tamed += count_result_events(last_battle_result, "IMPOSTOR_TAMED")
	if phase == Phase.VICTORY:
		run_campaign_cleared = true


func advance_to_next_day() -> void:
	if phase != Phase.DAY_SUMMARY:
		return
	if day >= max_days:
		if bool(last_battle_result.get("victory", false)):
			phase = Phase.VICTORY
			return
		if reputation <= 0:
			phase = Phase.GAME_OVER
			return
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
		"schema_version": SAVE_SCHEMA_VERSION, "phase": int(phase), "day": day, "max_days": max_days,
		"budget": budget, "reputation": reputation, "reject_stamps_left": reject_stamps_left,
		"reject_stamps_max": reject_stamps_max, "rerolls_today": rerolls_today,
		"run_seed": run_seed, "run_id": run_id, "rng_state": _rng.state,
		"run_impostors_caught": run_impostors_caught, "run_false_rejects": run_false_rejects,
		"run_impostors_tamed": run_impostors_tamed, "run_best_score": run_best_score,
		"run_campaign_cleared": run_campaign_cleared,
		"slots": slots.duplicate(true), "shop_offers": shop_offers.duplicate(true),
		"active_rules": active_rules.duplicate(true), "current_encounter": current_encounter.duplicate(true),
		"last_battle_result": last_battle_result.duplicate(true),
	}


func from_save_dict(d: Dictionary, data: DataLoader) -> bool:
	if int(d.get("schema_version", 0)) != SAVE_SCHEMA_VERSION:
		return false
	_data = data
	phase = int(d.get("phase", int(Phase.SHOP_AND_ARRANGE))) as Phase
	day = int(d.get("day", 1))
	max_days = int(d.get("max_days", 8))
	budget = int(d.get("budget", STARTING_BUDGET))
	reputation = int(d.get("reputation", MAX_REPUTATION))
	reject_stamps_left = int(d.get("reject_stamps_left", BASE_REJECT_STAMPS))
	reject_stamps_max = int(d.get("reject_stamps_max", BASE_REJECT_STAMPS))
	rerolls_today = int(d.get("rerolls_today", 0))
	run_seed = int(d.get("run_seed", 1001))
	_rng.seed = run_seed
	if d.has("rng_state"):
		_rng.state = int(d.get("rng_state", 0))
	run_id = int(d.get("run_id", 0))
	if run_id <= 0:
		_assign_run_id()
	run_impostors_caught = maxi(0, int(d.get("run_impostors_caught", 0)))
	run_false_rejects = maxi(0, int(d.get("run_false_rejects", 0)))
	run_impostors_tamed = maxi(0, int(d.get("run_impostors_tamed", 0)))
	run_best_score = maxi(0, int(d.get("run_best_score", 0)))
	run_campaign_cleared = bool(d.get("run_campaign_cleared", false)) or phase == Phase.VICTORY

	slots.clear()
	var saved_slots: Array = d.get("slots", [])
	for i: int in range(SLOT_COUNT):
		slots.append((saved_slots[i] as Dictionary).duplicate(true) if (i < saved_slots.size() and saved_slots[i] is Dictionary) else {})
	shop_offers = _dup_dict_array(d.get("shop_offers", []))
	active_rules = _dup_dict_array(d.get("active_rules", []))
	current_encounter = (d.get("current_encounter", {}) as Dictionary).duplicate(true)
	last_battle_result = (d.get("last_battle_result", {}) as Dictionary).duplicate(true)
	return true


static func _dup_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for item: Variant in raw as Array:
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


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
	return from_save_dict(parsed as Dictionary, data) if parsed is Dictionary else false


func _assign_run_id() -> void:
	var tick: int = int(Time.get_ticks_usec() % 2000000000)
	if tick < 0:
		tick = -tick
	run_id = (run_seed ^ (tick + 1)) & 0x7fffffff
	if run_id <= 0:
		run_id = 1


static func count_result_events(result: Dictionary, ev_type: String) -> int:
	var count: int = 0
	var raw: Variant = result.get("events", [])
	if raw is Array:
		for ev: Variant in raw as Array:
			if ev is Dictionary and String((ev as Dictionary).get("type", "")) == ev_type:
				count += 1
	return count


func build_career_summary() -> Dictionary:
	return {
		"run_id": run_id,
		"victory": phase == Phase.VICTORY or run_campaign_cleared,
		"day_reached": day,
		"endless_day": day if day >= MetaProfile.ENDLESS_START_DAY else 0,
		"final_reputation": reputation,
		"final_budget": budget,
		"impostors_caught": run_impostors_caught,
		"false_rejects": run_false_rejects,
		"impostors_tamed": run_impostors_tamed,
		"max_single_day_score": run_best_score,
		"primary_archetype": MetaProfile.detect_primary_archetype(slots),
	}


func begin_endless_overtime() -> bool:
	if _data == null or phase == Phase.BATTLE_SIMULATION:
		return false
	if day >= MetaProfile.ENDLESS_START_DAY and phase == Phase.SHOP_AND_ARRANGE and bool(current_encounter.get("is_endless", false)):
		max_days = maxi(max_days, 99)
		return true
	var continue_campaign: bool = (
		phase == Phase.VICTORY
		and bool(last_battle_result.get("victory", false))
		and day >= 8
		and day < MetaProfile.ENDLESS_START_DAY
	)
	if phase == Phase.GAME_OVER:
		start_new_run(_data, 0, 8)
		continue_campaign = false
	max_days = maxi(max_days, 99)
	if continue_campaign:
		phase = Phase.DAY_SUMMARY
		advance_to_next_day()
	else:
		day = MetaProfile.ENDLESS_START_DAY
		_begin_day()
	current_encounter = MetaProfile.build_endless_encounter(day)
	return (
		phase == Phase.SHOP_AND_ARRANGE
		and day >= MetaProfile.ENDLESS_START_DAY
		and bool(current_encounter.get("is_endless", false))
		and shop_offers.size() == ShopGenerator.SHOP_SIZE
	)
