class_name StampProp3D
extends Node3D

var _stamp_body: Node3D = null
var _rest_pos: Vector3 = Vector3.ZERO
var _built: bool = false
var _slam_tween: Tween = null


func _ready() -> void:
	_ensure_built()


func _exit_tree() -> void:
	_kill_slam_tween()


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var vcol_mat: StandardMaterial3D = StandardMaterial3D.new()
	vcol_mat.roughness = 0.78
	vcol_mat.metallic = 0.05
	vcol_mat.vertex_color_use_as_albedo = true

	# Batched static ink pad + crimson ink cushion (1 draw call)
	var pad_st: SurfaceTool = SurfaceTool.new()
	pad_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pad_mesh: BoxMesh = BoxMesh.new()
	pad_mesh.size = Vector3(0.62, 0.07, 0.44)
	_append_colored(pad_st, pad_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, 0.0)), Color("#1E293B"))
	var ink_mesh: BoxMesh = BoxMesh.new()
	ink_mesh.size = Vector3(0.50, 0.02, 0.34)
	_append_colored(pad_st, ink_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.072, 0.0)), Color("#991B1B"))
	add_child(_make_mesh(pad_st.commit(), vcol_mat, Vector3.ZERO))

	# Movable rubber stamp assembly batched into 1 draw call (ready for M3-02 Stamp Slam Tween)
	_stamp_body = Node3D.new()
	_rest_pos = Vector3(0.0, 0.085, 0.0)
	_stamp_body.position = _rest_pos
	add_child(_stamp_body)

	var body_st: SurfaceTool = SurfaceTool.new()
	body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_mesh: BoxMesh = BoxMesh.new()
	base_mesh.size = Vector3(0.42, 0.09, 0.28)
	_append_colored(body_st, base_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.045, 0.0)), Color("#DC2626"))
	var neck_mesh: CylinderMesh = CylinderMesh.new()
	neck_mesh.top_radius = 0.06
	neck_mesh.bottom_radius = 0.11
	neck_mesh.height = 0.24
	neck_mesh.radial_segments = 10
	_append_colored(body_st, neck_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.20, 0.0)), Color("#92400E"))
	var knob_mesh: SphereMesh = SphereMesh.new()
	knob_mesh.radius = 0.11
	knob_mesh.height = 0.22
	knob_mesh.radial_segments = 10
	knob_mesh.rings = 6
	_append_colored(body_st, knob_mesh, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)), Color("#92400E"))
	_stamp_body.add_child(_make_mesh(body_st.commit(), vcol_mat, Vector3.ZERO))


func get_stamp_body() -> Node3D:
	_ensure_built()
	return _stamp_body


func get_rest_position() -> Vector3:
	_ensure_built()
	return _rest_pos


func play_stamp_slam(is_hit: bool) -> void:
	_ensure_built()
	if not is_inside_tree():
		return
	_kill_slam_tween()
	_stamp_body.position = _rest_pos
	_stamp_body.rotation_degrees = Vector3.ZERO
	_stamp_body.scale = Vector3.ONE

	var lift_pos: Vector3 = _rest_pos + Vector3(-0.55, 0.85, -0.15)
	var lift_rot: Vector3 = Vector3(18.0, 0.0, 22.0) if is_hit else Vector3(-12.0, 0.0, 14.0)
	var slam_pos: Vector3 = Vector3(-0.82, 0.01, -0.18)
	var slam_scale: Vector3 = Vector3(1.14, 0.84, 1.14) if is_hit else Vector3(1.07, 0.91, 1.07)

	_slam_tween = create_tween()
	# Lift + tilt (0.06s)
	_slam_tween.tween_property(_stamp_body, "position", lift_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", lift_rot, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Slam down onto blotter (0.08s -> 0.14s total impact time per ART_BIBLE)
	_slam_tween.tween_property(_stamp_body, "position", slam_pos, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", Vector3.ZERO, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_slam_tween.parallel().tween_property(_stamp_body, "scale", slam_scale, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	# Brief impact settle (0.05s)
	_slam_tween.tween_property(_stamp_body, "scale", Vector3.ONE, 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Rebound to ink pad rest (0.14s)
	_slam_tween.tween_property(_stamp_body, "position", _rest_pos, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slam_tween.parallel().tween_property(_stamp_body, "rotation_degrees", Vector3.ZERO, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slam_tween.finished.connect(_on_slam_finished)


func _kill_slam_tween() -> void:
	if _slam_tween != null and is_instance_valid(_slam_tween):
		_slam_tween.kill()
	_slam_tween = null
	if _stamp_body != null and is_instance_valid(_stamp_body):
		_stamp_body.position = _rest_pos
		_stamp_body.rotation_degrees = Vector3.ZERO
		_stamp_body.scale = Vector3.ONE


func _on_slam_finished() -> void:
	_slam_tween = null
	if _stamp_body != null:
		_stamp_body.position = _rest_pos
		_stamp_body.rotation_degrees = Vector3.ZERO
		_stamp_body.scale = Vector3.ONE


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


func _make_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
