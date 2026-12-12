class_name CrisisPanelView
extends PanelContainer

signal reroll_requested()
signal start_battle_requested()

var lbl_crisis_header: Label = null
var lbl_crisis_title: Label = null
var lbl_crisis_target: Label = null
var lbl_crisis_boss_shield: Label = null
var lbl_crisis_desc: Label = null
var lbl_feedback: Label = null
var btn_reroll: Button = null
var btn_start_battle: Button = null
var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	UiStyleHelper.style_panel(self, Color("#1E293B"), Color("#475569"), 2, 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.0

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 12)
	add_child(right_vbox)

	lbl_crisis_header = UiStyleHelper.make_label(20, Color("#FCA5A5"))
	right_vbox.add_child(UiStyleHelper.make_icon_stat("crisis", lbl_crisis_header, Color("#FCA5A5")))

	var crisis_box: PanelContainer = UiStyleHelper.make_panel(Color("#3B1418"), Color("#DC2626"), 2, 10)
	crisis_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(crisis_box)

	var cb_vbox: VBoxContainer = VBoxContainer.new()
	cb_vbox.add_theme_constant_override("separation", 8)
	crisis_box.add_child(cb_vbox)

	lbl_crisis_title = UiStyleHelper.make_label(21, Color("#FEE2E2"))
	lbl_crisis_target = UiStyleHelper.make_label(26, Color("#FBBF24"))
	lbl_crisis_boss_shield = UiStyleHelper.make_label(17, Color("#F59E0B"))
	lbl_crisis_desc = UiStyleHelper.make_label(18, Color("#FECACA"))
	for lbl: Label in [lbl_crisis_title, lbl_crisis_target, lbl_crisis_boss_shield, lbl_crisis_desc]:
		if lbl != lbl_crisis_target:
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb_vbox.add_child(lbl)

	var fb_box: PanelContainer = UiStyleHelper.make_panel(Color("#0F172A"), Color("#334155"), 1, 8)
	fb_box.custom_minimum_size = Vector2(0, 66)
	right_vbox.add_child(fb_box)
	lbl_feedback = UiStyleHelper.make_label(16, Color("#E2E8F0"))
	lbl_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fb_box.add_child(lbl_feedback)

	btn_reroll = UiStyleHelper.make_action_button(Color("#2563EB"), 20, 50, "blue")
	var reroll_tex: Texture2D = AssetRegistry.get_hud_icon("reroll")
	if reroll_tex != null:
		btn_reroll.icon = reroll_tex
		btn_reroll.expand_icon = true
	btn_reroll.pressed.connect(func() -> void: reroll_requested.emit())
	right_vbox.add_child(btn_reroll)

	btn_start_battle = UiStyleHelper.make_action_button(Color("#DC2626"), 22, 60, "red")
	btn_start_battle.pressed.connect(func() -> void: start_battle_requested.emit())
	right_vbox.add_child(btn_start_battle)


func refresh(state: GameState, feedback_message: String, feedback_color: Color) -> void:
	_ensure_built()
	var enc: Dictionary = state.current_encounter
	lbl_crisis_header.text = tr("CRISIS_HEADER")
	lbl_crisis_title.text = tr(String(enc.get("title_key", "")))
	lbl_crisis_target.text = tr("CRISIS_TARGET").format({"val": int(enc.get("target_score", 12))})
	var boss_sh: int = int(enc.get("boss_rule_shields", 0))
	lbl_crisis_boss_shield.visible = boss_sh > 0
	if boss_sh > 0:
		lbl_crisis_boss_shield.text = tr("CRISIS_BOSS_SHIELD").format({"val": boss_sh})
	var desc_text: String = tr(String(enc.get("desc_key", "")))
	var detail_key: String = String(enc.get("detail_key", ""))
	if detail_key != "":
		desc_text += "\n" + tr(detail_key).format({"val": int(enc.get("interference_value", 0))})
	lbl_crisis_desc.text = desc_text
	lbl_feedback.text = feedback_message
	lbl_feedback.add_theme_color_override("font_color", feedback_color)
	var can_act: bool = state.phase == GameState.Phase.SHOP_AND_ARRANGE
	btn_reroll.text = tr("BTN_REROLL").format({"cost": GameState.REROLL_COST})
	btn_reroll.tooltip_text = tr("TIP_KEY_REROLL")
	btn_reroll.disabled = (not can_act) or (state.budget < GameState.REROLL_COST)
	btn_start_battle.text = tr("BTN_START_BATTLE")
	btn_start_battle.tooltip_text = tr("TIP_KEY_BATTLE")
	btn_start_battle.disabled = not can_act
