class_name ShopGenerator
extends RefCounted

const SHOP_SIZE: int = 3
const GOLD_BAIT_CHANCE: float = 0.25
const GOLD_IMPOSTOR_PROB: float = 0.65
const FIRST_ROLL_NORMAL_IMPOSTOR_PROB: float = 0.30
const REROLL_NORMAL_IMPOSTOR_PROB: float = 0.15


static func pick_daily_rules(
	day: int,
	data: DataLoader,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	var used_groups: Dictionary = {}

	# Day 1: 1 stamp reminder rule. Day 2+: 1 stamp reminder + 1 non-stamp rule (2 rules total).
	var stamp_candidates: Array[Dictionary] = []
	var other_candidates: Array[Dictionary] = []
	for rule: Dictionary in data.daily_rules:
		if int(rule.get("min_day", 1)) > day:
			continue
		if String(rule.get("rule_type", "")) == "DEPT_STAMP":
			stamp_candidates.append(rule)
		else:
			other_candidates.append(rule)

	if not stamp_candidates.is_empty():
		var idx: int = rng.randi_range(0, stamp_candidates.size() - 1)
		var r: Dictionary = stamp_candidates[idx]
		selected.append(r)
		used_groups[String(r.get("conflict_group", ""))] = true

	var target_count: int = 1 if day == 1 else 2
	var safety: int = 0
	while selected.size() < target_count and not other_candidates.is_empty() and safety < 32:
		safety += 1
		var idx2: int = rng.randi_range(0, other_candidates.size() - 1)
		var cand: Dictionary = other_candidates[idx2]
		var grp: String = String(cand.get("conflict_group", ""))
		if used_groups.has(grp):
			continue
		selected.append(cand)
		used_groups[grp] = true

	return selected


static func generate_shop(
	day: int,
	is_first_roll: bool,
	active_rules: Array[Dictionary],
	data: DataLoader,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	if data.unit_list.is_empty():
		return offers

	# Guarantee at least 1 genuine candidate on the first roll of each day.
	var guaranteed_valid_slot: int = rng.randi_range(0, SHOP_SIZE - 1) if is_first_roll else -1
	var gold_count: int = 0

	for i: int in range(SHOP_SIZE):
		var unit_def: Dictionary = data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)]
		var is_gold: bool = (gold_count < 2) and (rng.randf() < GOLD_BAIT_CHANCE)
		if is_gold:
			gold_count += 1

		var is_impostor: bool = false
		if i == guaranteed_valid_slot:
			is_impostor = false
		else:
			var prob: float = GOLD_IMPOSTOR_PROB if is_gold else (
				FIRST_ROLL_NORMAL_IMPOSTOR_PROB if is_first_roll else REROLL_NORMAL_IMPOSTOR_PROB
			)
			is_impostor = rng.randf() < prob

		var dossier: Dictionary = _build_candidate(
			i,
			day,
			unit_def,
			is_gold,
			is_impostor,
			active_rules,
			data.forgery_pools,
			rng
		)
		offers.append(dossier)

	return offers


static func _build_candidate(
	shop_index: int,
	day: int,
	unit_def: Dictionary,
	is_gold: bool,
	is_impostor: bool,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	var dept: String = String(unit_def.get("dept", "AUDIT"))
	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	var official_stamp: Dictionary = dept_stamps.get(dept, {"color": "blue", "shape": "circle", "prefix": "AUD"})
	var prefix: String = String(official_stamp.get("prefix", String(unit_def.get("badge_prefix", "AUD"))))

	# Respect any active DEPT_STAMP override when generating clean baseline.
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
	var final_cost: int = maxi(1, base_cost - 1) if is_gold else base_cost
	var final_power: int = int(ceil(float(base_power) * 1.3)) if is_gold else base_power

	var valid_badge_num: String = _generate_valid_badge_number(dept, active_rules, rng)
	var valid_expiry: String = _generate_valid_expiry(dept, active_rules, rng)

	var dossier: Dictionary = {
		"shop_index": shop_index,
		"unit_id": String(unit_def.get("id", "")),
		"name_key": String(unit_def.get("name_key", "")),
		"dept": dept,
		"badge_code": prefix + "-" + valid_badge_num,
		"expiry_date": valid_expiry,
		"org_key": String(forgery_pools.get("official_org_key", "ORG_OFFICIAL")),
		"stamp_color": stamp_color,
		"stamp_shape": stamp_shape,
		"stamp_upside_down": false,
		"cost": final_cost,
		"power": final_power,
		"skill_type": String(unit_def.get("skill_type", "")),
		"skill_value": int(unit_def.get("skill_value", 0)),
		"skill_desc_key": String(unit_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(unit_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(unit_def.get("betrayal_value", 3)),
		"color_hex": String(unit_def.get("color_hex", "#4A5568")),
		"is_gold_bait": is_gold,
		"is_impostor": is_impostor,
		"revealed_impostor": false,
		"processed": false
	}

	if is_impostor:
		_inject_forgery(dossier, day, active_rules, forgery_pools, rng)
		# Post-condition safety guarantee: every impostor MUST fail ForgeryValidator.
		var check: Dictionary = ForgeryValidator.validate_dossier(dossier, active_rules, forgery_pools)
		if bool(check.get("is_valid", true)):
			dossier["stamp_upside_down"] = true
	else:
		# Post-condition safety guarantee: every valid employee MUST pass ForgeryValidator.
		var check_valid: Dictionary = ForgeryValidator.validate_dossier(dossier, active_rules, forgery_pools)
		if not bool(check_valid.get("is_valid", false)):
			push_error("ShopGenerator: generated valid dossier failed validator: " + str(check_valid.get("reasons", [])))

	return dossier


static func _generate_valid_badge_number(
	dept: String,
	active_rules: Array[Dictionary],
	rng: RandomNumberGenerator
) -> String:
	for _attempt: int in range(200):
		var num: int = rng.randi_range(100, 999)
		var s: String = str(num)
		var ok: bool = true
		for rule: Dictionary in active_rules:
			var td: String = String(rule.get("target_dept", ""))
			if td != "" and td != dept:
				continue
			var r_type: String = String(rule.get("rule_type", ""))
			if r_type == "BAN_BADGE_LAST_DIGIT" and s.ends_with(String(rule.get("param", ""))):
				ok = false
				break
			elif r_type == "BAN_BADGE_FIRST_DIGIT" and s.begins_with(String(rule.get("param", ""))):
				ok = false
				break
			elif r_type == "BADGE_PARITY":
				var parity: String = String(rule.get("param", ""))
				if parity == "even" and (num % 2) != 0:
					ok = false
					break
				elif parity == "odd" and (num % 2) == 0:
					ok = false
					break
		if ok:
			return s
	return "258"


static func _generate_valid_expiry(
	dept: String,
	active_rules: Array[Dictionary],
	rng: RandomNumberGenerator
) -> String:
	var min_year: int = 2027
	for rule: Dictionary in active_rules:
		var td: String = String(rule.get("target_dept", ""))
		if td != "" and td != dept:
			continue
		if String(rule.get("rule_type", "")) == "MIN_EXPIRY_YEAR":
			min_year = maxi(min_year, int(rule.get("param", 2027)))
	var year: int = rng.randi_range(min_year, maxi(min_year + 2, 2031))
	var month: int = rng.randi_range(1, 12)
	return "%04d-%02d" % [year, month]


static func _inject_forgery(
	dossier: Dictionary,
	day: int,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var available: Array[String] = ["STAMP_ANOMALY", "INVALID_DATE"]
	if day >= 2 and _has_injectable_daily_rule(String(dossier["dept"]), active_rules):
		available.append("DAILY_RULE_VIOLATION")
	if day >= 3:
		available.append("DEPT_BADGE_MISMATCH")
	if day >= 4:
		available.append("SEMANTIC_ABSURDITY")

	var chosen: String = available[rng.randi_range(0, available.size() - 1)]
	_apply_single_mutation(dossier, chosen, active_rules, forgery_pools, rng)


static func _has_injectable_daily_rule(dept: String, active_rules: Array[Dictionary]) -> bool:
	for rule: Dictionary in active_rules:
		var r_type: String = String(rule.get("rule_type", ""))
		if r_type == "DEPT_STAMP":
			continue
		var td: String = String(rule.get("target_dept", ""))
		if td == "" or td == dept:
			return true
	return false


static func _apply_single_mutation(
	dossier: Dictionary,
	forgery_type: String,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	match forgery_type:
		"STAMP_ANOMALY":
			var mode: int = rng.randi_range(0, 2)
			if mode == 0:
				dossier["stamp_shape"] = "square" if String(dossier["stamp_shape"]) == "circle" else "circle"
			elif mode == 1:
				var colors: Array = forgery_pools.get("stamp_colors", ["blue", "red", "green", "purple"])
				var cur_color: String = String(dossier["stamp_color"])
				var other_colors: Array[String] = []
				for c: Variant in colors:
					if String(c) != cur_color:
						other_colors.append(String(c))
				if not other_colors.is_empty():
					dossier["stamp_color"] = other_colors[rng.randi_range(0, other_colors.size() - 1)]
				else:
					dossier["stamp_upside_down"] = true
			else:
				dossier["stamp_upside_down"] = true
		"INVALID_DATE":
			var invalid_dates: Array = forgery_pools.get("invalid_dates", ["1999-02-30"])
			dossier["expiry_date"] = String(invalid_dates[rng.randi_range(0, invalid_dates.size() - 1)])
		"DAILY_RULE_VIOLATION":
			var dept: String = String(dossier["dept"])
			var candidates: Array[Dictionary] = []
			for rule: Dictionary in active_rules:
				var r_type: String = String(rule.get("rule_type", ""))
				if r_type == "DEPT_STAMP":
					continue
				var td: String = String(rule.get("target_dept", ""))
				if td == "" or td == dept:
					candidates.append(rule)
			if candidates.is_empty():
				dossier["stamp_upside_down"] = true
				return
			var picked: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
			var r_type2: String = String(picked.get("rule_type", ""))
			var parts: PackedStringArray = String(dossier["badge_code"]).split("-")
			var prefix: String = parts[0] if parts.size() == 2 else "AUD"
			var digits: String = parts[1] if parts.size() == 2 else "208"
			match r_type2:
				"BAN_BADGE_LAST_DIGIT":
					var d_last: String = String(picked.get("param", "4"))
					dossier["badge_code"] = prefix + "-" + digits.substr(0, 2) + d_last
				"BAN_BADGE_FIRST_DIGIT":
					var d_first: String = String(picked.get("param", "9"))
					dossier["badge_code"] = prefix + "-" + d_first + digits.substr(1, 2)
				"MIN_EXPIRY_YEAR":
					var min_y: int = int(picked.get("param", 2028))
					var bad_y: int = maxi(2027, min_y - 1)
					dossier["expiry_date"] = "%04d-%02d" % [bad_y, rng.randi_range(1, 12)]
				"BADGE_PARITY":
					var num_val: int = digits.to_int()
					var parity: String = String(picked.get("param", "even"))
					if parity == "even" and (num_val % 2) == 0:
						num_val = num_val + 1 if num_val < 999 else num_val - 1
					elif parity == "odd" and (num_val % 2) != 0:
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
				var fake_prefix: String = other_prefixes[rng.randi_range(0, other_prefixes.size() - 1)]
				dossier["badge_code"] = fake_prefix + "-" + digits
			else:
				dossier["stamp_upside_down"] = true
		"SEMANTIC_ABSURDITY":
			var fake_orgs: Array = forgery_pools.get("fake_org_keys", ["ORG_FAKE_CAFETERIA"])
			dossier["org_key"] = String(fake_orgs[rng.randi_range(0, fake_orgs.size() - 1)])
