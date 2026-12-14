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


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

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
