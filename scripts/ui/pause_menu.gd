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
var _box: Control
var _settings: Control
var _was_paused := false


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
	_btn("🔧  EDIT DRONE", func() -> void: _leave(edit_drone), 20).visible = can_edit
	_btn("⚙  SETTINGS", _open_settings, 20)
	_btn("◀  " + quit_text, func() -> void: _leave(quit), 20)
	_box.add_child(UI.label("Esc = resume  ·  R = flip upright  ·  R R (twice fast) = restart", 14, UI.DIM))
	first.grab_focus()
	Sound.play("click", 0.8)


func _btn(text: String, cb: Callable, size: int) -> Button:
	var b := UI.button(text, cb, size)
	_box.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _settings != null:
			_close_settings()
		else:
			_close()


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
