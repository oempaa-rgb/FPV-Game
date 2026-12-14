class_name MainMenu
extends Control
## Hoofdmenu: je drone draait op een neon-platform, links titel en knoppen,
## rechts de levelkaarten per tier.

signal level_selected(level_id: String)
signal open_garage
signal open_calibration
signal open_school
signal open_settings
signal open_bando

var showroom: DroneShowroom


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var build := GameState.current_build()

	showroom = DroneShowroom.new()
	showroom.view_offset = 0.05
	add_child(showroom)
	showroom.set_build(build)
	_vignette()

	# ---------- Links: titel + knoppen ----------
	var left := UI.side_panel(self, true, 430.0)
	left.add_theme_constant_override("separation", 12)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", -18)
	title.add_child(UI.neon_label("FPV", 92, UI.ACCENT))
	title.add_child(UI.neon_label("TRICK RUN", 46, UI.BLUE))
	left.add_child(title)
	left.add_child(UI.label("door de nacht · flips · combo's", 16, UI.DIM))
	left.add_child(_spacer(6))

	var card := _info_card(build)
	left.add_child(card)

	var err := build.validate()
	if err != "":
		var el := UI.label("⚠ " + err + " Ga naar de garage.", 16, UI.BAD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(el)

	left.add_child(_spacer(6))
	var next := _next_level()
	var fly := UI.button("▶  VLIEGEN", func() -> void: level_selected.emit(next), 30)
	fly.disabled = next == "" or err != ""
	_accent_button(fly, UI.ACCENT)
	if next != "":
		fly.tooltip_text = LevelDefs.get_level(next).name
	left.add_child(fly)
	if next != "":
		left.add_child(UI.label("volgende: " + LevelDefs.get_level(next).name, 14, UI.DIM))
	var school := UI.button("🎓  TRICK SCHOOL", func() -> void: open_school.emit(), 22)
	_accent_button(school, UI.BLUE, false)
	school.disabled = err != ""
	left.add_child(school)
	var bbest: int = GameState.best_scores.get("bando", 0)
	var bando := UI.button("🏭  BANDO  ·  vrij vliegen" + ("   (best %d)" % bbest if bbest > 0 else ""),
		func() -> void: open_bando.emit(), 20)
	_accent_button(bando, Color("c25bff"), false)
	bando.disabled = err != ""
	bando.tooltip_text = "Verlaten fabrieksterrein: 3 minuten vrij vliegen, vogels, gaten en tricks"
	left.add_child(bando)
	left.add_child(UI.button("GARAGE  ·  drone bouwen", func() -> void: open_garage.emit(), 22))
	var row := UI.hbox(8)
	var cal := UI.button("ZENDER", func() -> void: open_calibration.emit(), 18)
	cal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal.tooltip_text = "Zender kalibreren"
	row.add_child(cal)
	var st := UI.button("INSTELLINGEN", func() -> void: open_settings.emit(), 18)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(st)
	left.add_child(row)
	left.add_child(UI.button("AFSLUITEN", func() -> void: get_tree().quit(), 16))

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	var src := UI.label("🎮 " + Calibration.source_label(), 15, UI.DIM)
	src.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(src)

	# ---------- Rechts: levels ----------
	var right := UI.side_panel(self, false, 470.0)
	right.add_child(UI.neon_label("LEVELS", 30, UI.YELLOW))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for tier in range(1, LevelDefs.max_tier() + 1):
		var unlocked := tier <= GameState.unlocked_tier
		var head := UI.hbox(8)
		head.add_child(UI.label("TIER %d" % tier, 20, UI.ACCENT if unlocked else UI.DIM))
		head.add_child(UI.label(LevelDefs.TIER_NAMES.get(tier, ""), 18, UI.TEXT if unlocked else UI.DIM))
		if not unlocked:
			head.add_child(UI.label("🔒", 18, UI.DIM))
		list.add_child(head)
		for l in LevelDefs.for_tier(tier):
			list.add_child(_level_card(l, unlocked))
		list.add_child(_spacer(4))

	# ---------- Onder: besturing ----------
	var hint := UI.label("Toetsenbord: W/S gas · A/D yaw · pijlen pitch/roll · R reset · Backspace herstart · F2 pixels · [ ] camerahoek · Esc menu", 14, UI.DIM, 4)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -30
	hint.offset_bottom = -8
	add_child(hint)


## Eerste open level waarvan het doel nog niet gehaald is (anders het eerste level).
func _next_level() -> String:
	var first := ""
	for tier in range(1, GameState.unlocked_tier + 1):
		for l in LevelDefs.for_tier(tier):
			if l.get("bonus", false):
				continue
			if first == "":
				first = l.id
			if not GameState.goals_reached.has(l.id):
				return l.id
	return first


func _info_card(build: DroneBuild) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.05, 0.7)
	sb.border_color = Color(UI.ACCENT, 0.6)
	sb.border_width_left = 4
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	var frame := build.part("frame")
	vb.add_child(UI.label("JOUW DRONE", 13, UI.DIM))
	vb.add_child(UI.label(frame.display_name if frame != null else "geen frame", 20))
	if build.is_valid():
		vb.add_child(UI.label("%.0f g  ·  TWR %.1f : 1  ·  %d:%02d vliegtijd" % [
			build.mass_kg() * 1000.0, build.twr(),
			int(build.est_flight_time_s() / 60.0), int(build.est_flight_time_s()) % 60], 15, UI.DIM))
	var cr := UI.hbox(6)
	cr.add_child(UI.label("◆", 18, UI.YELLOW))
	cr.add_child(UI.label("%d credits" % GameState.credits, 18, UI.YELLOW))
	vb.add_child(cr)
	return pc


func _level_card(l: Dictionary, unlocked: bool) -> Control:
	var best: int = GameState.best_scores.get(l.id, 0)
	var reached: bool = GameState.goals_reached.has(l.id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 62)
	b.disabled = not unlocked
	b.pressed.connect(func() -> void: level_selected.emit(l.id))
	b.clip_text = true
	if l.get("bonus", false):
		_accent_button(b, Color("c25bff"), false)
	elif reached:
		_accent_button(b, UI.GOOD, false)
	var row := UI.hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var star := UI.label("★" if reached else ("🔒" if not unlocked else "☆"), 26,
		UI.YELLOW if reached else UI.DIM)
	star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star.size_flags_vertical = Control.SIZE_FILL
	row.add_child(star)
	var txt := VBoxContainer.new()
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 0)
	var name := UI.label(l.name, 18, UI.TEXT if unlocked else UI.DIM)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	txt.add_child(name)
	txt.add_child(UI.label("doel %d  ·  beste %d" % [l.goal, best], 14, UI.GOOD if reached else UI.DIM))
	row.add_child(txt)
	for c in row.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in txt.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _accent_button(b: Button, c: Color, strong: bool = true) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := (UI.theme().get_stylebox(state, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.border_color = c if state != "normal" or strong else Color(c, 0.55)
		if strong:
			sb.bg_color = c.darkened(0.55 if state == "normal" else 0.35)
		if state == "hover":
			sb.shadow_color = Color(c, 0.45)
			sb.shadow_size = 12
		b.add_theme_stylebox_override(state, sb)


func _vignette() -> void:
	# Donkere randen links/rechts zodat de panelen goed leesbaar zijn.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75)])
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


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c
