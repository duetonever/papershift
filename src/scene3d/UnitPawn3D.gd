class_name UnitPawn3D
extends Node3D
var _body_mat: StandardMaterial3D = null; var _emblem_mat: StandardMaterial3D = null; var _badges_mat: StandardMaterial3D = null; var _body_root: Node3D = null
var _badges_inst: MeshInstance3D = null; var _emblem_quad: MeshInstance3D = null; var _built: bool = false; var _occupied: bool = false; var _last_badge_mask: int = -1
var _anim_tween: Tween = null; var _base_albedo: Color = Color("#2563EB"); var _base_y: float = 0.0; var _base_scale: Vector3 = Vector3.ONE

func _ready() -> void:
	_ensure_built()

func _exit_tree() -> void:
	_kill_anim_tween()

func _ensure_built() -> void:
	if _built:
		return
	_built = true; _body_mat = DeskStage3D.flat_mat(Color("#2563EB"), 0.78, 0.05); _badges_mat = DeskStage3D.flat_mat(Color.WHITE, 0.60, 0.15, true)
	_emblem_mat = StandardMaterial3D.new(); _emblem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _emblem_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_emblem_mat.cull_mode = BaseMaterial3D.CULL_DISABLED; var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.01, 0.02, 0.06, 0.44); add_child(DeskStage3D.make_mesh(DeskStage3D.cyl(0.34, 0.34, 0.004, 14), shadow_mat, Vector3(0.0, 0.01, 0.0)))
	_body_root = Node3D.new(); add_child(_body_root); var ext_pawn: PackedScene = AssetRegistry.get_3d_model_scene("pawn"); var mounted_ext: bool = false
	if ext_pawn != null:
		var ext_inst: Node = ext_pawn.instantiate()
		if ext_inst is Node3D:
			_apply_material_and_no_shadow(ext_inst, _body_mat); _body_root.add_child(ext_inst); mounted_ext = true
		elif ext_inst != null:
			ext_inst.free()
	if not mounted_ext:
		_build_procedural_pawn()
	_badges_inst = DeskStage3D.make_mesh(null, _badges_mat, Vector3.ZERO); _badges_inst.visible = false; _body_root.add_child(_badges_inst)
	var quad_mesh: QuadMesh = QuadMesh.new(); quad_mesh.size = Vector2(0.28, 0.28); _emblem_quad = DeskStage3D.make_mesh(quad_mesh, _emblem_mat, Vector3(0.0, 0.48, 0.16))
	_emblem_quad.rotation_degrees = Vector3(-18.0, 0.0, 0.0); _body_root.add_child(_emblem_quad); visible = false

func _apply_material_and_no_shadow(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch: Node in node.get_children():
		_apply_material_and_no_shadow(ch, mat)

func _build_procedural_pawn() -> void:
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(DeskStage3D.cyl(0.30, 0.34, 0.07, 10), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	st.append_from(DeskStage3D.cyl(0.15, 0.22, 0.30, 10), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)))
	st.append_from(DeskStage3D.box(Vector3(0.48, 0.07, 0.16)), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.0)))
	st.append_from(DeskStage3D.cyl(0.19, 0.19, 0.045, 10), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)))
	st.append_from(DeskStage3D.sphere(0.155, 0.30, 10, 5), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, 0.0)))
	_body_root.add_child(DeskStage3D.make_mesh(st.commit(), _body_mat, Vector3.ZERO))

func _rebuild_badges_mesh(show_gold: bool, show_alert: bool, show_coffee: bool) -> void:
	var mask: int = (1 if show_gold else 0) | (2 if show_alert else 0) | (4 if show_coffee else 0)
	if mask == _last_badge_mask:
		return
	_last_badge_mask = mask
	if mask == 0:
		_badges_inst.visible = false; _badges_inst.mesh = null; return
	var st: SurfaceTool = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if show_gold:
		DeskStage3D.append_colored(st, DeskStage3D.cyl(0.33, 0.35, 0.05, 14), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, 0.0)), Color("#D97706"))
	if show_alert:
		DeskStage3D.append_colored(st, DeskStage3D.cyl(0.25, 0.27, 0.07, 12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, 0.0)), Color("#DC2626"))
	if show_coffee:
		DeskStage3D.append_colored(st, DeskStage3D.cyl(0.085, 0.075, 0.16, 10), Transform3D(Basis.IDENTITY, Vector3(0.32, 0.09, 0.18)), Color("#D97706"))
	_badges_inst.mesh = st.commit(); _badges_inst.visible = true

func configure(unit_snapshot: Dictionary) -> void:
	_ensure_built()
	if unit_snapshot.is_empty():
		_kill_anim_tween(); _base_y = 0.0; _base_scale = Vector3.ONE; _reset_body_pose(); _occupied = false; visible = false; return
	_occupied = true; visible = true; var dept: String = String(unit_snapshot.get("dept", "AUDIT"))
	var is_revealed: bool = bool(unit_snapshot.get("revealed_impostor", false)); _base_albedo = Color("#DC2626") if is_revealed else AssetRegistry.get_dept_color(dept)
	_body_mat.albedo_color = _base_albedo; _rebuild_badges_mesh(bool(unit_snapshot.get("is_gold_bait", false)), is_revealed, int(unit_snapshot.get("coffee_bonus", 0)) > 0)
	var icon_tex: Texture2D = AssetRegistry.get_hud_icon("impostor") if is_revealed else AssetRegistry.get_dept_icon(dept); _emblem_mat.albedo_texture = icon_tex
	_emblem_mat.albedo_color = Color("#FEE2E2") if is_revealed else Color("#FFFFFF"); _emblem_quad.visible = (icon_tex != null)

func set_highlighted(is_selected: bool, is_acting: bool) -> void:
	_ensure_built()
	if not _occupied:
		return
	_base_y = 0.14 if is_acting else (0.08 if is_selected else 0.0); _base_scale = Vector3(1.08, 1.08, 1.08) if is_acting else Vector3.ONE
	if not (_anim_tween != null and is_instance_valid(_anim_tween) and _anim_tween.is_running()):
		_reset_body_pose()

func _begin_anim(reset_pose: bool = true) -> bool:
	_ensure_built()
	if not is_inside_tree():
		return false
	_kill_anim_tween()
	if reset_pose:
		_reset_body_pose()
	_anim_tween = create_tween(); return true

func play_hire_drop() -> void:
	if not _begin_anim(false):
		return
	_body_root.position = Vector3(0.0, _base_y + 1.2, 0.0); _body_root.rotation = Vector3.ZERO; _body_root.scale = Vector3(0.92, 1.10, 0.92)
	_anim_tween.tween_property(_body_root, "position", Vector3(0.0, _base_y, 0.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_body_root, "scale", Vector3(1.15, 0.85, 1.15), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_body_root, "scale", _base_scale, 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.finished.connect(_on_anim_finished)

func play_swap_arc(from_offset: Vector3, arc_z_offset: float = 0.42) -> void:
	if not _begin_anim(false):
		return
	var start_p: Vector3 = Vector3(from_offset.x, _base_y + from_offset.y, from_offset.z); var target_p: Vector3 = Vector3(0.0, _base_y, 0.0)
	_body_root.rotation = Vector3.ZERO; _body_root.scale = _base_scale; _body_root.position = start_p
	_anim_tween.tween_method(func(t: float) -> void:
		var base_p: Vector3 = start_p.lerp(target_p, t)
		var arc_h: float = sin(t * PI)
		_body_root.position = Vector3(base_p.x, base_p.y + arc_h * 0.22, base_p.z + arc_h * arc_z_offset)
	, 0.0, 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.finished.connect(_on_anim_finished)

func play_action_lunge() -> void:
	if not _begin_anim():
		return
	_anim_tween.tween_property(_body_root, "position", Vector3(0.0, _base_y + 0.24, -0.18), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(_body_root, "rotation_degrees", Vector3(-14.0, 0.0, 0.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(_body_root, "scale", _base_scale * Vector3(0.94, 1.12, 0.94), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_body_root, "position", Vector3(0.0, _base_y, 0.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.parallel().tween_property(_body_root, "rotation_degrees", Vector3.ZERO, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.parallel().tween_property(_body_root, "scale", _base_scale, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.finished.connect(_on_anim_finished)

func play_betrayal_shake() -> void:
	if not _begin_anim():
		return
	_body_mat.albedo_color = Color("#DC2626"); var step_t: float = 0.044; var offsets: Array[float] = [0.12, -0.12, 0.09, -0.07]
	var tilts: Array[float] = [-10.0, 10.0, -7.0, 5.0]
	for i: int in range(offsets.size()):
		_anim_tween.tween_property(_body_root, "position", Vector3(offsets[i], _base_y + 0.06, 0.0), step_t)
		_anim_tween.parallel().tween_property(_body_root, "rotation_degrees", Vector3(0.0, 0.0, tilts[i]), step_t)
	_anim_tween.tween_property(_body_root, "position", Vector3(0.0, _base_y, 0.0), step_t)
	_anim_tween.parallel().tween_property(_body_root, "rotation_degrees", Vector3.ZERO, step_t)
	_anim_tween.parallel().tween_property(_body_mat, "albedo_color", _base_albedo, step_t); _anim_tween.finished.connect(_on_anim_finished)

func play_tamed_flash() -> void:
	if not _begin_anim():
		return
	_body_mat.albedo_color = Color("#DC2626")
	_anim_tween.tween_property(_body_mat, "albedo_color", Color("#FEF9C3"), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(_body_root, "position", Vector3(0.0, _base_y + 0.26, 0.0), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.parallel().tween_property(_body_root, "scale", _base_scale * Vector3(1.16, 1.16, 1.16), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_body_mat, "albedo_color", Color("#D97706"), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.parallel().tween_property(_body_root, "position", Vector3(0.0, _base_y, 0.0), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.parallel().tween_property(_body_root, "scale", _base_scale, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.tween_property(_body_mat, "albedo_color", _base_albedo, 0.10); _anim_tween.finished.connect(_on_anim_finished)

func _kill_anim_tween() -> void:
	if _anim_tween != null and is_instance_valid(_anim_tween):
		_anim_tween.kill()
	_anim_tween = null

func _reset_body_pose() -> void:
	if _body_root != null:
		_body_root.position = Vector3(0.0, _base_y, 0.0); _body_root.rotation = Vector3.ZERO; _body_root.scale = _base_scale
	if _body_mat != null:
		_body_mat.albedo_color = _base_albedo

func _on_anim_finished() -> void:
	_anim_tween = null; _reset_body_pose()

func is_occupied() -> bool:
	return _occupied

func get_body_root() -> Node3D:
	_ensure_built(); return _body_root
