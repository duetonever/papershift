class_name SlotTray3D
extends Node3D

var slot_index: int = 0
var _rim_mat: StandardMaterial3D = null
var _shield_ring: MeshInstance3D = null
var _pawn: UnitPawn3D = null
var _built: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	_rim_mat = StandardMaterial3D.new()
	_rim_mat.roughness = 0.78
	_rim_mat.metallic = 0.05
	_rim_mat.albedo_color = Color("#475569")

	# Outer beveled boardgame tray frame (inner dark felt well is batched in DeskStage3D static mesh!)
	var outer_mesh: BoxMesh = BoxMesh.new()
	outer_mesh.size = Vector3(1.08, 0.09, 1.02)
	add_child(_make_mesh(outer_mesh, _rim_mat, Vector3(0.0, 0.045, 0.0)))

	# Compliance shield ring (for M3-02 FX activation)
	var ring_mesh: CylinderMesh = CylinderMesh.new()
	ring_mesh.top_radius = 0.44
	ring_mesh.bottom_radius = 0.46
	ring_mesh.height = 0.05
	ring_mesh.radial_segments = 8
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.roughness = 0.5
	ring_mat.albedo_color = Color(0.22, 0.74, 0.97, 0.45)
	_shield_ring = _make_mesh(ring_mesh, ring_mat, Vector3(0.0, 0.12, 0.0))
	_shield_ring.visible = false
	add_child(_shield_ring)

	_pawn = UnitPawn3D.new()
	_pawn.position = Vector3(0.0, 0.095, 0.0)
	add_child(_pawn)


func sync_slot(unit_snapshot: Dictionary, is_selected: bool, is_highlighted: bool) -> void:
	_ensure_built()
	var is_revealed: bool = bool(unit_snapshot.get("revealed_impostor", false))
	if is_highlighted:
		_rim_mat.albedo_color = Color("#FACC15")
	elif is_selected:
		_rim_mat.albedo_color = Color("#38BDF8")
	elif is_revealed:
		_rim_mat.albedo_color = Color("#DC2626")
	elif not unit_snapshot.is_empty():
		_rim_mat.albedo_color = AssetRegistry.get_dept_color(String(unit_snapshot.get("dept", "AUDIT"))).darkened(0.25)
	else:
		_rim_mat.albedo_color = Color("#475569")

	_pawn.configure(unit_snapshot)
	_pawn.set_highlighted(is_selected, is_highlighted)


func set_shield_visible(show_shield: bool) -> void:
	_ensure_built()
	_shield_ring.visible = show_shield


func get_pawn() -> UnitPawn3D:
	_ensure_built()
	return _pawn


func _make_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
