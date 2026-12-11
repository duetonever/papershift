class_name RosterSlotCard
extends PanelContainer

signal slot_clicked(slot_idx: int)
signal slot_swapped(from_idx: int, to_idx: int)

var slot_index: int = -1
var can_drag: bool = false
var drag_preview_text: String = ""


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
		slot_clicked.emit(slot_index)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not can_drag:
		return null
	var preview: PanelContainer = UiStyleHelper.make_panel(Color("#1E293B"), Color("#38BDF8"), 2, 8)
	var lbl: Label = UiStyleHelper.make_label(18, Color("#F8FAFC"))
	lbl.text = drag_preview_text
	preview.add_child(lbl)
	set_drag_preview(preview)
	return {"type": "roster_slot", "from_index": slot_index}


func _can_drop_data(_at_position: Vector2, drop_data: Variant) -> bool:
	return (drop_data is Dictionary) and String((drop_data as Dictionary).get("type", "")) == "roster_slot" and int((drop_data as Dictionary).get("from_index", -1)) != slot_index


func _drop_data(_at_position: Vector2, drop_data: Variant) -> void:
	if drop_data is Dictionary:
		var from_idx: int = int((drop_data as Dictionary).get("from_index", -1))
		if from_idx >= 0 and from_idx != slot_index:
			slot_swapped.emit(from_idx, slot_index)
