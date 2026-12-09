class_name ForgeryValidator
extends RefCounted

const REASON_STAMP_ANOMALY: String = "STAMP_ANOMALY"
const REASON_INVALID_DATE: String = "INVALID_DATE"
const REASON_DAILY_RULE_VIOLATION: String = "DAILY_RULE_VIOLATION"
const REASON_DEPT_BADGE_MISMATCH: String = "DEPT_BADGE_MISMATCH"
const REASON_SEMANTIC_ABSURDITY: String = "SEMANTIC_ABSURDITY"


static func validate_dossier(
	dossier: Dictionary,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary
) -> Dictionary:
	var reasons: Array[String] = []
	var dept: String = String(dossier.get("dept", ""))
	var badge_code: String = String(dossier.get("badge_code", ""))
	var expiry_date: String = String(dossier.get("expiry_date", ""))
	var org_key: String = String(dossier.get("org_key", ""))
	var stamp_color: String = String(dossier.get("stamp_color", ""))
	var stamp_shape: String = String(dossier.get("stamp_shape", ""))
	var stamp_upside_down: bool = bool(dossier.get("stamp_upside_down", false))

	# 1. Stamp check (official dept stamp or active DEPT_STAMP override)
	var expected_stamp: Dictionary = _get_expected_stamp(dept, active_rules, forgery_pools)
	if stamp_upside_down or stamp_color != String(expected_stamp.get("color", "")) or stamp_shape != String(expected_stamp.get("shape", "")):
		_add_unique_reason(reasons, REASON_STAMP_ANOMALY)

	# 2. Expiry date check (valid calendar date and >= current_date)
	var current_date: String = String(forgery_pools.get("current_date", "2026-12"))
	var date_info: Dictionary = parse_and_validate_date(expiry_date, current_date)
	if not bool(date_info.get("valid", false)):
		_add_unique_reason(reasons, REASON_INVALID_DATE)

	# 3. Department vs badge prefix check
	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	if dept_stamps.has(dept):
		var expected_prefix: String = String(dept_stamps[dept].get("prefix", ""))
		var parts: PackedStringArray = badge_code.split("-")
		if parts.size() != 2 or parts[0] != expected_prefix:
			_add_unique_reason(reasons, REASON_DEPT_BADGE_MISMATCH)

	# 4. Semantic absurdity / official organization check
	var official_org: String = String(forgery_pools.get("official_org_key", "ORG_OFFICIAL"))
	if org_key != official_org:
		_add_unique_reason(reasons, REASON_SEMANTIC_ABSURDITY)

	# 5. Active daily rules check
	var badge_num_str: String = _extract_badge_digits(badge_code)
	for rule: Dictionary in active_rules:
		var r_type: String = String(rule.get("rule_type", ""))
		var target_dept: String = String(rule.get("target_dept", ""))
		if target_dept != "" and target_dept != dept:
			continue

		match r_type:
			"DEPT_STAMP":
				var param_dict: Dictionary = rule.get("param", {})
				if stamp_upside_down or stamp_color != String(param_dict.get("color", "")) or stamp_shape != String(param_dict.get("shape", "")):
					_add_unique_reason(reasons, REASON_STAMP_ANOMALY)
			"BAN_BADGE_LAST_DIGIT":
				var banned_last: String = String(rule.get("param", ""))
				if badge_num_str.length() > 0 and badge_num_str.ends_with(banned_last):
					_add_unique_reason(reasons, REASON_DAILY_RULE_VIOLATION)
			"BAN_BADGE_FIRST_DIGIT":
				var banned_first: String = String(rule.get("param", ""))
				if badge_num_str.length() > 0 and badge_num_str.begins_with(banned_first):
					_add_unique_reason(reasons, REASON_DAILY_RULE_VIOLATION)
			"MIN_EXPIRY_YEAR":
				var min_year: int = int(rule.get("param", 2027))
				if bool(date_info.get("valid", false)) and int(date_info.get("year", 0)) < min_year:
					_add_unique_reason(reasons, REASON_DAILY_RULE_VIOLATION)
			"BADGE_PARITY":
				if badge_num_str.is_valid_int():
					var num_val: int = badge_num_str.to_int()
					var required_parity: String = String(rule.get("param", ""))
					if required_parity == "even" and (num_val % 2) != 0:
						_add_unique_reason(reasons, REASON_DAILY_RULE_VIOLATION)
					elif required_parity == "odd" and (num_val % 2) == 0:
						_add_unique_reason(reasons, REASON_DAILY_RULE_VIOLATION)

	return {
		"is_valid": reasons.is_empty(),
		"reasons": reasons
	}


static func get_clue_field(
	dossier: Dictionary,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary
) -> String:
	var res: Dictionary = validate_dossier(dossier, active_rules, forgery_pools)
	if bool(res.get("is_valid", true)):
		return ""
	var reasons: Array = res.get("reasons", [])
	if reasons.is_empty():
		return ""
	var first_reason: String = String(reasons[0])
	match first_reason:
		REASON_STAMP_ANOMALY:
			return "stamp"
		REASON_INVALID_DATE:
			return "expiry"
		REASON_DEPT_BADGE_MISMATCH:
			return "badge"
		REASON_SEMANTIC_ABSURDITY:
			return "org"
		REASON_DAILY_RULE_VIOLATION:
			# Determine whether the violated daily rule is about expiry or badge
			var current_date: String = String(forgery_pools.get("current_date", "2026-12"))
			var date_info: Dictionary = parse_and_validate_date(String(dossier.get("expiry_date", "")), current_date)
			for rule: Dictionary in active_rules:
				if String(rule.get("rule_type", "")) == "MIN_EXPIRY_YEAR":
					var min_y: int = int(rule.get("param", 2027))
					if bool(date_info.get("valid", false)) and int(date_info.get("year", 0)) < min_y:
						return "expiry"
			return "badge"
		_:
			return "stamp"


static func parse_and_validate_date(date_str: String, current_ym: String) -> Dictionary:
	var parts: PackedStringArray = date_str.split("-")
	if parts.size() < 2 or parts.size() > 3:
		return {"valid": false, "year": 0, "month": 0, "day": 0}
	if not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return {"valid": false, "year": 0, "month": 0, "day": 0}

	var year: int = parts[0].to_int()
	var month: int = parts[1].to_int()
	var day: int = 1
	if month < 1 or month > 12:
		return {"valid": false, "year": year, "month": month, "day": 0}

	if parts.size() == 3:
		if not parts[2].is_valid_int():
			return {"valid": false, "year": year, "month": month, "day": 0}
		day = parts[2].to_int()
		var max_day: int = _days_in_month(year, month)
		if day < 1 or day > max_day:
			return {"valid": false, "year": year, "month": month, "day": day}

	var cur_parts: PackedStringArray = current_ym.split("-")
	var cur_year: int = 2026
	var cur_month: int = 12
	if cur_parts.size() >= 2 and cur_parts[0].is_valid_int() and cur_parts[1].is_valid_int():
		cur_year = cur_parts[0].to_int()
		cur_month = cur_parts[1].to_int()

	if year < cur_year or (year == cur_year and month < cur_month):
		return {"valid": false, "year": year, "month": month, "day": day}

	return {"valid": true, "year": year, "month": month, "day": day}


static func _days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			var is_leap: bool = (year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)
			return 29 if is_leap else 28
		_:
			return 0


static func _get_expected_stamp(
	dept: String,
	active_rules: Array[Dictionary],
	forgery_pools: Dictionary
) -> Dictionary:
	for rule: Dictionary in active_rules:
		if String(rule.get("rule_type", "")) == "DEPT_STAMP":
			var target_dept: String = String(rule.get("target_dept", ""))
			if target_dept == "" or target_dept == dept:
				return rule.get("param", {})
	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	if dept_stamps.has(dept):
		return dept_stamps[dept]
	return {"color": "blue", "shape": "circle"}


static func _extract_badge_digits(badge_code: String) -> String:
	var parts: PackedStringArray = badge_code.split("-")
	if parts.size() == 2:
		return parts[1]
	return ""


static func _add_unique_reason(reasons: Array[String], reason: String) -> void:
	if not reasons.has(reason):
		reasons.append(reason)
