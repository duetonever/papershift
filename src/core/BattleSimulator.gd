class_name BattleSimulator
extends RefCounted

const MAX_STEPS: int = 120
const MAX_CHAIN_DEPTH: int = 3
const SLOT_COUNT: int = 5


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
	var step_count: int = 0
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
	var had_unrevealed_impostor_at_start: bool = false
	for i: int in range(SLOT_COUNT):
		if i < slots.size() and slots[i] is Dictionary and not (slots[i] as Dictionary).is_empty():
			var copy_unit: Dictionary = (slots[i] as Dictionary).duplicate(true)
			copy_unit["runtime_power"] = int(copy_unit.get("power", 3))
			copy_unit["shield"] = 0
			copy_unit["slot_index"] = i
			if bool(copy_unit.get("is_impostor", false)) and not bool(copy_unit.get("revealed_impostor", false)):
				had_unrevealed_impostor_at_start = true
			board.append(copy_unit)
		else:
			board.append({})

	var syn_counts: Dictionary = count_synergies(board)
	var audit_count: int = int(syn_counts.get("AUDIT", 0))
	var comply_count: int = int(syn_counts.get("COMPLY", 0))
	var sec_count: int = int(syn_counts.get("SEC", 0))
	var pantry_count: int = int(syn_counts.get("PANTRY", 0))
	var archive_count: int = int(syn_counts.get("ARCHIVE", 0))

	var pantry_synergy_bonus: int = 3 if pantry_count >= 3 else (1 if pantry_count >= 2 else 0)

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
						if step_count >= MAX_STEPS:
							circuit_broken = true
							break
						board[adj]["shield"] = int(board[adj]["shield"]) + comply_shield_amount
						step_count += 1
						events.append({
							"step": step_count,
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
		if step_count >= MAX_STEPS:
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
				var base_val: int = maxi(int(unit.get("betrayal_value", 3)), int(unit.get("runtime_power", 3)))
				var gained: int = base_val * 2 + notary_bonus
				step_count += 1
				if boss_rule_shields > 0:
					boss_rule_shields -= 1
					events.append({
						"step": step_count,
						"type": "BOSS_SHIELD_BLOCK",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": boss_rule_shields,
						"score_after": raw_score
					})
				else:
					raw_score += gained
					events.append({
						"step": step_count,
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
				step_count += 1
				match b_type:
					"STEAL_BUDGET":
						budget_delta -= b_val
						events.append({
							"step": step_count,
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
								"step": step_count,
								"type": "CRISIS_BLOCKED",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": b_val,
								"score_after": raw_score
							})
						else:
							raw_score = maxi(0, raw_score - b_val)
							events.append({
								"step": step_count,
								"type": "IMPOSTOR_SABOTAGE",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": b_val,
								"score_after": raw_score
							})
					_:
						raw_score = maxi(0, raw_score - b_val)
						events.append({
							"step": step_count,
							"type": "IMPOSTOR_DEFECT",
							"slot": s_idx,
							"name_key": String(unit.get("name_key", "")),
							"value": b_val,
							"score_after": raw_score
						})
		elif dept == "PANTRY":
			# PANTRY does not output direct score; it permanently brews Coffee buffs!
			var p_skill: String = String(unit.get("skill_type", "COFFEE_RIGHT_PERM"))
			var p_val: int = int(unit.get("skill_value", 2)) + pantry_synergy_bonus
			var right_i: int = s_idx + 1
			match p_skill:
				"COFFEE_ALL_TEMP":
					for j_p: int in range(SLOT_COUNT):
						if not board[j_p].is_empty() and String(board[j_p].get("dept", "")) != "PANTRY":
							board[j_p]["runtime_power"] = int(board[j_p]["runtime_power"]) + p_val
					step_count += 1
					events.append({
						"step": step_count,
						"type": "PANTRY_TEAM",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": p_val,
						"score_after": raw_score
					})
				_:
					if right_i < SLOT_COUNT and not board[right_i].is_empty():
						slot_coffee_deltas[right_i] += p_val
						board[right_i]["runtime_power"] = int(board[right_i]["runtime_power"]) + p_val
						step_count += 1
						events.append({
							"step": step_count,
							"type": "PANTRY_COFFEE",
							"slot": s_idx,
							"target_slot": right_i,
							"name_key": String(unit.get("name_key", "")),
							"value": p_val,
							"score_after": raw_score
						})
						if p_skill == "COFFEE_RIGHT_AND_SHIELD" and step_count < MAX_STEPS:
							board[right_i]["shield"] = int(board[right_i]["shield"]) + 1
							step_count += 1
							events.append({
								"step": step_count,
								"type": "OPENING_SHIELD",
								"slot": right_i,
								"value": 1,
								"score_after": raw_score
							})
					if p_skill == "COFFEE_AND_BUDGET" and step_count < MAX_STEPS:
						budget_delta += 1
						step_count += 1
						events.append({
							"step": step_count,
							"type": "UNIT_BUDGET",
							"slot": s_idx,
							"name_key": String(unit.get("name_key", "")),
							"value": 1,
							"score_after": raw_score
						})
			# PANTRY action still counts as a left-ally action for SEC follow-up!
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
				step_count += 1
				if boss_rule_shields > 0:
					boss_rule_shields -= 1
					events.append({
						"step": step_count,
						"type": "BOSS_SHIELD_BLOCK",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": boss_rule_shields,
						"score_after": raw_score
					})
				else:
					raw_score += gained_score
					events.append({
						"step": step_count,
						"type": "SEC_CHAIN",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": gained_score,
						"chain_depth": depth,
						"score_after": raw_score
					})
			elif act_kind == "HANDOFF_ACT":
				step_count += 1
				if boss_rule_shields > 0:
					boss_rule_shields -= 1
					events.append({
						"step": step_count,
						"type": "BOSS_SHIELD_BLOCK",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": boss_rule_shields,
						"score_after": raw_score
					})
				else:
					raw_score += gained_score
					events.append({
						"step": step_count,
						"type": "UNIT_ACT",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": gained_score,
						"chain_depth": depth,
						"score_after": raw_score
					})
			else:
				if s_type2 == "BUDGET_BONUS_SCORE":
					var eff_b: int = maxi(0, current_budget + budget_delta)
					gained_score += int(eff_b / 4) * s_val2
				elif s_type2 == "SHIELD_SCORE_BONUS":
					var total_sh: int = _count_total_shields(board)
					gained_score += total_sh * s_val2

				step_count += 1
				if boss_rule_shields > 0:
					boss_rule_shields -= 1
					events.append({
						"step": step_count,
						"type": "BOSS_SHIELD_BLOCK",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": boss_rule_shields,
						"score_after": raw_score
					})
				else:
					raw_score += gained_score
					events.append({
						"step": step_count,
						"type": "UNIT_ACT",
						"slot": s_idx,
						"name_key": String(unit.get("name_key", "")),
						"value": gained_score,
						"chain_depth": depth,
						"score_after": raw_score
					})

				# Primary-only secondary effects
				if step_count < MAX_STEPS:
					match s_type2:
						"GAIN_BUDGET":
							budget_delta += s_val2
							step_count += 1
							events.append({
								"step": step_count,
								"type": "UNIT_BUDGET",
								"slot": s_idx,
								"name_key": String(unit.get("name_key", "")),
								"value": s_val2,
								"score_after": raw_score
							})
						"SHIELD_ADJACENT":
							for adj2: int in [s_idx - 1, s_idx + 1]:
								if adj2 >= 0 and adj2 < SLOT_COUNT and not board[adj2].is_empty() and step_count < MAX_STEPS:
									board[adj2]["shield"] = int(board[adj2]["shield"]) + s_val2
									step_count += 1
									events.append({
										"step": step_count,
										"type": "OPENING_SHIELD",
										"slot": adj2,
										"value": s_val2,
										"score_after": raw_score
									})
						"SHIELD_ALL_SELF":
							for target_i: int in [s_idx, s_idx - 1]:
								if target_i >= 0 and target_i < SLOT_COUNT and not board[target_i].is_empty() and step_count < MAX_STEPS:
									board[target_i]["shield"] = int(board[target_i]["shield"]) + s_val2
									step_count += 1
									events.append({
										"step": step_count,
										"type": "OPENING_SHIELD",
										"slot": target_i,
										"value": s_val2,
										"score_after": raw_score
									})
						"HANDOFF_AND_SHIELD":
							if s_idx + 1 < SLOT_COUNT and not board[s_idx + 1].is_empty() and step_count < MAX_STEPS:
								board[s_idx + 1]["shield"] = int(board[s_idx + 1]["shield"]) + 1
								step_count += 1
								events.append({
									"step": step_count,
									"type": "OPENING_SHIELD",
									"slot": s_idx + 1,
									"value": 1,
									"score_after": raw_score
								})

				# ARCHIVE Handoff ("交接文档"): passes 50%/75% power to right neighbor and triggers extra action!
				if dept == "ARCHIVE" and (s_type2 == "HANDOFF_RIGHT" or s_type2 == "HANDOFF_AND_SHIELD" or archive_count >= 2):
					var next_depth_h: int = depth + 1
					var right_h: int = s_idx + 1
					if next_depth_h <= MAX_CHAIN_DEPTH and right_h < SLOT_COUNT and not board[right_h].is_empty() and step_count < MAX_STEPS:
						if not bool(board[right_h].get("is_impostor", false)):
							var pct: float = 0.75 if (s_val2 >= 75 or archive_count >= 4) else 0.50
							var inherited: int = maxi(1, int(round(float(int(unit.get("runtime_power", 3))) * pct)))
							step_count += 1
							events.append({
								"step": step_count,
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

			# SEC Follow-up check (guarded by MAX_CHAIN_DEPTH)
			_maybe_enqueue_sec_followup(s_idx, depth, sec_count, board, action_queue)

	if circuit_broken:
		events.append({
			"step": step_count,
			"type": "CIRCUIT_BREAKER",
			"slot": -1,
			"value": MAX_STEPS,
			"score_after": raw_score
		})
		push_warning("BattleSimulator: circuit breaker triggered at MAX_STEPS=%d" % MAX_STEPS)

	# ---------------------------------------------------------
	# Phase 3: CRISIS_EFFECT
	# ---------------------------------------------------------
	if not circuit_broken and step_count < MAX_STEPS:
		var c_type: String = String(encounter.get("interference_type", "NONE"))
		var c_val: int = int(encounter.get("interference_value", 0))
		match c_type:
			"STRIKE_SLOT_1", "BOSS_AUDIT_SHIELD":
				raw_score = _apply_slot_strike(0, c_val, raw_score, board, events, step_count)
				step_count = events.size()
			"STRIKE_LAST_SLOT":
				var last_occ: int = _find_last_occupied_slot(board)
				if last_occ >= 0:
					raw_score = _apply_slot_strike(last_occ, c_val, raw_score, board, events, step_count)
					step_count = events.size()
			"STRIKE_ALL_SLOTS":
				for i_all: int in range(SLOT_COUNT):
					if not board[i_all].is_empty() and step_count < MAX_STEPS:
						raw_score = _apply_slot_strike(i_all, c_val, raw_score, board, events, step_count)
						step_count = events.size()
			"MEDIA_AUDIT":
				if had_unrevealed_impostor_at_start:
					reputation_delta -= c_val
					step_count += 1
					events.append({
						"step": step_count,
						"type": "CRISIS_MEDIA",
						"slot": -1,
						"value": c_val,
						"score_after": raw_score
					})
			"TAX_LAST_SLOT":
				if last_acting_slot >= 0:
					budget_delta -= c_val
					step_count += 1
					events.append({
						"step": step_count,
						"type": "CRISIS_HIT",
						"slot": last_acting_slot,
						"value": c_val,
						"score_after": raw_score
					})
			"TAX_BUDGET":
				budget_delta -= c_val
				step_count += 1
				events.append({
					"step": step_count,
					"type": "CRISIS_HIT",
					"slot": -1,
					"value": c_val,
					"score_after": raw_score
				})

	# ---------------------------------------------------------
	# Phase 4: AUDIT MULTIPLIER & EVALUATION
	# ---------------------------------------------------------
	var final_score: int = maxi(0, raw_score)
	if audit_count >= 2:
		var effective_budget: int = maxi(0, current_budget + budget_delta)
		var b_steps: int = int(effective_budget / 5)
		var per_step: float = 0.20 if audit_count >= 4 else 0.10
		var mult: float = 1.0 + float(b_steps) * per_step
		if mult > 1.0:
			final_score = int(round(float(final_score) * mult))
			if step_count < MAX_STEPS:
				step_count += 1
				events.append({
					"step": step_count,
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
		"steps_executed": step_count,
		"max_depth_reached": max_depth_reached,
		"circuit_broken": circuit_broken
	}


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
	events: Array[Dictionary],
	step_count: int
) -> int:
	var next_step: int = step_count + 1
	if slot_idx >= 0 and slot_idx < SLOT_COUNT and not board[slot_idx].is_empty():
		if int(board[slot_idx].get("shield", 0)) > 0:
			board[slot_idx]["shield"] = int(board[slot_idx]["shield"]) - 1
			events.append({
				"step": next_step,
				"type": "CRISIS_BLOCKED",
				"slot": slot_idx,
				"value": amount,
				"score_after": raw_score
			})
			return raw_score
	var new_score: int = maxi(0, raw_score - amount)
	events.append({
		"step": next_step,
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
