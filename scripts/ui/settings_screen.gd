class_name SettingsScreen
extends Control
## Instellingen: camerahoek, geluid, rates en beeld.

signal back

var _angle_slider: HSlider
var _angle_value: Label
var _auto: CheckBox
var _preview: AnglePreview
var _build: DroneBuild
var _rate_sliders: Dictionary = {}


class AnglePreview extends Control:
	## Zijaanzicht van een drone die vooruit vliegt, met de camerahoek en het beeldveld.
	var angle: float = 20.0
	var fov: float = 110.0

	func _draw() -> void:
		var c := Vector2(size.x * 0.35, size.y * 0.6)
		var tilt := deg_to_rad(angle)
		# Bij vooruit vliegen hangt de drone voorover; daarom wijst de camera dan recht vooruit.
		var body_tilt := -tilt
		draw_line(Vector2(0, size.y - 10), Vector2(size.x, size.y - 10), Color(0.3, 0.5, 1.0, 0.4), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(size.x - 170, size.y - 16), "flight direction →",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.DIM)
		var dir := Vector2(cos(body_tilt), sin(-body_tilt))
		# Beeldveld (wig)
		var cam_dir := Vector2(cos(body_tilt + tilt), -sin(body_tilt + tilt))
		var half := deg_to_rad(fov * 0.5 * 0.55)
		var pts := PackedVector2Array([c, c + cam_dir.rotated(-half) * size.x, c + cam_dir.rotated(half) * size.x])
		draw_colored_polygon(pts, Color(1.0, 0.82, 0.25, 0.08))
		draw_line(c, c + cam_dir * size.x * 0.6, UI.YELLOW, 2.0)
		# Drone (zijaanzicht)
		var a := c - dir * 60.0
		var b := c + dir * 60.0
		draw_line(a, b, Color(0.7, 0.72, 0.8), 6.0)
		var up := Vector2(dir.y, -dir.x)
		for p: Vector2 in [a, b]:
			draw_line(p + up * 6.0 - dir * 34.0, p + up * 6.0 + dir * 34.0, UI.ACCENT, 3.0)
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.3, 0.3, 0.35))
		draw_circle(c + dir * 20.0, 9.0, Color(0.15, 0.15, 0.2))
		draw_circle(c + dir * 26.0 + cam_dir * 2.0, 4.0, UI.YELLOW)
		draw_string(ThemeDB.fallback_font, Vector2(10, 22),
			"At %d° your drone tilts %d° forward when you look straight ahead" % [int(angle), int(angle)],
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 14, UI.DIM)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	_build = GameState.current_build()
	var outer := UI.screen(self, 900.0)
	outer.add_child(UI.neon_label("SETTINGS", 40, UI.ACCENT))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(900, 560)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.clip_contents = true
	outer.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	sc.add_child(vb)
	# Na het opbouwen: lange teksten laten afbreken, zodat niets rechts buiten beeld valt
	UI.fit_width.call_deferred(vb)

	# ---------- Camera ----------
	vb.add_child(UI.label("CAMERA ANGLE (uptilt)", 16, UI.BLUE))
	var row := UI.hbox(14)
	_angle_slider = HSlider.new()
	_angle_slider.min_value = GameState.CAMERA_ANGLE_MIN
	_angle_slider.max_value = GameState.CAMERA_ANGLE_MAX
	_angle_slider.step = 1
	_angle_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_angle_slider.value = GameState.camera_angle_for(_build)
	_angle_slider.value_changed.connect(_on_angle)
	row.add_child(_angle_slider)
	_angle_value = UI.label("", 22)
	_angle_value.custom_minimum_size.x = 70
	row.add_child(_angle_value)
	_auto = CheckBox.new()
	_auto.text = "Auto (%d°)" % int(_build.camera_tilt())
	_auto.button_pressed = GameState.camera_angle < GameState.CAMERA_ANGLE_MIN
	_auto.toggled.connect(_on_auto)
	row.add_child(_auto)
	vb.add_child(row)
	_preview = AnglePreview.new()
	_preview.custom_minimum_size = Vector2(0, 130)
	_preview.clip_contents = true
	_preview.fov = _build.camera_fov()
	vb.add_child(_preview)
	var hint := UI.label("Low angle (0-15°) = calm, good for whoops indoors. High angle (30-50°) = flying fast forward, for 5\" freestyle/race. While flying: [ and ] (or Page Up/Down) = ±5°.", 14, UI.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	_update_angle()

	vb.add_child(HSeparator.new())
	# ---------- Geluid ----------
	vb.add_child(UI.label("SOUND", 16, UI.BLUE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	vb.add_child(grid)
	_volume(grid, "Master", "vol_master")
	_volume(grid, "Music", "vol_music")
	_volume(grid, "Effects", "vol_sfx")
	_volume(grid, "Motors", "vol_motor")

	vb.add_child(HSeparator.new())
	# ---------- Flight model ----------
	vb.add_child(UI.label("FLIGHT PHYSICS", 16, UI.BLUE))
	var physics_grid := GridContainer.new()
	physics_grid.columns = 2
	physics_grid.add_theme_constant_override("h_separation", 20)
	vb.add_child(physics_grid)
	_option(physics_grid, "Flight model", "flight_physics", [
		["realistic", "Realistic (experimental four-motor model)"],
		["arcade", "Arcade (original flight model)"]])
	var physics_hint := UI.label("Applies to the next flight. Assisted training, space and multiplayer use the original model.", 14, UI.DIM)
	physics_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(physics_hint)
	vb.add_child(HSeparator.new())
	# ---------- Rates & beeld ----------
	vb.add_child(UI.label("RATES (Betaflight actual) & DISPLAY", 16, UI.BLUE))
	var g2 := GridContainer.new()
	g2.columns = 2
	g2.add_theme_constant_override("h_separation", 20)
	vb.add_child(g2)
	_rate(g2, "Center rate (°/s)", "center", 100, 500, 10)
	_rate(g2, "Max rate (°/s)", "max", 400, 1400, 10)
	_rate(g2, "Expo", "expo", 0.0, 0.9, 0.05)
	var px := _slider(1, 6, 1, GameState.pixel_size)
	var pxl := UI.label("Pixel size: %d" % GameState.pixel_size, 16)
	pxl.custom_minimum_size.x = 220
	px.value_changed.connect(func(v: float) -> void:
		GameState.pixel_size = int(v)
		pxl.text = "Pixel size: %d" % int(v)
		GameState.save_game())
	g2.add_child(pxl)
	g2.add_child(px)

	vb.add_child(HSeparator.new())
	# ---------- OSD, videoverbinding en licht ----------
	vb.add_child(UI.label("OSD · VIDEO LINK · LIGHTING", 16, UI.BLUE))
	var g3 := GridContainer.new()
	g3.columns = 2
	g3.add_theme_constant_override("h_separation", 20)
	g3.add_theme_constant_override("v_separation", 8)
	vb.add_child(g3)
	_option(g3, "OSD style", "osd_preset", [
		["betaflight", "Betaflight (crosshair, horizon, V/A/mAh, LQ)"],
		["dji", "DJI / digital (signal bar, Mbps, latency)"],
		["race", "Race (timer + voltage)"],
		["minimal", "Minimal (time + voltage only)"]])
	_option(g3, "Fisheye lens", "fisheye", [
		["light", "Light – wider view, edges slightly curved (like an FPV cam)"],
		["strong", "Strong – even wider, clearly bulging image"],
		["off", "Off – straight image"]])
	_option(g3, "Video link", "video_link", [
		["hd", "Digital HD – crisp, blocky/stuttering with a bad signal"],
		["analog", "Analog – noise and snow behind walls and at range"],
		["clean", "Clean – no interference"]])
	_check(g3, "Day mode", "day_mode", "Day instead of night (also in the main menu)")
	_check(g3, "Narration voice", "lore_voice", "Read radio and story lines aloud on the island and in Starbreaker (uses a Windows English voice). Turn off if the game crashes when a character starts talking.")
	_check(g3, "Ghost", "ghost_enabled", "Your best run flies along as a ghost drone")
	_check(g3, "Intro at startup", "intro_enabled", "Play the intro film when the game starts (any button skips it)")

	var bottom := UI.hbox(12)
	bottom.add_child(UI.button("◀  BACK", func() -> void: back.emit(), 22))
	bottom.add_child(UI.button("Default rates", func() -> void:
		for k in _rate_sliders:
			(_rate_sliders[k] as HSlider).value = GameState.DEFAULT_RATES[k], 16))
	outer.add_child(bottom)


func _option(grid: GridContainer, title: String, key: String, items: Array) -> void:
	var l := UI.label(title, 16)
	l.custom_minimum_size.x = 220
	grid.add_child(l)
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur: String = GameState.get(key)
	for i in items.size():
		ob.add_item(items[i][1], i)
		if items[i][0] == cur:
			ob.select(i)
	ob.item_selected.connect(func(i: int) -> void:
		GameState.set(key, items[i][0])
		GameState.save_game())
	grid.add_child(ob)


func _check(grid: GridContainer, title: String, key: String, desc: String) -> void:
	var l := UI.label(title, 16)
	l.custom_minimum_size.x = 220
	grid.add_child(l)
	var cb := CheckBox.new()
	cb.text = desc
	cb.button_pressed = GameState.get(key)
	cb.toggled.connect(func(on: bool) -> void:
		GameState.set(key, on)
		GameState.save_game())
	grid.add_child(cb)


func _slider(mn: float, mx: float, st: float, v: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = st
	s.value = v
	s.custom_minimum_size = Vector2(420, 24)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func _volume(grid: GridContainer, title: String, key: String) -> void:
	var v: float = GameState.get(key)
	var l := UI.label("%s: %d%%" % [title, int(v * 100)], 16)
	l.custom_minimum_size.x = 220
	var s := _slider(0, 1, 0.05, v)
	s.value_changed.connect(func(nv: float) -> void:
		GameState.set(key, nv)
		l.text = "%s: %d%%" % [title, int(nv * 100)]
		Sound.apply_volumes()
		GameState.save_game())
	s.drag_ended.connect(func(_c: bool) -> void: Sound.play("trick"))
	grid.add_child(l)
	grid.add_child(s)


func _rate(grid: GridContainer, title: String, key: String, mn: float, mx: float, st: float) -> void:
	var v: float = GameState.rates[key]
	var fmt := "%s: %.2f" if st < 1.0 else "%s: %d"
	var l := UI.label(fmt % [title, v if st < 1.0 else int(v)], 16)
	l.custom_minimum_size.x = 220
	var s := _slider(mn, mx, st, v)
	s.value_changed.connect(func(nv: float) -> void:
		GameState.set_all_rates(key, nv)
		l.text = fmt % [title, nv if st < 1.0 else int(nv)]
		GameState.save_game())
	grid.add_child(l)
	grid.add_child(s)
	_rate_sliders[key] = s


func _on_angle(v: float) -> void:
	if _auto.button_pressed:
		_auto.set_pressed_no_signal(false)
	GameState.camera_angle = int(v)
	GameState.save_game()
	_update_angle()


func _on_auto(on: bool) -> void:
	if on:
		GameState.camera_angle = GameState.CAMERA_ANGLE_AUTO
		_angle_slider.set_value_no_signal(_build.camera_tilt())
	else:
		GameState.camera_angle = int(_angle_slider.value)
	GameState.save_game()
	_update_angle()


func _update_angle() -> void:
	var a := GameState.camera_angle_for(_build)
	_angle_value.text = "%d°" % int(a)
	_preview.angle = a
	_preview.queue_redraw()
