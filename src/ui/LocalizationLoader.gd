class_name LocalizationLoader
extends RefCounted


static func load_csv_into_server(csv_path: String = "res://data/localization.csv") -> bool:
	if not FileAccess.file_exists(csv_path):
		push_error("LocalizationLoader: missing file " + csv_path)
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

	if TranslationServer.get_locale().is_empty():
		TranslationServer.set_locale("zh_CN")
	return true
