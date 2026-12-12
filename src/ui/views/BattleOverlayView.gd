class_name BattleOverlayView
extends Control

signal playback_step(ev: Dictionary, current_score: int)
signal playback_finished()
signal overlay_action_requested()
signal endless_requested()
signal tutorial_toggled(is_visible: bool)

const STEP_DURATION_NORMAL: float = 0.4
const STEP_DURATION_FAST: float = 0.2
const EVT_STYLES: Dictionary = {
	"OPENING_SHIELD": ["#60A5FA", false, "EVT_OPENING_SHIELD"],
	"UNIT_ACT": ["#E2E8F0", false, "EVT_UNIT_ACT"],
	"UNIT_BUDGET": ["#4ADE80", false, "EVT_UNIT_BUDGET"],
	"SEC_CHAIN": ["#34D399", false, "EVT_SEC_CHAIN"],
	"PANTRY_COFFEE": ["#FBBF24", false, "EVT_PANTRY_COFFEE"],
	"PANTRY_TEAM": ["#FBBF24", false, "EVT_PANTRY_TEAM"],
	"PANTRY_OVERDRIVE": ["#F59E0B", true, "EVT_PANTRY_OVERDRIVE"],
	"ARCHIVE_HANDOFF": ["#C084FC", false, "EVT_ARCHIVE_HANDOFF"],
	"BOSS_SHIELD_BLOCK": ["#F59E0B", true, "EVT_BOSS_SHIELD_BLOCK"],
	"IMPOSTOR_TAMED": ["#FACC15", true, "EVT_IMPOSTOR_TAMED"],
	"IMPOSTOR_STEAL": ["#F87171", true, "EVT_IMPOSTOR_STEAL"],
	"IMPOSTOR_SABOTAGE": ["#F87171", true, "EVT_IMPOSTOR_SABOTAGE"],
	"IMPOSTOR_DEFECT": ["#F87171", true, "EVT_IMPOSTOR_DEFECT"],
	"CRISIS_BLOCKED": ["#38BDF8", false, "EVT_CRISIS_BLOCKED"],
	"CRISIS_HIT": ["#FB923C", false, "EVT_CRISIS_HIT"],
	"CRISIS_MEDIA": ["#EF4444", true, "EVT_CRISIS_MEDIA"],
	"AUDIT_MULT": ["#A78BFA", true, "EVT_AUDIT_MULT"],
	"CIRCUIT_BREAKER": ["#F59E0B", true, "EVT_CIRCUIT_BREAKER"],
}

var playback_events: Array[Dictionary] = []
var playback_index: int = 0
var playback_timer: float = 0.0
var playback_fast: bool = false
var playback_active: bool = false
var playback_current_score: int = 0
var playback_target_score: int = 0
var tutorial_visible: bool = true

var overlay_panel: PanelContainer = null
var overlay_title: Label = null
var overlay_score_lbl: Label = null
var overlay_log: RichTextLabel = null
var btn_speed: Button = null
var btn_skip: Button = null
var btn_overlay_action: Button = null
var btn_endless: Button = null
var action_row: HBoxContainer = null

var tutorial_backdrop: ColorRect = null
var tutorial_panel: PanelContainer = null
var tut_title_lbl: Label = null
var tut_step1_lbl: Label = null
var tut_step2_lbl: Label = null
var tut_step3_lbl: Label = null
var btn_tut_close: Button = null

var _built: bool = false
var _score_pop_tween: Tween = null


func _ready() -> void:
	_ensure_built()


func _exit_tree() -> void:
	_kill_score_pop_tween()


func _process(delta: float) -> void:
	if not playback_active: return
	playback_timer += delta
	if playback_timer >= (STEP_DURATION_FAST if playback_fast else STEP_DURATION_NORMAL):
		playback_timer = 0.0
		_advance_step()


func _ensure_built() -> void:
	if _built: return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay_panel = UiStyleHelper.make_panel(Color("#0B1120"), Color("#F59E0B"), 3, 14)
	overlay_panel.visible = false
	_center_control(overlay_panel, 480, -270, 220)
	add_child(overlay_panel)

	var ov_vbox: VBoxContainer = VBoxContainer.new()
	ov_vbox.add_theme_constant_override("separation", 12)
	overlay_panel.add_child(ov_vbox)

	var ov_top: HBoxContainer = HBoxContainer.new()
	ov_top.add_theme_constant_override("separation", 12)
	ov_vbox.add_child(ov_top)

	overlay_title = UiStyleHelper.make_label(25, Color("#FDE68A"))
	overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov_top.add_child(overlay_title)

	btn_speed = Button.new(); btn_speed.custom_minimum_size = Vector2(110, 40); btn_speed.pressed.connect(toggle_speed); ov_top.add_child(btn_speed)
	btn_skip = Button.new(); btn_skip.custom_minimum_size = Vector2(110, 40); btn_skip.pressed.connect(skip_playback); ov_top.add_child(btn_skip)

	overlay_score_lbl = UiStyleHelper.make_label(24, Color("#4ADE80"))
	ov_vbox.add_child(overlay_score_lbl)

	overlay_log = RichTextLabel.new()
	overlay_log.bbcode_enabled = true; overlay_log.scroll_following = true
	overlay_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay_log.add_theme_font_size_override("normal_font_size", 18)
	ov_vbox.add_child(overlay_log)

	action_row = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	ov_vbox.add_child(action_row)
	btn_endless = UiStyleHelper.make_action_button(Color("#D97706"), 18, 54, "yellow")
	btn_endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_endless.clip_text = true
	btn_endless.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_endless.visible = false
	btn_endless.pressed.connect(func() -> void: endless_requested.emit())
	action_row.add_child(btn_endless)
	btn_overlay_action = UiStyleHelper.make_action_button(Color("#16A34A"), 22, 54)
	btn_overlay_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_overlay_action.clip_text = true
	btn_overlay_action.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_overlay_action.pressed.connect(func() -> void: overlay_action_requested.emit())
	action_row.add_child(btn_overlay_action)

	tutorial_backdrop = ColorRect.new()
	tutorial_backdrop.color = Color(0.02, 0.04, 0.09, 0.78)
	tutorial_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	tutorial_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tutorial_backdrop)

	tutorial_panel = UiStyleHelper.make_panel(Color("#0F172A"), Color("#38BDF8"), 3, 24)
	_center_control(tutorial_panel, 520, -280, 280)
	tutorial_backdrop.add_child(tutorial_panel)

	var tut_vbox: VBoxContainer = VBoxContainer.new()
	tut_vbox.add_theme_constant_override("separation", 18)
	tutorial_panel.add_child(tut_vbox)

	tut_title_lbl = UiStyleHelper.make_label(28, Color("#38BDF8"))
	tut_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tut_vbox.add_child(tut_title_lbl)

	tut_step1_lbl = UiStyleHelper.make_label(20, Color("#FDE68A"))
	tut_step2_lbl = UiStyleHelper.make_label(20, Color("#BAE6FD"))
	tut_step3_lbl = UiStyleHelper.make_label(20, Color("#BBF7D0"))
	for step_lbl: Label in [tut_step1_lbl, tut_step2_lbl, tut_step3_lbl]:
		step_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tut_vbox.add_child(step_lbl)

	var tut_sp: Control = Control.new()
	tut_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tut_vbox.add_child(tut_sp)

	btn_tut_close = UiStyleHelper.make_action_button(Color("#2563EB"), 22, 58)
	btn_tut_close.pressed.connect(func() -> void: set_tutorial_visible(false); tutorial_toggled.emit(false))
	tut_vbox.add_child(btn_tut_close)


func _center_control(ctrl: Control, half_w: float, top_off: float, bot_off: float) -> void:
	ctrl.set_anchors_preset(Control.PRESET_CENTER)
	ctrl.offset_left = -half_w; ctrl.offset_right = half_w
	ctrl.offset_top = top_off; ctrl.offset_bottom = bot_off


func start_playback(raw_events: Array, target_score: int) -> void:
	_ensure_built()
	playback_events.clear()
	for ev_item: Variant in raw_events:
		if ev_item is Dictionary: playback_events.append(ev_item as Dictionary)
	playback_index = 0; playback_timer = 0.0; playback_current_score = 0
	playback_target_score = target_score; playback_active = true
	overlay_log.clear()
	overlay_score_lbl.text = tr("BATTLE_SCORE_LINE").format({"cur": 0, "target": target_score})
	if playback_events.is_empty():
		playback_active = false
		playback_finished.emit()


func cancel_playback() -> void:
	playback_active = false; playback_events.clear(); playback_index = 0
	_kill_score_pop_tween()


func toggle_speed() -> void:
	playback_fast = not playback_fast
	if btn_speed != null: btn_speed.text = tr("BTN_SPEED_2X" if playback_fast else "BTN_SPEED_1X")


func skip_playback() -> void:
	if not playback_active: return
	while playback_index < playback_events.size():
		overlay_log.append_text(format_event_line(playback_events[playback_index]) + "\n")
		playback_index += 1
	playback_active = false
	_kill_score_pop_tween()
	playback_finished.emit()


func _advance_step() -> void:
	if playback_index >= playback_events.size():
		playback_active = false; playback_finished.emit(); return
	var ev: Dictionary = playback_events[playback_index]
	playback_index += 1
	playback_current_score = int(ev.get("score_after", playback_current_score))
	overlay_log.append_text(format_event_line(ev) + "\n")
	overlay_score_lbl.text = tr("BATTLE_SCORE_LINE").format({"cur": playback_current_score, "target": playback_target_score})
	play_score_pop(ev)
	playback_step.emit(ev, playback_current_score)
	if playback_index >= playback_events.size():
		playback_active = false; playback_finished.emit()


func play_score_pop(ev: Dictionary = {}) -> void:
	_ensure_built()
	if not is_inside_tree() or overlay_score_lbl == null: return
	_kill_score_pop_tween()
	var ev_type: String = String(ev.get("type", ""))
	var flash_col: Color = Color("#86EFAC")
	if ev_type.begins_with("IMPOSTOR_S") or ev_type in ["IMPOSTOR_DEFECT", "CRISIS_HIT", "CRISIS_MEDIA"]:
		flash_col = Color("#F87171")
	elif ev_type in ["IMPOSTOR_TAMED", "AUDIT_MULT", "PANTRY_OVERDRIVE", "BOSS_SHIELD_BLOCK"]:
		flash_col = Color("#FACC15")

	overlay_score_lbl.pivot_offset = Vector2(0.0, overlay_score_lbl.size.y * 0.5)
	_score_pop_tween = overlay_score_lbl.create_tween()
	_score_pop_tween.tween_property(overlay_score_lbl, "scale", Vector2(1.12, 1.12), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_score_pop_tween.parallel().tween_property(overlay_score_lbl, "modulate", flash_col, 0.07)
	_score_pop_tween.tween_property(overlay_score_lbl, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_score_pop_tween.parallel().tween_property(overlay_score_lbl, "modulate", Color.WHITE, 0.13)
	_score_pop_tween.finished.connect(func() -> void: _score_pop_tween = null; _reset_score_lbl())


func _kill_score_pop_tween() -> void:
	if _score_pop_tween != null and is_instance_valid(_score_pop_tween): _score_pop_tween.kill()
	_score_pop_tween = null
	_reset_score_lbl()


func _reset_score_lbl() -> void:
	if overlay_score_lbl != null and is_instance_valid(overlay_score_lbl):
		overlay_score_lbl.scale = Vector2.ONE
		overlay_score_lbl.modulate = Color.WHITE


func set_tutorial_visible(is_visible: bool) -> void:
	tutorial_visible = is_visible
	refresh_tutorial()


func refresh_battle_state(state: GameState) -> void:
	_ensure_built()
	btn_speed.text = tr("BTN_SPEED_2X" if playback_fast else "BTN_SPEED_1X")
	btn_skip.text = tr("BTN_SKIP")
	if state.phase == GameState.Phase.SHOP_AND_ARRANGE:
		overlay_panel.visible = false; return
	overlay_panel.visible = true
	var is_battle: bool = (state.phase == GameState.Phase.BATTLE_SIMULATION)
	btn_speed.visible = is_battle; btn_skip.visible = is_battle; btn_overlay_action.visible = not is_battle
	var offer_endless: bool = (
		state.phase == GameState.Phase.VICTORY
		and state.day >= 8
		and state.day < MetaProfile.ENDLESS_START_DAY
		and bool(state.last_battle_result.get("victory", false))
	)
	btn_endless.visible = offer_endless
	if offer_endless:
		btn_endless.text = tr("META_BTN_ENDLESS")
	btn_speed.tooltip_text = tr("TIP_KEY_SPEED")
	btn_skip.tooltip_text = tr("TIP_KEY_SKIP")
	var score_ctx: Dictionary = {"score": int(state.last_battle_result.get("final_score", 0)), "target": int(state.last_battle_result.get("target_score", 0))}
	match state.phase:
		GameState.Phase.BATTLE_SIMULATION:
			overlay_title.text = tr("BATTLE_LOG_TITLE")
		GameState.Phase.DAY_SUMMARY:
			var vic: bool = bool(state.last_battle_result.get("victory", false))
			var is_boss_retry: bool = (state.day >= state.max_days) and (not vic)
			overlay_title.text = tr("SUMMARY_PASS" if vic else ("SUMMARY_RETRY_BOSS" if is_boss_retry else "SUMMARY_FAIL"))
			overlay_score_lbl.text = tr("SUMMARY_SCORE").format(score_ctx)
			btn_overlay_action.text = tr("BTN_RETRY_BOSS" if is_boss_retry else "BTN_NEXT_DAY")
		GameState.Phase.VICTORY:
			overlay_title.text = tr("END_VICTORY")
			overlay_score_lbl.text = tr("SUMMARY_SCORE").format(score_ctx)
			btn_overlay_action.text = tr("BTN_RESTART")
		GameState.Phase.GAME_OVER:
			overlay_title.text = tr("END_GAMEOVER")
			overlay_score_lbl.text = tr("TOP_REP").format({"val": state.reputation, "max": GameState.MAX_REPUTATION})
			btn_overlay_action.text = tr("BTN_RESTART")


func refresh_tutorial() -> void:
	_ensure_built()
	tutorial_backdrop.visible = tutorial_visible
	tut_title_lbl.text = tr("TUT_TITLE"); tut_step1_lbl.text = tr("TUT_STEP_1")
	tut_step2_lbl.text = tr("TUT_STEP_2"); tut_step3_lbl.text = tr("TUT_STEP_3")
	btn_tut_close.text = tr("TUT_START_BTN")


static func sfx_key_for_event(ev: Dictionary) -> String:
	var ev_type: String = String(ev.get("type", ""))
	if ev_type.begins_with("IMPOSTOR_S") or ev_type in ["IMPOSTOR_DEFECT", "CRISIS_MEDIA"]: return "betrayal"
	if ev_type in ["IMPOSTOR_TAMED", "AUDIT_MULT"]: return "stamp_hit"
	return "tick"


func format_event_line(ev: Dictionary) -> String:
	var t: String = String(ev.get("type", ""))
	if not EVT_STYLES.has(t): return str(ev)
	var style: Array = EVT_STYLES[t] as Array
	var val: int = int(ev.get("value", 0))
	var ctx: Dictionary = {
		"slot": int(ev.get("slot", -1)) + 1, "target_slot": int(ev.get("target_slot", -1)) + 1,
		"name": tr(String(ev.get("name_key", ""))), "val": val, "score": val,
		"depth": int(ev.get("chain_depth", 1)), "reduced": int(ev.get("reduced_score", 0)),
		"mult": "%.2f" % float(ev.get("mult", 1.0)),
	}
	var body: String = tr(String(style[2])).format(ctx)
	return "[color=%s]%s[/color]" % [String(style[0]), ("[b]" + body + "[/b]") if bool(style[1]) else body]
