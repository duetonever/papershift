class_name RosterQueueView
extends PanelContainer

signal slot_clicked(slot_idx: int)
signal slot_swapped(from_idx: int, to_idx: int)
signal fire_requested(slot_idx: int)

var lbl_roster_header: Label = null
var lbl_synergies: Label = null
var synergy_badges_row: HBoxContainer = null
var roster_slots_box: HBoxContainer = null
var slot_panels: Array[RosterSlotCard] = []

var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#475569"), 2, 12)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 0.88

	var bot_vbox: VBoxContainer = VBoxContainer.new()
	bot_vbox.add_theme_constant_override("separation", 10)
	add_child(bot_vbox)

	var bot_header_row: HBoxContainer = HBoxContainer.new()
	bot_header_row.add_theme_constant_override("separation", 14)
	bot_vbox.add_child(bot_header_row)

	lbl_roster_header = UiStyleHelper.make_label(18, Color("#CBD5E1"))
	lbl_roster_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_roster_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bot_header_row.add_child(lbl_roster_header)

	lbl_synergies = UiStyleHelper.make_label(18, Color("#38BDF8"))
	lbl_synergies.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_synergies.visible = false
	bot_header_row.add_child(lbl_synergies)

	synergy_badges_row = HBoxContainer.new()
	synergy_badges_row.name = "SynergyBadgesRow"
	synergy_badges_row.add_theme_constant_override("separation", 8)
	synergy_badges_row.alignment = BoxContainer.ALIGNMENT_END
	bot_header_row.add_child(synergy_badges_row)

	roster_slots_box = HBoxContainer.new()
	roster_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_slots_box.add_theme_constant_override("separation", 14)
	bot_vbox.add_child(roster_slots_box)


func get_slot_card(slot_idx: int) -> RosterSlotCard:
	if slot_idx >= 0 and slot_idx < slot_panels.size():
		return slot_panels[slot_idx]
	return null


func pulse_slot(slot_idx: int) -> void:
	if not is_inside_tree():
		return
	var target_panel: RosterSlotCard = get_slot_card(slot_idx)
	if target_panel == null or not is_instance_valid(target_panel):
		return
	target_panel.pivot_offset = target_panel.size * 0.5
	var tw: Tween = target_panel.create_tween()
	tw.tween_property(target_panel, "scale", Vector2(1.05, 1.05), 0.08)
	tw.tween_property(target_panel, "scale", Vector2.ONE, 0.10)


func refresh(state: GameState, selected_slot_index: int, highlighted_slot: int) -> void:
	_ensure_built()
	lbl_roster_header.text = tr("ROSTER_HEADER")
	var counts: Dictionary = state.get_active_synergies()
	var parts: Array[String] = []
	for dept_id: String in ["AUDIT", "COMPLY", "SEC", "PANTRY", "ARCHIVE"]:
		var cnt: int = int(counts.get(dept_id, 0))
		if cnt > 0:
			var max_t: int = 3 if dept_id == "PANTRY" else 4
			var next_t: int = max_t if cnt >= 2 else 2
			var mark: String = "★" if cnt >= 2 else ""
			parts.append("%s%s(%d/%d)" % [mark, tr("DEPT_" + dept_id), cnt, next_t])
	if parts.is_empty():
		lbl_synergies.text = tr("SYNERGY_HEADER") + " " + tr("SYNERGY_NONE")
	else:
		lbl_synergies.text = tr("SYNERGY_HEADER") + " " + "  ".join(parts)

	_rebuild_synergy_badges(counts)

	for child: Node in roster_slots_box.get_children():
		child.queue_free()
	slot_panels.clear()

	for i: int in range(GameState.SLOT_COUNT):
		var u: Dictionary = state.slots[i]
		var is_selected: bool = (selected_slot_index == i)
		var is_hl: bool = (highlighted_slot == i)
		var is_revealed: bool = bool(u.get("revealed_impostor", false))
		var coffee_val: int = int(u.get("coffee_bonus", 0))

		var bg_c: Color = Color("#0F172A")
		var border_c: Color = Color("#334155")
		if not u.is_empty():
			bg_c = Color(String(u.get("color_hex", "#334155"))).darkened(0.35)
			border_c = Color("#64748B")
		if is_revealed:
			bg_c = Color("#450A0A")
			border_c = Color("#EF4444")
		if is_selected:
			border_c = Color("#38BDF8")
		if is_hl:
			border_c = Color("#FACC15")

		var slot_p: RosterSlotCard = UiStyleHelper.make_roster_slot(bg_c, border_c, 4 if (is_selected or is_hl or is_revealed) else 2, 10)
		slot_p.slot_index = i
		slot_p.can_drag = (state.phase == GameState.Phase.SHOP_AND_ARRANGE) and (not u.is_empty())
		slot_p.drag_preview_text = tr(String(u.get("name_key", ""))) if not u.is_empty() else ""
		slot_p.tooltip_text = tr("TIP_SLOT_EMPTY_HINT") if u.is_empty() else SynergyTooltip.format_slot_tooltip(state, i)
		slot_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_p.slot_clicked.connect(func(idx: int) -> void: slot_clicked.emit(idx))
		slot_p.slot_swapped.connect(func(from_i: int, to_i: int) -> void: slot_swapped.emit(from_i, to_i))
		slot_panels.append(slot_p)
		roster_slots_box.add_child(slot_p)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 5)
		slot_p.add_child(sv)

		if u.is_empty():
			var empty_lbl: Label = UiStyleHelper.make_label(18, Color("#64748B"))
			empty_lbl.text = tr("SLOT_EMPTY").format({"idx": i + 1})
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sv.add_child(empty_lbl)
		else:
			var dept_lbl: Label = UiStyleHelper.make_label(15, Color("#CBD5E1"))
			dept_lbl.text = tr("SLOT_HEADER").format({
				"idx": i + 1,
				"dept": tr("DEPT_" + String(u.get("dept", "AUDIT")))
			})
			var slot_hdr: HBoxContainer = HBoxContainer.new()
			slot_hdr.add_theme_constant_override("separation", 6)
			var s_icon_tex: Texture2D = AssetRegistry.get_hud_icon("impostor") if is_revealed else AssetRegistry.get_dept_icon(String(u.get("dept", "AUDIT")))
			if s_icon_tex != null:
				var s_ic: TextureRect = TextureRect.new()
				s_ic.texture = s_icon_tex
				s_ic.custom_minimum_size = Vector2(22, 22)
				s_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				s_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				s_ic.modulate = Color("#FCA5A5") if is_revealed else Color("#E2E8F0")
				slot_hdr.add_child(s_ic)
			slot_hdr.add_child(dept_lbl)
			sv.add_child(slot_hdr)

			var n_lbl: Label = UiStyleHelper.make_label(19, Color("#FFFFFF"))
			n_lbl.text = "%s (%s)" % [
				tr(String(u.get("name_key", ""))),
				tr("CARD_POWER").format({"val": int(u.get("power", 3))})
			]
			n_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(n_lbl)

			var sk_lbl: Label = UiStyleHelper.make_label(15, Color("#BAE6FD"))
			sk_lbl.text = tr(String(u.get("skill_desc_key", "")))
			sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(sk_lbl)

			if coffee_val > 0:
				var cof_lbl: Label = UiStyleHelper.make_label(14, Color("#FDE68A"))
				cof_lbl.text = tr("SLOT_COFFEE_BADGE").format({"val": coffee_val})
				sv.add_child(cof_lbl)

			if is_selected:
				var sel_lbl: Label = UiStyleHelper.make_label(14, Color("#38BDF8"))
				sel_lbl.text = tr("SLOT_SELECTED")
				sv.add_child(sel_lbl)

			var sp_bot: Control = Control.new()
			sp_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sp_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_child(sp_bot)

			if is_revealed:
				var rev_lbl: Label = UiStyleHelper.make_label(15, Color("#FCA5A5"))
				rev_lbl.text = tr("SLOT_REVEALED_BADGE")
				sv.add_child(rev_lbl)

			if state.phase == GameState.Phase.SHOP_AND_ARRANGE:
				var fire_btn: Button = UiStyleHelper.make_action_button(
					Color("#DC2626") if is_revealed else Color("#475569"),
					14,
					30
				)
				fire_btn.text = tr("BTN_FIRE_IMPOSTOR")
				fire_btn.tooltip_text = tr("TIP_BTN_FIRE_HINT")
				var slot_copy: int = i
				fire_btn.pressed.connect(func() -> void: fire_requested.emit(slot_copy))
				sv.add_child(fire_btn)


func _rebuild_synergy_badges(counts: Dictionary) -> void:
	for child: Node in synergy_badges_row.get_children():
		synergy_badges_row.remove_child(child)
		child.queue_free()

	var hdr_lbl: Label = UiStyleHelper.make_label(16, Color("#94A3B8"))
	hdr_lbl.text = tr("SYNERGY_HEADER")
	synergy_badges_row.add_child(hdr_lbl)

	for dept_id: String in SynergyTooltip.DEPT_ORDER:
		var cnt: int = int(counts.get(dept_id, 0))
		var max_t: int = 3 if dept_id == "PANTRY" else 4
		var next_t: int = max_t if cnt >= 2 else 2
		var accent: Color = AssetRegistry.get_dept_color(dept_id)

		var badge_bg: Color = Color("#0F172A")
		var badge_border: Color = accent.darkened(0.45)
		var text_col: Color = Color("#94A3B8")
		var border_w: int = 1
		if cnt >= max_t:
			badge_bg = accent.darkened(0.18)
			badge_border = Color("#FACC15")
			text_col = Color("#FFFFFF")
			border_w = 2
		elif cnt >= 2:
			badge_bg = accent.darkened(0.32)
			badge_border = accent.lightened(0.3)
			text_col = Color("#FFFFFF")
			border_w = 2
		elif cnt == 1:
			badge_bg = accent.darkened(0.68)
			badge_border = accent
			text_col = Color("#E2E8F0")

		var badge: PanelContainer = UiStyleHelper.make_panel(badge_bg, badge_border, border_w, 4)
		badge.name = "SynergyBadge_" + dept_id
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.tooltip_text = SynergyTooltip.format_synergy_tooltip(dept_id, cnt)

		var bh: HBoxContainer = HBoxContainer.new()
		bh.add_theme_constant_override("separation", 5)
		bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(bh)

		var d_tex: Texture2D = AssetRegistry.get_dept_icon(dept_id)
		if d_tex != null:
			var ic: TextureRect = TextureRect.new()
			ic.texture = d_tex
			ic.custom_minimum_size = Vector2(18, 18)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = Color("#FFFFFF") if cnt >= 2 else accent.lightened(0.25)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bh.add_child(ic)

		var mark: String = "★★" if cnt >= max_t else ("★" if cnt >= 2 else "")
		var b_lbl: Label = UiStyleHelper.make_label(15, text_col)
		b_lbl.text = "%s%s %d/%d" % [mark, tr("DEPT_" + dept_id), cnt, next_t]
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bh.add_child(b_lbl)

		synergy_badges_row.add_child(badge)
