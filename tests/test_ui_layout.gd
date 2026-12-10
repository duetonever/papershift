extends SceneTree

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1920, 1080),
	Vector2i(1280, 800)
]
const LOCALES: Array[String] = ["zh_CN", "en", "ja"]
const BOUND_EPS: float = 1.5

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	print("=== Paper Shift: M3-03 Typography & Dual-Resolution Trilingual Layout QA ===")
	print("[INFO] Font source: %s" % ThemeFactory.get_font_source_label())

	_test_theme_factory_unit()
	await _test_responsive_idempotency()

	for res: Vector2i in RESOLUTIONS:
		for loc: String in LOCALES:
			await _run_matrix_pass(res, loc)

	print("=== Layout QA Summary: %d passed, %d failed (6 matrix passes: 2 res x 3 locales) ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _settle_layout() -> void:
	await process_frame
	await process_frame


func _test_theme_factory_unit() -> void:
	var s_fhd: float = ThemeFactory.compute_scale_factor(Vector2i(1920, 1080))
	var s_deck: float = ThemeFactory.compute_scale_factor(Vector2i(1280, 800))
	_assert_true(is_equal_approx(s_fhd, 1.0), "Scale factor for 1920x1080 == 1.0 (got %.3f)" % s_fhd)
	_assert_true(is_equal_approx(s_deck, 0.84), "Scale factor for 1280x800 == 0.84 (got %.3f)" % s_deck)

	var src_lbl: String = ThemeFactory.get_font_source_label()
	_assert_true(
		src_lbl == "noto_bundled" or src_lbl == "system_cjk_fallback",
		"get_font_source_label returns valid source (got '%s')" % src_lbl
	)

	var t_fhd: Theme = ThemeFactory.build_theme(Vector2i(1920, 1080))
	var t_deck: Theme = ThemeFactory.build_theme(Vector2i(1280, 800))
	_assert_true(t_fhd != null and t_fhd.default_font != null, "1920x1080 Theme has non-null default_font")
	_assert_true(t_deck != null and t_deck.default_font != null, "1280x800 Theme has non-null default_font")
	_assert_true(
		t_deck.default_font_size < t_fhd.default_font_size,
		"1280x800 default_font_size (%d) < 1920x1080 (%d)" % [t_deck.default_font_size, t_fhd.default_font_size]
	)
	_assert_true(
		t_fhd.get_font("normal_font", "RichTextLabel") != null and t_fhd.get_font("bold_font", "RichTextLabel") != null,
		"Theme configures RichTextLabel normal_font and bold_font"
	)

	if src_lbl == "system_cjk_fallback":
		_assert_true(t_fhd.default_font is SystemFont, "Fallback mode uses SystemFont")
		if t_fhd.default_font is SystemFont:
			var sf: SystemFont = t_fhd.default_font as SystemFont
			_assert_true(sf.allow_system_fallback, "SystemFont enables allow_system_fallback")
			_assert_true(sf.font_names.has("Noto Sans CJK SC") and sf.font_names.has("Noto Sans CJK JP"),
				"SystemFont fallback chain includes Noto Sans CJK SC & JP")

	# Verify trilingual string measurement produces valid positive non-NaN metrics
	for sample_pair: Array in [
		["zh_CN", "纸上值班：伪员审查 ①②③④"],
		["en", "Paper Shift: Impostor Desk"],
		["ja", "紙上シフト：偽職員審査"]
	]:
		var sz: Vector2 = t_fhd.default_font.get_string_size(String(sample_pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		_assert_true(
			sz.x > 0.0 and sz.y > 0.0 and not is_nan(sz.x) and not is_nan(sz.y),
			"Font shapes %s sample text with positive metrics (size=%s)" % [String(sample_pair[0]), str(sz)]
		)

	print("[PASS] ThemeFactory Unit Checks (scale 1.0 / 0.84, font=%s, fhd=%dpx, deck=%dpx)" % [
		src_lbl, t_fhd.default_font_size, t_deck.default_font_size
	])


func _test_responsive_idempotency() -> void:
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	if packed == null:
		_assert_true(false, "Idempotency check failed to load MainDesk.tscn")
		return
	var host: Control = Control.new()
	host.size = Vector2(1920, 1080)
	root.add_child(host)
	var desk: MainDesk = packed.instantiate() as MainDesk
	host.add_child(desk)
	desk.initialize_desk()
	if desk.desk_stage_3d != null:
		desk.desk_stage_3d.set_3d_enabled(true, false)
	await _settle_layout()

	var stamp: StampBadge = _find_first_stamp_badge(desk.shop_window_view)
	_assert_true(stamp != null, "Idempotency check located StampBadge in ShopWindowView")
	var orig_day_fs: int = desk.top_bar_view.lbl_day.get_theme_font_size("font_size")
	var orig_stamp_min: Vector2 = stamp.custom_minimum_size if stamp != null else Vector2.ZERO
	var orig_stamp_pivot: Vector2 = stamp.pivot_offset if stamp != null else Vector2.ZERO
	var ov_panel: PanelContainer = desk.battle_overlay_view.overlay_panel
	var tut_panel: PanelContainer = desk.battle_overlay_view.tutorial_panel
	var orig_ov_off: Vector4 = Vector4(ov_panel.offset_left, ov_panel.offset_top, ov_panel.offset_right, ov_panel.offset_bottom)
	var orig_tut_off: Vector4 = Vector4(tut_panel.offset_left, tut_panel.offset_top, tut_panel.offset_right, tut_panel.offset_bottom)

	ThemeFactory.apply_to_root(desk, Vector2i(1280, 800))
	var deck_day_fs: int = desk.top_bar_view.lbl_day.get_theme_font_size("font_size")
	var deck_stamp_min: Vector2 = stamp.custom_minimum_size if stamp != null else Vector2.ZERO
	var deck_stamp_pivot: Vector2 = stamp.pivot_offset if stamp != null else Vector2.ZERO
	var deck_ov_off: Vector4 = Vector4(ov_panel.offset_left, ov_panel.offset_top, ov_panel.offset_right, ov_panel.offset_bottom)
	var deck_tut_off: Vector4 = Vector4(tut_panel.offset_left, tut_panel.offset_top, tut_panel.offset_right, tut_panel.offset_bottom)

	ThemeFactory.apply_to_root(desk, Vector2i(1280, 800))
	var deck_day_fs_2: int = desk.top_bar_view.lbl_day.get_theme_font_size("font_size")
	var deck_ov_off_2: Vector4 = Vector4(ov_panel.offset_left, ov_panel.offset_top, ov_panel.offset_right, ov_panel.offset_bottom)

	ThemeFactory.apply_to_root(desk, Vector2i(1920, 1080))
	var restored_day_fs: int = desk.top_bar_view.lbl_day.get_theme_font_size("font_size")
	var restored_stamp_min: Vector2 = stamp.custom_minimum_size if stamp != null else Vector2.ZERO
	var restored_stamp_pivot: Vector2 = stamp.pivot_offset if stamp != null else Vector2.ZERO
	var restored_ov_off: Vector4 = Vector4(ov_panel.offset_left, ov_panel.offset_top, ov_panel.offset_right, ov_panel.offset_bottom)
	var restored_tut_off: Vector4 = Vector4(tut_panel.offset_left, tut_panel.offset_top, tut_panel.offset_right, tut_panel.offset_bottom)

	# Zero-viewport guard: must NOT shrink controls below 1080p baseline
	ThemeFactory.apply_to_root(desk, Vector2i.ZERO)
	var zero_day_fs: int = desk.top_bar_view.lbl_day.get_theme_font_size("font_size")
	var zero_stamp_min: Vector2 = stamp.custom_minimum_size if stamp != null else Vector2.ZERO
	var zero_stamp_pivot: Vector2 = stamp.pivot_offset if stamp != null else Vector2.ZERO
	var zero_ov_off: Vector4 = Vector4(ov_panel.offset_left, ov_panel.offset_top, ov_panel.offset_right, ov_panel.offset_bottom)

	_assert_true(deck_day_fs < orig_day_fs, "Compact pass scales lbl_day font down (%d -> %d)" % [orig_day_fs, deck_day_fs])
	_assert_true(deck_day_fs == deck_day_fs_2, "Repeated 1280x800 apply_to_root does not compound (%d == %d)" % [deck_day_fs, deck_day_fs_2])
	_assert_true(restored_day_fs == orig_day_fs, "Returning to 1920x1080 restores exact baseline font_size (%d == %d)" % [restored_day_fs, orig_day_fs])
	_assert_true(
		deck_stamp_min.x < orig_stamp_min.x and deck_stamp_pivot.is_equal_approx(deck_stamp_min * 0.5),
		"Compact pass scales StampBadge min_size and centers pivot_offset (min=%s, pivot=%s)" % [str(deck_stamp_min), str(deck_stamp_pivot)]
	)
	_assert_true(
		restored_stamp_min.is_equal_approx(orig_stamp_min) and restored_stamp_pivot.is_equal_approx(orig_stamp_pivot),
		"Returning to 1920x1080 restores StampBadge min_size (%s) and pivot_offset (%s == %s)" % [
			str(restored_stamp_min), str(restored_stamp_pivot), str(orig_stamp_pivot)
		]
	)
	_assert_true(
		absf(deck_ov_off.x) < absf(orig_ov_off.x) and deck_ov_off.is_equal_approx(deck_ov_off_2),
		"BattleOverlayView overlay_panel offsets scale cleanly and idempotently on Deck"
	)
	_assert_true(
		restored_ov_off.is_equal_approx(orig_ov_off) and restored_tut_off.is_equal_approx(orig_tut_off)
			and absf(deck_tut_off.x) < absf(orig_tut_off.x),
		"Returning to 1920x1080 restores BattleOverlayView modal offsets exactly"
	)
	_assert_true(
		zero_day_fs == orig_day_fs
			and zero_stamp_min.is_equal_approx(orig_stamp_min)
			and zero_stamp_pivot.is_equal_approx(orig_stamp_pivot)
			and zero_ov_off.is_equal_approx(orig_ov_off),
		"apply_to_root(desk, Vector2i.ZERO) falls back to 1.0 without shrinking layout"
	)

	root.remove_child(host)
	host.free()
	await process_frame
	print("[PASS] Responsive Idempotency (1080p=%dpx -> Deck=%dpx x2 -> 1080p=%dpx, StampBadge pivot=%s, ZERO guard)" % [
		orig_day_fs, deck_day_fs, restored_day_fs, str(restored_stamp_pivot)
	])


func _find_first_stamp_badge(node: Node) -> StampBadge:
	if node is StampBadge:
		return node as StampBadge
	for ch: Node in node.get_children():
		var found: StampBadge = _find_first_stamp_badge(ch)
		if found != null:
			return found
	return null


func _run_matrix_pass(res: Vector2i, loc: String) -> void:
	var tag: String = "%dx%d/%s" % [res.x, res.y, loc]
	var packed: PackedScene = load("res://src/ui/MainDesk.tscn") as PackedScene
	_assert_true(packed != null, "[%s] Loaded MainDesk.tscn" % tag)
	if packed == null:
		return

	var viewport_host: Control = Control.new()
	viewport_host.name = "LayoutViewportHost"
	viewport_host.position = Vector2.ZERO
	viewport_host.size = Vector2(res)
	root.add_child(viewport_host)

	var desk: MainDesk = packed.instantiate() as MainDesk
	viewport_host.add_child(desk)
	desk.initialize_desk()
	if desk.desk_stage_3d != null:
		desk.desk_stage_3d.set_3d_enabled(true, false)

	# Switch locale and populate worst-case Day 8 Boss shop + full 5-unit roster
	TranslationServer.set_locale(loc)
	_populate_stress_shop_state(desk)
	desk.battle_overlay_view.set_tutorial_visible(false)
	desk._refresh_all()

	var applied_theme: Theme = ThemeFactory.apply_to_root(desk, res)
	viewport_host.size = Vector2(res)
	await _settle_layout()

	# 1. Theme & Font verification
	_assert_true(
		desk.theme != null and desk.theme == applied_theme and desk.theme.default_font != null,
		"[%s] Theme applied to MainDesk with non-null default_font" % tag
	)

	# 2. Shop phase verification: zero NaN/negative sizes, zero descendant overflow, all key panels within viewport
	var shop_invalid: Array[String] = []
	_collect_invalid_controls(desk, shop_invalid)
	_assert_true(
		shop_invalid.is_empty(),
		"[%s] Shop phase zero NaN/negative control sizes (issues=%s)" % [tag, str(shop_invalid)]
	)

	var vp_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(res))
	var key_panels: Array[Dictionary] = [
		{"name": "TopBarView", "ctrl": desk.top_bar_view},
		{"name": "ShopWindowView", "ctrl": desk.shop_window_view},
		{"name": "CrisisPanelView", "ctrl": desk.crisis_panel_view},
		{"name": "RosterQueueView", "ctrl": desk.roster_queue_view},
		{"name": "BattleOverlayView", "ctrl": desk.battle_overlay_view}
	]
	for entry: Dictionary in key_panels:
		var pname: String = String(entry["name"])
		var ctrl: Control = entry["ctrl"] as Control
		_assert_panel_within_bounds(ctrl, vp_rect, "%s Shop/%s" % [tag, pname])
		var overflows: Array[String] = []
		_collect_overflowing_controls(ctrl, ctrl.get_global_rect(), overflows)
		_assert_true(
			overflows.is_empty(),
			"[%s] Shop/%s zero child overflow (issues=%s)" % [tag, pname, str(overflows)]
		)

	# Verify dossier cards and roster slots stay inside viewport and parent panels
	_assert_true(
		desk.shop_window_view.card_controls.size() == 3,
		"[%s] ShopWindowView rendered 3 dossier cards (got %d)" % [tag, desk.shop_window_view.card_controls.size()]
	)
	for c_idx: int in range(desk.shop_window_view.card_controls.size()):
		var card: PanelContainer = desk.shop_window_view.card_controls[c_idx]
		_assert_panel_within_bounds(card, vp_rect, "%s Shop/DossierCard[%d]" % [tag, c_idx])

	_assert_true(
		desk.roster_queue_view.slot_panels.size() == GameState.SLOT_COUNT,
		"[%s] RosterQueueView rendered 5 slot panels (got %d)" % [tag, desk.roster_queue_view.slot_panels.size()]
	)
	for s_idx: int in range(desk.roster_queue_view.slot_panels.size()):
		var slot_p: RosterSlotCard = desk.roster_queue_view.slot_panels[s_idx]
		_assert_panel_within_bounds(slot_p, vp_rect, "%s Shop/RosterSlot[%d]" % [tag, s_idx])

	# Verify top-level layout non-overlap (TopBar above Mid panels, Shop left of Crisis, Mid above Roster)
	var r_top: Rect2 = desk.top_bar_view.get_global_rect()
	var r_shop: Rect2 = desk.shop_window_view.get_global_rect()
	var r_crisis: Rect2 = desk.crisis_panel_view.get_global_rect()
	var r_roster: Rect2 = desk.roster_queue_view.get_global_rect()
	_assert_true(
		r_top.end.y <= r_shop.position.y + BOUND_EPS and r_top.end.y <= r_crisis.position.y + BOUND_EPS,
		"[%s] TopBarView does not overlap mid panels (top.end.y=%.1f, shop.y=%.1f, crisis.y=%.1f)" % [
			tag, r_top.end.y, r_shop.position.y, r_crisis.position.y
		]
	)
	_assert_true(
		r_shop.end.x <= r_crisis.position.x + BOUND_EPS,
		"[%s] ShopWindowView does not overlap CrisisPanelView (shop.end.x=%.1f, crisis.x=%.1f)" % [
			tag, r_shop.end.x, r_crisis.position.x
		]
	)
	_assert_true(
		r_shop.end.y <= r_roster.position.y + BOUND_EPS and r_crisis.end.y <= r_roster.position.y + BOUND_EPS,
		"[%s] Mid panels do not overlap RosterQueueView (shop.end.y=%.1f, crisis.end.y=%.1f, roster.y=%.1f)" % [
			tag, r_shop.end.y, r_crisis.end.y, r_roster.position.y
		]
	)

	# 3. Tutorial Overlay verification
	desk.battle_overlay_view.set_tutorial_visible(true)
	ThemeFactory.apply_to_root(desk, res)
	viewport_host.size = Vector2(res)
	await _settle_layout()

	var tut_invalid: Array[String] = []
	_collect_invalid_controls(desk.battle_overlay_view, tut_invalid)
	_assert_true(
		tut_invalid.is_empty(),
		"[%s] Tutorial overlay zero NaN/negative control sizes (issues=%s)" % [tag, str(tut_invalid)]
	)
	_assert_true(desk.battle_overlay_view.tutorial_backdrop.visible, "[%s] Tutorial backdrop visible" % tag)
	_assert_panel_within_bounds(desk.battle_overlay_view.tutorial_panel, vp_rect, "%s Tutorial/Panel" % tag)
	var tut_overflows: Array[String] = []
	_collect_overflowing_controls(
		desk.battle_overlay_view.tutorial_panel,
		desk.battle_overlay_view.tutorial_panel.get_global_rect(),
		tut_overflows
	)
	_assert_true(
		tut_overflows.is_empty(),
		"[%s] Tutorial/Panel zero child overflow (issues=%s)" % [tag, str(tut_overflows)]
	)
	desk.battle_overlay_view.set_tutorial_visible(false)

	# 4. Battle Simulation & Summary Overlay verification
	desk.crisis_panel_view.start_battle_requested.emit()
	_assert_true(
		desk.state.phase == GameState.Phase.BATTLE_SIMULATION,
		"[%s] Entered BATTLE_SIMULATION phase" % tag
	)
	ThemeFactory.apply_to_root(desk, res)
	viewport_host.size = Vector2(res)
	await _settle_layout()

	_assert_true(desk.battle_overlay_view.overlay_panel.visible, "[%s] Battle overlay visible during simulation" % tag)
	_assert_panel_within_bounds(desk.battle_overlay_view.overlay_panel, vp_rect, "%s Battle/OverlayPanel" % tag)
	var battle_overflows: Array[String] = []
	_collect_overflowing_controls(
		desk.battle_overlay_view.overlay_panel,
		desk.battle_overlay_view.overlay_panel.get_global_rect(),
		battle_overflows
	)
	_assert_true(
		battle_overflows.is_empty(),
		"[%s] Battle/OverlayPanel zero child overflow (issues=%s)" % [tag, str(battle_overflows)]
	)

	# Advance to Day Summary / Victory / Game Over overlay
	desk.battle_overlay_view.skip_playback()
	ThemeFactory.apply_to_root(desk, res)
	viewport_host.size = Vector2(res)
	await _settle_layout()

	var sum_invalid: Array[String] = []
	_collect_invalid_controls(desk, sum_invalid)
	_assert_true(
		sum_invalid.is_empty(),
		"[%s] Summary overlay zero NaN/negative control sizes (issues=%s)" % [tag, str(sum_invalid)]
	)
	_assert_true(
		desk.state.phase == GameState.Phase.DAY_SUMMARY
			or desk.state.phase == GameState.Phase.VICTORY
			or desk.state.phase == GameState.Phase.GAME_OVER,
		"[%s] Reached summary/end overlay phase (phase=%d)" % [tag, int(desk.state.phase)]
	)
	_assert_true(desk.battle_overlay_view.overlay_panel.visible, "[%s] Summary overlay_panel visible" % tag)
	_assert_panel_within_bounds(desk.battle_overlay_view.overlay_panel, vp_rect, "%s Summary/OverlayPanel" % tag)
	var sum_overflows: Array[String] = []
	_collect_overflowing_controls(
		desk.battle_overlay_view.overlay_panel,
		desk.battle_overlay_view.overlay_panel.get_global_rect(),
		sum_overflows
	)
	_assert_true(
		sum_overflows.is_empty(),
		"[%s] Summary/OverlayPanel zero child overflow (issues=%s)" % [tag, str(sum_overflows)]
	)

	print("[PASS] Matrix %s | TopBar=%.0fx%.0f Shop=%.0fx%.0f Crisis=%.0fx%.0f Roster=%.0fx%.0f Overlay=%.0fx%.0f" % [
		tag,
		r_top.size.x, r_top.size.y,
		r_shop.size.x, r_shop.size.y,
		r_crisis.size.x, r_crisis.size.y,
		r_roster.size.x, r_roster.size.y,
		desk.battle_overlay_view.overlay_panel.size.x, desk.battle_overlay_view.overlay_panel.size.y
	])

	root.remove_child(viewport_host)
	viewport_host.free()
	await process_frame


func _populate_stress_shop_state(desk: MainDesk) -> void:
	var data: DataLoader = desk.data
	var st: GameState = desk.state
	st.start_new_run(data, 202603, 8)
	st.day = 8
	st.max_days = 8
	st.budget = 28
	st.reputation = 3
	st.reject_stamps_max = 3
	st.reject_stamps_left = 3
	st.current_encounter = data.get_encounter_for_day(8)

	# Pick 2 active daily rules for maximum TopBar directive density
	st.active_rules.clear()
	if data.daily_rules.size() >= 2:
		st.active_rules.append(data.daily_rules[0].duplicate(true))
		st.active_rules.append(data.daily_rules[data.daily_rules.size() - 1].duplicate(true))

	# Build 3 worst-case dossiers with clue banners, high-pay gold tags & upside-down stamps
	var u0: Dictionary = data.get_unit("aud_director")
	var u1: Dictionary = data.get_unit("arc_curator")
	var u2: Dictionary = data.get_unit("sec_chief")
	st.shop_offers = [
		_make_dossier_offer(u0, 0, true, "org", "ORG_FAKE_HUMAN", "blue", "circle", true),
		_make_dossier_offer(u1, 1, false, "badge", "ORG_FAKE_GHOST_HR", "purple", "square", true),
		_make_dossier_offer(u2, 2, true, "stamp", "ORG_OFFICIAL", "green", "circle", true)
	]

	# Full 5-unit roster spanning all 5 departments with coffee & revealed impostor badges
	var roster_ids: Array[String] = ["aud_controller", "cmp_director", "sec_tactician", "pan_barista", "arc_keeper"]
	st.slots.clear()
	for i: int in range(GameState.SLOT_COUNT):
		var u_def: Dictionary = data.get_unit(roster_ids[i])
		var slot_u: Dictionary = _make_board_unit(u_def, i == 2 or i == 4)
		slot_u["coffee_bonus"] = 4 if (i % 2 == 0) else 2
		slot_u["power"] = int(slot_u["power"]) + int(slot_u["coffee_bonus"])
		slot_u["revealed_impostor"] = (i == 2 or i == 4)
		st.slots.append(slot_u)

	desk.selected_slot_index = 1
	desk.highlighted_slot = -1
	desk.feedback_message = TranslationServer.translate("MSG_REJECT_HIT").format({
		"reasons": ShopWindowView.format_reject_reasons(["FAKE_ORG", "STAMP_UPSIDE_DOWN", "BAD_EXPIRY"])
	})
	desk.feedback_color = Color("#FACC15")


func _make_dossier_offer(
	u_def: Dictionary,
	shop_idx: int,
	is_gold: bool,
	clue_field: String,
	org_key: String,
	stamp_color: String,
	stamp_shape: String,
	upside_down: bool
) -> Dictionary:
	return {
		"shop_index": shop_idx,
		"processed": false,
		"unit_id": String(u_def.get("id", "")),
		"name_key": String(u_def.get("name_key", "")),
		"dept": String(u_def.get("dept", "AUDIT")),
		"cost": int(u_def.get("cost", 4)),
		"power": int(u_def.get("base_power", 5)),
		"coffee_bonus": 0,
		"skill_type": String(u_def.get("skill_type", "")),
		"skill_value": int(u_def.get("skill_value", 0)),
		"skill_desc_key": String(u_def.get("skill_desc_key", "")),
		"impostor_betrayal": String(u_def.get("impostor_betrayal", "DEFECT_SCORE")),
		"betrayal_value": int(u_def.get("betrayal_value", 3)),
		"color_hex": String(u_def.get("color_hex", "#475569")),
		"badge_code": "AUD-999",
		"expiry_date": "1999-02-30",
		"org_key": org_key,
		"stamp_color": stamp_color,
		"stamp_shape": stamp_shape,
		"stamp_upside_down": upside_down,
		"is_gold_bait": is_gold,
		"is_impostor": true,
		"revealed_impostor": false,
		"clue_field": clue_field
	}


func _make_board_unit(u_def: Dictionary, is_imp: bool) -> Dictionary:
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
		"is_impostor": is_imp,
		"revealed_impostor": false
	}


func _collect_invalid_controls(node: Node, issues: Array[String]) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.is_visible_in_tree():
			var sz: Vector2 = ctrl.size
			var pos: Vector2 = ctrl.global_position
			if is_nan(sz.x) or is_nan(sz.y) or is_inf(sz.x) or is_inf(sz.y):
				issues.append("%s:NaN_or_Inf_size(%s)" % [ctrl.name, str(sz)])
			elif sz.x < 0.0 or sz.y < 0.0:
				issues.append("%s:negative_size(%s)" % [ctrl.name, str(sz)])
			if is_nan(pos.x) or is_nan(pos.y) or is_inf(pos.x) or is_inf(pos.y):
				issues.append("%s:NaN_or_Inf_pos(%s)" % [ctrl.name, str(pos)])
	for ch: Node in node.get_children():
		_collect_invalid_controls(ch, issues)


func _collect_overflowing_controls(node: Node, bounds: Rect2, issues: Array[String]) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.is_visible_in_tree():
			return
		# Skip rotated StampBadge inner rect check on rotated label, check StampBadge itself
		var r: Rect2 = ctrl.get_global_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			var within: bool = (
				r.position.x >= bounds.position.x - BOUND_EPS
				and r.position.y >= bounds.position.y - BOUND_EPS
				and r.end.x <= bounds.end.x + BOUND_EPS
				and r.end.y <= bounds.end.y + BOUND_EPS
			)
			if not within:
				issues.append("%s(rect=%s > bounds=%s)" % [ctrl.name, str(r), str(bounds)])
		if ctrl is StampBadge:
			return
	for ch: Node in node.get_children():
		_collect_overflowing_controls(ch, bounds, issues)


func _assert_panel_within_bounds(ctrl: Control, bounds: Rect2, label: String) -> void:
	if ctrl == null:
		_assert_true(false, "%s is null" % label)
		return
	var r: Rect2 = ctrl.get_global_rect()
	var valid_size: bool = (r.size.x > 0.0 and r.size.y > 0.0 and not is_nan(r.size.x) and not is_nan(r.size.y))
	_assert_true(valid_size, "%s has valid positive size (rect=%s)" % [label, str(r)])
	var within: bool = (
		r.position.x >= bounds.position.x - BOUND_EPS
		and r.position.y >= bounds.position.y - BOUND_EPS
		and r.end.x <= bounds.end.x + BOUND_EPS
		and r.end.y <= bounds.end.y + BOUND_EPS
	)
	_assert_true(
		within,
		"%s stays within bounds %s (actual=%s)" % [label, str(bounds), str(r)]
	)
