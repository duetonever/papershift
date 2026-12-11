class_name LocalPlatformBackend
extends PlatformBackend

## Local fallback backend for itch.io WebGL2, offline Desktop, and headless tests.
## Zero native plugin dependencies; stores cloud-slot mirrors inside a sandboxed user:// directory.

const DEFAULT_STORAGE_DIR: String = "user://platform_local_cloud"

var _initialized: bool = false
var _storage_dir: String = DEFAULT_STORAGE_DIR
var _achievements: Dictionary = {}
var _pending_store: bool = false


func _init(storage_dir: String = DEFAULT_STORAGE_DIR) -> void:
	if storage_dir.strip_edges() != "":
		_storage_dir = storage_dir.strip_edges().trim_suffix("/")


func get_backend_id() -> String:
	return "local"


func is_available() -> bool:
	return true


func is_initialized() -> bool:
	return _initialized


func is_cloud_enabled() -> bool:
	return _initialized


func initialize(_app_id: int = 0) -> Dictionary:
	_initialized = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_storage_dir))
	return {
		"ok": true,
		"backend": get_backend_id(),
		"code": "OK"
	}


func shutdown() -> void:
	_initialized = false
	_pending_store = false


func run_callbacks() -> void:
	pass


func unlock_achievement(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or key == "":
		return false
	_achievements[key] = true
	_pending_store = true
	return true


func is_achievement_unlocked(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or key == "":
		return false
	return bool(_achievements.get(key, false))


func clear_achievement(api_name: String) -> bool:
	var key: String = api_name.strip_edges()
	if not _initialized or key == "":
		return false
	_achievements.erase(key)
	_pending_store = true
	return true


func store_stats() -> bool:
	if not _initialized:
		return false
	_pending_store = false
	return true


func _resolve_safe_path(filename: String) -> String:
	var clean: String = filename.strip_edges()
	if clean == "" or clean == "." or clean.contains("..") or clean.contains("/") or clean.contains("\\"):
		return ""
	return _storage_dir + "/" + clean


func write_cloud_file(filename: String, data: PackedByteArray) -> bool:
	if not _initialized:
		return false
	var target: String = _resolve_safe_path(filename)
	if target == "":
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_storage_dir))
	var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(data)
	file.close()
	return true


func read_cloud_file(filename: String) -> PackedByteArray:
	if not _initialized:
		return PackedByteArray()
	var target: String = _resolve_safe_path(filename)
	if target == "" or not FileAccess.file_exists(target):
		return PackedByteArray()
	var file: FileAccess = FileAccess.open(target, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	var buf: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	return buf


func cloud_file_exists(filename: String) -> bool:
	if not _initialized:
		return false
	var target: String = _resolve_safe_path(filename)
	if target == "":
		return false
	return FileAccess.file_exists(target)


func delete_cloud_file(filename: String) -> bool:
	if not _initialized:
		return false
	var target: String = _resolve_safe_path(filename)
	if target == "" or not FileAccess.file_exists(target):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(target)) == OK


func get_cloud_file_size(filename: String) -> int:
	if not _initialized:
		return 0
	var target: String = _resolve_safe_path(filename)
	if target == "" or not FileAccess.file_exists(target):
		return 0
	var file: FileAccess = FileAccess.open(target, FileAccess.READ)
	if file == null:
		return 0
	var size: int = int(file.get_length())
	file.close()
	return size
