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

var _stage: DeskStage3D = null
var _desk: Control = null
var _cam_rest_pos: Vector3 = Vector3.ZERO
var _cam_rest_captured: bool = false
var _shake_tween: Tween = null
var _active_fx_nodes: Array[Node3D] = []
var _active_fx_tweens: Dictionary = {}
var _remaining_boss_shields_playback: int = -1

# Reusable low-poly FX meshes (built once, zero per-frame allocations)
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
	if stage == null or desk == null:
		return
	if _stage == stage and _desk == desk:
		return
	unbind()
	_stage = stage
	_desk = desk
	_remaining_boss_shields_playback = -1
	_ensure_meshes()

	if _stage.camera != null:
		_cam_rest_pos = _stage.camera.position
		_cam_rest_captured = true

	var fb_cb: Callable = Callable(self, "_on_player_feedback_event")
	if _desk.has_signal("player_feedback_event") and not _desk.is_connected("player_feedback_event", fb_cb):
		_desk.connect("player_feedback_event", fb_cb)

	var ev_cb: Callable = Callable(self, "_on_battle_event_played")
	if _desk.has_signal("battle_event_played") and not _desk.is_connected("battle_event_played", ev_cb):
		_desk.connect("battle_event_played", ev_cb)

	var sync_cb: Callable = Callable(self, "_on_state_synced")
	if _desk.has_signal("state_synced") and not _desk.is_connected("state_synced", sync_cb):
		_desk.connect("state_synced", sync_cb)


func unbind() -> void:
	if _desk != null and is_instance_valid(_desk):
		var fb_cb: Callable = Callable(self, "_on_player_feedback_event")
		if _desk.has_signal("player_feedback_event") and _desk.is_connected("player_feedback_event", fb_cb):
			_desk.disconnect("player_feedback_event", fb_cb)
		var ev_cb: Callable = Callable(self, "_on_battle_event_played")
		if _desk.has_signal("battle_event_played") and _desk.is_connected("battle_event_played", ev_cb):
			_desk.disconnect("battle_event_played", ev_cb)
		var sync_cb: Callable = Callable(self, "_on_state_synced")
		if _desk.has_signal("state_synced") and _desk.is_connected("state_synced", sync_cb):
			_desk.disconnect("state_synced", sync_cb)
	_kill_shake_tween()
	_desk = null
	_stage = null
	_cam_rest_captured = false
	_remaining_boss_shields_playback = -1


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
	_shake_tween.finished.connect(func() -> void:
		_shake_tween = null
		_restore_camera_rest()
	)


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
			if not stage_3d_active:
				return
			var slot_idx: int = int(payload.get("slot", -1))
			var tray: SlotTray3D = _stage.get_slot_tray(slot_idx)
			if tray != null:
				tray.get_pawn().play_hire_drop()
				_spawn_tray_pulse(tray.position + Vector3(0.0, 0.12, 0.0), COL_GOLD_LIGHT, 0.26)
		"swap":
			if not stage_3d_active:
				return
			var from_idx: int = int(payload.get("from", -1))
			var to_idx: int = int(payload.get("to", -1))
			var tray_a: SlotTray3D = _stage.get_slot_tray(from_idx)
			var tray_b: SlotTray3D = _stage.get_slot_tray(to_idx)
			if tray_a != null and tray_b != null and from_idx != to_idx:
				var delta: Vector3 = tray_b.position - tray_a.position
				tray_a.get_pawn().play_swap_arc(delta, 0.42)
				tray_b.get_pawn().play_swap_arc(-delta, -0.42)
				_spawn_tray_pulse(tray_b.position + Vector3(0.0, 0.12, 0.0), COL_PANTRY, 0.22)
		"reject_hit", "reject_miss":
			var is_hit: bool = (event_kind == "reject_hit")
			if stage_3d_active:
				if _stage.stamp_prop != null:
					_stage.stamp_prop.play_stamp_slam(is_hit)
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
	var target_idx: int = int(ev.get("target_slot", -1))
	var tray: SlotTray3D = _stage.get_slot_tray(slot_idx)
	var target_tray: SlotTray3D = _stage.get_slot_tray(target_idx)

	match ev_type:
		"UNIT_ACT", "UNIT_BUDGET":
			if tray != null:
				tray.get_pawn().play_action_lunge()
		"SEC_CHAIN":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				var src_tray: SlotTray3D = _stage.get_slot_tray(slot_idx - 1)
				if src_tray != null:
					_spawn_arc_projectile(
						src_tray.position + Vector3(0.0, 0.45, 0.0),
						tray.position + Vector3(0.0, 0.45, 0.0),
						COL_SEC,
						false,
						0.24
					)
		"PANTRY_COFFEE":
			if tray != null:
				tray.get_pawn().play_action_lunge()
			if target_tray != null:
				_spawn_rising_ring(target_tray.position + Vector3(0.0, 0.14, 0.0), COL_PANTRY, 0.34)
		"PANTRY_TEAM", "PANTRY_OVERDRIVE":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				_spawn_rising_ring(tray.position + Vector3(0.0, 0.14, 0.0), COL_PANTRY, 0.30)
		"ARCHIVE_HANDOFF":
			if tray != null:
				tray.get_pawn().play_action_lunge()
				if target_tray != null:
					_spawn_arc_projectile(
						tray.position + Vector3(0.0, 0.50, 0.0),
						target_tray.position + Vector3(0.0, 0.50, 0.0),
						COL_ARCHIVE,
						true,
						0.28
					)
		"OPENING_SHIELD":
			if tray != null:
				tray.set_shield_visible(true)
				_spawn_tray_pulse(tray.position + Vector3(0.0, 0.15, 0.0), COL_SHIELD, 0.24)
		"IMPOSTOR_STEAL", "IMPOSTOR_SABOTAGE", "IMPOSTOR_DEFECT":
			if tray != null:
				tray.get_pawn().play_betrayal_shake()
				_spawn_betrayal_alert(tray.position + Vector3(0.0, 0.92, 0.0))
			play_camera_micro_shake(0.07, 0.06)
		"IMPOSTOR_TAMED":
			if tray != null:
				tray.get_pawn().play_tamed_flash()
				_spawn_tamed_dual_rings(tray.position + Vector3(0.0, 0.15, 0.0))
		"CRISIS_HIT", "CRISIS_MEDIA":
			var impact_pos: Vector3 = tray.position if tray != null else Vector3(0.0, 0.05, DeskStage3D.SLOT_Z)
			_spawn_crisis_shockwave(impact_pos)
			play_camera_micro_shake(0.08, 0.06)
		"CRISIS_BLOCKED":
			if tray != null:
				tray.set_shield_visible(false)
				_spawn_shield_dome(tray.position + Vector3(0.0, 0.12, 0.0))
		"BOSS_SHIELD_BLOCK":
			if tray != null:
				tray.get_pawn().play_action_lunge()
			var remaining: int = maxi(0, int(ev.get("value", 0)))
			_remaining_boss_shields_playback = remaining
			_trigger_boss_shield_shatter(remaining)
			play_camera_micro_shake(0.07, 0.06)
		"AUDIT_MULT":
			_spawn_tray_pulse(Vector3(0.0, 0.12, DeskStage3D.SLOT_Z), COL_AUDIT, 0.30)


func _trigger_boss_shield_shatter(remaining_shields: int) -> void:
	if _stage == null or _stage.boss_shields.is_empty():
		return
	var shattered_idx: int = clampi(remaining_shields, 0, _stage.boss_shields.size() - 1)
	var sh_node: MeshInstance3D = _stage.boss_shields[shattered_idx]
	var shatter_pos: Vector3 = sh_node.position
	for b_i: int in range(_stage.boss_shields.size()):
		_stage.boss_shields[b_i].visible = (b_i < remaining_shields)

	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color("#FFFFFF"), true)
	mat.vertex_color_use_as_albedo = true
	var fx: MeshInstance3D = _spawn_fx_mesh(_shatter_mesh, mat, shatter_pos)
	fx.scale = Vector3(0.75, 0.75, 0.75)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "scale", Vector3(2.2, 2.2, 2.2), 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "rotation_degrees", Vector3(20.0, 145.0, 35.0), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_tray_pulse(origin: Vector3, col: Color, duration: float) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(col.r, col.g, col.b, 0.85), true)
	var fx: MeshInstance3D = _spawn_fx_mesh(_ring_mesh, mat, origin)
	fx.scale = Vector3(0.65, 0.5, 0.65)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "scale", Vector3(1.55, 0.5, 1.55), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(col.r, col.g, col.b, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_rising_ring(origin: Vector3, col: Color, duration: float) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(col.r, col.g, col.b, 0.90), true)
	var fx: MeshInstance3D = _spawn_fx_mesh(_ring_mesh, mat, origin)
	fx.scale = Vector3(0.85, 0.9, 0.85)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "position", origin + Vector3(0.0, 0.82, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "scale", Vector3(1.35, 1.2, 1.35), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(col.r, col.g, col.b, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_arc_projectile(from_pos: Vector3, to_pos: Vector3, col: Color, is_folder: bool, duration: float) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(col.r, col.g, col.b, 0.95), not is_folder)
	var mesh_ref: Mesh = _folder_mesh if is_folder else _arc_orb_mesh
	var fx: MeshInstance3D = _spawn_fx_mesh(mesh_ref, mat, from_pos)
	var arc_height: float = 0.72 if is_folder else 0.48

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(fx):
				return
			var p: Vector3 = from_pos.lerp(to_pos, t)
			p.y += sin(t * PI) * arc_height
			fx.position = p
			if is_folder:
				fx.rotation_degrees = Vector3(12.0, t * 240.0, sin(t * PI) * -18.0)
			else:
				var s: float = 1.0 + sin(t * PI) * 0.45
				fx.scale = Vector3(s, s, s),
		0.0,
		1.0,
		duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_betrayal_alert(origin: Vector3) -> void:
	_ensure_meshes()
	var skull_tex: Texture2D = AssetRegistry.get_hud_icon("impostor")
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_ALERT.r, COL_ALERT.g, COL_ALERT.b, 0.95), true)
	var fx: MeshInstance3D = null
	if skull_tex != null:
		mat.albedo_texture = skull_tex
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fx = _spawn_fx_mesh(_skull_quad_mesh, mat, origin)
		fx.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	else:
		fx = _spawn_fx_mesh(_ring_mesh, mat, origin)
	fx.scale = Vector3(0.45, 0.45, 0.45)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "scale", Vector3(1.25, 1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "position", origin + Vector3(0.0, 0.45, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", Color(COL_ALERT.r, COL_ALERT.g, COL_ALERT.b, 0.0), 0.22)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_tamed_dual_rings(origin: Vector3) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(1.0, 1.0, 1.0, 0.95), true)
	mat.vertex_color_use_as_albedo = true
	var fx: MeshInstance3D = _spawn_fx_mesh(_dual_ring_mesh, mat, origin)
	fx.scale = Vector3(0.70, 0.70, 0.70)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "position", origin + Vector3(0.0, 0.52, 0.0), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "scale", Vector3(1.55, 1.40, 1.55), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "rotation_degrees", Vector3(0.0, 120.0, 0.0), 0.34)
	tw.parallel().tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_crisis_shockwave(impact_pos: Vector3) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_ALERT.r, COL_ALERT.g, COL_ALERT.b, 0.90), true)
	var fx: MeshInstance3D = _spawn_fx_mesh(_ring_mesh, mat, impact_pos + Vector3(0.0, 1.35, 0.0))
	fx.scale = Vector3(0.55, 0.70, 0.55)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "position", impact_pos + Vector3(0.0, 0.12, 0.0), 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(fx, "scale", Vector3(2.1, 0.4, 2.1), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(COL_ALERT.r, COL_ALERT.g, COL_ALERT.b, 0.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_shield_dome(origin: Vector3) -> void:
	_ensure_meshes()
	var mat: StandardMaterial3D = _make_fx_mat(Color(COL_SHIELD.r, COL_SHIELD.g, COL_SHIELD.b, 0.58), true)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fx: MeshInstance3D = _spawn_fx_mesh(_dome_mesh, mat, origin)
	fx.scale = Vector3(0.45, 0.45, 0.45)

	var tw: Tween = _register_tween(fx, create_tween())
	tw.tween_property(fx, "scale", Vector3(1.18, 1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color", Color(COL_SHIELD.r, COL_SHIELD.g, COL_SHIELD.b, 0.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.finished.connect(func() -> void: _cleanup_fx(fx))


func _spawn_fx_mesh(mesh_ref: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	_enforce_fx_cap()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh_ref
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_active_fx_nodes.append(mi)
	return mi


func _enforce_fx_cap() -> void:
	while _active_fx_nodes.size() >= MAX_CONCURRENT_FX:
		var oldest: Node3D = _active_fx_nodes.pop_front() as Node3D
		if oldest != null:
			_cleanup_fx(oldest)


func _register_tween(fx: Node3D, tw: Tween) -> Tween:
	_active_fx_tweens[fx] = tw
	return tw


func _cleanup_fx(fx: Node3D) -> void:
	_active_fx_nodes.erase(fx)
	if _active_fx_tweens.has(fx):
		var tw_var: Variant = _active_fx_tweens[fx]
		_active_fx_tweens.erase(fx)
		if tw_var is Tween and is_instance_valid(tw_var):
			(tw_var as Tween).kill()
	if fx != null and is_instance_valid(fx):
		fx.visible = false
		fx.queue_free()


func _clear_tray_shields() -> void:
	if _stage == null:
		return
	for i: int in range(GameState.SLOT_COUNT):
		var tray: SlotTray3D = _stage.get_slot_tray(i)
		if tray != null:
			tray.set_shield_visible(false)


func _kill_shake_tween() -> void:
	if _shake_tween != null and is_instance_valid(_shake_tween):
		_shake_tween.kill()
	_shake_tween = null
	_restore_camera_rest()


func _restore_camera_rest() -> void:
	if _cam_rest_captured and _stage != null and is_instance_valid(_stage) and _stage.camera != null and is_instance_valid(_stage.camera):
		_stage.camera.position = _cam_rest_pos


func _make_fx_mat(col: Color, unshaded: bool) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.78
	m.metallic = 0.05
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _ensure_meshes() -> void:
	if _meshes_built:
		return
	_meshes_built = true

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.36
	_ring_mesh.outer_radius = 0.46
	_ring_mesh.rings = 12
	_ring_mesh.ring_segments = 6

	_folder_mesh = BoxMesh.new()
	_folder_mesh.size = Vector3(0.32, 0.045, 0.24)

	_arc_orb_mesh = SphereMesh.new()
	_arc_orb_mesh.radius = 0.11
	_arc_orb_mesh.height = 0.22
	_arc_orb_mesh.radial_segments = 8
	_arc_orb_mesh.rings = 4

	_dome_mesh = SphereMesh.new()
	_dome_mesh.radius = 0.48
	_dome_mesh.height = 0.60
	_dome_mesh.radial_segments = 12
	_dome_mesh.rings = 5
	_dome_mesh.is_hemisphere = true

	_skull_quad_mesh = QuadMesh.new()
	_skull_quad_mesh.size = Vector2(0.42, 0.42)

	# Batched dual gold compliance ring (1 draw call)
	var dual_st: SurfaceTool = SurfaceTool.new()
	dual_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_colored(dual_st, _ring_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), COL_PANTRY)
	_append_colored(dual_st, _ring_mesh, Transform3D(Basis.IDENTITY.scaled(Vector3(0.76, 1.0, 0.76)), Vector3(0.0, 0.24, 0.0)), COL_GOLD_LIGHT)
	_dual_ring_mesh = dual_st.commit()

	# Batched golden Boss shield shatter fragments (1 draw call)
	var sh_st: SurfaceTool = SurfaceTool.new()
	sh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shard_box: BoxMesh = BoxMesh.new()
	shard_box.size = Vector3(0.16, 0.05, 0.16)
	var shard_offsets: Array[Vector3] = [
		Vector3(0.20, 0.06, 0.08),
		Vector3(-0.20, 0.04, 0.10),
		Vector3(0.05, 0.10, -0.20),
		Vector3(-0.14, -0.05, -0.14),
		Vector3(0.14, -0.04, 0.16)
	]
	for idx: int in range(shard_offsets.size()):
		var rot_b: Basis = Basis.from_euler(Vector3(float(idx) * 0.4, float(idx) * 1.1, 0.3))
		var col_s: Color = COL_GOLD_LIGHT if (idx % 2 == 0) else COL_PANTRY
		_append_colored(sh_st, shard_box, Transform3D(rot_b, shard_offsets[idx]), col_s)
	_shatter_mesh = sh_st.commit()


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
