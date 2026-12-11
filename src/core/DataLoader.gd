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
	units_by_id.clear(); unit_list.clear()
	synergies_by_id.clear(); synergy_list.clear()
	daily_rules.clear(); encounters_by_day.clear(); forgery_pools.clear()

	if not _load_section(base_dir + "/units.json", "units", unit_list, units_by_id, "id"):
		return false
	if not _load_section(base_dir + "/synergies.json", "synergies", synergy_list, synergies_by_id, "id"):
		return false
	if not _load_section(base_dir + "/daily_rules.json", "daily_rules", daily_rules, {}, ""):
		return false
	var enc_list: Array[Dictionary] = []
	if not _load_section(base_dir + "/encounters.json", "encounters", enc_list, {}, ""):
		return false
	for e: Dictionary in enc_list:
		encounters_by_day[int(e.get("day", 0))] = e

	forgery_pools = _read_json_dict(base_dir + "/forgery_pools.json")
	if forgery_pools.is_empty():
		return false
	is_loaded = true
	return true


func get_encounter_for_day(day: int) -> Dictionary:
	return encounters_by_day.get(day, {}) as Dictionary


func get_unit(unit_id: String) -> Dictionary:
	return units_by_id.get(unit_id, {}) as Dictionary


func get_synergy(dept_id: String) -> Dictionary:
	return synergies_by_id.get(dept_id, {}) as Dictionary


func _load_section(path: String, array_key: String, out_list: Array[Dictionary], out_map: Dictionary, id_key: String) -> bool:
	var data: Dictionary = _read_json_dict(path)
	if data.is_empty():
		return false
	for item: Variant in data.get(array_key, []):
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			out_list.append(d)
			if id_key != "":
				out_map[String(d.get(id_key, ""))] = d
	return true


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
		return parsed as Dictionary
	push_error("DataLoader: invalid JSON root in " + path)
	return {}
