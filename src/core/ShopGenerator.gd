class_name ShopGenerator
extends RefCounted

const SHOP_SIZE: int = 3
const GOLD_BAIT_CHANCE: float = 0.25
const GOLD_IMPOSTOR_PROB: float = 0.65
const FIRST_ROLL_NORMAL_IMPOSTOR_PROB: float = 0.30
const REROLL_NORMAL_IMPOSTOR_PROB: float = 0.15


static func pick_daily_rules(day: int, data: DataLoader, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	var used_groups: Dictionary = {}
	var stamp_cands: Array[Dictionary] = []
	var other_cands: Array[Dictionary] = []
	for rule: Dictionary in data.daily_rules:
		if int(rule.get("min_day", 1)) <= day:
			(stamp_cands if String(rule.get("rule_type", "")) == "DEPT_STAMP" else other_cands).append(rule)

	if not stamp_cands.is_empty():
		var r: Dictionary = stamp_cands[rng.randi_range(0, stamp_cands.size() - 1)]
		selected.append(r)
		used_groups[String(r.get("conflict_group", ""))] = true

	var target_count: int = 1 if day == 1 else (2 if day <= 5 else 3)
	var safety: int = 0
	while selected.size() < target_count and not other_cands.is_empty() and safety < 48:
		safety += 1
		var cand: Dictionary = other_cands[rng.randi_range(0, other_cands.size() - 1)]
		var grp: String = String(cand.get("conflict_group", ""))
		if not used_groups.has(grp):
			selected.append(cand)
			used_groups[grp] = true
	return selected


static func generate_shop(day: int, is_first_roll: bool, active_rules: Array[Dictionary], data: DataLoader, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if data.unit_list.is_empty():
		return offers
	var guaranteed_valid_slot: int = rng.randi_range(0, SHOP_SIZE - 1) if is_first_roll else -1
	var gold_count: int = 0
	for i: int in range(SHOP_SIZE):
		var unit_def: Dictionary = data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)]
		var is_gold: bool = (gold_count < 2) and (rng.randf() < GOLD_BAIT_CHANCE)
		if is_gold:
			gold_count += 1
		var is_impostor: bool = false
		if i != guaranteed_valid_slot:
			var prob: float = GOLD_IMPOSTOR_PROB if is_gold else (FIRST_ROLL_NORMAL_IMPOSTOR_PROB if is_first_roll else REROLL_NORMAL_IMPOSTOR_PROB)
			is_impostor = rng.randf() < prob
		offers.append(_build_candidate(i, day, unit_def, is_gold, is_impostor, active_rules, data.forgery_pools, rng))
	return offers


static func _build_candidate(shop_index: int, day: int, unit_def: Dictionary, is_gold: bool, is_impostor: bool, active_rules: Array[Dictionary], forgery_pools: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var dept: String = String(unit_def.get("dept", "AUDIT"))
	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	var official_stamp: Dictionary = dept_stamps.get(dept, {"color": "blue", "shape": "circle", "prefix": "AUD"})
	var prefix: String = String(official_stamp.get("prefix", String(unit_def.get("badge_prefix", "AUD"))))
	var stamp_color: String = String(official_stamp.get("color", "blue"))
	var stamp_shape: String = String(official_stamp.get("shape", "circle"))
	for rule: Dictionary in active_rules:
		if String(rule.get("rule_type", "")) == "DEPT_STAMP":
			var td: String = String(rule.get("target_dept", ""))
			if td == "" or td == dept:
				var p: Dictionary = rule.get("param", {})
				stamp_color = String(p.get("color", stamp_color))
				stamp_shape = String(p.get("shape", stamp_shape))

	var base_cost: int = int(unit_def.get("cost", 3))
	var base_power: int = int(unit_def.get("base_power", 3))
	var dossier: Dictionary = {
		"shop_index": shop_index, "unit_id": String(unit_def.get("id", "")),
		"name_key": String(unit_def.get("name_key", "")), "dept": dept,
		"badge_code": prefix + "-" + _generate_valid_badge_number(dept, active_rules, rng),
		"expiry_date": _generate_valid_expiry(dept, active_rules, rng),
		"org_key": String(forgery_pools.get("official_org_key", "ORG_OFFICIAL")),
		"stamp_color": stamp_color, "stamp_shape": stamp_shape, "stamp_upside_down": false,
		"cost": maxi(1, base_cost - 1) if is_gold else base_cost,
		"power": int(ceil(float(base_power) * 1.3)) if (is_gold and base_power > 0) else base_power,
		"coffee_bonus": 0, "skill_type": String(unit_def.get("skill_type", "")),
		"skill_value": int(unit_def.get("skill_value", 0)) + (1 if (is_gold and dept == "PANTRY") else 0),
		"skill_desc_key": String(unit_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(unit_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(unit_def.get("betrayal_value", 3)),
		"color_hex": String(unit_def.get("color_hex", "#4A5568")),
		"is_gold_bait": is_gold, "is_impostor": is_impostor,
		"revealed_impostor": false, "processed": false, "clue_field": "",
	}

	if is_impostor:
		_inject_forgery(dossier, day, active_rules, forgery_pools, rng)
		if bool(ForgeryValidator.validate_dossier(dossier, active_rules, forgery_pools).get("is_valid", true)):
			dossier["stamp_upside_down"] = true
	else:
		var check_valid: Dictionary = ForgeryValidator.validate_dossier(dossier, active_rules, forgery_pools)
		if not bool(check_valid.get("is_valid", false)):
			push_error("ShopGenerator: generated valid dossier failed validator: " + str(check_valid.get("reasons", [])))
	return dossier


static func _generate_valid_badge_number(dept: String, active_rules: Array[Dictionary], rng: RandomNumberGenerator) -> String:
	for _attempt: int in range(250):
		var num: int = rng.randi_range(100, 999)
		var s: String = str(num)
		var ok: bool = true
		for rule: Dictionary in active_rules:
			var td: String = String(rule.get("target_dept", ""))
			if td != "" and td != dept:
				continue
			var r_type: String = String(rule.get("rule_type", ""))
			if not (r_type in ["BAN_BADGE_LAST_DIGIT", "BAN_BADGE_FIRST_DIGIT", "BADGE_PARITY"]):
				continue
			var p: String = str(rule.get("param", ""))
			if (r_type == "BAN_BADGE_LAST_DIGIT" and s.ends_with(p)) or (r_type == "BAN_BADGE_FIRST_DIGIT" and s.begins_with(p)) or (r_type == "BADGE_PARITY" and ((p == "even" and (num % 2) != 0) or (p == "odd" and (num % 2) == 0))):
				ok = false
				break
		if ok:
			return s
	return "258"


static func _generate_valid_expiry(dept: String, active_rules: Array[Dictionary], rng: RandomNumberGenerator) -> String:
	var min_year: int = 2027
	for rule: Dictionary in active_rules:
		var td: String = String(rule.get("target_dept", ""))
		if (td == "" or td == dept) and String(rule.get("rule_type", "")) == "MIN_EXPIRY_YEAR":
			min_year = maxi(min_year, int(rule.get("param", 2027)))
	return "%04d-%02d" % [rng.randi_range(min_year, maxi(min_year + 2, 2031)), rng.randi_range(1, 12)]


static func _injectable_daily_rules(dept: String, active_rules: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rule: Dictionary in active_rules:
		var td: String = String(rule.get("target_dept", ""))
		if String(rule.get("rule_type", "")) != "DEPT_STAMP" and (td == "" or td == dept):
			out.append(rule)
	return out


static func _inject_forgery(dossier: Dictionary, day: int, active_rules: Array[Dictionary], forgery_pools: Dictionary, rng: RandomNumberGenerator) -> void:
	var dept: String = String(dossier["dept"])
	var daily_cands: Array[Dictionary] = _injectable_daily_rules(dept, active_rules)
	var available: Array[String] = ["STAMP_ANOMALY", "INVALID_DATE"]
	if day >= 2 and not daily_cands.is_empty():
		available.append("DAILY_RULE_VIOLATION")
	if day >= 3:
		available.append("DEPT_BADGE_MISMATCH")
	if day >= 4:
		available.append("SEMANTIC_ABSURDITY")
	_apply_single_mutation(dossier, available[rng.randi_range(0, available.size() - 1)], daily_cands, forgery_pools, rng)


static func _apply_single_mutation(dossier: Dictionary, forgery_type: String, daily_cands: Array[Dictionary], forgery_pools: Dictionary, rng: RandomNumberGenerator) -> void:
	match forgery_type:
		"STAMP_ANOMALY":
			var mode: int = rng.randi_range(0, 2)
			if mode == 0:
				dossier["stamp_shape"] = "square" if String(dossier["stamp_shape"]) == "circle" else "circle"
			elif mode == 1:
				var cur_c: String = String(dossier["stamp_color"])
				var others: Array[String] = []
				for c: Variant in forgery_pools.get("stamp_colors", ["blue", "red", "green", "amber", "purple"]):
					if String(c) != cur_c:
						others.append(String(c))
				if not others.is_empty():
					dossier["stamp_color"] = others[rng.randi_range(0, others.size() - 1)]
				else:
					dossier["stamp_upside_down"] = true
			else:
				dossier["stamp_upside_down"] = true
		"INVALID_DATE":
			var invalid_dates: Array = forgery_pools.get("invalid_dates", ["1999-02-30"])
			dossier["expiry_date"] = String(invalid_dates[rng.randi_range(0, invalid_dates.size() - 1)])
		"DAILY_RULE_VIOLATION":
			if daily_cands.is_empty():
				dossier["stamp_upside_down"] = true
				return
			var picked: Dictionary = daily_cands[rng.randi_range(0, daily_cands.size() - 1)]
			var parts: PackedStringArray = String(dossier["badge_code"]).split("-")
			var prefix: String = parts[0] if parts.size() == 2 else "AUD"
			var digits: String = parts[1] if parts.size() == 2 else "208"
			match String(picked.get("rule_type", "")):
				"BAN_BADGE_LAST_DIGIT":
					dossier["badge_code"] = prefix + "-" + digits.substr(0, 2) + String(picked.get("param", "4"))
				"BAN_BADGE_FIRST_DIGIT":
					dossier["badge_code"] = prefix + "-" + String(picked.get("param", "9")) + digits.substr(1, 2)
				"MIN_EXPIRY_YEAR":
					dossier["expiry_date"] = "%04d-%02d" % [maxi(2027, int(picked.get("param", 2028)) - 1), rng.randi_range(1, 12)]
				"BADGE_PARITY":
					var num_val: int = digits.to_int()
					var parity: String = String(picked.get("param", "even"))
					if (parity == "even" and (num_val % 2) == 0) or (parity == "odd" and (num_val % 2) != 0):
						num_val = num_val + 1 if num_val < 999 else num_val - 1
					dossier["badge_code"] = "%s-%03d" % [prefix, num_val]
		"DEPT_BADGE_MISMATCH":
			var dept: String = String(dossier["dept"])
			var parts: PackedStringArray = String(dossier["badge_code"]).split("-")
			var cur_prefix: String = parts[0] if parts.size() == 2 else "AUD"
			var digits: String = parts[1] if parts.size() == 2 else "208"
			var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
			var other_prefixes: Array[String] = []
			for k: Variant in dept_stamps.keys():
				if String(k) != dept:
					var p: String = String(dept_stamps[k].get("prefix", ""))
					if p != "" and p != cur_prefix and not other_prefixes.has(p):
						other_prefixes.append(p)
			if not other_prefixes.is_empty():
				dossier["badge_code"] = other_prefixes[rng.randi_range(0, other_prefixes.size() - 1)] + "-" + digits
			else:
				dossier["stamp_upside_down"] = true
		"SEMANTIC_ABSURDITY":
			var fake_orgs: Array = forgery_pools.get("fake_org_keys", ["ORG_FAKE_CAFETERIA"])
			dossier["org_key"] = String(fake_orgs[rng.randi_range(0, fake_orgs.size() - 1)])
