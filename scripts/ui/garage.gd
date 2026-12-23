class_name Garage
extends Control
## Garage: je drone staat op een draaiplateau op de werktafel, met losse onderdelen en
## gereedschap om hem heen. Links de stats, rechts tabbladen per categorie (onderdelen met
## plaatjes + shop) en STYLE (lak, LEDs, camerahoek). Klik een onderdeel om het te monteren.

signal back

const CARD_THUMB := 72
## Tabbladen: "all", de slots, en "style" (uiterlijk).
const TABS := ["all", "frame", "motors", "props", "battery", "camera", "style"]
const TAB_LABELS := {"all": "ALL", "frame": "FRAME", "motors": "MOTORS", "props": "PROPS",
	"battery": "BATTERY", "camera": "CAMERA", "style": "STYLE"}
## Lakkleuren: [naam, html]. De eerste = standaardkleur van het onderdeel.
const SWATCHES := [["Stock", ""], ["Hot pink", "ff4fa3"], ["Orange", "ff7a2f"], ["Yellow", "ffd23f"],
	["Lime", "5fe07a"], ["Cyan", "3fd6ff"], ["Blue", "3f6bff"], ["Purple", "9b5cff"], ["Red", "ff3b3b"],
	["White", "eeeeee"], ["Black", "1c1c22"]]
## Wat je kunt lakken: [livery-sleutel, kopje].
const PAINT_GROUPS := [["frame", "FRAME / CANOPY"], ["props", "PROPS"], ["motors", "MOTOR BELLS"], ["led", "LEDS"]]

var showroom: DroneShowroom
var thumbs: PartThumbs
var _stats_box: VBoxContainer
var _list: VBoxContainer
var _credits_label: Label
var _rects: Dictionary = {}  # part id -> Array[TextureRect]
var _scroll_pos: int = 0
var _scroll: ScrollContainer
var _tab: String = "all"
var _tab_buttons: Dictionary = {}  # tab -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	showroom = DroneShowroom.new()
	showroom.workbench = true
	showroom.view_offset = 0.1
	add_child(showroom)
	thumbs = PartThumbs.new()
	add_child(thumbs)
	thumbs.thumb_ready.connect(_on_thumb)
	_vignette()

	# ---------- Links: stats ----------
	var left := UI.side_panel(self, true, 330.0)
	var hb := UI.hbox(10)
	hb.add_child(UI.neon_label("GARAGE", 46, UI.ACCENT))
	left.add_child(hb)
	_credits_label = UI.label("", 20, UI.YELLOW)
	left.add_child(_credits_label)
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 8)
	_stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_stats_box)
	left.add_child(UI.button("◀  BACK", func() -> void: back.emit(), 22))

	# ---------- Rechts: onderdelen + shop ----------
	var right := UI.side_panel(self, false, 500.0)
	# Onder de MUSIC/OPTIONS-knoppen rechtsboven beginnen
	(right.get_parent() as Control).offset_top = 92.0
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	right.add_child(tabs)
	for t: String in TABS:
		var tb := Button.new()
		tb.text = TAB_LABELS[t]
		tb.toggle_mode = true
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size.y = 34
		tb.add_theme_font_size_override("font_size", 12)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb := (UI.theme().get_stylebox(st, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.content_margin_left = 2
			sb.content_margin_right = 2
			tb.add_theme_stylebox_override(st, sb)
		tb.pressed.connect(_select_tab.bind(t))
		tabs.add_child(tb)
		_tab_buttons[t] = tb
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)

	_refresh()


func _refresh() -> void:
	var build := GameState.current_build()
	showroom.set_build(build)
	_credits_label.text = "◆ %d credits" % GameState.credits
	for t: String in _tab_buttons:
		(_tab_buttons[t] as Button).set_pressed_no_signal(t == _tab)
	_fill_stats(build)
	if _tab == "style":
		_fill_style(build)
	else:
		_fill_list(build)
	_fill_bench()


func _select_tab(tab: String) -> void:
	if tab != _tab:
		_scroll.scroll_vertical = 0
	_tab = tab
	_refresh()


## Werktafel bijwerken: losse onderdelen die je hebt (niet gemonteerd) op tafel; die van
## het gekozen tabblad vooraan, plus nieuwe uit de winkel in een doosje.
func _fill_bench() -> void:
	var loose: Array = []
	for id: String in GameState.owned:
		var p := PartsCatalog.get_part(id)
		if p != null and GameState.build_ids.get(p.slot, "") != id:
			loose.append(id)
	var shop: Array = []
	if _tab in DronePart.SLOTS:
		for p in PartsCatalog.for_slot(_tab):
			if not GameState.owns(p.id) and p.tier <= GameState.unlocked_tier and shop.size() < 3:
				shop.append(p.id)
	var focus := "paint" if _tab == "style" else (_tab if _tab != "all" else "")
	showroom.bench.set_parts(loose, focus, shop)


func _fill_stats(build: DroneBuild) -> void:
	for c in _stats_box.get_children():
		c.queue_free()
	var frame := build.part("frame")
	_stats_box.add_child(UI.label(frame.display_name if frame != null else "no frame", 20))
	if frame != null and frame.description != "":
		var d := UI.label(frame.description, 14, UI.DIM)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_stats_box.add_child(d)
	var err := build.validate()
	if err != "":
		var el := UI.label("⚠ " + err, 16, UI.BAD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_stats_box.add_child(el)
		return
	var grams := build.mass_kg() * 1000.0
	var twr := build.twr()
	var ft := build.est_flight_time_s()
	var agility := build.angular_response()
	var top := sqrt(build.max_thrust_n() / maxf(build.drag(), 0.0001)) * 3.6
	var crash := build.crash_speed() * 3.6
	_stats_box.add_child(UI.stat_bar("Weight", "%.0f g" % grams, 1.0 - log(grams / 15.0) / log(60.0), UI.BLUE))
	_stats_box.add_child(UI.stat_bar("Thrust / weight", "%.1f : 1" % twr, twr / 14.0, UI.ACCENT))
	_stats_box.add_child(UI.stat_bar("Top speed", "±%.0f km/h" % top, top / 180.0, Color("ff4d6d")))
	_stats_box.add_child(UI.stat_bar("Agility", "%.0f" % agility, (agility - 20.0) / 50.0, UI.YELLOW))
	_stats_box.add_child(UI.stat_bar("Flight time", "%d:%02d" % [int(ft / 60.0), int(ft) % 60], ft / 360.0, UI.GOOD))
	_stats_box.add_child(UI.stat_bar("Crash resistance", "%.0f km/h" % crash, crash / 50.0, Color("c25bff")))
	_stats_box.add_child(UI.label("Camera %d° FOV · %d° tilt" % [int(build.camera_fov()), int(round(GameState.camera_angle_for(build)))], 14, UI.DIM))


func _fill_list(build: DroneBuild) -> void:
	_scroll_pos = _scroll.scroll_vertical
	for c in _list.get_children():
		c.queue_free()
	_rects.clear()
	var want: Array[String] = []

	_list.add_child(UI.neon_label("YOUR BUILD" if _tab == "all" else "YOUR " + TAB_LABELS[_tab], 26, UI.BLUE))
	for slot in DronePart.SLOTS:
		if _tab != "all" and slot != _tab:
			continue
		_list.add_child(UI.label(DronePart.SLOT_LABELS[slot].to_upper(), 14, UI.DIM))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_list.add_child(flow)
		var current: String = GameState.build_ids.get(slot, "")
		for p in PartsCatalog.for_slot(slot):
			if not GameState.owns(p.id):
				continue
			flow.add_child(_owned_card(p, p.id == current, build))
			want.append(p.id)

	_list.add_child(MainMenu._spacer(8))
	_list.add_child(UI.neon_label("SHOP", 26, UI.YELLOW))
	var parts: Array = PartsCatalog.all().values()
	parts.sort_custom(func(a: DronePart, b: DronePart) -> bool:
		if a.tier != b.tier:
			return a.tier < b.tier
		if a.slot != b.slot:
			return DronePart.SLOTS.find(a.slot) < DronePart.SLOTS.find(b.slot)
		return a.price < b.price)
	var last_tier := 0
	for p: DronePart in parts:
		if GameState.owns(p.id) or (_tab != "all" and p.slot != _tab):
			continue
		if p.tier != last_tier:
			last_tier = p.tier
			var locked := p.tier > GameState.unlocked_tier
			_list.add_child(UI.label("TIER %d · %s%s" % [p.tier, LevelDefs.TIER_NAMES.get(p.tier, ""),
				"  🔒" if locked else ""], 18, UI.DIM if locked else UI.ACCENT))
		_list.add_child(_shop_card(p))
		want.append(p.id)

	thumbs.request(want)
	_restore_scroll.call_deferred()


## STYLE-tabblad: lak voor frame, props en motoren, LED-kleur en camerahoek.
func _fill_style(build: DroneBuild) -> void:
	_scroll_pos = _scroll.scroll_vertical
	for c in _list.get_children():
		c.queue_free()
	_rects.clear()
	_list.add_child(UI.neon_label("STYLE", 26, UI.BLUE))
	var note := UI.label("Paint and LEDs are free and only change the look: in the garage, the menus and on your drone in flight.", 13, UI.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(note)
	for g: Array in PAINT_GROUPS:
		var key: String = g[0]
		_list.add_child(MainMenu._spacer(4))
		var cur: String = GameState.livery.get(key, "")
		var name := "Stock"
		for sw: Array in SWATCHES:
			if sw[1] == cur:
				name = sw[0]
		var head := UI.hbox(8)
		head.add_child(UI.label(g[1], 14, UI.DIM))
		head.add_child(UI.label(name, 14, UI.TEXT))
		_list.add_child(head)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 5)
		flow.add_theme_constant_override("v_separation", 5)
		_list.add_child(flow)
		for sw: Array in SWATCHES:
			flow.add_child(_swatch(key, sw[0], sw[1], sw[1] == cur))

	# Camerahoek (uptilt): zelfde instelling als in Settings en tijdens het vliegen.
	_list.add_child(MainMenu._spacer(8))
	var auto := GameState.camera_angle < GameState.CAMERA_ANGLE_MIN
	var ang := int(round(GameState.camera_angle_for(build))) if build.part("camera") != null else 0
	var ch := UI.hbox(8)
	ch.add_child(UI.label("CAMERA UPTILT", 14, UI.DIM))
	ch.add_child(UI.label("%d°%s" % [ang, "  (camera default)" if auto else ""], 14, UI.TEXT))
	_list.add_child(ch)
	var row := UI.hbox(6)
	for step in [-10, -5, 5, 10]:
		var b := UI.button("%+d°" % step, _tilt.bind(step), 16)
		b.custom_minimum_size = Vector2(70, 38)
		row.add_child(b)
	var ab := UI.button("AUTO", _tilt_auto, 16)
	ab.custom_minimum_size = Vector2(90, 38)
	ab.disabled = auto
	row.add_child(ab)
	_list.add_child(row)
	var tn := UI.label("More uptilt = you look higher, for flying fast. Same setting as in flight (+/- or PgUp/PgDn).", 13, UI.DIM)
	tn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(tn)
	_restore_scroll.call_deferred()


func _swatch(key: String, name: String, html: String, selected: bool) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(32, 34) if html != "" else Vector2(62, 34)
	b.tooltip_text = name
	var col: Color = Color.from_string(html, Color(0.1, 0.1, 0.12)) if html != "" else Color(0.1, 0.1, 0.12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_border_width_all(3 if selected else 2)
	sb.border_color = UI.ACCENT if selected else Color(0.2, 0.22, 0.3)
	if selected:
		sb.shadow_color = Color(UI.ACCENT, 0.4)
		sb.shadow_size = 6
	var hv := sb.duplicate() as StyleBoxFlat
	hv.border_color = Color.WHITE if not selected else UI.ACCENT
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	if html == "":
		b.text = "STOCK"
		b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(func() -> void:
		GameState.set_livery(key, html)
		_refresh.call_deferred())
	return b


func _tilt(step: int) -> void:
	var build := GameState.current_build()
	if build.part("camera") == null:
		return
	var cur := int(round(GameState.camera_angle_for(build)))
	GameState.camera_angle = clampi(cur + step, GameState.CAMERA_ANGLE_MIN, GameState.CAMERA_ANGLE_MAX)
	GameState.save_game()
	_refresh.call_deferred()


func _tilt_auto() -> void:
	GameState.camera_angle = GameState.CAMERA_ANGLE_AUTO
	GameState.save_game()
	_refresh.call_deferred()


func _restore_scroll() -> void:
	_scroll.scroll_vertical = _scroll_pos


## Klein kaartje met plaatje van een onderdeel dat je hebt. Klik = monteren.
func _owned_card(p: DronePart, equipped: bool, build: DroneBuild) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(122, 128)
	b.tooltip_text = "%s\n%s" % [p.display_name, p.stat_line()]
	var sb := (UI.theme().get_stylebox("normal", "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
	if equipped:
		sb.border_color = UI.ACCENT
		sb.bg_color = Color(0.2, 0.09, 0.04)
		sb.shadow_color = Color(UI.ACCENT, 0.35)
		sb.shadow_size = 6
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
	b.pressed.connect(_equip.bind(p.id))
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 4
	vb.offset_left = 4
	vb.offset_right = -4
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var tr := _thumb_rect(p.id, 84)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(tr)
	var n := UI.label(p.display_name, 12, UI.TEXT if equipped else UI.DIM)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size.x = 112
	n.max_lines_visible = 2
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(n)
	if equipped:
		var tag := UI.label("MOUNTED", 10, UI.ACCENT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(tag)
	return b


## Brede kaart in de shop: plaatje, naam, stats, koopknop.
func _shop_card(p: DronePart) -> Control:
	var locked := p.tier > GameState.unlocked_tier
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.075, 0.1, 0.9)
	sb.border_color = Color(0.2, 0.22, 0.3) if not locked else Color(0.12, 0.12, 0.15)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	var row := UI.hbox(10)
	pc.add_child(row)
	var tr := _thumb_rect(p.id, CARD_THUMB)
	if locked:
		tr.modulate = Color(0.35, 0.35, 0.4)
	row.add_child(tr)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	var head := UI.hbox(6)
	head.add_child(UI.label(p.display_name, 17, UI.TEXT if not locked else UI.DIM))
	head.add_child(UI.label(p.slot_label().to_upper(), 11, UI.ACCENT if not locked else UI.DIM))
	info.add_child(head)
	var detail := p.stat_line()
	if p.description != "":
		detail += "  –  " + p.description
	var dl := UI.label(detail, 13, UI.DIM)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(dl)
	row.add_child(info)
	var buy := UI.button("◆ %d" % p.price, _buy.bind(p.id), 16)
	buy.custom_minimum_size = Vector2(104, 40)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = not GameState.can_buy(p.id)
	if locked:
		buy.text = "🔒"
	row.add_child(buy)
	return pc


func _thumb_rect(id: String, s: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(s, s)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if PartThumbs.cache.has(id):
		tr.texture = PartThumbs.cache[id]
	if not _rects.has(id):
		_rects[id] = []
	_rects[id].append(tr)
	return tr


func _on_thumb(id: String, tex: Texture2D) -> void:
	for tr in _rects.get(id, []):
		if is_instance_valid(tr):
			(tr as TextureRect).texture = tex


func _equip(id: String) -> void:
	GameState.equip(id)
	_refresh.call_deferred()


func _buy(id: String) -> void:
	if GameState.buy(id):
		_refresh.call_deferred()


func _vignette() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.28, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.7), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.8)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
