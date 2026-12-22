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
signal open_free
signal open_survival
signal open_scores
signal open_starbreaker
signal open_multiplayer
signal just_fly
signal open_dojo
signal open_dojo_practice(mode: String)

var showroom: DroneShowroom


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var build := GameState.current_build()

	showroom = DroneShowroom.new()
	showroom.view_offset = 0.05
	showroom.interactive = true
	showroom.day = GameState.day_mode
	add_child(showroom)
	showroom.set_build(build)
	_vignette()

	# ---------- Links: titel + knoppen ----------
	var left := UI.side_panel(self, true, 430.0)
	left.add_theme_constant_override("separation", 12)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", -18)
	title.add_child(UI.neon_label("FREE", 80, UI.ACCENT))
	title.add_child(UI.neon_label("STYLE", 62, UI.BLUE))
	left.add_child(title)
	left.add_child(UI.label("races · flips · combos · free flight", 16, UI.DIM))
	left.add_child(_spacer(6))

	var card := _info_card(build)
	left.add_child(card)

	var err := build.validate()
	if err != "":
		var el := UI.label("⚠ " + err + " Go to the garage.", 16, UI.BAD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(el)

	left.add_child(_spacer(6))
	# Just Fly: een willekeurige vrijgespeelde map, met een drone uit je onderdelen die erbij past
	var fly := UI.button("▶  JUST FLY", func() -> void: just_fly.emit(), 26)
	_accent_button(fly, UI.ACCENT)
	fly.tooltip_text = "A random map you unlocked, with a drone from your parts that fits it"
	# Next Race: de eerstvolgende race waarvan je het doel nog niet hebt gehaald
	var next := _next_level()
	var nr := UI.button("⏭  NEXT RACE", func() -> void: level_selected.emit(next), 22)
	nr.disabled = next == "" or err != ""
	_accent_button(nr, UI.YELLOW, false)
	var row0 := UI.hbox(8)
	fly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fly.size_flags_stretch_ratio = 1.4
	nr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row0.add_child(fly)
	row0.add_child(nr)
	left.add_child(row0)
	left.add_child(UI.label("Just Fly: random unlocked map, fitting drone" + ("   ·   next: " + LevelDefs.get_level(next).name if next != "" else ""), 13, UI.DIM))
	var school := UI.button("🎓  TRICK SCHOOL", func() -> void: open_school.emit(), 22)
	_accent_button(school, UI.BLUE, false)
	school.disabled = err != ""
	left.add_child(school)
	var dojo := UI.button("🥋  DOJO  ·  100 movement levels  ·  %d / 100" % GameState.dojo_cleared, func() -> void: open_dojo.emit(), 20)
	_accent_button(dojo, Color("ff5a3d"), false)
	dojo.disabled = err != ""
	dojo.tooltip_text = "Movement training only: dodge, trick gates and laser parkour. No guns, no upgrades."
	left.add_child(dojo)
	# Dojo-oefenmodus: elk onderdeel los en eindeloos
	var prow := UI.hbox(6)
	for pm: Array in [["LASER SURVIVAL", "dodge"], ["ENDLESS GATES", "gates"], ["PARKOUR RUN", "laser"]]:
		var mode := String(pm[1])
		var pb := UI.button(String(pm[0]), func() -> void: open_dojo_practice.emit(mode), 15)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.disabled = err != ""
		var bst := float(GameState.dojo_best.get(mode, 0.0))
		pb.tooltip_text = "Dojo practice. Best: " + ("%.1f s" % bst if mode == "dodge" else "%d rounds" % int(bst))
		prow.add_child(pb)
	left.add_child(prow)
	var free := UI.button("🌍  FREE FLIGHT  ·  bando, island, school…", func() -> void: open_free.emit(), 19)
	_accent_button(free, Color("c25bff"), false)
	free.disabled = err != ""
	free.tooltip_text = "Open maps with no timer and no empty battery. Each map has a race option."
	left.add_child(free)
	left.add_child(UI.button("GARAGE  ·  build your drone", func() -> void: open_garage.emit(), 22))
	var row := UI.hbox(8)
	var cal := UI.button("RADIO", func() -> void: open_calibration.emit(), 18)
	cal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal.tooltip_text = "Calibrate radio"
	row.add_child(cal)
	var st := UI.button("SETTINGS", func() -> void: open_settings.emit(), 18)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(st)
	left.add_child(row)
	var row2 := UI.hbox(8)
	var sb := UI.button("🏆 SCOREBOARD", func() -> void: open_scores.emit(), 18)
	sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(sb)
	var dn := UI.button("☀ DAY" if GameState.day_mode else "☾ NIGHT", func() -> void: pass, 18)
	dn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dn.tooltip_text = "Choose whether you fly by day or by night"
	dn.pressed.connect(func() -> void:
		GameState.day_mode = not GameState.day_mode
		GameState.save_game()
		dn.text = "☀ DAY" if GameState.day_mode else "☾ NIGHT"
		showroom.set_day(GameState.day_mode))
	row2.add_child(dn)
	left.add_child(row2)
	left.add_child(UI.button("QUIT", func() -> void: get_tree().quit(), 16))

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	var src := UI.label("🎮 " + Calibration.source_label(), 15, UI.DIM)
	src.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(src)

	# ---------- Rechts: levels ----------
	# Tabbladen bovenin het midden: wisselen naar Starbreaker, Survival of Multiplayer
	add_child(ModeSelect.tabs(2, func(i: int) -> void:
		if i == 0:
			open_starbreaker.emit()
		elif i == 1:
			open_survival.emit()
		elif i == 3:
			open_multiplayer.emit()))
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

	# ---------- Midden onder: live sticks ----------
	var sv := LiveSticks.new()
	sv.showroom = showroom
	sv.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	sv.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sv.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sv.offset_left = -170
	sv.offset_right = 170
	sv.offset_top = -330
	sv.offset_bottom = -196
	add_child(sv)

	# ---------- Midden onder: rates per as (zoals de rates-tabel in Betaflight) ----------
	add_child(_rates_panel())

	# ---------- Onder: besturing ----------
	var hint := UI.label("Keyboard: W/S throttle · A/D yaw · arrows pitch/roll · R flip upright · R R restart · F2 pixels · [ ] camera · Esc pause", 14, UI.DIM, 4)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -30
	hint.offset_bottom = -8
	add_child(hint)


## Kleine rates-tabel: per as center, max rate en expo, met een resetknop.
func _rates_panel() -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.05, 0.82)
	sb.border_color = Color(UI.BLUE, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pc.offset_left = -158
	pc.offset_right = 158
	pc.offset_bottom = -36
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(grid)
	for t: String in ["RATES", "Center", "Max °/s", "Expo"]:
		var l := UI.label(t, 12, UI.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(l)
	var spins: Array = []
	var cols := {"roll": Color("e8475a"), "pitch": Color("5bd17a"), "yaw": Color("4a7fe0")}
	for axis: String in GameState.AXES:
		var tag := Label.new()
		tag.text = axis.capitalize()
		tag.add_theme_font_size_override("font_size", 13)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.custom_minimum_size = Vector2(58, 0)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = cols[axis]
		tsb.set_corner_radius_all(0)
		tag.add_theme_stylebox_override("normal", tsb)
		grid.add_child(tag)
		for key: String in ["center", "max", "expo"]:
			var sp := SpinBox.new()
			sp.custom_minimum_size = Vector2(74, 0)
			sp.add_theme_font_size_override("font_size", 13)
			sp.get_line_edit().add_theme_font_size_override("font_size", 13)
			if key == "expo":
				sp.min_value = 0.0
				sp.max_value = 1.0
				sp.step = 0.01
			else:
				sp.min_value = 50.0
				sp.max_value = 1800.0
				sp.step = 10.0
			sp.value = float(GameState.rate_for(axis)[key])
			sp.value_changed.connect(func(v: float) -> void:
				GameState.set_rate(axis, key, v)
				GameState.save_game())
			grid.add_child(sp)
			spins.append([sp, axis, key])
	var reset := UI.button("↺  RESET RATES", func() -> void:
		GameState.reset_rates()
		GameState.save_game()
		for e: Array in spins:
			(e[0] as SpinBox).set_value_no_signal(float(GameState.rate_for(e[1])[e[2]]))
		Sound.play("click"), 13)
	reset.tooltip_text = "Back to the default rates (center %d, max %d, expo %.2f)" % [
		int(GameState.DEFAULT_RATES.center), int(GameState.DEFAULT_RATES.max), GameState.DEFAULT_RATES.expo]
	vb.add_child(reset)
	return pc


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
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	var frame := build.part("frame")
	vb.add_child(UI.label("YOUR DRONE", 13, UI.DIM))
	vb.add_child(UI.label(frame.display_name if frame != null else "no frame", 20))
	if build.is_valid():
		vb.add_child(UI.label("%.0f g  ·  TWR %.1f : 1  ·  %d:%02d flight time" % [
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
	txt.add_child(UI.label("goal %d  ·  best %d" % [l.goal, best], 14, UI.GOOD if reached else UI.DIM))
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


## Twee sticks (Mode 2) die live meebewegen, met in woorden wat de drone nu doet.
class LiveSticks:
	extends Control

	var showroom: DroneShowroom

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if showroom == null:
			return
		var st: Dictionary = showroom.sticks
		var font := ThemeDB.fallback_font
		var w := size.x
		var g := 70.0
		var y0 := 8.0
		var pos_l := Vector2(w * 0.5 - 90.0 - g * 0.5, y0)
		var pos_r := Vector2(w * 0.5 + 90.0 - g * 0.5, y0)
		_gimbal(pos_l, g, float(st.yaw), float(st.throttle) * 2.0 - 1.0, "THROTTLE / YAW")
		_gimbal(pos_r, g, float(st.roll), float(st.pitch), "PITCH / ROLL")
		var txt := showroom.action_text()
		if txt == "":
			txt = "move your sticks: the drone shows you"
		var col := UI.ACCENT if showroom.active else UI.DIM
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
		draw_string(font, Vector2((w - tw) * 0.5, y0 + g + 40.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)

	func _gimbal(p: Vector2, g: float, x: float, y: float, title: String) -> void:
		draw_rect(Rect2(p, Vector2(g, g)), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(p, Vector2(g, g)), Color(UI.BLUE, 0.7), false, 2.0)
		draw_line(p + Vector2(g * 0.5, 4), p + Vector2(g * 0.5, g - 4), Color(1, 1, 1, 0.12))
		draw_line(p + Vector2(4, g * 0.5), p + Vector2(g - 4, g * 0.5), Color(1, 1, 1, 0.12))
		var c := p + Vector2(g * 0.5, g * 0.5) + Vector2(x, -y) * (g * 0.42)
		draw_line(p + Vector2(g * 0.5, g * 0.5), c, Color(UI.ACCENT, 0.6), 2.0)
		draw_circle(c, 6.0, UI.ACCENT)
		var font := ThemeDB.fallback_font
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_string(font, p + Vector2((g - tw) * 0.5, g + 16.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.DIM)
