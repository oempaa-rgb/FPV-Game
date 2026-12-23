extends Node
## Menu's bedienen met de sticks: rechter stick (roll/pitch, of yaw) verplaatst de selectie
## naar de knop in die richting, linker bumper (LB/L1) klikt, rechter bumper (RB/R1) is terug.
## Werkt in elk scherm met een zichtbare muis. Schermen met hun eigen stick-besturing
## (startscherm, eindscherm, upgrade-keuze...) zetten zich in de groep "own_pad"; daar doet
## dit script niets.

var _sel: BaseButton
var _layer: CanvasLayer
var _mark: Control
var _dir_latch := Vector2.ZERO
var _repeat := 0.0
var _lb_held := true
var _rb_held := true
var _shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 127
	add_child(_layer)
	_mark = Mark.new()
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_mark)


func _input(event: InputEvent) -> void:
	# Muis bewogen: de stick-selectie verdwijnt (muisgebruikers zien er niets van)
	if event is InputEventMouseMotion and _shown:
		_shown = false
		_mark.queue_redraw()


func _active() -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		return false
	return get_tree().get_nodes_in_group("own_pad").filter(func(n: Node) -> bool:
		if not is_instance_valid(n) or not n.is_inside_tree():
			return false
		if n is CanvasItem:
			return (n as CanvasItem).is_visible_in_tree()
		if n is CanvasLayer:
			return (n as CanvasLayer).visible
		return true).is_empty()


func _process(delta: float) -> void:
	var lb := Calibration.bumper_pressed(true)
	var rb := Calibration.bumper_pressed(false)
	if not _active():
		_lb_held = lb
		_rb_held = rb
		_dir_latch = Vector2.ZERO
		if _shown:
			_shown = false
			_mark.queue_redraw()
		return
	if _sel != null and (not is_instance_valid(_sel) or not _usable(_sel)):
		_sel = null
	var st := Calibration.get_sticks(delta)
	var x: float = st.get("roll", 0.0)
	if absf(float(st.get("yaw", 0.0))) > absf(x):
		x = st.get("yaw", 0.0)
	var y: float = -float(st.get("pitch", 0.0))  # stick naar voren = omhoog in het menu
	var dir := Vector2.ZERO
	if maxf(absf(x), absf(y)) > 0.6:
		dir = Vector2(signf(x), 0) if absf(x) >= absf(y) else Vector2(0, signf(y))
	if dir != Vector2.ZERO:
		if dir != _dir_latch:
			_dir_latch = dir
			_repeat = 0.4
			_move(dir)
		else:
			_repeat -= delta
			if _repeat <= 0.0:
				_repeat = 0.16
				_move(dir)
	elif maxf(absf(x), absf(y)) < 0.3:
		_dir_latch = Vector2.ZERO
	if lb and not _lb_held:
		_click()
	if rb and not _rb_held:
		_back()
	_lb_held = lb
	_rb_held = rb
	if _shown:
		_mark.queue_redraw()


## Alle knoppen die je nu kunt zien en indrukken (niet in een SubViewport).
func _buttons() -> Array[BaseButton]:
	var out: Array[BaseButton] = []
	_collect(get_tree().root, out)
	return out


func _collect(n: Node, out: Array[BaseButton]) -> void:
	for c in n.get_children():
		if c is SubViewport:
			continue
		if c is CanvasItem and not (c as CanvasItem).visible:
			continue
		if c is CanvasLayer and not (c as CanvasLayer).visible:
			continue
		if c is BaseButton and _usable(c):
			out.append(c)
		_collect(c, out)


func _usable(b: BaseButton) -> bool:
	if not b.is_visible_in_tree() or b.disabled or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return false
	var r := b.get_global_rect()
	var vr := b.get_viewport_rect()
	return r.size.x > 2.0 and r.size.y > 2.0 and vr.intersects(r)


func _center(b: BaseButton) -> Vector2:
	return b.get_global_rect().get_center()


func _move(dir: Vector2) -> void:
	var list := _buttons()
	if list.is_empty():
		return
	if _sel == null or not _shown:
		# Eerste keer: de knop die al focus heeft, anders de bovenste-linkse
		var f := get_viewport().gui_get_focus_owner()
		if f is BaseButton and _usable(f):
			_select(f)
			return
		# Niet beginnen op de tabbladen of de MUSIC/OPTIONS-knoppen bovenin
		var top := get_viewport().get_visible_rect().size.y * 0.09
		var body := list.filter(func(b: BaseButton) -> bool: return _center(b).y > top)
		if body.is_empty():
			body = list
		var best: BaseButton = body[0]
		for b: BaseButton in body:
			var c := _center(b)
			var bc := _center(best)
			if c.y + c.x * 0.3 < bc.y + bc.x * 0.3:
				best = b
		_select(best)
		return
	var from := _center(_sel)
	var pick: BaseButton = null
	var score := INF
	for b in list:
		if b == _sel:
			continue
		var d := _center(b) - from
		var along := d.dot(dir)
		if along < 4.0:
			continue
		var side := absf(d.dot(Vector2(-dir.y, dir.x)))
		# Recht vooruit telt zwaarder dan opzij
		var sc := along + side * 2.2
		if side > along * 2.5:
			continue
		if sc < score:
			score = sc
			pick = b
	if pick != null:
		_select(pick)


func _select(b: BaseButton) -> void:
	_sel = b
	_shown = true
	if b.focus_mode != Control.FOCUS_NONE:
		b.grab_focus()
	# In een lijst die scrollt: zorg dat de knop in beeld komt
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
			break
		p = p.get_parent()
	Sound.play("click", 1.3, -10.0)
	_mark.queue_redraw()


func _click() -> void:
	if _sel == null or not _shown:
		_move(Vector2.DOWN)
		return
	if not _usable(_sel):
		return
	Sound.play("click", 1.0, -4.0)
	if _sel.toggle_mode:
		_sel.button_pressed = not _sel.button_pressed
	else:
		_sel.pressed.emit()
	_sel = null
	_shown = false
	_mark.queue_redraw()


const BACK_WORDS := ["◀", "BACK", "START SCREEN", "RESUME", "CLOSE", "CANCEL", "DONE"]


func _back() -> void:
	for b in _buttons():
		var t: String = String(b.get("text")).to_upper() if "text" in b else ""
		for w: String in BACK_WORDS:
			if t.contains(w):
				Sound.play("click", 0.8, -4.0)
				_sel = null
				_shown = false
				b.pressed.emit()
				return
	# Geen terug-knop: stuur Esc (pauzemenu, schermen die op Esc reageren)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	Input.parse_input_event(ev)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


func selected() -> BaseButton:
	return _sel if _shown and is_instance_valid(_sel) else null


## Gele rand om de gekozen knop.
class Mark:
	extends Control

	func _draw() -> void:
		var b: BaseButton = MenuPad.selected()
		if b == null:
			return
		var r := b.get_global_rect().grow(4.0)
		var t := Time.get_ticks_msec() / 1000.0
		var a := 0.65 + 0.35 * sin(t * 6.0)
		draw_rect(r, Color(1.0, 0.85, 0.25, a), false, 3.0)
		draw_rect(r.grow(3.0), Color(1.0, 0.85, 0.25, a * 0.3), false, 2.0)
