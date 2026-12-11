class_name BattleSimulator
extends RefCounted

const MAX_STEPS: int = 120
const MAX_CHAIN_DEPTH: int = 3
const SLOT_COUNT: int = 5
const AUDIT_MAX_STEPS_2: int = 6
const AUDIT_MAX_STEPS_4: int = 8
const BUDGET_BONUS_MAX_STEPS: int = 5


static func count_synergies(slots: Array) -> Dictionary:
	var counts: Dictionary = {"AUDIT": 0, "COMPLY": 0, "SEC": 0, "PANTRY": 0, "ARCHIVE": 0}
	for slot_item: Variant in slots:
		if slot_item is Dictionary and not (slot_item as Dictionary).is_empty():
			var dept: String = String((slot_item as Dictionary).get("dept", ""))
			if counts.has(dept):
				counts[dept] = int(counts[dept]) + 1
	return counts


static func _push_ev(events: Array[Dictionary], ev_type: String, slot: int, val: int, score_after: int, extra: Dictionary = {}) -> void:
	var ev: Dictionary = {"step": events.size() + 1, "type": ev_type, "slot": slot, "value": val, "score_after": score_after}
	for k: Variant in extra.keys():
		ev[k] = extra[k]
	events.append(ev)


static func simulate(slots: Array, encounter: Dictionary, current_budget: int, _data: DataLoader, rng_seed: int = 12345) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed

	var events: Array[Dictionary] = []
	var max_depth_reached: int = 0
	var circuit_broken: bool = false
	var target_score: int = int(encounter.get("target_score", 12))
	var boss_shields: int = int(encounter.get("boss_rule_shields", 0))
	var raw_score: int = 0
	var budget_delta: int = 0
	var reputation_delta: int = 0
	var revealed_slots: Array[int] = []
	var slot_coffee_deltas: Array[int] = [0, 0, 0, 0, 0]

	var board: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		if i < slots.size() and slots[i] is Dictionary and not (slots[i] as Dictionary).is_empty():
			var copy_u: Dictionary = (slots[i] as Dictionary).duplicate(true)
			copy_u["runtime_power"] = int(copy_u.get("power", 3))
			copy_u["shield"] = 0
			copy_u["slot_index"] = i
			board.append(copy_u)
		else:
			board.append({})

	var syn: Dictionary = count_synergies(board)
	var audit_cnt: int = int(syn.get("AUDIT", 0))
	var comply_cnt: int = int(syn.get("COMPLY", 0))
	var sec_cnt: int = int(syn.get("SEC", 0))
	var pantry_cnt: int = int(syn.get("PANTRY", 0))
	var archive_cnt: int = int(syn.get("ARCHIVE", 0))

	var has_untamed_impostor: bool = false
	for i_imp: int in range(SLOT_COUNT):
		if not board[i_imp].is_empty() and bool(board[i_imp].get("is_impostor", false)) and not bool(board[i_imp].get("revealed_impostor", false)):
			if not _is_impostor_tamed(i_imp, comply_cnt, board):
				has_untamed_impostor = true

	var pantry_bonus: int = 3 if pantry_cnt >= 3 else (2 if pantry_cnt >= 2 else 0)
	var comply_shield: int = 2 if comply_cnt >= 4 else (1 if comply_cnt >= 2 else 0)

	# Phase 1: OPENING (Synergy Shields & Passive Team Buffs)
	if comply_shield > 0:
		for i: int in range(SLOT_COUNT):
			if board[i].is_empty() or String(board[i].get("dept", "")) != "COMPLY" or bool(board[i].get("is_impostor", false)):
				continue
			for adj: int in [i - 1, i + 1]:
				if adj >= 0 and adj < SLOT_COUNT and not board[adj].is_empty():
					if events.size() >= MAX_STEPS:
						circuit_broken = true
						break
					board[adj]["shield"] = int(board[adj]["shield"]) + comply_shield
					_push_ev(events, "OPENING_SHIELD", adj, comply_shield, raw_score)

	for i: int in range(SLOT_COUNT):
		if board[i].is_empty() or bool(board[i].get("is_impostor", false)):
			continue
		var s_type: String = String(board[i].get("skill_type", ""))
		var s_val: int = int(board[i].get("skill_value", 0))
		match s_type:
			"FRONT_BONUS":
				if i == 0:
					board[i]["runtime_power"] = int(board[i]["runtime_power"]) + s_val
			"TEAM_SEC_BOOST", "TEAM_ARCHIVE_BOOST":
				var target_dept: String = "SEC" if s_type == "TEAM_SEC_BOOST" else "ARCHIVE"
				for j: int in range(SLOT_COUNT):
					if not board[j].is_empty() and String(board[j].get("dept", "")) == target_dept and not bool(board[j].get("is_impostor", false)):
						board[j]["runtime_power"] = int(board[j]["runtime_power"]) + s_val
			"ARCHIVE_CLUE_BOOST":
				if archive_cnt >= 2:
					board[i]["runtime_power"] = int(board[i]["runtime_power"]) + s_val

	# Phase 2: SHIFT_ACTIONS (Discrete Event Queue + Dual Fuse)
	var queue: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		if not board[i].is_empty():
			queue.append({"kind": "PRIMARY", "slot_idx": i, "chain_depth": 0, "source_slot": i, "bonus_power": 0})

	var last_acting_slot: int = -1
	while not queue.is_empty():
		if events.size() >= MAX_STEPS:
			circuit_broken = true
			break
		var act: Dictionary = queue.pop_front()
		var depth: int = int(act.get("chain_depth", 0))
		var s_idx: int = int(act.get("slot_idx", -1))
		if depth > MAX_CHAIN_DEPTH or s_idx < 0 or s_idx >= SLOT_COUNT or board[s_idx].is_empty():
			continue
		max_depth_reached = maxi(max_depth_reached, depth)

		var unit: Dictionary = board[s_idx]
		var name_k: String = String(unit.get("name_key", ""))
		var act_kind: String = String(act.get("kind", "PRIMARY"))
		var dept: String = String(unit.get("dept", ""))
		last_acting_slot = s_idx

		if bool(unit.get("is_impostor", false)):
			unit["revealed_impostor"] = true
			if not revealed_slots.has(s_idx):
				revealed_slots.append(s_idx)
			if _is_impostor_tamed(s_idx, comply_cnt, board):
				var base_val: int = int(unit.get("betrayal_value", 3)) + int(unit.get("runtime_power", 3))
				var gained: int = base_val * 2 + _get_adjacent_notary_bonus(s_idx, board) + _count_total_shields(board)
				raw_score += gained
				_push_ev(events, "IMPOSTOR_TAMED", s_idx, gained, raw_score, {"name_key": name_k, "chain_depth": depth})
				_maybe_enqueue_sec_followup(s_idx, depth, sec_cnt, board, queue)
			else:
				var b_type: String = String(unit.get("impostor_betrayal", "DEFECT_SCORE"))
				var b_val: int = int(unit.get("betrayal_value", 3)) + maxi(0, slot_coffee_deltas[s_idx])
				match b_type:
					"STEAL_BUDGET":
						budget_delta -= b_val
						_push_ev(events, "IMPOSTOR_STEAL", s_idx, b_val, raw_score, {"name_key": name_k})
					"SABOTAGE_ADJACENT":
						var blocked: bool = false
						for adj_i: int in [s_idx - 1, s_idx + 1]:
							if adj_i >= 0 and adj_i < SLOT_COUNT and not board[adj_i].is_empty() and int(board[adj_i].get("shield", 0)) > 0:
								board[adj_i]["shield"] = int(board[adj_i]["shield"]) - 1
								blocked = true
								break
						if blocked:
							_push_ev(events, "CRISIS_BLOCKED", s_idx, b_val, raw_score, {"name_key": name_k})
						else:
							raw_score = maxi(0, raw_score - b_val)
							_push_ev(events, "IMPOSTOR_SABOTAGE", s_idx, b_val, raw_score, {"name_key": name_k})
					_:
						raw_score = maxi(0, raw_score - b_val)
						_push_ev(events, "IMPOSTOR_DEFECT", s_idx, b_val, raw_score, {"name_key": name_k})
		elif dept == "PANTRY":
			var p_skill: String = String(unit.get("skill_type", "COFFEE_RIGHT_PERM"))
			var p_val: int = int(unit.get("skill_value", 2)) + pantry_bonus
			if p_skill == "COFFEE_ALL_TEMP":
				for j_p: int in range(SLOT_COUNT):
					if not board[j_p].is_empty() and String(board[j_p].get("dept", "")) != "PANTRY":
						board[j_p]["runtime_power"] = int(board[j_p]["runtime_power"]) + p_val
				_push_ev(events, "PANTRY_TEAM", s_idx, p_val, raw_score, {"name_key": name_k})
			else:
				var carry: int = _find_nearest_non_pantry_right(s_idx, board)
				if carry >= 0:
					slot_coffee_deltas[carry] += p_val
					board[carry]["runtime_power"] = int(board[carry]["runtime_power"]) + p_val
					_push_ev(events, "PANTRY_COFFEE", s_idx, p_val, raw_score, {"target_slot": carry, "name_key": name_k})
					if p_skill == "COFFEE_RIGHT_AND_SHIELD" and events.size() < MAX_STEPS:
						board[carry]["shield"] = int(board[carry]["shield"]) + 1
						_push_ev(events, "OPENING_SHIELD", carry, 1, raw_score)
				if p_skill == "COFFEE_AND_BUDGET" and events.size() < MAX_STEPS:
					budget_delta += 1
					_push_ev(events, "UNIT_BUDGET", s_idx, 1, raw_score, {"name_key": name_k})
			_maybe_enqueue_sec_followup(s_idx, depth, sec_cnt, board, queue)
		else:
			var gained_score: int = int(unit.get("runtime_power", 3)) + int(act.get("bonus_power", 0))
			var s_type2: String = String(unit.get("skill_type", ""))
			var s_val2: int = int(unit.get("skill_value", 0))
			var ev_kind: String = "UNIT_ACT"
			if act_kind == "SEC_FOLLOW_UP":
				ev_kind = "SEC_CHAIN"
				var ratio: float = 1.0 if sec_cnt >= 4 else 0.5
				var skill_fup: int = s_val2 if s_type2 == "FOLLOW_UP_STRIKE" else 0
				gained_score = maxi(3 if sec_cnt >= 4 else 2, maxi(int(round(float(gained_score) * ratio)), skill_fup))
				if s_type2 == "CHAIN_BONUS_SCORE":
					gained_score += s_val2 * depth
			elif act_kind == "CAFFEINE_OVERDRIVE":
				ev_kind = "PANTRY_OVERDRIVE"
				gained_score = int(act.get("bonus_power", gained_score))
			elif act_kind == "PRIMARY":
				if s_type2 == "BUDGET_BONUS_SCORE":
					gained_score += mini(BUDGET_BONUS_MAX_STEPS, int(maxi(0, current_budget + budget_delta) / 4)) * s_val2
				elif s_type2 == "SHIELD_SCORE_BONUS":
					gained_score += _count_total_shields(board) * s_val2

			var sr: Dictionary = _apply_score_with_boss_shield(gained_score, boss_shields, raw_score, events, s_idx, name_k, ev_kind, depth)
			raw_score = int(sr["raw_score"])
			boss_shields = int(sr["boss_rule_shields"])

			if act_kind == "PRIMARY":
				var total_coffee: int = int(unit.get("coffee_bonus", 0)) + slot_coffee_deltas[s_idx]
				var trigger_ov: bool = (pantry_cnt >= 3 and total_coffee >= 6) or (pantry_cnt >= 2 and total_coffee >= 8)
				if trigger_ov and (depth + 1) <= MAX_CHAIN_DEPTH and events.size() < MAX_STEPS:
					var ov_pwr: int = maxi(4, int(round(float(gained_score) * (1.0 if pantry_cnt >= 3 else 0.55))))
					queue.push_front({"kind": "CAFFEINE_OVERDRIVE", "slot_idx": s_idx, "chain_depth": depth + 1, "source_slot": s_idx, "bonus_power": ov_pwr})

				if events.size() < MAX_STEPS:
					match s_type2:
						"GAIN_BUDGET":
							budget_delta += s_val2
							_push_ev(events, "UNIT_BUDGET", s_idx, s_val2, raw_score, {"name_key": name_k})
						"SHIELD_ADJACENT", "SHIELD_ALL_SELF", "HANDOFF_AND_SHIELD":
							var targets: Array = [s_idx - 1, s_idx + 1] if s_type2 == "SHIELD_ADJACENT" else ([s_idx, s_idx - 1] if s_type2 == "SHIELD_ALL_SELF" else [s_idx + 1])
							var sh_add: int = 1 if s_type2 == "HANDOFF_AND_SHIELD" else s_val2
							for t_v: Variant in targets:
								var t_i: int = int(t_v)
								if t_i >= 0 and t_i < SLOT_COUNT and not board[t_i].is_empty() and events.size() < MAX_STEPS:
									board[t_i]["shield"] = int(board[t_i]["shield"]) + sh_add
									_push_ev(events, "OPENING_SHIELD", t_i, sh_add, raw_score)

				if dept == "ARCHIVE" and (s_type2 in ["HANDOFF_RIGHT", "HANDOFF_AND_SHIELD"] or archive_cnt >= 2):
					var next_d: int = depth + 1
					var r_h: int = s_idx + 1
					if next_d <= MAX_CHAIN_DEPTH and r_h < SLOT_COUNT and not board[r_h].is_empty() and events.size() < MAX_STEPS:
						if not bool(board[r_h].get("is_impostor", false)) and String(board[r_h].get("dept", "")) != "PANTRY":
							var inherited: int = maxi(1, int(round(float(int(unit.get("runtime_power", 3))) * (0.75 if (s_val2 >= 75 or archive_cnt >= 4) else 0.50))))
							_push_ev(events, "ARCHIVE_HANDOFF", s_idx, inherited, raw_score, {"target_slot": r_h, "chain_depth": next_d})
							queue.push_front({"kind": "HANDOFF_ACT", "slot_idx": r_h, "chain_depth": next_d, "source_slot": s_idx, "bonus_power": inherited})

			_maybe_enqueue_sec_followup(s_idx, depth, sec_cnt, board, queue)

	if circuit_broken:
		_push_ev(events, "CIRCUIT_BREAKER", -1, MAX_STEPS, raw_score)
		push_warning("BattleSimulator: circuit breaker triggered at MAX_STEPS=%d" % MAX_STEPS)

	# Phase 3: CRISIS_EFFECT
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
				if has_untamed_impostor:
					reputation_delta -= c_val
					_push_ev(events, "CRISIS_MEDIA", -1, c_val, raw_score)
			"TAX_LAST_SLOT":
				if last_acting_slot >= 0:
					budget_delta -= c_val
					_push_ev(events, "CRISIS_HIT", last_acting_slot, c_val, raw_score)
			"TAX_BUDGET":
				budget_delta -= c_val
				_push_ev(events, "CRISIS_HIT", -1, c_val, raw_score)

	# Phase 4: AUDIT MULTIPLIER & EVALUATION
	var final_score: int = maxi(0, raw_score)
	if audit_cnt >= 2:
		var b_steps: int = mini(AUDIT_MAX_STEPS_4 if audit_cnt >= 4 else AUDIT_MAX_STEPS_2, int(maxi(0, current_budget + budget_delta) / 5))
		var mult: float = 1.0 + float(b_steps) * (0.15 if audit_cnt >= 4 else 0.10)
		if mult > 1.0:
			final_score = int(round(float(final_score) * mult))
			if events.size() < MAX_STEPS:
				_push_ev(events, "AUDIT_MULT", -1, final_score, final_score, {"mult": mult})

	var _unused_rng_check: int = rng.randi()
	return {
		"victory": final_score >= target_score, "final_score": final_score, "target_score": target_score,
		"events": events, "budget_delta": budget_delta, "reputation_delta": reputation_delta,
		"revealed_slots": revealed_slots, "slot_coffee_deltas": slot_coffee_deltas,
		"steps_executed": events.size(), "max_depth_reached": max_depth_reached, "circuit_broken": circuit_broken,
	}


static func _apply_score_with_boss_shield(gained: int, boss_shields: int, raw_score: int, events: Array[Dictionary], s_idx: int, name_k: String, ev_type: String, depth: int) -> Dictionary:
	if boss_shields > 0 and gained > 0:
		var rem: int = boss_shields - 1
		var reduced: int = int(floor(float(gained) * 0.5))
		var new_score: int = raw_score + reduced
		_push_ev(events, "BOSS_SHIELD_BLOCK", s_idx, rem, new_score, {"name_key": name_k, "reduced_score": reduced})
		return {"raw_score": new_score, "boss_rule_shields": rem}
	var updated: int = raw_score + gained
	_push_ev(events, ev_type, s_idx, gained, updated, {"name_key": name_k, "chain_depth": depth})
	return {"raw_score": updated, "boss_rule_shields": boss_shields}


static func _find_nearest_non_pantry_right(start_idx: int, board: Array[Dictionary]) -> int:
	for j: int in range(start_idx + 1, SLOT_COUNT):
		if not board[j].is_empty() and String(board[j].get("dept", "")) != "PANTRY":
			return j
	return -1


static func _maybe_enqueue_sec_followup(src_idx: int, depth: int, sec_cnt: int, board: Array[Dictionary], queue: Array[Dictionary]) -> void:
	var next_d: int = depth + 1
	var r_idx: int = src_idx + 1
	if next_d > MAX_CHAIN_DEPTH or r_idx >= SLOT_COUNT or board[r_idx].is_empty() or bool(board[r_idx].get("is_impostor", false)):
		return
	var nb: Dictionary = board[r_idx]
	if String(nb.get("dept", "")) == "SEC" and (sec_cnt >= 2 or String(nb.get("skill_type", "")) == "FOLLOW_UP_STRIKE"):
		queue.push_front({"kind": "SEC_FOLLOW_UP", "slot_idx": r_idx, "chain_depth": next_d, "source_slot": src_idx, "bonus_power": 0})


static func _is_impostor_tamed(slot_idx: int, comply_cnt: int, board: Array[Dictionary]) -> bool:
	if comply_cnt < 4:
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


static func _apply_slot_strike(slot_idx: int, amount: int, raw_score: int, board: Array[Dictionary], events: Array[Dictionary]) -> int:
	if slot_idx >= 0 and slot_idx < SLOT_COUNT and not board[slot_idx].is_empty() and int(board[slot_idx].get("shield", 0)) > 0:
		board[slot_idx]["shield"] = int(board[slot_idx]["shield"]) - 1
		_push_ev(events, "CRISIS_BLOCKED", slot_idx, amount, raw_score)
		return raw_score
	var new_score: int = maxi(0, raw_score - amount)
	_push_ev(events, "CRISIS_HIT", slot_idx, amount, new_score)
	return new_score


static func _find_last_occupied_slot(board: Array[Dictionary]) -> int:
	for i: int in range(SLOT_COUNT - 1, -1, -1):
		if not board[i].is_empty():
			return i
	return -1
