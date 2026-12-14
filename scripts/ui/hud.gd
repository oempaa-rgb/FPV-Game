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
	var cross := UI.label("+", 26, Color(1, 1, 1, 0.5))
	_place(cross, Control.PRESET_CENTER, Vector2(-8, -18), Vector2(0, 0))
	root.add_child(cross)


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
	sb.set_corner_radius_all(6)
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
	vb.add_child(UI.label("Esc = terug naar de school · R = reset", 12, UI.DIM, 3))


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
		_lesson_count.text = "✔ GELEERD — oefen gerust verder"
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
	message.text = text
	message.add_theme_color_override("font_color", color)
	_message_time = duration if duration > 0.0 else INF


func add_feed(text: String) -> void:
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


func set_combo(entries: PackedStringArray, base: int, multiplier: int, time_left: float) -> void:
	if entries.is_empty():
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
	var kmh := drone.speed() * 3.6
	var thr: float = drone.sticks["throttle"]
	throttle_bar.value = thr
	var state := "ARMED" if drone.armed else "DISARMED – throttle omlaag"
	osd_left.text = "%s\n%3d km/h   THR %3d%%" % [state, int(kmh), int(thr * 100.0)]
	var charge := drone.battery_charge()
	var cells: int = drone.build.part("battery").cells
	var volt := cells * lerpf(3.3, 4.2, charge)
	var warn := "  LOW BAT" if charge < 0.2 else ""
	osd_right.text = "%.1fV  %d mAh%s\n%s" % [volt, int(drone.used_mah), warn, Calibration.source_label()]
	osd_right.add_theme_color_override("font_color", UI.BAD if charge < 0.2 else UI.TEXT)


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
