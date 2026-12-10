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
	if _built:
		return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#475569"), 2, 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 2.2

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
	_fx_overlay.name = "ShopStampFxOverlay"
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_overlay)


func get_card_control(shop_idx: int) -> PanelContainer:
	if shop_idx >= 0 and shop_idx < card_controls.size():
		return card_controls[shop_idx]
	return null


func play_reject_stamp_fx(shop_idx: int, is_hit: bool) -> CardStampFx2D:
	_ensure_built()
	if not is_inside_tree() or _fx_overlay == null:
		return null
	var fx: CardStampFx2D = CardStampFx2D.new()
	var card: PanelContainer = get_card_control(shop_idx)
	if card != null and is_instance_valid(card) and card.size != Vector2.ZERO:
		fx.position = card.global_position - _fx_overlay.global_position
		fx.size = card.size
	else:
		var slot_count: int = maxi(1, card_controls.size() if not card_controls.is_empty() else 3)
		var clamped_idx: int = clampi(shop_idx, 0, slot_count - 1)
		var ov_size: Vector2 = _fx_overlay.size if _fx_overlay.size != Vector2.ZERO else Vector2(900.0, 360.0)
		var col_w: float = ov_size.x / float(slot_count)
		fx.position = Vector2(col_w * float(clamped_idx), 0.0)
		fx.size = Vector2(col_w, ov_size.y)
	_fx_overlay.add_child(fx)
	fx.play_stamp_impact(is_hit)
	return fx


static func format_reject_reasons(raw_reasons: Array) -> String:
	var labels: Array[String] = []
	for r: Variant in raw_reasons:
		labels.append(TranslationServer.translate("REASON_" + String(r)))
	return ", ".join(labels)


func refresh(state: GameState) -> void:
	_ensure_built()
	lbl_shop_header.text = tr("SHOP_HEADER")
	for child: Node in shop_cards_box.get_children():
		child.queue_free()
	card_controls.clear()

	for i: int in range(state.shop_offers.size()):
		var offer: Dictionary = state.shop_offers[i]
		var card: PanelContainer = _build_dossier_card(i, offer, state)
		card_controls.append(card)
		shop_cards_box.add_child(card)


func _build_dossier_card(shop_idx: int, offer: Dictionary, state: GameState) -> PanelContainer:
	var is_gold: bool = bool(offer.get("is_gold_bait", false))
	var is_processed: bool = bool(offer.get("processed", false))
	var clue_field: String = String(offer.get("clue_field", ""))
	var bg_c: Color = Color("#FEF9C3") if is_gold else Color("#F8FAFC")
	var border_c: Color = Color("#D97706") if is_gold else Color("#94A3B8")
	if clue_field != "" and not is_processed:
		border_c = Color("#EF4444")
	if is_processed:
		bg_c = Color("#334155")
		border_c = Color("#475569")

	var card: PanelContainer = UiStyleHelper.make_panel(bg_c, border_c, 4 if (is_gold or clue_field != "") else 2, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	card.add_child(vbox)

	if is_processed:
		var done_lbl: Label = UiStyleHelper.make_label(24, Color("#94A3B8"))
		done_lbl.text = tr("CARD_SOLD")
		done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		done_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(done_lbl)
		return card

	if clue_field != "":
		var clue_banner: Label = UiStyleHelper.make_label(15, Color("#DC2626"))
		clue_banner.text = tr("CARD_CLUE_TAG")
		clue_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(clue_banner)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	vbox.add_child(header_row)

	var avatar_box: PanelContainer = UiStyleHelper.make_panel(Color(String(offer.get("color_hex", "#475569"))), border_c, 2, 8)
	avatar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avatar_box.custom_minimum_size = Vector2(0, 96)
	header_row.add_child(avatar_box)

	var av_hbox: HBoxContainer = HBoxContainer.new()
	av_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	av_hbox.add_theme_constant_override("separation", 8)
	avatar_box.add_child(av_hbox)

	var dept_tex: Texture2D = AssetRegistry.get_dept_icon(String(offer.get("dept", "AUDIT")))
	if dept_tex != null:
		var ic: TextureRect = TextureRect.new()
		ic.texture = dept_tex
		ic.custom_minimum_size = Vector2(40, 40)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = Color("#FEF08A") if is_gold else Color("#FFFFFF")
		av_hbox.add_child(ic)

	var av_vbox: VBoxContainer = VBoxContainer.new()
	av_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	av_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av_hbox.add_child(av_vbox)

	if is_gold:
		var gold_lbl: Label = UiStyleHelper.make_label(16, Color("#FEF08A"))
		gold_lbl.text = tr("CARD_HIGH_PAY")
		gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_vbox.add_child(gold_lbl)

	var name_lbl: Label = UiStyleHelper.make_label(22, Color("#FFFFFF"))
	name_lbl.text = tr(String(offer.get("name_key", "")))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av_vbox.add_child(name_lbl)

	var stamp: StampBadge = StampBadge.new()
	var s_col: String = String(offer.get("stamp_color", "blue"))
	var s_shp: String = String(offer.get("stamp_shape", "circle"))
	var s_up: bool = bool(offer.get("stamp_upside_down", false))
	var stamp_key: String = "STAMP_" + s_col.to_upper() + "_" + s_shp.to_upper()
	var stamp_txt: String = tr(stamp_key)
	if s_up:
		stamp_txt += "\n" + tr("STAMP_UPSIDE_DOWN")
	stamp.configure(s_col, s_shp, s_up, stamp_txt, clue_field == "stamp")
	header_row.add_child(stamp)

	var text_col: Color = Color("#0F172A")
	var clue_col: Color = Color("#DC2626")

	var dept_name: String = tr("DEPT_" + String(offer.get("dept", "AUDIT")))
	var f1: Label = UiStyleHelper.make_label(20, clue_col if clue_field == "badge" else text_col)
	f1.text = ("⚠ " if clue_field == "badge" else "") + "① %s · %s" % [dept_name, String(offer.get("badge_code", ""))]

	var f2: Label = UiStyleHelper.make_label(20, clue_col if clue_field == "expiry" else text_col)
	f2.text = ("⚠ " if clue_field == "expiry" else "") + "② " + tr("CARD_EXPIRY").format({"val": String(offer.get("expiry_date", ""))})

	var org_text: String = tr(String(offer.get("org_key", "ORG_OFFICIAL")))
	var f3: Label = UiStyleHelper.make_label(19, clue_col if clue_field == "org" else text_col)
	f3.text = ("⚠ " if clue_field == "org" else "") + "③ %s · $%d" % [org_text, int(offer.get("cost", 3))]
	f3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var power_str: String = tr("CARD_POWER").format({"val": int(offer.get("power", 3))})
	var skill_str: String = tr(String(offer.get("skill_desc_key", "")))
	var f4: Label = UiStyleHelper.make_label(19, Color("#B45309") if is_gold else Color("#1E3A8A"))
	f4.text = "④ %s · %s" % [power_str, skill_str]
	f4.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	vbox.add_child(f1)
	vbox.add_child(f2)
	vbox.add_child(f3)
	vbox.add_child(f4)

	var fill_sp: Control = Control.new()
	fill_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(fill_sp)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var hire_btn: Button = UiStyleHelper.make_action_button(Color("#15803D"), 18, 48, "green")
	hire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hire_btn.text = tr("BTN_HIRE").format({"cost": int(offer.get("cost", 3))})
	hire_btn.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE) or (state.budget < int(offer.get("cost", 3)))
	hire_btn.pressed.connect(func() -> void: hire_requested.emit(shop_idx))
	btn_row.add_child(hire_btn)

	var rej_btn: Button = UiStyleHelper.make_action_button(Color("#B91C1C"), 18, 48, "red")
	rej_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rej_btn.text = tr("BTN_REJECT")
	rej_btn.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE) or (state.reject_stamps_left <= 0)
	rej_btn.pressed.connect(func() -> void: reject_requested.emit(shop_idx))
	btn_row.add_child(rej_btn)

	return card
