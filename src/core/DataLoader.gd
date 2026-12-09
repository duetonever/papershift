class_name DataLoader
extends RefCounted

var units_by_id: Dictionary = {}
var unit_list: Array[Dictionary] = []
var synergies_by_id: Dictionary = {}
var synergy_list: Array[Dictionary] = []
var daily_rules: Array[Dictionary] = []
var encounters_by_day: Dictionary = {}
var forgery_pools: Dictionary = {}
var is_loaded: bool = false


func load_all(base_dir: String = "res://data") -> bool:
	units_by_id.clear()
	unit_list.clear()
	synergies_by_id.clear()
	synergy_list.clear()
	daily_rules.clear()
	encounters_by_day.clear()
	forgery_pools.clear()

	var units_data: Dictionary = _read_json_dict(base_dir + "/units.json")
	if units_data.is_empty():
		return false
	for item: Variant in units_data.get("units", []):
		if item is Dictionary:
			var u: Dictionary = item
			unit_list.append(u)
			units_by_id[String(u.get("id", ""))] = u

	var syn_data: Dictionary = _read_json_dict(base_dir + "/synergies.json")
	if syn_data.is_empty():
		return false
	for item: Variant in syn_data.get("synergies", []):
		if item is Dictionary:
			var s: Dictionary = item
			synergy_list.append(s)
			synergies_by_id[String(s.get("id", ""))] = s

	var rules_data: Dictionary = _read_json_dict(base_dir + "/daily_rules.json")
	if rules_data.is_empty():
		return false
	for item: Variant in rules_data.get("daily_rules", []):
		if item is Dictionary:
			daily_rules.append(item)

	var enc_data: Dictionary = _read_json_dict(base_dir + "/encounters.json")
	if enc_data.is_empty():
		return false
	for item: Variant in enc_data.get("encounters", []):
		if item is Dictionary:
			var e: Dictionary = item
			encounters_by_day[int(e.get("day", 0))] = e

	forgery_pools = _read_json_dict(base_dir + "/forgery_pools.json")
	if forgery_pools.is_empty():
		return false

	is_loaded = true
	return true


func get_encounter_for_day(day: int) -> Dictionary:
	if encounters_by_day.has(day):
		return encounters_by_day[day]
	return {}


func get_unit(unit_id: String) -> Dictionary:
	if units_by_id.has(unit_id):
		return units_by_id[unit_id]
	return {}


func get_synergy(dept_id: String) -> Dictionary:
	if synergies_by_id.has(dept_id):
		return synergies_by_id[dept_id]
	return {}


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing file " + path)
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataLoader: failed to open " + path)
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("DataLoader: invalid JSON root in " + path)
	return {}
