extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== Paper Shift: Impostor Desk — Milestone 2 Full MVP Test Suite ===")
	var data: DataLoader = DataLoader.new()

	_test_data_and_trilingual_coverage(data)
	_test_2100_dossiers_all_8_days(data)
	_test_600_extreme_battles_dual_fuse(data)
	_test_pantry_permanent_coffee_and_archive_synergy(data)
	_test_tame_impostor_and_day8_boss(data)
	_test_economy_cap_and_save_schema(data)
	_test_asset_vault_integration()
	_test_main_scene_loads()
	_test_modular_2d_views()
	_test_3d_desk_stage(data)

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _test_data_and_trilingual_coverage(data: DataLoader) -> void:
	var ok: bool = data.load_all("res://data")
	_assert_true(ok, "DataLoader.load_all succeeded")
	_assert_true(data.unit_list.size() == 30, "Milestone 2 has 30 units (got %d)" % data.unit_list.size())
	_assert_true(data.synergy_list.size() == 5, "5 synergies defined")
	_assert_true(data.daily_rules.size() == 12, "12 daily rules defined")
	_assert_true(data.encounters_by_day.size() == 8, "8 encounters defined")

	var loc_ok: bool = LocalizationLoader.load_csv_into_server("res://data/localization.csv")
	_assert_true(loc_ok, "LocalizationLoader loaded localization.csv")

	var keys_to_check: Array[String] = []
	for u: Dictionary in data.unit_list:
		keys_to_check.append(String(u.get("name_key", "")))
		keys_to_check.append(String(u.get("skill_desc_key", "")))
	for r: Dictionary in data.daily_rules:
		keys_to_check.append(String(r.get("desc_key", "")))
	for d: int in range(1, 9):
		var enc: Dictionary = data.get_encounter_for_day(d)
		keys_to_check.append(String(enc.get("title_key", "")))
		keys_to_check.append(String(enc.get("desc_key", "")))
	for fk: Variant in data.forgery_pools.get("fake_org_keys", []):
		keys_to_check.append(String(fk))
	for ui_k: String in ["TUT_TITLE", "TUT_STEP_1", "TUT_STEP_2", "TUT_STEP_3", "TUT_START_BTN", "BTN_GUIDE", "BTN_RETRY_BOSS", "SUMMARY_RETRY_BOSS", "EVT_PANTRY_OVERDRIVE"]:
		keys_to_check.append(ui_k)

	var missing_keys: int = 0
	for loc: String in ["zh_CN", "en", "ja"]:
		TranslationServer.set_locale(loc)
		for k: String in keys_to_check:
			var translated: String = TranslationServer.translate(k)
			if translated == "" or translated == k:
				missing_keys += 1
				printerr("Missing translation [%s] for key: %s" % [loc, k])
	TranslationServer.set_locale("zh_CN")

	_assert_true(missing_keys == 0, "Zero missing trilingual keys across all 30 units/rules/encounters (missing=%d)" % missing_keys)
	print("[PASS] 30 Units, 5 Synergies, 8 Encounters & Full Trilingual Coverage (%d keys x 3 locales)" % keys_to_check.size())


func _test_2100_dossiers_all_8_days(data: DataLoader) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261209
	var total_checked: int = 0
	var mismatches: int = 0
	var impostors_seen: int = 0
	var valids_seen: int = 0
	var depts_seen: Dictionary = {}

	for roll_i: int in range(700):
		var day: int = (roll_i % 8) + 1
		var is_first: bool = (roll_i % 3 == 0)
		var rules: Array[Dictionary] = ShopGenerator.pick_daily_rules(day, data, rng)
		var offers: Array[Dictionary] = ShopGenerator.generate_shop(day, is_first, rules, data, rng)
		if offers.size() != 3:
			mismatches += 1
			continue

		var has_valid_on_first: bool = false
		for offer: Dictionary in offers:
			total_checked += 1
			depts_seen[String(offer.get("dept", ""))] = true
			var is_imp: bool = bool(offer.get("is_impostor", false))
			if is_imp:
				impostors_seen += 1
			else:
				valids_seen += 1
				has_valid_on_first = true

			var res: Dictionary = ForgeryValidator.validate_dossier(offer, rules, data.forgery_pools)
			var is_valid_by_validator: bool = bool(res.get("is_valid", false))
			if is_valid_by_validator == is_imp:
				mismatches += 1
				printerr("Mismatch on day %d offer=%s reasons=%s" % [day, str(offer), str(res.get("reasons", []))])

			# Also verify clue_field returns non-empty iff impostor
			var clue: String = ForgeryValidator.get_clue_field(offer, rules, data.forgery_pools)
			if is_imp and clue == "":
				mismatches += 1
			elif (not is_imp) and clue != "":
				mismatches += 1

		if is_first and not has_valid_on_first:
			mismatches += 1

	_assert_true(total_checked == 2100, "Checked 2,100 dossiers across Days 1-8 (got %d)" % total_checked)
	_assert_true(mismatches == 0, "ForgeryValidator & ClueFinder 100%% accurate across 2,100 dossiers (mismatches=%d)" % mismatches)
	_assert_true(depts_seen.size() == 5, "All 5 departments spawned in shop (got %d)" % depts_seen.size())
	print("[PASS] 2,100 Dossier Checks Across Days 1-8 & All 5 Depts (impostors=%d, valids=%d)" % [impostors_seen, valids_seen])


func _test_600_extreme_battles_dual_fuse(data: DataLoader) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 88888
	var max_steps_observed: int = 0
	var max_depth_observed: int = 0
	var violations: int = 0

	var sec_units: Array[Dictionary] = []
	var arc_units: Array[Dictionary] = []
	for u: Dictionary in data.unit_list:
		var d: String = String(u.get("dept", ""))
		if d == "SEC":
			sec_units.append(u)
		elif d == "ARCHIVE":
			arc_units.append(u)

	for sim_i: int in range(600):
		var slots: Array[Dictionary] = []
		var day: int = (sim_i % 8) + 1
		var enc: Dictionary = data.get_encounter_for_day(day)

		if sim_i < 100:
			for _s: int in range(5):
				slots.append(_make_board_unit(sec_units[rng.randi_range(0, sec_units.size() - 1)], false))
		elif sim_i < 200:
			# ARCHIVE + SEC hyper-chain stress test!
			slots.append(_make_board_unit(arc_units[rng.randi_range(0, arc_units.size() - 1)], false))
			slots.append(_make_board_unit(arc_units[rng.randi_range(0, arc_units.size() - 1)], false))
			slots.append(_make_board_unit(sec_units[rng.randi_range(0, sec_units.size() - 1)], false))
			slots.append(_make_board_unit(sec_units[rng.randi_range(0, sec_units.size() - 1)], false))
			slots.append(_make_board_unit(sec_units[rng.randi_range(0, sec_units.size() - 1)], false))
		elif sim_i < 250:
			for _s2: int in range(5):
				slots.append(_make_board_unit(data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)], true))
		elif sim_i < 270:
			for _s3: int in range(5):
				slots.append({})
		else:
			for _s4: int in range(5):
				if rng.randf() < 0.12:
					slots.append({})
				else:
					slots.append(_make_board_unit(data.unit_list[rng.randi_range(0, data.unit_list.size() - 1)], rng.randf() < 0.30))

		var res1: Dictionary = BattleSimulator.simulate(slots, enc, rng.randi_range(0, 35), data, sim_i + 1)
		var steps: int = int(res1.get("steps_executed", 0))
		var depth: int = int(res1.get("max_depth_reached", 0))
		if steps > max_steps_observed:
			max_steps_observed = steps
		if depth > max_depth_observed:
			max_depth_observed = depth
		if steps > BattleSimulator.MAX_STEPS or depth > BattleSimulator.MAX_CHAIN_DEPTH:
			violations += 1

		if sim_i % 30 == 0:
			var res2: Dictionary = BattleSimulator.simulate(slots, enc, 12, data, 777)
			var res3: Dictionary = BattleSimulator.simulate(slots, enc, 12, data, 777)
			if int(res2["final_score"]) != int(res3["final_score"]) or (res2["events"] as Array).size() != (res3["events"] as Array).size():
				violations += 1

	_assert_true(violations == 0, "600 extreme simulations zero fuse/determinism violations (violations=%d)" % violations)
	_assert_true(max_depth_observed == BattleSimulator.MAX_CHAIN_DEPTH,
		"Chain stress hit MAX_CHAIN_DEPTH=%d (observed=%d)" % [BattleSimulator.MAX_CHAIN_DEPTH, max_depth_observed])
	_assert_true(max_steps_observed <= BattleSimulator.MAX_STEPS,
		"Max steps <= %d (observed=%d)" % [BattleSimulator.MAX_STEPS, max_steps_observed])
	print("[PASS] 600 Extreme Battle Simulations incl. ARCHIVE+SEC Chains (max_steps=%d/%d, max_depth=%d/%d)" % [
		max_steps_observed, BattleSimulator.MAX_STEPS, max_depth_observed, BattleSimulator.MAX_CHAIN_DEPTH
	])


func _test_pantry_permanent_coffee_and_archive_synergy(data: DataLoader) -> void:
	# 1. PANTRY permanent coffee buff persistence in GameState
	var gs: GameState = GameState.new()
	gs.start_new_run(data, 1111, 8)
	gs.slots[0] = _make_board_unit(data.get_unit("pan_auntie"), false)
	gs.slots[1] = _make_board_unit(data.get_unit("pan_barista"), false)
	gs.slots[2] = _make_board_unit(data.get_unit("sec_guard"), false)
	var power_before: int = int(gs.slots[2]["power"])
	var res: Dictionary = gs.start_battle_simulation()
	var saw_coffee: bool = false
	for ev: Variant in res.get("events", []):
		if ev is Dictionary and String((ev as Dictionary).get("type", "")) == "PANTRY_COFFEE":
			saw_coffee = true
	gs.finish_battle_playback()
	var power_after: int = int(gs.slots[2]["power"])
	var coffee_after: int = int(gs.slots[2]["coffee_bonus"])
	_assert_true(saw_coffee, "PANTRY emitted PANTRY_COFFEE event")
	_assert_true(power_after > power_before and coffee_after == (power_after - power_before),
		"PANTRY permanently increased right unit power (%d -> %d, coffee=+%d)" % [power_before, power_after, coffee_after])

	# 2. ARCHIVE 2-synergy auto-clue & 4-synergy +1 reject stamp + Handoff event
	var gs_arc: GameState = GameState.new()
	gs_arc.start_new_run(data, 2222, 8)
	gs_arc.slots[0] = _make_board_unit(data.get_unit("arc_filer"), false)
	gs_arc.slots[1] = _make_board_unit(data.get_unit("arc_shredder"), false)
	gs_arc.slots[2] = _make_board_unit(data.get_unit("arc_binder"), false)
	gs_arc.slots[3] = _make_board_unit(data.get_unit("arc_curator"), false)
	gs_arc.slots[4] = _make_board_unit(data.get_unit("sec_captain"), false)

	var arc_res: Dictionary = gs_arc.start_battle_simulation()
	var saw_handoff: bool = false
	for ev2: Variant in arc_res.get("events", []):
		if ev2 is Dictionary and String((ev2 as Dictionary).get("type", "")) == "ARCHIVE_HANDOFF":
			saw_handoff = true
	_assert_true(saw_handoff, "ARCHIVE emitted ARCHIVE_HANDOFF event")
	gs_arc.finish_battle_playback()
	gs_arc.advance_to_next_day()
	_assert_true(gs_arc.reject_stamps_max == 3 and gs_arc.reject_stamps_left == 3,
		"4-Archive grants +1 reject stamp per day (got %d)" % gs_arc.reject_stamps_max)

	# Force a roll with an impostor and verify 2-Archive highlights its clue_field
	var found_clue: bool = false
	for _r: int in range(15):
		for o: Dictionary in gs_arc.shop_offers:
			if String(o.get("clue_field", "")) != "":
				found_clue = true
				break
		if found_clue:
			break
		gs_arc.budget = 20
		gs_arc.reroll_shop()
	_assert_true(found_clue, "2-Archive automatically marked a suspicious clue field in shop")
	print("[PASS] PANTRY Permanent Coffee + ARCHIVE Handoff / Auto-Clue / +1 Reject Stamp")


func _test_tame_impostor_and_day8_boss(data: DataLoader) -> void:
	# 4-Comply Tame Impostor
	var tame_slots: Array[Dictionary] = [
		_make_board_unit(data.get_unit("cmp_intern"), false),
		_make_board_unit(data.get_unit("cmp_counsel"), false),
		_make_board_unit(data.get_unit("cmp_notary"), false),
		_make_board_unit(data.get_unit("cmp_director"), false),
		_make_board_unit(data.get_unit("sec_chief"), true)
	]
	var res_tame: Dictionary = BattleSimulator.simulate(tame_slots, data.get_encounter_for_day(1), 9, data, 42)
	var saw_tamed: bool = false
	for ev: Variant in res_tame.get("events", []):
		if ev is Dictionary and String((ev as Dictionary).get("type", "")) == "IMPOSTOR_TAMED":
			saw_tamed = true
	_assert_true(saw_tamed, "4-Comply tamed adjacent impostor into 2x positive score")

	# Day 8 Boss Rule Shields + High-Burst SEC+ARCHIVE Clear
	var boss_slots: Array[Dictionary] = [
		_make_board_unit(data.get_unit("arc_curator"), false),
		_make_board_unit(data.get_unit("sec_chief"), false),
		_make_board_unit(data.get_unit("sec_tactician"), false),
		_make_board_unit(data.get_unit("sec_captain"), false),
		_make_board_unit(data.get_unit("sec_patrol"), false)
	]
	# Give realistic Day 8 coffee growth to carry
	boss_slots[2]["power"] = int(boss_slots[2]["power"]) + 6
	var enc8: Dictionary = data.get_encounter_for_day(8)
	var res_boss: Dictionary = BattleSimulator.simulate(boss_slots, enc8, 15, data, 888)
	var shield_blocks: int = 0
	for ev_b: Variant in res_boss.get("events", []):
		if ev_b is Dictionary and String((ev_b as Dictionary).get("type", "")) == "BOSS_SHIELD_BLOCK":
			shield_blocks += 1
	_assert_true(shield_blocks == 2, "Day 8 Boss absorbed exactly 2 hits with rule shields (got %d)" % shield_blocks)
	_assert_true(bool(res_boss.get("victory", false)),
		"High-burst ARCHIVE+4SEC lineup cleared Day 8 Boss (score=%d/%d)" % [
			int(res_boss.get("final_score", 0)), int(res_boss.get("target_score", 60))
		])
	print("[PASS] 4-Comply Tame + Day 8 Boss 2-Layer Rule Shield Cleared (score=%d/%d)" % [
		int(res_boss.get("final_score", 0)), int(res_boss.get("target_score", 60))
	])


func _test_economy_cap_and_save_schema(data: DataLoader) -> void:
	var gs: GameState = GameState.new()
	gs.start_new_run(data, 54321, 8)
	_assert_true(gs.max_days == 8, "Full MVP defaults to 8-day run")
	_assert_true(gs.reject_stamps_left == 2, "Initial reject_stamps_left == 2")

	var r1: Dictionary = gs.reject_candidate(0)
	var r2: Dictionary = gs.reject_candidate(1)
	var r3: Dictionary = gs.reject_candidate(2)
	_assert_true(bool(r1.get("ok", false)) and bool(r2.get("ok", false)), "First 2 rejects consume stamps")
	_assert_true(not bool(r3.get("ok", true)) and String(r3.get("msg_key", "")) == "MSG_NO_STAMPS",
		"3rd reject blocked by stamp cap")

	var gs2: GameState = GameState.new()
	gs2.start_new_run(data, 12345, 8)
	gs2.budget = 21
	var save_dict: Dictionary = gs2.to_save_dict()
	_assert_true(int(save_dict.get("schema_version", 0)) == 1, "Save JSON contains schema_version == 1")
	var gs_loaded: GameState = GameState.new()
	var loaded_ok: bool = gs_loaded.from_save_dict(save_dict, data)
	_assert_true(loaded_ok and gs_loaded.budget == 21 and gs_loaded.max_days == 8, "Save/Load roundtrip preserves state")

	# Regression test: failing Day 8 Boss with Rep >= 2 must retry Day 8, NOT grant false Victory!
	var gs_boss: GameState = GameState.new()
	gs_boss.start_new_run(data, 999, 8)
	gs_boss.day = 8
	gs_boss.current_encounter = data.get_encounter_for_day(8)
	gs_boss.reputation = 2
	gs_boss.start_battle_simulation() # empty board loses Day 8 Boss
	gs_boss.finish_battle_playback()
	_assert_true(gs_boss.phase == GameState.Phase.DAY_SUMMARY and gs_boss.reputation == 1,
		"Losing Day 8 with Rep=2 drops Rep to 1 and enters DAY_SUMMARY")
	gs_boss.advance_to_next_day()
	_assert_true(gs_boss.phase == GameState.Phase.SHOP_AND_ARRANGE and gs_boss.day == 8,
		"Advancing after Day 8 Boss loss retries Day 8 instead of granting false Victory")
	print("[PASS] Economy Cap, Save Schema v1 & Day-8 Boss Retry Regression checks")


func _test_asset_vault_integration() -> void:
	for dept: String in ["AUDIT", "COMPLY", "SEC", "PANTRY", "ARCHIVE"]:
		_assert_true(AssetRegistry.get_dept_icon(dept) != null, "AssetRegistry loaded dept icon: " + dept)
	for hk: String in ["day", "budget", "rep", "stamp", "impostor", "crisis", "boss_shield", "reroll"]:
		_assert_true(AssetRegistry.get_hud_icon(hk) != null, "AssetRegistry loaded HUD icon: " + hk)
	for bk: String in ["green", "red", "blue", "yellow", "grey"]:
		_assert_true(AssetRegistry.get_button_texture(bk) != null, "AssetRegistry loaded UI button texture: " + bk)
	for sk: String in ["hire", "stamp_hit", "stamp_miss", "swap", "tick", "betrayal", "victory"]:
		_assert_true(AssetRegistry.get_sfx_stream(sk) != null, "AssetRegistry loaded OGG SFX: " + sk)
	print("[PASS] AssetVault CC0 Kenney UI/Icons/OGG Audio Integration (25 assets loaded)")


func _test_main_scene_loads() -> void:
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	_assert_true(packed != null, "MainDesk.tscn loaded")
	if packed != null:
		var inst: Node = packed.instantiate()
		_assert_true(inst is MainDesk, "MainDesk.tscn instantiates MainDesk cleanly")
		inst.free()
	print("[PASS] MainDesk.tscn scene load & script typing check")


func _test_modular_2d_views() -> void:
	# 1. Verify MainDesk.gd stays a slim orchestrator (strictly < 220 lines) per ROADMAP M3-01
	var src_file: FileAccess = FileAccess.open("res://src/ui/MainDesk.gd", FileAccess.READ)
	_assert_true(src_file != null, "Opened res://src/ui/MainDesk.gd for line-budget check")
	var line_count: int = 0
	if src_file != null:
		var raw_text: String = src_file.get_as_text().strip_edges(false, true)
		line_count = raw_text.split("\n").size()
		src_file.close()
	_assert_true(line_count < 220, "MainDesk.gd converged strictly below 220 lines (got %d)" % line_count)

	# 2. Instantiate MainDesk into SceneTree root and verify all 5 modular views + broadcast signals
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	var desk: MainDesk = packed.instantiate() as MainDesk
	root.add_child(desk)
	desk.initialize_desk()
	# Re-seed deterministically so CI tests are 100% immune to wall-clock RNG flakes
	desk.state.start_new_run(desk.data, 1001, 8)
	desk._refresh_all()

	_assert_true(desk.top_bar_view is TopBarView, "TopBarView mounted cleanly")
	_assert_true(desk.shop_window_view is ShopWindowView, "ShopWindowView mounted cleanly")
	_assert_true(desk.crisis_panel_view is CrisisPanelView, "CrisisPanelView mounted cleanly")
	_assert_true(desk.roster_queue_view is RosterQueueView, "RosterQueueView mounted cleanly")
	_assert_true(desk.battle_overlay_view is BattleOverlayView, "BattleOverlayView mounted cleanly")
	_assert_true(desk.has_signal("state_synced"), "MainDesk exposes state_synced broadcast signal")
	_assert_true(desk.has_signal("battle_event_played"), "MainDesk exposes battle_event_played broadcast signal")
	_assert_true(desk.has_signal("player_feedback_event"), "MainDesk exposes player_feedback_event broadcast signal")

	# 3. Verify interactive signal flow (tutorial close, language switch, bounds safety, hire, swap, step & skip)
	var synced_hits: Array[int] = [0]
	var played_events: Array[Dictionary] = []
	var feedback_kinds: Array[String] = []
	desk.state_synced.connect(func(_s: GameState, _sel: int, _hl: int) -> void: synced_hits[0] += 1)
	desk.battle_event_played.connect(func(ev: Dictionary) -> void: played_events.append(ev))
	desk.player_feedback_event.connect(func(kind: String, _p: Dictionary) -> void: feedback_kinds.append(kind))

	desk.battle_overlay_view.set_tutorial_visible(false)
	_assert_true(not desk.battle_overlay_view.tutorial_backdrop.visible, "Tutorial overlay closes via BattleOverlayView")

	desk.top_bar_view.language_selected.emit("en")
	_assert_true(TranslationServer.get_locale() == "en", "TopBarView switches locale to en")
	desk.top_bar_view.language_selected.emit("ja")
	_assert_true(TranslationServer.get_locale() == "ja", "TopBarView switches locale to ja")
	desk.top_bar_view.language_selected.emit("zh_CN")

	# Bounds safety & sfx == null resilience regression (Ring-2 Checker harness)
	var saved_sfx: SfxSynth = desk.sfx
	desk.sfx = null
	desk.top_bar_view.mute_toggled.emit()
	desk.roster_queue_view.slot_clicked.emit(-1)
	desk.roster_queue_view.slot_clicked.emit(99)
	desk.sfx = saved_sfx
	_assert_true(desk.selected_slot_index == -1, "Out-of-bounds slot clicks and null sfx handled safely")

	# Pick a guaranteed non-Pantry offer so Day 1 battle always emits >= 1 action event
	var hire_idx: int = 0
	for i: int in range(desk.state.shop_offers.size()):
		if String(desk.state.shop_offers[i].get("dept", "")) != "PANTRY":
			hire_idx = i
			break
	desk.shop_window_view.hire_requested.emit(hire_idx)
	_assert_true(not desk.state.slots[0].is_empty(), "ShopWindowView hire_requested hires into slot 0")
	desk.roster_queue_view.slot_swapped.emit(0, 1)
	_assert_true(desk.state.slots[0].is_empty() and not desk.state.slots[1].is_empty(), "RosterQueueView slot_swapped moves unit 0 -> 1")

	desk.crisis_panel_view.start_battle_requested.emit()
	_assert_true(desk.state.phase == GameState.Phase.BATTLE_SIMULATION, "CrisisPanelView starts battle simulation")
	desk.battle_overlay_view._process(BattleOverlayView.STEP_DURATION_NORMAL + 0.05)
	_assert_true(played_events.size() >= 1, "battle_event_played broadcast fired during playback step (count=%d)" % played_events.size())
	if desk.state.phase == GameState.Phase.BATTLE_SIMULATION:
		desk.battle_overlay_view.skip_playback()
	_assert_true(desk.state.phase == GameState.Phase.DAY_SUMMARY, "BattleOverlayView playback finishes to DAY_SUMMARY")
	_assert_true(synced_hits[0] >= 4, "state_synced broadcast fired across view interactions (count=%d)" % synced_hits[0])
	_assert_true(feedback_kinds.has("hire") and feedback_kinds.has("swap") and feedback_kinds.has("battle_finished"),
		"player_feedback_event emitted hire, swap, battle_finished (got %s)" % str(feedback_kinds))

	root.remove_child(desk)
	desk.free()
	print("[PASS] Modular 2D Views (M3-01: 5 views, MainDesk=%d lines, broadcast signals & full interaction flow)" % line_count)


func _test_3d_desk_stage(data: DataLoader) -> void:
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	var desk: MainDesk = packed.instantiate() as MainDesk
	root.add_child(desk)
	desk.initialize_desk()
	desk.state.start_new_run(desk.data, 2026, 8)
	desk._refresh_all()

	_assert_true(desk.desk_stage_3d is DeskStage3D, "MainDesk.tscn mounts DeskStage3D cleanly")
	var stage: DeskStage3D = desk.desk_stage_3d
	stage.set_3d_enabled(true, false)

	# 1. Verify WebGL2 post-FX killers disabled, camera pitch/FOV in ART_BIBLE spec, zero 3D colliders
	var env: Environment = stage.world_env.environment
	_assert_true(env != null and not env.ssao_enabled and not env.ssil_enabled and not env.glow_enabled and not env.sdfgi_enabled and not env.volumetric_fog_enabled,
		"DeskStage3D WorldEnvironment disables all WebGL2 post-FX killers")
	var pitch_deg: float = absf(stage.camera.rotation_degrees.x)
	_assert_true(is_equal_approx(stage.camera.fov, 32.0) and pitch_deg >= 35.0 and pitch_deg <= 42.0,
		"DeskStage3D camera matches ART_BIBLE spec (fov=%.1f, pitch=%.2f deg)" % [stage.camera.fov, pitch_deg])
	var collider_count: int = _count_collision_objects_3d(stage)
	_assert_true(collider_count == 0, "DeskStage3D has zero 3D CollisionObject3D nodes competing with 2D input (got %d)" % collider_count)

	# 2. Verify WORST-CASE 5-unit board (ALL gold + coffee + revealed + shields + Day 8 Boss) stays under GPU budget
	var budget_before: int = desk.state.budget
	var rep_before: int = desk.state.reputation
	for s_i: int in range(GameState.SLOT_COUNT):
		var u_snap: Dictionary = _make_board_unit(data.unit_list[s_i * 5], true)
		u_snap["is_gold_bait"] = true
		u_snap["coffee_bonus"] = 3
		u_snap["revealed_impostor"] = true
		desk.state.slots[s_i] = u_snap
		stage.get_slot_tray(s_i).set_shield_visible(true)
	desk.state.current_encounter = data.get_encounter_for_day(8)
	desk._refresh_all()
	_assert_true(desk.state.budget == budget_before and desk.state.reputation == rep_before,
		"DeskStage3D never mutates GameState budget or reputation")

	var occupied_pawns: int = 0
	for s_i: int in range(GameState.SLOT_COUNT):
		if stage.get_slot_tray(s_i).get_pawn().is_occupied():
			occupied_pawns += 1
	_assert_true(occupied_pawns == 5, "All 5 SlotTray3D pawns mirror GameState.slots (got %d)" % occupied_pawns)
	_assert_true(stage.boss_shields.size() == 2 and stage.boss_shields[0].visible and stage.boss_shields[1].visible,
		"Day 8 Boss displays 2 golden 3D rule shields")

	# 3. Verify REAL worst-case triangle & draw-call budgets (> 0 and strictly within ART_BIBLE caps)
	var tris: int = stage.get_total_estimated_triangles()
	var draws: int = stage.get_estimated_draw_calls()
	_assert_true(tris > 0 and tris < DeskStage3D.TRIANGLE_BUDGET_MAX,
		"Worst-case 3D stage triangles in (0, 15000) (got %d)" % tris)
	_assert_true(draws > 0 and draws < DeskStage3D.DRAW_CALL_BUDGET_MAX,
		"Worst-case 3D stage draw calls in (0, 40) (got %d)" % draws)

	# 4. Verify 3D Desk ON/OFF fallback toggle + live BtnToggle3D trilingual text updates
	var t_btn: Button = stage.get_toggle_button()
	_assert_true(t_btn != null, "BtnToggle3D mounted into TopBarView status row")
	stage.set_3d_enabled(false, false)
	_assert_true(not stage.visible and desk.bg_rect.visible, "3D Desk OFF hides 3D stage and restores 2D bg_rect")
	_assert_true(t_btn != null and t_btn.text == TranslationServer.translate("STAGE3D_TOGGLE_OFF"),
		"BtnToggle3D reflects STAGE3D_TOGGLE_OFF text")
	stage.set_3d_enabled(true, false)
	_assert_true(stage.visible and not desk.bg_rect.visible, "3D Desk ON shows 3D stage and hides solid 2D bg_rect")
	for loc: String in ["zh_CN", "en", "ja"]:
		desk.top_bar_view.language_selected.emit(loc)
		var expected_on: String = TranslationServer.translate("STAGE3D_TOGGLE_ON")
		_assert_true(expected_on != "STAGE3D_TOGGLE_ON" and t_btn != null and t_btn.text == expected_on,
			"BtnToggle3D updates live via language_selected in %s (got '%s')" % [loc, t_btn.text if t_btn != null else ""])
	desk.top_bar_view.language_selected.emit("zh_CN")

	root.remove_child(desk)
	desk.free()
	print("[PASS] 2.5D Read-Only 3D Desk Stage (M3-01B: worst-case %d tris / <15k, %d draws / <40, pitch=%.1f deg)" % [tris, draws, pitch_deg])


func _count_collision_objects_3d(node: Node) -> int:
	var cnt: int = 1 if (node is CollisionObject3D) else 0
	for ch: Node in node.get_children():
		cnt += _count_collision_objects_3d(ch)
	return cnt


func _make_board_unit(u_def: Dictionary, is_imp: bool) -> Dictionary:
	return {
		"unit_id": String(u_def.get("id", "")),
		"name_key": String(u_def.get("name_key", "")),
		"dept": String(u_def.get("dept", "AUDIT")),
		"cost": int(u_def.get("cost", 3)),
		"power": int(u_def.get("base_power", 3)),
		"coffee_bonus": 0,
		"skill_type": String(u_def.get("skill_type", "")),
		"skill_value": int(u_def.get("skill_value", 0)),
		"skill_desc_key": String(u_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(u_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(u_def.get("betrayal_value", 3)),
		"color_hex": String(u_def.get("color_hex", "#4A5568")),
		"is_impostor": is_imp,
		"revealed_impostor": false
	}
