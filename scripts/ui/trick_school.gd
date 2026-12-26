class_name TrickSchool
extends Control
## Trick School: kies een les, lees de uitleg, kijk naar de stick-animatie en ga oefenen.

signal start_lesson(lesson_id: String)
signal free_practice
signal back

var _selected: String = ""
var _list: VBoxContainer
var _detail: VBoxContainer
var _demo: StickDemo
var _buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	_background()

	var left := UI.side_panel(self, true, 380.0)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", -12)
	title.add_child(UI.neon_label("TRICK", 50, UI.ACCENT))
	title.add_child(UI.neon_label("SCHOOL", 36, UI.BLUE))
	left.add_child(title)
	var done := 0
	for l in TrickLessons.LESSONS:
		if GameState.lessons_done.has(l.id):
			done += 1
	left.add_child(UI.label("%d / %d tricks learned" % [done, TrickLessons.LESSONS.size()], 16, UI.YELLOW))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	var last_level := -1
	for l in TrickLessons.LESSONS:
		if l.level != last_level:
			last_level = l.level
			_list.add_child(UI.label(TrickLessons.LEVELS[l.level].to_upper(), 14,
				[UI.GOOD, UI.YELLOW, Color("ff4d6d")][l.level]))
		var learned: bool = GameState.lessons_done.has(l.id)
		var b := UI.button(("✔  " if learned else "    ") + l.title, _select.bind(l.id), 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 38
		if learned:
			b.add_theme_color_override("font_color", UI.GOOD)
		_list.add_child(b)
		_buttons[l.id] = b
	var row := UI.hbox(8)
	var free := UI.button("FREE FLIGHT", func() -> void: free_practice.emit(), 16)
	free.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	free.tooltip_text = "Into the arena without a lesson: everything counts, just play."
	row.add_child(free)
	var bk := UI.button("◀ BACK", func() -> void: back.emit(), 16)
	row.add_child(bk)
	left.add_child(row)

	# Rechts: uitleg
	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pc.offset_left = 440
	pc.offset_top = 32
	pc.offset_right = -32
	pc.offset_bottom = -32
	add_child(pc)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(rs)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 10)
	rs.add_child(_detail)

	# Eerste nog niet geleerde les selecteren.
	var first: String = TrickLessons.LESSONS[0].id
	for l in TrickLessons.LESSONS:
		if not GameState.lessons_done.has(l.id):
			first = l.id
			break
	_select(first)


func _select(id: String) -> void:
	_selected = id
	for k in _buttons:
		(_buttons[k] as Button).button_pressed = false
		(_buttons[k] as Button).toggle_mode = true
		(_buttons[k] as Button).button_pressed = k == id
	for c in _detail.get_children():
		c.queue_free()
	var l := TrickLessons.get_lesson(id)
	var learned: bool = GameState.lessons_done.has(id)

	var head := UI.hbox(14)
	head.add_child(UI.neon_label(l.title.to_upper(), 44, UI.YELLOW))
	var badge := UI.label(TrickLessons.LEVELS[l.level], 16, [UI.GOOD, UI.YELLOW, Color("ff4d6d")][l.level])
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(badge)
	if learned:
		var ok := UI.label("✔ learned", 16, UI.GOOD)
		ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ok)
	_detail.add_child(head)

	var what := UI.label(l.what, 18, UI.TEXT)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(what)

	_demo = StickDemo.new()
	_detail.add_child(_demo)
	_demo.set_sequence(l.demo)

	_detail.add_child(UI.label("HOW TO DO IT  (Mode 2)", 15, UI.ACCENT))
	var i := 1
	for st: String in l.steps:
		var r := UI.hbox(10)
		var n := UI.label(str(i), 18, UI.ACCENT)
		n.custom_minimum_size.x = 22
		r.add_child(n)
		var t := UI.label(st, 17)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(t)
		_detail.add_child(r)
		i += 1
	var tip := UI.label("💡 " + l.tip, 16, UI.BLUE)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(tip)

	var row := UI.hbox(14)
	var go := UI.button("▶  PRACTISE", func() -> void: start_lesson.emit(_selected), 26)
	MainMenu._accent_button(go, UI.ACCENT)
	go.custom_minimum_size.x = 260
	row.add_child(go)
	var goal := UI.label("Goal: %d× %s  ·  reward ◆ %d%s" % [l.reps, l.title, l.reward,
		"  (already done)" if learned else ""], 16, UI.DIM)
	goal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(goal)
	_detail.add_child(row)


func _background() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color("0b0d1a"), Color("120c1c"), Color("1d0f14")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tr)
	UI.backdrop(self, UI.BLUE).modulate.a = 0.75
