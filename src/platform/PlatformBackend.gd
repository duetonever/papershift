class_name PlatformBackend
extends RefCounted

## Abstract interface for platform-specific achievement & cloud storage backends.
## Subclasses: LocalPlatformBackend (default/Web/offline), SteamPlatformBackend (GodotSteam).


func get_backend_id() -> String:
	return "abstract"


func is_available() -> bool:
	return false


func is_initialized() -> bool:
	return false


func is_cloud_enabled() -> bool:
	return false


func initialize(_app_id: int = 0) -> Dictionary:
	return {
		"ok": false,
		"backend": get_backend_id(),
		"code": "NOT_IMPLEMENTED"
	}


func shutdown() -> void:
	pass


func run_callbacks() -> void:
	pass


func unlock_achievement(_api_name: String) -> bool:
	return false


func is_achievement_unlocked(_api_name: String) -> bool:
	return false


func clear_achievement(_api_name: String) -> bool:
	return false


func store_stats() -> bool:
	return false


func write_cloud_file(_filename: String, _data: PackedByteArray) -> bool:
	return false


func read_cloud_file(_filename: String) -> PackedByteArray:
	return PackedByteArray()


func cloud_file_exists(_filename: String) -> bool:
	return false


func delete_cloud_file(_filename: String) -> bool:
	return false


func get_cloud_file_size(_filename: String) -> int:
	return 0
