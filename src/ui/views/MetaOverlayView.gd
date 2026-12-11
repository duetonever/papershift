class_name MetaOverlayView
extends Control

signal endless_requested()
signal closed()

const STAT_SPECS: Array[Dictionary] = [
	{"key": "runs", "i18n": "META_STAT_RUNS", "color": Color("#E2E8F0")},
	{"key": "victories", "i18n": "META_STAT_VICTORIES", "color": Color("#4ADE80")},
	{"key": "impostors", "i18n": "META_STAT_IMPOSTORS", "color": Color("#FACC15")},
	{"key": "false_rejects", "i18n": "META_STAT_FALSE_REJECTS", "color": Color("#F87171")},
	{"key": "best_score", "i18n": "META_STAT_BEST_SCORE", "color": Color("#38BDF8")},
	{"key": "best_endless", "i18n": "META_STAT_BEST_ENDLESS", "color": Color("#F59E0B")}
]
const DEPT_NAME_KEYS: Dictionary = {
	"AUDIT": "DEPT_AUDIT", "COMPLY": "DEPT_COMPLY", "SEC": "DEPT_SEC",
	"PANTRY": "DEPT_PANTRY", "ARCHIVE": "DEPT_ARCHIVE"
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
var btn_endless: Button = null
var btn_close: Button = null

var _ach_card_refs: Array[Dictionary] = []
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
	if _built: return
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
	modal_panel.set_anchor(SIDE_LEFT, 0.08); modal_panel.set_anchor(SIDE_RIGHT, 0.92)
	modal_panel.set_anchor(SIDE_TOP, 0.06); modal_panel.set_anchor(SIDE_BOTTOM, 0.94)
	for s: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		modal_panel.set_offset(s, 0.0)
	backdrop.add_child(modal_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	modal_panel.add_child(root_vbox)

	lbl_title = UiStyleHelper.make_label(26, Color("#FDE68A"))
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(lbl_title)

	lbl_subtitle = UiStyleHelper.make_label(16, Color("#CBD5E1"))
	lbl_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vbox.add_child(lbl_subtitle)

	lbl_stats_header = UiStyleHelper.make_label(19, Color("#93C5FD"))
	root_vbox.add_child(lbl_stats_header)

	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.columns = 6
	stats_grid.add_theme_constant_override("h_separation", 10)
	stats_grid.add_theme_constant_override("v_separation", 8)
	root_vbox.add_child(stats_grid)
	for spec: Dictionary in STAT_SPECS:
		var sk: String = String(spec["key"])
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
		var vl: Label = UiStyleHelper.make_label(22, spec["color"] as Color)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(vl)
		stat_title_labels[sk] = tl
		stat_value_labels[sk] = vl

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
			hb.add_child(UiStyleHelper.make_icon(icon_tex, 22, AssetRegistry.get_dept_color(dept)))
		var al: Label = UiStyleHelper.make_label(15, Color("#E2E8F0"))
		hb.add_child(al)
		archetype_panels[dept] = pill
		archetype_labels[dept] = al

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

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	root_vbox.add_child(footer)
	btn_endless = UiStyleHelper.make_action_button(Color("#D97706"), 20, 50, "yellow")
	btn_endless.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_endless.pressed.connect(func() -> void: endless_requested.emit())
	footer.add_child(btn_endless)
	btn_close = UiStyleHelper.make_action_button(Color("#2563EB"), 20, 50, "blue")
	btn_close.custom_minimum_size = Vector2(220, 50)
	btn_close.pressed.connect(close)
	footer.add_child(btn_close)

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
	if _career_btn != null: _career_btn.text = tr("META_BTN_OPEN")
	if _last_profile != null: refresh(_last_profile, _last_catalog, _last_force_endless)

func bind_to_desk(desk: Control, profile: MetaProfile = null, ach_catalog: Array[Dictionary] = []) -> void:
	_ensure_built()
	if _bound_desk == desk: return
	_bound_desk = desk
	_last_profile = profile if profile != null else MetaProfile.new()
	if profile == null: _last_profile.load_from_file(MetaProfile.DEFAULT_PROFILE_PATH)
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
			open(_last_profile, _last_catalog, (gs_v is GameState) and (gs_v as GameState).phase == GameState.Phase.VICTORY)
		)
		status_row.add_child(_career_btn)
		status_row.move_child(_career_btn, maxi(0, status_row.get_child_count() - 5))
	for sig_pair: Array in [["state_synced", "_on_desk_synced"], ["player_feedback_event", "_on_desk_feedback"], ["battle_event_played", "_on_desk_battle_event"]]:
		if desk.has_signal(String(sig_pair[0])):
			desk.connect(String(sig_pair[0]), Callable(self, String(sig_pair[1])))

func _on_desk_synced(gs: GameState, _sel: int, _hl: int) -> void:
	refresh_locale()
	if gs != null and gs.day == 1 and gs.phase == GameState.Phase.SHOP_AND_ARRANGE and _run_recorded:
		_run_impostors = 0; _run_false_rejects = 0; _run_tamed = false; _run_best_score = 0; _run_recorded = false

func _on_desk_battle_event(ev: Dictionary) -> void:
	if String(ev.get("type", "")) == "IMPOSTOR_TAMED": _run_tamed = true

func _on_desk_feedback(kind: String, _payload: Dictionary) -> void:
	if kind == "reject_hit": _run_impostors += 1
	elif kind == "reject_miss": _run_false_rejects += 1
	elif kind == "battle_finished" and _bound_desk != null and _last_profile != null:
		var gs_v: Variant = _bound_desk.get("state")
		if not (gs_v is GameState): return
		var gs: GameState = gs_v as GameState
		_run_best_score = maxi(_run_best_score, int(gs.last_battle_result.get("final_score", 0)))
		if (gs.phase == GameState.Phase.VICTORY or gs.phase == GameState.Phase.GAME_OVER) and not _run_recorded:
			_run_recorded = true
			var dom_dept: String = MetaProfile.detect_primary_archetype_from_counts(gs.get_active_synergies())
			_last_profile.record_run_outcome({
				"victory": gs.phase == GameState.Phase.VICTORY,
				"day_reached": gs.day,
				"endless_day": gs.day if gs.day >= MetaProfile.ENDLESS_START_DAY else 0,
				"final_reputation": gs.reputation,
				"final_budget": gs.budget,
				"impostors_caught": _run_impostors,
				"false_rejects": _run_false_rejects,
				"tamed_impostor": _run_tamed,
				"max_single_day_score": _run_best_score,
				"primary_archetype": dom_dept
			}, _last_catalog)
			_last_profile.save_to_file(MetaProfile.DEFAULT_PROFILE_PATH)

func refresh(profile: MetaProfile, ach_catalog: Array[Dictionary], force_enable_endless: bool = false) -> void:
	_ensure_built()
	var p: MetaProfile = profile if profile != null else MetaProfile.new()
	_last_profile = p; _last_catalog = ach_catalog; _last_force_endless = force_enable_endless

	lbl_title.text = tr("META_OVERLAY_TITLE")
	lbl_subtitle.text = tr("META_OVERLAY_SUBTITLE")
	lbl_stats_header.text = tr("META_STATS_HEADER")
	for spec: Dictionary in STAT_SPECS:
		(stat_title_labels[String(spec["key"])] as Label).text = tr(String(spec["i18n"]))
	var stat_vals: Dictionary = {
		"runs": str(p.total_runs), "victories": str(p.total_victories),
		"impostors": str(p.total_impostors_caught), "false_rejects": str(p.total_false_rejects),
		"best_score": str(p.highest_single_day_score),
		"best_endless": tr("META_ENDLESS_DAY_VAL").format({"day": p.highest_endless_day}) if p.highest_endless_day >= MetaProfile.ENDLESS_START_DAY else tr("META_ENDLESS_NONE")
	}
	for k: String in stat_vals.keys():
		(stat_value_labels[k] as Label).text = String(stat_vals[k])

	lbl_archetypes_header.text = tr("META_ARCHETYPES_HEADER").format({"cleared": p.get_cleared_archetype_count(), "total": MetaProfile.ARCHETYPES.size()})
	for dept: String in MetaProfile.ARCHETYPES:
		var cnt: int = int(p.archetype_clears.get(dept, 0))
		var al: Label = archetype_labels[dept] as Label
		al.text = tr("META_ARCHETYPE_COUNT").format({"dept": tr(String(DEPT_NAME_KEYS.get(dept, dept))), "val": cnt})
		UiStyleHelper.style_panel(archetype_panels[dept] as PanelContainer, Color("#1E293B") if cnt > 0 else Color("#0F172A"), AssetRegistry.get_dept_color(dept) if cnt > 0 else Color("#334155"), 2, 8)
		al.add_theme_color_override("font_color", Color("#F8FAFC") if cnt > 0 else Color("#64748B"))

	_sync_achievement_cards(p, ach_catalog)
	var can_endless: bool = force_enable_endless or (p.total_victories > 0)
	btn_endless.disabled = not can_endless
	btn_endless.text = tr("META_BTN_ENDLESS") if can_endless else tr("META_BTN_ENDLESS_LOCKED")
	btn_close.text = tr("META_BTN_CLOSE")

func _sync_achievement_cards(profile: MetaProfile, ach_catalog: Array[Dictionary]) -> void:
	if ach_cards.size() != ach_catalog.size():
		for old: PanelContainer in ach_cards: old.queue_free()
		ach_cards.clear(); _ach_card_refs.clear()
		for _i: int in range(ach_catalog.size()):
			var card: PanelContainer = UiStyleHelper.make_panel(Color("#0F172A"), Color("#334155"), 2, 12)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ach_grid.add_child(card)
			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			card.add_child(vb)
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			vb.add_child(row)
			var tl: Label = UiStyleHelper.make_label(17, Color("#FDE68A"))
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(tl)
			var bl: Label = UiStyleHelper.make_label(13, Color("#4ADE80"))
			row.add_child(bl)
			var dl: Label = UiStyleHelper.make_label(14, Color("#CBD5E1"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(dl)
			ach_cards.append(card)
			_ach_card_refs.append({"card": card, "title": tl, "badge": bl, "desc": dl})

	var unlocked_cnt: int = 0
	for i: int in range(ach_catalog.size()):
		var ach: Dictionary = ach_catalog[i]
		var ok: bool = profile.is_achievement_unlocked(String(ach.get("id", "")))
		if ok: unlocked_cnt += 1
		var r: Dictionary = _ach_card_refs[i]
		var tl: Label = r["title"] as Label; var bl: Label = r["badge"] as Label; var dl: Label = r["desc"] as Label
		tl.text = tr(String(ach.get("title_key", "")))
		dl.text = tr(String(ach.get("desc_key", "")))
		bl.text = tr("META_ACH_UNLOCKED") if ok else tr("META_ACH_LOCKED")
		UiStyleHelper.style_panel(r["card"] as PanelContainer, Color("#1E293B") if ok else Color("#0F172A"), Color("#D97706") if ok else Color("#334155"), 2, 12)
		tl.add_theme_color_override("font_color", Color("#FDE68A") if ok else Color("#94A3B8"))
		bl.add_theme_color_override("font_color", Color("#4ADE80") if ok else Color("#64748B"))
		dl.add_theme_color_override("font_color", Color("#E2E8F0") if ok else Color("#64748B"))
	lbl_ach_header.text = tr("META_ACH_HEADER").format({"unlocked": unlocked_cnt, "total": ach_catalog.size()})
