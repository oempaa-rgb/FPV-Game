class_name DroneBuild
extends RefCounted
## Een complete drone: één onderdeel per slot. Rekent de vliegeigenschappen uit.

const GRAVITY := 9.81

var parts: Dictionary = {}  # slot -> DronePart
## Eigen uiterlijk uit de garage: frame, props, motors, led -> html-kleur ("" of ontbreekt = standaard).
## cam_tilt (graden) = stand van de camera op het model. Alleen visueel, geen invloed op de stats.
var livery: Dictionary = {}


static func from_ids(ids: Dictionary) -> DroneBuild:
	var b := DroneBuild.new()
	for slot in ids:
		var p := PartsCatalog.get_part(ids[slot])
		if p != null:
			b.parts[slot] = p
	return b


func part(slot: String) -> DronePart:
	return parts.get(slot)


## Gekozen kleur voor een deel van de drone, of doorzichtig (a = 0) als je de standaard hebt.
func livery_color(key: String) -> Color:
	var v: Variant = livery.get(key, "")
	if v is String and v != "":
		return Color.from_string(v, Color(0, 0, 0, 0))
	return Color(0, 0, 0, 0)


## Lege string = alles in orde, anders een foutmelding (in het Nederlands).
func validate() -> String:
	for slot in DronePart.SLOTS:
		if not parts.has(slot):
			return "No %s selected." % DronePart.SLOT_LABELS[slot].to_lower()
	var frame := part("frame")
	for slot in ["motors", "props"]:
		var p := part(slot)
		if p.size_class != frame.size_class:
			return "%s (%s) doesn't fit this frame (%s)." % [p.display_name, p.size_label(), frame.size_label()]
	if part("battery").cells > part("motors").max_cells:
		return "%s is too heavy for these motors (max %dS)." % [part("battery").display_name, part("motors").max_cells]
	if twr() < 1.3:
		return "Too heavy: thrust/weight is only %.1f. It barely gets off the ground." % twr()
	return ""


func is_valid() -> bool:
	return validate() == ""


func mass_kg() -> float:
	var g := 0.0
	for p: DronePart in parts.values():
		g += p.mass_g
	return g / 1000.0


## Spanning ten opzichte van wat de motoren verwachten (meer cellen = meer thrust).
func voltage_factor() -> float:
	return clampf(float(part("battery").cells) / float(part("motors").rated_cells), 0.4, 1.3)


func max_thrust_n() -> float:
	return 4.0 * part("motors").thrust_g * part("props").thrust_mult * voltage_factor() * GRAVITY / 1000.0


func twr() -> float:
	return max_thrust_n() / (mass_kg() * GRAVITY)


func drag() -> float:
	return part("frame").drag


## Hoe snel de motoren op throttle reageren (1/s).
func motor_response() -> float:
	# Arcade: motoren spoelen veel sneller op dan echt, voor een "poppy" gevoel.
	return part("motors").response * part("props").response_mult * 2.2


## Hoe strak de drone de gevraagde draaisnelheid volgt (1/s).
## Meer thrust per gewicht en grip = strakker.
func angular_response() -> float:
	return clampf(18.0 + 4.0 * twr(), 22.0, 70.0) * part("props").grip


func crash_speed() -> float:
	return part("frame").crash_speed


func size_m() -> float:
	return part("frame").size_m


func max_amps() -> float:
	return 4.0 * part("motors").amps * part("props").thrust_mult


func battery_mah() -> float:
	return part("battery").mah


## Geschatte vliegtijd in seconden bij zweven.
func est_flight_time_s() -> float:
	var hover_out := pow(1.0 / maxf(twr(), 1.01), 1.0 / Drone.THRUST_EXPO)
	var amps := max_amps() * pow(hover_out, Drone.THRUST_EXPO) + 0.3
	return battery_mah() / amps * 3.6


func camera_fov() -> float:
	return part("camera").fov


func camera_tilt() -> float:
	return part("camera").tilt


func tier() -> int:
	return part("frame").tier


## Betaflight "Actual rates": stick (-1..1) -> draaisnelheid in graden/s.
static func actual_rate(stick: float, center: float, max_rate: float, expo: float) -> float:
	var a := absf(stick)
	var expof := a * (pow(stick, 5.0) * expo + stick * (1.0 - expo))
	var stick_movement := maxf(0.0, max_rate - center)
	return stick * center + stick_movement * expof
