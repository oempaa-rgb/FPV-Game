class_name CalibrationScreen
extends Control
## Wizard om een RC-zender (USB-joystick) te kalibreren + rates instellen.
##
## Stappen:
##  1. Zender kiezen
##  2. Sticks in rust (midden, throttle omlaag) -> nulpunten
##  3. Alle sticks rondjes draaien -> min/max per as
##  4-7. Per kanaal één stick helemaal naar één kant houden -> welke as + richting
##       (automatisch: als een as 0,8 s ver uitgeslagen blijft, gaat hij door)
##  8. Testen en opslaan

signal back

const MAX_AXES := 8
const HOLD_TIME := 0.8

const DETECT_STEPS := [
	{channel = "throttle", text = "Zet THROTTLE helemaal OMHOOG en houd vast…", positive = true},
	{channel = "yaw", text = "Duw YAW (meestal linker stick) helemaal naar RECHTS en houd vast…", positive = true},
	{channel = "pitch", text = "Duw PITCH (meestal rechter stick) helemaal naar VOREN (van je af) en houd vast…", positive = true},
	{channel = "roll", text = "Duw ROLL (meestal rechter stick) helemaal naar RECHTS en houd vast…", positive = true},
]

enum Step { PICK, REST, RANGE, DETECT, DONE }

var step: Step = Step.PICK
var detect_index: int = 0
var device: int = -1
var rest: Array[float] = []
var mins: Array[float] = []
var maxs: Array[float] = []
var mapping: Dictionary = {}
var _hold_axis: int = -1
var _hold_time: float = 0.0

var _instr: Label
var _device_opt: OptionButton
var _next_btn: Button
var _axis_bars: Array[ProgressBar] = []
var _axis_labels: Array[Label] = []
var _channel_bars: Dictionary = {}
var _status: Label
var _manual: Dictionary = {}  # kanaal -> {"axis": OptionButton, "invert": CheckBox}
var _updating_manual: bool = false


func _ready() -> void:
	var vb := UI.screen(self, 900.0)
	vb.add_child(UI.label("ZENDER KALIBREREN", 40, UI.ACCENT))
	_status = UI.label("", 18, UI.DIM)
	vb.add_child(_status)
	_update_status()

	var row := UI.hbox()
	row.add_child(UI.label("Apparaat:", 20))
	_device_opt = OptionButton.new()
	_device_opt.custom_minimum_size.x = 420
	_device_opt.add_theme_font_size_override("font_size", 18)
	row.add_child(_device_opt)
	row.add_child(UI.button("Vernieuwen", _refresh_devices, 18))
	vb.add_child(row)
	_refresh_devices()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _refresh_devices())

	_instr = UI.label("", 22)
	_instr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instr.custom_minimum_size = Vector2(0, 70)
	vb.add_child(_instr)

	var cols := UI.hbox(40)
	vb.add_child(cols)
	var raw := VBoxContainer.new()
	raw.add_child(UI.label("Ruwe assen", 18, UI.DIM))
	for i in MAX_AXES:
		var r := UI.hbox()
		var l := UI.label("As %d" % i, 16, UI.DIM)
		l.custom_minimum_size.x = 160
		r.add_child(l)
		var b := _bar(-1.0, 1.0)
		r.add_child(b)
		raw.add_child(r)
		_axis_bars.append(b)
		_axis_labels.append(l)
	cols.add_child(raw)

	var mapped := VBoxContainer.new()
	mapped.add_child(UI.label("Kanalen", 18, UI.DIM))
	for ch in Calibration.CHANNELS:
		var r := UI.hbox()
		var l := UI.label(ch.capitalize(), 16)
		l.custom_minimum_size.x = 90
		r.add_child(l)
		var b := _bar(0.0 if ch == "throttle" else -1.0, 1.0)
		r.add_child(b)
		mapped.add_child(r)
		_channel_bars[ch] = b
	cols.add_child(mapped)

	var btns := UI.hbox()
	_next_btn = UI.button("Start calibratie", _on_next)
	btns.add_child(_next_btn)
	btns.add_child(UI.button("Wis calibratie", func() -> void:
		Calibration.clear_calibration()
		mapping = {}
		_refresh_manual()
		_update_status()))
	btns.add_child(UI.button("Terug", func() -> void: back.emit()))
	vb.add_child(btns)

	vb.add_child(HSeparator.new())
	vb.add_child(_manual_rows())
	vb.add_child(HSeparator.new())
	vb.add_child(_rates_row())
	if Calibration.is_calibrated():
		mapping = Calibration.channels.duplicate(true)
		if Calibration.transmitter_connected():
			device = Calibration.device
	_refresh_manual()
	_set_step(Step.PICK)


func _bar(lo: float, hi: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = lo
	b.max_value = hi
	b.show_percentage = false
	b.custom_minimum_size = Vector2(220, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UI.ACCENT
	b.add_theme_stylebox_override("fill", fill)
	return b


## Handmatig corrigeren: per kanaal de as kiezen en eventueel omkeren.
func _manual_rows() -> Control:
	var box := VBoxContainer.new()
	box.add_child(UI.label("Handmatig corrigeren (wordt direct opgeslagen)", 18, UI.DIM))
	var row := UI.hbox(14)
	for ch in Calibration.CHANNELS:
		row.add_child(UI.label(ch.capitalize(), 16))
		var opt := OptionButton.new()
		opt.add_item("–", -1)
		for i in MAX_AXES:
			opt.add_item("As %d" % i, i)
		var chk := CheckBox.new()
		chk.text = "Omkeren"
		opt.item_selected.connect(func(_idx: int) -> void: _on_manual_changed(ch))
		chk.toggled.connect(func(_on: bool) -> void: _on_manual_changed(ch))
		row.add_child(opt)
		row.add_child(chk)
		_manual[ch] = {"axis": opt, "invert": chk}
	box.add_child(row)
	return box


func _refresh_manual() -> void:
	_updating_manual = true
	for ch in Calibration.CHANNELS:
		var opt: OptionButton = _manual[ch]["axis"]
		var chk: CheckBox = _manual[ch]["invert"]
		if mapping.has(ch):
			opt.select(opt.get_item_index(int(mapping[ch]["axis"])))
			chk.button_pressed = bool(mapping[ch]["invert"])
		else:
			opt.select(0)
			chk.button_pressed = false
	_updating_manual = false


func _on_manual_changed(ch: String) -> void:
	if _updating_manual:
		return
	if device < 0:
		device = _selected_device()
		if device < 0:
			_instr.text = "Kies eerst je zender bovenaan."
			_refresh_manual()
			return
	var opt: OptionButton = _manual[ch]["axis"]
	var chk: CheckBox = _manual[ch]["invert"]
	var a := opt.get_selected_id()
	if a < 0:
		mapping.erase(ch)
	else:
		var had := mapping.has(ch) and int(mapping[ch]["axis"]) == a
		mapping[ch] = {
			"axis": a,
			"min": mapping[ch]["min"] if had else (mins[a] if a < mins.size() and mins[a] < -0.2 else -1.0),
			"max": mapping[ch]["max"] if had else (maxs[a] if a < maxs.size() and maxs[a] > 0.2 else 1.0),
			"center": mapping[ch]["center"] if had else (rest[a] if a < rest.size() and ch != "throttle" else 0.0),
			"invert": chk.button_pressed,
		}
	if mapping.size() == Calibration.CHANNELS.size():
		Calibration.set_calibration(device, mapping.duplicate(true))
		_update_status()
		_instr.text = "Aangepast en opgeslagen. Controleer de kanaalbalken."


func _rates_row() -> Control:
	var box := VBoxContainer.new()
	box.add_child(UI.label("Rates (Betaflight Actual) – geldt voor roll, pitch en yaw", 18, UI.DIM))
	var row := UI.hbox(16)
	for key in ["center", "max", "expo"]:
		row.add_child(UI.label({"center": "Center °/s", "max": "Max °/s", "expo": "Expo"}[key], 16))
		var sb := SpinBox.new()
		if key == "expo":
			sb.min_value = 0.0
			sb.max_value = 1.0
			sb.step = 0.01
		else:
			sb.min_value = 50.0
			sb.max_value = 1800.0
			sb.step = 10.0
		sb.value = GameState.rates[key]
		sb.value_changed.connect(func(v: float) -> void:
			GameState.rates[key] = v
			GameState.save_game())
		row.add_child(sb)
	box.add_child(row)
	return box


func _refresh_devices() -> void:
	_device_opt.clear()
	for pad in Input.get_connected_joypads():
		_device_opt.add_item("%d: %s" % [pad, Input.get_joy_name(pad)], pad)
		if Input.get_joy_name(pad) == Calibration.device_name:
			_device_opt.select(_device_opt.item_count - 1)
	if _device_opt.item_count == 0:
		_device_opt.add_item("Geen joystick gevonden – sluit je zender aan via USB (joystick-modus)", -1)


func _update_status() -> void:
	if Calibration.is_calibrated():
		_status.text = "Gekalibreerd: %s%s" % [Calibration.device_name,
			"" if Calibration.transmitter_connected() else " (niet aangesloten)"]
	else:
		_status.text = "Nog niet gekalibreerd. Zonder calibratie gebruikt het spel gamepad of toetsenbord."


func _selected_device() -> int:
	if _device_opt.item_count == 0 or _device_opt.selected < 0:
		return -1
	return _device_opt.get_item_id(_device_opt.selected)


func _axis(i: int) -> float:
	return Input.get_joy_axis(device, i) if device >= 0 else 0.0


func _set_step(s: Step) -> void:
	step = s
	_next_btn.visible = true
	match s:
		Step.PICK:
			_instr.text = "Sluit je zender aan via USB en kies 'USB Joystick' op de zender. Kies hem hierboven en klik Start."
			_next_btn.text = "Start calibratie"
		Step.REST:
			_instr.text = "Laat de sticks los (midden) en zet THROTTLE helemaal OMLAAG. Klik dan Volgende."
			_next_btn.text = "Volgende"
		Step.RANGE:
			_instr.text = "Draai BEIDE sticks een paar keer rustig in volle rondjes, tot in alle hoeken. Laat ze daarna los (throttle omlaag) en klik Volgende."
			_next_btn.text = "Volgende"
		Step.DETECT:
			_instr.text = DETECT_STEPS[detect_index].text
			_next_btn.visible = false
			_hold_axis = -1
			_hold_time = 0.0
		Step.DONE:
			_instr.text = "Klaar! Beweeg je sticks en kijk of de kanaalbalken goed meebewegen. Klopt het? Klik Opslaan."
			_next_btn.text = "Opslaan"


func _on_next() -> void:
	match step:
		Step.PICK:
			device = _selected_device()
			if device < 0:
				_instr.text = "Geen zender gekozen. Sluit hem aan en klik Vernieuwen."
				return
			_set_step(Step.REST)
		Step.REST:
			rest.clear()
			mins.clear()
			maxs.clear()
			for i in MAX_AXES:
				rest.append(_axis(i))
				mins.append(_axis(i))
				maxs.append(_axis(i))
			_set_step(Step.RANGE)
		Step.RANGE:
			# Pas nu zijn alle assen bewogen en geeft Godot echte waardes;
			# daarom meten we de ruststand hier opnieuw.
			for i in MAX_AXES:
				rest[i] = _axis(i)
			mapping = {}
			detect_index = 0
			_set_step(Step.DETECT)
		Step.DONE:
			Calibration.set_calibration(device, mapping.duplicate(true))
			_update_status()
			_instr.text = "Opgeslagen! Je kunt nu vliegen met je zender."
			_next_btn.visible = false


func _process(delta: float) -> void:
	for i in MAX_AXES:
		_axis_bars[i].value = _axis(i) if device >= 0 else Input.get_joy_axis(maxi(_selected_device(), 0), i)
		var used := ""
		for ch in mapping:
			if int(mapping[ch]["axis"]) == i:
				used = " → " + ch
		_axis_labels[i].text = "As %d%s" % [i, used]

	if step in [Step.RANGE, Step.DETECT, Step.DONE] and not rest.is_empty():
		for i in MAX_AXES:
			mins[i] = minf(mins[i], _axis(i))
			maxs[i] = maxf(maxs[i], _axis(i))

	if step == Step.DETECT:
		_detect(delta)

	_update_channel_preview()


func _detect(delta: float) -> void:
	# Zoek de as die het verst van zijn rustpositie staat (en nog niet gebruikt is).
	var best_axis := -1
	var best_dev := 0.0
	for i in MAX_AXES:
		if _axis_used(i):
			continue
		var d := absf(_axis(i) - rest[i])
		if d > best_dev:
			best_dev = d
			best_axis = i
	if best_axis >= 0 and best_dev > 0.5:
		if best_axis == _hold_axis:
			_hold_time += delta
		else:
			_hold_axis = best_axis
			_hold_time = 0.0
		_instr.text = "%s\nAs %d gevonden… vasthouden (%d%%)" % [DETECT_STEPS[detect_index].text, best_axis,
			int(_hold_time / HOLD_TIME * 100.0)]
		if _hold_time >= HOLD_TIME:
			_capture(best_axis)
	else:
		_hold_axis = -1
		_hold_time = 0.0
		_instr.text = DETECT_STEPS[detect_index].text


func _axis_used(i: int) -> bool:
	for ch in mapping:
		if int(mapping[ch]["axis"]) == i:
			return true
	return false


func _capture(axis: int) -> void:
	var info: Dictionary = DETECT_STEPS[detect_index]
	var ch: String = info.channel
	var value := _axis(axis)
	var invert := value < rest[axis]
	if ch == "throttle":
		# Omhoog moet 1 zijn: ligt de waarde dichter bij het minimum, dan omkeren.
		invert = absf(value - mins[axis]) < absf(value - maxs[axis])
	mapping[ch] = {
		"axis": axis,
		"min": mins[axis],
		"max": maxs[axis],
		"center": rest[axis],
		"invert": invert,
	}
	detect_index += 1
	if detect_index >= DETECT_STEPS.size():
		# Min/max nog één keer bijwerken met alles wat we gezien hebben.
		for c in mapping:
			var a: int = mapping[c]["axis"]
			mapping[c]["min"] = mins[a]
			mapping[c]["max"] = maxs[a]
		_set_step(Step.DONE)
		_refresh_manual()
	else:
		_set_step(Step.DETECT)
		_instr.text = "✓ %s = as %d.  Laat de stick los.\n%s" % [ch, axis, DETECT_STEPS[detect_index].text]


func _update_channel_preview() -> void:
	# Tijdens/na de wizard: voorlopige mapping tonen; anders de opgeslagen calibratie.
	for ch in Calibration.CHANNELS:
		var v := 0.0
		if mapping.has(ch) and device >= 0:
			v = _preview_value(ch)
		elif Calibration.transmitter_connected():
			v = Calibration.read_channel(ch)
		(_channel_bars[ch] as ProgressBar).value = v


func _preview_value(ch: String) -> float:
	var c: Dictionary = mapping[ch]
	var raw := _axis(int(c["axis"]))
	var a := int(c["axis"])
	var lo: float = minf(c["min"], mins[a]) if a < mins.size() else float(c["min"])
	var hi: float = maxf(c["max"], maxs[a]) if a < maxs.size() else float(c["max"])
	var invert: bool = c["invert"]
	if ch == "throttle":
		var t := inverse_lerp(lo, hi, raw) if hi > lo else 0.0
		return 1.0 - t if invert else t
	var center: float = c["center"]
	var out := (raw - center) / maxf(hi - center, 0.001) if raw >= center else (raw - center) / maxf(center - lo, 0.001)
	return clampf(-out if invert else out, -1.0, 1.0)
