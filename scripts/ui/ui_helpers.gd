class_name UI
extends RefCounted
## Kleine helpers om UI in code op te bouwen (geen .tscn nodig).

const ACCENT := Color("ff7a3d")
const TEXT := Color("f4f4f4")
const DIM := Color("9aa0a6")
const GOOD := Color("5bd17a")
const BAD := Color("ff5a5a")
const BLUE := Color("3fa9ff")
const YELLOW := Color("ffd23f")
const PANEL_BG := Color(0.05, 0.055, 0.08, 0.88)

static var _theme: Theme
static var _pixel: Font


## Pixel-lettertype (Pixelify Sans, OFL-licentie): scherp, zonder anti-aliasing. Tekens die
## er niet in zitten (pijltjes, sterren, emoji) komen uit het systeemlettertype.
static func pixel_font() -> Font:
	if _pixel != null:
		return _pixel
	var ff := load("res://assets/fonts/PixelifySans.ttf") as FontFile
	if ff == null:
		_pixel = ThemeDB.fallback_font
		return _pixel
	ff = ff.duplicate() as FontFile
	# Grijze anti-aliasing: blijft leesbaar op kleine/oneven groottes (OSD-tekst)
	ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	ff.hinting = TextServer.HINTING_NONE
	ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	ff.fallbacks = [SystemFont.new()]
	var fv := FontVariation.new()
	fv.base_font = ff
	fv.variation_opentype = {"wght": 500}
	_pixel = fv
	return _pixel


## Overal het pixel-lettertype gebruiken, ook in getekende tekst (OSD, draw_string).
static func use_pixel_font() -> void:
	ThemeDB.fallback_font = pixel_font()
	# Ook het standaardthema (alle Labels zonder eigen thema, zoals de OSD in de lucht)
	var dt := ThemeDB.get_default_theme()
	if dt != null:
		dt.default_font = pixel_font()
	var pt := ThemeDB.get_project_theme()
	if pt != null:
		pt.default_font = pixel_font()


## Pixel-art: tekent `inner` op een kleiner doek (1/shrink) en schaalt dat op zonder
## vervaging, zodat je grove, scherpe pixels ziet.
static func pixelate(inner: Control, shrink: int = 3) -> SubViewportContainer:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.stretch_shrink = shrink
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_vertices_to_pixel = true
	vp.snap_2d_transforms_to_pixel = true
	vp.gui_disable_input = true
	c.add_child(vp)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(inner)
	return c


## Gedeelde stijl: donkere panelen, knoppen met neonrand die oplichten bij hover.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = pixel_font()
	t.default_font_size = 18
	var normal := _sb(Color(0.08, 0.085, 0.12), Color(0.2, 0.22, 0.3), 2)
	var hover := _sb(Color(0.12, 0.1, 0.12), ACCENT, 2)
	hover.shadow_color = Color(ACCENT, 0.35)
	hover.shadow_size = 8
	var pressed := _sb(ACCENT.darkened(0.45), ACCENT, 2)
	var disabled := _sb(Color(0.06, 0.06, 0.08), Color(0.13, 0.13, 0.17), 2)
	var focus := _sb(Color(0, 0, 0, 0), BLUE, 2)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(0.4, 0.42, 0.5))
	var panel := _sb(PANEL_BG, Color(0.18, 0.2, 0.3), 1)
	panel.set_corner_radius_all(0)
	panel.set_content_margin_all(22)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", TEXT)
	var bar_bg := _sb(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	_theme = t
	return t


static func _sb(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## Neon-titel: felle letters met gekleurde gloed.
static func neon_label(text: String, size: int, color: Color) -> Label:
	var l := label(text, size, color.lightened(0.35))
	l.add_theme_constant_override("outline_size", maxi(4, size / 7))
	l.add_theme_color_override("font_outline_color", Color(color, 0.55))
	l.add_theme_color_override("font_shadow_color", Color(color, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", maxi(10, size / 3))
	return l


## Paneel vastgezet aan een kant van het scherm.
static func side_panel(parent: Control, left: bool, width: float, margin: float = 32.0) -> VBoxContainer:
	var pc := PanelContainer.new()
	if left:
		pc.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		pc.offset_left = margin
		pc.offset_right = margin + width
	else:
		pc.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		pc.offset_left = -margin - width
		pc.offset_right = -margin
	pc.offset_top = margin
	pc.offset_bottom = -margin
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	return vb


## Balkje met label, voor stats.
static func stat_bar(name: String, value_text: String, frac: float, color: Color) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var row := hbox()
	var n := label(name, 15, DIM)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(label(value_text, 15, TEXT))
	vb.add_child(row)
	var b := ProgressBar.new()
	b.show_percentage = false
	b.min_value = 0.0
	b.max_value = 1.0
	b.value = clampf(frac, 0.03, 1.0)
	b.custom_minimum_size = Vector2(0, 8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(0)
	b.add_theme_stylebox_override("fill", fill)
	vb.add_child(b)
	return vb


static func label(text: String, size: int = 20, color: Color = TEXT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


static func button(text: String, callback: Callable, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, size * 2.0)
	b.pressed.connect(callback)
	b.pressed.connect(func() -> void: Sound.play("click"))
	return b


## Volledig scherm met donkere achtergrond en een gecentreerd paneel.
## Geeft de VBoxContainer in het paneel terug.
static func screen(parent: Control, min_width: float = 640.0) -> VBoxContainer:
	parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("15171c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("22252d")
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(min_width, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	return vb


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func format_time(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
