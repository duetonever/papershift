class_name SynergyTooltip
extends PanelContainer

signal close_requested()

const DEPT_ORDER: Array[String] = ["AUDIT", "COMPLY", "SEC", "PANTRY", "ARCHIVE"]

const DEPT_STAMP_META: Dictionary = {
	"AUDIT": {
		"prefix": "AUD",
		"stamp_key": "STAMP_BLUE_CIRCLE",
		"color_hex": "#2563EB"
	},
	"COMPLY": {
		"prefix": "LEG",
		"stamp_key": "STAMP_RED_CIRCLE",
		"color_hex": "#C53030"
	},
	"SEC": {
		"prefix": "SEC",
		"stamp_key": "STAMP_GREEN_CIRCLE",
		"color_hex": "#16A34A"
	},
	"PANTRY": {
		"prefix": "PAN",
		"stamp_key": "STAMP_AMBER_CIRCLE",
		"color_hex": "#D97706"
	},
	"ARCHIVE": {
		"prefix": "ARC",
		"stamp_key": "STAMP_PURPLE_CIRCLE",
		"color_hex": "#7C3AED"
	}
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
	if _codex_built:
		return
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

	lbl_rules_hdr = UiStyleHelper.make_label(18, Color("#FBBF24"))
	rules_vbox.add_child(lbl_rules_hdr)

	lbl_base_check = UiStyleHelper.make_label(15, Color("#CBD5E1"))
	lbl_base_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_vbox.add_child(lbl_base_check)

	rules_list_box = VBoxContainer.new()
	rules_list_box.add_theme_constant_override("separation", 4)
	rules_vbox.add_child(rules_list_box)

	var table_panel: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	root_vbox.add_child(table_panel)

	var table_vbox: VBoxContainer = VBoxContainer.new()
	table_vbox.add_theme_constant_override("separation", 8)
	table_panel.add_child(table_vbox)

	lbl_table_hdr = UiStyleHelper.make_label(18, Color("#38BDF8"))
	table_vbox.add_child(lbl_table_hdr)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	table_vbox.add_child(grid)

	lbl_col_dept = UiStyleHelper.make_label(15, Color("#94A3B8"))
	lbl_col_dept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_col_prefix = UiStyleHelper.make_label(15, Color("#94A3B8"))
	lbl_col_prefix.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_col_stamp = UiStyleHelper.make_label(15, Color("#94A3B8"))
	lbl_col_stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(lbl_col_dept)
	grid.add_child(lbl_col_prefix)
	grid.add_child(lbl_col_stamp)

	_dept_row_labels.clear()
	_stamp_row_labels.clear()

	for dept_id: String in DEPT_ORDER:
		var meta: Dictionary = DEPT_STAMP_META[dept_id] as Dictionary
		var accent: Color = AssetRegistry.get_dept_color(dept_id)

		var dept_cell: HBoxContainer = HBoxContainer.new()
		dept_cell.add_theme_constant_override("separation", 8)
		dept_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var icon_tex: Texture2D = AssetRegistry.get_dept_icon(dept_id)
		if icon_tex != null:
			var ic: TextureRect = TextureRect.new()
			ic.texture = icon_tex
			ic.custom_minimum_size = Vector2(22, 22)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = accent.lightened(0.25)
			dept_cell.add_child(ic)
		var d_lbl: Label = UiStyleHelper.make_label(17, accent.lightened(0.35))
		dept_cell.add_child(d_lbl)
		_dept_row_labels[dept_id] = d_lbl
		grid.add_child(dept_cell)

		var p_pill: PanelContainer = UiStyleHelper.make_panel(Color("#0F172A"), accent, 1, 4)
		var p_lbl: Label = UiStyleHelper.make_label(16, Color("#F8FAFC"))
		p_lbl.text = String(meta["prefix"])
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_lbl.custom_minimum_size = Vector2(72, 0)
		p_pill.add_child(p_lbl)
		grid.add_child(p_pill)

		var s_pill: PanelContainer = UiStyleHelper.make_panel(accent.darkened(0.55), accent.lightened(0.2), 1, 4)
		s_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var s_lbl: Label = UiStyleHelper.make_label(16, Color("#FFFFFF"))
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_pill.add_child(s_lbl)
		_stamp_row_labels[dept_id] = s_lbl
		grid.add_child(s_pill)


func refresh_codex(state: GameState) -> void:
	build_codex_popup()

	lbl_title.text = tr("TIP_CODEX_TITLE")
	btn_close.text = tr("TIP_CODEX_CLOSE")
	var current_day: int = state.day if state != null else 1
	lbl_rules_hdr.text = tr("TIP_CODEX_RULES_HDR").format({"day": current_day})
	lbl_base_check.text = tr("TIP_CODEX_BASE_CHECK")
	lbl_table_hdr.text = tr("TIP_CODEX_TABLE_HDR")
	lbl_col_dept.text = tr("TIP_COL_DEPT")
	lbl_col_prefix.text = tr("TIP_COL_PREFIX")
	lbl_col_stamp.text = tr("TIP_COL_STAMP")

	for child: Node in rules_list_box.get_children():
		rules_list_box.remove_child(child)
		child.queue_free()

	if state == null or state.active_rules.is_empty():
		var no_rule_lbl: Label = UiStyleHelper.make_label(16, Color("#94A3B8"))
		no_rule_lbl.text = tr("TOP_NO_RULES")
		no_rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules_list_box.add_child(no_rule_lbl)
	else:
		for i: int in range(state.active_rules.size()):
			var r_key: String = String(state.active_rules[i].get("desc_key", ""))
			var r_lbl: Label = UiStyleHelper.make_label(17, Color("#FDE68A"))
			r_lbl.text = "[%d] %s" % [i + 1, tr(r_key)]
			r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rules_list_box.add_child(r_lbl)

	for dept_id: String in DEPT_ORDER:
		if _dept_row_labels.has(dept_id):
			var d_lbl: Label = _dept_row_labels[dept_id] as Label
			d_lbl.text = tr("DEPT_" + dept_id)
		if _stamp_row_labels.has(dept_id):
			var s_lbl: Label = _stamp_row_labels[dept_id] as Label
			var meta: Dictionary = DEPT_STAMP_META[dept_id] as Dictionary
			s_lbl.text = tr(String(meta["stamp_key"]))


static func format_synergy_tooltip(dept_id: String, current_count: int) -> String:
	if not DEPT_STAMP_META.has(dept_id):
		return ""
	var count: int = maxi(0, current_count)
	var tier2_req: int = 3 if dept_id == "PANTRY" else 4
	var t1_status: String = TranslationServer.translate("TIP_STATUS_ACTIVE" if count >= 2 else "TIP_STATUS_INACTIVE")
	var t2_status: String = TranslationServer.translate("TIP_STATUS_ACTIVE" if count >= tier2_req else "TIP_STATUS_INACTIVE")

	var dept_name: String = TranslationServer.translate("DEPT_" + dept_id)
	var title_line: String = TranslationServer.translate("TIP_SYN_TITLE").format({
		"dept": dept_name,
		"count": count,
		"max_tier": tier2_req
	})
	var summary_line: String = TranslationServer.translate("SYNERGY_" + dept_id + "_DESC")

	var t1_key: String = "TIP_SYN_" + dept_id + "_T2"
	var t2_key: String = "TIP_SYN_PANTRY_T3" if dept_id == "PANTRY" else ("TIP_SYN_" + dept_id + "_T4")
	var t1_line: String = "%s %s" % [t1_status, TranslationServer.translate(t1_key)]
	var t2_line: String = "%s %s" % [t2_status, TranslationServer.translate(t2_key)]

	return "\n".join([title_line, summary_line, t1_line, t2_line])


static func format_slot_tooltip(state: GameState, slot_idx: int) -> String:
	if state == null or slot_idx < 0 or slot_idx >= state.slots.size():
		return ""
	var u: Dictionary = state.slots[slot_idx]
	if u.is_empty():
		return ""

	var syn_counts: Dictionary = state.get_active_synergies()
	var dept: String = String(u.get("dept", "AUDIT"))
	var name_txt: String = TranslationServer.translate(String(u.get("name_key", "")))
	var dept_txt: String = TranslationServer.translate("DEPT_" + dept)
	var is_revealed: bool = bool(u.get("revealed_impostor", false))
	var skill_type: String = String(u.get("skill_type", ""))
	var skill_val: int = int(u.get("skill_value", 0))
	var skill_desc_key: String = String(u.get("skill_desc_key", ""))

	var current_power: int = int(u.get("power", 0))
	var coffee_val: int = int(u.get("coffee_bonus", 0))
	var base_power: int = maxi(0, current_power - coffee_val)
	var eff_power: int = _estimate_effective_power(state, slot_idx, syn_counts)

	var lines: Array[String] = []
	lines.append(TranslationServer.translate("TIP_SLOT_TITLE").format({
		"slot": slot_idx + 1,
		"name": name_txt,
		"dept": dept_txt
	}))
	lines.append(TranslationServer.translate("TIP_SLOT_POWER").format({
		"base": base_power,
		"eff": eff_power
	}))

	var pantry_count: int = int(syn_counts.get("PANTRY", 0))
	var ov_threshold: int = 6 if pantry_count >= 3 else 8
	if coffee_val > 0 and not is_revealed and pantry_count >= 2 and dept != "PANTRY" and coffee_val >= ov_threshold:
		lines.append(TranslationServer.translate("TIP_SLOT_COFFEE_OVERDRIVE").format({"val": coffee_val}))
	else:
		lines.append(TranslationServer.translate("TIP_SLOT_COFFEE_STACK").format({"val": coffee_val}))

	if skill_desc_key != "":
		lines.append(TranslationServer.translate("TIP_SLOT_SKILL").format({
			"desc": TranslationServer.translate(skill_desc_key)
		}))

	# Opening Comply Shield Preview (read-only over public board info; never reads hidden is_impostor)
	var comply_count: int = int(syn_counts.get("COMPLY", 0))
	var adj_comply: int = _count_adjacent_comply(state, slot_idx)
	var shield_per_comply: int = 2 if comply_count >= 4 else (1 if comply_count >= 2 else 0)
	var opening_shields: int = adj_comply * shield_per_comply
	if opening_shields > 0:
		lines.append(TranslationServer.translate("TIP_SLOT_SHIELD_ACTIVE").format({
			"val": opening_shields,
			"adj": adj_comply
		}))
	elif adj_comply > 0:
		lines.append(TranslationServer.translate("TIP_SLOT_SHIELD_INACTIVE"))

	# 4-Comply Tame Preview for REVEALED impostors only
	if is_revealed:
		if comply_count >= 4 and adj_comply > 0:
			lines.append(TranslationServer.translate("TIP_SLOT_TAME_ACTIVE"))
		elif comply_count >= 4:
			lines.append(TranslationServer.translate("TIP_SLOT_TAME_NEED_ADJ"))
		else:
			lines.append(TranslationServer.translate("TIP_SLOT_TAME_WARN"))

	# Right-neighbor & department combo hints (PANTRY / ARCHIVE / SEC)
	if not is_revealed:
		if dept == "PANTRY":
			var pantry_bonus: int = 3 if pantry_count >= 3 else (2 if pantry_count >= 2 else 0)
			var brew_val: int = skill_val + pantry_bonus
			if skill_type == "COFFEE_ALL_TEMP":
				lines.append(TranslationServer.translate("TIP_COMBO_PANTRY_TEAM").format({"val": brew_val}))
			else:
				var carry_idx: int = _find_nearest_non_pantry_right(state, slot_idx)
				if carry_idx >= 0:
					var target_name: String = TranslationServer.translate(String(state.slots[carry_idx].get("name_key", "")))
					lines.append(TranslationServer.translate("TIP_COMBO_PANTRY_RIGHT").format({
						"slot": carry_idx + 1,
						"name": target_name,
						"val": brew_val
					}))
				else:
					lines.append(TranslationServer.translate("TIP_COMBO_PANTRY_EMPTY"))

		var archive_count: int = int(syn_counts.get("ARCHIVE", 0))
		if dept == "ARCHIVE" and (skill_type == "HANDOFF_RIGHT" or skill_type == "HANDOFF_AND_SHIELD" or archive_count >= 2):
			var r_idx: int = slot_idx + 1
			if r_idx < state.slots.size() and not state.slots[r_idx].is_empty():
				var ru: Dictionary = state.slots[r_idx]
				if String(ru.get("dept", "")) != "PANTRY" and not bool(ru.get("revealed_impostor", false)):
					var pct: int = 75 if (skill_val >= 75 or archive_count >= 4) else 50
					var r_name: String = TranslationServer.translate(String(ru.get("name_key", "")))
					lines.append(TranslationServer.translate("TIP_COMBO_ARCHIVE_RIGHT").format({
						"slot": r_idx + 1,
						"name": r_name,
						"pct": pct
					}))
				else:
					lines.append(TranslationServer.translate("TIP_COMBO_ARCHIVE_EMPTY"))
			else:
				lines.append(TranslationServer.translate("TIP_COMBO_ARCHIVE_EMPTY"))

	# Right-neighbor SEC follow-up hint (only triggers if this slot acts normally or is a 4-Comply tamed impostor)
	var sec_count: int = int(syn_counts.get("SEC", 0))
	var right_sec_idx: int = slot_idx + 1
	var can_trigger_right_sec: bool = (not is_revealed) or (comply_count >= 4 and adj_comply > 0)
	if can_trigger_right_sec and right_sec_idx < state.slots.size() and not state.slots[right_sec_idx].is_empty():
		var right_u: Dictionary = state.slots[right_sec_idx]
		if String(right_u.get("dept", "")) == "SEC" and not bool(right_u.get("revealed_impostor", false)):
			if sec_count >= 2 or String(right_u.get("skill_type", "")) == "FOLLOW_UP_STRIKE":
				var sec_pct: int = 100 if sec_count >= 4 else 50
				var sec_name: String = TranslationServer.translate(String(right_u.get("name_key", "")))
				lines.append(TranslationServer.translate("TIP_COMBO_SEC_RIGHT").format({
					"slot": right_sec_idx + 1,
					"name": sec_name,
					"pct": sec_pct
				}))

	# Self SEC left-trigger readiness hint (untamed revealed impostor on left betrays without enqueuing SEC)
	if not is_revealed and dept == "SEC" and (sec_count >= 2 or skill_type == "FOLLOW_UP_STRIKE"):
		var left_idx: int = slot_idx - 1
		if left_idx >= 0 and not state.slots[left_idx].is_empty():
			var left_u: Dictionary = state.slots[left_idx]
			var left_revealed: bool = bool(left_u.get("revealed_impostor", false))
			var left_can_trigger: bool = (not left_revealed) or (comply_count >= 4 and _count_adjacent_comply(state, left_idx) > 0)
			if left_can_trigger:
				var left_name: String = TranslationServer.translate(String(left_u.get("name_key", "")))
				var sec_pct_self: int = 100 if sec_count >= 4 else 50
				lines.append(TranslationServer.translate("TIP_COMBO_SEC_LEFT").format({
					"slot": left_idx + 1,
					"name": left_name,
					"pct": sec_pct_self
				}))

	return "\n".join(lines)


static func _estimate_effective_power(state: GameState, slot_idx: int, syn_counts: Dictionary) -> int:
	var u: Dictionary = state.slots[slot_idx]
	var eff: int = int(u.get("power", 0))
	if bool(u.get("revealed_impostor", false)):
		return eff
	var dept: String = String(u.get("dept", ""))
	if dept == "PANTRY":
		return eff

	var skill_type: String = String(u.get("skill_type", ""))
	var skill_val: int = int(u.get("skill_value", 0))
	if skill_type == "FRONT_BONUS" and slot_idx == 0:
		eff += skill_val
	elif skill_type == "ARCHIVE_CLUE_BOOST" and int(syn_counts.get("ARCHIVE", 0)) >= 2:
		eff += skill_val
	elif skill_type == "BUDGET_BONUS_SCORE":
		var capped_steps: int = mini(BattleSimulator.BUDGET_BONUS_MAX_STEPS, int(maxi(0, state.budget) / 4))
		eff += capped_steps * skill_val

	# Team passive opening buffs from non-revealed allies
	for j: int in range(state.slots.size()):
		var ally: Dictionary = state.slots[j]
		if ally.is_empty() or bool(ally.get("revealed_impostor", false)):
			continue
		var a_skill: String = String(ally.get("skill_type", ""))
		var a_val: int = int(ally.get("skill_value", 0))
		if a_skill == "TEAM_SEC_BOOST" and dept == "SEC":
			eff += a_val
		elif a_skill == "TEAM_ARCHIVE_BOOST" and dept == "ARCHIVE":
			eff += a_val

	return eff


static func _count_adjacent_comply(state: GameState, slot_idx: int) -> int:
	var adj_count: int = 0
	for adj: int in [slot_idx - 1, slot_idx + 1]:
		if adj >= 0 and adj < state.slots.size() and not state.slots[adj].is_empty():
			var au: Dictionary = state.slots[adj]
			if String(au.get("dept", "")) == "COMPLY" and not bool(au.get("revealed_impostor", false)):
				adj_count += 1
	return adj_count


static func _find_nearest_non_pantry_right(state: GameState, start_idx: int) -> int:
	for j: int in range(start_idx + 1, state.slots.size()):
		if not state.slots[j].is_empty() and String(state.slots[j].get("dept", "")) != "PANTRY":
			return j
	return -1
