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
	_day_stat_box = _add_stat("day", lbl_day, Color("#F8FAFC"))
	_budget_stat_box = _add_stat("budget", lbl_budget, Color("#4ADE80"))
	_rep_stat_box = _add_stat("rep", lbl_rep, Color("#F87171"))
	_stamp_stat_box = _add_stat("stamp", lbl_stamps, Color("#FBBF24"))

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(spacer)

	for loc_pair: Array in [["中", "zh_CN"], ["EN", "en"], ["日", "ja"]]:
		var loc_code: String = String(loc_pair[1])
		var lb: Button = _add_bar_btn(48, func() -> void: language_selected.emit(loc_code))
		lb.text = String(loc_pair[0])

	btn_mute = _add_bar_btn(88, func() -> void: mute_toggled.emit())
	btn_codex = _add_bar_btn(96, toggle_codex, "BtnCodex")
	btn_guide = _add_bar_btn(102, func() -> void: guide_requested.emit())
	btn_save = _add_bar_btn(72, func() -> void: save_requested.emit())
	btn_load = _add_bar_btn(72, func() -> void: load_requested.emit())

	_rule_strip = UiStyleHelper.make_panel(Color("#292524"), Color("#D97706"), 2, 6)
	_rule_strip.mouse_filter = Control.MOUSE_FILTER_PASS
	top_vbox.add_child(_rule_strip)
	lbl_rules = UiStyleHelper.make_label(19, Color("#FDE68A"))
	lbl_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_rules.mouse_filter = Control.MOUSE_FILTER_PASS
	_rule_strip.add_child(lbl_rules)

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


func _add_stat(icon_key: String, lbl: Label, tint: Color) -> HBoxContainer:
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	var box: HBoxContainer = UiStyleHelper.make_icon_stat(icon_key, lbl, tint)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	status_row.add_child(box)
	return box


func _add_bar_btn(min_w: int, cb: Callable, node_name: String = "") -> Button:
	var btn: Button = Button.new()
	if node_name != "":
		btn.name = node_name
	btn.custom_minimum_size = Vector2(min_w, 36)
	btn.pressed.connect(cb)
	status_row.add_child(btn)
	return btn


func _on_codex_backdrop_input(ev: InputEvent) -> void:
	if _codex_visible and ev is InputEventMouseButton:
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
	if state.day >= MetaProfile.ENDLESS_START_DAY:
		lbl_day.text = tr("TOP_DAY_ENDLESS").format({"day": state.day})
	else:
		lbl_day.text = tr("TOP_DAY").format({"day": state.day, "max_days": state.max_days})
	lbl_budget.text = tr("TOP_BUDGET").format({"val": state.budget})
	lbl_rep.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
	lbl_stamps.text = tr("TOP_STAMPS").format({"val": state.reject_stamps_left, "max": state.reject_stamps_max})

	for pair: Array in [
		[lbl_day, _day_stat_box, "TIP_TOP_DAY"],
		[lbl_budget, _budget_stat_box, "TIP_TOP_BUDGET"],
		[lbl_rep, _rep_stat_box, "TIP_TOP_REP"],
		[lbl_stamps, _stamp_stat_box, "TIP_TOP_STAMPS"],
		[lbl_rules, _rule_strip, "TIP_TOP_RULES"],
	]:
		var tip: String = tr(String(pair[2]))
		(pair[0] as Control).tooltip_text = tip
		(pair[1] as Control).tooltip_text = tip

	var day_tip: String = tr("TIP_TOP_DAY_ENDLESS") if state.day >= MetaProfile.ENDLESS_START_DAY else tr("TIP_TOP_DAY")
	day_tip += "\n" + tr("TIP_RUN_SEED").format({"seed": state.run_seed})
	lbl_day.tooltip_text = day_tip
	_day_stat_box.tooltip_text = day_tip

	btn_save.text = tr("BTN_SAVE")
	btn_save.tooltip_text = tr("TIP_KEY_SAVE")
	btn_load.tooltip_text = tr("TIP_KEY_LOAD")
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
			rule_texts.append("[%d] %s" % [i + 1, tr(String(state.active_rules[i].get("desc_key", "")))])
		lbl_rules.text = tr("TOP_RULES_LABEL") + "  " + "   ".join(rule_texts)

	if state.phase == GameState.Phase.BATTLE_SIMULATION and _codex_visible:
		set_codex_visible(false)
	codex_popup.refresh_codex(state)
