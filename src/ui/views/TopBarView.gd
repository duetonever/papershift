class_name TopBarView
extends PanelContainer

signal language_selected(locale_code: String)
signal mute_toggled()
signal guide_requested()
signal save_requested()
signal load_requested()

var status_row: HBoxContainer = null
var lbl_day: Label = null
var lbl_budget: Label = null
var lbl_rep: Label = null
var lbl_stamps: Label = null
var lbl_rules: Label = null
var btn_mute: Button = null
var btn_codex: Button = null
var btn_guide: Button = null
var btn_save: Button = null
var btn_load: Button = null
var codex_popup: SynergyTooltip = null

var _day_stat_box: HBoxContainer = null
var _budget_stat_box: HBoxContainer = null
var _rep_stat_box: HBoxContainer = null
var _stamp_stat_box: HBoxContainer = null
var _rule_strip: PanelContainer = null
var _codex_layer: CanvasLayer = null
var _codex_backdrop: ColorRect = null
var _codex_visible: bool = false
var _last_state: GameState = null
var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _unhandled_input(event: InputEvent) -> void:
	if _codex_visible and event.is_action_pressed("ui_cancel"):
		set_codex_visible(false)
		get_viewport().set_input_as_handled()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#334155"), 2, 10)

	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	add_child(top_vbox)

	status_row = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 14)
	top_vbox.add_child(status_row)

	lbl_day = UiStyleHelper.make_label(22, Color("#F8FAFC"))
	lbl_budget = UiStyleHelper.make_label(22, Color("#4ADE80"))
	lbl_rep = UiStyleHelper.make_label(22, Color("#F87171"))
	lbl_stamps = UiStyleHelper.make_label(22, Color("#FBBF24"))
	lbl_day.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_budget.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_rep.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl_stamps.mouse_filter = Control.MOUSE_FILTER_PASS

	_day_stat_box = UiStyleHelper.make_icon_stat("day", lbl_day, Color("#F8FAFC"))
	_budget_stat_box = UiStyleHelper.make_icon_stat("budget", lbl_budget, Color("#4ADE80"))
	_rep_stat_box = UiStyleHelper.make_icon_stat("rep", lbl_rep, Color("#F87171"))
	_stamp_stat_box = UiStyleHelper.make_icon_stat("stamp", lbl_stamps, Color("#FBBF24"))
	_day_stat_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_budget_stat_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_rep_stat_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_stamp_stat_box.mouse_filter = Control.MOUSE_FILTER_PASS
	status_row.add_child(_day_stat_box)
	status_row.add_child(_budget_stat_box)
	status_row.add_child(_rep_stat_box)
	status_row.add_child(_stamp_stat_box)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(spacer)

	for loc_pair: Array in [["中", "zh_CN"], ["EN", "en"], ["日", "ja"]]:
		var lb: Button = Button.new()
		lb.text = String(loc_pair[0])
		lb.custom_minimum_size = Vector2(48, 36)
		var loc_code: String = String(loc_pair[1])
		lb.pressed.connect(func() -> void: language_selected.emit(loc_code))
		status_row.add_child(lb)

	btn_mute = Button.new()
	btn_mute.custom_minimum_size = Vector2(88, 36)
	btn_mute.pressed.connect(func() -> void: mute_toggled.emit())
	status_row.add_child(btn_mute)

	btn_codex = Button.new()
	btn_codex.name = "BtnCodex"
	btn_codex.custom_minimum_size = Vector2(96, 36)
	btn_codex.pressed.connect(toggle_codex)
	status_row.add_child(btn_codex)

	btn_guide = Button.new()
	btn_guide.custom_minimum_size = Vector2(102, 36)
	btn_guide.pressed.connect(func() -> void: guide_requested.emit())
	status_row.add_child(btn_guide)

	btn_save = Button.new()
	btn_save.custom_minimum_size = Vector2(72, 36)
	btn_save.pressed.connect(func() -> void: save_requested.emit())
	status_row.add_child(btn_save)

	btn_load = Button.new()
	btn_load.custom_minimum_size = Vector2(72, 36)
	btn_load.pressed.connect(func() -> void: load_requested.emit())
	status_row.add_child(btn_load)

	_rule_strip = UiStyleHelper.make_panel(Color("#292524"), Color("#D97706"), 2, 6)
	_rule_strip.mouse_filter = Control.MOUSE_FILTER_PASS
	top_vbox.add_child(_rule_strip)
	lbl_rules = UiStyleHelper.make_label(19, Color("#FDE68A"))
	lbl_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_rules.mouse_filter = Control.MOUSE_FILTER_PASS
	_rule_strip.add_child(lbl_rules)

	# Isolated CanvasLayer for Directive Quick-Reference Popup (zero layout impact; never blocks 2D gameplay when closed)
	_codex_layer = CanvasLayer.new()
	_codex_layer.name = "CodexOverlayLayer"
	_codex_layer.layer = 15
	_codex_layer.visible = false
	add_child(_codex_layer)

	_codex_backdrop = ColorRect.new()
	_codex_backdrop.color = Color(0.02, 0.04, 0.09, 0.55)
	_codex_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_backdrop.visible = false
	_codex_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_codex_backdrop.gui_input.connect(_on_codex_backdrop_input)
	_codex_layer.add_child(_codex_backdrop)

	codex_popup = SynergyTooltip.new()
	codex_popup.name = "CodexPopup"
	codex_popup.build_codex_popup()
	codex_popup.set_anchors_preset(Control.PRESET_CENTER)
	codex_popup.offset_left = -380
	codex_popup.offset_right = 380
	codex_popup.offset_top = -250
	codex_popup.offset_bottom = 250
	codex_popup.visible = false
	codex_popup.close_requested.connect(func() -> void: set_codex_visible(false))
	_codex_backdrop.add_child(codex_popup)


func _on_codex_backdrop_input(ev: InputEvent) -> void:
	if not _codex_visible:
		return
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			set_codex_visible(false)


func toggle_codex() -> void:
	set_codex_visible(not _codex_visible)


func set_codex_visible(is_visible: bool) -> void:
	_ensure_built()
	_codex_visible = is_visible
	if _codex_visible and _last_state != null:
		codex_popup.refresh_codex(_last_state)
	_codex_layer.visible = _codex_visible
	_codex_backdrop.visible = _codex_visible
	_codex_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP if _codex_visible else Control.MOUSE_FILTER_IGNORE
	codex_popup.visible = _codex_visible


func is_codex_visible() -> bool:
	return _codex_visible


func get_status_row() -> HBoxContainer:
	_ensure_built()
	return status_row


func refresh(state: GameState, is_muted: bool) -> void:
	_ensure_built()
	_last_state = state
	lbl_day.text = tr("TOP_DAY").format({"day": state.day, "max_days": state.max_days})
	lbl_budget.text = tr("TOP_BUDGET").format({"val": state.budget})
	lbl_rep.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
	lbl_stamps.text = tr("TOP_STAMPS").format({"val": state.reject_stamps_left, "max": state.reject_stamps_max})

	var day_tip: String = tr("TIP_TOP_DAY")
	var budget_tip: String = tr("TIP_TOP_BUDGET")
	var rep_tip: String = tr("TIP_TOP_REP")
	var stamps_tip: String = tr("TIP_TOP_STAMPS")
	var rules_tip: String = tr("TIP_TOP_RULES")
	lbl_day.tooltip_text = day_tip
	_day_stat_box.tooltip_text = day_tip
	lbl_budget.tooltip_text = budget_tip
	_budget_stat_box.tooltip_text = budget_tip
	lbl_rep.tooltip_text = rep_tip
	_rep_stat_box.tooltip_text = rep_tip
	lbl_stamps.tooltip_text = stamps_tip
	_stamp_stat_box.tooltip_text = stamps_tip
	lbl_rules.tooltip_text = rules_tip
	_rule_strip.tooltip_text = rules_tip

	btn_save.text = tr("BTN_SAVE")
	btn_save.disabled = (state.phase == GameState.Phase.BATTLE_SIMULATION)
	btn_load.text = tr("BTN_LOAD")
	btn_codex.text = tr("TIP_CODEX_BTN")
	btn_codex.tooltip_text = tr("TIP_CODEX_BTN_DESC")
	btn_guide.text = tr("BTN_GUIDE")
	btn_mute.text = tr("BTN_MUTE_OFF") if is_muted else tr("BTN_MUTE_ON")

	if state.active_rules.is_empty():
		lbl_rules.text = tr("TOP_RULES_LABEL") + " " + tr("TOP_NO_RULES")
	else:
		var rule_texts: Array[String] = []
		for i: int in range(state.active_rules.size()):
			var r_key: String = String(state.active_rules[i].get("desc_key", ""))
			rule_texts.append("[%d] %s" % [i + 1, tr(r_key)])
		lbl_rules.text = tr("TOP_RULES_LABEL") + "  " + "   ".join(rule_texts)

	if state.phase == GameState.Phase.BATTLE_SIMULATION and _codex_visible:
		set_codex_visible(false)
	codex_popup.refresh_codex(state)
