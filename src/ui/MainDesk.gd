class_name MainDesk
extends Control

signal state_synced(state: GameState, selected_slot: int, highlighted_slot: int)
signal battle_event_played(ev: Dictionary)
signal player_feedback_event(event_kind: String, payload: Dictionary)

const SAVE_PATH: String = "user://save_v1.json"

var data: DataLoader = DataLoader.new()
var state: GameState = GameState.new()
var sfx: SfxSynth = null
var selected_slot_index: int = -1
var highlighted_slot: int = -1
var feedback_message: String = ""
var feedback_color: Color = Color("#E2E8F0")
var _empty_board_warned: bool = false
var _initialized: bool = false
var bg_rect: ColorRect = null
var top_bar_view: TopBarView = null
var shop_window_view: ShopWindowView = null
var crisis_panel_view: CrisisPanelView = null
var roster_queue_view: RosterQueueView = null
var battle_overlay_view: BattleOverlayView = null
var desk_stage_3d: DeskStage3D = null
var meta_overlay_view: MetaOverlayView = null

func _ready() -> void:
	initialize_desk()
func initialize_desk() -> void:
	if _initialized:
		return
	_initialized = true
	LocalizationLoader.load_csv_into_server("res://data/localization.csv")
	TranslationServer.set_locale("zh_CN")
	sfx = SfxSynth.new()
	add_child(sfx)
	if not data.load_all("res://data"):
		push_error("MainDesk: failed to load /data/*.json")
		return
	state.start_new_run(data, 0, 8)
	_build_layout()
	_refresh_all()
func _build_layout() -> void:
	var v: Dictionary = UiStyleHelper.create_desk_containers(self)
	bg_rect = v["bg_rect"] as ColorRect
	top_bar_view = v["top_bar_view"] as TopBarView
	shop_window_view = v["shop_window_view"] as ShopWindowView
	crisis_panel_view = v["crisis_panel_view"] as CrisisPanelView
	roster_queue_view = v["roster_queue_view"] as RosterQueueView
	battle_overlay_view = v["battle_overlay_view"] as BattleOverlayView
	top_bar_view.language_selected.connect(func(loc: String) -> void: TranslationServer.set_locale(loc); _refresh_all())
	top_bar_view.mute_toggled.connect(_on_mute_pressed)
	top_bar_view.guide_requested.connect(func() -> void: _play_sfx("swap"); battle_overlay_view.set_tutorial_visible(true))
	top_bar_view.save_requested.connect(_on_save_pressed)
	top_bar_view.load_requested.connect(_on_load_pressed)
	shop_window_view.hire_requested.connect(_on_hire_pressed)
	shop_window_view.reject_requested.connect(_on_reject_pressed)
	crisis_panel_view.reroll_requested.connect(_on_reroll_pressed)
	crisis_panel_view.start_battle_requested.connect(_on_start_battle_pressed)
	roster_queue_view.slot_clicked.connect(_on_slot_clicked)
	roster_queue_view.slot_swapped.connect(_on_slot_swapped)
	roster_queue_view.fire_requested.connect(_on_fire_pressed)
	battle_overlay_view.playback_step.connect(_on_playback_step)
	battle_overlay_view.playback_finished.connect(_on_playback_finished)
	battle_overlay_view.overlay_action_requested.connect(_on_overlay_action_pressed)
	battle_overlay_view.tutorial_toggled.connect(func(_vis: bool) -> void: _play_sfx("hire"))
	desk_stage_3d = get_node_or_null("DeskStage3D") as DeskStage3D
	if desk_stage_3d != null:
		desk_stage_3d.bind_to_desk(self)
	meta_overlay_view = MetaOverlayView.new()
	meta_overlay_view.endless_requested.connect(_on_start_endless_overtime)
	add_child(meta_overlay_view)
	meta_overlay_view.bind_to_desk(self)
	ThemeFactory.apply_to_root(self, Vector2i(1920, 1080))
func _play_sfx(sfx_key: String) -> void:
	if sfx_key != "" and sfx != null:
		sfx.play(sfx_key)
func _set_feedback(msg: String, col: Color, sfx_key: String = "") -> void:
	_play_sfx(sfx_key)
	feedback_message = msg
	feedback_color = col
func _refresh_all() -> void:
	top_bar_view.refresh(state, sfx != null and sfx.muted)
	shop_window_view.refresh(state)
	crisis_panel_view.refresh(state, feedback_message, feedback_color)
	roster_queue_view.refresh(state, selected_slot_index, highlighted_slot)
	battle_overlay_view.refresh_battle_state(state)
	battle_overlay_view.refresh_tutorial()
	state_synced.emit(state, selected_slot_index, highlighted_slot)
func _refresh_roster_and_sync() -> void:
	roster_queue_view.refresh(state, selected_slot_index, highlighted_slot)
	state_synced.emit(state, selected_slot_index, highlighted_slot)
func _reset_transient_ui() -> void:
	selected_slot_index = -1
	highlighted_slot = -1
	_empty_board_warned = false
func _on_hire_pressed(shop_idx: int) -> void:
	var res: Dictionary = state.hire_candidate(shop_idx)
	if bool(res.get("ok", false)):
		var slot_i: int = int(res.get("slot", 0))
		_set_feedback(tr("MSG_HIRED").format({"name": tr(String(res.get("name_key", ""))), "slot": slot_i + 1}), Color("#4ADE80"), "hire")
		player_feedback_event.emit("hire", {"shop_idx": shop_idx, "slot": slot_i})
	else:
		_set_feedback(tr(String(res.get("msg_key", ""))), Color("#F87171"), "stamp_miss")
	selected_slot_index = -1
	_refresh_all()
func _on_reject_pressed(shop_idx: int) -> void:
	var res: Dictionary = state.reject_candidate(shop_idx)
	if not bool(res.get("ok", false)):
		_set_feedback(tr(String(res.get("msg_key", ""))), Color("#F87171"), "stamp_miss")
	elif bool(res.get("caught_impostor", false)):
		_set_feedback(tr("MSG_REJECT_HIT").format({"reasons": ShopWindowView.format_reject_reasons(res.get("reasons", []) as Array)}), Color("#FACC15"), "stamp_hit")
		player_feedback_event.emit("reject_hit", {"shop_idx": shop_idx})
	else:
		_set_feedback(tr("MSG_REJECT_MISS"), Color("#EF4444"), "stamp_miss")
		player_feedback_event.emit("reject_miss", {"shop_idx": shop_idx})
	_refresh_all()
func _on_reroll_pressed() -> void:
	var res: Dictionary = state.reroll_shop()
	var ok: bool = bool(res.get("ok", false))
	_set_feedback("" if ok else tr(String(res.get("msg_key", ""))), feedback_color if ok else Color("#F87171"), "swap" if ok else "stamp_miss")
	_refresh_all()
func _on_fire_pressed(slot_idx: int) -> void:
	var res: Dictionary = state.fire_unit(slot_idx)
	if bool(res.get("ok", false)):
		_set_feedback(tr("MSG_FIRED").format({"name": tr(String(res.get("name_key", "")))}), Color("#CBD5E1"), "swap")
		player_feedback_event.emit("fire", {"slot": slot_idx})
	selected_slot_index = -1
	_refresh_all()
func _on_slot_clicked(slot_idx: int) -> void:
	if state.phase != GameState.Phase.SHOP_AND_ARRANGE or slot_idx < 0 or slot_idx >= state.slots.size():
		return
	if selected_slot_index < 0:
		if not state.slots[slot_idx].is_empty():
			selected_slot_index = slot_idx
			_play_sfx("swap")
	elif selected_slot_index == slot_idx:
		selected_slot_index = -1
	else:
		var from_idx: int = selected_slot_index
		selected_slot_index = -1
		if state.swap_slots(from_idx, slot_idx):
			player_feedback_event.emit("swap", {"from": from_idx, "to": slot_idx})
		_play_sfx("swap")
	_refresh_roster_and_sync()
func _on_slot_swapped(from_idx: int, to_idx: int) -> void:
	if state.phase == GameState.Phase.SHOP_AND_ARRANGE and state.swap_slots(from_idx, to_idx):
		selected_slot_index = -1
		_play_sfx("swap")
		player_feedback_event.emit("swap", {"from": from_idx, "to": to_idx})
		_refresh_roster_and_sync()
func _on_start_battle_pressed() -> void:
	selected_slot_index = -1
	if not state.slots.any(func(u: Dictionary) -> bool: return not u.is_empty()) and not _empty_board_warned:
		_empty_board_warned = true
		_set_feedback(tr("MSG_EMPTY_BOARD_WARN"), Color("#FBBF24"), "stamp_miss")
		crisis_panel_view.refresh(state, feedback_message, feedback_color)
		return
	_empty_board_warned = false
	var result: Dictionary = state.start_battle_simulation()
	if result.is_empty():
		return
	highlighted_slot = -1
	_refresh_all()
	battle_overlay_view.start_playback(result.get("events", []) as Array, int(result.get("target_score", 0)))
func _on_playback_step(ev: Dictionary, _current_score: int) -> void:
	highlighted_slot = int(ev.get("slot", -1))
	_play_sfx(BattleOverlayView.sfx_key_for_event(ev))
	_refresh_roster_and_sync()
	roster_queue_view.pulse_slot(highlighted_slot)
	battle_event_played.emit(ev)
func _on_playback_finished() -> void:
	highlighted_slot = -1
	state.finish_battle_playback()
	var vic: bool = bool(state.last_battle_result.get("victory", false))
	_play_sfx("victory" if vic else "betrayal")
	player_feedback_event.emit("battle_finished", {"victory": vic})
	_refresh_all()
func _on_overlay_action_pressed() -> void:
	if state.phase == GameState.Phase.DAY_SUMMARY:
		state.advance_to_next_day()
		if state.day >= MetaProfile.ENDLESS_START_DAY:
			state.current_encounter = MetaProfile.build_endless_encounter(state.day)
	elif state.phase == GameState.Phase.VICTORY or state.phase == GameState.Phase.GAME_OVER:
		state.start_new_run(data, 0, 8)
	feedback_message = ""
	_reset_transient_ui()
	_refresh_all()
func _on_start_endless_overtime() -> void:
	meta_overlay_view.close()
	state.max_days = maxi(state.max_days, 99)
	state.phase = GameState.Phase.DAY_SUMMARY
	state.advance_to_next_day()
	if state.day < MetaProfile.ENDLESS_START_DAY:
		state.day = MetaProfile.ENDLESS_START_DAY
	state.current_encounter = MetaProfile.build_endless_encounter(state.day)
	_reset_transient_ui()
	_refresh_all()
func _on_save_pressed() -> void:
	if state.save_to_file(SAVE_PATH):
		_set_feedback(tr("MSG_SAVED"), Color("#38BDF8"), "hire")
	crisis_panel_view.refresh(state, feedback_message, feedback_color)
func _on_load_pressed() -> void:
	if not state.load_from_file(SAVE_PATH, data):
		_set_feedback(tr("MSG_NO_SAVE"), Color("#F87171"), "stamp_miss")
		crisis_panel_view.refresh(state, feedback_message, feedback_color)
		return
	battle_overlay_view.cancel_playback()
	_reset_transient_ui()
	if state.phase == GameState.Phase.BATTLE_SIMULATION:
		state.finish_battle_playback()
	_set_feedback(tr("MSG_LOADED"), Color("#38BDF8"), "hire")
	_refresh_all()
func _on_mute_pressed() -> void:
	if sfx != null:
		sfx.muted = not sfx.muted
	top_bar_view.refresh(state, sfx != null and sfx.muted)
