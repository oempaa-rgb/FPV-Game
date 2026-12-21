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
	"Split-S": 450,
	"Reverse Split-S": 500,
	"Matty Flip": 550,
	"Juicy Flick": 350,
	"Rubik's Cube": 700,
	"Trippy Spin": 600,
	"Dive": 400,
}
const HALF_TURN := PI * 0.85
const QUARTER_TURN := PI * 0.5 * 0.8

var drone: Drone
var combo: ComboSystem
var allow_trippy_spin := true

var _acc := Vector3.ZERO
var _idle := Vector3.ZERO
var _flip_time: float = 0.0
var _flip_throttle: float = 0.0
var _last_trick_time: Dictionary = {}  # as -> tijdstip
var _time: float = 0.0
## Halve en kwart slagen per as, voor samengestelde tricks.
var _half := Vector3.ZERO
var _quarter := Vector3.ZERO
var _halves: Array = []  # [{t, axis, sign, fwd}]
var _quarters: Array = []  # [{t, axis}]
var _pitch_start_vel := Vector3.ZERO
var _matty: Dictionary = {}  # lopende Matty Flip-kandidaat
var _dive_time: float = 0.0
# Trippy Spin: yaw die je ondersteboven draait telt apart (ruimer dan een volle 360 op je kop)
var _inv_yaw := 0.0
var _upright_t := 0.0
var _dive_start_y: float = 0.0


func setup(d: Drone, c: ComboSystem) -> void:
	drone = d
	combo = c


func reset() -> void:
	_acc = Vector3.ZERO
	_idle = Vector3.ZERO
	_flip_time = 0.0
	_flip_throttle = 0.0
	_half = Vector3.ZERO
	_quarter = Vector3.ZERO
	_halves.clear()
	_quarters.clear()
	_matty = {}
	_dive_time = 0.0
	_inv_yaw = 0.0


func _physics_process(dt: float) -> void:
	if drone == null or not drone.armed:
		return
	_time += dt
	var basis := drone.global_transform.basis
	var w_local := basis.transposed() * drone.angular_velocity
	_acc += w_local * dt

	_half += w_local * dt
	_quarter += w_local * dt
	for axis in 3:
		if absf(w_local[axis]) < IDLE_RATE:
			_idle[axis] += dt
			if _idle[axis] > IDLE_RESET:
				_acc[axis] = 0.0
				_half[axis] = 0.0
			if _idle[axis] > 0.15:
				_quarter[axis] = 0.0
		else:
			_idle[axis] = 0.0
		if absf(_half[axis]) >= HALF_TURN:
			var sg := signf(_half[axis])
			_half[axis] -= sg * PI
			_on_half(axis, sg, basis)
		if absf(_quarter[axis]) >= QUARTER_TURN:
			_quarter[axis] -= signf(_quarter[axis]) * PI * 0.5
			_on_quarter(axis)
	if _idle.x > 0.05:
		_pitch_start_vel = drone.linear_velocity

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

	# Trippy Spin: ongeveer driekwart slag yaw terwijl je (grotendeels) ondersteboven hangt.
	# Even half omrollen of een trage spin breekt hem niet meteen af.
	if basis.y.y < -0.2:
		_upright_t = 0.0
		_inv_yaw += w_local.y * dt
	else:
		_upright_t += dt
		if _upright_t > 0.45:
			_inv_yaw = 0.0
	if absf(_inv_yaw) >= TAU * 0.7:
		_inv_yaw = 0.0
		_acc.y = 0.0
		_give("Trippy Spin")

	# Yaw-as (Y).
	if absf(_acc.y) >= FULL_TURN:
		_acc.y -= signf(_acc.y) * TAU
		if basis.y.y < -0.2:
			_give("Trippy Spin")
		else:
			_award("360 Yaw", 1)

	_check_matty(w_local)
	_check_dive(dt, basis)
	_continuous_tricks(dt, spd)


func _give(trick: String) -> void:
	if trick == "Trippy Spin" and not allow_trippy_spin:
		return
	combo.add_trick(trick, POINTS[trick])


func _award(trick: String, axis: int) -> void:
	if trick in ["Back Flip", "Power Loop"]:
		_matty = {}  # was een volledige flip, geen Matty
	combo.add_trick(trick, POINTS[trick])
	_last_trick_time[axis] = _time
	# Flip + roll vlak na elkaar = corkscrew-bonus.
	var other := 2 if axis == 0 else 0
	if axis in [0, 2] and _time - float(_last_trick_time.get(other, -10.0)) < 0.35:
		combo.add_trick("Corkscrew", POINTS["Corkscrew"])
		_last_trick_time.erase(other)


## Halve slag op een as. Hier zitten Split-S, Juicy Flick en het begin van de Matty Flip.
func _on_half(axis: int, sg: float, basis: Basis) -> void:
	var fwd := -basis.z
	var fwd_h := Vector3(fwd.x, 0, fwd.z)
	var ev := {t = _time, axis = axis, sign = sg, fwd = fwd_h, y = drone.global_position.y}
	_halves = _halves.filter(func(e: Dictionary) -> bool: return _time - float(e.t) < 1.5)
	# Juicy Flick: halve roll heen en meteen weer terug.
	if axis == 2:
		for e: Dictionary in _halves:
			if int(e.axis) == 2 and float(e.sign) == -sg and _time - float(e.t) < 0.9:
				_give("Juicy Flick")
				_halves.clear()
				return
	# Reverse Split-S: halve loop omhoog (op je kop, andere kant op) en dan een halve roll: hoger uit.
	if axis == 2:
		for e: Dictionary in _halves:
			if int(e.axis) == 0 and float(e.sign) > 0.0 and _time - float(e.t) < 1.3:
				var up_now := basis.y.y > 0.3
				var hv := Vector3(drone.linear_velocity.x, 0, drone.linear_velocity.z)
				if up_now and hv.length() > drone.build.size_m() * 6.0:
					_give("Reverse Split-S")
					_halves.clear()
					return
	# Pitch naar achteren (neus omhoog) = +X.
	if axis == 0 and sg > 0.0:
		var prev_roll: Dictionary = {}
		for e: Dictionary in _halves:
			if int(e.axis) == 2 and _time - float(e.t) < 1.3:
				prev_roll = e
		if not prev_roll.is_empty():
			# Split-S: halve roll naar ondersteboven, dan halve flip naar achteren: andere kant op, lager.
			var before: Vector3 = prev_roll.fwd
			if before.length() > 0.2 and fwd_h.length() > 0.2 and before.normalized().dot(fwd_h.normalized()) < -0.3 \
					and drone.global_position.y < float(prev_roll.y):
				_give("Split-S")
				_halves.clear()
				return
		else:
			var v0 := Vector3(_pitch_start_vel.x, 0, _pitch_start_vel.z)
			if v0.length() > drone.build.size_m() * 12.0:
				_matty = {t = _time, dir = v0.normalized()}
	_halves.append(ev)


## Matty Flip: halve backflip vanuit vooruit vliegen, de flip stoppen terwijl je op je kop
## hangt en dan een gasstoot: je schiet ondersteboven omlaag (langs de achterkant van een obstakel).
func _check_matty(w_local: Vector3) -> void:
	if _matty.is_empty():
		return
	if _time - float(_matty.t) > 1.4:
		_matty = {}
		return
	var inverted := drone.global_transform.basis.y.y < -0.5
	var punching := float(drone.sticks["throttle"]) > 0.5
	var diving := drone.linear_velocity.y < -drone.build.size_m() * 25.0
	if absf(w_local.x) < IDLE_RATE * 1.5 and inverted and punching and diving:
		_give("Matty Flip")
		_matty = {}


## Kwart slag: drie snelle kwartslagen op drie verschillende assen = Rubik's Cube.
func _on_quarter(axis: int) -> void:
	_quarters.append({t = _time, axis = axis})
	_quarters = _quarters.filter(func(e: Dictionary) -> bool: return _time - float(e.t) < 1.6)
	if _quarters.size() >= 3:
		var last := _quarters.slice(-3)
		var axes := {}
		for e: Dictionary in last:
			axes[int(e.axis)] = true
		if axes.size() == 3:
			_give("Rubik's Cube")
			_quarters.clear()


## Dive: met de neus recht naar beneden flink zakken en daarna weer optrekken.
func _check_dive(dt: float, basis: Basis) -> void:
	var fwd_y := -basis.z.y
	var s := drone.build.size_m()
	if fwd_y < -0.7 and drone.linear_velocity.y < -s * 20.0 and not drone.touching:
		if _dive_time == 0.0:
			_dive_start_y = drone.global_position.y
		_dive_time += dt
	elif _dive_time > 0.0 and fwd_y > -0.35:
		if _dive_time > 0.3 and _dive_start_y - drone.global_position.y > s * 18.0 and not drone.touching:
			_give("Dive")
		_dive_time = 0.0
	elif _dive_time > 0.0 and drone.touching:
		_dive_time = 0.0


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
