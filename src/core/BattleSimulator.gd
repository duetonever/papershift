class_name BattleSimulator
extends RefCounted

const MAX_STEPS: int = 120
const MAX_CHAIN_DEPTH: int = 3
const SLOT_COUNT: int = 5
const AUDIT_MAX_STEPS_2: int = 6   # Max +60% (1.60x) at 2 AUDIT
const AUDIT_MAX_STEPS_4: int = 8   # Max +120% (2.20x) at 4 AUDIT
const BUDGET_BONUS_MAX_STEPS: int = 5


static func count_synergies(slots: Array) -> Dictionary:
	var counts: Dictionary = {
		"AUDIT": 0,
		"COMPLY": 0,
		"SEC": 0,
		"PANTRY": 0,
		"ARCHIVE": 0
	}
	for slot_item: Variant in slots:
		if slot_item is Dictionary and not (slot_item as Dictionary).is_empty():
			var dept: String = String((slot_item as Dictionary).get("dept", ""))
			if counts.has(dept):
				counts[dept] = int(counts[dept]) + 1
	return counts


static func simulate(
	slots: Array,
	encounter: Dictionary,
	current_budget: int,
	_data: DataLoader,
	rng_seed: int = 12345
) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed

	var events: Array[Dictionary] = []
	var max_depth_reached: int = 0
	var circuit_broken: bool = false

	var target_score: int = int(encounter.get("target_score", 12))
	var boss_rule_shields: int = int(encounter.get("boss_rule_shields", 0))
	var raw_score: int = 0
	var budget_delta: int = 0
	var reputation_delta: int = 0
	var revealed_slots: Array[int] = []
	var slot_coffee_deltas: Array[int] = [0, 0, 0, 0, 0]

	# Isolated runtime board snapshot
	var board: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		if i < slots.size() and slots[i] is Dictionary and not (slots[i] as Dictionary).is_empty():
			var copy_unit: Dictionary = (slots[i] as Dictionary).duplicate(true)
			copy_unit["runtime_power"] = int(copy_unit.get("power", 3))
			copy_unit["shield"] = 0
			copy_unit["slot_index"] = i
			board.append(copy_unit)
		else:
			board.append({})

	var syn_counts: Dictionary = count_synergies(board)
	var audit_count: int = int(syn_counts.get("AUDIT", 0))
	var comply_count: int = int(syn_counts.get("COMPLY", 0))
	var sec_count: int = int(syn_counts.get("SEC", 0))
	var pantry_count: int = int(syn_counts.get("PANTRY", 0))
	var archive_count: int = int(syn_counts.get("ARCHIVE", 0))

	# Check whether any UN-TAMED unrevealed impostor exists at battle start (for Day 4 Media Audit)
	var has_untamed_unrevealed_impostor: bool = false
	for i_imp: int in range(SLOT_COUNT):
		if not board[i_imp].is_empty():
			if bool(board[i_imp].get("is_impostor", false)) and not bool(board[i_imp].get("revealed_impostor", false)):
				if not _is_impostor_tamed(i_imp, comply_count, board):
					has_untamed_unrevealed_impostor = true

	var pantry_synergy_bonus: int = 3 if pantry_count >= 3 else (2 if pantry_count >= 2 else 0)

	# ---------------------------------------------------------
	# Phase 1: OPENING (Synergy Shields, Team Buffs)
	# ---------------------------------------------------------
	var comply_shield_amount: int = 2 if comply_count >= 4 else (1 if comply_count >= 2 else 0)
	if comply_shield_amount > 0:
		for i: int in range(SLOT_COUNT):
			if board[i].is_empty():
				continue
			if String(board[i].get("dept", "")) == "COMPLY" and not bool(board[i].get("is_impostor", false)):
				for adj: int in [i - 1, i + 1]:
					if adj >= 0 and adj < SLOT_COUNT and not board[adj].is_empty():
						if events.size() >= MAX_STEPS:
							circuit_broken = true
							break
						board[adj]["shield"] = int(board[adj]["shield"]) + comply_shield_amount
						events.append({
							"step": events.size() + 1,
							"type": "OPENING_SHIELD",
							"slot": adj,
							"value": comply_shield_amount,
							"score_after": raw_score
						})

	# Opening passive team/slot buffs
	for i: int in range(SLOT_COUNT):
		if board[i].is_empty() or bool(board[i].get("is_impostor", false)):
			continue
		var s_type: String = String(board[i].get("skill_type", ""))
		var s_val: int = int(board[i].get("skill_value", 0))
		match s_type:
			"FRONT_BONUS":
				if i == 0:
					board[i]["runtime_power"] = int(board[i]["runtime_power"]) + s_val
			"TEAM_SEC_BOOST":
				for j: int in range(SLOT_COUNT):
					if not board[j].is_empty() and String(board[j].get("dept", "")) == "SEC" and not bool(board[j].get("is_impostor", false)):
						board[j]["runtime_power"] = int(board[j]["runtime_power"]) + s_val
			"TEAM_ARCHIVE_BOOST":
				for j2: int in range(SLOT_COUNT):
					if not board[j2].is_empty() and String(board[j2].get("dept", "")) == "ARCHIVE" and not bool(board[j2].get("is_impostor", false)):
						board[j2]["runtime_power"] = int(board[j2]["runtime_power"]) + s_val
			"ARCHIVE_CLUE_BOOST":
				if archive_count >= 2:
					board[i]["runtime_power"] = int(board[i]["runtime_power"]) + s_val

	# ---------------------------------------------------------
	# Phase 2: SHIFT_ACTIONS (Discrete Event Queue + Dual Fuse)
	# ---------------------------------------------------------
	var action_queue: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		if not board[i].is_empty():
			action_queue.append({
				"kind": "PRIMARY",
				"slot_idx": i,
				"chain_depth": 0,
				"source_slot": i,
				"bonus_power": 0
			})

	var last_acting_slot: int = -1

	while not action_queue.is_empty():
		if events.size() >= MAX_STEPS:
			circuit_broken = true
			break

		var act: Dictionary = action_queue.pop_front()
		var depth: int = int(act.get("chain_depth", 0))
		if depth > MAX_CHAIN_DEPTH:
			continue

		var s_idx: int = int(act.get("slot_idx", -1))
		if s_idx < 0 or s_idx >= SLOT_COUNT or board[s_idx].is_empty():
			continue

		if depth > max_depth_reached:
			max_depth_reached = depth

		var unit: Dictionary = board[s_idx]
		var act_kind: String = String(act.get("kind", "PRIMARY"))
		var is_imp: bool = bool(unit.get("is_impostor", false))
		var dept: String = String(unit.get("dept", ""))
		last_acting_slot = s_idx

		if is_imp:
			unit["revealed_impostor"] = true
			if not revealed_slots.has(s_idx):
				revealed_slots.append(s_idx)

			var is_tamed: bool = _is_impostor_tamed(s_idx, comply_count, board)
			if is_tamed:
				var notary_bonus: int = _get_adjacent_notary_bonus(s_idx, board)
				var base_val: int = int(unit.get("betrayal_value", 3)) + int(unit.get("runtime_power", 3))
				var shield_leverage: int = _count_total_shields(board)
				# 4-Comply watertight paperwork pierces Boss Rule Shields and extracts 2x + shield leverage!
				var gained: int = base_val * 2 + notary_bonus + shield_leverage
				raw_score += gained
				events.append({
					"step": events.size() + 1,
					"type": "IMPOSTOR_TAMED",
					"slot": s_idx,
					"name_key": String(unit.get("name_key", "")),
					"value": gained,
					"chain_depth": depth,
					"score_after": raw_score
				})
				_maybe_enqueue_sec_followup(s_idx, depth, sec_count, board, action_queue)
			else:
				var b_type: String = String(unit.get("impostor_betrayal", "DEFECT_SCORE"))
				var coffee_extra_threat: int = maxi(0, slot_coffee_deltas[s_idx])
				var b_val: int = int(unit.get("betrayal_value", 3)) + coffee_extra_threat
				match b_type:
					"STEAL_BUDGET":
						budget_delta -= b_val
						events.append({
							"step": events.size() + 1,
							"type": "IMPOSTOR_STEAL",
							"slot": s_idx,
							"name_key": String(unit.get("name_key", "")),
							"value": b_val,
							"score_after": raw_score
						})
					"SABOTAGE_ADJACENT":
						var blocked_by_shield: bool = false
						for adj_i: int in [s_idx - 1, s_idx + 1]:
							if adj_i >= 0 and adj_i < SLOT_COUNT and not board[adj_i].is_empty():
								if int(board[adj_i].get("shield", 0)) > 0:
									board[adj_i]["shield"] = int(board[adj_i]["shield"]) - 1
									blocked_by_shield = true
									break
						if blocked_by_shield:
							events.append({
								"step": events.size() + 1,
								"type": "CRISIS_BLOCKED",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": b_val,
								"score_after": raw_score
							})
						else:
							raw_score = maxi(0, raw_score - b_val)
							events.append({
								"step": events.size() + 1,
								"type": "IMPOSTOR_SABOTAGE",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": b_val,
								"score_after": raw_score
							})
					_:
						raw_score = maxi(0, raw_score - b_val)
						events.append({
							"step": events.size() + 1,
							"type": "IMPOSTOR_DEFECT",
							"slot": s_idx,
							"name_key": String(unit.get("name_key", "")),
							"value": b_val,
							"score_after": raw_score
						})
		elif dept == "PANTRY":
			# PANTRY does not output direct score; it serves permanent Coffee to the nearest non-PANTRY right ally!
			var p_skill: String = String(unit.get("skill_type", "COFFEE_RIGHT_PERM"))
			var p_val: int = int(unit.get("skill_value", 2)) + pantry_synergy_bonus
			var target_carry: int = _find_nearest_non_pantry_right(s_idx, board)
			match p_skill:
				"COFFEE_ALL_TEMP":
					for j_p: int in range(SLOT_COUNT):
						if not board[j_p].is_empty() and String(board[j_p].get("dept", "")) != "PANTRY":
							board[j_p]["runtime_power"] = int(board[j_p]["runtime_power"]) + p_val
					events.append({
						"step": events.size() + 1,
						"type": "PANTRY_TEAM",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": p_val,
						"score_after": raw_score
					})
				_:
					if target_carry >= 0:
						slot_coffee_deltas[target_carry] += p_val
						board[target_carry]["runtime_power"] = int(board[target_carry]["runtime_power"]) + p_val
						events.append({
							"step": events.size() + 1,
							"type": "PANTRY_COFFEE",
							"slot": s_idx,
							"target_slot": target_carry,
							"name_key": String(unit.get("name_key", "")),
							"value": p_val,
							"score_after": raw_score
						})
						if p_skill == "COFFEE_RIGHT_AND_SHIELD" and events.size() < MAX_STEPS:
							board[target_carry]["shield"] = int(board[target_carry]["shield"]) + 1
							events.append({
								"step": events.size() + 1,
								"type": "OPENING_SHIELD",
								"slot": target_carry,
								"value": 1,
								"score_after": raw_score
							})
					if p_skill == "COFFEE_AND_BUDGET" and events.size() < MAX_STEPS:
						budget_delta += 1
						events.append({
							"step": events.size() + 1,
							"type": "UNIT_BUDGET",
							"slot": s_idx,
							"name_key": String(unit.get("name_key", "")),
							"value": 1,
							"score_after": raw_score
						})
			_maybe_enqueue_sec_followup(s_idx, depth, sec_count, board, action_queue)
		else:
			# Standard scoring employee (AUDIT / COMPLY / SEC / ARCHIVE)
			var gained_score: int = int(unit.get("runtime_power", 3)) + int(act.get("bonus_power", 0))
			var s_type2: String = String(unit.get("skill_type", ""))
			var s_val2: int = int(unit.get("skill_value", 0))

			if act_kind == "SEC_FOLLOW_UP":
				var ratio: float = 1.0 if sec_count >= 4 else 0.5
				var min_score: int = 3 if sec_count >= 4 else 2
				var skill_fup: int = s_val2 if s_type2 == "FOLLOW_UP_STRIKE" else 0
				gained_score = maxi(min_score, maxi(int(round(float(gained_score) * ratio)), skill_fup))
				if s_type2 == "CHAIN_BONUS_SCORE":
					gained_score += s_val2 * depth
				var sr_sec: Dictionary = _apply_score_with_boss_shield(
					gained_score, boss_rule_shields, raw_score, events, s_idx, String(unit.get("name_key", "")), "SEC_CHAIN", depth
				)
				raw_score = int(sr_sec["raw_score"])
				boss_rule_shields = int(sr_sec["boss_rule_shields"])
			elif act_kind == "HANDOFF_ACT":
				var sr_h: Dictionary = _apply_score_with_boss_shield(
					gained_score, boss_rule_shields, raw_score, events, s_idx, String(unit.get("name_key", "")), "UNIT_ACT", depth
				)
				raw_score = int(sr_h["raw_score"])
				boss_rule_shields = int(sr_h["boss_rule_shields"])
			elif act_kind == "CAFFEINE_OVERDRIVE":
				var ov_score: int = int(act.get("bonus_power", gained_score))
				var sr_ov: Dictionary = _apply_score_with_boss_shield(
					ov_score, boss_rule_shields, raw_score, events, s_idx, String(unit.get("name_key", "")), "PANTRY_OVERDRIVE", depth
				)
				raw_score = int(sr_ov["raw_score"])
				boss_rule_shields = int(sr_ov["boss_rule_shields"])
			else:
				if s_type2 == "BUDGET_BONUS_SCORE":
					var eff_b: int = maxi(0, current_budget + budget_delta)
					var capped_steps: int = mini(BUDGET_BONUS_MAX_STEPS, int(eff_b / 4))
					gained_score += capped_steps * s_val2
				elif s_type2 == "SHIELD_SCORE_BONUS":
					var total_sh: int = _count_total_shields(board)
					gained_score += total_sh * s_val2

				var sr_p: Dictionary = _apply_score_with_boss_shield(
					gained_score, boss_rule_shields, raw_score, events, s_idx, String(unit.get("name_key", "")), "UNIT_ACT", depth
				)
				raw_score = int(sr_p["raw_score"])
				boss_rule_shields = int(sr_p["boss_rule_shields"])

				# PANTRY Caffeine Overdrive: heavily caffeinated carry acts twice!
				var total_coffee_on_unit: int = int(unit.get("coffee_bonus", 0)) + slot_coffee_deltas[s_idx]
				var trigger_overdrive: bool = (pantry_count >= 3 and total_coffee_on_unit >= 6) or (pantry_count >= 2 and total_coffee_on_unit >= 8)
				if trigger_overdrive and (depth + 1) <= MAX_CHAIN_DEPTH and events.size() < MAX_STEPS:
					var ov_ratio: float = 1.0 if pantry_count >= 3 else 0.55
					var overdrive_pwr: int = maxi(4, int(round(float(gained_score) * ov_ratio)))
					action_queue.push_front({
						"kind": "CAFFEINE_OVERDRIVE",
						"slot_idx": s_idx,
						"chain_depth": depth + 1,
						"source_slot": s_idx,
						"bonus_power": overdrive_pwr
					})

				# Primary-only secondary effects
				if events.size() < MAX_STEPS:
					match s_type2:
						"GAIN_BUDGET":
							budget_delta += s_val2
							events.append({
								"step": events.size() + 1,
								"type": "UNIT_BUDGET",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": s_val2,
								"score_after": raw_score
							})
						"SHIELD_ADJACENT":
							for adj2: int in [s_idx - 1, s_idx + 1]:
								if adj2 >= 0 and adj2 < SLOT_COUNT and not board[adj2].is_empty() and events.size() < MAX_STEPS:
									board[adj2]["shield"] = int(board[adj2]["shield"]) + s_val2
									events.append({
										"step": events.size() + 1,
										"type": "OPENING_SHIELD",
										"slot": adj2,
										"value": s_val2,
										"score_after": raw_score
									})
						"SHIELD_ALL_SELF":
							for target_i: int in [s_idx, s_idx - 1]:
								if target_i >= 0 and target_i < SLOT_COUNT and not board[target_i].is_empty() and events.size() < MAX_STEPS:
									board[target_i]["shield"] = int(board[target_i]["shield"]) + s_val2
									events.append({
										"step": events.size() + 1,
										"type": "OPENING_SHIELD",
										"slot": target_i,
										"value": s_val2,
										"score_after": raw_score
									})
						"HANDOFF_AND_SHIELD":
							if s_idx + 1 < SLOT_COUNT and not board[s_idx + 1].is_empty() and events.size() < MAX_STEPS:
								board[s_idx + 1]["shield"] = int(board[s_idx + 1]["shield"]) + 1
								events.append({
									"step": events.size() + 1,
									"type": "OPENING_SHIELD",
									"slot": s_idx + 1,
									"value": 1,
									"score_after": raw_score
								})

				# ARCHIVE Handoff ("交接文档"): passes 50%/75% power to right neighbor and triggers extra action!
				if dept == "ARCHIVE" and (s_type2 == "HANDOFF_RIGHT" or s_type2 == "HANDOFF_AND_SHIELD" or archive_count >= 2):
					var next_depth_h: int = depth + 1
					var right_h: int = s_idx + 1
					if next_depth_h <= MAX_CHAIN_DEPTH and right_h < SLOT_COUNT and not board[right_h].is_empty() and events.size() < MAX_STEPS:
						if not bool(board[right_h].get("is_impostor", false)) and String(board[right_h].get("dept", "")) != "PANTRY":
							var pct: float = 0.75 if (s_val2 >= 75 or archive_count >= 4) else 0.50
							var inherited: int = maxi(1, int(round(float(int(unit.get("runtime_power", 3))) * pct)))
							events.append({
								"step": events.size() + 1,
								"type": "ARCHIVE_HANDOFF",
								"slot": s_idx,
								"target_slot": right_h,
								"value": inherited,
								"chain_depth": next_depth_h,
								"score_after": raw_score
							})
							action_queue.push_front({
								"kind": "HANDOFF_ACT",
								"slot_idx": right_h,
								"chain_depth": next_depth_h,
								"source_slot": s_idx,
								"bonus_power": inherited
							})

			_maybe_enqueue_sec_followup(s_idx, depth, sec_count, board, action_queue)

	if circuit_broken:
		events.append({
			"step": events.size() + 1,
			"type": "CIRCUIT_BREAKER",
			"slot": -1,
			"value": MAX_STEPS,
			"score_after": raw_score
		})
		push_warning("BattleSimulator: circuit breaker triggered at MAX_STEPS=%d" % MAX_STEPS)

	# ---------------------------------------------------------
	# Phase 3: CRISIS_EFFECT
	# ---------------------------------------------------------
	if not circuit_broken and events.size() < MAX_STEPS:
		var c_type: String = String(encounter.get("interference_type", "NONE"))
		var c_val: int = int(encounter.get("interference_value", 0))
		match c_type:
			"STRIKE_SLOT_1", "BOSS_AUDIT_SHIELD":
				raw_score = _apply_slot_strike(0, c_val, raw_score, board, events)
			"STRIKE_LAST_SLOT":
				var last_occ: int = _find_last_occupied_slot(board)
				if last_occ >= 0:
					raw_score = _apply_slot_strike(last_occ, c_val, raw_score, board, events)
			"STRIKE_ALL_SLOTS":
				for i_all: int in range(SLOT_COUNT):
					if not board[i_all].is_empty() and events.size() < MAX_STEPS:
						raw_score = _apply_slot_strike(i_all, c_val, raw_score, board, events)
			"MEDIA_AUDIT":
				if has_untamed_unrevealed_impostor:
					reputation_delta -= c_val
					events.append({
						"step": events.size() + 1,
						"type": "CRISIS_MEDIA",
						"slot": -1,
						"value": c_val,
						"score_after": raw_score
					})
			"TAX_LAST_SLOT":
				if last_acting_slot >= 0:
					budget_delta -= c_val
					events.append({
						"step": events.size() + 1,
						"type": "CRISIS_HIT",
						"slot": last_acting_slot,
						"value": c_val,
						"score_after": raw_score
					})
			"TAX_BUDGET":
				budget_delta -= c_val
				events.append({
					"step": events.size() + 1,
					"type": "CRISIS_HIT",
					"slot": -1,
					"value": c_val,
					"score_after": raw_score
				})

	# ---------------------------------------------------------
	# Phase 4: AUDIT MULTIPLIER (Capped Snowball) & EVALUATION
	# ---------------------------------------------------------
	var final_score: int = maxi(0, raw_score)
	if audit_count >= 2:
		var effective_budget: int = maxi(0, current_budget + budget_delta)
		var max_steps_cap: int = AUDIT_MAX_STEPS_4 if audit_count >= 4 else AUDIT_MAX_STEPS_2
		var b_steps: int = mini(max_steps_cap, int(effective_budget / 5))
		var per_step: float = 0.15 if audit_count >= 4 else 0.10
		var mult: float = 1.0 + float(b_steps) * per_step
		if mult > 1.0:
			final_score = int(round(float(final_score) * mult))
			if events.size() < MAX_STEPS:
				events.append({
					"step": events.size() + 1,
					"type": "AUDIT_MULT",
					"slot": -1,
					"mult": mult,
					"value": final_score,
					"score_after": final_score
				})

	var _unused_rng_check: int = rng.randi()

	return {
		"victory": final_score >= target_score,
		"final_score": final_score,
		"target_score": target_score,
		"events": events,
		"budget_delta": budget_delta,
		"reputation_delta": reputation_delta,
		"revealed_slots": revealed_slots,
		"slot_coffee_deltas": slot_coffee_deltas,
		"steps_executed": events.size(),
		"max_depth_reached": max_depth_reached,
		"circuit_broken": circuit_broken
	}


static func _apply_score_with_boss_shield(
	gained_score: int,
	boss_rule_shields: int,
	raw_score: int,
	events: Array[Dictionary],
	s_idx: int,
	name_key: String,
	event_type: String,
	depth: int
) -> Dictionary:
	# Boss Rule Shield halves (50% reduction) one incoming scoring output instead of 100% deleting single-core hits.
	if boss_rule_shields > 0 and gained_score > 0:
		var remaining_shields: int = boss_rule_shields - 1
		var reduced_score: int = int(floor(float(gained_score) * 0.5))
		var new_score: int = raw_score + reduced_score
		events.append({
			"step": events.size() + 1,
			"type": "BOSS_SHIELD_BLOCK",
			"slot": s_idx,
			"name_key": name_key,
			"value": remaining_shields,
			"reduced_score": reduced_score,
			"score_after": new_score
		})
		return {"raw_score": new_score, "boss_rule_shields": remaining_shields}

	var updated_score: int = raw_score + gained_score
	events.append({
		"step": events.size() + 1,
		"type": event_type,
		"slot": s_idx,
		"name_key": name_key,
		"value": gained_score,
		"chain_depth": depth,
		"score_after": updated_score
	})
	return {"raw_score": updated_score, "boss_rule_shields": boss_rule_shields}


static func _find_nearest_non_pantry_right(start_idx: int, board: Array[Dictionary]) -> int:
	for j: int in range(start_idx + 1, SLOT_COUNT):
		if not board[j].is_empty() and String(board[j].get("dept", "")) != "PANTRY":
			return j
	return -1


static func _maybe_enqueue_sec_followup(
	source_idx: int,
	current_depth: int,
	sec_count: int,
	board: Array[Dictionary],
	action_queue: Array[Dictionary]
) -> void:
	var next_depth: int = current_depth + 1
	if next_depth > MAX_CHAIN_DEPTH:
		return
	var right_idx: int = source_idx + 1
	if right_idx >= SLOT_COUNT or board[right_idx].is_empty():
		return
	var neighbor: Dictionary = board[right_idx]
	if bool(neighbor.get("is_impostor", false)):
		return
	var is_sec: bool = String(neighbor.get("dept", "")) == "SEC"
	var has_skill: bool = String(neighbor.get("skill_type", "")) == "FOLLOW_UP_STRIKE"
	if is_sec and (sec_count >= 2 or has_skill):
		action_queue.push_front({
			"kind": "SEC_FOLLOW_UP",
			"slot_idx": right_idx,
			"chain_depth": next_depth,
			"source_slot": source_idx,
			"bonus_power": 0
		})


static func _is_impostor_tamed(slot_idx: int, comply_count: int, board: Array[Dictionary]) -> bool:
	if comply_count < 4:
		return false
	for adj: int in [slot_idx - 1, slot_idx + 1]:
		if adj >= 0 and adj < SLOT_COUNT and not board[adj].is_empty():
			if String(board[adj].get("dept", "")) == "COMPLY" and not bool(board[adj].get("is_impostor", false)):
				return true
	return false


static func _get_adjacent_notary_bonus(slot_idx: int, board: Array[Dictionary]) -> int:
	var bonus: int = 0
	for adj: int in [slot_idx - 1, slot_idx + 1]:
		if adj >= 0 and adj < SLOT_COUNT and not board[adj].is_empty():
			if String(board[adj].get("skill_type", "")) == "TAME_AMPLIFY" and not bool(board[adj].get("is_impostor", false)):
				bonus += int(board[adj].get("skill_value", 2))
	return bonus


static func _count_total_shields(board: Array[Dictionary]) -> int:
	var total: int = 0
	for u: Dictionary in board:
		if not u.is_empty():
			total += int(u.get("shield", 0))
	return total


static func _apply_slot_strike(
	slot_idx: int,
	amount: int,
	raw_score: int,
	board: Array[Dictionary],
	events: Array[Dictionary]
) -> int:
	if slot_idx >= 0 and slot_idx < SLOT_COUNT and not board[slot_idx].is_empty():
		if int(board[slot_idx].get("shield", 0)) > 0:
			board[slot_idx]["shield"] = int(board[slot_idx]["shield"]) - 1
			events.append({
				"step": events.size() + 1,
				"type": "CRISIS_BLOCKED",
				"slot": slot_idx,
				"value": amount,
				"score_after": raw_score
			})
			return raw_score
	var new_score: int = maxi(0, raw_score - amount)
	events.append({
		"step": events.size() + 1,
		"type": "CRISIS_HIT",
		"slot": slot_idx,
		"value": amount,
		"score_after": new_score
	})
	return new_score


static func _find_last_occupied_slot(board: Array[Dictionary]) -> int:
	for i: int in range(SLOT_COUNT - 1, -1, -1):
		if not board[i].is_empty():
			return i
	return -1
