class_name HUD
extends CanvasLayer
## In-flight HUD: score, combo, tijd, OSD (throttle, snelheid, batterij).

var score_label: Label
var time_label: Label
var combo_entries: Label
var combo_value: Label
var combo_bar: ProgressBar
var feed: VBoxContainer
var message: Label
var osd_left: Label
var osd_right: Label
var throttle_bar: ProgressBar
var progress_bar: ProgressBar
var _message_time: float = 0.0
## Insect survival: combat feedback is visual; essential arming/error/end prompts stay.
var minimal_combat_text := false
var link_quality: float = 1.0
var link_mode: int = 2
var osd_preset: String = "betaflight"
## Alleen voor de "space"-OSD: hoogte boven de romp en schild (0..1), gezet door de sessie.
var _space_alt := -1.0
var _space_shield := 1.0
var _fly_time: float = 0.0
var _blink: float = 0.0
var osd_warn: Label
## Race-batterij: -1 = niet actief (oude waarschuwing), 0 = goed, 1 = LOW BATTERY, 2 = LAND NOW
var batt_alert := -1
var batt_land_t := 0.0
var _batt_label: Label
var osd_top: Label
var _overlay: OsdOverlay
var _cross: Label
var _root: Control
var _lesson_panel: PanelContainer
var _lesson_count: Label
var _lesson_dots: HBoxContainer


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	score_label = UI.label("0", 40, UI.TEXT, 8)
	score_label.position = Vector2(30, 20)
	root.add_child(score_label)

	time_label = UI.label("0:00.00", 32, UI.TEXT, 8)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(time_label, Control.PRESET_TOP_RIGHT, Vector2(-230, 22), Vector2(200, 40))
	root.add_child(time_label)

	progress_bar = _bar(Color(1, 1, 1, 0.8))
	_place(progress_bar, Control.PRESET_CENTER_TOP, Vector2(-200, 16), Vector2(400, 6))
	root.add_child(progress_bar)

	# Combo (onder in beeld, zoals Tony Hawk)
	var combo_box := VBoxContainer.new()
	_place(combo_box, Control.PRESET_CENTER_BOTTOM, Vector2(-500, -190), Vector2(1000, 120))
	combo_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(combo_box)
	combo_entries = UI.label("", 24, Color("ffe066"), 6)
	combo_entries.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_entries.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	combo_box.add_child(combo_entries)
	combo_value = UI.label("", 34, UI.TEXT, 8)
	combo_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_box.add_child(combo_value)
	combo_bar = _bar(Color("ffe066"))
	combo_bar.custom_minimum_size = Vector2(300, 5)
	combo_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	combo_box.add_child(combo_bar)

	feed = VBoxContainer.new()
	feed.position = Vector2(30, 80)
	root.add_child(feed)

	message = UI.label("", 56, UI.TEXT, 10)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(message, Control.PRESET_CENTER, Vector2(-600, -140), Vector2(1200, 80))
	root.add_child(message)

	# OSD onderin
	osd_left = UI.label("", 22, UI.TEXT, 6)
	_place(osd_left, Control.PRESET_BOTTOM_LEFT, Vector2(30, -110), Vector2(0, 0))
	root.add_child(osd_left)
	throttle_bar = _bar(UI.ACCENT)
	_place(throttle_bar, Control.PRESET_BOTTOM_LEFT, Vector2(30, -40), Vector2(220, 10))
	root.add_child(throttle_bar)
	osd_right = UI.label("", 22, UI.TEXT, 6)
	osd_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(osd_right, Control.PRESET_BOTTOM_RIGHT, Vector2(-430, -110), Vector2(400, 90))
	root.add_child(osd_right)

	# Klein kruisje in het midden
	_cross = UI.label("+", 26, Color(1, 1, 1, 0.5))
	_place(_cross, Control.PRESET_CENTER, Vector2(-8, -18), Vector2(0, 0))
	root.add_child(_cross)

	# OSD-stijl (Betaflight / minimal / DJI / race), zie set_osd.
	osd_preset = GameState.osd_preset
	_overlay = OsdOverlay.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.preset = osd_preset
	root.add_child(_overlay)
	_cross.visible = osd_preset in ["minimal", "race"]
	osd_warn = UI.label("", 26, UI.BAD, 6)
	osd_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(osd_warn, Control.PRESET_CENTER, Vector2(-300, 60), Vector2(600, 40))
	root.add_child(osd_warn)
	# Batterij-waarschuwing in races: wat lager in beeld (wit), LAND NOW gloeit rood
	_batt_label = UI.label("", 26, Color.WHITE, 6)
	_batt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_batt_label, Control.PRESET_CENTER, Vector2(-300, 150), Vector2(600, 60))
	root.add_child(_batt_label)
	osd_top = UI.label("", 18, UI.TEXT, 6)
	osd_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(osd_top, Control.PRESET_CENTER_TOP, Vector2(-400, 34), Vector2(800, 30))
	root.add_child(osd_top)


## OSD-stijl wisselen (bv. "space" voor het Sterrenfort: amber doelcomputer).
func set_preset(p: String) -> void:
	osd_preset = p
	_overlay.preset = p
	_cross.visible = p in ["minimal", "race"]
	if p == "space":
		var amber := Color(1.0, 0.7, 0.25)
		for l: Label in [osd_left, osd_right, osd_top]:
			l.add_theme_color_override("font_color", amber)


func set_progress_visible(v: bool) -> void:
	progress_bar.visible = v


func set_time_visible(v: bool) -> void:
	time_label.visible = v


## Lespaneel rechtsboven (Trick School).
func show_lesson(title: String, steps: Array, reps: int) -> void:
	_lesson_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.06, 0.72)
	sb.border_color = Color(UI.ACCENT, 0.7)
	sb.border_width_left = 4
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(14)
	_lesson_panel.add_theme_stylebox_override("panel", sb)
	_place(_lesson_panel, Control.PRESET_TOP_RIGHT, Vector2(-430, 24), Vector2(400, 0))
	_lesson_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lesson_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_lesson_panel.add_child(vb)
	vb.add_child(UI.label("TRICK SCHOOL", 13, UI.ACCENT))
	vb.add_child(UI.label(title, 28, UI.YELLOW, 4))
	var i := 1
	for st: String in steps:
		var l := UI.label("%d. %s" % [i, st], 14, UI.TEXT, 3)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 370
		vb.add_child(l)
		i += 1
	_lesson_dots = UI.hbox(6)
	for k in reps:
		_lesson_dots.add_child(UI.label("○", 26, UI.DIM, 3))
	vb.add_child(_lesson_dots)
	_lesson_count = UI.label("0 / %d" % reps, 16, UI.DIM, 3)
	vb.add_child(_lesson_count)
	vb.add_child(UI.label("Esc = back to school · R = reset", 12, UI.DIM, 3))


func set_lesson_progress(n: int, total: int) -> void:
	if _lesson_count == null:
		return
	_lesson_count.text = "%d / %d" % [n, total]
	for k in _lesson_dots.get_child_count():
		var l := _lesson_dots.get_child(k) as Label
		l.text = "●" if k < n else "○"
		l.add_theme_color_override("font_color", UI.YELLOW if k < n else UI.DIM)


func lesson_complete() -> void:
	if _lesson_count != null:
		_lesson_count.text = "✔ LEARNED — keep practising if you like"
		_lesson_count.add_theme_color_override("font_color", UI.GOOD)


## Zet een control vast aan een hoek/rand met offset en grootte.
func _place(c: Control, preset: Control.LayoutPreset, pos: Vector2, size: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + size.x
	c.offset_bottom = pos.y + size.y


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.min_value = 0.0
	b.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			message.text = ""
	for c in feed.get_children():
		var l := c as Label
		l.modulate.a -= delta * 0.5
		if l.modulate.a <= 0.0:
			l.queue_free()


func show_message(text: String, color: Color = UI.TEXT, duration: float = 1.5) -> void:
	if minimal_combat_text and duration > 0.0 and text != "Throttle down to arm":
		if _message_time != INF or message.text == "Throttle down to arm":
			message.text = ""
			_message_time = 0.0
		return
	message.text = text
	message.add_theme_color_override("font_color", color)
	_message_time = duration if duration > 0.0 else INF


func add_feed(text: String) -> void:
	if minimal_combat_text:
		return
	var l := UI.label(text, 22, UI.TEXT, 6)
	feed.add_child(l)
	if feed.get_child_count() > 6:
		feed.get_child(0).queue_free()


func set_score(score: int) -> void:
	score_label.text = _fmt(score)


func set_time(t: float) -> void:
	time_label.text = UI.format_time(t)


func set_progress(p: float) -> void:
	progress_bar.value = p


## Uit in Survival en Starbreaker: daar tellen trickpunten niet (geen score, geen combo-tekst).
var trick_score := true:
	set(v):
		trick_score = v
		if score_label != null:
			score_label.visible = v
		if not v and combo_entries != null:
			set_combo(PackedStringArray(), 0, 0, 0.0)


func set_combo(entries: PackedStringArray, base: int, multiplier: int, time_left: float) -> void:
	if entries.is_empty() or not trick_score:
		combo_entries.text = ""
		combo_value.text = ""
		combo_bar.visible = false
		return
	var shown := entries
	if entries.size() > 7:
		shown = entries.slice(entries.size() - 7)
		shown.insert(0, "…")
	combo_entries.text = " + ".join(shown)
	combo_value.text = "%s  ×  %d" % [_fmt(base), multiplier]
	combo_bar.visible = true
	combo_bar.value = time_left / ComboSystem.COMBO_WINDOW


func set_osd(drone: Drone) -> void:
	var dt := get_process_delta_time()
	_blink += dt
	if drone.armed:
		_fly_time += dt
	var kmh := drone.speed() * 3.6
	var thr: float = drone.sticks["throttle"]
	throttle_bar.value = thr
	var charge := drone.battery_charge()
	var cells: int = drone.build.part("battery").cells
	# Spanning zakt onder belasting (sag), net als echt
	var volt := cells * (lerpf(3.3, 4.2, charge) - thr * 0.25)
	var amps := thr * drone.build.max_amps() * 0.8 + 0.4
	if drone.realistic_physics and drone.assist == "":
		volt = drone.simulated_voltage()
		amps = drone.simulated_current()
	var low := charge < 0.2 or volt / cells < 3.4
	if batt_alert >= 0:
		low = batt_alert >= 1
	var tm := "%d:%02d" % [int(_fly_time) / 60, int(_fly_time) % 60]
	var lq := int(round(link_quality * 100.0))
	var state := "ACRO" if drone.armed else "DISARMED"
	var link_txt := ""
	if link_mode == 1:
		link_txt = "RSSI %d" % int(lerpf(20, 99, link_quality))
	else:
		link_txt = "LQ 2:%d" % lq
	_overlay.drone = drone
	_overlay.queue_redraw()
	throttle_bar.visible = osd_preset != "minimal"
	match osd_preset:
		"minimal":
			osd_left.text = "%s" % tm
			osd_right.text = "%.1fV" % volt
			osd_top.text = ""
		"dji":
			var bars := "▮▮▮▮▮".substr(0, clampi(int(ceil(link_quality * 5.0)), 0, 5)) + "▯▯▯▯▯".substr(0, 5 - clampi(int(ceil(link_quality * 5.0)), 0, 5))
			var mbps := int(lerpf(4, 50, link_quality * link_quality))
			var ms := int(lerpf(60, 22, link_quality))
			osd_top.text = "%s  %d Mbps  %d ms     ⏱ %s     %.1fV" % [bars, mbps, ms, tm, volt]
			osd_left.text = "%s\n%3d km/h" % [state, int(kmh)]
			osd_right.text = "%d mAh\n%s" % [int(drone.used_mah), Calibration.source_label()]
		"space":
			var alt_m := maxf(_space_alt, 0.0)
			_overlay.alt = alt_m
			osd_top.text = ""
			osd_left.text = "◢ TARGETING COMPUTER  %s\nSPD %3d   ALT %3d" % [tm, int(kmh), int(alt_m)]
			osd_right.text = "SHIELD %d%%   %s\nENERGY %d%%   %.1fV" % [int(round(_space_shield * 100.0)), link_txt, int(round(charge * 100.0)), volt]
		"race":
			osd_top.text = ""
			osd_left.text = "⏱ %s\n%3d km/h" % [tm, int(kmh)]
			osd_right.text = "%.1fV  %s\n%s" % [volt, link_txt, Calibration.source_label()]
		_:
			osd_top.text = ""
			osd_left.text = "%s   ⏱ %s\n%3d km/h   THR %3d%%" % [state, tm, int(kmh), int(thr * 100.0)]
			osd_right.text = "%.1fV  %.1fA  %d mAh\n%s   %s" % [volt, amps, int(drone.used_mah), link_txt, Calibration.source_label()]
	if not drone.armed and _fly_time == 0.0:
		osd_left.text = "DISARMED – throttle down\n" + osd_left.text.get_slice("\n", 1)
	osd_right.add_theme_color_override("font_color", UI.BAD if low else UI.TEXT)
	# Waarschuwingen in het midden (knipperen), zoals de Betaflight-warnings
	var warn := ""
	if low and batt_alert < 0:
		warn = "LOW BATTERY"
	_update_batt_label()
	if link_quality < 0.35:
		warn = ("RSSI LOW" if link_mode == 1 else "LINK LOW") if warn == "" else warn + "   " + ("RSSI LOW" if link_mode == 1 else "LINK LOW")
	osd_warn.text = warn if fmod(_blink, 0.8) < 0.5 else ""


func _update_batt_label() -> void:
	if batt_alert <= 0:
		_batt_label.text = ""
		return
	if batt_alert == 1:
		_batt_label.text = "LOW BATTERY" if fmod(_blink, 1.2) < 0.85 else ""
		_batt_label.add_theme_color_override("font_color", Color.WHITE)
		_batt_label.add_theme_font_size_override("font_size", 30)
		_batt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	else:
		var glow := 0.5 + 0.5 * sin(_blink * 9.0)
		_batt_label.text = "LAND NOW!  %d" % int(ceil(maxf(batt_land_t, 0.0)))
		_batt_label.add_theme_color_override("font_color", Color(1.0, 0.2 + 0.25 * glow, 0.15))
		_batt_label.add_theme_font_size_override("font_size", 46)
		_batt_label.add_theme_color_override("font_outline_color", Color(1.0, 0.1, 0.05, 0.5 + 0.45 * glow))
		_batt_label.add_theme_constant_override("outline_size", 14)


## Tekent de OSD-onderdelen die geen tekst zijn: crosshair en kunstmatige horizon.
class OsdOverlay extends Control:
	var drone: Drone
	var preset: String = "betaflight"
	var alt := 0.0

	func _draw() -> void:
		if drone == null or preset in ["minimal", "race"]:
			return
		if preset == "space":
			_draw_space()
			return
		var c := size * 0.5
		var col := Color(1, 1, 1, 0.85)
		# Crosshair: Betaflight-stijl  -+-
		draw_line(c + Vector2(-22, 0), c + Vector2(-8, 0), col, 2.0)
		draw_line(c + Vector2(8, 0), c + Vector2(22, 0), col, 2.0)
		draw_line(c + Vector2(0, -8), c + Vector2(0, -2), col, 2.0)
		if preset != "betaflight":
			return
		# Kunstmatige horizon: lijn die met roll draait en met pitch op en neer gaat
		var b := drone.global_basis
		var fwd := -b.z
		var pitch := asin(clampf(fwd.y, -1.0, 1.0))
		var roll := atan2(b.x.y, b.y.y)
		if b.y.y < 0.0:
			return  # ondersteboven: Betaflight laat de AHI dan ook vreemd zien; verbergen
		var off := Vector2(0, clampf(pitch * 260.0, -200.0, 200.0))
		var dir := Vector2(cos(roll), sin(roll))
		var hc := c + off.rotated(roll)
		for k in range(-4, 5):
			if k == 0:
				continue
			var a := hc + dir * (k * 28.0 - 10.0)
			draw_line(a, a + dir * 18.0, Color(1, 1, 1, 0.6), 2.0)
		# Zijbalken (snelheid / hoogte "ladders")
		for side: float in [-1.0, 1.0]:
			var x := c.x + side * 240.0
			draw_line(Vector2(x, c.y - 70), Vector2(x, c.y + 70), Color(1, 1, 1, 0.35), 1.5)
			draw_line(Vector2(x - side * 10, c.y), Vector2(x, c.y), col, 2.0)


	## Doelcomputer-stijl: amber hoekframes, een horizon t.o.v. de romp onder je en tik-ladders.
	func _draw_space() -> void:
		var c := size * 0.5
		var am := Color(1.0, 0.68, 0.22, 0.8)
		var dim := Color(1.0, 0.68, 0.22, 0.35)
		# Hoekframes van het beeld
		var m := Vector2(46, 46)
		var L := 70.0
		for sx: float in [0.0, 1.0]:
			for sy: float in [0.0, 1.0]:
				var p := Vector2(lerpf(m.x, size.x - m.x, sx), lerpf(m.y + 60.0, size.y - m.y - 110.0, sy))
				var dx := 1.0 if sx == 0.0 else -1.0
				var dy := 1.0 if sy == 0.0 else -1.0
				draw_line(p, p + Vector2(dx * L, 0), am, 2.0)
				draw_line(p, p + Vector2(0, dy * L * 0.6), am, 2.0)
				draw_line(p + Vector2(dx * 6, dy * 6), p + Vector2(dx * 18, dy * 6), dim, 1.5)
		# Horizon t.o.v. "omhoog" op deze plek van de bol
		var b := drone.global_basis
		var up := drone.ref_up
		var fwd := -b.z
		var pitch := asin(clampf(fwd.dot(up), -1.0, 1.0))
		var roll := atan2(b.x.dot(up), b.y.dot(up))
		if b.y.dot(up) > -0.2:
			var dir := Vector2(cos(roll), sin(roll))
			var nrm := Vector2(-dir.y, dir.x)
			var hc := c + nrm * clampf(pitch * 260.0, -220.0, 220.0)
			draw_line(hc - dir * 260.0, hc - dir * 120.0, dim, 2.0)
			draw_line(hc + dir * 120.0, hc + dir * 260.0, dim, 2.0)
			draw_line(hc - dir * 120.0, hc - dir * 120.0 + nrm * 10.0, dim, 2.0)
			draw_line(hc + dir * 120.0, hc + dir * 120.0 + nrm * 10.0, dim, 2.0)
			# Pitch-ladder: streepjes per 20 graden
			for k in [-2, -1, 1, 2]:
				var pc := c + nrm * clampf((pitch - k * deg_to_rad(20.0)) * 260.0, -400.0, 400.0)
				if absf(pc.y - c.y) < 230.0:
					draw_line(pc - dir * 60.0, pc - dir * 30.0, Color(am, 0.25), 1.5)
					draw_line(pc + dir * 30.0, pc + dir * 60.0, Color(am, 0.25), 1.5)
		# Zij-ladders die meeschuiven met snelheid (links) en hoogte (rechts)
		var spd := drone.speed()
		for side: float in [-1.0, 1.0]:
			var x := c.x + side * 300.0
			var v := spd if side < 0.0 else alt
			var off := fmod(v * 6.0, 24.0)
			for k in range(-6, 7):
				var y := c.y + k * 24.0 + off
				if absf(y - c.y) > 140.0:
					continue
				var w := 12.0 if (k % 2 == 0) else 7.0
				draw_line(Vector2(x, y), Vector2(x + side * w, y), Color(am, 0.45 * (1.0 - absf(y - c.y) / 150.0)), 1.5)
			draw_line(Vector2(x - side * 14, c.y), Vector2(x + side * 2, c.y), am, 2.5)
		# Klein midden-teken
		draw_line(c + Vector2(-26, 0), c + Vector2(-10, 0), am, 2.0)
		draw_line(c + Vector2(10, 0), c + Vector2(26, 0), am, 2.0)
		draw_line(c + Vector2(-10, 0), c + Vector2(0, 8), am, 2.0)
		draw_line(c + Vector2(10, 0), c + Vector2(0, 8), am, 2.0)


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
