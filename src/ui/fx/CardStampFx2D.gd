class_name CardStampFx2D
extends Control

var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _fx_tween: Tween = null
var _built: bool = false
var _last_is_hit: bool = true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 68)


func _ready() -> void:
	_ensure_built()


func _exit_tree() -> void:
	_kill_fx_tween()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 12

	_banner_panel = PanelContainer.new()
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
	_banner_panel.offset_left = -124
	_banner_panel.offset_right = 124
	_banner_panel.offset_top = -34
	_banner_panel.offset_bottom = 34
	add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.add_theme_font_size_override("font_size", 22)
	_banner_panel.add_child(_banner_label)


func play_stamp_impact(is_hit: bool) -> void:
	_ensure_built()
	_last_is_hit = is_hit

	var border_col: Color = Color("#DC2626") if is_hit else Color("#D97706")
	var bg_col: Color = Color(0.99, 0.94, 0.94, 0.92) if is_hit else Color(0.996, 0.976, 0.765, 0.92)
	var text_col: Color = Color("#DC2626") if is_hit else Color("#B91C1C")
	UiStyleHelper.style_panel(_banner_panel, bg_col, border_col, 4, 10)
	_banner_label.add_theme_color_override("font_color", text_col)
	_banner_label.text = tr("FX_STAMP_REJECTED") if is_hit else tr("FX_STAMP_MISS")

	var eff_size: Vector2 = size if size != Vector2.ZERO else custom_minimum_size
	pivot_offset = eff_size * 0.5
	rotation_degrees = -11.0 if is_hit else 9.0

	if not is_inside_tree():
		return
	_kill_fx_tween()

	scale = Vector2(2.0, 2.0)
	modulate = Color(1.0, 1.0, 1.0, 0.0)

	_fx_tween = create_tween()
	_fx_tween.tween_property(self, "scale", Vector2(0.94, 0.94), 0.10).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_fx_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.07)
	_fx_tween.tween_property(self, "scale", Vector2.ONE, 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_interval(0.40)
	_fx_tween.tween_property(self, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fx_tween.finished.connect(_on_fx_finished)


func get_banner_text() -> String:
	_ensure_built()
	return _banner_label.text


func is_hit_fx() -> bool:
	return _last_is_hit


func _kill_fx_tween() -> void:
	if _fx_tween != null and is_instance_valid(_fx_tween):
		_fx_tween.kill()
	_fx_tween = null


func _on_fx_finished() -> void:
	_fx_tween = null
	queue_free()
