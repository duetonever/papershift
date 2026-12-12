class_name DeskStage3D
extends Node3D

const PREFS_PATH: String = "user://display_prefs.cfg"; const TRIANGLE_BUDGET_MAX: int = 15000; const DRAW_CALL_BUDGET_MAX: int = 40; const SLOT_SPACING: float = 1.32
const SLOT_Z: float = 0.55; var camera: Camera3D = null; var sun_light: DirectionalLight3D = null; var world_env: WorldEnvironment = null
var slot_trays: Array[SlotTray3D] = []; var stamp_prop: StampProp3D = null; var boss_shields: Array[MeshInstance3D] = []; var board_fx: BoardFx3D = null
var _desk_3d_enabled: bool = true; var _built: bool = false; var _bound_desk: Control = null; var _toggle_btn: Button = null; var _window_spacer: Control = null

func _ready() -> void:
	_ensure_built()

func _ensure_built() -> void:
	if _built: return
	_built = true; world_env = WorldEnvironment.new(); var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("#0F172A")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#CBD5E1"); env.ambient_light_energy = 0.45
	env.ssao_enabled = false; env.ssil_enabled = false; env.glow_enabled = false; env.sdfgi_enabled = false; env.volumetric_fog_enabled = false
	world_env.environment = env; add_child(world_env); sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color("#FFF7ED"); sun_light.light_energy = 1.1; sun_light.shadow_enabled = false; sun_light.rotation_degrees = Vector3(-48.0, 26.0, 0.0)
	add_child(sun_light); camera = Camera3D.new(); camera.fov = 32.0; camera.near = 0.1; camera.far = 40.0; camera.current = true; add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 5.45, 6.0), Vector3(0.0, 0.35, -0.53), Vector3.UP); _build_desk_environment(); _build_five_slot_trays()
	_build_boss_rule_shields()

func _build_desk_environment() -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var slate: Color = Color("#1E293B"); var ink: Color = Color("#0F172A")
	var steel: Color = Color("#334155"); var brass: Color = Color("#D97706"); var paper: Color = Color("#F8FAFC")
	put(st, box(Vector3(11.6, 0.28, 6.7)), Vector3(0.0, -0.14, 0.0), slate); put(st, box(Vector3(7.7, 0.36, 2.36)), Vector3(0.0, 0.18, SLOT_Z), steel)
	put(st, box(Vector3(7.4, 0.04, 2.08)), Vector3(0.0, 0.38, SLOT_Z), slate); put(st, box(Vector3(7.7, 0.055, 0.09)), Vector3(0.0, 0.40, SLOT_Z + 1.14), brass)
	put(st, box(Vector3(7.7, 0.08, 0.09)), Vector3(0.0, 0.42, SLOT_Z - 1.12), Color("#475569"))
	for sx: float in [-3.7, 3.7]:
		for sz: float in [SLOT_Z - 1.0, SLOT_Z + 1.0]:
			put(st, box(Vector3(0.18, 0.12, 0.18)), Vector3(sx, 0.06, sz), ink)
	var floor_m: BoxMesh = box(Vector3(0.74, 0.045, 0.66)); var side_m: BoxMesh = box(Vector3(0.07, 0.18, 0.74)); var back_m: BoxMesh = box(Vector3(0.86, 0.20, 0.07))
	var lip_m: BoxMesh = box(Vector3(0.86, 0.08, 0.06))
	for i: int in range(GameState.SLOT_COUNT):
		var x: float = (float(i) - 2.0) * SLOT_SPACING; put(st, floor_m, Vector3(x, 0.22, SLOT_Z), ink); put(st, side_m, Vector3(x - 0.40, 0.29, SLOT_Z), steel)
		put(st, side_m, Vector3(x + 0.40, 0.29, SLOT_Z), steel); put(st, back_m, Vector3(x, 0.31, SLOT_Z - 0.36), Color("#475569"))
		put(st, lip_m, Vector3(x, 0.25, SLOT_Z + 0.38), brass)
	var sheet: BoxMesh = box(Vector3(0.72, 0.07, 0.92)); put(st, sheet, Vector3(-4.35, 0.04, 0.15), paper, Vector3(0.0, 12.0, 0.0))
	put(st, sheet, Vector3(-4.28, 0.12, 0.20), paper, Vector3(0.0, -8.0, 0.0)); put(st, cyl(0.22, 0.26, 0.07, 10), Vector3(-4.15, 0.04, -1.15), steel)
	put(st, cyl(0.035, 0.045, 0.72, 8), Vector3(-4.15, 0.42, -1.15), brass)
	put(st, cyl(0.16, 0.30, 0.22, 10), Vector3(-3.95, 0.82, -1.02), brass, Vector3(16.0, 0.0, -22.0))
	put(st, sphere(0.07, 0.12, 8, 4), Vector3(-3.88, 0.70, -1.08), Color("#FEF9C3")); put(st, cyl(0.13, 0.11, 0.22, 10), Vector3(4.35, 0.16, -0.85), brass)
	put(st, box(Vector3(0.05, 0.16, 0.05)), Vector3(4.52, 0.20, -0.85), steel); add_child(make_mesh(st.commit(), flat_mat(Color.WHITE, 0.78, 0.05, true)))
	stamp_prop = StampProp3D.new(); stamp_prop.position = Vector3(4.05, 0.0, 0.55); stamp_prop.rotation_degrees = Vector3(0.0, -16.0, 0.0); add_child(stamp_prop)

func _build_five_slot_trays() -> void:
	slot_trays.clear()
	for i: int in range(GameState.SLOT_COUNT):
		var tray: SlotTray3D = SlotTray3D.new(); tray.slot_index = i; tray.position = Vector3((float(i) - 2.0) * SLOT_SPACING, 0.22, SLOT_Z)
		add_child(tray); slot_trays.append(tray)

func _build_boss_rule_shields() -> void:
	boss_shields.clear(); var shield_mat: StandardMaterial3D = flat_mat(Color("#D97706"), 0.45, 0.35); var shield_mesh: CylinderMesh = cyl(0.34, 0.34, 0.07, 6)
	for x_pos: float in [-0.58, 0.58]:
		var sh: MeshInstance3D = make_mesh(shield_mesh, shield_mat, Vector3(x_pos, 0.85, -0.78)); sh.rotation_degrees = Vector3(72.0, 0.0, 0.0); sh.visible = false
		add_child(sh); boss_shields.append(sh)

func bind_to_desk(desk: Control) -> void:
	_ensure_built()
	if _bound_desk == desk: return
	_bound_desk = desk; _load_pref(); var roster_node: Variant = desk.get("roster_queue_view")
	if roster_node is Control and (roster_node as Control).get_parent() != null:
		var roster_ctrl: Control = roster_node as Control; _window_spacer = Control.new()
		_window_spacer.name = "Stage3DWindowSpacer"; _window_spacer.custom_minimum_size = Vector2(0, 165); _window_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		roster_ctrl.get_parent().add_child(_window_spacer); roster_ctrl.get_parent().move_child(_window_spacer, roster_ctrl.get_index())
	var top_bar_var: Variant = desk.get("top_bar_view")
	if top_bar_var is TopBarView:
		var status_row: HBoxContainer = (top_bar_var as TopBarView).get_status_row(); _toggle_btn = Button.new()
		_toggle_btn.name = "BtnToggle3D"; _toggle_btn.custom_minimum_size = Vector2(104, 36)
		_toggle_btn.pressed.connect(func() -> void: set_3d_enabled(not _desk_3d_enabled, true)); status_row.add_child(_toggle_btn)
		status_row.move_child(_toggle_btn, maxi(0, status_row.get_child_count() - 5))
	if desk.has_signal("state_synced"):
		desk.connect("state_synced", Callable(self, "_on_desk_state_synced"))
	if board_fx == null:
		board_fx = BoardFx3D.new(); add_child(board_fx)
	board_fx.bind_to_stage_and_desk(self, desk); set_3d_enabled(_desk_3d_enabled, false)

func _on_desk_state_synced(state: GameState, selected_slot: int, highlighted_slot: int) -> void:
	sync_from_state(state, selected_slot, highlighted_slot); _refresh_toggle_label()

func sync_from_state(state: GameState, selected_slot: int, highlighted_slot: int) -> void:
	_ensure_built()
	if state == null: return
	for i: int in range(mini(slot_trays.size(), state.slots.size())):
		slot_trays[i].sync_slot(state.slots[i], selected_slot == i, highlighted_slot == i)
	var boss_sh_count: int = int(state.current_encounter.get("boss_rule_shields", 0))
	for b_i: int in range(boss_shields.size()):
		boss_shields[b_i].visible = (b_i < boss_sh_count)

func set_3d_enabled(enabled: bool, persist: bool = true) -> void:
	_ensure_built(); _desk_3d_enabled = enabled; visible = enabled
	if camera != null: camera.current = enabled
	if _window_spacer != null: _window_spacer.visible = enabled
	if _bound_desk != null:
		var bg_var: Variant = _bound_desk.get("bg_rect")
		if bg_var is ColorRect: (bg_var as ColorRect).visible = not enabled
		_apply_panel_translucency(0.86 if enabled else 1.0)
	_refresh_toggle_label()
	if persist: _save_pref()

func is_3d_enabled() -> bool: return _desk_3d_enabled
func get_toggle_button() -> Button: return _toggle_btn
func get_slot_tray(idx: int) -> SlotTray3D:
	_ensure_built(); return slot_trays[idx] if (idx >= 0 and idx < slot_trays.size()) else null
func get_total_estimated_triangles() -> int: _ensure_built(); return _count_visible_metric(self, true)
func get_estimated_draw_calls() -> int: _ensure_built(); return _count_visible_metric(self, false)

func _count_visible_metric(node: Node, count_tris: bool) -> int:
	if node is Node3D and not (node as Node3D).visible: return 0
	var total: int = 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var m: Mesh = (node as MeshInstance3D).mesh; total += (m.get_faces().size() / 3) if count_tris else maxi(1, m.get_surface_count())
	for ch: Node in node.get_children():
		total += _count_visible_metric(ch, count_tris)
	return total

func _refresh_toggle_label() -> void:
	if _toggle_btn != null:
		_toggle_btn.text = tr("STAGE3D_TOGGLE_ON" if _desk_3d_enabled else "STAGE3D_TOGGLE_OFF")

func _apply_panel_translucency(alpha_val: float) -> void:
	if _bound_desk == null: return
	for prop_name: String in ["top_bar_view", "shop_window_view", "crisis_panel_view", "roster_queue_view"]:
		var node_v: Variant = _bound_desk.get(prop_name)
		if node_v is PanelContainer and (node_v as PanelContainer).has_theme_stylebox_override("panel"):
			var sb: StyleBox = (node_v as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat: (sb as StyleBoxFlat).bg_color.a = alpha_val

func _load_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		_desk_3d_enabled = bool(cfg.get_value("display", "desk_3d_enabled", true))

func _save_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new(); cfg.set_value("display", "desk_3d_enabled", _desk_3d_enabled); cfg.save(PREFS_PATH)

static func box(sz: Vector3) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new(); m.size = sz; return m

static func cyl(top_r: float, bot_r: float, h: float, segs: int = 12) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new(); m.top_radius = top_r; m.bottom_radius = bot_r; m.height = h; m.radial_segments = segs; return m

static func sphere(r: float, h: float, segs: int = 12, rings: int = 6, hemi: bool = false) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new(); m.radius = r; m.height = h; m.radial_segments = segs; m.rings = rings; m.is_hemisphere = hemi; return m

static func flat_mat(col: Color, rough: float = 0.78, metal: float = 0.05, use_vcol: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal; m.vertex_color_use_as_albedo = use_vcol; return m

static func make_mesh(mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi

static func put(st: SurfaceTool, src_mesh: Mesh, pos: Vector3, col: Color, euler_deg: Vector3 = Vector3.ZERO) -> void:
	var basis: Basis = Basis.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z))) if euler_deg != Vector3.ZERO else Basis.IDENTITY
	append_colored(st, src_mesh, Transform3D(basis, pos), col)

static func append_colored(st: SurfaceTool, src_mesh: Mesh, xform: Transform3D, col: Color) -> void:
	var mdt: MeshDataTool = MeshDataTool.new(); var arr_mesh: ArrayMesh = ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src_mesh.surface_get_arrays(0))
	if mdt.create_from_surface(arr_mesh, 0) != OK: return
	for fi: int in range(mdt.get_face_count()):
		for k: int in range(3):
			var vi: int = mdt.get_face_vertex(fi, k); st.set_color(col); st.set_normal((xform.basis * mdt.get_vertex_normal(vi)).normalized())
			st.add_vertex(xform * mdt.get_vertex(vi))
