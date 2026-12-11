class_name ThemeFactory
extends RefCounted

const REF_VIEWPORT_FULL_HD: Vector2i = Vector2i(1920, 1080)
const REF_VIEWPORT_DECK: Vector2i = Vector2i(1280, 800)
const SCALE_FULL_HD: float = 1.0
const SCALE_STEAM_DECK: float = 0.84

const NOTO_SC_REGULAR_PATHS: Array[String] = ["res://assets/third_party/noto-sans-cjk/NotoSansSC-Regular.ttf", "res://assets/third_party/noto-sans-cjk/NotoSansSC-Regular.otf"]
const NOTO_JP_REGULAR_PATHS: Array[String] = ["res://assets/third_party/noto-sans-cjk/NotoSansJP-Regular.ttf", "res://assets/third_party/noto-sans-cjk/NotoSansJP-Regular.otf"]
const NOTO_SC_BOLD_PATHS: Array[String] = ["res://assets/third_party/noto-sans-cjk/NotoSansSC-Bold.ttf", "res://assets/third_party/noto-sans-cjk/NotoSansSC-Bold.otf"]
const NOTO_JP_BOLD_PATHS: Array[String] = ["res://assets/third_party/noto-sans-cjk/NotoSansJP-Bold.ttf", "res://assets/third_party/noto-sans-cjk/NotoSansJP-Bold.otf"]
const SYSTEM_CJK_FALLBACK_NAMES: Array[String] = ["Noto Sans CJK SC", "Noto Sans CJK JP", "Microsoft YaHei UI", "Yu Gothic UI", "PingFang SC", "Noto Sans", "Segoe UI"]

const COLOR_SLATE_SURFACE: Color = Color("#1E293B")
const COLOR_DESK_BG: Color = Color("#0F172A")
const COLOR_PAPER: Color = Color("#F8FAFC")
const COLOR_TEXT_LIGHT: Color = Color("#F8FAFC")
const COLOR_TEXT_MUTED: Color = Color("#CBD5E1")
const COLOR_TEXT_DISABLED: Color = Color("#94A3B8")
const COLOR_GOLD_ACCENT: Color = Color("#D97706")
const COLOR_GOLD_PAPER: Color = Color("#FEF9C3")
const COLOR_CRISIS_RED: Color = Color("#DC2626")
const COLOR_BORDER_DEFAULT: Color = Color("#475569")
const COLOR_BORDER_SUBTLE: Color = Color("#334155")
const COLOR_FOCUS_SKY: Color = Color("#38BDF8")

const META_BASE_FONT_SIZE: StringName = &"_tf_base_font_size"
const META_BASE_RTL_FONT_SIZE: StringName = &"_tf_base_rtl_font_size"
const META_BASE_SEP: StringName = &"_tf_base_sep"
const META_BASE_MARGINS: StringName = &"_tf_base_margins"
const META_BASE_MIN_SIZE: StringName = &"_tf_base_min_size"
const META_BASE_SB_MARGINS: StringName = &"_tf_base_sb_margins"
const META_BASE_OFFSETS: StringName = &"_tf_base_offsets"
const META_BASE_LABEL_WRAP: StringName = &"_tf_base_label_wrap"

static func compute_scale_factor(viewport_size: Vector2i = REF_VIEWPORT_FULL_HD) -> float:
	if viewport_size.x <= 0 or viewport_size.y <= 0: return SCALE_FULL_HD
	if viewport_size.x >= REF_VIEWPORT_FULL_HD.x and viewport_size.y >= REF_VIEWPORT_FULL_HD.y: return SCALE_FULL_HD
	if viewport_size == REF_VIEWPORT_DECK: return SCALE_STEAM_DECK
	var min_r: float = minf(float(viewport_size.x) / float(REF_VIEWPORT_FULL_HD.x), float(viewport_size.y) / float(REF_VIEWPORT_FULL_HD.y))
	var deck_r: float = minf(float(REF_VIEWPORT_DECK.x) / float(REF_VIEWPORT_FULL_HD.x), float(REF_VIEWPORT_DECK.y) / float(REF_VIEWPORT_FULL_HD.y))
	if min_r <= deck_r:
		return clampf(SCALE_STEAM_DECK * (min_r / deck_r), 0.70, SCALE_STEAM_DECK)
	return lerpf(SCALE_STEAM_DECK, SCALE_FULL_HD, clampf((min_r - deck_r) / (1.0 - deck_r), 0.0, 1.0))

static func get_font_source_label() -> String:
	return "noto_bundled" if (_try_load_first_font(NOTO_SC_REGULAR_PATHS) != null or _try_load_first_font(NOTO_JP_REGULAR_PATHS) != null) else "system_cjk_fallback"

static func build_theme(viewport_size: Vector2i = REF_VIEWPORT_FULL_HD) -> Theme:
	var sc: float = compute_scale_factor(viewport_size)
	var reg: Font = _resolve_primary_font(false)
	var bold: Font = _resolve_primary_font(true)
	var t: Theme = Theme.new()
	t.default_font = reg
	t.default_font_size = _scaled_px(18, sc, 12)

	t.set_font("font", "Label", reg); t.set_font_size("font_size", "Label", _scaled_px(18, sc, 12))
	t.set_color("font_color", "Label", COLOR_TEXT_LIGHT); t.set_constant("line_spacing", "Label", _scaled_px(3, sc, 1))

	t.set_font("font", "Button", reg); t.set_font_size("font_size", "Button", _scaled_px(16, sc, 12))
	t.set_color("font_color", "Button", COLOR_TEXT_LIGHT); t.set_color("font_hover_color", "Button", Color("#FFFFFF"))
	t.set_color("font_pressed_color", "Button", COLOR_GOLD_PAPER); t.set_color("font_disabled_color", "Button", COLOR_TEXT_DISABLED)
	t.set_constant("h_separation", "Button", _scaled_px(6, sc, 3))
	var px: int = _scaled_px(10, sc, 5); var py: int = _scaled_px(5, sc, 3)
	t.set_stylebox("normal", "Button", _make_flat_box(COLOR_BORDER_SUBTLE, COLOR_BORDER_DEFAULT, 1, 6, px, py))
	t.set_stylebox("hover", "Button", _make_flat_box(COLOR_BORDER_SUBTLE.lightened(0.12), COLOR_FOCUS_SKY, 1, 6, px, py))
	t.set_stylebox("pressed", "Button", _make_flat_box(COLOR_SLATE_SURFACE, COLOR_GOLD_ACCENT, 2, 6, px, py))
	t.set_stylebox("disabled", "Button", _make_flat_box(COLOR_DESK_BG, COLOR_BORDER_SUBTLE, 1, 6, px, py))
	t.set_stylebox("focus", "Button", _make_flat_box(Color(0, 0, 0, 0), COLOR_FOCUS_SKY, 2, 6, px, py))

	var rtl_px: int = _scaled_px(18, sc, 12)
	for fn_key: String in ["normal_font", "italics_font", "mono_font"]:
		t.set_font(fn_key, "RichTextLabel", reg)
	for fn_key: String in ["bold_font", "bold_italics_font"]:
		t.set_font(fn_key, "RichTextLabel", bold)
	for sz_key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		t.set_font_size(sz_key, "RichTextLabel", rtl_px)
	t.set_color("default_color", "RichTextLabel", COLOR_TEXT_LIGHT)
	t.set_constant("line_separation", "RichTextLabel", _scaled_px(3, sc, 1))

	var pad: int = _scaled_px(10, sc, 6)
	t.set_stylebox("panel", "PanelContainer", _make_flat_box(COLOR_SLATE_SURFACE, COLOR_BORDER_DEFAULT, 2, 8, pad, pad))
	t.set_constant("separation", "VBoxContainer", _scaled_px(10, sc, 4))
	t.set_constant("separation", "HBoxContainer", _scaled_px(10, sc, 4))
	var mh: int = _scaled_px(18, sc, 10); var mv: int = _scaled_px(14, sc, 8)
	for m_pair: Array in [["margin_left", mh], ["margin_right", mh], ["margin_top", mv], ["margin_bottom", mv]]:
		t.set_constant(String(m_pair[0]), "MarginContainer", int(m_pair[1]))

	t.set_stylebox("panel", "TooltipPanel", _make_flat_box(COLOR_DESK_BG, COLOR_GOLD_ACCENT, 2, 6, _scaled_px(10, sc, 6), _scaled_px(8, sc, 4)))
	t.set_font("font", "TooltipLabel", reg); t.set_font_size("font_size", "TooltipLabel", _scaled_px(15, sc, 12))
	t.set_color("font_color", "TooltipLabel", COLOR_TEXT_LIGHT)
	return t

static func apply_to_root(root_ctrl: Control, viewport_size: Vector2i = REF_VIEWPORT_FULL_HD) -> Theme:
	var theme: Theme = build_theme(viewport_size)
	if root_ctrl == null: return theme
	root_ctrl.theme = theme
	var ok_vp: bool = viewport_size.x > 0 and viewport_size.y > 0
	var ws: float = clampf(float(viewport_size.x) / float(REF_VIEWPORT_FULL_HD.x), 0.60, 1.0) if ok_vp else SCALE_FULL_HD
	var hs: float = clampf(float(viewport_size.y) / float(REF_VIEWPORT_FULL_HD.y), 0.60, 1.0) if ok_vp else SCALE_FULL_HD
	_apply_responsive_metrics_recursive(root_ctrl, compute_scale_factor(viewport_size), ws, hs)
	return theme

static func _apply_responsive_metrics_recursive(node: Node, typo_s: float, ws: float, hs: float) -> void:
	var compact: bool = (typo_s < 0.999) or (ws < 0.999) or (hs < 0.999)
	var sp_s: float = minf(ws, hs)
	var fs_s: float = minf(typo_s, lerpf(sp_s, typo_s, 0.55)) if compact else 1.0

	if node is Control:
		var c: Control = node as Control
		if is_equal_approx(c.anchor_left, 0.0) and is_equal_approx(c.anchor_top, 0.0) and is_equal_approx(c.anchor_right, 1.0) and is_equal_approx(c.anchor_bottom, 1.0) and is_equal_approx(c.offset_left, 0.0) and is_equal_approx(c.offset_top, 0.0) and c.offset_right < -1.0 and c.offset_bottom < -1.0:
			c.offset_right = 0.0; c.offset_bottom = 0.0
		if c.has_theme_font_size_override("font_size"):
			var bfs: int = int(_meta(c, META_BASE_FONT_SIZE, c.get_theme_font_size("font_size")))
			c.add_theme_font_size_override("font_size", bfs if not compact else _scaled_px(bfs, fs_s, 11))
		if c is RichTextLabel and c.has_theme_font_size_override("normal_font_size"):
			var brtl: int = int(_meta(c, META_BASE_RTL_FONT_SIZE, c.get_theme_font_size("normal_font_size")))
			c.add_theme_font_size_override("normal_font_size", brtl if not compact else _scaled_px(brtl, fs_s, 12))
		if c is BoxContainer and c.has_theme_constant_override("separation"):
			var bsep: int = int(_meta(c, META_BASE_SEP, c.get_theme_constant("separation")))
			c.add_theme_constant_override("separation", bsep if not compact else _scaled_px(bsep, (ws if c is HBoxContainer else hs) * 0.72, 2))
		if c is MarginContainer and (c.has_theme_constant_override("margin_left") or c.has_theme_constant_override("margin_right") or c.has_theme_constant_override("margin_top") or c.has_theme_constant_override("margin_bottom")):
			var bm: PackedInt32Array = _meta(c, META_BASE_MARGINS, PackedInt32Array([c.get_theme_constant("margin_left"), c.get_theme_constant("margin_right"), c.get_theme_constant("margin_top"), c.get_theme_constant("margin_bottom")])) as PackedInt32Array
			c.add_theme_constant_override("margin_left", bm[0] if not compact else _scaled_px(bm[0], ws * 0.85, 6))
			c.add_theme_constant_override("margin_right", bm[1] if not compact else _scaled_px(bm[1], ws * 0.85, 6))
			c.add_theme_constant_override("margin_top", bm[2] if not compact else _scaled_px(bm[2], hs * 0.75, 4))
			c.add_theme_constant_override("margin_bottom", bm[3] if not compact else _scaled_px(bm[3], hs * 0.75, 4))
		if c is PanelContainer and c.has_theme_stylebox_override("panel") and c.get_theme_stylebox("panel") is StyleBoxFlat:
			var fl: StyleBoxFlat = c.get_theme_stylebox("panel") as StyleBoxFlat
			var bsb: PackedFloat32Array = _meta(c, META_BASE_SB_MARGINS, PackedFloat32Array([fl.content_margin_left, fl.content_margin_right, fl.content_margin_top, fl.content_margin_bottom])) as PackedFloat32Array
			var pf: float = sp_s * 0.80
			fl.content_margin_left = bsb[0] if not compact else maxf(4.0, round(bsb[0] * pf))
			fl.content_margin_right = bsb[1] if not compact else maxf(4.0, round(bsb[1] * pf))
			fl.content_margin_top = bsb[2] if not compact else maxf(3.0, round(bsb[2] * pf))
			fl.content_margin_bottom = bsb[3] if not compact else maxf(3.0, round(bsb[3] * pf))
		var bmin: Vector2 = _meta(c, META_BASE_MIN_SIZE, c.custom_minimum_size) as Vector2
		if bmin != Vector2.ZERO:
			if not compact: c.custom_minimum_size = bmin
			elif String(c.name) == "Stage3DWindowSpacer": c.custom_minimum_size = Vector2(round(bmin.x * ws), maxf(28.0, round(bmin.y * hs * 0.45)))
			else:
				var xf: float = ws * 0.92 if (c is Button) else sp_s
				c.custom_minimum_size = Vector2(round(bmin.x * xf) if bmin.x > 0.0 else 0.0, round(bmin.y * hs * 0.84) if bmin.y > 0.0 else 0.0)
			if c is StampBadge: c.pivot_offset = c.custom_minimum_size * 0.5
		if c is PanelContainer and is_equal_approx(c.anchor_left, 0.5) and is_equal_approx(c.anchor_right, 0.5) and is_equal_approx(c.anchor_top, 0.5) and is_equal_approx(c.anchor_bottom, 0.5):
			var boff: PackedFloat32Array = _meta(c, META_BASE_OFFSETS, PackedFloat32Array([c.offset_left, c.offset_right, c.offset_top, c.offset_bottom])) as PackedFloat32Array
			c.offset_left = boff[0] if not compact else round(boff[0] * typo_s)
			c.offset_right = boff[1] if not compact else round(boff[1] * typo_s)
			c.offset_top = boff[2] if not compact else round(boff[2] * typo_s)
			c.offset_bottom = boff[3] if not compact else round(boff[3] * typo_s)
		if c is Label:
			var l: Label = c as Label
			var bw: PackedInt32Array = _meta(l, META_BASE_LABEL_WRAP, PackedInt32Array([int(l.autowrap_mode), int(l.text_overrun_behavior), 1 if l.clip_text else 0])) as PackedInt32Array
			if not compact:
				l.autowrap_mode = bw[0] as TextServer.AutowrapMode; l.text_overrun_behavior = bw[1] as TextServer.OverrunBehavior; l.clip_text = (bw[2] != 0)
			elif bw[0] == int(TextServer.AUTOWRAP_OFF):
				var p: Node = l.get_parent()
				if p is HBoxContainer and (l.size_flags_horizontal & Control.SIZE_EXPAND_FILL) != 0:
					l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; l.clip_text = true
				elif p is VBoxContainer:
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for ch: Node in node.get_children():
		_apply_responsive_metrics_recursive(ch, typo_s, ws, hs)

static func _resolve_primary_font(bold: bool) -> Font:
	var sys_fb: SystemFont = _build_system_cjk_font(bold)
	var sc_f: Font = _try_load_first_font(NOTO_SC_BOLD_PATHS if bold else NOTO_SC_REGULAR_PATHS)
	var jp_f: Font = _try_load_first_font(NOTO_JP_BOLD_PATHS if bold else NOTO_JP_REGULAR_PATHS)
	if bold and sc_f == null and jp_f == null:
		var rsc: Font = _try_load_first_font(NOTO_SC_REGULAR_PATHS)
		var rjp: Font = _try_load_first_font(NOTO_JP_REGULAR_PATHS)
		if rsc != null or rjp != null:
			var fv: FontVariation = FontVariation.new()
			fv.base_font = _compose_bundled_chain(rsc, rjp, _build_system_cjk_font(false))
			fv.variation_embolden = 0.35
			return fv
		return sys_fb
	return _compose_bundled_chain(sc_f, jp_f, sys_fb) if (sc_f != null or jp_f != null) else sys_fb

static func _compose_bundled_chain(sc_f: Font, jp_f: Font, sys_fb: SystemFont) -> Font:
	var fbs: Array[Font] = []
	if sc_f != null and jp_f != null: fbs.append(jp_f)
	fbs.append(sys_fb)
	var fv: FontVariation = FontVariation.new()
	fv.base_font = sc_f if sc_f != null else jp_f
	fv.fallbacks = fbs
	return fv

static func _build_system_cjk_font(bold: bool) -> SystemFont:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(SYSTEM_CJK_FALLBACK_NAMES)
	sf.allow_system_fallback = true
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf.hinting = TextServer.HINTING_LIGHT
	sf.font_weight = 700 if bold else 400
	return sf

static func _try_load_first_font(paths: Array[String]) -> Font:
	for p: String in paths:
		if ResourceLoader.exists(p):
			var res: Resource = ResourceLoader.load(p)
			if res is Font: return res as Font
		if FileAccess.file_exists(p):
			var ff: FontFile = FontFile.new()
			if ff.load_dynamic_font(p) == OK:
				ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
				ff.hinting = TextServer.HINTING_LIGHT
				return ff
	return null

static func _make_flat_box(bg: Color, border: Color, bw: int, radius: int, px: int, py: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(px); sb.content_margin_right = float(px)
	sb.content_margin_top = float(py); sb.content_margin_bottom = float(py)
	return sb

static func _scaled_px(base_px: int, factor: float, min_px: int) -> int:
	return maxi(min_px, int(round(float(base_px) * factor)))

static func _meta(node: Node, key: StringName, fallback: Variant) -> Variant:
	if node.has_meta(key): return node.get_meta(key)
	node.set_meta(key, fallback)
	return fallback
