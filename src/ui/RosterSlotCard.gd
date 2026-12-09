class_name RosterSlotCard
extends PanelContainer

signal slot_clicked(slot_idx: int)
signal slot_swapped(from_idx: int, to_idx: int)

var slot_index: int = -1
var can_drag: bool = false
var drag_preview_text: String = ""


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			slot_clicked.emit(slot_index)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not can_drag:
		return null
	var preview: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#1E293B")
	sb.border_color = Color("#38BDF8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	preview.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.text = drag_preview_text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	preview.add_child(lbl)
	set_drag_preview(preview)
	return {"type": "roster_slot", "from_index": slot_index}


func _can_drop_data(_at_position: Vector2, drop_data: Variant) -> bool:
	if not (drop_data is Dictionary):
		return false
	var d: Dictionary = drop_data as Dictionary
	return String(d.get("type", "")) == "roster_slot" and int(d.get("from_index", -1)) != slot_index


func _drop_data(_at_position: Vector2, drop_data: Variant) -> void:
	if drop_data is Dictionary:
		var from_idx: int = int((drop_data as Dictionary).get("from_index", -1))
		if from_idx >= 0 and from_idx != slot_index:
			slot_swapped.emit(from_idx, slot_index)
