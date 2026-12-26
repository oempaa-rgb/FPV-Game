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
const PANEL_BG := Color(0.06, 0.045, 0.1, 0.9)
const PURPLE := Color("b06bff")
## Kleinste lettergrootte in menu's: het pixel-lettertype is kleiner niet goed leesbaar
const MIN_FONT := 15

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
	# Knoppen in arcade-stijl: donkerpaarse basis, lichte bovenrand (bevel) en een harde
	# pixel-schaduw; bij hover/focus licht de rand op in de accentkleur.
	var normal := _sb(Color(0.11, 0.08, 0.18), Color(0.32, 0.26, 0.5), 2)
	normal.border_width_top = 3
	normal.border_color = Color(0.36, 0.3, 0.56)
	normal.shadow_color = Color(0, 0, 0, 0.55)
	normal.shadow_size = 0
	normal.shadow_offset = Vector2(3, 3)
	var hover := _sb(Color(0.22, 0.12, 0.2), ACCENT, 3)
	hover.shadow_color = Color(ACCENT, 0.4)
	hover.shadow_size = 10
	var pressed := _sb(ACCENT.darkened(0.4), ACCENT.lightened(0.2), 3)
	var disabled := _sb(Color(0.07, 0.06, 0.1), Color(0.15, 0.14, 0.2), 2)
	var focus := _sb(Color(0, 0, 0, 0), YELLOW, 3)
	for type in ["Button", "OptionButton", "MenuButton", "CheckButton", "CheckBox"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color(1.0, 0.95, 0.8))
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, Color(1.0, 0.95, 0.75))
		t.set_color("font_disabled_color", type, Color(0.42, 0.4, 0.52))
		t.set_color("font_outline_color", type, Color(0, 0, 0, 0.8))
		t.set_constant("outline_size", type, 3)
	for type in ["CheckButton", "CheckBox"]:
		t.set_stylebox("normal", type, _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))
	var panel := _sb(PANEL_BG, Color(0.35, 0.24, 0.55), 2)
	panel.border_width_top = 4
	panel.border_color = Color(0.45, 0.3, 0.7)
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_offset = Vector2(6, 6)
	panel.set_content_margin_all(22)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 2)
	t.set_constant("shadow_offset_y", "Label", 2)
	var bar_bg := _sb(Color(0, 0, 0, 0.5), Color(0.3, 0.25, 0.45), 1)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	# Invoervelden, lijsten en schuifbalken in dezelfde stijl
	var field := _sb(Color(0.05, 0.04, 0.09), Color(0.32, 0.26, 0.5), 2)
	var field_focus := _sb(Color(0.08, 0.05, 0.12), YELLOW, 2)
	for type in ["LineEdit", "SpinBox", "TextEdit"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_focus)
		t.set_color("font_color", type, TEXT)
	t.set_stylebox("panel", "ItemList", field)
	t.set_stylebox("panel", "PopupMenu", _sb(Color(0.08, 0.06, 0.13), PURPLE, 2))
	t.set_color("font_hover_color", "PopupMenu", YELLOW)
	t.set_stylebox("hover", "PopupMenu", _sb(Color(ACCENT, 0.3), Color(0, 0, 0, 0), 0))
	var slider := _sb(Color(0.15, 0.1, 0.25), Color(0.3, 0.25, 0.45), 1)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var filled := _sb(ACCENT.darkened(0.15), Color(0, 0, 0, 0), 0)
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var grab := _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0)
	t.set_stylebox("grabber_area", "VScrollBar", _sb(Color(0.25, 0.18, 0.4), Color(0, 0, 0, 0), 0))
	t.set_stylebox("scroll", "VScrollBar", _sb(Color(0.05, 0.04, 0.08, 0.6), Color(0, 0, 0, 0), 0))
	t.set_stylebox("grabber", "VScrollBar", _sb(PURPLE.darkened(0.2), Color(0, 0, 0, 0), 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", _sb(ACCENT, Color(0, 0, 0, 0), 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", _sb(ACCENT, Color(0, 0, 0, 0), 0))
	t.set_stylebox("focus", "ScrollContainer", grab)
	t.set_stylebox("panel", "TabContainer", panel)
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
	l.add_theme_font_size_override("font_size", maxi(size, MIN_FONT))
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


static func button(text: String, callback: Callable, size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	size = maxi(size, MIN_FONT + 1)
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, size * 2.0)
	b.pressed.connect(callback)
	b.pressed.connect(func() -> void: Sound.play("click"))
	return b


## Volledig scherm met donkere achtergrond en een gecentreerd paneel.
## Geeft de VBoxContainer in het paneel terug.
static func screen(parent: Control, min_width: float = 640.0) -> VBoxContainer:
	parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop(parent)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	var sb := (theme().get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(min_width, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	return vb


## Lange labels afbreken en lange knopteksten inkorten, zodat een paneel niet breder wordt
## dan het scherm.
static func fit_width(n: Node) -> void:
	if not is_instance_valid(n):
		return
	for c in n.get_children():
		if c is Label and (c as Label).text.length() > 30:
			(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(c as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(c as Label).custom_minimum_size.x = 120
		elif c is Button and not c is CheckBox and (c as Button).text.length() > 24:
			(c as Button).clip_text = true
			(c as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fit_width(c)


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func format_time(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]


## Bewegende pixel-achtergrond voor menu's (zelfde sfeer als het startscherm): paarse
## nachtlucht met twinkelende sterren, een synthwave-zon en een neon-raster dat naar je toe
## schuift. Voegt hem als eerste kind toe aan `parent`.
static func backdrop(parent: Control, accent: Color = ACCENT) -> Control:
	var bd := Backdrop.new()
	bd.accent = accent
	var px := pixelate(bd, 3)
	parent.add_child(px)
	parent.move_child(px, 0)
	return px


class Backdrop:
	extends Control
	var accent := ACCENT
	var _t := 0.0
	var _stars: Array = []

	func _ready() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = 7
		for i in 90:
			_stars.append([r.randf(), r.randf() * 0.62, r.randf() * TAU, r.randf_range(0.6, 1.0)])

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var hz := sz.y * 0.64
		# Lucht: banden van diep blauw naar paars/roze bij de horizon
		var bands := 14
		for i in bands:
			var k := float(i) / float(bands - 1)
			var col := Color(0.03, 0.03, 0.09).lerp(Color(0.2, 0.06, 0.24), k).lerp(Color(accent, 1.0).darkened(0.55), k * k * 0.5)
			draw_rect(Rect2(0, hz * float(i) / bands, sz.x, hz / bands + 1), col)
		for st: Array in _stars:
			var a := 0.35 + 0.65 * absf(sin(_t * 1.3 * float(st[3]) + float(st[2])))
			draw_rect(Rect2(float(st[0]) * sz.x, float(st[1]) * sz.y, 1, 1), Color(1, 1, 1, a * float(st[3])))
		# Zon met strepen
		var sc := Vector2(sz.x * 0.5, hz)
		var sr := sz.y * 0.22
		for y in range(int(sc.y - sr), int(sc.y)):
			var dy := sc.y - float(y)
			var w := sqrt(maxf(0.0, sr * sr - dy * dy))
			var k := dy / sr
			if fmod(dy, 6.0 + k * 6.0) < 2.0 and k < 0.5:
				continue
			draw_rect(Rect2(sc.x - w, y, w * 2.0, 1), Color(1.0, 0.85, 0.3).lerp(Color(accent, 1.0).lerp(Color(1.0, 0.2, 0.5), 0.4), 1.0 - k))
		# Vloer met neon-raster
		draw_rect(Rect2(0, hz, sz.x, sz.y - hz), Color(0.04, 0.02, 0.07))
		var gc := Color(accent, 0.7).lerp(Color(1.0, 0.3, 0.8, 0.7), 0.35)
		draw_rect(Rect2(0, hz, sz.x, 1), Color(gc, 1.0))
		var f := fmod(_t * 0.35, 1.0)
		for i in 12:
			var k := (float(i) + f) / 12.0
			var y := hz + (sz.y - hz) * k * k
			draw_rect(Rect2(0, y, sz.x, 1), Color(gc, 0.25 + 0.6 * k))
		for i in range(-14, 15):
			var x0 := sz.x * 0.5 + float(i) * sz.x * 0.02
			var x1 := sz.x * 0.5 + float(i) * sz.x * 0.16
			draw_line(Vector2(x0, hz), Vector2(x1, sz.y), Color(gc, 0.45), 1.0)
