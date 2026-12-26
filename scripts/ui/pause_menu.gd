class_name PauseMenu
extends CanvasLayer
## Pauzescherm (Esc tijdens het vliegen): het spel staat stil, even je duimen rust geven.
## Hervatten, opnieuw beginnen, drone aanpassen (alleen bij vrij vliegen), instellingen
## of terug naar het menu.

signal resume
signal restart
signal edit_drone
signal quit
signal settings_closed
signal next
signal dojo_level_selected(level: int)

const TIPS := [
	"Rest your thumbs for a moment. Shake out your hands.",
	"Thumb break! Relax your grip: light thumbs fly smoother.",
	"Take a breath. Roll your shoulders. Then send it again.",
	"Pinch or thumbs? Either way: give them a rest.",
	"Drink some water. Real pilots hydrate.",
	"Look away from the screen for a few seconds: your eyes will thank you.",
]

## Thema: race (kleur van het level), space (Starbreaker), survival, island, free
var style := "race"
var accent := UI.ACCENT
var subtitle := ""
var can_restart := true
var can_edit := false
var quit_text := "MAIN MENU"
## Only enabled by the campaign Dojo, not the endless practice modes.
var dojo_level := 0
var dojo_max_level := 0
var _dojo_picker: VBoxContainer
var _dojo_options: OptionButton
var _dojo_button: Button
var _box: Control
var _settings: Control
var _was_paused := false
## Survival: je gekozen upgrades [{id, name, lv, cap, col, kind}] (rechts naast het menu)
var loadout: Array = []


## Tekst van de knop "volgende trick" (Trick School); leeg = geen knop.
var next_text := ""
## Keuzeknoppen: [{text, cb (Callable die de nieuwe knoptekst teruggeeft)}]
var options: Array = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	if style == "space":
		# Starbreaker: de sterrenhemel met het fort, in pixels
		var bd := SBMain.Backdrop.new()
		bd.accent = accent
		var px := UI.pixelate(bd)
		px.modulate.a = 0.85
		root.add_child(px)
	var deco := Deco.new()
	deco.style = style
	deco.accent = accent
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(deco)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.custom_minimum_size = Vector2(460, 0)
	_box.position = Vector2(-230, -220)
	_box.add_theme_constant_override("separation", 12)
	root.add_child(_box)
	var title: String = {"space": "COCKPIT HOLD", "survival": "SWARM PAUSED", "island": "PAUSED"}.get(style, "PAUSED")
	var t := UI.neon_label(title, 64, accent)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)
	if subtitle != "":
		var st := UI.label(subtitle, 20, UI.TEXT)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(st)
	var tip := UI.label("🖐  " + String(TIPS[randi() % TIPS.size()]), 18, UI.BLUE)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(tip)
	var first := _btn("▶  RESUME", _close, 26)
	MainMenu._accent_button(first, accent, true)
	_btn("↺  RESTART LEVEL", func() -> void: _leave(restart), 20).visible = can_restart
	if next_text != "":
		_btn(next_text, func() -> void: _leave(next), 20)
	# Extra keuzes die het menu open laten (bv. barrel roll richting/snelheid). cb geeft de nieuwe tekst.
	for o: Dictionary in options:
		var cb: Callable = o.cb
		var b := _btn(String(o.text), func() -> void: pass, 18)
		if o.get("close", false):
			b.pressed.connect(func() -> void:
				_close()
				cb.call())
		else:
			b.pressed.connect(func() -> void: b.text = String(cb.call()))
	_btn("🔧  EDIT DRONE", func() -> void: _leave(edit_drone), 20).visible = can_edit
	if dojo_max_level > 0:
		_dojo_button = _btn("CHOOSE DOJO LEVEL", _open_dojo_picker, 20)
	_btn("⚙  SETTINGS", _open_settings, 20)
	_btn("◀  " + quit_text, func() -> void: _leave(quit), 20)
	_box.add_child(UI.label("Esc = resume  ·  R = flip upright  ·  R R (twice fast) = restart", 14, UI.DIM))
	if not loadout.is_empty():
		var lp := Loadout.new()
		lp.items = loadout
		lp.accent = accent
		lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lp.anchor_left = 0.5
		lp.anchor_right = 0.5
		lp.anchor_top = 0.5
		lp.anchor_bottom = 0.5
		lp.offset_left = 40
		lp.offset_right = 400
		lp.offset_top = -lp.need_h() * 0.5
		lp.offset_bottom = lp.need_h() * 0.5
		root.add_child(lp)
		# Menu links van het midden, build rechts ervan
		_box.anchor_left = 0.5
		_box.anchor_right = 0.5
		_box.offset_left = -500
		_box.offset_right = -40
	first.grab_focus()
	Sound.play("click", 0.8)


func _btn(text: String, cb: Callable, size: int) -> Button:
	var b := UI.button(text, cb, size)
	_box.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _dojo_picker != null:
			_close_dojo_picker()
		elif _settings != null:
			_close_settings()
		else:
			_close()


func _open_dojo_picker() -> void:
	if dojo_max_level < 1 or _dojo_picker != null:
		return
	_box.visible = false
	_dojo_picker = VBoxContainer.new()
	_dojo_picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_dojo_picker.custom_minimum_size = Vector2(460, 0)
	_dojo_picker.position = Vector2(-230, -145)
	_dojo_picker.add_theme_constant_override("separation", 14)
	_box.get_parent().add_child(_dojo_picker)
	var heading := UI.neon_label("CHOOSE DOJO LEVEL", 32, accent)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dojo_picker.add_child(heading)
	var detail := UI.label("Unlocked: 1 - %d" % dojo_max_level, 18, UI.TEXT)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dojo_picker.add_child(detail)
	_dojo_options = OptionButton.new()
	_dojo_options.custom_minimum_size.y = 48
	for n in range(1, dojo_max_level + 1):
		_dojo_options.add_item("LEVEL %d%s" % [n, "  -  EXAM" if n % 10 == 0 else ""], n)
	_dojo_options.select(clampi(dojo_level - 1, 0, dojo_max_level - 1))
	_dojo_picker.add_child(_dojo_options)
	var choose := UI.button("LOAD LEVEL", _confirm_dojo_level, 22)
	MainMenu._accent_button(choose, accent, true)
	_dojo_picker.add_child(choose)
	_dojo_picker.add_child(UI.button("BACK", _close_dojo_picker, 18))
	_dojo_options.grab_focus()


func _close_dojo_picker() -> void:
	if _dojo_picker == null:
		return
	_dojo_picker.queue_free()
	_dojo_picker = null
	_dojo_options = null
	_box.visible = true
	if is_instance_valid(_dojo_button):
		_dojo_button.grab_focus()


func _confirm_dojo_level() -> void:
	if not is_instance_valid(_dojo_options) or _dojo_options.selected < 0:
		return
	var n := _dojo_options.get_selected_id()
	if n < 1 or n > dojo_max_level:
		return
	get_tree().paused = _was_paused
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	queue_free()
	dojo_level_selected.emit(n)


func _open_settings() -> void:
	var st := SettingsScreen.new()
	st.back.connect(_close_settings)
	_settings = st
	_box.visible = false
	add_child(st)


func _close_settings() -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	_box.visible = true
	settings_closed.emit()


func _close() -> void:
	get_tree().paused = _was_paused
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	resume.emit()
	queue_free()


func _leave(sig: Signal) -> void:
	get_tree().paused = false
	queue_free()
	sig.emit()



## Achtergrond-versiering in pixel-stijl, per thema.
## Overzicht van je build: per groep (wapens, abilities, passives, perks) een icoon, de naam
## en blokjes voor het level.
class Loadout:
	extends Control
	var items: Array = []
	var accent := UI.ACCENT
	const ROW := 34.0
	const GROUPS := [["weapon", "WEAPONS"], ["ability", "TRICK ABILITIES"], ["passive", "PASSIVES"], ["special", "PERKS"]]

	func need_h() -> float:
		var h := 56.0
		for g: Array in GROUPS:
			var n := 0
			for it: Dictionary in items:
				if String(it.kind) == String(g[0]):
					n += 1
			if n > 0:
				h += 30.0 + n * ROW
		return h

	func _draw() -> void:
		var w := size.x
		var h := need_h()
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.05, 0.08, 0.88))
		draw_rect(Rect2(0, 0, w, h), Color(accent, 0.8), false, 3.0)
		draw_rect(Rect2(0, 0, w, 6), Color(accent, 0.8))
		var f := get_theme_default_font()
		draw_string(f, Vector2(16, 38), "YOUR BUILD", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, accent)
		var y := 56.0
		for g: Array in GROUPS:
			var rows: Array = items.filter(func(it: Dictionary) -> bool: return String(it.kind) == String(g[0]))
			if rows.is_empty():
				continue
			draw_string(f, Vector2(16, y + 20), String(g[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.DIM)
			y += 30.0
			for it: Dictionary in rows:
				var col: Color = it.col
				var c := Vector2(30, y + ROW * 0.5)
				draw_circle(c, 14, Color(col, 0.18))
				SwarmIcons.draw(self, String(it.id), c, 11.0, col)
				draw_string(f, Vector2(54, y + ROW * 0.5 + 6), String(it.name), HORIZONTAL_ALIGNMENT_LEFT, w - 54 - 110, 16, UI.TEXT)
				var cap := int(it.cap)
				var lv := int(it.lv)
				for k in cap:
					var r := Rect2(w - 16 - (cap - k) * 18, y + ROW * 0.5 - 6, 13, 12)
					draw_rect(r, col if k < lv else Color(col, 0.18))
				y += ROW


class Deco:
	extends Control
	var style := "race"
	var accent := UI.ACCENT
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var px := 6.0
		match style:
			"space":
				# Cockpit-rand: amber hoeken
				_corners(sz, Color(1.0, 0.7, 0.25, 0.8))
			"survival":
				# Honingraat-blokjes langs de randen
				for y in int(sz.y / (px * 4)):
					for side in 2:
						var x := 0.0 if side == 0 else sz.x - px * 6
						var on := (y + side + int(_t * 2.0)) % 3 == 0
						draw_rect(Rect2(x + px * float(y % 2), y * px * 4, px * 5, px * 3), Color(accent, 0.35 if on else 0.12))
			"island":
				# Bladeren-pixels die langzaam vallen
				for k in 40:
					var fx := fposmod(k * 173.3 + sin(_t + k) * 20.0, sz.x)
					var fy := fposmod(k * 91.7 + _t * (20.0 + k % 5 * 6.0), sz.y)
					draw_rect(Rect2(Vector2(floorf(fx / px) * px, floorf(fy / px) * px), Vector2(px * 2, px)), Color(0.3, 0.75, 0.3, 0.45))
			_:
				# Race: lopende finish-ruitjes boven en onder in de kleur van het level
				var w := px * 3
				var off := fmod(_t * 40.0, w * 2.0)
				for i in int(sz.x / w) + 3:
					for row in 2:
						if (i + row) % 2 == 0:
							draw_rect(Rect2(i * w - off, row * w, w, w), Color(accent, 0.55))
							draw_rect(Rect2(i * w - w * 2.0 + off, sz.y - (row + 1) * w, w, w), Color(accent, 0.55))
				_corners(sz, Color(accent, 0.6))

	func _corners(sz: Vector2, col: Color) -> void:
		var l := 60.0
		var m := 40.0
		for c: Vector2 in [Vector2(m, m), Vector2(sz.x - m, m), Vector2(m, sz.y - m), Vector2(sz.x - m, sz.y - m)]:
			var sx := 1.0 if c.x < sz.x * 0.5 else -1.0
			var sy := 1.0 if c.y < sz.y * 0.5 else -1.0
			draw_rect(Rect2(c - Vector2(0 if sx > 0 else 6, 0 if sy > 0 else 6), Vector2(l * sx, 6 * sy)).abs(), col)
			draw_rect(Rect2(c - Vector2(0 if sx > 0 else 6, 0 if sy > 0 else 6), Vector2(6 * sx, l * sy)).abs(), col)
