class_name StampBadge
extends Control

var stamp_color_name: String = "blue"
var stamp_shape_name: String = "circle"
var is_upside_down: bool = false
var is_clue_highlighted: bool = false
var label_text: String = ""

var _lbl: Label = null
var _pulse_tween: Tween = null


func _init() -> void:
	custom_minimum_size = Vector2(96, 96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl.add_theme_font_size_override("font_size", 14)
	add_child(_lbl)
	_apply_visuals()
	if is_clue_highlighted:
		play_pulse()


func _exit_tree() -> void:
	_kill_pulse_tween()


func configure(
	color_name: String,
	shape_name: String,
	upside_down: bool,
	text_str: String,
	clue_highlighted: bool = false
) -> void:
	stamp_color_name = color_name
	stamp_shape_name = shape_name
	is_upside_down = upside_down
	label_text = text_str
	is_clue_highlighted = clue_highlighted
	_apply_visuals()


func _apply_visuals() -> void:
	pivot_offset = (size if size != Vector2.ZERO else custom_minimum_size) * 0.5
	rotation = PI if is_upside_down else 0.0
	if _lbl != null:
		_lbl.text = label_text
		_lbl.add_theme_color_override("font_color", _resolve_color())
	queue_redraw()


func play_pulse() -> void:
	if not is_inside_tree():
		return
	_kill_pulse_tween()
	pivot_offset = (size if size != Vector2.ZERO else custom_minimum_size) * 0.5
	scale = Vector2.ONE
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "scale", Vector2(1.16, 1.16), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pulse_tween.finished.connect(_on_pulse_finished)


func _kill_pulse_tween() -> void:
	if _pulse_tween != null and is_instance_valid(_pulse_tween):
		_pulse_tween.kill()
	_pulse_tween = null
	scale = Vector2.ONE


func _on_pulse_finished() -> void:
	_pulse_tween = null
	scale = Vector2.ONE


func _resolve_color() -> Color:
	match stamp_color_name:
		"blue":
			return Color("#2563EB")
		"red":
			return Color("#DC2626")
		"green":
			return Color("#16A34A")
		"amber":
			return Color("#D97706")
		"purple":
			return Color("#7C3AED")
		_:
			return Color("#475569")


func _draw() -> void:
	if is_clue_highlighted:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.94, 0.27, 0.27, 0.22), true)
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color("#EF4444"), false, 3.0)

	var c: Color = _resolve_color()
	var fill_c: Color = Color(c.r, c.g, c.b, 0.12)
	var rect: Rect2 = Rect2(Vector2(6, 6), size - Vector2(12, 12))
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.42

	if stamp_shape_name == "square":
		draw_rect(rect, fill_c, true)
		draw_rect(rect, c, false, 4.0)
		draw_rect(rect.grow(-6.0), c, false, 1.5)
		draw_line(Vector2(center.x - 14.0, rect.position.y + 8.0), Vector2(center.x + 14.0, rect.position.y + 8.0), c, 3.0)
	else:
		draw_circle(center, radius, fill_c)
		draw_arc(center, radius, 0.0, TAU, 48, c, 4.0, true)
		draw_arc(center, radius - 6.0, 0.0, TAU, 48, c, 1.5, true)
		draw_line(Vector2(center.x - 12.0, center.y - radius + 12.0), Vector2(center.x + 12.0, center.y - radius + 12.0), c, 3.0)
