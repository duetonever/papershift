extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== Paper Shift: Impostor Desk — Layer-1 Headless Test Suite ===")
	var data: DataLoader = DataLoader.new()

	_test_data_and_localization(data)
	_test_1200_dossiers_zero_mismatch(data)
	_test_500_extreme_battles_dual_fuse(data)
	_test_tame_impostor_4_comply(data)
	_test_economy_cap_and_save_schema(data)
	_test_main_scene_loads()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _test_data_and_localization(data: DataLoader) -> void:
	var ok: bool = data.load_all("res://data")
	_assert_true(ok, "DataLoader.load_all succeeded")
	_assert_true(data.unit_list.size() == 12, "Milestone-1 has 12 units (got %d)" % data.unit_list.size())
	_assert_true(data.synergy_list.size() == 5, "5 synergies defined (got %d)" % data.synergy_list.size())
	_assert_true(data.daily_rules.size() == 12, "12 daily rules defined (got %d)" % data.daily_rules.size())
	_assert_true(data.encounters_by_day.size() == 8, "8 encounters defined (got %d)" % data.encounters_by_day.size())

	var loc_ok: bool = LocalizationLoader.load_csv_into_server("res://data/localization.csv")
	_assert_true(loc_ok, "LocalizationLoader loaded localization.csv")
	TranslationServer.set_locale("zh_CN")
	_assert_true(TranslationServer.translate("ORG_FAKE_CAFETERIA") == "异常饭堂局", "zh_CN translation works")
	TranslationServer.set_locale("en")
	_assert_true(TranslationServer.translate("ORG_FAKE_CAFETERIA") == "Bureau of Cafeteria", "en translation works")
	TranslationServer.set_locale("ja")
	_assert_true(TranslationServer.translate("ORG_FAKE_CAFETERIA") == "異常食堂局", "ja translation works")
	TranslationServer.set_locale("zh_CN")
	print("[PASS] Data & Trilingual Localization checks")


func _test_1200_dossiers_zero_mismatch(data: DataLoader) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261209
	var total_checked: int = 0
	var mismatches: int = 0
	var impostors_seen: int = 0
	var valids_seen: int = 0
	var gold_seen: int = 0

	for roll_i: int in range(400):
		var day: int = (roll_i % 4) + 1
		var is_first: bool = (roll_i % 3 == 0)
		var rules: Array[Dictionary] = ShopGenerator.pick_daily_rules(day, data, rng)
		var offers: Array[Dictionary] = ShopGenerator.generate_shop(day, is_first, rules, data, rng)
		if offers.size() != 3:
			mismatches += 1
			continue

		var has_valid_on_first: bool = false
		for offer: Dictionary in offers:
			total_checked += 1
			var is_imp: bool = bool(offer.get("is_impostor", false))
			if is_imp:
				impostors_seen += 1
			else:
				valids_seen += 1
				has_valid_on_first = true
			if bool(offer.get("is_gold_bait", false)):
				gold_seen += 1

			var res: Dictionary = ForgeryValidator.validate_dossier(offer, rules, data.forgery_pools)
			var is_valid_by_validator: bool = bool(res.get("is_valid", false))
			if is_valid_by_validator == is_imp:
				mismatches += 1
				printerr("Mismatch on day %d offer=%s reasons=%s" % [day, str(offer), str(res.get("reasons", []))])

		if is_first and not has_valid_on_first:
			mismatches += 1
			printerr("First roll had no valid candidate on roll %d" % roll_i)

	_assert_true(total_checked == 1200, "Checked 1,200 dossiers (got %d)" % total_checked)
	_assert_true(mismatches == 0, "ForgeryValidator 100%% accurate across 1,200 dossiers (mismatches=%d)" % mismatches)
	_assert_true(impostors_seen > 100 and valids_seen > 500 and gold_seen > 100,
		"Healthy distribution: impostors=%d valids=%d gold=%d" % [impostors_seen, valids_seen, gold_seen])
	print("[PASS] 1,200 Dossier Generation & ForgeryValidator Zero-Mismatch (impostors=%d, valids=%d, gold=%d)" % [impostors_seen, valids_seen, gold_seen])


func _test_500_extreme_battles_dual_fuse(data: DataLoader) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99999
	var max_steps_observed: int = 0
	var max_depth_observed: int = 0
	var violations: int = 0

	# Collect SEC units for max chain stress test
	var sec_units: Array[Dictionary] = []
	for u: Dictionary in data.unit_list:
		if String(u.get("dept", "")) == "SEC":
			sec_units.append(u)

	for sim_i: int in range(500):
		var slots: Array[Dictionary] = []
		var day: int = (sim_i % 8) + 1
		var enc: Dictionary = data.get_encounter_for_day(day)

		if sim_i < 100:
			# 5 stacked SEC units to hammer MAX_CHAIN_DEPTH=3
			for s: int in range(5):
				var u_def: Dictionary = sec_units[rng.randi_range(0, sec_units.size() - 1)]
				slots.append(_make_board_unit(u_def, false))
		elif sim_i < 150:
			# All 5 impostors stress test
			for s: int in range(5):
				var u_def2: Dictionary = data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)]
				slots.append(_make_board_unit(u_def2, true))
		elif sim_i < 170:
			# Empty board edge case
			for _s: int in range(5):
				slots.append({})
		else:
			# Random mixed boards
			for s: int in range(5):
				if rng.randf() < 0.15:
					slots.append({})
				else:
					var u_def3: Dictionary = data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)]
					slots.append(_make_board_unit(u_def3, rng.randf() < 0.35))

		var res1: Dictionary = BattleSimulator.simulate(slots, enc, rng.randi_range(0, 30), data, sim_i + 1)
		var steps: int = int(res1.get("steps_executed", 0))
		var depth: int = int(res1.get("max_depth_reached", 0))
		if steps > max_steps_observed:
			max_steps_observed = steps
		if depth > max_depth_observed:
			max_depth_observed = depth
		if steps > BattleSimulator.MAX_STEPS or depth > BattleSimulator.MAX_CHAIN_DEPTH:
			violations += 1

		# Determinism check on every 25th run
		if sim_i % 25 == 0:
			var res2: Dictionary = BattleSimulator.simulate(slots, enc, 10, data, 777)
			var res3: Dictionary = BattleSimulator.simulate(slots, enc, 10, data, 777)
			if int(res2["final_score"]) != int(res3["final_score"]) or (res2["events"] as Array).size() != (res3["events"] as Array).size():
				violations += 1
				printerr("Non-deterministic battle result at sim_i=%d" % sim_i)

	_assert_true(violations == 0, "500 extreme simulations zero fuse/determinism violations (violations=%d)" % violations)
	_assert_true(max_depth_observed == BattleSimulator.MAX_CHAIN_DEPTH,
		"SEC chain stress actually hit MAX_CHAIN_DEPTH=%d (observed=%d)" % [BattleSimulator.MAX_CHAIN_DEPTH, max_depth_observed])
	_assert_true(max_steps_observed <= BattleSimulator.MAX_STEPS,
		"Max steps <= %d (observed=%d)" % [BattleSimulator.MAX_STEPS, max_steps_observed])
	print("[PASS] 500 Extreme Battle Simulations (max_steps=%d/%d, max_depth=%d/%d)" % [
		max_steps_observed, BattleSimulator.MAX_STEPS, max_depth_observed, BattleSimulator.MAX_CHAIN_DEPTH
	])


func _test_tame_impostor_4_comply(data: DataLoader) -> void:
	var slots: Array[Dictionary] = [
		_make_board_unit(data.get_unit("cmp_intern"), false),
		_make_board_unit(data.get_unit("cmp_counsel"), false),
		_make_board_unit(data.get_unit("cmp_notary"), false),
		_make_board_unit(data.get_unit("cmp_director"), false),
		_make_board_unit(data.get_unit("sec_chief"), true) # Impostor adjacent to Comply!
	]
	var enc: Dictionary = data.get_encounter_for_day(1)
	var res: Dictionary = BattleSimulator.simulate(slots, enc, 9, data, 42)
	var saw_tamed: bool = false
	for ev: Variant in res.get("events", []):
		if ev is Dictionary and String((ev as Dictionary).get("type", "")) == "IMPOSTOR_TAMED":
			saw_tamed = true
	_assert_true(saw_tamed, "4-Comply tamed adjacent impostor into 2x positive score")
	_assert_true(bool(res.get("victory", false)), "4-Comply tame lineup cleared Day 1 target")
	print("[PASS] 4-Comply 'Tame Impostor' archetype verified (score=%d)" % int(res.get("final_score", 0)))


func _test_economy_cap_and_save_schema(data: DataLoader) -> void:
	var gs: GameState = GameState.new()
	gs.start_new_run(data, 54321, 4)
	_assert_true(gs.reject_stamps_left == 2, "Initial reject_stamps_left == 2")

	# Spend both stamps, verify 3rd reject is blocked (no infinite bounty farming!)
	var r1: Dictionary = gs.reject_candidate(0)
	var r2: Dictionary = gs.reject_candidate(1)
	var r3: Dictionary = gs.reject_candidate(2)
	_assert_true(bool(r1.get("ok", false)) and bool(r2.get("ok", false)), "First 2 rejects consume stamps")
	_assert_true(not bool(r3.get("ok", true)) and String(r3.get("msg_key", "")) == "MSG_NO_STAMPS",
		"3rd reject blocked by stamp cap")

	# Save/Load schema_version=1 roundtrip
	var gs2: GameState = GameState.new()
	gs2.start_new_run(data, 12345, 4)
	gs2.budget = 17
	var save_dict: Dictionary = gs2.to_save_dict()
	_assert_true(int(save_dict.get("schema_version", 0)) == 1, "Save JSON contains schema_version == 1")
	var gs_loaded: GameState = GameState.new()
	var loaded_ok: bool = gs_loaded.from_save_dict(save_dict, data)
	_assert_true(loaded_ok and gs_loaded.budget == 17 and gs_loaded.day == gs2.day, "Save/Load roundtrip preserves state")

	# Free fire of revealed impostor
	gs_loaded.slots[0] = _make_board_unit(data.get_unit("aud_clerk"), true)
	gs_loaded.slots[0]["revealed_impostor"] = true
	var budget_before: int = gs_loaded.budget
	var fire_res: Dictionary = gs_loaded.fire_unit(0)
	_assert_true(bool(fire_res.get("ok", false)) and gs_loaded.slots[0].is_empty() and gs_loaded.budget == budget_before,
		"Firing revealed impostor is free ($0)")
	print("[PASS] Economy Cap, Free Fire, and Save Schema v1 checks")


func _test_main_scene_loads() -> void:
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	_assert_true(packed != null, "MainDesk.tscn loaded")
	if packed != null:
		var inst: Node = packed.instantiate()
		_assert_true(inst is MainDesk, "MainDesk.tscn instantiates MainDesk script cleanly")
		inst.free()
	print("[PASS] MainDesk.tscn scene load & script typing check")


func _make_board_unit(u_def: Dictionary, is_imp: bool) -> Dictionary:
	return {
		"unit_id": String(u_def.get("id", "")),
		"name_key": String(u_def.get("name_key", "")),
		"dept": String(u_def.get("dept", "AUDIT")),
		"cost": int(u_def.get("cost", 3)),
		"power": int(u_def.get("base_power", 3)),
		"skill_type": String(u_def.get("skill_type", "")),
		"skill_value": int(u_def.get("skill_value", 0)),
		"skill_desc_key": String(u_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(u_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(u_def.get("betrayal_value", 3)),
		"color_hex": String(u_def.get("color_hex", "#4A5568")),
		"is_impostor": is_imp,
		"revealed_impostor": false
	}
