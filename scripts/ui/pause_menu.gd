class_name PauseMenu
extends CanvasLayer
## Pauzescherm (Esc tijdens het vliegen): het spel staat stil, even je duimen rust geven.
## Hervatten, opnieuw beginnen, drone aanpassen (alleen bij vrij vliegen), instellingen
## of terug naar het menu.

signal resume
signal restart
signal edit_drone
signal quit

const TIPS := [
	"Rest your thumbs for a moment. Shake out your hands.",
	"Thumb break! Relax your grip: light thumbs fly smoother.",
	"Take a breath. Roll your shoulders. Then send it again.",
	"Pinch or thumbs? Either way: give them a rest.",
	"Drink some water. Real pilots hydrate.",
	"Look away from the screen for a few seconds: your eyes will thank you.",
]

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
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.custom_minimum_size = Vector2(460, 0)
	_box.position = Vector2(-230, -220)
	_box.add_theme_constant_override("separation", 12)
	root.add_child(_box)
	var t := UI.neon_label("PAUSED", 64, UI.ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)
	var tip := UI.label("🖐  " + String(TIPS[randi() % TIPS.size()]), 18, UI.BLUE)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(tip)
	var first := _btn("▶  RESUME", _close, 26)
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


func _close() -> void:
	get_tree().paused = _was_paused
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	resume.emit()
	queue_free()


func _leave(sig: Signal) -> void:
	get_tree().paused = false
	queue_free()
	sig.emit()
