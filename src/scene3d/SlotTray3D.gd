class_name SlotTray3D
extends Node3D
var slot_index: int = 0; var _rim_mat: StandardMaterial3D = null; var _shield_ring: MeshInstance3D = null; var _pawn: UnitPawn3D = null; var _built: bool = false

func _ready() -> void:
	_ensure_built()

func _ensure_built() -> void:
	if _built:
		return
	_built = true; _rim_mat = DeskStage3D.flat_mat(Color("#475569"), 0.78, 0.05); var frame: SurfaceTool = SurfaceTool.new(); frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	frame.append_from(DeskStage3D.box(Vector3(1.00, 0.06, 0.08)), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.20, -0.40)))
	frame.append_from(DeskStage3D.box(Vector3(1.00, 0.045, 0.07)), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.40)))
	frame.append_from(DeskStage3D.box(Vector3(0.08, 0.08, 0.86)), 0, Transform3D(Basis.IDENTITY, Vector3(-0.46, 0.18, 0.0)))
	frame.append_from(DeskStage3D.box(Vector3(0.08, 0.08, 0.86)), 0, Transform3D(Basis.IDENTITY, Vector3(0.46, 0.18, 0.0)))
	add_child(DeskStage3D.make_mesh(frame.commit(), _rim_mat)); var ring_mat: StandardMaterial3D = DeskStage3D.flat_mat(Color(0.22, 0.74, 0.97, 0.45), 0.5)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_ring = DeskStage3D.make_mesh(DeskStage3D.cyl(0.40, 0.42, 0.045, 8), ring_mat, Vector3(0.0, 0.26, 0.0)); _shield_ring.visible = false; add_child(_shield_ring)
	_pawn = UnitPawn3D.new(); _pawn.position = Vector3(0.0, 0.04, 0.0); add_child(_pawn)

func sync_slot(unit_snapshot: Dictionary, is_selected: bool, is_highlighted: bool) -> void:
	_ensure_built()
	if is_highlighted:
		_rim_mat.albedo_color = Color("#FACC15")
	elif is_selected:
		_rim_mat.albedo_color = Color("#38BDF8")
	elif bool(unit_snapshot.get("revealed_impostor", false)):
		_rim_mat.albedo_color = Color("#DC2626")
	elif not unit_snapshot.is_empty():
		_rim_mat.albedo_color = AssetRegistry.get_dept_color(String(unit_snapshot.get("dept", "AUDIT"))).darkened(0.25)
	else:
		_rim_mat.albedo_color = Color("#475569")
	_pawn.configure(unit_snapshot); _pawn.set_highlighted(is_selected, is_highlighted)

func set_shield_visible(show_shield: bool) -> void:
	_ensure_built(); _shield_ring.visible = show_shield

func get_pawn() -> UnitPawn3D:
	_ensure_built(); return _pawn
