class_name SynergyTooltip
extends PanelContainer

signal close_requested()

const DEPT_ORDER: Array[String] = ["AUDIT", "COMPLY", "SEC", "PANTRY", "ARCHIVE"]
const DEPT_STAMP_META: Dictionary = {
	"AUDIT": {"prefix": "AUD", "stamp_key": "STAMP_BLUE_CIRCLE", "color_hex": "#2563EB"},
	"COMPLY": {"prefix": "LEG", "stamp_key": "STAMP_RED_CIRCLE", "color_hex": "#C53030"},
	"SEC": {"prefix": "SEC", "stamp_key": "STAMP_GREEN_CIRCLE", "color_hex": "#16A34A"},
	"PANTRY": {"prefix": "PAN", "stamp_key": "STAMP_AMBER_CIRCLE", "color_hex": "#D97706"},
	"ARCHIVE": {"prefix": "ARC", "stamp_key": "STAMP_PURPLE_CIRCLE", "color_hex": "#7C3AED"},
}

var lbl_title: Label = null
var btn_close: Button = null
var lbl_rules_hdr: Label = null
var lbl_base_check: Label = null
var rules_list_box: VBoxContainer = null
var lbl_table_hdr: Label = null
var lbl_col_dept: Label = null
var lbl_col_prefix: Label = null
var lbl_col_stamp: Label = null
var _dept_row_labels: Dictionary = {}
var _stamp_row_labels: Dictionary = {}
var _codex_built: bool = false


func _ready() -> void:
	build_codex_popup()


func build_codex_popup() -> void:
	if _codex_built: return
	_codex_built = true
	UiStyleHelper.style_panel(self, Color("#0F172A"), Color("#D97706"), 3, 18)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	add_child(root_vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_row)

	lbl_title = UiStyleHelper.make_label(22, Color("#FDE68A"))
	lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(lbl_title)

	btn_close = UiStyleHelper.make_action_button(Color("#475569"), 16, 34)
	btn_close.custom_minimum_size = Vector2(88, 34)
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	header_row.add_child(btn_close)

	var rules_panel: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	root_vbox.add_child(rules_panel)
	var rules_vbox: VBoxContainer = VBoxContainer.new()
	rules_vbox.add_theme_constant_override("separation", 6)
	rules_panel.add_child(rules_vbox)

	lbl_rules_hdr = UiStyleHelper.make_label(18, Color("#FBBF24")); rules_vbox.add_child(lbl_rules_hdr)
	lbl_base_check = UiStyleHelper.make_label(15, Color("#CBD5E1"))
	lbl_base_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rules_vbox.add_child(lbl_base_check)
	rules_list_box = VBoxContainer.new(); rules_list_box.add_theme_constant_override("separation", 4)
	rules_vbox.add_child(rules_list_box)

	var table_panel: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	root_vbox.add_child(table_panel)
	var table_vbox: VBoxContainer = VBoxContainer.new()
	table_vbox.add_theme_constant_override("separation", 8)
	table_panel.add_child(table_vbox)

	lbl_table_hdr = UiStyleHelper.make_label(18, Color("#38BDF8")); table_vbox.add_child(lbl_table_hdr)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3; grid.add_theme_constant_override("h_separation", 24); grid.add_theme_constant_override("v_separation", 8)
	table_vbox.add_child(grid)

	lbl_col_dept = UiStyleHelper.make_label(15, Color("#94A3B8")); lbl_col_dept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_col_prefix = UiStyleHelper.make_label(15, Color("#94A3B8")); lbl_col_prefix.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_col_stamp = UiStyleHelper.make_label(15, Color("#94A3B8")); lbl_col_stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for col_lbl: Label in [lbl_col_dept, lbl_col_prefix, lbl_col_stamp]: grid.add_child(col_lbl)

	_dept_row_labels.clear(); _stamp_row_labels.clear()
	for dept_id: String in DEPT_ORDER:
		var meta: Dictionary = DEPT_STAMP_META[dept_id] as Dictionary
		var accent: Color = AssetRegistry.get_dept_color(dept_id)
		var dept_cell: HBoxContainer = HBoxContainer.new()
		dept_cell.add_theme_constant_override("separation", 8); dept_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icon_tex: Texture2D = AssetRegistry.get_dept_icon(dept_id)
		if icon_tex != null: dept_cell.add_child(UiStyleHelper.make_icon(icon_tex, 22, accent.lightened(0.25)))
		var d_lbl: Label = UiStyleHelper.make_label(17, accent.lightened(0.35))
		dept_cell.add_child(d_lbl); _dept_row_labels[dept_id] = d_lbl; grid.add_child(dept_cell)

		var p_pill: PanelContainer = UiStyleHelper.make_panel(Color("#0F172A"), accent, 1, 4)
		var p_lbl: Label = UiStyleHelper.make_label(16, Color("#F8FAFC"))
		p_lbl.text = String(meta["prefix"]); p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p_lbl.custom_minimum_size = Vector2(72, 0)
		p_pill.add_child(p_lbl); grid.add_child(p_pill)

		var s_pill: PanelContainer = UiStyleHelper.make_panel(accent.darkened(0.55), accent.lightened(0.2), 1, 4)
		s_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_lbl: Label = UiStyleHelper.make_label(16, Color("#FFFFFF")); s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_pill.add_child(s_lbl); _stamp_row_labels[dept_id] = s_lbl; grid.add_child(s_pill)


func refresh_codex(state: GameState) -> void:
	build_codex_popup()
	lbl_title.text = tr("TIP_CODEX_TITLE"); btn_close.text = tr("TIP_CODEX_CLOSE")
	lbl_rules_hdr.text = tr("TIP_CODEX_RULES_HDR").format({"day": state.day if state != null else 1})
	lbl_base_check.text = tr("TIP_CODEX_BASE_CHECK"); lbl_table_hdr.text = tr("TIP_CODEX_TABLE_HDR")
	lbl_col_dept.text = tr("TIP_COL_DEPT"); lbl_col_prefix.text = tr("TIP_COL_PREFIX"); lbl_col_stamp.text = tr("TIP_COL_STAMP")

	for child: Node in rules_list_box.get_children():
		rules_list_box.remove_child(child); child.queue_free()

	if state == null or state.active_rules.is_empty():
		var no_rule_lbl: Label = UiStyleHelper.make_label(16, Color("#94A3B8"))
		no_rule_lbl.text = tr("TOP_NO_RULES"); no_rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules_list_box.add_child(no_rule_lbl)
	else:
		for i: int in range(state.active_rules.size()):
			var r_lbl: Label = UiStyleHelper.make_label(17, Color("#FDE68A"))
			r_lbl.text = "[%d] %s" % [i + 1, tr(String(state.active_rules[i].get("desc_key", "")))]
			r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rules_list_box.add_child(r_lbl)

	for dept_id: String in DEPT_ORDER:
		if _dept_row_labels.has(dept_id): (_dept_row_labels[dept_id] as Label).text = tr("DEPT_" + dept_id)
		if _stamp_row_labels.has(dept_id): (_stamp_row_labels[dept_id] as Label).text = tr(String((DEPT_STAMP_META[dept_id] as Dictionary)["stamp_key"]))


static func _t(key: String, args: Dictionary = {}) -> String:
	var raw: String = TranslationServer.translate(key)
	return raw.format(args) if not args.is_empty() else raw


static func format_synergy_tooltip(dept_id: String, current_count: int) -> String:
	if not DEPT_STAMP_META.has(dept_id): return ""
	var count: int = maxi(0, current_count)
	var tier2_req: int = 3 if dept_id == "PANTRY" else 4
	return "\n".join([
		_t("TIP_SYN_TITLE", {"dept": _t("DEPT_" + dept_id), "count": count, "max_tier": tier2_req}),
		_t("SYNERGY_" + dept_id + "_DESC"),
		"%s %s" % [_t("TIP_STATUS_ACTIVE" if count >= 2 else "TIP_STATUS_INACTIVE"), _t("TIP_SYN_" + dept_id + "_T2")],
		"%s %s" % [_t("TIP_STATUS_ACTIVE" if count >= tier2_req else "TIP_STATUS_INACTIVE"), _t("TIP_SYN_PANTRY_T3" if dept_id == "PANTRY" else ("TIP_SYN_" + dept_id + "_T4"))],
	])


static func format_slot_tooltip(state: GameState, slot_idx: int) -> String:
	if state == null or slot_idx < 0 or slot_idx >= state.slots.size() or state.slots[slot_idx].is_empty():
		return ""
	var u: Dictionary = state.slots[slot_idx]
	var syn: Dictionary = state.get_active_synergies()
	var dept: String = String(u.get("dept", "AUDIT"))
	var is_rev: bool = bool(u.get("revealed_impostor", false))
	var skill_type: String = String(u.get("skill_type", ""))
	var skill_val: int = int(u.get("skill_value", 0))
	var coffee_val: int = int(u.get("coffee_bonus", 0))
	var pantry_cnt: int = int(syn.get("PANTRY", 0))
	var comply_cnt: int = int(syn.get("COMPLY", 0))
	var sec_cnt: int = int(syn.get("SEC", 0))
	var adj_comply: int = _count_adjacent_comply(state, slot_idx)

	var lines: Array[String] = [
		_t("TIP_SLOT_TITLE", {"slot": slot_idx + 1, "name": _t(String(u.get("name_key", ""))), "dept": _t("DEPT_" + dept)}),
		_t("TIP_SLOT_POWER", {"base": maxi(0, int(u.get("power", 0)) - coffee_val), "eff": _estimate_effective_power(state, slot_idx, syn)}),
	]
	var is_ov: bool = coffee_val > 0 and not is_rev and pantry_cnt >= 2 and dept != "PANTRY" and coffee_val >= (6 if pantry_cnt >= 3 else 8)
	lines.append(_t("TIP_SLOT_COFFEE_OVERDRIVE" if is_ov else "TIP_SLOT_COFFEE_STACK", {"val": coffee_val}))
	if String(u.get("skill_desc_key", "")) != "":
		lines.append(_t("TIP_SLOT_SKILL", {"desc": _t(String(u.get("skill_desc_key", "")))}))

	var sh_per: int = 2 if comply_cnt >= 4 else (1 if comply_cnt >= 2 else 0)
	if adj_comply * sh_per > 0: lines.append(_t("TIP_SLOT_SHIELD_ACTIVE", {"val": adj_comply * sh_per, "adj": adj_comply}))
	elif adj_comply > 0: lines.append(_t("TIP_SLOT_SHIELD_INACTIVE"))

	if is_rev:
		lines.append(_t("TIP_SLOT_TAME_ACTIVE" if (comply_cnt >= 4 and adj_comply > 0) else ("TIP_SLOT_TAME_NEED_ADJ" if comply_cnt >= 4 else "TIP_SLOT_TAME_WARN")))
	else:
		if dept == "PANTRY":
			var brew_val: int = skill_val + (3 if pantry_cnt >= 3 else (2 if pantry_cnt >= 2 else 0))
			if skill_type == "COFFEE_ALL_TEMP": lines.append(_t("TIP_COMBO_PANTRY_TEAM", {"val": brew_val}))
			else:
				var c_idx: int = _find_nearest_non_pantry_right(state, slot_idx)
				lines.append(_t("TIP_COMBO_PANTRY_RIGHT", {"slot": c_idx + 1, "name": _t(String(state.slots[c_idx].get("name_key", ""))), "val": brew_val}) if c_idx >= 0 else _t("TIP_COMBO_PANTRY_EMPTY"))
		var arc_cnt: int = int(syn.get("ARCHIVE", 0))
		if dept == "ARCHIVE" and (skill_type in ["HANDOFF_RIGHT", "HANDOFF_AND_SHIELD"] or arc_cnt >= 2):
			var r_idx: int = slot_idx + 1
			var ru: Dictionary = state.slots[r_idx] if r_idx < state.slots.size() else {}
			if not ru.is_empty() and String(ru.get("dept", "")) != "PANTRY" and not bool(ru.get("revealed_impostor", false)):
				lines.append(_t("TIP_COMBO_ARCHIVE_RIGHT", {"slot": r_idx + 1, "name": _t(String(ru.get("name_key", ""))), "pct": 75 if (skill_val >= 75 or arc_cnt >= 4) else 50}))
			else:
				lines.append(_t("TIP_COMBO_ARCHIVE_EMPTY"))

	var sec_pct: int = 100 if sec_cnt >= 4 else 50
	var r_sec: int = slot_idx + 1
	if ((not is_rev) or (comply_cnt >= 4 and adj_comply > 0)) and r_sec < state.slots.size() and not state.slots[r_sec].is_empty():
		var ru2: Dictionary = state.slots[r_sec]
		if String(ru2.get("dept", "")) == "SEC" and not bool(ru2.get("revealed_impostor", false)) and (sec_cnt >= 2 or String(ru2.get("skill_type", "")) == "FOLLOW_UP_STRIKE"):
			lines.append(_t("TIP_COMBO_SEC_RIGHT", {"slot": r_sec + 1, "name": _t(String(ru2.get("name_key", ""))), "pct": sec_pct}))
	if not is_rev and dept == "SEC" and (sec_cnt >= 2 or skill_type == "FOLLOW_UP_STRIKE") and slot_idx > 0 and not state.slots[slot_idx - 1].is_empty():
		var lu: Dictionary = state.slots[slot_idx - 1]
		if (not bool(lu.get("revealed_impostor", false))) or (comply_cnt >= 4 and _count_adjacent_comply(state, slot_idx - 1) > 0):
			lines.append(_t("TIP_COMBO_SEC_LEFT", {"slot": slot_idx, "name": _t(String(lu.get("name_key", ""))), "pct": sec_pct}))
	return "\n".join(lines)


static func _estimate_effective_power(state: GameState, slot_idx: int, syn: Dictionary) -> int:
	var u: Dictionary = state.slots[slot_idx]
	var eff: int = int(u.get("power", 0))
	var dept: String = String(u.get("dept", ""))
	if bool(u.get("revealed_impostor", false)) or dept == "PANTRY": return eff
	var stype: String = String(u.get("skill_type", ""))
	var sval: int = int(u.get("skill_value", 0))
	if stype == "FRONT_BONUS" and slot_idx == 0: eff += sval
	elif stype == "ARCHIVE_CLUE_BOOST" and int(syn.get("ARCHIVE", 0)) >= 2: eff += sval
	elif stype == "BUDGET_BONUS_SCORE": eff += mini(BattleSimulator.BUDGET_BONUS_MAX_STEPS, int(maxi(0, state.budget) / 4)) * sval
	for ally: Dictionary in state.slots:
		if ally.is_empty() or bool(ally.get("revealed_impostor", false)): continue
		var ask: String = String(ally.get("skill_type", ""))
		if (ask == "TEAM_SEC_BOOST" and dept == "SEC") or (ask == "TEAM_ARCHIVE_BOOST" and dept == "ARCHIVE"):
			eff += int(ally.get("skill_value", 0))
	return eff


static func _count_adjacent_comply(state: GameState, slot_idx: int) -> int:
	var adj_count: int = 0
	for adj: int in [slot_idx - 1, slot_idx + 1]:
		if adj >= 0 and adj < state.slots.size() and not state.slots[adj].is_empty():
			if String(state.slots[adj].get("dept", "")) == "COMPLY" and not bool(state.slots[adj].get("revealed_impostor", false)):
				adj_count += 1
	return adj_count


static func _find_nearest_non_pantry_right(state: GameState, start_idx: int) -> int:
	for j: int in range(start_idx + 1, state.slots.size()):
		if not state.slots[j].is_empty() and String(state.slots[j].get("dept", "")) != "PANTRY":
			return j
	return -1
