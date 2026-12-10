class_name MainDesk
extends Control

const STEP_DURATION_NORMAL: float = 0.4
const STEP_DURATION_FAST: float = 0.2
const SAVE_PATH: String = "user://save_v1.json"

var data: DataLoader = DataLoader.new()
var state: GameState = GameState.new()
var sfx: SfxSynth = null

var selected_slot_index: int = -1
var feedback_message: String = ""
var feedback_color: Color = Color("#E2E8F0")
var _empty_board_warned: bool = false
var _tutorial_visible: bool = true

# Read-only BattleEvent playback state
var playback_events: Array[Dictionary] = []
var playback_index: int = 0
var playback_timer: float = 0.0
var playback_fast: bool = false
var playback_active: bool = false
var highlighted_slot: int = -1
var playback_current_score: int = 0

# UI References
var lbl_day: Label
var lbl_budget: Label
var lbl_rep: Label
var lbl_stamps: Label
var lbl_rules: Label
var lbl_shop_header: Label
var lbl_crisis_header: Label
var lbl_crisis_title: Label
var lbl_crisis_target: Label
var lbl_crisis_boss_shield: Label
var lbl_crisis_desc: Label
var lbl_feedback: Label
var lbl_roster_header: Label
var lbl_synergies: Label

var btn_reroll: Button
var btn_start_battle: Button
var btn_save: Button
var btn_load: Button
var btn_mute: Button
var btn_guide: Button

var shop_cards_box: HBoxContainer
var roster_slots_box: HBoxContainer

# Onboarding Tutorial Overlay UI
var tutorial_backdrop: ColorRect
var tutorial_panel: PanelContainer
var tut_title_lbl: Label
var tut_step1_lbl: Label
var tut_step2_lbl: Label
var tut_step3_lbl: Label
var btn_tut_close: Button

# Battle / Summary Overlay UI
var overlay_panel: PanelContainer
var overlay_title: Label
var overlay_score_lbl: Label
var overlay_log: RichTextLabel
var btn_speed: Button
var btn_skip: Button
var btn_overlay_action: Button

var slot_panels: Array[RosterSlotCard] = []


func _ready() -> void:
	LocalizationLoader.load_csv_into_server("res://data/localization.csv")
	TranslationServer.set_locale("zh_CN")

	sfx = SfxSynth.new()
	add_child(sfx)

	var loaded: bool = data.load_all("res://data")
	if not loaded:
		push_error("MainDesk: failed to load /data/*.json")
		return

	state.start_new_run(data, 0, 8)
	_build_layout()
	_refresh_all()


func _process(delta: float) -> void:
	if not playback_active:
		return
	playback_timer += delta
	var interval: float = STEP_DURATION_FAST if playback_fast else STEP_DURATION_NORMAL
	if playback_timer >= interval:
		playback_timer = 0.0
		_advance_playback_step()


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg: ColorRect = ColorRect.new()
	bg.color = Color("#0F172A")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 24)
	root_margin.add_theme_constant_override("margin_right", 24)
	root_margin.add_theme_constant_override("margin_top", 18)
	root_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(root_margin)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_vbox)

	# ---------------------------------------------------------
	# ZONE 1: TOP BAR (Status + Daily Directives + Lang/Save/SFX)
	# ---------------------------------------------------------
	var top_panel: PanelContainer = _make_panel(Color("#1E293B"), Color("#334155"), 2, 10)
	main_vbox.add_child(top_panel)

	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_vbox)

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 20)
	top_vbox.add_child(status_row)

	lbl_day = _make_label(22, Color("#F8FAFC"))
	lbl_budget = _make_label(22, Color("#4ADE80"))
	lbl_rep = _make_label(22, Color("#F87171"))
	lbl_stamps = _make_label(22, Color("#FBBF24"))
	status_row.add_child(_make_icon_stat("day", lbl_day, Color("#F8FAFC")))
	status_row.add_child(_make_icon_stat("budget", lbl_budget, Color("#4ADE80")))
	status_row.add_child(_make_icon_stat("rep", lbl_rep, Color("#F87171")))
	status_row.add_child(_make_icon_stat("stamp", lbl_stamps, Color("#FBBF24")))

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(spacer)

	for loc_pair: Array in [["中", "zh_CN"], ["EN", "en"], ["日", "ja"]]:
		var lb: Button = Button.new()
		lb.text = String(loc_pair[0])
		lb.custom_minimum_size = Vector2(48, 36)
		var loc_code: String = String(loc_pair[1])
		lb.pressed.connect(func() -> void: _set_language(loc_code))
		status_row.add_child(lb)

	btn_mute = Button.new()
	btn_mute.custom_minimum_size = Vector2(88, 36)
	btn_mute.pressed.connect(_on_mute_pressed)
	status_row.add_child(btn_mute)

	btn_guide = Button.new()
	btn_guide.custom_minimum_size = Vector2(102, 36)
	btn_guide.pressed.connect(_on_open_tutorial)
	status_row.add_child(btn_guide)

	btn_save = Button.new()
	btn_save.custom_minimum_size = Vector2(72, 36)
	btn_save.pressed.connect(_on_save_pressed)
	status_row.add_child(btn_save)

	btn_load = Button.new()
	btn_load.custom_minimum_size = Vector2(72, 36)
	btn_load.pressed.connect(_on_load_pressed)
	status_row.add_child(btn_load)

	var rule_strip: PanelContainer = _make_panel(Color("#292524"), Color("#D97706"), 2, 6)
	top_vbox.add_child(rule_strip)
	lbl_rules = _make_label(19, Color("#FDE68A"))
	lbl_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_strip.add_child(lbl_rules)

	# ---------------------------------------------------------
	# ZONE 2: MIDDLE SPLIT (Left: 3 Shop Cards | Right: Crisis)
	# ---------------------------------------------------------
	var mid_hbox: HBoxContainer = HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.size_flags_stretch_ratio = 1.45
	mid_hbox.add_theme_constant_override("separation", 18)
	main_vbox.add_child(mid_hbox)

	var shop_panel: PanelContainer = _make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	shop_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_panel.size_flags_stretch_ratio = 2.2
	mid_hbox.add_child(shop_panel)

	var shop_vbox: VBoxContainer = VBoxContainer.new()
	shop_vbox.add_theme_constant_override("separation", 12)
	shop_panel.add_child(shop_vbox)

	lbl_shop_header = _make_label(20, Color("#CBD5E1"))
	shop_vbox.add_child(lbl_shop_header)

	shop_cards_box = HBoxContainer.new()
	shop_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_cards_box.add_theme_constant_override("separation", 16)
	shop_vbox.add_child(shop_cards_box)

	var right_panel: PanelContainer = _make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	mid_hbox.add_child(right_panel)

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 12)
	right_panel.add_child(right_vbox)

	lbl_crisis_header = _make_label(20, Color("#FCA5A5"))
	right_vbox.add_child(_make_icon_stat("crisis", lbl_crisis_header, Color("#FCA5A5")))

	var crisis_box: PanelContainer = _make_panel(Color("#3B1418"), Color("#DC2626"), 2, 10)
	crisis_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(crisis_box)

	var cb_vbox: VBoxContainer = VBoxContainer.new()
	cb_vbox.add_theme_constant_override("separation", 8)
	crisis_box.add_child(cb_vbox)

	lbl_crisis_title = _make_label(21, Color("#FEE2E2"))
	lbl_crisis_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_crisis_target = _make_label(26, Color("#FBBF24"))
	lbl_crisis_boss_shield = _make_label(17, Color("#F59E0B"))
	lbl_crisis_boss_shield.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_crisis_desc = _make_label(18, Color("#FECACA"))
	lbl_crisis_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb_vbox.add_child(lbl_crisis_title)
	cb_vbox.add_child(lbl_crisis_target)
	cb_vbox.add_child(lbl_crisis_boss_shield)
	cb_vbox.add_child(lbl_crisis_desc)

	var fb_box: PanelContainer = _make_panel(Color("#0F172A"), Color("#334155"), 1, 8)
	fb_box.custom_minimum_size = Vector2(0, 66)
	right_vbox.add_child(fb_box)
	lbl_feedback = _make_label(16, Color("#E2E8F0"))
	lbl_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb_box.add_child(lbl_feedback)

	btn_reroll = _make_action_button(Color("#2563EB"), 20, 50, "blue")
	var reroll_tex: Texture2D = AssetRegistry.get_hud_icon("reroll")
	if reroll_tex != null:
		btn_reroll.icon = reroll_tex
		btn_reroll.expand_icon = true
	btn_reroll.pressed.connect(_on_reroll_pressed)
	right_vbox.add_child(btn_reroll)

	btn_start_battle = _make_action_button(Color("#DC2626"), 22, 60, "red")
	btn_start_battle.pressed.connect(_on_start_battle_pressed)
	right_vbox.add_child(btn_start_battle)

	# ---------------------------------------------------------
	# ZONE 3: BOTTOM 5-SLOT DUTY QUEUE & 5-SYNERGY BAR
	# ---------------------------------------------------------
	var bot_panel: PanelContainer = _make_panel(Color("#1E293B"), Color("#475569"), 2, 12)
	bot_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_panel.size_flags_stretch_ratio = 0.88
	main_vbox.add_child(bot_panel)

	var bot_vbox: VBoxContainer = VBoxContainer.new()
	bot_vbox.add_theme_constant_override("separation", 10)
	bot_panel.add_child(bot_vbox)

	var bot_header_row: HBoxContainer = HBoxContainer.new()
	bot_header_row.add_theme_constant_override("separation", 18)
	bot_vbox.add_child(bot_header_row)

	lbl_roster_header = _make_label(18, Color("#CBD5E1"))
	lbl_synergies = _make_label(18, Color("#38BDF8"))
	lbl_synergies.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_synergies.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bot_header_row.add_child(lbl_roster_header)
	bot_header_row.add_child(lbl_synergies)

	roster_slots_box = HBoxContainer.new()
	roster_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_slots_box.add_theme_constant_override("separation", 14)
	bot_vbox.add_child(roster_slots_box)

	# ---------------------------------------------------------
	# OVERLAY: BATTLE PLAYBACK / DAY SUMMARY / END SCREEN
	# ---------------------------------------------------------
	overlay_panel = _make_panel(Color("#0B1120"), Color("#F59E0B"), 3, 14)
	overlay_panel.visible = false
	overlay_panel.set_anchors_preset(Control.PRESET_CENTER)
	overlay_panel.offset_left = -480
	overlay_panel.offset_right = 480
	overlay_panel.offset_top = -270
	overlay_panel.offset_bottom = 220
	add_child(overlay_panel)

	var ov_vbox: VBoxContainer = VBoxContainer.new()
	ov_vbox.add_theme_constant_override("separation", 12)
	overlay_panel.add_child(ov_vbox)

	var ov_top: HBoxContainer = HBoxContainer.new()
	ov_top.add_theme_constant_override("separation", 12)
	ov_vbox.add_child(ov_top)

	overlay_title = _make_label(25, Color("#FDE68A"))
	overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov_top.add_child(overlay_title)

	btn_speed = Button.new()
	btn_speed.custom_minimum_size = Vector2(110, 40)
	btn_speed.pressed.connect(_on_toggle_speed)
	ov_top.add_child(btn_speed)

	btn_skip = Button.new()
	btn_skip.custom_minimum_size = Vector2(110, 40)
	btn_skip.pressed.connect(_on_skip_playback)
	ov_top.add_child(btn_skip)

	overlay_score_lbl = _make_label(24, Color("#4ADE80"))
	ov_vbox.add_child(overlay_score_lbl)

	overlay_log = RichTextLabel.new()
	overlay_log.bbcode_enabled = true
	overlay_log.scroll_following = true
	overlay_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_log.add_theme_font_size_override("normal_font_size", 18)
	ov_vbox.add_child(overlay_log)

	btn_overlay_action = _make_action_button(Color("#16A34A"), 22, 54)
	btn_overlay_action.pressed.connect(_on_overlay_action_pressed)
	ov_vbox.add_child(btn_overlay_action)

	# ---------------------------------------------------------
	# 10-SECOND ONBOARDING TUTORIAL OVERLAY
	# ---------------------------------------------------------
	tutorial_backdrop = ColorRect.new()
	tutorial_backdrop.color = Color(0.02, 0.04, 0.09, 0.78)
	tutorial_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	tutorial_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tutorial_backdrop)

	tutorial_panel = _make_panel(Color("#0F172A"), Color("#38BDF8"), 3, 24)
	tutorial_panel.set_anchors_preset(Control.PRESET_CENTER)
	tutorial_panel.offset_left = -520
	tutorial_panel.offset_right = 520
	tutorial_panel.offset_top = -280
	tutorial_panel.offset_bottom = 280
	tutorial_backdrop.add_child(tutorial_panel)

	var tut_vbox: VBoxContainer = VBoxContainer.new()
	tut_vbox.add_theme_constant_override("separation", 18)
	tutorial_panel.add_child(tut_vbox)

	tut_title_lbl = _make_label(28, Color("#38BDF8"))
	tut_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tut_vbox.add_child(tut_title_lbl)

	tut_step1_lbl = _make_label(20, Color("#FDE68A"))
	tut_step1_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_vbox.add_child(tut_step1_lbl)

	tut_step2_lbl = _make_label(20, Color("#BAE6FD"))
	tut_step2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_vbox.add_child(tut_step2_lbl)

	tut_step3_lbl = _make_label(20, Color("#BBF7D0"))
	tut_step3_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_vbox.add_child(tut_step3_lbl)

	var tut_sp: Control = Control.new()
	tut_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tut_vbox.add_child(tut_sp)

	btn_tut_close = _make_action_button(Color("#2563EB"), 22, 58)
	btn_tut_close.pressed.connect(_on_close_tutorial)
	tut_vbox.add_child(btn_tut_close)


func _refresh_all() -> void:
	_refresh_top_bar()
	_refresh_shop()
	_refresh_crisis_panel()
	_refresh_roster()
	_refresh_overlay_state()
	_refresh_tutorial_overlay()


func _refresh_top_bar() -> void:
	lbl_day.text = tr("TOP_DAY").format({"day": state.day, "max_days": state.max_days})
	lbl_budget.text = tr("TOP_BUDGET").format({"val": state.budget})
	lbl_rep.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
	lbl_stamps.text = tr("TOP_STAMPS").format({"val": state.reject_stamps_left, "max": state.reject_stamps_max})
	btn_save.text = tr("BTN_SAVE")
	btn_save.disabled = (state.phase == GameState.Phase.BATTLE_SIMULATION)
	btn_load.text = tr("BTN_LOAD")
	btn_guide.text = tr("BTN_GUIDE")
	btn_mute.text = tr("BTN_MUTE_OFF") if (sfx != null and sfx.muted) else tr("BTN_MUTE_ON")

	if state.active_rules.is_empty():
		lbl_rules.text = tr("TOP_RULES_LABEL") + " " + tr("TOP_NO_RULES")
	else:
		var rule_texts: Array[String] = []
		for i: int in range(state.active_rules.size()):
			var r_key: String = String(state.active_rules[i].get("desc_key", ""))
			rule_texts.append("[%d] %s" % [i + 1, tr(r_key)])
		lbl_rules.text = tr("TOP_RULES_LABEL") + "  " + "   ".join(rule_texts)


func _refresh_shop() -> void:
	lbl_shop_header.text = tr("SHOP_HEADER")
	for child: Node in shop_cards_box.get_children():
		child.queue_free()

	for i: int in range(state.shop_offers.size()):
		var offer: Dictionary = state.shop_offers[i]
		var card: PanelContainer = _build_dossier_card(i, offer)
		shop_cards_box.add_child(card)


func _build_dossier_card(shop_idx: int, offer: Dictionary) -> PanelContainer:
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

	var card: PanelContainer = _make_panel(bg_c, border_c, 4 if (is_gold or clue_field != "") else 2, 12)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	card.add_child(vbox)

	if is_processed:
		var done_lbl: Label = _make_label(24, Color("#94A3B8"))
		done_lbl.text = tr("CARD_SOLD")
		done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		done_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(done_lbl)
		return card

	if clue_field != "":
		var clue_banner: Label = _make_label(15, Color("#DC2626"))
		clue_banner.text = tr("CARD_CLUE_TAG")
		clue_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(clue_banner)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	vbox.add_child(header_row)

	var avatar_box: PanelContainer = _make_panel(Color(String(offer.get("color_hex", "#475569"))), border_c, 2, 8)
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
		var gold_lbl: Label = _make_label(16, Color("#FEF08A"))
		gold_lbl.text = tr("CARD_HIGH_PAY")
		gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av_vbox.add_child(gold_lbl)

	var name_lbl: Label = _make_label(22, Color("#FFFFFF"))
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
	var f1: Label = _make_label(20, clue_col if clue_field == "badge" else text_col)
	f1.text = ("⚠ " if clue_field == "badge" else "") + "① %s · %s" % [dept_name, String(offer.get("badge_code", ""))]

	var f2: Label = _make_label(20, clue_col if clue_field == "expiry" else text_col)
	f2.text = ("⚠ " if clue_field == "expiry" else "") + "② " + tr("CARD_EXPIRY").format({"val": String(offer.get("expiry_date", ""))})

	var org_text: String = tr(String(offer.get("org_key", "ORG_OFFICIAL")))
	var f3: Label = _make_label(19, clue_col if clue_field == "org" else text_col)
	f3.text = ("⚠ " if clue_field == "org" else "") + "③ %s · $%d" % [org_text, int(offer.get("cost", 3))]
	f3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var power_str: String = tr("CARD_POWER").format({"val": int(offer.get("power", 3))})
	var skill_str: String = tr(String(offer.get("skill_desc_key", "")))
	var f4: Label = _make_label(19, Color("#B45309") if is_gold else Color("#1E3A8A"))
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

	var hire_btn: Button = _make_action_button(Color("#15803D"), 18, 48, "green")
	hire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hire_btn.text = tr("BTN_HIRE").format({"cost": int(offer.get("cost", 3))})
	hire_btn.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE) or (state.budget < int(offer.get("cost", 3)))
	hire_btn.pressed.connect(func() -> void: _on_hire_pressed(shop_idx))
	btn_row.add_child(hire_btn)

	var rej_btn: Button = _make_action_button(Color("#B91C1C"), 18, 48, "red")
	rej_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rej_btn.text = tr("BTN_REJECT")
	rej_btn.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE) or (state.reject_stamps_left <= 0)
	rej_btn.pressed.connect(func() -> void: _on_reject_pressed(shop_idx))
	btn_row.add_child(rej_btn)

	return card


func _refresh_crisis_panel() -> void:
	lbl_crisis_header.text = tr("CRISIS_HEADER")
	var enc: Dictionary = state.current_encounter
	lbl_crisis_title.text = tr(String(enc.get("title_key", "")))
	lbl_crisis_target.text = tr("CRISIS_TARGET").format({"val": int(enc.get("target_score", 12))})
	var boss_sh: int = int(enc.get("boss_rule_shields", 0))
	lbl_crisis_boss_shield.visible = boss_sh > 0
	if boss_sh > 0:
		lbl_crisis_boss_shield.text = tr("CRISIS_BOSS_SHIELD").format({"val": boss_sh})
	lbl_crisis_desc.text = tr(String(enc.get("desc_key", "")))

	lbl_feedback.text = feedback_message
	lbl_feedback.add_theme_color_override("font_color", feedback_color)

	btn_reroll.text = tr("BTN_REROLL").format({"cost": GameState.REROLL_COST})
	btn_reroll.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE) or (state.budget < GameState.REROLL_COST)

	btn_start_battle.text = tr("BTN_START_BATTLE")
	btn_start_battle.disabled = (state.phase != GameState.Phase.SHOP_AND_ARRANGE)


func _refresh_roster() -> void:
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

		var slot_p: RosterSlotCard = _make_roster_slot(bg_c, border_c, 4 if (is_selected or is_hl or is_revealed) else 2, 10)
		slot_p.slot_index = i
		slot_p.can_drag = (state.phase == GameState.Phase.SHOP_AND_ARRANGE) and (not u.is_empty())
		slot_p.drag_preview_text = tr(String(u.get("name_key", ""))) if not u.is_empty() else ""
		slot_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_p.slot_clicked.connect(_on_slot_clicked)
		slot_p.slot_swapped.connect(_on_slot_swapped)
		slot_panels.append(slot_p)
		roster_slots_box.add_child(slot_p)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 5)
		slot_p.add_child(sv)

		if u.is_empty():
			var empty_lbl: Label = _make_label(18, Color("#64748B"))
			empty_lbl.text = tr("SLOT_EMPTY").format({"idx": i + 1})
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sv.add_child(empty_lbl)
		else:
			var dept_lbl: Label = _make_label(15, Color("#CBD5E1"))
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

			var n_lbl: Label = _make_label(19, Color("#FFFFFF"))
			n_lbl.text = "%s (%s)" % [
				tr(String(u.get("name_key", ""))),
				tr("CARD_POWER").format({"val": int(u.get("power", 3))})
			]
			n_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(n_lbl)

			var sk_lbl: Label = _make_label(15, Color("#BAE6FD"))
			sk_lbl.text = tr(String(u.get("skill_desc_key", "")))
			sk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(sk_lbl)

			if coffee_val > 0:
				var cof_lbl: Label = _make_label(14, Color("#FDE68A"))
				cof_lbl.text = tr("SLOT_COFFEE_BADGE").format({"val": coffee_val})
				sv.add_child(cof_lbl)

			if is_selected:
				var sel_lbl: Label = _make_label(14, Color("#38BDF8"))
				sel_lbl.text = tr("SLOT_SELECTED")
				sv.add_child(sel_lbl)

			var sp_bot: Control = Control.new()
			sp_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sv.add_child(sp_bot)

			if is_revealed:
				var rev_lbl: Label = _make_label(15, Color("#FCA5A5"))
				rev_lbl.text = tr("SLOT_REVEALED_BADGE")
				sv.add_child(rev_lbl)

			if state.phase == GameState.Phase.SHOP_AND_ARRANGE:
				var fire_btn: Button = _make_action_button(
					Color("#DC2626") if is_revealed else Color("#475569"),
					14,
					30
				)
				fire_btn.text = tr("BTN_FIRE_IMPOSTOR")
				fire_btn.pressed.connect(func() -> void: _on_fire_pressed(i))
				sv.add_child(fire_btn)


func _refresh_overlay_state() -> void:
	btn_speed.text = tr("BTN_SPEED_2X") if playback_fast else tr("BTN_SPEED_1X")
	btn_skip.text = tr("BTN_SKIP")

	match state.phase:
		GameState.Phase.SHOP_AND_ARRANGE:
			overlay_panel.visible = false
		GameState.Phase.BATTLE_SIMULATION:
			overlay_panel.visible = true
			overlay_title.text = tr("BATTLE_LOG_TITLE")
			btn_speed.visible = true
			btn_skip.visible = true
			btn_overlay_action.visible = false
		GameState.Phase.DAY_SUMMARY:
			overlay_panel.visible = true
			btn_speed.visible = false
			btn_skip.visible = false
			btn_overlay_action.visible = true
			var vic: bool = bool(state.last_battle_result.get("victory", false))
			var is_boss_retry: bool = (state.day >= state.max_days) and (not vic)
			if vic:
				overlay_title.text = tr("SUMMARY_PASS")
			elif is_boss_retry:
				overlay_title.text = tr("SUMMARY_RETRY_BOSS")
			else:
				overlay_title.text = tr("SUMMARY_FAIL")
			overlay_score_lbl.text = tr("SUMMARY_SCORE").format({
				"score": int(state.last_battle_result.get("final_score", 0)),
				"target": int(state.last_battle_result.get("target_score", 0))
			})
			btn_overlay_action.text = tr("BTN_RETRY_BOSS") if is_boss_retry else tr("BTN_NEXT_DAY")
		GameState.Phase.VICTORY:
			overlay_panel.visible = true
			btn_speed.visible = false
			btn_skip.visible = false
			btn_overlay_action.visible = true
			overlay_title.text = tr("END_VICTORY")
			overlay_score_lbl.text = tr("SUMMARY_SCORE").format({
				"score": int(state.last_battle_result.get("final_score", 0)),
				"target": int(state.last_battle_result.get("target_score", 0))
			})
			btn_overlay_action.text = tr("BTN_RESTART")
		GameState.Phase.GAME_OVER:
			overlay_panel.visible = true
			btn_speed.visible = false
			btn_skip.visible = false
			btn_overlay_action.visible = true
			overlay_title.text = tr("END_GAMEOVER")
			overlay_score_lbl.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
			btn_overlay_action.text = tr("BTN_RESTART")


# ---------------------------------------------------------
# PLAYER ACTIONS
# ---------------------------------------------------------
func _on_hire_pressed(shop_idx: int) -> void:
	var res: Dictionary = state.hire_candidate(shop_idx)
	if bool(res.get("ok", false)):
		sfx.play("hire")
		feedback_message = tr("MSG_HIRED").format({
			"name": tr(String(res.get("name_key", ""))),
			"slot": int(res.get("slot", 0)) + 1
		})
		feedback_color = Color("#4ADE80")
	else:
		sfx.play("stamp_miss")
		feedback_message = tr(String(res.get("msg_key", "")))
		feedback_color = Color("#F87171")
	selected_slot_index = -1
	_refresh_all()


func _on_reject_pressed(shop_idx: int) -> void:
	var res: Dictionary = state.reject_candidate(shop_idx)
	if not bool(res.get("ok", false)):
		sfx.play("stamp_miss")
		feedback_message = tr(String(res.get("msg_key", "")))
		feedback_color = Color("#F87171")
	elif bool(res.get("caught_impostor", false)):
		sfx.play("stamp_hit")
		var reason_labels: Array[String] = []
		for r: Variant in res.get("reasons", []):
			reason_labels.append(tr("REASON_" + String(r)))
		feedback_message = tr("MSG_REJECT_HIT").format({"reasons": ", ".join(reason_labels)})
		feedback_color = Color("#FACC15")
	else:
		sfx.play("stamp_miss")
		feedback_message = tr("MSG_REJECT_MISS")
		feedback_color = Color("#EF4444")
	_refresh_all()


func _on_reroll_pressed() -> void:
	var res: Dictionary = state.reroll_shop()
	if not bool(res.get("ok", false)):
		sfx.play("stamp_miss")
		feedback_message = tr(String(res.get("msg_key", "")))
		feedback_color = Color("#F87171")
	else:
		sfx.play("swap")
		feedback_message = ""
	_refresh_all()


func _on_fire_pressed(slot_idx: int) -> void:
	var res: Dictionary = state.fire_unit(slot_idx)
	if bool(res.get("ok", false)):
		sfx.play("swap")
		feedback_message = tr("MSG_FIRED").format({"name": tr(String(res.get("name_key", "")))})
		feedback_color = Color("#CBD5E1")
	selected_slot_index = -1
	_refresh_all()


func _on_slot_clicked(slot_idx: int) -> void:
	if state.phase != GameState.Phase.SHOP_AND_ARRANGE:
		return
	if selected_slot_index < 0:
		if not state.slots[slot_idx].is_empty():
			selected_slot_index = slot_idx
			sfx.play("swap")
	elif selected_slot_index == slot_idx:
		selected_slot_index = -1
	else:
		state.swap_slots(selected_slot_index, slot_idx)
		selected_slot_index = -1
		sfx.play("swap")
	_refresh_roster()


func _on_slot_swapped(from_idx: int, to_idx: int) -> void:
	if state.phase != GameState.Phase.SHOP_AND_ARRANGE:
		return
	if state.swap_slots(from_idx, to_idx):
		selected_slot_index = -1
		sfx.play("swap")
		_refresh_roster()


func _on_start_battle_pressed() -> void:
	selected_slot_index = -1
	var has_any_unit: bool = false
	for u: Dictionary in state.slots:
		if not u.is_empty():
			has_any_unit = true
			break
	if not has_any_unit and not _empty_board_warned:
		_empty_board_warned = true
		sfx.play("stamp_miss")
		feedback_message = tr("MSG_EMPTY_BOARD_WARN")
		feedback_color = Color("#FBBF24")
		_refresh_crisis_panel()
		return
	_empty_board_warned = false
	var result: Dictionary = state.start_battle_simulation()
	if result.is_empty():
		return

	playback_events.clear()
	for ev_item: Variant in result.get("events", []):
		if ev_item is Dictionary:
			playback_events.append(ev_item as Dictionary)
	playback_index = 0
	playback_timer = 0.0
	playback_current_score = 0
	highlighted_slot = -1
	playback_active = true

	overlay_log.clear()
	overlay_score_lbl.text = tr("BATTLE_SCORE_LINE").format({
		"cur": 0,
		"target": int(result.get("target_score", 0))
	})
	_refresh_all()

	if playback_events.is_empty():
		_finish_playback_now()


func _advance_playback_step() -> void:
	if playback_index >= playback_events.size():
		_finish_playback_now()
		return

	var ev: Dictionary = playback_events[playback_index]
	playback_index += 1
	highlighted_slot = int(ev.get("slot", -1))
	playback_current_score = int(ev.get("score_after", playback_current_score))

	var ev_type: String = String(ev.get("type", ""))
	if ev_type.begins_with("IMPOSTOR_S") or ev_type == "IMPOSTOR_DEFECT" or ev_type == "CRISIS_MEDIA":
		sfx.play("betrayal")
	elif ev_type == "IMPOSTOR_TAMED" or ev_type == "AUDIT_MULT":
		sfx.play("stamp_hit")
	else:
		sfx.play("tick")

	overlay_log.append_text(_format_event_line(ev) + "\n")
	overlay_score_lbl.text = tr("BATTLE_SCORE_LINE").format({
		"cur": playback_current_score,
		"target": int(state.last_battle_result.get("target_score", 0))
	})
	_refresh_roster()

	if highlighted_slot >= 0 and highlighted_slot < slot_panels.size():
		var target_panel: RosterSlotCard = slot_panels[highlighted_slot]
		target_panel.pivot_offset = target_panel.size * 0.5
		var tw: Tween = create_tween()
		tw.tween_property(target_panel, "scale", Vector2(1.05, 1.05), 0.08)
		tw.tween_property(target_panel, "scale", Vector2.ONE, 0.10)

	if playback_index >= playback_events.size():
		_finish_playback_now()


func _on_skip_playback() -> void:
	while playback_index < playback_events.size():
		var ev: Dictionary = playback_events[playback_index]
		playback_index += 1
		overlay_log.append_text(_format_event_line(ev) + "\n")
	_finish_playback_now()


func _finish_playback_now() -> void:
	playback_active = false
	highlighted_slot = -1
	state.finish_battle_playback()
	if bool(state.last_battle_result.get("victory", false)):
		sfx.play("victory")
	else:
		sfx.play("betrayal")
	_refresh_all()


func _on_toggle_speed() -> void:
	playback_fast = not playback_fast
	_refresh_overlay_state()


func _on_overlay_action_pressed() -> void:
	if state.phase == GameState.Phase.DAY_SUMMARY:
		state.advance_to_next_day()
		feedback_message = ""
	elif state.phase == GameState.Phase.VICTORY or state.phase == GameState.Phase.GAME_OVER:
		state.start_new_run(data, 0, 8)
		feedback_message = ""
	_refresh_all()


func _on_save_pressed() -> void:
	if state.save_to_file(SAVE_PATH):
		sfx.play("hire")
		feedback_message = tr("MSG_SAVED")
		feedback_color = Color("#38BDF8")
	_refresh_crisis_panel()


func _on_load_pressed() -> void:
	if state.load_from_file(SAVE_PATH, data):
		sfx.play("hire")
		playback_active = false
		highlighted_slot = -1
		selected_slot_index = -1
		_empty_board_warned = false
		if state.phase == GameState.Phase.BATTLE_SIMULATION:
			state.finish_battle_playback()
		feedback_message = tr("MSG_LOADED")
		feedback_color = Color("#38BDF8")
		_refresh_all()
	else:
		sfx.play("stamp_miss")
		feedback_message = tr("MSG_NO_SAVE")
		feedback_color = Color("#F87171")
		_refresh_crisis_panel()


func _refresh_tutorial_overlay() -> void:
	if tutorial_backdrop == null:
		return
	tutorial_backdrop.visible = _tutorial_visible
	tut_title_lbl.text = tr("TUT_TITLE")
	tut_step1_lbl.text = tr("TUT_STEP_1")
	tut_step2_lbl.text = tr("TUT_STEP_2")
	tut_step3_lbl.text = tr("TUT_STEP_3")
	btn_tut_close.text = tr("TUT_START_BTN")


func _on_open_tutorial() -> void:
	_tutorial_visible = true
	sfx.play("swap")
	_refresh_tutorial_overlay()


func _on_close_tutorial() -> void:
	_tutorial_visible = false
	sfx.play("hire")
	_refresh_tutorial_overlay()


func _on_mute_pressed() -> void:
	if sfx != null:
		sfx.muted = not sfx.muted
	_refresh_top_bar()


func _set_language(locale_code: String) -> void:
	TranslationServer.set_locale(locale_code)
	_refresh_all()


func _format_event_line(ev: Dictionary) -> String:
	var t: String = String(ev.get("type", ""))
	var slot_num: int = int(ev.get("slot", -1)) + 1
	var target_num: int = int(ev.get("target_slot", -1)) + 1
	var name_txt: String = tr(String(ev.get("name_key", "")))
	var val: int = int(ev.get("value", 0))
	match t:
		"OPENING_SHIELD":
			return "[color=#60A5FA]" + tr("EVT_OPENING_SHIELD").format({"slot": slot_num, "val": val}) + "[/color]"
		"UNIT_ACT":
			return "[color=#E2E8F0]" + tr("EVT_UNIT_ACT").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/color]"
		"UNIT_BUDGET":
			return "[color=#4ADE80]" + tr("EVT_UNIT_BUDGET").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/color]"
		"SEC_CHAIN":
			return "[color=#34D399]" + tr("EVT_SEC_CHAIN").format({
				"depth": int(ev.get("chain_depth", 1)),
				"slot": slot_num,
				"name": name_txt,
				"val": val
			}) + "[/color]"
		"PANTRY_COFFEE":
			return "[color=#FBBF24]" + tr("EVT_PANTRY_COFFEE").format({
				"slot": slot_num,
				"name": name_txt,
				"target_slot": target_num,
				"val": val
			}) + "[/color]"
		"PANTRY_TEAM":
			return "[color=#FBBF24]" + tr("EVT_PANTRY_TEAM").format({
				"slot": slot_num,
				"name": name_txt,
				"val": val
			}) + "[/color]"
		"PANTRY_OVERDRIVE":
			return "[color=#F59E0B][b]" + tr("EVT_PANTRY_OVERDRIVE").format({
				"slot": slot_num,
				"name": name_txt,
				"val": val
			}) + "[/b][/color]"
		"ARCHIVE_HANDOFF":
			return "[color=#C084FC]" + tr("EVT_ARCHIVE_HANDOFF").format({
				"depth": int(ev.get("chain_depth", 1)),
				"slot": slot_num,
				"target_slot": target_num,
				"val": val
			}) + "[/color]"
		"BOSS_SHIELD_BLOCK":
			return "[color=#F59E0B][b]" + tr("EVT_BOSS_SHIELD_BLOCK").format({
				"slot": slot_num,
				"name": name_txt,
				"reduced": int(ev.get("reduced_score", 0)),
				"val": val
			}) + "[/b][/color]"
		"IMPOSTOR_TAMED":
			return "[color=#FACC15][b]" + tr("EVT_IMPOSTOR_TAMED").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/b][/color]"
		"IMPOSTOR_STEAL":
			return "[color=#F87171][b]" + tr("EVT_IMPOSTOR_STEAL").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/b][/color]"
		"IMPOSTOR_SABOTAGE":
			return "[color=#F87171][b]" + tr("EVT_IMPOSTOR_SABOTAGE").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/b][/color]"
		"IMPOSTOR_DEFECT":
			return "[color=#F87171][b]" + tr("EVT_IMPOSTOR_DEFECT").format({"slot": slot_num, "name": name_txt, "val": val}) + "[/b][/color]"
		"CRISIS_BLOCKED":
			return "[color=#38BDF8]" + tr("EVT_CRISIS_BLOCKED").format({"slot": slot_num}) + "[/color]"
		"CRISIS_HIT":
			return "[color=#FB923C]" + tr("EVT_CRISIS_HIT").format({"val": val}) + "[/color]"
		"CRISIS_MEDIA":
			return "[color=#EF4444][b]" + tr("EVT_CRISIS_MEDIA").format({"val": val}) + "[/b][/color]"
		"AUDIT_MULT":
			return "[color=#A78BFA][b]" + tr("EVT_AUDIT_MULT").format({
				"mult": "%.2f" % float(ev.get("mult", 1.0)),
				"score": val
			}) + "[/b][/color]"
		"CIRCUIT_BREAKER":
			return "[color=#F59E0B][b]" + tr("EVT_CIRCUIT_BREAKER") + "[/b][/color]"
		_:
			return str(ev)


# ---------------------------------------------------------
# WHITEBOX UI STYLE HELPERS
# ---------------------------------------------------------
func _make_panel(bg_color: Color, border_color: Color, border_w: int, pad: int) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	_style_panel(p, bg_color, border_color, border_w, pad)
	return p


func _make_roster_slot(bg_color: Color, border_color: Color, border_w: int, pad: int) -> RosterSlotCard:
	var p: RosterSlotCard = RosterSlotCard.new()
	_style_panel(p, bg_color, border_color, border_w, pad)
	return p


func _style_panel(p: PanelContainer, bg_color: Color, border_color: Color, border_w: int, pad: int) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	p.add_theme_stylebox_override("panel", sb)


func _make_label(font_size: int, font_color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", font_color)
	return l


func _make_icon_stat(icon_key: String, lbl: Label, tint: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var tex: Texture2D = AssetRegistry.get_hud_icon(icon_key)
	if tex != null:
		var tr_node: TextureRect = TextureRect.new()
		tr_node.texture = tex
		tr_node.custom_minimum_size = Vector2(26, 26)
		tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_node.modulate = tint
		hb.add_child(tr_node)
	hb.add_child(lbl)
	return hb


func _make_action_button(bg_color: Color, font_size: int, min_h: int, tex_key: String = "") -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("#FFFFFF"))
	var btn_tex: Texture2D = AssetRegistry.get_button_texture(tex_key) if tex_key != "" else null
	if btn_tex != null:
		var sbt: StyleBoxTexture = StyleBoxTexture.new()
		sbt.texture = btn_tex
		sbt.texture_margin_left = 10
		sbt.texture_margin_right = 10
		sbt.texture_margin_top = 8
		sbt.texture_margin_bottom = 12
		sbt.content_margin_left = 10
		sbt.content_margin_right = 10
		sbt.modulate_color = Color(0.92, 0.92, 0.92, 1.0)
		b.add_theme_stylebox_override("normal", sbt)
		var sbt_h: StyleBoxTexture = sbt.duplicate() as StyleBoxTexture
		sbt_h.modulate_color = Color(1.08, 1.08, 1.08, 1.0)
		b.add_theme_stylebox_override("hover", sbt_h)
		var sbt_d: StyleBoxTexture = sbt.duplicate() as StyleBoxTexture
		sbt_d.modulate_color = Color(0.45, 0.45, 0.45, 0.8)
		b.add_theme_stylebox_override("disabled", sbt_d)
		return b
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg_color.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb_h)
	var sb_d: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color("#475569")
	b.add_theme_stylebox_override("disabled", sb_d)
	return b
