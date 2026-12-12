class_name StampProp3D
extends Node3D
var _stamp_body: Node3D = null; var _rest_pos: Vector3 = Vector3.ZERO; var _built: bool = false; var _slam_tween: Tween = null

func _ready() -> void:
	_ensure_built()

func _exit_tree() -> void:
	_kill_slam_tween()

func _ensure_built() -> void:
	if _built:
		return
	_built = true; var vcol_mat: StandardMaterial3D = DeskStage3D.flat_mat(Color.WHITE, 0.78, 0.05, true); var pad_st: SurfaceTool = SurfaceTool.new()
	pad_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	DeskStage3D.append_colored(pad_st, DeskStage3D.box(Vector3(0.62, 0.07, 0.44)), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, 0.0)), Color("#1E293B"))
	DeskStage3D.append_colored(pad_st, DeskStage3D.box(Vector3(0.50, 0.02, 0.34)), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.072, 0.0)), Color("#991B1B"))
	add_child(DeskStage3D.make_mesh(pad_st.commit(), vcol_mat)); _stamp_body = Node3D.new(); _rest_pos = Vector3(0.0, 0.085, 0.0); _stamp_body.position = _rest_pos
	add_child(_stamp_body); var body_st: SurfaceTool = SurfaceTool.new(); body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	DeskStage3D.put(body_st, DeskStage3D.box(Vector3(0.44, 0.08, 0.30)), Vector3(0.0, 0.04, 0.0), Color("#DC2626"))
	DeskStage3D.put(body_st, DeskStage3D.box(Vector3(0.30, 0.035, 0.20)), Vector3(0.0, 0.09, 0.0), Color("#FEF9C3"))
	DeskStage3D.put(body_st, DeskStage3D.cyl(0.055, 0.09, 0.22, 8), Vector3(0.0, 0.20, 0.0), Color("#92400E"))
	DeskStage3D.put(body_st, DeskStage3D.cyl(0.09, 0.09, 0.04, 8), Vector3(0.0, 0.30, 0.0), Color("#D97706"))
	DeskStage3D.put(body_st, DeskStage3D.sphere(0.10, 0.18, 8, 5), Vector3(0.0, 0.40, 0.0), Color("#92400E"))
	_stamp_body.add_child(DeskStage3D.make_mesh(body_st.commit(), vcol_mat))

func get_stamp_body() -> Node3D:
	_ensure_built(); return _stamp_body

func get_rest_position() -> Vector3:
	_ensure_built(); return _rest_pos

func play_stamp_slam(is_hit: bool) -> void:
	_ensure_built()
	if not is_inside_tree():
		return
	_kill_slam_tween(); var lift_pos: Vector3 = _rest_pos + Vector3(-0.55, 0.85, -0.15)
	var lift_rot: Vector3 = Vector3(18.0, 0.0, 22.0) if is_hit else Vector3(-12.0, 0.0, 14.0)
	var slam_scale: Vector3 = Vector3(1.14, 0.84, 1.14) if is_hit else Vector3(1.07, 0.91, 1.07); _slam_tween = create_tween()
	_slam_tween.tween_property(_stamp_body, "position", lift_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", lift_rot, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slam_tween.tween_property(_stamp_body, "position", Vector3(-0.82, 0.01, -0.18), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", Vector3.ZERO, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_slam_tween.parallel().tween_property(_stamp_body, "scale", slam_scale, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_slam_tween.tween_property(_stamp_body, "scale", Vector3.ONE, 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slam_tween.tween_property(_stamp_body, "position", _rest_pos, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", Vector3.ZERO, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slam_tween.finished.connect(func() -> void:
		_slam_tween = null
		_reset_pose()
	)

func _kill_slam_tween() -> void:
	if _slam_tween != null and is_instance_valid(_slam_tween):
		_slam_tween.kill()
	_slam_tween = null; _reset_pose()

func _reset_pose() -> void:
	if _stamp_body != null and is_instance_valid(_stamp_body):
		_stamp_body.position = _rest_pos; _stamp_body.rotation_degrees = Vector3.ZERO; _stamp_body.scale = Vector3.ONE
