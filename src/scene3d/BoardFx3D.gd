class_name BoardFx3D
extends Node3D

const MAX_CONCURRENT_FX: int = 3
const COL_AUDIT: Color = Color("#2563EB")
const COL_COMPLY: Color = Color("#C53030")
const COL_SEC: Color = Color("#16A34A")
const COL_PANTRY: Color = Color("#D97706")
const COL_ARCHIVE: Color = Color("#7C3AED")
const COL_ALERT: Color = Color("#DC2626")
const COL_GOLD_LIGHT: Color = Color("#FEF9C3")
const COL_SHIELD: Color = Color("#38BDF8")
const DESK_SIGNALS: Array[Array] = [
	["player_feedback_event", "_on_player_feedback_event"],
	["battle_event_played", "_on_battle_event_played"],
	["state_synced", "_on_state_synced"],
]

var _stage: DeskStage3D = null
var _desk: Control = null
var _cam_rest_pos: Vector3 = Vector3.ZERO
var _cam_rest_captured: bool = false
var _shake_tween: Tween = null
var _active_fx_nodes: Array[Node3D] = []
var _active_fx_tweens: Dictionary = {}
var _remaining_boss_shields_playback: int = -1

var _meshes_built: bool = false
var _ring_mesh: TorusMesh = null
var _dual_ring_mesh: ArrayMesh = null
var _folder_mesh: BoxMesh = null
var _arc_orb_mesh: SphereMesh = null
var _dome_mesh: SphereMesh = null
var _shatter_mesh: ArrayMesh = null
var _skull_quad_mesh: QuadMesh = null


func _exit_tree() -> void:
	unbind()
	clear_active_fx()


func bind_to_stage_and_desk(stage: DeskStage3D, desk: Control) -> void:
	if stage == null or desk == null or (_stage == stage and _desk == desk):
		return
	unbind()
	_stage = stage; _desk = desk; _remaining_boss_shields_playback = -1
	_ensure_meshes()
	if _stage.camera != null:
		_cam_rest_pos = _stage.camera.position
		_cam_rest_captured = true
	_toggle_desk_signals(true)


func unbind() -> void:
	if _desk != null and is_instance_valid(_desk):
		_toggle_desk_signals(false)
	_kill_shake_tween()
	_desk = null; _stage = null; _cam_rest_captured = false; _remaining_boss_shields_playback = -1


func _toggle_desk_signals(do_connect: bool) -> void:
	for pair: Array in DESK_SIGNALS:
		var sig: String = String(pair[0])
		var cb: Callable = Callable(self, String(pair[1]))
		if not _desk.has_signal(sig):
			continue
		var connected: bool = _desk.is_connected(sig, cb)
		if do_connect and not connected:
			_desk.connect(sig, cb)
		elif not do_connect and connected:
			_desk.disconnect(sig, cb)


func clear_active_fx() -> void:
	_kill_shake_tween()
	for tw_var: Variant in _active_fx_tweens.values():
		if tw_var is Tween and is_instance_valid(tw_var):
			(tw_var as Tween).kill()
	_active_fx_tweens.clear()
	for node: Node3D in _active_fx_nodes:
		if node != null and is_instance_valid(node):
			node.visible = false
			node.queue_free()
	_active_fx_nodes.clear()


func get_active_fx_count() -> int:
	var alive: int = 0
	for node: Node3D in _active_fx_nodes:
		if node != null and is_instance_valid(node) and node.visible:
			alive += 1
	return alive


func play_camera_micro_shake(intensity: float = 0.06, duration: float = 0.06) -> void:
	if _stage == null or _stage.camera == null or not _stage.is_3d_enabled() or not is_inside_tree():
		return
	if not _cam_rest_captured:
		_cam_rest_pos = _stage.camera.position
		_cam_rest_captured = true
	_kill_shake_tween()
	_stage.camera.position = _cam_rest_pos
	var third: float = maxf(0.015, duration / 3.0)
	_shake_tween = create_tween()
	_shake_tween.tween_property(_stage.camera, "position", _cam_rest_pos + Vector3(0.0, -intensity, 0.0), third).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shake_tween.tween_property(_stage.camera, "position", _cam_rest_pos + Vector3(0.0, intensity * 0.5, 0.0), third).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_shake_tween.tween_property(_stage.camera, "position", _cam_rest_pos, third).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shake_tween.finished.connect(func() -> void: _shake_tween = null; _restore_camera_rest())


func _on_state_synced(state_snap: GameState, _selected_slot: int, _highlighted_slot: int) -> void:
	if state_snap == null or _stage == null:
		return
	if state_snap.phase == GameState.Phase.BATTLE_SIMULATION:
		if _remaining_boss_shields_playback >= 0:
			for b_i: int in range(_stage.boss_shields.size()):
				_stage.boss_shields[b_i].visible = (b_i < _remaining_boss_shields_playback)
	else:
		_remaining_boss_shields_playback = -1
		_clear_tray_shields()


func _on_player_feedback_event(event_kind: String, payload: Dictionary) -> void:
	if _stage == null:
		return
	var stage_3d_active: bool = _stage.is_3d_enabled() and is_inside_tree()
	match event_kind:
		"hire":
			if not stage_3d_active: return
			var tray: SlotTray3D = _stage.get_slot_tray(int(payload.get("slot", -1)))
			if tray != null:
				tray.get_pawn().play_hire_drop()
				_spawn_fade_fx(_ring_mesh, tray.position + Vector3(0.0, 0.12, 0.0), COL_GOLD_LIGHT, 0.85, Vector3(0.65, 0.5, 0.65), Vector3(1.55, 0.5, 1.55), 0.26)
		"swap":
			if not stage_3d_active: return
			var from_idx: int = int(payload.get("from", -1))
			var to_idx: int = int(payload.get("to", -1))
			var tray_a: SlotTray3D = _stage.get_slot_tray(from_idx)
			var tray_b: SlotTray3D = _stage.get_slot_tray(to_idx)
			if tray_a != null and tray_b != null and from_idx != to_idx:
				var delta: Vector3 = tray_b.position - tray_a.position
				tray_a.get_pawn().play_swap_arc(delta, 0.42)
				tray_b.get_pawn().play_swap_arc(-delta, -0.42)
				_spawn_fade_fx(_ring_mesh, tray_b.position + Vector3(0.0, 0.12, 0.0), COL_PANTRY, 0.85, Vector3(0.65, 0.5, 0.65), Vector3(1.55, 0.5, 1.55), 0.22)
		"reject_hit", "reject_miss":
			var is_hit: bool = (event_kind == "reject_hit")
			if stage_3d_active:
				if _stage.stamp_prop != null: _stage.stamp_prop.play_stamp_slam(is_hit)
				play_camera_micro_shake(0.08 if is_hit else 0.05, 0.06)
			if _desk != null:
				var shop_var: Variant = _desk.get("shop_window_view")
				if shop_var is ShopWindowView:
					(shop_var as ShopWindowView).play_reject_stamp_fx(int(payload.get("shop_idx", -1)), is_hit)
		"battle_finished":
			_remaining_boss_shields_playback = -1
			_clear_tray_shields()


func _on_battle_event_played(ev: Dictionary) -> void:
	if _stage == null or not _stage.is_3d_enabled() or not is_inside_tree():
		return
	var ev_type: String = String(ev.get("type", ""))
	var slot_idx: int = int(ev.get("slot", -1))
	var tray: SlotTray3D = _stage.get_slot_tray(slot_idx)
	var target_tray: SlotTray3D = _stage.get_slot_tray(int(ev.get("target_slot", -1)))
	match ev_type:
		"UNIT_ACT", "UNIT_BUDGET":
			if tray != null: tray.get_pawn().play_action_lunge()
		"SEC_CHAIN":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				var src_tray: SlotTray3D = _stage.get_slot_tray(slot_idx - 1)
				if src_tray != null:
					_spawn_arc_projectile(src_tray.position + Vector3(0.0, 0.45, 0.0), tray.position + Vector3(0.0, 0.45, 0.0), COL_SEC, false, 0.24)
		"PANTRY_COFFEE":
			if tray != null: tray.get_pawn().play_action_lunge()
			if target_tray != null:
				_spawn_fade_fx(_ring_mesh, target_tray.position + Vector3(0.0, 0.14, 0.0), COL_PANTRY, 0.90, Vector3(0.85, 0.9, 0.85), Vector3(1.35, 1.2, 1.35), 0.34, Vector3(0.0, 0.82, 0.0))
		"PANTRY_TEAM", "PANTRY_OVERDRIVE":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				_spawn_fade_fx(_ring_mesh, tray.position + Vector3(0.0, 0.14, 0.0), COL_PANTRY, 0.90, Vector3(0.85, 0.9, 0.85), Vector3(1.35, 1.2, 1.35), 0.30, Vector3(0.0, 0.82, 0.0))
		"ARCHIVE_HANDOFF":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				if target_tray != null:
					_spawn_arc_projectile(tray.position + Vector3(0.0, 0.50, 0.0), target_tray.position + Vector3(0.0, 0.50, 0.0), COL_ARCHIVE, true, 0.28)
		"OPENING_SHIELD":
			if tray != null:
				tray.set_shield_visible(true)
				_spawn_fade_fx(_ring_mesh, tray.position + Vector3(0.0, 0.15, 0.0), COL_SHIELD, 0.85, Vector3(0.65, 0.5, 0.65), Vector3(1.55, 0.5, 1.55), 0.24)
		"IMPOSTOR_STEAL", "IMPOSTOR_SABOTAGE", "IMPOSTOR_DEFECT":
			if tray != null:
				tray.get_pawn().play_betrayal_shake()
				_spawn_betrayal_alert(tray.position + Vector3(0.0, 0.92, 0.0))
			play_camera_micro_shake(0.07, 0.06)
		"IMPOSTOR_TAMED":
			if tray != null:
				tray.get_pawn().play_tamed_flash()
				_spawn_fade_fx(_dual_ring_mesh, tray.position + Vector3(0.0, 0.15, 0.0), Color.WHITE, 0.95, Vector3(0.7, 0.7, 0.7), Vector3(1.55, 1.4, 1.55), 0.34, Vector3(0.0, 0.52, 0.0), Vector3(0.0, 120.0, 0.0), true)
		"CRISIS_HIT", "CRISIS_MEDIA":
			_spawn_crisis_shockwave(tray.position if tray != null else Vector3(0.0, 0.05, DeskStage3D.SLOT_Z))
			play_camera_micro_shake(0.08, 0.06)
		"CRISIS_BLOCKED":
			if tray != null:
				tray.set_shield_visible(false)
				_spawn_shield_dome(tray.position + Vector3(0.0, 0.12, 0.0))
		"BOSS_SHIELD_BLOCK":
			if tray != null: tray.get_pawn().play_action_lunge()
			_remaining_boss_shields_playback = maxi(0, int(ev.get("value", 0)))
			_trigger_boss_shield_shatter(_remaining_boss_shields_playback)
			play_camera_micro_shake(0.07, 0.06)
		"AUDIT_MULT":
			_spawn_fade_fx(_ring_mesh, Vector3(0.0, 0.12, DeskStage3D.SLOT_Z), COL_AUDIT, 0.85, Vector3(0.65, 0.5, 0.65), Vector3(1.55, 0.5, 1.55), 0.30)


func _trigger_boss_shield_shatter(remaining_shields: int) -> void:
	if _stage == null or _stage.boss_shields.is_empty():
		return
	var shatter_pos: Vector3 = _stage.boss_shields[clampi(remaining_shields, 0, _stage.boss_shields.size() - 1)].position
	for b_i: int in range(_stage.boss_shields.size()):
		_stage.boss_shields[b_i].visible = (b_i < remaining_shields)
	_spawn_fade_fx(_shatter_mesh, shatter_pos, Color.WHITE, 1.0, Vector3(0.75, 0.75, 0.75), Vector3(2.2, 2.2, 2.2), 0.30, Vector3.ZERO, Vector3(20.0, 145.0, 35.0), true)


func _spawn_fade_fx(mesh_ref: Mesh, origin: Vector3, col: Color, alpha: float, start_s: Vector3, end_s: Vector3, duration: float, move_delta: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, use_vcol: bool = false) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(col, alpha), true, use_vcol)
	var fx: MeshInstance3D = _spawn_fx_mesh(mesh_ref, mat, origin, start_s)
	var tw: Tween = _begin_fx_tween(fx)
	tw.tween_property(fx, "scale", end_s, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if move_delta != Vector3.ZERO:
		tw.parallel().tween_property(fx, "position", origin + move_delta, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if rot_deg != Vector3.ZERO:
		tw.parallel().tween_property(fx, "rotation_degrees", rot_deg, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(col, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _spawn_arc_projectile(from_pos: Vector3, to_pos: Vector3, col: Color, is_folder: bool, duration: float) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(col, 0.95), not is_folder)
	var fx: MeshInstance3D = _spawn_fx_mesh(_folder_mesh if is_folder else _arc_orb_mesh, mat, from_pos)
	var arc_h: float = 0.72 if is_folder else 0.48
	_begin_fx_tween(fx).tween_method(func(t: float) -> void:
		if not is_instance_valid(fx): return
		var p: Vector3 = from_pos.lerp(to_pos, t)
		p.y += sin(t * PI) * arc_h
		fx.position = p
		if is_folder: fx.rotation_degrees = Vector3(12.0, t * 240.0, sin(t * PI) * -18.0)
		else: fx.scale = Vector3.ONE * (1.0 + sin(t * PI) * 0.45)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _spawn_betrayal_alert(origin: Vector3) -> void:
	_ensure_meshes()
	var skull_tex: Texture2D = AssetRegistry.get_hud_icon("impostor")
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_ALERT, 0.95), true)
	if skull_tex != null:
		mat.albedo_texture = skull_tex
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fx: MeshInstance3D = _spawn_fx_mesh(_skull_quad_mesh if skull_tex != null else _ring_mesh, mat, origin, Vector3(0.45, 0.45, 0.45))
	if skull_tex != null:
		fx.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	var tw: Tween = _begin_fx_tween(fx)
	tw.tween_property(fx, "scale", Vector3(1.25, 1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "position", origin + Vector3(0.0, 0.45, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", Color(COL_ALERT, 0.0), 0.22)


func _spawn_crisis_shockwave(impact_pos: Vector3) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_ALERT, 0.90), true)
	var fx: MeshInstance3D = _spawn_fx_mesh(_ring_mesh, mat, impact_pos + Vector3(0.0, 1.35, 0.0), Vector3(0.55, 0.70, 0.55))
	var tw: Tween = _begin_fx_tween(fx)
	tw.tween_property(fx, "position", impact_pos + Vector3(0.0, 0.12, 0.0), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(fx, "scale", Vector3(2.1, 0.4, 2.1), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(COL_ALERT, 0.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _spawn_shield_dome(origin: Vector3) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_SHIELD, 0.58), true)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fx: MeshInstance3D = _spawn_fx_mesh(_dome_mesh, mat, origin, Vector3(0.45, 0.45, 0.45))
	var tw: Tween = _begin_fx_tween(fx)
	tw.tween_property(fx, "scale", Vector3(1.18, 1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", Color(COL_SHIELD, 0.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _spawn_fx_mesh(mesh_ref: Mesh, mat: Material, pos: Vector3, init_scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	while _active_fx_nodes.size() >= MAX_CONCURRENT_FX:
		var oldest: Node3D = _active_fx_nodes.pop_front() as Node3D
		if oldest != null: _cleanup_fx(oldest)
	var mi: MeshInstance3D = DeskStage3D.make_mesh(mesh_ref, mat, pos)
	mi.scale = init_scale
	add_child(mi)
	_active_fx_nodes.append(mi)
	return mi


func _begin_fx_tween(fx: Node3D) -> Tween:
	var tw: Tween = create_tween()
	_active_fx_tweens[fx] = tw
	tw.finished.connect(func() -> void: _cleanup_fx(fx))
	return tw


func _cleanup_fx(fx: Node3D) -> void:
	_active_fx_nodes.erase(fx)
	if _active_fx_tweens.has(fx):
		var tw_var: Variant = _active_fx_tweens[fx]
		_active_fx_tweens.erase(fx)
		if tw_var is Tween and is_instance_valid(tw_var): (tw_var as Tween).kill()
	if fx != null and is_instance_valid(fx):
		fx.visible = false
		fx.queue_free()


func _clear_tray_shields() -> void:
	if _stage == null: return
	for i: int in range(GameState.SLOT_COUNT):
		var tray: SlotTray3D = _stage.get_slot_tray(i)
		if tray != null: tray.set_shield_visible(false)


func _kill_shake_tween() -> void:
	if _shake_tween != null and is_instance_valid(_shake_tween): _shake_tween.kill()
	_shake_tween = null
	_restore_camera_rest()


func _restore_camera_rest() -> void:
	if _cam_rest_captured and _stage != null and is_instance_valid(_stage) and _stage.camera != null and is_instance_valid(_stage.camera):
		_stage.camera.position = _cam_rest_pos


func _make_fx_mat(col: Color, unshaded: bool, use_vcol: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = DeskStage3D.flat_mat(col, 0.78, 0.05, use_vcol)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _ensure_meshes() -> void:
	if _meshes_built: return
	_meshes_built = true
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.36; _ring_mesh.outer_radius = 0.46; _ring_mesh.rings = 12; _ring_mesh.ring_segments = 6
	_folder_mesh = DeskStage3D.box(Vector3(0.32, 0.045, 0.24))
	_arc_orb_mesh = DeskStage3D.sphere(0.11, 0.22, 8, 4)
	_dome_mesh = DeskStage3D.sphere(0.48, 0.60, 12, 5, true)
	_skull_quad_mesh = QuadMesh.new(); _skull_quad_mesh.size = Vector2(0.42, 0.42)

	var dual_st: SurfaceTool = SurfaceTool.new()
	dual_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	DeskStage3D.append_colored(dual_st, _ring_mesh, Transform3D.IDENTITY, COL_PANTRY)
	DeskStage3D.append_colored(dual_st, _ring_mesh, Transform3D(Basis.IDENTITY.scaled(Vector3(0.76, 1.0, 0.76)), Vector3(0.0, 0.24, 0.0)), COL_GOLD_LIGHT)
	_dual_ring_mesh = dual_st.commit()

	var sh_st: SurfaceTool = SurfaceTool.new()
	sh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shard_box: BoxMesh = DeskStage3D.box(Vector3(0.16, 0.05, 0.16))
	var offsets: Array[Vector3] = [Vector3(0.20, 0.06, 0.08), Vector3(-0.20, 0.04, 0.10), Vector3(0.05, 0.10, -0.20), Vector3(-0.14, -0.05, -0.14), Vector3(0.14, -0.04, 0.16)]
	for idx: int in range(offsets.size()):
		DeskStage3D.append_colored(sh_st, shard_box, Transform3D(Basis.from_euler(Vector3(float(idx) * 0.4, float(idx) * 1.1, 0.3)), offsets[idx]), COL_GOLD_LIGHT if (idx % 2 == 0) else COL_PANTRY)
	_shatter_mesh = sh_st.commit()
