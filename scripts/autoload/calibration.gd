extends Node
## Stick-input voor de drone.
##
## Bronnen, in volgorde van voorkeur:
##   1. RC-zender via USB (EdgeTX/OpenTX joystick) met eigen calibratie
##   2. Gamepad (Mode 2: links = throttle/yaw, rechts = pitch/roll)
##   3. Toetsenbord (om snel te testen)
##
## Alle sticks komen eruit als: throttle 0..1, yaw/pitch/roll -1..1
##   pitch +1 = stick naar voren (neus omlaag), roll +1 = rechts, yaw +1 = rechts.

const SAVE_PATH := "user://calibration.cfg"
const CHANNELS: Array[String] = ["throttle", "yaw", "pitch", "roll"]

enum Source { KEYBOARD, GAMEPAD, TRANSMITTER }

## Gekalibreerde zender (-1 = geen).
var device: int = -1
var device_name: String = ""
## GUID van de zender: blijft gelijk als Windows de naam of het nummer verandert.
var device_guid: String = ""
## kanaal -> { "axis": int, "min": float, "max": float, "center": float, "invert": bool }
var channels: Dictionary = {}
## Dode zone rond het midden (yaw/pitch/roll). Was 2%: te klein, een stick die net naast het midden
## terugveert liet de drone dan langzaam wegrollen.
var deadzone: float = 0.05
## Joystick-knop (AUX-switch) voor resetten naar checkpoint. -1 = niet ingesteld.
var reset_button: int = -1
## Ingeleerde AUX-schakelaars (zender-switches komen via USB vaak binnen als extra as, CH5+).
## {} = niet ingesteld; {kind = "button", index} of {kind = "axis", axis, on, off}.
var arm_input: Dictionary = {}
var reset_input: Dictionary = {}
## Menu: knop/schakelaar voor "klikken" en "terug" (naast LB/RB op een gamepad).
var click_input: Dictionary = {}
var back_input: Dictionary = {}

## Voor tests/automatisering: als niet leeg, vervangt dit alle input.
var override_sticks: Dictionary = {}

var _kb_throttle: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func is_calibrated() -> bool:
	return device_name != "" and channels.size() == CHANNELS.size()


func transmitter_connected() -> bool:
	if not is_calibrated():
		return false
	if not (device in Input.get_connected_joypads()) or not _is_radio(device):
		# Nummer of naam veranderd (andere USB-poort, Windows-update...): opnieuw zoeken
		_resolve_device()
	return device in Input.get_connected_joypads() and _is_radio(device)


## Is dit de gekalibreerde zender? Op GUID of naam (ook als de naam iets anders geschreven wordt).
func _is_radio(pad: int) -> bool:
	if device_guid != "" and Input.get_joy_guid(pad) == device_guid:
		return true
	var n := Input.get_joy_name(pad).to_lower().strip_edges()
	var want := device_name.to_lower().strip_edges()
	return n == want or (want != "" and n != "" and (n.contains(want) or want.contains(n)))


## Eerste echte gamepad (geen zender): een zender met gamepad-indeling geeft rommel-sticks
## (bijv. half gas), daardoor steeg de drone op zonder dat je iets deed.
func _first_gamepad() -> int:
	for pad in Input.get_connected_joypads():
		if is_calibrated() and _is_radio(pad):
			continue
		if Input.is_joy_known(pad):
			return pad
	return -1


func active_source() -> Source:
	if transmitter_connected():
		return Source.TRANSMITTER
	if _first_gamepad() >= 0:
		return Source.GAMEPAD
	return Source.KEYBOARD


func source_label() -> String:
	match active_source():
		Source.TRANSMITTER:
			return "Radio: %s" % device_name
		Source.GAMEPAD:
			return "Gamepad: %s" % Input.get_joy_name(_first_gamepad())
	if not Input.get_connected_joypads().is_empty():
		return "Keyboard  ·  radio found but not calibrated: go to RADIO"
	return "Keyboard"


## Leest de sticks. delta is nodig voor de toetsenbord-throttle (die oploopt).
func get_sticks(delta: float) -> Dictionary:
	if not override_sticks.is_empty():
		return {
			"throttle": float(override_sticks.get("throttle", 0.0)),
			"yaw": float(override_sticks.get("yaw", 0.0)),
			"pitch": float(override_sticks.get("pitch", 0.0)),
			"roll": float(override_sticks.get("roll", 0.0)),
		}
	if transmitter_connected():
		return {
			"throttle": read_channel("throttle"),
			"yaw": read_channel("yaw"),
			"pitch": read_channel("pitch"),
			"roll": read_channel("roll"),
		}
	var s := _keyboard_sticks(delta)
	var gp := _first_gamepad()
	if gp >= 0:
		var g := _gamepad_sticks(gp)
		# Gamepad wint als hij bewogen wordt, anders toetsenbord.
		if absf(g.yaw) + absf(g.pitch) + absf(g.roll) > 0.05 or g.throttle > 0.02:
			return g
	return s


## Automatisch middelpunt: bij het armen staan yaw/pitch/roll los in het midden. Wijkt de echte
## middenstand een klein beetje af van wat bij het kalibreren is opgeslagen (gimbals veren nooit
## precies terug), dan nemen we de huidige stand als nieuw midden. Bij een grote afwijking
## (je houdt de stick bewust vast) doen we niets. Geeft het aantal aangepaste kanalen terug.
func auto_center() -> int:
	if not override_sticks.is_empty() or not transmitter_connected():
		return 0
	# Let op: vroeger mat dit t.o.v. het *huidige* midden en werd het opgeslagen. Bij elke
	# (automatische) arm schoof het midden dan een stukje mee met je stick, en na veel resets
	# (Parkour!) liep het zo ver weg dat de drone vanzelf achterover ging draaien.
	# Nu: alleen een kleine correctie rond het gekalibreerde midden, en niet opgeslagen.
	var changed := 0
	for ch in ["yaw", "pitch", "roll"]:
		if not channels.has(ch):
			continue
		var c: Dictionary = channels[ch]
		var v: float = Input.get_joy_axis(device, int(c["axis"]))
		var cal: float = c.get("cal_center", c["center"])
		var span := maxf(float(c["max"]) - float(c["min"]), 0.001)
		var off := absf(v - cal) / span * 2.0  # in stick-eenheden (-1..1)
		if off < 0.04:
			c["center"] = v
			changed += 1
		else:
			c["center"] = cal  # stick werd vastgehouden: gewoon het gekalibreerde midden
	return changed


## Eén gekalibreerd kanaal uitlezen.
func read_channel(channel: String) -> float:
	var c: Dictionary = channels[channel]
	var v: float = Input.get_joy_axis(device, int(c["axis"]))
	var lo: float = c["min"]
	var hi: float = c["max"]
	var invert: bool = c["invert"]
	if channel == "throttle":
		var t := inverse_lerp(lo, hi, v) if not is_equal_approx(lo, hi) else 0.0
		if invert:
			t = 1.0 - t
		return clampf(t, 0.0, 1.0)
	var center: float = c["center"]
	var out := 0.0
	if v >= center:
		out = (v - center) / maxf(hi - center, 0.001)
	else:
		out = (v - center) / maxf(center - lo, 0.001)
	if invert:
		out = -out
	out = clampf(out, -1.0, 1.0)
	if absf(out) < deadzone:
		return 0.0
	# Deadzone eruit schalen zodat er geen sprong is.
	return signf(out) * (absf(out) - deadzone) / (1.0 - deadzone)


## Standard gamepads expose LB/L1 and RB/R1 as independent digital buttons.
func active_pad() -> int:
	if transmitter_connected():
		return device
	var gp := _first_gamepad()
	if gp >= 0:
		return gp
	var pads := Input.get_connected_joypads()
	return int(pads[0]) if not pads.is_empty() else -1


func bumper_pressed(left: bool, pad: int = -1) -> bool:
	var dev := active_pad() if pad < 0 else pad
	return dev >= 0 and dev in Input.get_connected_joypads() and Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER if left else JOY_BUTTON_RIGHT_SHOULDER)


## Also list raw buttons so USB RC transmitters with nonstandard AUX assignments can be identified.
func button_diagnostics(pad: int = -1) -> String:
	var dev := active_pad() if pad < 0 else pad
	if dev < 0 or dev not in Input.get_connected_joypads():
		return "No controller connected"
	var active := PackedStringArray()
	for i in JOY_BUTTON_MAX:
		if Input.is_joy_button_pressed(dev, i):
			active.append(str(i))
	return "LB/L1 %s  ·  RB/R1 %s  ·  Buttons: %s" % ["ON" if bumper_pressed(true, dev) else "–", "ON" if bumper_pressed(false, dev) else "–", ", ".join(active) if not active.is_empty() else "–"]


func reset_pressed(bumper: bool = true) -> bool:
	if Input.is_physical_key_pressed(KEY_R):
		return true
	if transmitter_connected() and reset_button >= 0:
		return Input.is_joy_button_pressed(device, reset_button)
	for pad in Input.get_connected_joypads():
		if pad != device and Input.is_joy_button_pressed(pad, JOY_BUTTON_Y):
			return true
	return false


## RESET-schakelaar op de zender of RB/R1: meteen terug naar het begin (geen turtle).
func reset_switch_pressed(bumper: bool = true) -> bool:
	return aux_active(reset_input) or (bumper and bumper_pressed(false))


## Menu klikken: LB/L1 of de ingeleerde CLICK-knop/schakelaar.
func menu_click_pressed() -> bool:
	return bumper_pressed(true) or aux_active(click_input)


## Menu terug: RB/R1, de ingeleerde BACK-knop, of (als die er niet is) de RESET-schakelaar.
func menu_back_pressed() -> bool:
	return bumper_pressed(false) or aux_active(back_input if not back_input.is_empty() else reset_input)


## Welk apparaat de AUX-schakelaars levert: de zender als die er is, anders de eerste gamepad.
func aux_device() -> int:
	return active_pad()


## Staat een ingeleerde schakelaar/knop "aan"?
func aux_active(cfg: Dictionary) -> bool:
	var dev := aux_device()
	if cfg.is_empty() or dev < 0:
		return false
	if String(cfg.kind) == "button":
		return Input.is_joy_button_pressed(dev, int(cfg.index))
	var v := Input.get_joy_axis(dev, int(cfg.axis))
	return absf(v - float(cfg.on)) < absf(v - float(cfg.off))


## ARM-schakelaar als stand (-1 = geen schakelaar-as ingesteld, 0 = uit, 1 = aan).
func arm_switch_state() -> int:
	if arm_input.is_empty() or String(arm_input.kind) != "axis" or aux_device() < 0:
		return -1
	return 1 if aux_active(arm_input) else 0


## Arm als drukknop (wisselt bij elke druk): LB/L1 of een ingeleerde knop.
func arm_button_pressed(bumper: bool = true) -> bool:
	if not arm_input.is_empty() and String(arm_input.kind) == "button":
		return aux_active(arm_input)
	return bumper and bumper_pressed(true)


## Momentopname van alle assen en knoppen, om een schakelaar in te leren.
func aux_snapshot(dev: int) -> Dictionary:
	var axes: Array[float] = []
	for i in 8:
		axes.append(Input.get_joy_axis(dev, i))
	var buttons: Array[bool] = []
	for i in JOY_BUTTON_MAX:
		buttons.append(Input.is_joy_button_pressed(dev, i))
	return {axes = axes, buttons = buttons}


## Vergelijk met een eerdere momentopname: welke knop of (niet-stick) as is omgezet?
func aux_learn(before: Dictionary, dev: int) -> Dictionary:
	for i in JOY_BUTTON_MAX:
		if Input.is_joy_button_pressed(dev, i) and not before.buttons[i]:
			return {kind = "button", index = i}
	var used := []
	if dev == device:
		for ch in channels:
			used.append(int(channels[ch]["axis"]))
	for i in 8:
		if i in used:
			continue
		var v := Input.get_joy_axis(dev, i)
		if absf(v - float(before.axes[i])) > 0.6:
			return {kind = "axis", axis = i, on = v, off = float(before.axes[i])}
	return {}


func aux_label(cfg: Dictionary) -> String:
	if cfg.is_empty():
		return "not set"
	return ("button %d" % int(cfg.index)) if String(cfg.kind) == "button" else ("switch on axis %d" % int(cfg.axis))


func set_calibration(dev: int, new_channels: Dictionary) -> void:
	device = dev
	device_name = Input.get_joy_name(dev)
	device_guid = Input.get_joy_guid(dev)
	channels = new_channels
	# Het gekalibreerde midden apart bewaren: auto_center mag daar maar een klein stukje van afwijken
	for ch: String in channels:
		var c: Dictionary = channels[ch]
		if c.has("center"):
			c["cal_center"] = c["center"]
	save()


func clear_calibration() -> void:
	device = -1
	device_name = ""
	device_guid = ""
	channels = {}
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("device", "name", device_name)
	cfg.set_value("device", "guid", device_guid)
	cfg.set_value("device", "index", device)
	cfg.set_value("device", "deadzone", deadzone)
	cfg.set_value("device", "reset_button", reset_button)
	cfg.set_value("device", "arm_input", arm_input)
	cfg.set_value("device", "reset_input", reset_input)
	cfg.set_value("device", "click_input", click_input)
	cfg.set_value("device", "back_input", back_input)
	for ch in channels:
		cfg.set_value("channels", ch, channels[ch])
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	device_name = cfg.get_value("device", "name", "")
	device_guid = cfg.get_value("device", "guid", "")
	device = cfg.get_value("device", "index", -1)
	deadzone = maxf(0.05, float(cfg.get_value("device", "deadzone", 0.05)))
	reset_button = cfg.get_value("device", "reset_button", -1)
	arm_input = {}  # arm-knop bestaat niet meer
	reset_input = cfg.get_value("device", "reset_input", {})
	click_input = cfg.get_value("device", "click_input", {})
	back_input = cfg.get_value("device", "back_input", {})
	channels = {}
	if cfg.has_section("channels"):
		for ch in cfg.get_section_keys("channels"):
			channels[ch] = cfg.get_value("channels", ch)
	_resolve_device()


## Joystick-nummers kunnen veranderen; zoek de zender op naam terug.
func _resolve_device() -> void:
	if device_name == "":
		return
	var pads := Input.get_connected_joypads()
	for pad in pads:
		if device_guid != "" and Input.get_joy_guid(pad) == device_guid:
			device = pad
			return
	for pad in pads:
		if Input.get_joy_name(pad) == device_name:
			device = pad
			_remember_guid(pad)
			return
	for pad in pads:
		if _is_radio(pad):
			device = pad
			_remember_guid(pad)
			return
	# Naam helemaal anders, maar er hangt precies één onbekend apparaat (geen gamepad) aan:
	# dat is vrijwel zeker de zender.
	var unknown := pads.filter(func(p: int) -> bool: return not Input.is_joy_known(p))
	if unknown.size() == 1:
		device = int(unknown[0])
		device_name = Input.get_joy_name(device)
		_remember_guid(device)


func _remember_guid(pad: int) -> void:
	var g := Input.get_joy_guid(pad)
	if g != "" and g != device_guid:
		device_guid = g
		save()


func _on_joy_connection_changed(_dev: int, _connected: bool) -> void:
	_resolve_device()


func _keyboard_sticks(delta: float) -> Dictionary:
	# W/S: throttle omhoog/omlaag (blijft staan), Shift = vol gas, X = gas dicht
	if Input.is_physical_key_pressed(KEY_W):
		_kb_throttle += delta * 0.8
	if Input.is_physical_key_pressed(KEY_S):
		_kb_throttle -= delta * 0.8
	if Input.is_physical_key_pressed(KEY_X):
		_kb_throttle = 0.0
	_kb_throttle = clampf(_kb_throttle, 0.0, 1.0)
	var thr := 1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else _kb_throttle
	return {
		"throttle": thr,
		"yaw": _axis(KEY_A, KEY_D),
		"pitch": _axis(KEY_DOWN, KEY_UP),
		"roll": _axis(KEY_LEFT, KEY_RIGHT),
	}


func _axis(neg: Key, pos: Key) -> float:
	return (1.0 if Input.is_physical_key_pressed(pos) else 0.0) \
		- (1.0 if Input.is_physical_key_pressed(neg) else 0.0)


func _gamepad_sticks(pad: int) -> Dictionary:
	var dz := 0.08
	return {
		"throttle": clampf((1.0 - Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)) * 0.5, 0.0, 1.0),
		"yaw": _dz(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), dz),
		"pitch": _dz(-Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y), dz),
		"roll": _dz(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), dz),
	}


func _dz(v: float, dz: float) -> float:
	if absf(v) < dz:
		return 0.0
	return signf(v) * (absf(v) - dz) / (1.0 - dz)
