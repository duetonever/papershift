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
var btn_guide: Button = null
var btn_save: Button = null
var btn_load: Button = null

var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#334155"), 2, 10)

	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 8)
	add_child(top_vbox)

	status_row = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 20)
	top_vbox.add_child(status_row)

	lbl_day = UiStyleHelper.make_label(22, Color("#F8FAFC"))
	lbl_budget = UiStyleHelper.make_label(22, Color("#4ADE80"))
	lbl_rep = UiStyleHelper.make_label(22, Color("#F87171"))
	lbl_stamps = UiStyleHelper.make_label(22, Color("#FBBF24"))
	status_row.add_child(UiStyleHelper.make_icon_stat("day", lbl_day, Color("#F8FAFC")))
	status_row.add_child(UiStyleHelper.make_icon_stat("budget", lbl_budget, Color("#4ADE80")))
	status_row.add_child(UiStyleHelper.make_icon_stat("rep", lbl_rep, Color("#F87171")))
	status_row.add_child(UiStyleHelper.make_icon_stat("stamp", lbl_stamps, Color("#FBBF24")))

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

	var rule_strip: PanelContainer = UiStyleHelper.make_panel(Color("#292524"), Color("#D97706"), 2, 6)
	top_vbox.add_child(rule_strip)
	lbl_rules = UiStyleHelper.make_label(19, Color("#FDE68A"))
	lbl_rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_strip.add_child(lbl_rules)


func get_status_row() -> HBoxContainer:
	_ensure_built()
	return status_row


func refresh(state: GameState, is_muted: bool) -> void:
	_ensure_built()
	lbl_day.text = tr("TOP_DAY").format({"day": state.day, "max_days": state.max_days})
	lbl_budget.text = tr("TOP_BUDGET").format({"val": state.budget})
	lbl_rep.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
	lbl_stamps.text = tr("TOP_STAMPS").format({"val": state.reject_stamps_left, "max": state.reject_stamps_max})
	btn_save.text = tr("BTN_SAVE")
	btn_save.disabled = (state.phase == GameState.Phase.BATTLE_SIMULATION)
	btn_load.text = tr("BTN_LOAD")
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
