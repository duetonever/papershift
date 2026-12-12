class_name ShopWindowView
extends PanelContainer

signal hire_requested(shop_idx: int)
signal reject_requested(shop_idx: int)

var lbl_shop_header: Label = null
var shop_cards_box: HBoxContainer = null
var card_controls: Array[PanelContainer] = []
var _fx_overlay: Control = null
var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built: return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#475569"), 2, 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_stretch_ratio = 2.2

	var shop_vbox: VBoxContainer = VBoxContainer.new()
	shop_vbox.add_theme_constant_override("separation", 12)
	add_child(shop_vbox)
	lbl_shop_header = UiStyleHelper.make_label(20, Color("#CBD5E1"))
	shop_vbox.add_child(lbl_shop_header)
	shop_cards_box = HBoxContainer.new()
	shop_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_cards_box.add_theme_constant_override("separation", 16)
	shop_vbox.add_child(shop_cards_box)

	_fx_overlay = Control.new()
	_fx_overlay.name = "ShopStampFxOverlay"; _fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_overlay)


func get_card_control(shop_idx: int) -> PanelContainer:
	return card_controls[shop_idx] if (shop_idx >= 0 and shop_idx < card_controls.size()) else null


func play_reject_stamp_fx(shop_idx: int, is_hit: bool) -> CardStampFx2D:
	_ensure_built()
	if not is_inside_tree() or _fx_overlay == null: return null
	var fx: CardStampFx2D = CardStampFx2D.new()
	var card: PanelContainer = get_card_control(shop_idx)
	if card != null and is_instance_valid(card) and card.size != Vector2.ZERO:
		fx.position = card.global_position - _fx_overlay.global_position; fx.size = card.size
	else:
		var slot_count: int = maxi(1, card_controls.size() if not card_controls.is_empty() else 3)
		var ov_size: Vector2 = _fx_overlay.size if _fx_overlay.size != Vector2.ZERO else Vector2(900.0, 360.0)
		var col_w: float = ov_size.x / float(slot_count)
		fx.position = Vector2(col_w * float(clampi(shop_idx, 0, slot_count - 1)), 0.0); fx.size = Vector2(col_w, ov_size.y)
	_fx_overlay.add_child(fx)
	fx.play_stamp_impact(is_hit)
	return fx


static func format_reject_reasons(raw_reasons: Array) -> String:
	var labels: Array[String] = []
	for r: Variant in raw_reasons: labels.append(TranslationServer.translate("REASON_" + String(r)))
	return ", ".join(labels)


func refresh(state: GameState) -> void:
	_ensure_built()
	lbl_shop_header.text = tr("SHOP_HEADER")
	lbl_shop_header.tooltip_text = tr("TIP_KEY_HIRE")
	for child: Node in shop_cards_box.get_children(): child.queue_free()
	card_controls.clear()
	for i: int in range(state.shop_offers.size()):
		var card: PanelContainer = _build_dossier_card(i, state.shop_offers[i], state)
		card_controls.append(card); shop_cards_box.add_child(card)


func _build_dossier_card(shop_idx: int, offer: Dictionary, state: GameState) -> PanelContainer:
	var is_gold: bool = bool(offer.get("is_gold_bait", false))
	var is_proc: bool = bool(offer.get("processed", false))
	var clue: String = String(offer.get("clue_field", ""))
	var bg_c: Color = Color("#334155") if is_proc else (Color("#FEF9C3") if is_gold else Color("#F8FAFC"))
	var border_c: Color = Color("#475569") if is_proc else (Color("#EF4444") if clue != "" else (Color("#D97706") if is_gold else Color("#94A3B8")))

	var card: PanelContainer = UiStyleHelper.make_panel(bg_c, border_c, 4 if (is_gold or clue != "") else 2, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vbox: VBoxContainer = VBoxContainer.new(); vbox.add_theme_constant_override("separation", 9); card.add_child(vbox)

	if is_proc:
		var done_lbl: Label = UiStyleHelper.make_label(24, Color("#94A3B8"))
		done_lbl.text = tr("CARD_SOLD"); done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; done_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(done_lbl)
		return card

	if clue != "":
		var clue_banner: Label = UiStyleHelper.make_label(15, Color("#DC2626"))
		clue_banner.text = tr("CARD_CLUE_TAG"); clue_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(clue_banner)

	var header_row: HBoxContainer = HBoxContainer.new(); header_row.add_theme_constant_override("separation", 10); vbox.add_child(header_row)
	var avatar_box: PanelContainer = UiStyleHelper.make_panel(Color(String(offer.get("color_hex", "#475569"))), border_c, 2, 8)
	avatar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; avatar_box.custom_minimum_size = Vector2(0, 96); header_row.add_child(avatar_box)
	var av_hbox: HBoxContainer = HBoxContainer.new(); av_hbox.alignment = BoxContainer.ALIGNMENT_CENTER; av_hbox.add_theme_constant_override("separation", 8); avatar_box.add_child(av_hbox)

	var dept: String = String(offer.get("dept", "AUDIT"))
	var dept_tex: Texture2D = AssetRegistry.get_dept_icon(dept)
	if dept_tex != null: av_hbox.add_child(UiStyleHelper.make_icon(dept_tex, 40, Color("#FEF08A") if is_gold else Color("#FFFFFF")))

	var av_vbox: VBoxContainer = VBoxContainer.new(); av_vbox.alignment = BoxContainer.ALIGNMENT_CENTER; av_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL; av_hbox.add_child(av_vbox)
	if is_gold:
		var gold_lbl: Label = UiStyleHelper.make_label(16, Color("#FEF08A"))
		gold_lbl.text = tr("CARD_HIGH_PAY"); gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; av_vbox.add_child(gold_lbl)
	var name_lbl: Label = UiStyleHelper.make_label(22, Color("#FFFFFF"))
	name_lbl.text = tr(String(offer.get("name_key", ""))); name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av_vbox.add_child(name_lbl)

	var stamp: StampBadge = StampBadge.new()
	var s_col: String = String(offer.get("stamp_color", "blue")); var s_shp: String = String(offer.get("stamp_shape", "circle")); var s_up: bool = bool(offer.get("stamp_upside_down", false))
	stamp.configure(s_col, s_shp, s_up, tr("STAMP_" + s_col.to_upper() + "_" + s_shp.to_upper()) + (("\n" + tr("STAMP_UPSIDE_DOWN")) if s_up else ""), clue == "stamp")
	header_row.add_child(stamp)

	var cost: int = int(offer.get("cost", 3))
	_add_field(vbox, 20, clue == "badge", "① %s · %s" % [tr("DEPT_" + dept), String(offer.get("badge_code", ""))], false)
	_add_field(vbox, 20, clue == "expiry", "② " + tr("CARD_EXPIRY").format({"val": String(offer.get("expiry_date", ""))}), false)
	_add_field(vbox, 19, clue == "org", "③ %s · $%d" % [tr(String(offer.get("org_key", "ORG_OFFICIAL"))), cost], true)
	var f4: Label = UiStyleHelper.make_label(19, Color("#B45309") if is_gold else Color("#1E3A8A"))
	f4.text = "④ %s · %s" % [tr("CARD_POWER").format({"val": int(offer.get("power", 3))}), tr(String(offer.get("skill_desc_key", "")))]
	f4.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vbox.add_child(f4)

	var fill_sp: Control = Control.new(); fill_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; vbox.add_child(fill_sp)
	var btn_row: HBoxContainer = HBoxContainer.new(); btn_row.add_theme_constant_override("separation", 10); vbox.add_child(btn_row)
	var can_act: bool = (state.phase == GameState.Phase.SHOP_AND_ARRANGE)
	var hire_btn: Button = UiStyleHelper.make_action_button(Color("#15803D"), 18, 48, "green")
	hire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hire_btn.text = tr("BTN_HIRE").format({"cost": cost})
	hire_btn.disabled = (not can_act) or (state.budget < cost); hire_btn.pressed.connect(func() -> void: hire_requested.emit(shop_idx)); btn_row.add_child(hire_btn)
	var rej_btn: Button = UiStyleHelper.make_action_button(Color("#B91C1C"), 18, 48, "red")
	rej_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rej_btn.text = tr("BTN_REJECT")
	rej_btn.disabled = (not can_act) or (state.reject_stamps_left <= 0); rej_btn.pressed.connect(func() -> void: reject_requested.emit(shop_idx)); btn_row.add_child(rej_btn)
	return card


func _add_field(parent: VBoxContainer, font_sz: int, is_clue: bool, body: String, wrap: bool) -> void:
	var lbl: Label = UiStyleHelper.make_label(font_sz, Color("#DC2626") if is_clue else Color("#0F172A"))
	lbl.text = ("⚠ " if is_clue else "") + body
	if wrap: lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(lbl)
