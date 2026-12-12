extends SceneTree

var _passed: int = 0
var _failed: int = 0

const TEST_TMP_DIR: String = "user://test_platform_m4_01"


class MockSteamSingleton:
	extends RefCounted

	var init_status: int = 0
	var cloud_account_enabled: bool = true
	var cloud_app_enabled: bool = true
	var request_stats_calls: int = 0
	var store_stats_calls: int = 0
	var callbacks_calls: int = 0
	var shutdown_calls: int = 0
	var achievements: Dictionary = {}
	var cloud_files: Dictionary = {}

	func steamInitEx(_app_id: int = 0) -> Dictionary:
		return {"status": init_status, "verbal": "MOCK"}

	func steamShutdown() -> void:
		shutdown_calls += 1

	func requestCurrentStats() -> bool:
		request_stats_calls += 1
		return true

	func run_callbacks() -> void:
		callbacks_calls += 1

	func setAchievement(api_name: String) -> bool:
		achievements[api_name] = true
		return true

	func getAchievement(api_name: String) -> Dictionary:
		return {"ret": true, "achieved": bool(achievements.get(api_name, false))}

	func clearAchievement(api_name: String) -> bool:
		achievements.erase(api_name)
		return true

	func storeStats() -> bool:
		store_stats_calls += 1
		return true

	func isCloudEnabledForAccount() -> bool:
		return cloud_account_enabled

	func isCloudEnabledForApp() -> bool:
		return cloud_app_enabled

	func fileWrite(filename: String, data: PackedByteArray, _size: int) -> bool:
		cloud_files[filename] = data.duplicate()
		return true

	func fileRead(filename: String, _size: int) -> Dictionary:
		if not cloud_files.has(filename):
			return {"ret": false, "buf": PackedByteArray()}
		return {"ret": true, "buf": (cloud_files[filename] as PackedByteArray).duplicate()}

	func fileExists(filename: String) -> bool:
		return cloud_files.has(filename)

	func fileDelete(filename: String) -> bool:
		return cloud_files.erase(filename)

	func getFileSize(filename: String) -> int:
		if not cloud_files.has(filename):
			return 0
		return (cloud_files[filename] as PackedByteArray).size()


func _initialize() -> void:
	print("=== Paper Shift: Impostor Desk — PlatformBridge & GodotSteam Test Suite (M4-01) ===")
	_cleanup_tmp()

	var catalog: Array[Dictionary] = MetaProfile.load_achievements_catalog("res://data/achievements.json")
	_test_achievement_mapping_completeness(catalog)
	_test_local_fallback_and_web_safety()
	_test_steam_mock_init_and_achievements(catalog)
	_test_steam_init_failure_graceful_fallback()
	_test_cloud_save_load_and_corrupt_fallback()
	_test_meta_profile_monotonic_cloud_merge(catalog)
	_test_path_traversal_and_schema_guards()
	_test_career_commit_reaches_local_cloud(catalog)

	_cleanup_tmp()
	print("=== M4-01 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _cleanup_tmp() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(TEST_TMP_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var d: DirAccess = DirAccess.open(TEST_TMP_DIR)
	if d == null:
		return
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir():
			d.remove(fn)
		fn = d.get_next()
	d.list_dir_end()


func _test_achievement_mapping_completeness(catalog: Array[Dictionary]) -> void:
	_assert_true(catalog.size() == 10, "achievements.json has 10 achievements")
	_assert_true(PlatformBridge.ACHIEVEMENT_API_MAP.size() == 10, "ACHIEVEMENT_API_MAP has 10 entries")

	var seen_api: Dictionary = {}
	for ach: Dictionary in catalog:
		var ach_id: String = String(ach.get("id", ""))
		var api_name: String = PlatformBridge.to_steam_api_name(ach_id)
		_assert_true(api_name != "", "Achievement mapped to Steam API name: " + ach_id)
		_assert_true(api_name == api_name.to_upper(), "Steam API name is UPPER_SNAKE_CASE: " + api_name)
		_assert_true(not seen_api.has(api_name), "Steam API name is unique: " + api_name)
		seen_api[api_name] = true

	_assert_true(PlatformBridge.to_steam_api_name("unknown_id") == "", "Unknown achievement returns empty API name")
	print("[PASS] 10-Achievement Steam API Mapping Completeness & Uniqueness")


func _test_local_fallback_and_web_safety() -> void:
	var local_be: LocalPlatformBackend = LocalPlatformBackend.new(TEST_TMP_DIR)
	var bridge: PlatformBridge = PlatformBridge.new(SteamPlatformBackend.new(), local_be)
	var init_res: Dictionary = bridge.initialize(480, false)
	_assert_true(bool(init_res.get("ok", false)), "Auto-fallback initializes LocalPlatformBackend cleanly")
	_assert_true(bridge.get_active_backend_id() == "local", "Active backend is local when Steam singleton absent")
	_assert_true(not bridge.is_steam_active(), "is_steam_active() is false on local fallback")
	_assert_true(bridge.is_cloud_enabled(), "Local fallback cloud mirror is enabled")

	_assert_true(bridge.unlock_achievement("ach_first_impostor"), "Local backend unlocks mapped achievement")
	_assert_true(bridge.is_achievement_unlocked("ach_first_impostor"), "Local backend reports unlocked achievement")
	_assert_true(not bridge.unlock_achievement("ach_does_not_exist"), "Unmapped achievement rejected")

	bridge.poll_callbacks()
	bridge.shutdown()
	print("[PASS] LocalPlatformBackend Auto-Fallback & Headless/Web Safety")


func _test_steam_mock_init_and_achievements(_catalog: Array[Dictionary]) -> void:
	var mock: MockSteamSingleton = MockSteamSingleton.new()
	var steam_be: SteamPlatformBackend = SteamPlatformBackend.new(mock)
	var local_be: LocalPlatformBackend = LocalPlatformBackend.new(TEST_TMP_DIR)
	var bridge: PlatformBridge = PlatformBridge.new(steam_be, local_be)

	var init_res: Dictionary = bridge.initialize(480, false)
	_assert_true(bool(init_res.get("ok", false)), "Steam mock initializes successfully")
	_assert_true(bridge.is_steam_active(), "is_steam_active() is true with initialized mock")
	_assert_true(bridge.get_active_backend_id() == "steam", "Active backend ID is steam")
	_assert_true(mock.request_stats_calls == 1, "requestCurrentStats called once on init")

	bridge.poll_callbacks()
	_assert_true(mock.callbacks_calls == 1, "poll_callbacks forwards to Steam.run_callbacks")

	var profile: MetaProfile = MetaProfile.new()
	profile.unlocked_achievements = ["ach_first_impostor", "ach_first_victory"]
	var sync1: Dictionary = bridge.sync_achievements_from_profile(profile)
	_assert_true(bool(sync1.get("ok", false)), "First achievement sync succeeds")
	_assert_true((sync1.get("synced", []) as Array).size() == 2, "Synced 2 new achievements")
	_assert_true(bool(sync1.get("stored", false)), "storeStats called after syncing new achievements")
	_assert_true(mock.store_stats_calls == 1, "Batch sync issues exactly 1 storeStats call")
	_assert_true(bridge.is_achievement_unlocked("ach_first_impostor"), "ach_first_impostor unlocked on Steam")
	_assert_true(bridge.is_achievement_unlocked("ach_first_victory"), "ach_first_victory unlocked on Steam")

	# Repeat sync must be idempotent and skip redundant storeStats
	var sync2: Dictionary = bridge.sync_achievements_from_profile(profile)
	_assert_true(bool(sync2.get("ok", false)), "Repeat achievement sync succeeds")
	_assert_true((sync2.get("synced", []) as Array).is_empty(), "Repeat sync unlocks 0 new achievements")
	_assert_true((sync2.get("skipped", []) as Array).size() == 2, "Repeat sync skips 2 already-unlocked achievements")
	_assert_true(mock.store_stats_calls == 1, "Idempotent repeat sync makes 0 extra storeStats calls")

	# Clear achievement check
	_assert_true(steam_be.clear_achievement("ACH_FIRST_VICTORY"), "clear_achievement succeeds on Steam mock")
	_assert_true(not bridge.is_achievement_unlocked("ach_first_victory"), "Cleared achievement reads false")

	bridge.shutdown()
	_assert_true(mock.shutdown_calls == 1, "shutdown forwards to Steam.steamShutdown")
	print("[PASS] SteamPlatformBackend Init, Callbacks, Batch Sync & Idempotency")


func _test_steam_init_failure_graceful_fallback() -> void:
	var mock: MockSteamSingleton = MockSteamSingleton.new()
	mock.init_status = 1
	var bridge: PlatformBridge = PlatformBridge.new(
		SteamPlatformBackend.new(mock),
		LocalPlatformBackend.new(TEST_TMP_DIR)
	)
	var res: Dictionary = bridge.initialize(480, false)
	_assert_true(bool(res.get("ok", false)), "Steam init failure falls back cleanly to local")
	_assert_true(bridge.get_active_backend_id() == "local", "Backend is local after Steam init failure")
	_assert_true(bool(res.get("fallback_from_steam", false)), "fallback_from_steam flag set on fallback")

	# Explicit force_local even when Steam mock is healthy
	mock.init_status = 0
	var bridge2: PlatformBridge = PlatformBridge.new(
		SteamPlatformBackend.new(mock),
		LocalPlatformBackend.new(TEST_TMP_DIR)
	)
	var res2: Dictionary = bridge2.initialize(480, true)
	_assert_true(bool(res2.get("ok", false)), "force_local initializes cleanly")
	_assert_true(bridge2.get_active_backend_id() == "local", "force_local forces local backend")
	print("[PASS] Steam Init Failure Fallback & force_local Override")


func _test_cloud_save_load_and_corrupt_fallback() -> void:
	var mock: MockSteamSingleton = MockSteamSingleton.new()
	var bridge: PlatformBridge = PlatformBridge.new(
		SteamPlatformBackend.new(mock),
		LocalPlatformBackend.new(TEST_TMP_DIR)
	)
	bridge.initialize(480, false)

	var local_save: String = TEST_TMP_DIR + "/save_v1.json"
	var payload: Dictionary = {"schema_version": 1, "day": 5, "budget": 14}
	var save_res: Dictionary = bridge.save_json_slot("save_v1.json", payload, local_save)
	_assert_true(bool(save_res.get("ok", false)), "save_json_slot succeeds")
	_assert_true(bool(save_res.get("local_ok", false)), "Local mirror written")
	_assert_true(bool(save_res.get("cloud_ok", false)), "Steam Cloud file written")
	_assert_true(mock.fileExists("save_v1.json"), "Mock Steam Cloud contains save_v1.json")

	var load_res: Dictionary = bridge.load_json_slot("save_v1.json", local_save)
	_assert_true(bool(load_res.get("ok", false)), "load_json_slot succeeds")
	_assert_true(String(load_res.get("source", "")) == "cloud", "Valid cloud save takes precedence")
	_assert_true(int((load_res.get("data", {}) as Dictionary).get("day", 0)) == 5, "Loaded cloud day == 5")

	# Corrupt cloud bytes -> must fall back to valid local save
	mock.cloud_files["save_v1.json"] = "{corrupt json".to_utf8_buffer()
	var fallback_res: Dictionary = bridge.load_json_slot("save_v1.json", local_save)
	_assert_true(bool(fallback_res.get("ok", false)), "Corrupt cloud falls back to local save")
	_assert_true(String(fallback_res.get("source", "")) == "local", "Fallback source is local")
	_assert_true(int((fallback_res.get("data", {}) as Dictionary).get("budget", 0)) == 14, "Recovered local budget == 14")

	# Cloud disabled on user account -> local write still succeeds
	mock.cloud_account_enabled = false
	_assert_true(not bridge.is_cloud_enabled(), "is_cloud_enabled() false when account cloud disabled")
	var offline_save: Dictionary = bridge.save_json_slot("save_v1.json", {"schema_version": 1, "day": 6}, local_save)
	_assert_true(bool(offline_save.get("ok", false)), "Save succeeds locally when Steam Cloud disabled")
	_assert_true(bool(offline_save.get("local_ok", false)) and not bool(offline_save.get("cloud_ok", false)), "local_ok=true, cloud_ok=false when cloud disabled")
	print("[PASS] Cloud Save/Load, Corrupt Cloud Fallback & Disabled Cloud Handling")


func _test_meta_profile_monotonic_cloud_merge(_catalog: Array[Dictionary]) -> void:
	var mock: MockSteamSingleton = MockSteamSingleton.new()
	var bridge: PlatformBridge = PlatformBridge.new(
		SteamPlatformBackend.new(mock),
		LocalPlatformBackend.new(TEST_TMP_DIR)
	)
	bridge.initialize(480, false)

	var local_meta_path: String = TEST_TMP_DIR + "/meta_profile_v1.json"

	# Local profile has higher score & ach_first_impostor + AUDIT clear
	var local_p: MetaProfile = MetaProfile.new()
	local_p.total_runs = 4
	local_p.total_victories = 2
	local_p.highest_single_day_score = 120
	local_p.highest_endless_day = 9
	local_p.archetype_clears["AUDIT"] = 2
	local_p.unlocked_achievements = ["ach_first_impostor", "ach_score_100"]
	_assert_true(local_p.save_to_file(local_meta_path), "Saved local MetaProfile")

	# Cloud profile has higher endless day & SEC clear & ach_endless_day_10
	var cloud_p: MetaProfile = MetaProfile.new()
	cloud_p.total_runs = 6
	cloud_p.total_victories = 3
	cloud_p.highest_single_day_score = 95
	cloud_p.highest_endless_day = 12
	cloud_p.archetype_clears["SEC"] = 1
	cloud_p.unlocked_achievements = ["ach_first_victory", "ach_endless_day_10"]
	mock.fileWrite(PlatformBridge.CLOUD_META_PROFILE_FILE, JSON.stringify(cloud_p.to_dict()).to_utf8_buffer(), 0)

	var loaded: MetaProfile = MetaProfile.new()
	var merge_res: Dictionary = bridge.load_meta_profile_with_cloud(loaded, local_meta_path)
	_assert_true(bool(merge_res.get("ok", false)), "Monotonic MetaProfile merge succeeds")
	_assert_true(String(merge_res.get("source", "")) == "merged", "Source reported as merged")
	_assert_true(loaded.total_runs == 6, "Merged total_runs takes max (6)")
	_assert_true(loaded.highest_single_day_score == 120, "Merged highest_single_day_score takes max (120)")
	_assert_true(loaded.highest_endless_day == 12, "Merged highest_endless_day takes max (12)")
	_assert_true(int(loaded.archetype_clears.get("AUDIT", 0)) == 2, "Merged preserves AUDIT clears")
	_assert_true(int(loaded.archetype_clears.get("SEC", 0)) == 1, "Merged preserves SEC clears")
	_assert_true(loaded.unlocked_achievements.size() == 4, "Merged takes union of 4 unique achievements")

	# Sync merged profile back to cloud & Steam achievements
	var sync_res: Dictionary = bridge.sync_meta_profile_to_cloud(loaded, local_meta_path)
	_assert_true(bool(sync_res.get("ok", false)), "sync_meta_profile_to_cloud succeeds")
	_assert_true(bridge.is_achievement_unlocked("ach_score_100"), "Synced ach_score_100 to Steam")
	_assert_true(bridge.is_achievement_unlocked("ach_endless_day_10"), "Synced ach_endless_day_10 to Steam")
	print("[PASS] MetaProfile Cloud Sync & Monotonic Conflict-Free Merge")


class MockLegacySteamEmptyDict:
	extends RefCounted

	func steamInit() -> Dictionary:
		return {}


func _test_path_traversal_and_schema_guards() -> void:
	var bridge: PlatformBridge = PlatformBridge.new(
		SteamPlatformBackend.new(),
		LocalPlatformBackend.new(TEST_TMP_DIR)
	)
	bridge.initialize(480, true)

	for bad_name: String in ["", ".", "..", "../escape.json", "sub/file.json", "sub\\file.json", "bad name?.json"]:
		_assert_true(not PlatformBridge.is_valid_slot_name(bad_name), "Rejected unsafe slot name: " + bad_name)
		var r: Dictionary = bridge.save_json_slot(bad_name, {"schema_version": 1})
		_assert_true(not bool(r.get("ok", false)), "save_json_slot rejected unsafe slot: " + bad_name)

	# Regression: malformed empty {} from legacy steamInit() must NOT falsely succeed
	var legacy_be: SteamPlatformBackend = SteamPlatformBackend.new(MockLegacySteamEmptyDict.new())
	var legacy_res: Dictionary = legacy_be.initialize(480)
	_assert_true(not bool(legacy_res.get("ok", false)), "Legacy steamInit() empty dict fails cleanly")
	_assert_true(not legacy_be.is_initialized(), "Legacy empty dict leaves backend uninitialized")

	var bad_schema: Dictionary = bridge.save_json_slot("valid_slot.json", {"schema_version": 99})
	_assert_true(not bool(bad_schema.get("ok", false)), "save_json_slot rejected invalid schema_version")
	_assert_true(String(bad_schema.get("code", "")) == "INVALID_SCHEMA", "Error code is INVALID_SCHEMA")
	print("[PASS] Path-Traversal, Legacy Init & Schema v1 Security Guards")


func _test_career_commit_reaches_local_cloud(catalog: Array[Dictionary]) -> void:
	var cloud_dir: String = TEST_TMP_DIR + "/career_cloud"
	var local_meta: String = TEST_TMP_DIR + "/career_meta.json"
	var bridge: PlatformBridge = PlatformBridge.new(SteamPlatformBackend.new(), LocalPlatformBackend.new(cloud_dir))
	var init_res: Dictionary = bridge.initialize(480, true)
	_assert_true(bool(init_res.get("ok", false)) and bridge.get_active_backend_id() == "local",
		"Career sync falls back to the local backend")
	var profile: MetaProfile = MetaProfile.new()
	var newly: Array[String] = profile.commit_run_progress({
		"run_id": 909, "victory": true, "day_reached": 8, "endless_day": 0,
		"impostors_caught": 4, "false_rejects": 0, "impostors_tamed": 0,
		"max_single_day_score": 70, "final_budget": 12, "final_reputation": 3,
		"primary_archetype": "SEC",
	}, catalog)
	_assert_true(newly.has("ach_first_victory"), "Play-loop commit unlocks the first victory before sync")
	var sync_res: Dictionary = bridge.sync_meta_profile_to_cloud(profile, local_meta)
	_assert_true(bool(sync_res.get("ok", false)), "sync_meta_profile_to_cloud accepts a committed profile")
	var loaded: MetaProfile = MetaProfile.new()
	var load_res: Dictionary = bridge.load_meta_profile_with_cloud(loaded, local_meta)
	_assert_true(bool(load_res.get("ok", false)), "Cloud/local profile load succeeds after career sync")
	_assert_true(loaded.total_victories == 1 and loaded.total_impostors_caught == 4,
		"Loaded profile keeps the committed victory and catch count")
	_assert_true(bridge.is_achievement_unlocked("ach_first_victory"), "Local backend received the unlocked achievement")
	print("[PASS] Career Commit Syncs Through PlatformBridge Local Cloud")
