class_name UiStyleHelper
extends RefCounted


static func make_panel(bg_color: Color, border_color: Color, border_w: int, pad: int) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	style_panel(p, bg_color, border_color, border_w, pad)
	return p


static func make_roster_slot(bg_color: Color, border_color: Color, border_w: int, pad: int) -> RosterSlotCard:
	var p: RosterSlotCard = RosterSlotCard.new()
	style_panel(p, bg_color, border_color, border_w, pad)
	return p


static func style_panel(p: PanelContainer, bg_color: Color, border_color: Color, border_w: int, pad: int) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	p.add_theme_stylebox_override("panel", sb)


static func make_label(font_size: int, font_color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", font_color)
	return l


static func make_icon_stat(icon_key: String, lbl: Label, tint: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var tex: Texture2D = AssetRegistry.get_hud_icon(icon_key)
	if tex != null:
		var tr_node: TextureRect = TextureRect.new()
		tr_node.texture = tex
		tr_node.custom_minimum_size = Vector2(26, 26)
		tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_node.modulate = tint
		hb.add_child(tr_node)
	hb.add_child(lbl)
	return hb


static func make_action_button(bg_color: Color, font_size: int, min_h: int, tex_key: String = "") -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color("#FFFFFF"))
	var btn_tex: Texture2D = AssetRegistry.get_button_texture(tex_key) if tex_key != "" else null
	if btn_tex != null:
		var sbt: StyleBoxTexture = StyleBoxTexture.new()
		sbt.texture = btn_tex
		sbt.texture_margin_left = 10
		sbt.texture_margin_right = 10
		sbt.texture_margin_top = 8
		sbt.texture_margin_bottom = 12
		sbt.content_margin_left = 10
		sbt.content_margin_right = 10
		sbt.modulate_color = Color(0.92, 0.92, 0.92, 1.0)
		b.add_theme_stylebox_override("normal", sbt)
		var sbt_h: StyleBoxTexture = sbt.duplicate() as StyleBoxTexture
		sbt_h.modulate_color = Color(1.08, 1.08, 1.08, 1.0)
		b.add_theme_stylebox_override("hover", sbt_h)
		var sbt_d: StyleBoxTexture = sbt.duplicate() as StyleBoxTexture
		sbt_d.modulate_color = Color(0.45, 0.45, 0.45, 0.8)
		b.add_theme_stylebox_override("disabled", sbt_d)
		return b
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg_color.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb_h)
	var sb_d: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color("#475569")
	b.add_theme_stylebox_override("disabled", sb_d)
	return b


static func create_desk_containers(host: Control) -> Dictionary:
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_rect: ColorRect = ColorRect.new()
	bg_rect.color = Color("#0F172A")
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(bg_rect)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 24)
	root_margin.add_theme_constant_override("margin_right", 24)
	root_margin.add_theme_constant_override("margin_top", 18)
	root_margin.add_theme_constant_override("margin_bottom", 18)
	host.add_child(root_margin)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_vbox)

	var mid_hbox: HBoxContainer = HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.size_flags_stretch_ratio = 1.45
	mid_hbox.add_theme_constant_override("separation", 18)

	var top_bar: TopBarView = TopBarView.new()
	var shop_view: ShopWindowView = ShopWindowView.new()
	var crisis_view: CrisisPanelView = CrisisPanelView.new()
	var roster_view: RosterQueueView = RosterQueueView.new()
	var overlay_view: BattleOverlayView = BattleOverlayView.new()

	main_vbox.add_child(top_bar)
	main_vbox.add_child(mid_hbox)
	mid_hbox.add_child(shop_view)
	mid_hbox.add_child(crisis_view)
	main_vbox.add_child(roster_view)
	host.add_child(overlay_view)

	return {
		"bg_rect": bg_rect,
		"top_bar_view": top_bar,
		"shop_window_view": shop_view,
		"crisis_panel_view": crisis_view,
		"roster_queue_view": roster_view,
		"battle_overlay_view": overlay_view
	}

