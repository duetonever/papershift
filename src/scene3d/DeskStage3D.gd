class_name DeskStage3D
extends Node3D

const PREFS_PATH: String = "user://display_prefs.cfg"
const TRIANGLE_BUDGET_MAX: int = 15000
const DRAW_CALL_BUDGET_MAX: int = 40
const SLOT_SPACING: float = 1.32
const SLOT_Z: float = 0.55

var camera: Camera3D = null
var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var slot_trays: Array[SlotTray3D] = []
var stamp_prop: StampProp3D = null
var boss_shields: Array[MeshInstance3D] = []
var board_fx: BoardFx3D = null

var _desk_3d_enabled: bool = true
var _built: bool = false
var _bound_desk: Control = null
var _toggle_btn: Button = null
var _window_spacer: Control = null


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	# WorldEnvironment: clean flat-shaded ambiance, ZERO WebGL2 post-FX killers
	world_env = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F172A")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CBD5E1")
	env.ambient_light_energy = 0.45
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.glow_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	world_env.environment = env
	add_child(world_env)

	# Single warm-white DirectionalLight3D (no real-time shadow map; pawns use Blob Shadows)
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color("#FFF7ED")
	sun_light.light_energy = 1.1
	sun_light.shadow_enabled = false
	sun_light.rotation_degrees = Vector3(-48.0, 26.0, 0.0)
	add_child(sun_light)

	# Fixed 38.0 deg overhead camera (ART_BIBLE: 35-42 deg pitch, FOV 32 deg)
	camera = Camera3D.new()
	camera.fov = 32.0
	camera.near = 0.1
	camera.far = 40.0
	camera.current = true
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 5.45, 6.0), Vector3(0.0, 0.35, -0.53), Vector3.UP)

	_build_desk_environment()
	_build_five_slot_trays()
	_build_boss_rule_shields()


func _build_desk_environment() -> void:
	# Batch entire static desk + blotter + rails + lamp + papers + mug + 5 slot felt wells into ONE draw call!
	var env_mat: StandardMaterial3D = StandardMaterial3D.new()
	env_mat.roughness = 0.78
	env_mat.metallic = 0.05
	env_mat.vertex_color_use_as_albedo = true

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var desk_top: BoxMesh = BoxMesh.new()
	desk_top.size = Vector3(11.5, 0.24, 6.5)
	_append_colored(st, desk_top, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.12, 0.0)), Color("#1E293B"))

	var blotter: BoxMesh = BoxMesh.new()
	blotter.size = Vector3(7.1, 0.025, 1.55)
	_append_colored(st, blotter, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.012, SLOT_Z)), Color("#172536"))

	var rail: BoxMesh = BoxMesh.new()
	rail.size = Vector3(7.24, 0.035, 0.06)
	_append_colored(st, rail, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.018, SLOT_Z + 0.80)), Color("#334155"))
	_append_colored(st, rail, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.018, SLOT_Z - 0.80)), Color("#334155"))

	# 5 recessed slot felt wells batched into the single desk mesh (saves 5 draw calls!)
	var well_mesh: BoxMesh = BoxMesh.new()
	well_mesh.size = Vector3(0.92, 0.03, 0.86)
	for i: int in range(GameState.SLOT_COUNT):
		var x_pos: float = (float(i) - 2.0) * SLOT_SPACING
		_append_colored(st, well_mesh, Transform3D(Basis.IDENTITY, Vector3(x_pos, 0.102, SLOT_Z)), Color("#0F172A"))

	# Left paper stack props
	var paper_mesh: BoxMesh = BoxMesh.new()
	paper_mesh.size = Vector3(0.76, 0.08, 0.98)
	_append_colored(st, paper_mesh, Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(12.0), 0.0)), Vector3(-4.15, 0.04, 0.20)), Color("#F8FAFC"))
	_append_colored(st, paper_mesh, Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(-7.0), 0.0)), Vector3(-4.10, 0.11, 0.24)), Color("#F8FAFC"))

	# Left-rear stylized desk lamp silhouette + right ceramic coffee mug
	var lamp_base: CylinderMesh = CylinderMesh.new()
	lamp_base.top_radius = 0.24
	lamp_base.bottom_radius = 0.28
	lamp_base.height = 0.08
	lamp_base.radial_segments = 12
	_append_colored(st, lamp_base, Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.04, -1.05)), Color("#334155"))

	var lamp_stem: CylinderMesh = CylinderMesh.new()
	lamp_stem.top_radius = 0.04
	lamp_stem.bottom_radius = 0.05
	lamp_stem.height = 0.85
	lamp_stem.radial_segments = 8
	_append_colored(st, lamp_stem, Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.46, -1.05)), Color("#D97706"))

	var lamp_shade: CylinderMesh = CylinderMesh.new()
	lamp_shade.top_radius = 0.14
	lamp_shade.bottom_radius = 0.32
	lamp_shade.height = 0.26
	lamp_shade.radial_segments = 12
	_append_colored(st, lamp_shade, Transform3D(Basis.from_euler(Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-24.0))), Vector3(-3.82, 0.86, -0.92)), Color("#D97706"))

	var mug_mesh: CylinderMesh = CylinderMesh.new()
	mug_mesh.top_radius = 0.15
	mug_mesh.bottom_radius = 0.13
	mug_mesh.height = 0.28
	mug_mesh.radial_segments = 12
	_append_colored(st, mug_mesh, Transform3D(Basis.IDENTITY, Vector3(4.15, 0.14, -0.65)), Color("#D97706"))

	add_child(_make_mesh(st.commit(), env_mat, Vector3.ZERO))

	# Right desk physical rubber stamp prop (2 draw calls: ink pad + animated stamp body)
	stamp_prop = StampProp3D.new()
	stamp_prop.position = Vector3(4.05, 0.0, 0.55)
	stamp_prop.rotation_degrees = Vector3(0.0, -16.0, 0.0)
	add_child(stamp_prop)


func _build_five_slot_trays() -> void:
	slot_trays.clear()
	for i: int in range(GameState.SLOT_COUNT):
		var tray: SlotTray3D = SlotTray3D.new()
		tray.slot_index = i
		var x_pos: float = (float(i) - 2.0) * SLOT_SPACING
		tray.position = Vector3(x_pos, 0.02, SLOT_Z)
		add_child(tray)
		slot_trays.append(tray)


func _build_boss_rule_shields() -> void:
	boss_shields.clear()
	var shield_mat: StandardMaterial3D = _flat_mat(Color("#D97706"), 0.45, 0.35)
	var shield_mesh: CylinderMesh = CylinderMesh.new()
	shield_mesh.top_radius = 0.34
	shield_mesh.bottom_radius = 0.34
	shield_mesh.height = 0.07
	shield_mesh.radial_segments = 6
	for i: int in range(2):
		var sx: float = -0.58 if i == 0 else 0.58
		var sh: MeshInstance3D = _make_mesh(shield_mesh, shield_mat, Vector3(sx, 0.85, -0.78))
		sh.rotation_degrees = Vector3(72.0, 0.0, 0.0)
		sh.visible = false
		add_child(sh)
		boss_shields.append(sh)


func bind_to_desk(desk: Control) -> void:
	_ensure_built()
	if _bound_desk == desk:
		return
	_bound_desk = desk
	_load_pref()

	var roster_node: Variant = desk.get("roster_queue_view")
	if roster_node is Control:
		var roster_ctrl: Control = roster_node as Control
		var parent_box: Node = roster_ctrl.get_parent()
		if parent_box != null:
			_window_spacer = Control.new()
			_window_spacer.name = "Stage3DWindowSpacer"
			_window_spacer.custom_minimum_size = Vector2(0, 165)
			_window_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent_box.add_child(_window_spacer)
			parent_box.move_child(_window_spacer, roster_ctrl.get_index())

	var top_bar_var: Variant = desk.get("top_bar_view")
	if top_bar_var is TopBarView:
		var status_row: HBoxContainer = (top_bar_var as TopBarView).get_status_row()
		_toggle_btn = Button.new()
		_toggle_btn.name = "BtnToggle3D"
		_toggle_btn.custom_minimum_size = Vector2(104, 36)
		_toggle_btn.pressed.connect(func() -> void: set_3d_enabled(not _desk_3d_enabled, true))
		status_row.add_child(_toggle_btn)
		status_row.move_child(_toggle_btn, maxi(0, status_row.get_child_count() - 5))

	if desk.has_signal("state_synced"):
		desk.connect("state_synced", Callable(self, "_on_desk_state_synced"))

	if board_fx == null:
		board_fx = BoardFx3D.new()
		add_child(board_fx)
	board_fx.bind_to_stage_and_desk(self, desk)

	set_3d_enabled(_desk_3d_enabled, false)


func _on_desk_state_synced(state: GameState, selected_slot: int, highlighted_slot: int) -> void:
	sync_from_state(state, selected_slot, highlighted_slot)
	_refresh_toggle_label()


func sync_from_state(state: GameState, selected_slot: int, highlighted_slot: int) -> void:
	_ensure_built()
	if state == null:
		return
	for i: int in range(mini(slot_trays.size(), state.slots.size())):
		var unit_snap: Dictionary = state.slots[i]
		slot_trays[i].sync_slot(unit_snap, selected_slot == i, highlighted_slot == i)

	var boss_sh_count: int = int(state.current_encounter.get("boss_rule_shields", 0))
	for b_i: int in range(boss_shields.size()):
		boss_shields[b_i].visible = (b_i < boss_sh_count)


func set_3d_enabled(enabled: bool, persist: bool = true) -> void:
	_ensure_built()
	_desk_3d_enabled = enabled
	visible = enabled
	if camera != null:
		camera.current = enabled
	if _window_spacer != null:
		_window_spacer.visible = enabled
	if _bound_desk != null:
		var bg_var: Variant = _bound_desk.get("bg_rect")
		if bg_var is ColorRect:
			(bg_var as ColorRect).visible = not enabled
		_apply_panel_translucency(0.86 if enabled else 1.0)
	_refresh_toggle_label()
	if persist:
		_save_pref()


func is_3d_enabled() -> bool:
	return _desk_3d_enabled


func get_toggle_button() -> Button:
	return _toggle_btn


func get_slot_tray(idx: int) -> SlotTray3D:
	_ensure_built()
	if idx >= 0 and idx < slot_trays.size():
		return slot_trays[idx]
	return null


func get_total_estimated_triangles() -> int:
	_ensure_built()
	return _count_visible_triangles(self)


func get_estimated_draw_calls() -> int:
	_ensure_built()
	return _count_visible_draw_calls(self)


func _count_visible_triangles(node: Node) -> int:
	if node is Node3D and not (node as Node3D).visible:
		return 0
	var total: int = 0
	if node is MeshInstance3D:
		var m: Mesh = (node as MeshInstance3D).mesh
		if m != null:
			total += m.get_faces().size() / 3
	for ch: Node in node.get_children():
		total += _count_visible_triangles(ch)
	return total


func _count_visible_draw_calls(node: Node) -> int:
	if node is Node3D and not (node as Node3D).visible:
		return 0
	var count: int = 0
	if node is MeshInstance3D:
		var m: Mesh = (node as MeshInstance3D).mesh
		if m != null:
			count += maxi(1, m.get_surface_count())
	for ch: Node in node.get_children():
		count += _count_visible_draw_calls(ch)
	return count


func _refresh_toggle_label() -> void:
	if _toggle_btn != null:
		_toggle_btn.text = tr("STAGE3D_TOGGLE_ON") if _desk_3d_enabled else tr("STAGE3D_TOGGLE_OFF")


func _apply_panel_translucency(alpha_val: float) -> void:
	if _bound_desk == null:
		return
	for prop_name: String in ["top_bar_view", "shop_window_view", "crisis_panel_view", "roster_queue_view"]:
		var node_v: Variant = _bound_desk.get(prop_name)
		if node_v is PanelContainer:
			var panel: PanelContainer = node_v as PanelContainer
			if panel.has_theme_stylebox_override("panel"):
				var sb: StyleBox = panel.get_theme_stylebox("panel")
				if sb is StyleBoxFlat:
					var flat: StyleBoxFlat = sb as StyleBoxFlat
					flat.bg_color.a = alpha_val


func _load_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		_desk_3d_enabled = bool(cfg.get_value("display", "desk_3d_enabled", true))


func _save_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("display", "desk_3d_enabled", _desk_3d_enabled)
	cfg.save(PREFS_PATH)


func _append_colored(st: SurfaceTool, src_mesh: Mesh, xform: Transform3D, col: Color) -> void:
	var mdt: MeshDataTool = MeshDataTool.new()
	var arr_mesh: ArrayMesh = ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src_mesh.surface_get_arrays(0))
	if mdt.create_from_surface(arr_mesh, 0) != OK:
		return
	for fi: int in range(mdt.get_face_count()):
		for k: int in range(3):
			var vi: int = mdt.get_face_vertex(fi, k)
			st.set_color(col)
			st.set_normal((xform.basis * mdt.get_vertex_normal(vi)).normalized())
			st.add_vertex(xform * mdt.get_vertex(vi))


func _flat_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
