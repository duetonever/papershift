extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== Paper Shift: Impostor Desk — Meta Progression & Endless Test Suite (M3-05) ===")
	var data: DataLoader = DataLoader.new()
	_assert_true(data.load_all("res://data"), "DataLoader loaded base data cleanly")
	var loc_ok: bool = LocalizationLoader.load_csv_into_server("res://data/localization.csv")
	_assert_true(loc_ok, "LocalizationLoader loaded localization.csv + i18n_fragments")

	var catalog: Array[Dictionary] = MetaProfile.load_achievements_catalog("res://data/achievements.json")
	_test_achievements_catalog_and_trilingual(catalog)
	_test_profile_schema_v1_roundtrip(catalog)
	_test_all_10_achievements_accuracy_and_idempotency(catalog)
	_test_endless_encounter_generator(data)
	_test_meta_overlay_view_headless(catalog)
	_test_user_prefs_roundtrip()
	_test_run_ledger_and_endless_entry(data)
	_test_career_commit_is_idempotent(catalog)

	print("=== M3-05 Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _test_achievements_catalog_and_trilingual(catalog: Array[Dictionary]) -> void:
	_assert_true(catalog.size() == 10, "achievements.json loads exactly 10 achievements (got %d)" % catalog.size())

	var seen_ids: Dictionary = {}
	var keys_to_check: Array[String] = [
		"META_OVERLAY_TITLE",
		"META_OVERLAY_SUBTITLE",
		"META_STATS_HEADER",
		"META_STAT_RUNS",
		"META_STAT_VICTORIES",
		"META_STAT_IMPOSTORS",
		"META_STAT_FALSE_REJECTS",
		"META_STAT_BEST_SCORE",
		"META_STAT_BEST_ENDLESS",
		"META_ENDLESS_DAY_VAL",
		"META_ENDLESS_NONE",
		"META_ARCHETYPES_HEADER",
		"META_ARCHETYPE_COUNT",
		"META_ACH_HEADER",
		"META_ACH_UNLOCKED",
		"META_ACH_LOCKED",
		"META_BTN_OPEN",
		"META_BTN_ENDLESS",
		"META_BTN_ENDLESS_LOCKED",
		"META_BTN_CLOSE",
		"META_ENDLESS_TITLE",
		"META_ENDLESS_DESC"
	]

	for ach: Dictionary in catalog:
		var ach_id: String = String(ach.get("id", ""))
		var title_k: String = String(ach.get("title_key", ""))
		var desc_k: String = String(ach.get("desc_key", ""))
		var cond_t: String = String(ach.get("condition_type", ""))
		var thresh: int = int(ach.get("threshold", 0))
		_assert_true(ach_id != "" and not seen_ids.has(ach_id), "Unique non-empty achievement id: " + ach_id)
		seen_ids[ach_id] = true
		_assert_true(title_k.begins_with("META_") and desc_k.begins_with("META_"),
			"Achievement %s uses META_ i18n keys" % ach_id)
		_assert_true(cond_t != "" and thresh > 0, "Achievement %s has valid condition_type & threshold" % ach_id)
		keys_to_check.append(title_k)
		keys_to_check.append(desc_k)

	var missing_count: int = 0
	for loc: String in ["zh_CN", "en", "ja"]:
		TranslationServer.set_locale(loc)
		for k: String in keys_to_check:
			var translated: String = TranslationServer.translate(k)
			if translated == "" or translated == k:
				missing_count += 1
				printerr("Missing M3-05 translation [%s] for key: %s" % [loc, k])
	TranslationServer.set_locale("zh_CN")

	_assert_true(missing_count == 0,
		"100%% trilingual zh_CN/en/ja coverage for all 10 achievements & META_ UI keys (missing=%d)" % missing_count)
	print("[PASS] achievements.json (10 achievements) & Full Trilingual Coverage (%d keys x 3 locales)" % keys_to_check.size())


func _test_profile_schema_v1_roundtrip(catalog: Array[Dictionary]) -> void:
	var profile: MetaProfile = MetaProfile.new()
	profile.record_run_outcome({
		"victory": true,
		"day_reached": 11,
		"impostors_caught": 4,
		"false_rejects": 1,
		"max_single_day_score": 118,
		"final_budget": 54,
		"reputation_lost": 1,
		"impostors_tamed": 1,
		"primary_archetype": "AUDIT"
	}, catalog)

	var serialized: Dictionary = profile.to_dict()
	_assert_true(int(serialized.get("schema_version", 0)) == 1, "MetaProfile to_dict() writes schema_version == 1")

	var temp_path: String = "user://test_meta_profile_roundtrip_m3_05.json"
	var saved_ok: bool = profile.save_to_file(temp_path)
	_assert_true(saved_ok, "MetaProfile save_to_file() succeeded")

	var loaded: MetaProfile = MetaProfile.new()
	var loaded_ok: bool = loaded.load_from_file(temp_path)
	_assert_true(loaded_ok, "MetaProfile load_from_file() succeeded")
	_assert_true(loaded.total_runs == 1 and loaded.total_victories == 1, "Roundtrip preserves runs/victories")
	_assert_true(loaded.total_impostors_caught == 4 and loaded.total_false_rejects == 1,
		"Roundtrip preserves impostor/false_reject counters")
	_assert_true(loaded.highest_single_day_score == 118 and loaded.highest_endless_day == 11,
		"Roundtrip preserves best score & endless day")
	_assert_true(int(loaded.archetype_clears.get("AUDIT", 0)) == 1 and int(loaded.archetype_clears.get("SEC", 0)) == 0,
		"Roundtrip preserves archetype_clears")
	_assert_true(loaded.unlocked_achievements == profile.unlocked_achievements and loaded.unlocked_achievements.size() >= 5,
		"Roundtrip preserves exact unlocked_achievements (%d)" % loaded.unlocked_achievements.size())

	# Schema version guard & malformed/missing/corrupt save regression checks
	var guarded_profile: MetaProfile = MetaProfile.new()
	guarded_profile.total_runs = 7
	guarded_profile.total_victories = 3
	guarded_profile.unlocked_achievements.append("ach_first_victory")

	_assert_true(not guarded_profile.from_dict({"schema_version": 99, "total_runs": 5}),
		"MetaProfile rejects unsupported schema_version")
	_assert_true(guarded_profile.total_runs == 7 and guarded_profile.total_victories == 3,
		"Unsupported schema_version preserves existing profile state")

	_assert_true(not guarded_profile.from_dict({"schema_version": null, "total_runs": 1}),
		"MetaProfile safely rejects null schema_version without runtime error")
	_assert_true(not guarded_profile.from_dict({"schema_version": [1], "total_runs": 1}),
		"MetaProfile safely rejects Array schema_version without runtime error")
	_assert_true(guarded_profile.total_runs == 7 and guarded_profile.unlocked_achievements == ["ach_first_victory"],
		"Invalid schema_version preserves existing profile state")

	var missing_path: String = "user://test_meta_missing_file_m3_05.json"
	if FileAccess.file_exists(missing_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(missing_path))
	_assert_true(not guarded_profile.load_from_file(missing_path),
		"Missing save file returns false cleanly")
	_assert_true(guarded_profile.total_runs == 7 and guarded_profile.total_victories == 3,
		"Missing save file preserves existing profile state")

	var corrupt_path: String = "user://test_meta_corrupt_m3_05.json"
	var cf: FileAccess = FileAccess.open(corrupt_path, FileAccess.WRITE)
	cf.store_string("{bad")
	cf.close()
	_assert_true(not guarded_profile.load_from_file(corrupt_path),
		"Corrupt JSON ('{bad') fails silently and returns false")
	_assert_true(guarded_profile.total_runs == 7 and guarded_profile.unlocked_achievements == ["ach_first_victory"],
		"Corrupt JSON preserves existing profile state")

	var nondict_path: String = "user://test_meta_nondict_m3_05.json"
	var nf: FileAccess = FileAccess.open(nondict_path, FileAccess.WRITE)
	nf.store_string("[1,2]")
	nf.close()
	_assert_true(not guarded_profile.load_from_file(nondict_path),
		"Non-dict JSON ('[1,2]') returns false cleanly")
	_assert_true(guarded_profile.total_runs == 7 and guarded_profile.total_victories == 3,
		"Non-dict JSON preserves existing profile state")

	var null_fields_profile: MetaProfile = MetaProfile.new()
	var null_ok: bool = null_fields_profile.from_dict({
		"schema_version": 1,
		"total_runs": null,
		"total_victories": [],
		"total_impostors_caught": {"bad": 1},
		"highest_single_day_score": "invalid",
		"archetype_clears": {"AUDIT": null, "COMPLY": [3], "SEC": 2},
		"unlocked_achievements": [null, 123, {}, "ach_first_victory", "  "]
	})
	_assert_true(null_ok, "Valid schema v1 with null/malformed fields recovers cleanly")
	_assert_true(null_fields_profile.total_runs == 0 and null_fields_profile.total_victories == 0,
		"Null/Array scalar fields default safely to 0")
	_assert_true(null_fields_profile.total_impostors_caught == 0 and null_fields_profile.highest_single_day_score == 0,
		"Dict/String scalar fields default safely to 0")
	_assert_true(int(null_fields_profile.archetype_clears.get("AUDIT", -1)) == 0
		and int(null_fields_profile.archetype_clears.get("COMPLY", -1)) == 0
		and int(null_fields_profile.archetype_clears.get("SEC", -1)) == 2,
		"Malformed archetype_clears entries default safely to 0 while valid ints load")
	_assert_true(null_fields_profile.unlocked_achievements == ["ach_first_victory"],
		"Non-string/empty entries in unlocked_achievements are safely skipped (got %s)" % str(null_fields_profile.unlocked_achievements))

	for cleanup_path: String in [temp_path, corrupt_path, nondict_path]:
		if FileAccess.file_exists(cleanup_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cleanup_path))
	print("[PASS] MetaProfile schema v1 save/load roundtrip, corrupt/missing/null resilience & schema guard")


func _test_all_10_achievements_accuracy_and_idempotency(catalog: Array[Dictionary]) -> void:
	var p: MetaProfile = MetaProfile.new()

	# Run 1: Defeat on Day 4 with 1 impostor caught, $60 budget (defeat must NOT unlock surplus win, victory, clean, flawless)
	var u1: Array[String] = p.record_run_outcome({
		"victory": false,
		"day_reached": 4,
		"impostors_caught": 1,
		"false_rejects": 0,
		"max_single_day_score": 42,
		"final_budget": 60,
		"reputation_lost": 3,
		"impostors_tamed": 0,
		"primary_archetype": "AUDIT"
	}, catalog)
	_assert_true(u1.size() == 1 and u1.has("ach_first_impostor"),
		"Run 1 defeat unlocks ONLY ach_first_impostor (got %s)" % str(u1))
	_assert_true(int(p.archetype_clears.get("AUDIT", 0)) == 0, "Defeat does not increment archetype_clears")

	# Run 2: First 8-day victory (AUDIT), lost 1 rep & 1 false reject -> unlocks first_victory + surplus_budget_50
	var u2: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 8,
		"impostors_caught": 3,
		"false_rejects": 1,
		"max_single_day_score": 88,
		"final_budget": 52,
		"reputation_lost": 1,
		"impostors_tamed": 0,
		"primary_archetype": "AUDIT"
	}, catalog)
	_assert_true(u2.size() == 2 and u2.has("ach_first_victory") and u2.has("ach_surplus_budget_50"),
		"Run 2 unlocks ach_first_victory & ach_surplus_budget_50 only (got %s)" % str(u2))
	_assert_true(not p.is_achievement_unlocked("ach_flawless_victory"), "1 rep lost must NOT unlock flawless victory")
	_assert_true(not p.is_achievement_unlocked("ach_clean_victory"), "1 false reject must NOT unlock clean victory")

	# Run 3: COMPLY victory with 4-Comply tame, flawless (rep_lost=0), 1 false reject
	var u3: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 9,
		"impostors_caught": 2,
		"false_rejects": 1,
		"max_single_day_score": 99,
		"final_budget": 20,
		"reputation_lost": 0,
		"impostors_tamed": 1,
		"primary_archetype": "COMPLY"
	}, catalog)
	_assert_true(u3.size() == 2 and u3.has("ach_flawless_victory") and u3.has("ach_tame_impostor"),
		"Run 3 unlocks ach_flawless_victory & ach_tame_impostor (got %s)" % str(u3))
	_assert_true(not p.is_achievement_unlocked("ach_score_100"), "Score 99 must NOT unlock score 100")
	_assert_true(not p.is_achievement_unlocked("ach_endless_day_10"), "Endless Day 9 must NOT unlock Day 10")

	# Run 4: SEC victory, clean (0 false rejects), score 105, Endless Day 10 reached
	var u4: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 10,
		"impostors_caught": 2,
		"false_rejects": 0,
		"max_single_day_score": 105,
		"final_budget": 18,
		"reputation_lost": 1,
		"impostors_tamed": 0,
		"primary_archetype": "SEC"
	}, catalog)
	_assert_true(u4.size() == 3 and u4.has("ach_score_100") and u4.has("ach_endless_day_10") and u4.has("ach_clean_victory"),
		"Run 4 unlocks score_100, endless_day_10 & clean_victory (got %s)" % str(u4))

	# Run 5: PANTRY victory + 2 impostors caught (lifetime reaches 1+3+2+2+2 = 10 -> impostor_hunter_10)
	var u5: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 8,
		"impostors_caught": 2,
		"false_rejects": 0,
		"max_single_day_score": 76,
		"final_budget": 12,
		"reputation_lost": 1,
		"impostors_tamed": 0,
		"primary_archetype": "PANTRY"
	}, catalog)
	_assert_true(u5.size() == 1 and u5.has("ach_impostor_hunter_10"),
		"Run 5 unlocks ach_impostor_hunter_10 at 10 lifetime impostors (got %s)" % str(u5))
	_assert_true(p.get_cleared_archetype_count() == 4 and not p.is_achievement_unlocked("ach_all_archetypes"),
		"4/5 archetypes cleared does NOT prematurely unlock ach_all_archetypes")

	# Run 6: ARCHIVE victory via synergy_counts -> completes 5/5 archetypes!
	var u6: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 8,
		"impostors_caught": 1,
		"false_rejects": 0,
		"max_single_day_score": 82,
		"final_budget": 24,
		"reputation_lost": 0,
		"impostors_tamed": 0,
		"synergy_counts": {"AUDIT": 1, "COMPLY": 0, "SEC": 0, "PANTRY": 0, "ARCHIVE": 4}
	}, catalog)
	_assert_true(u6.size() == 1 and u6.has("ach_all_archetypes"),
		"Run 6 unlocks ach_all_archetypes as 10th achievement (got %s)" % str(u6))
	_assert_true(p.unlocked_achievements.size() == 10, "All 10 achievements unlocked (got %d)" % p.unlocked_achievements.size())

	# Run 7: Repeat maxed-out victory -> strict idempotency (zero new unlocks, zero duplicates)
	var u7: Array[String] = p.record_run_outcome({
		"victory": true,
		"day_reached": 16,
		"impostors_caught": 10,
		"false_rejects": 0,
		"max_single_day_score": 200,
		"final_budget": 99,
		"reputation_lost": 0,
		"impostors_tamed": 2,
		"primary_archetype": "AUDIT"
	}, catalog)
	_assert_true(u7.is_empty(), "Idempotency: repeat maxed run returns 0 newly unlocked achievements (got %s)" % str(u7))
	_assert_true(p.unlocked_achievements.size() == 10, "Idempotency: unlocked_achievements stays at 10 with zero duplicates")
	_assert_true(p.total_runs == 7 and p.total_victories == 6 and p.highest_endless_day == 16,
		"Lifetime counters keep accumulating after all achievements unlock")
	print("[PASS] All 10 Achievements Accuracy & Repeat-Run Idempotency Verified")


func _test_endless_encounter_generator(data: DataLoader) -> void:
	var valid_types: Array[String] = MetaProfile.ENDLESS_INTERFERENCE_CYCLE
	var prev_target: int = 58
	var seen_types: Dictionary = {}

	# Clamping regression check for day < 9 (-3, 0, 8 -> clamped to Day 9, target_score == 68)
	for low_day: int in [-3, 0, 8]:
		var clamped: Dictionary = MetaProfile.build_endless_encounter(low_day)
		_assert_true(int(clamped.get("day", 0)) == 9 and int(clamped.get("target_score", 0)) == 68,
			"build_endless_encounter(%d) clamps to Day 9 with target_score == 68 (got day=%d, target=%d)" % [
				low_day, int(clamped.get("day", 0)), int(clamped.get("target_score", 0))
			])
		_assert_true(String(clamped.get("interference_type", "")) == "STRIKE_SLOT_1"
			and int(clamped.get("boss_rule_shields", -1)) == 0,
			"build_endless_encounter(%d) matches Day 9 interference & 0 boss shields" % low_day)

	for day: int in range(9, 21):
		var enc: Dictionary = MetaProfile.build_endless_encounter(day)
		var enc_repeat: Dictionary = MetaProfile.build_endless_encounter(day)
		_assert_true(enc == enc_repeat, "Endless encounter Day %d is 100%% deterministic" % day)

		var expected_target: int = 58 + (day - 8) * 10
		var actual_target: int = int(enc.get("target_score", 0))
		_assert_true(actual_target == expected_target and actual_target > prev_target,
			"Endless Day %d target_score monotonically scales (%d == %d)" % [day, actual_target, expected_target])
		prev_target = actual_target

		var itype: String = String(enc.get("interference_type", ""))
		_assert_true(valid_types.has(itype), "Endless Day %d valid interference_type: %s" % [day, itype])
		seen_types[itype] = true

		var expected_shields: int = 2 if (day % 4 == 0) else 0
		var actual_shields: int = int(enc.get("boss_rule_shields", -1))
		_assert_true(actual_shields == expected_shields,
			"Endless Day %d boss_rule_shields == %d (got %d)" % [day, expected_shields, actual_shields])

		_assert_true(String(enc.get("title_key", "")) == "META_ENDLESS_TITLE",
			"Endless Day %d uses META_ENDLESS_TITLE" % day)
		_assert_true(String(enc.get("desc_key", "")) == "META_ENDLESS_DESC",
			"Endless Day %d uses META_ENDLESS_DESC" % day)
		_assert_true(String(enc.get("detail_key", "")) == "META_ENDLESS_FX_%s" % itype,
			"Endless Day %d names today's interference detail key" % day)

	_assert_true(seen_types.size() == valid_types.size(),
		"Days 9..20 rotate through all 5 interference types (got %d)" % seen_types.size())
	for loc: String in ["zh_CN", "en", "ja"]:
		TranslationServer.set_locale(loc)
		for fx_type: String in valid_types:
			var fx_key: String = "META_ENDLESS_FX_%s" % fx_type
			var fx_text: String = tr(fx_key).format({"val": 4})
			_assert_true(fx_text != "" and fx_text != fx_key and not fx_text.contains("{val}"),
				"Endless interference %s localized in %s" % [fx_type, loc])
	TranslationServer.set_locale("zh_CN")

	# End-to-end simulation check against Day 12 Endless Boss with 2 rule shields
	var enc12: Dictionary = MetaProfile.build_endless_encounter(12)
	var sim_slots: Array[Dictionary] = [
		_make_unit(data.get_unit("arc_curator")),
		_make_unit(data.get_unit("sec_chief")),
		_make_unit(data.get_unit("sec_tactician")),
		_make_unit(data.get_unit("sec_captain")),
		_make_unit(data.get_unit("sec_patrol"))
	]
	var sim_res: Dictionary = BattleSimulator.simulate(sim_slots, enc12, 20, data, 1212)
	var boss_blocks: int = 0
	for ev: Variant in sim_res.get("events", []):
		if ev is Dictionary and String((ev as Dictionary).get("type", "")) == "BOSS_SHIELD_BLOCK":
			boss_blocks += 1
	_assert_true(boss_blocks == 2 and not bool(sim_res.get("circuit_broken", true)),
		"BattleSimulator cleanly simulates Day 12 Endless Boss with 2 rule shields (blocks=%d)" % boss_blocks)
	print("[PASS] Endless Overtime Encounter Generator (Days 9..20 monotonic, 5-type rotation, Day 12/16/20 Boss shields)")


func _test_meta_overlay_view_headless(catalog: Array[Dictionary]) -> void:
	var view: MetaOverlayView = MetaOverlayView.new()
	root.add_child(view)
	_assert_true(not view.visible, "MetaOverlayView starts hidden by default")

	var endless_clicks: Array[int] = [0]
	var close_clicks: Array[int] = [0]
	view.endless_requested.connect(func() -> void: endless_clicks[0] += 1)
	view.closed.connect(func() -> void: close_clicks[0] += 1)

	# 1. Fresh profile (0 victories) -> Endless button locked
	var empty_profile: MetaProfile = MetaProfile.new()
	view.open(empty_profile, catalog)
	_assert_true(view.visible, "MetaOverlayView becomes visible on open()")
	_assert_true(view.ach_cards.size() == 10, "MetaOverlayView renders all 10 achievement cards (got %d)" % view.ach_cards.size())
	_assert_true(view.btn_endless.disabled, "Endless button disabled before first victory")

	# 2. Experienced profile (1+ victory) -> Endless button enabled + signal check
	var vet_profile: MetaProfile = MetaProfile.new()
	vet_profile.record_run_outcome({
		"victory": true,
		"day_reached": 12,
		"impostors_caught": 5,
		"false_rejects": 0,
		"max_single_day_score": 120,
		"final_budget": 55,
		"reputation_lost": 0,
		"impostors_tamed": 1,
		"primary_archetype": "COMPLY"
	}, catalog)
	view.refresh(vet_profile, catalog)
	_assert_true(not view.btn_endless.disabled, "Endless button enabled after first victory")
	_assert_true((view.stat_value_labels["best_score"] as Label).text == "120", "Stat label reflects highest_single_day_score")

	view.btn_endless.pressed.emit()
	_assert_true(endless_clicks[0] == 1, "endless_requested signal emitted on button press")

	# 3. Live trilingual refresh check (zero raw META_ keys)
	for loc: String in ["zh_CN", "en", "ja"]:
		TranslationServer.set_locale(loc)
		view.refresh_locale()
		_assert_true(view.lbl_title.text != "" and not view.lbl_title.text.begins_with("META_"),
			"MetaOverlayView title localized in %s: %s" % [loc, view.lbl_title.text])
		_assert_true(view.btn_endless.text != "" and not view.btn_endless.text.begins_with("META_"),
			"MetaOverlayView endless button localized in %s" % loc)
		_assert_true(view.btn_close.text != "" and not view.btn_close.text.begins_with("META_"),
			"MetaOverlayView close button localized in %s" % loc)
	TranslationServer.set_locale("zh_CN")

	view.btn_close.pressed.emit()
	_assert_true(not view.visible and close_clicks[0] == 1, "Close button hides modal and emits closed signal")

	root.remove_child(view)
	view.free()
	print("[PASS] MetaOverlayView Headless Instantiation, Refresh, Signals & Trilingual Switching")


func _test_user_prefs_roundtrip() -> void:
	var prefs: UserPrefs = UserPrefs.new()
	prefs.locale = "ja"
	prefs.muted = true
	_assert_true(not prefs.from_dict({"schema_version": 9, "locale": "en"}), "UserPrefs rejects an unknown schema")
	_assert_true(prefs.locale == "ja" and prefs.muted, "Rejected UserPrefs schema leaves the previous values")
	_assert_true(prefs.from_dict({"schema_version": 1, "locale": "fr", "muted": false, "tutorial_dismissed": true}),
		"UserPrefs accepts schema v1")
	_assert_true(prefs.locale == "zh_CN" and not prefs.muted and prefs.tutorial_dismissed,
		"Unknown locale falls back to zh_CN and flags round-trip")
	var path: String = "user://test_user_prefs_m4.json"
	prefs.locale = "en"
	prefs.muted = true
	_assert_true(prefs.save_to_file(path), "UserPrefs save_to_file succeeded")
	var loaded: UserPrefs = UserPrefs.new()
	_assert_true(loaded.load_from_file(path), "UserPrefs load_from_file succeeded")
	_assert_true(loaded.locale == "en" and loaded.muted and loaded.tutorial_dismissed, "UserPrefs file round-trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("[PASS] UserPrefs schema, locale fallback & file round-trip")


func _test_run_ledger_and_endless_entry(data: DataLoader) -> void:
	var gs: GameState = GameState.new()
	gs.start_new_run(data, 4242, 8)
	var first_id: int = gs.run_id
	_assert_true(first_id > 0, "start_new_run assigns a positive run_id")
	var r1: Dictionary = gs.reject_candidate(0)
	var r2: Dictionary = gs.reject_candidate(1)
	var hits: int = (1 if bool(r1.get("caught_impostor", false)) else 0) + (1 if bool(r2.get("caught_impostor", false)) else 0)
	var misses: int = (0 if bool(r1.get("caught_impostor", false)) else 1) + (0 if bool(r2.get("caught_impostor", false)) else 1)
	_assert_true(bool(r1.get("ok", false)) and bool(r2.get("ok", false)), "Ledger setup consumed two reject stamps")
	_assert_true(gs.run_impostors_caught == hits and gs.run_false_rejects == misses,
		"Rejects update the authoritative run ledger (hits=%d misses=%d)" % [gs.run_impostors_caught, gs.run_false_rejects])
	var loaded: GameState = GameState.new()
	_assert_true(loaded.from_save_dict(gs.to_save_dict(), data), "Run ledger save loaded")
	_assert_true(loaded.run_id == gs.run_id and loaded.run_impostors_caught == hits and loaded.run_false_rejects == misses,
		"Save/load keeps run_id and shop-verdict counters")

	var battle: GameState = GameState.new()
	battle.start_new_run(data, 77, 8)
	battle.slots[0] = _as_impostor(data.get_unit("sec_guard"))
	battle.slots[1] = _make_unit(data.get_unit("cmp_intern"))
	battle.slots[2] = _make_unit(data.get_unit("cmp_counsel"))
	battle.slots[3] = _make_unit(data.get_unit("cmp_notary"))
	battle.slots[4] = _make_unit(data.get_unit("cmp_inspector"))
	battle.current_encounter = data.get_encounter_for_day(1)
	var sim: Dictionary = battle.start_battle_simulation()
	var tamed_events: int = GameState.count_result_events(sim, "IMPOSTOR_TAMED")
	battle.finish_battle_playback()
	_assert_true(tamed_events >= 1 and battle.run_impostors_tamed == tamed_events,
		"Tame count comes from the battle result, not from playback steps (events=%d ledger=%d)" % [tamed_events, battle.run_impostors_tamed])

	var cont: GameState = GameState.new()
	cont.start_new_run(data, 88, 8)
	cont.day = 8
	cont.max_days = 8
	cont.phase = GameState.Phase.VICTORY
	cont.last_battle_result = {"victory": true, "final_score": 80, "target_score": 58}
	cont.run_campaign_cleared = true
	cont.budget = 17
	cont.slots[0] = _make_unit(data.get_unit("sec_chief"))
	var kept_name: String = String(cont.slots[0].get("name_key", ""))
	_assert_true(cont.begin_endless_overtime(), "Day 8 victory can continue into endless")
	_assert_true(cont.day == 9 and cont.phase == GameState.Phase.SHOP_AND_ARRANGE, "Continuation lands on endless day 9 shop")
	_assert_true(cont.budget == 17 and String(cont.slots[0].get("name_key", "")) == kept_name, "Continuation keeps roster and budget")
	_assert_true(int(cont.current_encounter.get("day", 0)) == 9 and bool(cont.current_encounter.get("is_endless", false)),
		"Continuation replaces the encounter with the endless crisis")
	_assert_true(cont.shop_offers.size() == 3 and not cont.active_rules.is_empty(), "Continuation regenerates day-9 shop and directives")

	var stale: GameState = GameState.new()
	stale.start_new_run(data, 99, 8)
	stale.day = 3
	stale.current_encounter = data.get_encounter_for_day(3)
	stale.shop_offers.clear()
	var old_enc: String = String(stale.current_encounter.get("id", ""))
	_assert_true(stale.begin_endless_overtime(), "Veteran shortcut from day 3 enters endless")
	_assert_true(stale.day == 9 and stale.shop_offers.size() == 3, "Veteran shortcut rebuilds a 3-card day-9 shop")
	_assert_true(String(stale.current_encounter.get("id", "")) != old_enc and String(stale.current_encounter.get("id", "")).begins_with("enc_endless"),
		"Veteran shortcut does not keep the day-3 crisis")

	var dead: GameState = GameState.new()
	dead.start_new_run(data, 101, 8)
	dead.phase = GameState.Phase.GAME_OVER
	dead.reputation = 0
	dead.budget = 1
	dead.day = 4
	dead.slots[0] = _make_unit(data.get_unit("sec_guard"))
	_assert_true(dead.begin_endless_overtime(), "Game over can start a fresh endless dive")
	_assert_true(dead.day == 9 and dead.reputation == GameState.MAX_REPUTATION and dead.budget == GameState.STARTING_BUDGET,
		"Fresh endless dive restores reputation and budget")
	_assert_true(dead.slots[0].is_empty(), "Fresh endless dive does not keep the failed roster")

	var locked: GameState = GameState.new()
	locked.start_new_run(data, 102, 8)
	locked.phase = GameState.Phase.BATTLE_SIMULATION
	var locked_day: int = locked.day
	_assert_true(not locked.begin_endless_overtime(), "Endless entry is refused during battle playback")
	_assert_true(locked.phase == GameState.Phase.BATTLE_SIMULATION and locked.day == locked_day, "Refused endless entry does not mutate the battle")
	print("[PASS] Run ledger, tame-from-result, endless continuation & fresh dive")


func _test_career_commit_is_idempotent(catalog: Array[Dictionary]) -> void:
	var profile: MetaProfile = MetaProfile.new()
	var summary: Dictionary = {
		"run_id": 42, "victory": true, "day_reached": 8, "endless_day": 0,
		"impostors_caught": 3, "false_rejects": 0, "impostors_tamed": 1,
		"max_single_day_score": 90, "final_budget": 20, "final_reputation": 3,
		"primary_archetype": "SEC",
	}
	var first: Array[String] = profile.commit_run_progress(summary, catalog)
	_assert_true(profile.total_runs == 1 and profile.total_victories == 1 and profile.total_impostors_caught == 3,
		"First career commit books the day-8 victory once")
	_assert_true(first.has("ach_first_victory") and first.has("ach_flawless_victory"),
		"Day-8 clear with full reputation unlocks victory achievements")
	var repeat: Array[String] = profile.commit_run_progress(summary, catalog)
	_assert_true(repeat.is_empty() and profile.total_runs == 1 and profile.total_victories == 1 and profile.total_impostors_caught == 3,
		"Repeating the same commit does not double-count")

	var extended: Dictionary = summary.duplicate(true)
	extended["day_reached"] = 12
	extended["endless_day"] = 12
	extended["impostors_caught"] = 5
	extended["max_single_day_score"] = 110
	var more: Array[String] = profile.commit_run_progress(extended, catalog)
	_assert_true(profile.total_runs == 1 and profile.total_victories == 1 and profile.total_impostors_caught == 5,
		"Endless progress extends the same run instead of starting another")
	_assert_true(profile.highest_endless_day == 12 and profile.highest_single_day_score == 110,
		"Endless extension updates the high-water marks")
	_assert_true(more.has("ach_endless_day_10"), "Reaching endless day 12 unlocks the day-10 achievement")

	var restored: MetaProfile = MetaProfile.new()
	_assert_true(restored.from_dict(profile.to_dict()), "Booked-run profile reloaded")
	var after_load: Array[String] = restored.commit_run_progress(extended, catalog)
	_assert_true(after_load.is_empty() and restored.total_runs == 1 and restored.total_impostors_caught == 5,
		"Reloading booked_runs prevents a second lifetime increment")

	var jumped: MetaProfile = MetaProfile.new()
	jumped.commit_run_progress({
		"run_id": 5, "victory": false, "day_reached": 9, "endless_day": 9,
		"impostors_caught": 1, "false_rejects": 2, "final_reputation": 3,
		"final_budget": 9, "max_single_day_score": 40, "impostors_tamed": 0,
	}, catalog)
	_assert_true(jumped.total_runs == 1 and jumped.total_victories == 0 and jumped.highest_endless_day == 9,
		"An endless checkpoint before a campaign clear does not count as a victory")
	_assert_true(not jumped.is_achievement_unlocked("ach_flawless_victory") and not jumped.is_achievement_unlocked("ach_first_victory"),
		"Flawless and first-victory stay locked until the run is actually won")
	print("[PASS] Career commit idempotency, endless extension & booked-run reload")


func _as_impostor(u_def: Dictionary) -> Dictionary:
	var unit: Dictionary = _make_unit(u_def)
	unit["is_impostor"] = true
	return unit


func _make_unit(u_def: Dictionary) -> Dictionary:
	return {
		"unit_id": String(u_def.get("id", "")),
		"name_key": String(u_def.get("name_key", "")),
		"dept": String(u_def.get("dept", "AUDIT")),
		"cost": int(u_def.get("cost", 3)),
		"power": int(u_def.get("base_power", 4)),
		"coffee_bonus": 0,
		"skill_type": String(u_def.get("skill_type", "")),
		"skill_value": int(u_def.get("skill_value", 0)),
		"skill_desc_key": String(u_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(u_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(u_def.get("betrayal_value", 3)),
		"color_hex": String(u_def.get("color_hex", "#4A5568")),
		"is_impostor": false,
		"revealed_impostor": false
	}
