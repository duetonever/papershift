class_name DeskSessionHost
extends RefCounted

var prefs: UserPrefs = UserPrefs.new()
var platform: PlatformBridge = null
var toast_panel: PanelContainer = null
var toast_label: Label = null
var _toast_tween: Tween = null


func boot(desk: MainDesk) -> void:
	prefs.load_from_file()
	TranslationServer.set_locale(prefs.locale)
	platform = PlatformBridge.new()
	platform.initialize(0)
	if desk.sfx != null:
		desk.sfx.muted = prefs.muted


func on_language(desk: MainDesk, loc: String) -> void:
	TranslationServer.set_locale(loc)
	prefs.locale = loc
	prefs.save_to_file()
	desk._refresh_all()


func toggle_mute(desk: MainDesk) -> void:
	if desk.sfx != null:
		desk.sfx.muted = not desk.sfx.muted
	prefs.muted = desk.sfx != null and desk.sfx.muted
	prefs.save_to_file()
	desk.top_bar_view.refresh(desk.state, prefs.muted)


func on_tutorial_toggled(desk: MainDesk, is_visible: bool) -> void:
	desk._play_sfx("hire")
	if not is_visible:
		prefs.tutorial_dismissed = true
		prefs.save_to_file()


func save_run(desk: MainDesk) -> void:
	var saved_ok: bool = false
	if platform != null:
		var res: Dictionary = platform.save_json_slot(PlatformBridge.CLOUD_RUN_SAVE_FILE, desk.state.to_save_dict(), MainDesk.SAVE_PATH)
		saved_ok = bool(res.get("ok", false))
	if not saved_ok:
		saved_ok = desk.state.save_to_file(MainDesk.SAVE_PATH)
	if saved_ok:
		desk._set_feedback(tr("MSG_SAVED"), Color("#38BDF8"), "hire")
	else:
		desk._set_feedback(tr("MSG_SAVE_FAILED"), Color("#F87171"), "stamp_miss")
	desk.crisis_panel_view.refresh(desk.state, desk.feedback_message, desk.feedback_color)


func load_run(desk: MainDesk) -> bool:
	var loaded_ok: bool = false
	if platform != null:
		var res: Dictionary = platform.load_json_slot(PlatformBridge.CLOUD_RUN_SAVE_FILE, MainDesk.SAVE_PATH)
		if bool(res.get("ok", false)) and res.get("data", {}) is Dictionary:
			loaded_ok = desk.state.from_save_dict(res.get("data", {}) as Dictionary, desk.data)
	if not loaded_ok:
		loaded_ok = desk.state.load_from_file(MainDesk.SAVE_PATH, desk.data)
	if loaded_ok:
		return true
	desk._set_feedback(tr("MSG_NO_SAVE"), Color("#F87171"), "stamp_miss")
	desk.crisis_panel_view.refresh(desk.state, desk.feedback_message, desk.feedback_color)
	return false


func start_endless(desk: MainDesk) -> void:
	if desk.meta_overlay_view != null:
		desk.meta_overlay_view.close()
	if not desk.state.begin_endless_overtime():
		desk._set_feedback(tr("MSG_ENDLESS_UNAVAILABLE"), Color("#F87171"), "stamp_miss")
		desk._refresh_all()
		return
	desk.feedback_message = ""
	desk._reset_transient_ui()
	desk._refresh_all()


func commit_if_due(desk: MainDesk) -> void:
	if desk.meta_overlay_view == null or not _career_commit_due(desk.state):
		return
	var newly: Array[String] = desk.meta_overlay_view.commit_current_run(desk.state)
	if platform != null and desk.meta_overlay_view.get_profile() != null:
		platform.sync_meta_profile_to_cloud(desk.meta_overlay_view.get_profile())
	_show_toasts(desk, newly)


func build_toast(desk: MainDesk) -> void:
	toast_panel = UiStyleHelper.make_panel(Color("#1E293B"), Color("#D97706"), 2, 12)
	toast_panel.name = "AchievementToast"
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -420.0
	toast_panel.offset_right = 420.0
	toast_panel.offset_top = 78.0
	toast_panel.offset_bottom = 146.0
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.z_index = 20
	desk.add_child(toast_panel)
	toast_label = UiStyleHelper.make_label(18, Color("#FDE68A"))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_child(toast_label)


func handle_input(desk: MainDesk, event: InputEvent) -> void:
	if not (event is InputEventKey) or desk.state == null:
		return
	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	var key: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
	if key == KEY_ESCAPE:
		_close_topmost_modal(desk)
		return
	if _shortcut_blocked(desk):
		return
	if key == KEY_M:
		toggle_mute(desk)
		desk.get_viewport().set_input_as_handled()
		return
	if key == KEY_F5 and desk.state.phase != GameState.Phase.BATTLE_SIMULATION:
		save_run(desk)
		desk.get_viewport().set_input_as_handled()
		return
	if key == KEY_F9:
		if load_run(desk):
			_finish_load(desk)
		desk.get_viewport().set_input_as_handled()
		return
	if desk.state.phase == GameState.Phase.BATTLE_SIMULATION and desk.battle_overlay_view != null and desk.battle_overlay_view.playback_active:
		if key == KEY_F:
			desk.battle_overlay_view.toggle_speed()
			desk.get_viewport().set_input_as_handled()
		elif key == KEY_S:
			desk.battle_overlay_view.skip_playback()
			desk.get_viewport().set_input_as_handled()
		return
	if desk.state.phase == GameState.Phase.SHOP_AND_ARRANGE:
		if key == KEY_R:
			desk._on_reroll_pressed()
			desk.get_viewport().set_input_as_handled()
		elif key == KEY_B:
			desk._on_start_battle_pressed()
			desk.get_viewport().set_input_as_handled()
		elif key == KEY_1 or key == KEY_2 or key == KEY_3:
			var shop_idx: int = int(key) - int(KEY_1)
			if key_ev.shift_pressed:
				desk._on_reject_pressed(shop_idx)
			else:
				desk._on_hire_pressed(shop_idx)
			desk.get_viewport().set_input_as_handled()
		return
	if key == KEY_B and desk.state.phase != GameState.Phase.BATTLE_SIMULATION:
		desk._on_overlay_action_pressed()
		desk.get_viewport().set_input_as_handled()


func _finish_load(desk: MainDesk) -> void:
	desk.battle_overlay_view.cancel_playback()
	desk._reset_transient_ui()
	if desk.state.phase == GameState.Phase.BATTLE_SIMULATION:
		desk.state.finish_battle_playback()
	commit_if_due(desk)
	desk._set_feedback(tr("MSG_LOADED"), Color("#38BDF8"), "hire")
	desk._refresh_all()


func _career_commit_due(gs: GameState) -> bool:
	if gs.phase == GameState.Phase.GAME_OVER or gs.phase == GameState.Phase.VICTORY:
		return true
	return gs.phase == GameState.Phase.DAY_SUMMARY and gs.day >= MetaProfile.ENDLESS_START_DAY and bool(gs.last_battle_result.get("victory", false))


func _show_toasts(desk: MainDesk, ids: Array[String]) -> void:
	if ids.is_empty() or toast_panel == null or toast_label == null or desk.meta_overlay_view == null:
		return
	var names: Array[String] = []
	for ach_id: String in ids:
		var title: String = ach_id
		for ach: Dictionary in desk.meta_overlay_view.get_catalog():
			if String(ach.get("id", "")) == ach_id:
				title = tr(String(ach.get("title_key", ach_id)))
				break
		names.append(title)
	toast_label.text = tr("META_ACH_TOAST").format({"name": " · ".join(names)})
	toast_panel.visible = true
	if _toast_tween != null and is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = desk.create_tween()
	_toast_tween.tween_interval(4.5)
	_toast_tween.tween_callback(func() -> void:
		if toast_panel != null and is_instance_valid(toast_panel):
			toast_panel.visible = false
	)


func _shortcut_blocked(desk: MainDesk) -> bool:
	if desk.meta_overlay_view != null and desk.meta_overlay_view.visible:
		return true
	if desk.battle_overlay_view != null and desk.battle_overlay_view.tutorial_visible:
		return true
	return desk.top_bar_view != null and desk.top_bar_view.is_codex_visible()


func _close_topmost_modal(desk: MainDesk) -> void:
	if desk.meta_overlay_view != null and desk.meta_overlay_view.visible:
		desk.meta_overlay_view.close()
		desk.get_viewport().set_input_as_handled()
	elif desk.battle_overlay_view != null and desk.battle_overlay_view.tutorial_visible:
		desk.battle_overlay_view.set_tutorial_visible(false)
		desk.battle_overlay_view.tutorial_toggled.emit(false)
		desk.get_viewport().set_input_as_handled()
	elif desk.top_bar_view != null and desk.top_bar_view.is_codex_visible():
		desk.top_bar_view.set_codex_visible(false)
		desk.get_viewport().set_input_as_handled()
