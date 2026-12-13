class_name LocalPlatformBackend
extends PlatformBackend

const DEFAULT_STORAGE_DIR: String = "user://platform_local_cloud"; var _initialized: bool = false; var _storage_dir: String = DEFAULT_STORAGE_DIR
var _achievements: Dictionary = {}

func _init(storage_dir: String = DEFAULT_STORAGE_DIR) -> void:
	if storage_dir.strip_edges() != "":
		_storage_dir = storage_dir.strip_edges().trim_suffix("/")

func get_backend_id() -> String: return "local"
func is_available() -> bool: return true
func is_initialized() -> bool: return _initialized
func is_cloud_enabled() -> bool: return _initialized

func initialize(_app_id: int = 0) -> Dictionary:
	_initialized = true; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_storage_dir)); return {"ok": true, "backend": "local", "code": "OK"}

func shutdown() -> void:
	_initialized = false

func unlock_achievement(api_name: String) -> bool:
	var k: String = api_name.strip_edges()
	if not _initialized or k == "": return false
	_achievements[k] = true; return true

func is_achievement_unlocked(api_name: String) -> bool:
	var k: String = api_name.strip_edges(); return _initialized and k != "" and bool(_achievements.get(k, false))

func clear_achievement(api_name: String) -> bool:
	var k: String = api_name.strip_edges()
	if not _initialized or k == "": return false
	_achievements.erase(k); return true

func store_stats() -> bool:
	return _initialized

func _safe_path(filename: String, must_exist: bool = false) -> String:
	if not _initialized or not is_safe_filename(filename): return ""
	var p: String = _storage_dir + "/" + filename.strip_edges(); return p if (not must_exist or FileAccess.file_exists(p)) else ""

func write_cloud_file(filename: String, data: PackedByteArray) -> bool:
	var p: String = _safe_path(filename)
	if p == "": return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_storage_dir)); var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(data); f.close(); return true

func read_cloud_file(filename: String) -> PackedByteArray:
	var p: String = _safe_path(filename, true)
	if p == "": return PackedByteArray()
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null: return PackedByteArray()
	var buf: PackedByteArray = f.get_buffer(f.get_length()); f.close(); return buf

func cloud_file_exists(filename: String) -> bool:
	return _safe_path(filename, true) != ""

func delete_cloud_file(filename: String) -> bool:
	var p: String = _safe_path(filename, true); return p != "" and DirAccess.remove_absolute(ProjectSettings.globalize_path(p)) == OK

func get_cloud_file_size(filename: String) -> int:
	var p: String = _safe_path(filename, true)
	if p == "": return 0
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null: return 0
	var sz: int = int(f.get_length()); f.close(); return sz
