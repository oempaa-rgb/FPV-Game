class_name TrickDetector
extends Node
## Herkent tricks uit de bewegingen van de drone en meldt ze aan het ComboSystem.
##
## Rotatie-tricks: we tellen per lokale as hoeveel de drone gedraaid heeft.
## Een volle omwenteling (met wat speling) = trick. Als een as een tijdje stilstaat,
## begint de telling voor die as opnieuw.

const FULL_TURN := TAU * 0.85
const IDLE_RATE := 1.5  # rad/s; langzamer dan dit telt als "stilstaan"
const IDLE_RESET := 0.6  # s stilstaan voordat de telling vervalt

const POINTS := {
	"Front Flip": 250,
	"Back Flip": 250,
	"Power Loop": 650,
	"Roll": 200,
	"Barrel Roll": 350,
	"360 Yaw": 300,
	"Corkscrew": 500,
}

var drone: Drone
var combo: ComboSystem

var _acc := Vector3.ZERO
var _idle := Vector3.ZERO
var _flip_time: float = 0.0
var _flip_throttle: float = 0.0
var _last_trick_time: Dictionary = {}  # as -> tijdstip
var _time: float = 0.0


func setup(d: Drone, c: ComboSystem) -> void:
	drone = d
	combo = c


func reset() -> void:
	_acc = Vector3.ZERO
	_idle = Vector3.ZERO
	_flip_time = 0.0
	_flip_throttle = 0.0


func _physics_process(dt: float) -> void:
	if drone == null or not drone.armed:
		return
	_time += dt
	var basis := drone.global_transform.basis
	var w_local := basis.transposed() * drone.angular_velocity
	_acc += w_local * dt

	for axis in 3:
		if absf(w_local[axis]) < IDLE_RATE:
			_idle[axis] += dt
			if _idle[axis] > IDLE_RESET:
				_acc[axis] = 0.0
		else:
			_idle[axis] = 0.0

	# Gegevens over de lopende flip (voor power loop-herkenning).
	if absf(_acc.x) > 0.5:
		_flip_time += dt
		_flip_throttle += float(drone.sticks["throttle"]) * dt
	else:
		_flip_time = 0.0
		_flip_throttle = 0.0

	var spd := drone.speed()
	var fast := spd > drone.build.size_m() * 60.0

	# Pitch-as (X): negatief = neus omlaag = front flip.
	if _acc.x <= -FULL_TURN:
		_acc.x += TAU
		_award("Front Flip", 0)
	elif _acc.x >= FULL_TURN:
		_acc.x -= TAU
		var avg_thr := _flip_throttle / maxf(_flip_time, 0.001)
		if _flip_time > 0.8 and avg_thr > 0.4:
			_award("Power Loop", 0)
		else:
			_award("Back Flip", 0)
		_flip_time = 0.0
		_flip_throttle = 0.0

	# Roll-as (Z): positief = linksom.
	if absf(_acc.z) >= FULL_TURN:
		_acc.z -= signf(_acc.z) * TAU
		_award("Barrel Roll" if fast else "Roll", 2)

	# Yaw-as (Y).
	if absf(_acc.y) >= FULL_TURN:
		_acc.y -= signf(_acc.y) * TAU
		_award("360 Yaw", 1)

	_continuous_tricks(dt, spd)


func _award(trick: String, axis: int) -> void:
	combo.add_trick(trick, POINTS[trick])
	_last_trick_time[axis] = _time
	# Flip + roll vlak na elkaar = corkscrew-bonus.
	var other := 2 if axis == 0 else 0
	if axis in [0, 2] and _time - float(_last_trick_time.get(other, -10.0)) < 0.35:
		combo.add_trick("Corkscrew", POINTS["Corkscrew"])
		_last_trick_time.erase(other)


func _continuous_tricks(dt: float, spd: float) -> void:
	var s := drone.build.size_m()
	var up := drone.global_transform.basis.y
	# Ondersteboven vliegen met snelheid.
	if up.y < -0.6 and spd > s * 25.0 and not drone.touching:
		combo.add_continuous("Inverted", 90.0 * dt)

	# Proximity: rakelings langs muren, vloer of plafond.
	if spd < s * 40.0 or drone.touching:
		return
	var prox := clampf(s * 5.0, 0.35, 2.0)
	var space := drone.get_world_3d().direct_space_state
	var origin := drone.global_position
	var basis := drone.global_transform.basis
	var dirs := {
		"Ground Skim": Vector3.DOWN,
		"Ceiling Rub": Vector3.UP,
		"Wall Ride": basis.x,
		"Wall Ride ": -basis.x,
	}
	var best := INF
	var best_label := ""
	for label: String in dirs:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dirs[label] * prox)
		q.exclude = [drone.get_rid()]
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var d := origin.distance_to(hit.position)
			if d < best:
				best = d
				best_label = label.strip_edges()
	if best_label != "":
		var closeness := 1.0 - best / prox
		combo.add_continuous(best_label, (100.0 + 250.0 * closeness) * dt)
