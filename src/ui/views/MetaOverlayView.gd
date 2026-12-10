class_name MetaOverlayView
extends Control

signal endless_requested()
signal closed()

const STAT_KEYS: Array[String] = [
	"runs",
	"victories",
	"impostors",
	"false_rejects",
	"best_score",
	"best_endless"
]

const STAT_LABEL_I18N: Dictionary = {
	"runs": "META_STAT_RUNS",
	"victories": "META_STAT_VICTORIES",
	"impostors": "META_STAT_IMPOSTORS",
	"false_rejects": "META_STAT_FALSE_REJECTS",
	"best_score": "META_STAT_BEST_SCORE",
	"best_endless": "META_STAT_BEST_ENDLESS"
}

const STAT_ACCENT_COLORS: Dictionary = {
	"runs": Color("#E2E8F0"),
	"victories": Color("#4ADE80"),
	"impostors": Color("#FACC15"),
	"false_rejects": Color("#F87171"),
	"best_score": Color("#38BDF8"),
	"best_endless": Color("#F59E0B")
}

const DEPT_NAME_KEYS: Dictionary = {
	"AUDIT": "DEPT_AUDIT",
	"COMPLY": "DEPT_COMPLY",
	"SEC": "DEPT_SEC",
	"PANTRY": "DEPT_PANTRY",
	"ARCHIVE": "DEPT_ARCHIVE"
}

var backdrop: ColorRect = null
var modal_panel: PanelContainer = null
var lbl_title: Label = null
var lbl_subtitle: Label = null
var lbl_stats_header: Label = null
var lbl_archetypes_header: Label = null
var lbl_ach_header: Label = null

var stat_title_labels: Dictionary = {}
var stat_value_labels: Dictionary = {}
var archetype_panels: Dictionary = {}
var archetype_labels: Dictionary = {}

var ach_scroll: ScrollContainer = null
var ach_grid: GridContainer = null
var ach_cards: Array[PanelContainer] = []
var _ach_card_refs: Array[Dictionary] = []

var btn_endless: Button = null
var btn_close: Button = null

var _built: bool = false
var _last_profile: MetaProfile = null
var _last_catalog: Array[Dictionary] = []
var _last_force_endless: bool = false
var _bound_desk: Control = null
var _career_btn: Button = null
var _run_impostors: int = 0
var _run_false_rejects: int = 0
var _run_tamed: bool = false
var _run_best_score: int = 0
var _run_recorded: bool = false


func _init() -> void:
	visible = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	backdrop = ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.09, 0.80)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	modal_panel = UiStyleHelper.make_panel(Color("#0F172A"), Color("#D97706"), 3, 20)
	modal_panel.anchor_left = 0.08
	modal_panel.anchor_right = 0.92
	modal_panel.anchor_top = 0.06
	modal_panel.anchor_bottom = 0.94
	modal_panel.offset_left = 0.0
	modal_panel.offset_right = 0.0
	modal_panel.offset_top = 0.0
	modal_panel.offset_bottom = 0.0
	backdrop.add_child(modal_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	modal_panel.add_child(root_vbox)

	# Header
	lbl_title = UiStyleHelper.make_label(26, Color("#FDE68A"))
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(lbl_title)

	lbl_subtitle = UiStyleHelper.make_label(16, Color("#CBD5E1"))
	lbl_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vbox.add_child(lbl_subtitle)

	# Career stats section
	lbl_stats_header = UiStyleHelper.make_label(19, Color("#93C5FD"))
	root_vbox.add_child(lbl_stats_header)

	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.columns = 6
	stats_grid.add_theme_constant_override("h_separation", 10)
	stats_grid.add_theme_constant_override("v_separation", 8)
	root_vbox.add_child(stats_grid)

	for sk: String in STAT_KEYS:
		var card: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#475569"), 2, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_grid.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var tl: Label = UiStyleHelper.make_label(13, Color("#94A3B8"))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(tl)

		var accent: Color = STAT_ACCENT_COLORS.get(sk, Color("#F8FAFC")) as Color
		var vl: Label = UiStyleHelper.make_label(22, accent)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(vl)

		stat_title_labels[sk] = tl
		stat_value_labels[sk] = vl

	# Archetype clears strip
	lbl_archetypes_header = UiStyleHelper.make_label(17, Color("#E2E8F0"))
	root_vbox.add_child(lbl_archetypes_header)

	var arch_hbox: HBoxContainer = HBoxContainer.new()
	arch_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(arch_hbox)

	for dept: String in MetaProfile.ARCHETYPES:
		var pill: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#334155"), 2, 8)
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arch_hbox.add_child(pill)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 6)
		pill.add_child(hb)

		var icon_tex: Texture2D = AssetRegistry.get_dept_icon(dept)
		if icon_tex != null:
			var icon_rect: TextureRect = TextureRect.new()
			icon_rect.texture = icon_tex
			icon_rect.custom_minimum_size = Vector2(22, 22)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.modulate = AssetRegistry.get_dept_color(dept)
			hb.add_child(icon_rect)

		var al: Label = UiStyleHelper.make_label(15, Color("#E2E8F0"))
		hb.add_child(al)

		archetype_panels[dept] = pill
		archetype_labels[dept] = al

	# Achievements gallery section
	lbl_ach_header = UiStyleHelper.make_label(19, Color("#FDE68A"))
	root_vbox.add_child(lbl_ach_header)

	ach_scroll = ScrollContainer.new()
	ach_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(ach_scroll)

	ach_grid = GridContainer.new()
	ach_grid.columns = 2
	ach_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_grid.add_theme_constant_override("h_separation", 12)
	ach_grid.add_theme_constant_override("v_separation", 10)
	ach_scroll.add_child(ach_grid)

	# Footer action bar
	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(footer_hbox)

	btn_endless = UiStyleHelper.make_action_button(Color("#D97706"), 20, 50, "yellow")
	btn_endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_endless.pressed.connect(func() -> void: endless_requested.emit())
	footer_hbox.add_child(btn_endless)

	btn_close = UiStyleHelper.make_action_button(Color("#2563EB"), 20, 50, "blue")
	btn_close.custom_minimum_size = Vector2(220, 50)
	btn_close.pressed.connect(close)
	footer_hbox.add_child(btn_close)


func open(profile: MetaProfile, ach_catalog: Array[Dictionary], force_enable_endless: bool = false) -> void:
	_ensure_built()
	refresh(profile, ach_catalog, force_enable_endless)
	visible = true


func close() -> void:
	_ensure_built()
	visible = false
	closed.emit()


func set_overlay_visible(is_visible: bool) -> void:
	_ensure_built()
	visible = is_visible


func refresh_locale() -> void:
	if _career_btn != null:
		_career_btn.text = tr("META_BTN_OPEN")
	if _last_profile != null:
		refresh(_last_profile, _last_catalog, _last_force_endless)


func bind_to_desk(desk: Control, profile: MetaProfile = null, ach_catalog: Array[Dictionary] = []) -> void:
	_ensure_built()
	if _bound_desk == desk:
		return
	_bound_desk = desk
	_last_profile = profile if profile != null else MetaProfile.new()
	if profile == null:
		_last_profile.load_from_file(MetaProfile.DEFAULT_PROFILE_PATH)
	_last_catalog = ach_catalog if not ach_catalog.is_empty() else MetaProfile.load_achievements_catalog()
	var top_bar_var: Variant = desk.get("top_bar_view")
	if top_bar_var is TopBarView:
		var status_row: HBoxContainer = (top_bar_var as TopBarView).get_status_row()
		_career_btn = Button.new()
		_career_btn.name = "BtnCareer"
		_career_btn.custom_minimum_size = Vector2(96, 36)
		_career_btn.text = tr("META_BTN_OPEN")
		_career_btn.pressed.connect(func() -> void:
			var gs_v: Variant = _bound_desk.get("state")
			var is_vic: bool = (gs_v is GameState) and ((gs_v as GameState).phase == GameState.Phase.VICTORY)
			open(_last_profile, _last_catalog, is_vic)
		)
		status_row.add_child(_career_btn)
		status_row.move_child(_career_btn, maxi(0, status_row.get_child_count() - 5))
	if desk.has_signal("state_synced"):
		desk.connect("state_synced", Callable(self, "_on_desk_synced"))
	if desk.has_signal("player_feedback_event"):
		desk.connect("player_feedback_event", Callable(self, "_on_desk_feedback"))
	if desk.has_signal("battle_event_played"):
		desk.connect("battle_event_played", Callable(self, "_on_desk_battle_event"))


func _on_desk_synced(gs: GameState, _sel: int, _hl: int) -> void:
	refresh_locale()
	if gs != null and gs.day == 1 and gs.phase == GameState.Phase.SHOP_AND_ARRANGE and _run_recorded:
		_run_impostors = 0
		_run_false_rejects = 0
		_run_tamed = false
		_run_best_score = 0
		_run_recorded = false


func _on_desk_battle_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) == "IMPOSTOR_TAMED":
		_run_tamed = true


func _on_desk_feedback(kind: String, _payload: Dictionary) -> void:
	if kind == "reject_hit":
		_run_impostors += 1
	elif kind == "reject_miss":
		_run_false_rejects += 1
	elif kind == "battle_finished" and _bound_desk != null and _last_profile != null:
		var gs_v: Variant = _bound_desk.get("state")
		if not (gs_v is GameState):
			return
		var gs: GameState = gs_v as GameState
		_run_best_score = maxi(_run_best_score, int(gs.last_battle_result.get("final_score", 0)))
		if (gs.phase == GameState.Phase.VICTORY or gs.phase == GameState.Phase.GAME_OVER) and not _run_recorded:
			_run_recorded = true
			var counts: Dictionary = gs.get_active_synergies()
			var dom_dept: String = ""
			var dom_cnt: int = 0
			for dept_k: String in MetaProfile.ARCHETYPES:
				var c: int = int(counts.get(dept_k, 0))
				if c > dom_cnt:
					dom_cnt = c
					dom_dept = dept_k
			_last_profile.record_run_outcome({
				"victory": gs.phase == GameState.Phase.VICTORY,
				"reputation_end": gs.reputation,
				"reputation_max": GameState.MAX_REPUTATION,
				"budget_end": gs.budget,
				"impostors_caught": _run_impostors,
				"false_rejects": _run_false_rejects,
				"tamed_impostor": _run_tamed,
				"best_day_score": _run_best_score,
				"endless_day_reached": gs.day if gs.day >= MetaProfile.ENDLESS_START_DAY else 0,
				"dominant_dept": dom_dept
			}, _last_catalog)
			_last_profile.save_to_file(MetaProfile.DEFAULT_PROFILE_PATH)


func refresh(profile: MetaProfile, ach_catalog: Array[Dictionary], force_enable_endless: bool = false) -> void:
	_ensure_built()
	var effective_profile: MetaProfile = profile if profile != null else MetaProfile.new()
	_last_profile = effective_profile
	_last_catalog = ach_catalog
	_last_force_endless = force_enable_endless

	lbl_title.text = tr("META_OVERLAY_TITLE")
	lbl_subtitle.text = tr("META_OVERLAY_SUBTITLE")
	lbl_stats_header.text = tr("META_STATS_HEADER")

	for sk: String in STAT_KEYS:
		var title_lbl: Label = stat_title_labels[sk] as Label
		title_lbl.text = tr(String(STAT_LABEL_I18N[sk]))

	(stat_value_labels["runs"] as Label).text = str(effective_profile.total_runs)
	(stat_value_labels["victories"] as Label).text = str(effective_profile.total_victories)
	(stat_value_labels["impostors"] as Label).text = str(effective_profile.total_impostors_caught)
	(stat_value_labels["false_rejects"] as Label).text = str(effective_profile.total_false_rejects)
	(stat_value_labels["best_score"] as Label).text = str(effective_profile.highest_single_day_score)
	if effective_profile.highest_endless_day >= MetaProfile.ENDLESS_START_DAY:
		(stat_value_labels["best_endless"] as Label).text = tr("META_ENDLESS_DAY_VAL").format({
			"day": effective_profile.highest_endless_day
		})
	else:
		(stat_value_labels["best_endless"] as Label).text = tr("META_ENDLESS_NONE")

	var cleared_cnt: int = effective_profile.get_cleared_archetype_count()
	lbl_archetypes_header.text = tr("META_ARCHETYPES_HEADER").format({
		"cleared": cleared_cnt,
		"total": MetaProfile.ARCHETYPES.size()
	})

	for dept: String in MetaProfile.ARCHETYPES:
		var clear_num: int = int(effective_profile.archetype_clears.get(dept, 0))
		var dept_name: String = tr(String(DEPT_NAME_KEYS.get(dept, dept)))
		var al: Label = archetype_labels[dept] as Label
		al.text = tr("META_ARCHETYPE_COUNT").format({"dept": dept_name, "val": clear_num})
		var pill: PanelContainer = archetype_panels[dept] as PanelContainer
		if clear_num > 0:
			var dc: Color = AssetRegistry.get_dept_color(dept)
			UiStyleHelper.style_panel(pill, Color("#1E293B"), dc, 2, 8)
			al.add_theme_color_override("font_color", Color("#F8FAFC"))
		else:
			UiStyleHelper.style_panel(pill, Color("#0F172A"), Color("#334155"), 2, 8)
			al.add_theme_color_override("font_color", Color("#64748B"))

	_sync_achievement_cards(effective_profile, ach_catalog)

	var can_endless: bool = force_enable_endless or (effective_profile.total_victories > 0)
	btn_endless.disabled = not can_endless
	btn_endless.text = tr("META_BTN_ENDLESS") if can_endless else tr("META_BTN_ENDLESS_LOCKED")
	btn_close.text = tr("META_BTN_CLOSE")


func _sync_achievement_cards(profile: MetaProfile, ach_catalog: Array[Dictionary]) -> void:
	if ach_cards.size() != ach_catalog.size():
		for old_card: PanelContainer in ach_cards:
			old_card.queue_free()
		ach_cards.clear()
		_ach_card_refs.clear()

		for _i: int in range(ach_catalog.size()):
			var card: PanelContainer = UiStyleHelper.make_panel(Color("#0F172A"), Color("#334155"), 2, 12)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ach_grid.add_child(card)

			var vbox: VBoxContainer = VBoxContainer.new()
			vbox.add_theme_constant_override("separation", 4)
			card.add_child(vbox)

			var top_row: HBoxContainer = HBoxContainer.new()
			top_row.add_theme_constant_override("separation", 8)
			vbox.add_child(top_row)

			var title_lbl: Label = UiStyleHelper.make_label(17, Color("#FDE68A"))
			title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top_row.add_child(title_lbl)

			var badge_lbl: Label = UiStyleHelper.make_label(13, Color("#4ADE80"))
			top_row.add_child(badge_lbl)

			var desc_lbl: Label = UiStyleHelper.make_label(14, Color("#CBD5E1"))
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(desc_lbl)

			ach_cards.append(card)
			_ach_card_refs.append({
				"card": card,
				"title": title_lbl,
				"badge": badge_lbl,
				"desc": desc_lbl
			})

	var unlocked_in_catalog: int = 0
	for i: int in range(ach_catalog.size()):
		var ach: Dictionary = ach_catalog[i]
		var ach_id: String = String(ach.get("id", ""))
		var is_unlocked: bool = profile.is_achievement_unlocked(ach_id)
		if is_unlocked:
			unlocked_in_catalog += 1

		var refs: Dictionary = _ach_card_refs[i]
		var card: PanelContainer = refs["card"] as PanelContainer
		var title_lbl: Label = refs["title"] as Label
		var badge_lbl: Label = refs["badge"] as Label
		var desc_lbl: Label = refs["desc"] as Label

		title_lbl.text = tr(String(ach.get("title_key", "")))
		desc_lbl.text = tr(String(ach.get("desc_key", "")))
		badge_lbl.text = tr("META_ACH_UNLOCKED") if is_unlocked else tr("META_ACH_LOCKED")

		if is_unlocked:
			UiStyleHelper.style_panel(card, Color("#1E293B"), Color("#D97706"), 2, 12)
			title_lbl.add_theme_color_override("font_color", Color("#FDE68A"))
			badge_lbl.add_theme_color_override("font_color", Color("#4ADE80"))
			desc_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
		else:
			UiStyleHelper.style_panel(card, Color("#0F172A"), Color("#334155"), 2, 12)
			title_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
			badge_lbl.add_theme_color_override("font_color", Color("#64748B"))
			desc_lbl.add_theme_color_override("font_color", Color("#64748B"))

	lbl_ach_header.text = tr("META_ACH_HEADER").format({
		"unlocked": unlocked_in_catalog,
		"total": ach_catalog.size()
	})
