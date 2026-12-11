class_name ForgeryValidator
extends RefCounted

const REASON_STAMP_ANOMALY: String = "STAMP_ANOMALY"
const REASON_INVALID_DATE: String = "INVALID_DATE"
const REASON_DAILY_RULE_VIOLATION: String = "DAILY_RULE_VIOLATION"
const REASON_DEPT_BADGE_MISMATCH: String = "DEPT_BADGE_MISMATCH"
const REASON_SEMANTIC_ABSURDITY: String = "SEMANTIC_ABSURDITY"


static func validate_dossier(dossier: Dictionary, active_rules: Array[Dictionary], forgery_pools: Dictionary) -> Dictionary:
	var reasons: Array[String] = []
	var dept: String = String(dossier.get("dept", ""))
	var badge_code: String = String(dossier.get("badge_code", ""))
	var expiry_date: String = String(dossier.get("expiry_date", ""))
	var org_key: String = String(dossier.get("org_key", ""))
	var stamp_color: String = String(dossier.get("stamp_color", ""))
	var stamp_shape: String = String(dossier.get("stamp_shape", ""))
	var stamp_upside_down: bool = bool(dossier.get("stamp_upside_down", false))

	var exp_stamp: Dictionary = _get_expected_stamp(dept, active_rules, forgery_pools)
	if stamp_upside_down or stamp_color != String(exp_stamp.get("color", "")) or stamp_shape != String(exp_stamp.get("shape", "")):
		_add_unique(reasons, REASON_STAMP_ANOMALY)

	var date_info: Dictionary = parse_and_validate_date(expiry_date, String(forgery_pools.get("current_date", "2026-12")))
	if not bool(date_info.get("valid", false)):
		_add_unique(reasons, REASON_INVALID_DATE)

	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	var badge_parts: PackedStringArray = badge_code.split("-")
	if dept_stamps.has(dept) and (badge_parts.size() != 2 or badge_parts[0] != String(dept_stamps[dept].get("prefix", ""))):
		_add_unique(reasons, REASON_DEPT_BADGE_MISMATCH)

	if org_key != String(forgery_pools.get("official_org_key", "ORG_OFFICIAL")):
		_add_unique(reasons, REASON_SEMANTIC_ABSURDITY)

	var badge_digits: String = badge_parts[1] if badge_parts.size() == 2 else ""
	for rule: Dictionary in active_rules:
		var target_dept: String = String(rule.get("target_dept", ""))
		if target_dept != "" and target_dept != dept:
			continue
		match String(rule.get("rule_type", "")):
			"DEPT_STAMP":
				var p: Dictionary = rule.get("param", {})
				if stamp_upside_down or stamp_color != String(p.get("color", "")) or stamp_shape != String(p.get("shape", "")):
					_add_unique(reasons, REASON_STAMP_ANOMALY)
			"BAN_BADGE_LAST_DIGIT":
				if badge_digits.length() > 0 and badge_digits.ends_with(String(rule.get("param", ""))):
					_add_unique(reasons, REASON_DAILY_RULE_VIOLATION)
			"BAN_BADGE_FIRST_DIGIT":
				if badge_digits.length() > 0 and badge_digits.begins_with(String(rule.get("param", ""))):
					_add_unique(reasons, REASON_DAILY_RULE_VIOLATION)
			"MIN_EXPIRY_YEAR":
				if bool(date_info.get("valid", false)) and int(date_info.get("year", 0)) < int(rule.get("param", 2027)):
					_add_unique(reasons, REASON_DAILY_RULE_VIOLATION)
			"BADGE_PARITY":
				if badge_digits.is_valid_int():
					var num_val: int = badge_digits.to_int()
					var parity: String = String(rule.get("param", ""))
					if (parity == "even" and (num_val % 2) != 0) or (parity == "odd" and (num_val % 2) == 0):
						_add_unique(reasons, REASON_DAILY_RULE_VIOLATION)

	return {"is_valid": reasons.is_empty(), "reasons": reasons}


static func get_clue_field(dossier: Dictionary, active_rules: Array[Dictionary], forgery_pools: Dictionary) -> String:
	var res: Dictionary = validate_dossier(dossier, active_rules, forgery_pools)
	var reasons: Array = res.get("reasons", [])
	if bool(res.get("is_valid", true)) or reasons.is_empty():
		return ""
	match String(reasons[0]):
		REASON_STAMP_ANOMALY: return "stamp"
		REASON_INVALID_DATE: return "expiry"
		REASON_DEPT_BADGE_MISMATCH: return "badge"
		REASON_SEMANTIC_ABSURDITY: return "org"
		REASON_DAILY_RULE_VIOLATION:
			var date_info: Dictionary = parse_and_validate_date(String(dossier.get("expiry_date", "")), String(forgery_pools.get("current_date", "2026-12")))
			for rule: Dictionary in active_rules:
				if String(rule.get("rule_type", "")) == "MIN_EXPIRY_YEAR" and bool(date_info.get("valid", false)) and int(date_info.get("year", 0)) < int(rule.get("param", 2027)):
					return "expiry"
			return "badge"
		_: return "stamp"


static func parse_and_validate_date(date_str: String, current_ym: String) -> Dictionary:
	var parts: PackedStringArray = date_str.split("-")
	if parts.size() < 2 or parts.size() > 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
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
		if day < 1 or day > _days_in_month(year, month):
			return {"valid": false, "year": year, "month": month, "day": day}

	var cur_parts: PackedStringArray = current_ym.split("-")
	var cur_year: int = cur_parts[0].to_int() if (cur_parts.size() >= 2 and cur_parts[0].is_valid_int()) else 2026
	var cur_month: int = cur_parts[1].to_int() if (cur_parts.size() >= 2 and cur_parts[1].is_valid_int()) else 12
	var valid: bool = not (year < cur_year or (year == cur_year and month < cur_month))
	return {"valid": valid, "year": year, "month": month, "day": day}


static func _days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12: return 31
		4, 6, 9, 11: return 30
		2: return 29 if ((year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)) else 28
		_: return 0


static func _get_expected_stamp(dept: String, active_rules: Array[Dictionary], forgery_pools: Dictionary) -> Dictionary:
	for rule: Dictionary in active_rules:
		var td: String = String(rule.get("target_dept", ""))
		if String(rule.get("rule_type", "")) == "DEPT_STAMP" and (td == "" or td == dept):
			return rule.get("param", {})
	var dept_stamps: Dictionary = forgery_pools.get("dept_stamps", {})
	return dept_stamps[dept] if dept_stamps.has(dept) else {"color": "blue", "shape": "circle"}


static func _add_unique(reasons: Array[String], reason: String) -> void:
	if not reasons.has(reason):
		reasons.append(reason)
