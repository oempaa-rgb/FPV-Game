extends Node
## Menu's besturen met de zender (of gamepad):
## - LINKER stick: kiezen. Yaw links/rechts = vorige/volgende knop opzij, gas omhoog/omlaag = knop
##   erboven/eronder (gas eerst even in het midden zetten; daarna elke tik één stap).
## - RECHTER stick: naar voren duwen = openen/kiezen, naar achteren trekken = terug.
## Werkt op elk scherm met gewone knoppen, via Godots eigen focus-systeem (ui_up, ui_accept, …).
## Niet tijdens het vliegen, en niet op schermen met hun eigen stick-besturing (groep "stick_ui").

const ON := 0.6       # stick-uitslag die telt als een tik
const OFF := 0.3      # terug onder deze uitslag = los
const THR_UP := 0.78  # gas boven = omhoog
const THR_DN := 0.22  # gas onder = omlaag
const THR_MID := 0.12 # binnen 0,5 ± dit = midden (los)
const REPEAT0 := 0.45 # vasthouden: eerste herhaling
const REPEAT := 0.16  # daarna steeds

var _layer: CanvasLayer
var _overlay: Control
var _hint: Label
var _latch := {"x": true, "y": true, "pitch": true}
var _rep := {"x": 0.0, "y": 0.0}
var _stick_used := false
var _active := false
var _t := 0.0
## Voor tests: doe alsof er een zender is (-1 = echte bron)
var force_source := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_overlay = Overlay.new()
	_overlay.nav = self
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlay)
	_hint = Label.new()
	_hint.text = "LEFT STICK  select    ·    RIGHT STICK  ▲ open   ▼ back"
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -14
	_hint.offset_bottom = -6
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_hint)


func _process(delta: float) -> void:
	_t += delta
	var src: int = Calibration.active_source() if force_source < 0 else force_source
	var sticky := src != Calibration.Source.KEYBOARD
	_active = sticky and _menu_open()
	_hint.visible = _active
	_overlay.visible = _active and _stick_used
	_overlay.queue_redraw()
	if not _active:
		# Alles los laten: wie het menu opent met een stick nog uitgeslagen, triggert niets
		for k in _latch:
			_latch[k] = true
		return
	# Nieuw scherm terwijl je met de sticks bezig bent: meteen een knop kiezen
	if _stick_used and _focus() == null:
		_grab_default(false)
	var st := Calibration.get_sticks(delta)
	var yaw: float = st.get("yaw", 0.0)
	var thr: float = st.get("throttle", 0.0)
	var pitch: float = st.get("pitch", 0.0)
	if src == Calibration.Source.TRANSMITTER:
		_axis("x", yaw, delta, "ui_right", "ui_left")
		# Gas veert niet terug: midden = los, boven/onder = één stap (met herhaling als je hem vasthoudt
		# nadat je eerst in het midden was)
		var y := 0.0
		if thr > THR_UP:
			y = 1.0
		elif thr < THR_DN:
			y = -1.0
		elif absf(thr - 0.5) < THR_MID:
			y = 0.0
		else:
			y = 0.45 * signf(thr - 0.5)  # tussengebied: niets doen, niet loslaten
		_axis("y", y, delta, "ui_up", "ui_down")
	# Rechter stick: openen / terug (ook op een gamepad; de linker stick van een gamepad doet Godot zelf)
	if absf(pitch) < OFF:
		_latch.pitch = false
	elif absf(pitch) > 0.7 and not _latch.pitch:
		_latch.pitch = true
		if pitch > 0.0:
			_accept()
		else:
			_back()


func _axis(k: String, v: float, delta: float, pos_action: String, neg_action: String) -> void:
	if absf(v) < OFF:
		_latch[k] = false
		_rep[k] = 0.0
		return
	if absf(v) < ON:
		return
	if not _latch[k]:
		_latch[k] = true
		_rep[k] = REPEAT0
		_move(pos_action if v > 0.0 else neg_action)
	else:
		_rep[k] = float(_rep[k]) - delta
		if float(_rep[k]) <= 0.0:
			_rep[k] = REPEAT
			_move(pos_action if v > 0.0 else neg_action)


## Is er nu een menu in beeld? (niet tijdens het vliegen, tenzij het spel gepauzeerd is)
func _menu_open() -> bool:
	var tree := get_tree()
	if not tree.get_nodes_in_group("stick_ui").is_empty():
		for n in tree.get_nodes_in_group("stick_ui"):
			if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
				return false
			if not (n is CanvasItem):
				return false
	if not tree.paused and not tree.get_nodes_in_group("flight").is_empty():
		return false
	return true


func _focus() -> Control:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree() and f.focus_mode == Control.FOCUS_ALL:
		return f
	return null


func _move(action: String) -> void:
	_stick_used = true
	if _focus() == null:
		_grab_default()
		return
	_send(action)
	Sound.play("click", 1.15, -8.0)
	_scroll_to.call_deferred()


func _accept() -> void:
	_stick_used = true
	var f := _focus()
	if f == null:
		_grab_default()
		return
	if f is BaseButton and (f as BaseButton).disabled:
		Sound.play("click", 0.6, -6.0)
		return
	_send("ui_accept")


func _back() -> void:
	_stick_used = true
	# In het pauzemenu: ui_cancel (= verder vliegen)
	if get_tree().paused and not get_tree().get_nodes_in_group("flight").is_empty():
		_send("ui_cancel")
		return
	var b := _find_back(get_tree().root)
	if b != null:
		Sound.play("click", 0.85)
		b.pressed.emit()


func _send(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


## Eerste zichtbare knop op het scherm krijgt de focus: een knop met meta "nav_default", anders
## de eerste die geen terug-knop is.
func _grab_default(sound := true) -> void:
	var list: Array[Control] = []
	_collect(get_tree().root, list)
	if list.is_empty():
		return
	var pick: Control = list[0]
	for c in list:
		if not _is_back(c):
			pick = c
			break
	for c in list:
		if c.has_meta("nav_default"):
			pick = c
			break
	pick.grab_focus()
	if sound:
		Sound.play("click", 1.15, -8.0)
	_scroll_to.call_deferred()


func _collect(n: Node, out: Array[Control]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control:
		var c := n as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
			out.append(c)
	for ch in n.get_children():
		_collect(ch, out)


func _find_back(n: Node) -> BaseButton:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return null
	if n is BaseButton and (n as BaseButton).is_visible_in_tree() and not (n as BaseButton).disabled:
		var b := n as BaseButton
		if _is_back(b):
			return b
	for ch in n.get_children():
		var r := _find_back(ch)
		if r != null:
			return r
	return null


func _is_back(c: Control) -> bool:
	return c.has_meta("nav_back") or (c is Button and "BACK" in (c as Button).text)


func _scroll_to() -> void:
	var f := _focus()
	if f == null:
		return
	var p := f.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(f)
		p = p.get_parent()


func _input(event: InputEvent) -> void:
	# Muis bewogen: geen stick-markering meer tonen
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 2.0:
		_stick_used = false


## Gele, knipperende rand om de gekozen knop (ook op knoppen met een eigen stijl).
class Overlay:
	extends Control
	var nav: Node

	func _draw() -> void:
		var f: Control = nav._focus()
		if f == null:
			return
		var r := f.get_global_rect().grow(4.0)
		var a := 0.65 + 0.35 * sin(float(nav._t) * 7.0)
		var col := Color(1.0, 0.85, 0.2, a)
		draw_rect(r, col, false, 3.0)
		draw_rect(r.grow(3.0), Color(1.0, 0.85, 0.2, a * 0.3), false, 2.0)
