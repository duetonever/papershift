class_name LocalizationLoader
extends RefCounted


static func _load_single_csv(csv_path: String) -> bool:
	if not FileAccess.file_exists(csv_path):
		return false
	var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		return false
	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 2:
		file.close()
		return false
	var translations: Array[Translation] = []
	for col: int in range(1, header.size()):
		var t: Translation = Translation.new()
		t.locale = header[col].strip_edges()
		translations.append(t)
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < 2:
			continue
		var key: String = row[0].strip_edges()
		if key == "":
			continue
		for col: int in range(1, mini(row.size(), header.size())):
			translations[col - 1].add_message(key, row[col])
	file.close()
	for t: Translation in translations:
		TranslationServer.add_translation(t)
	return true


static func load_csv_into_server(csv_path: String = "res://data/localization.csv") -> bool:
	if _load_single_csv(csv_path):
		var frag_dir: DirAccess = DirAccess.open("res://data/i18n_fragments")
		if frag_dir != null:
			var files: PackedStringArray = frag_dir.get_files()
			files.sort()
			for fname: String in files:
				if fname.ends_with(".csv"):
					_load_single_csv("res://data/i18n_fragments/" + fname)
		if TranslationServer.get_locale().is_empty():
			TranslationServer.set_locale("zh_CN")
		return true

	# Fallback for exported PCK / Windows / Web builds where Godot packs compiled .translation files
	var loaded_any: bool = false
	for loc: String in ["zh_CN", "en", "ja"]:
		var tr_path: String = "res://data/localization.%s.translation" % loc
		if ResourceLoader.exists(tr_path):
			var res: Resource = ResourceLoader.load(tr_path)
			if res is Translation:
				TranslationServer.add_translation(res as Translation)
				loaded_any = true
	if loaded_any:
		if TranslationServer.get_locale().is_empty():
			TranslationServer.set_locale("zh_CN")
		return true

	push_error("LocalizationLoader: neither CSV nor compiled .translation resources found")
	return false
