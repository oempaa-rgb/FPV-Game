class_name PunchDash
extends Node
## Dash voor de races: gas vol → dicht → weer vol binnen ~0,6 s (net als in survival)
## geeft een korte snelheidsboost in de vliegrichting. Cooldown 2,5 s.

const PUNCH_HI := 0.8
const PUNCH_LO := 0.25
const PUNCH_WINDOW := 0.6
const DASH_TIME := 0.5
const DASH_CD := 2.5

var session: FlightSession
var s := 1.0
var dash_t := 0.0
var dash_cd := 0.0
var _state := 0
var _hi_t := 99.0
var _t := 0.0
var _dir := Vector3.FORWARD
var _speed := 0.0
var _ready_shown := true


func setup(fs: FlightSession) -> void:
	session = fs
	s = float(fs.level_def.get("scale", 1.0))


func _physics_process(dt: float) -> void:
	var d := session.drone
	if d == null or not d.armed or session.done:
		return
	dash_cd = maxf(0.0, dash_cd - dt)
	if dash_cd <= 0.0 and not _ready_shown:
		_ready_shown = true
		Sound.play("click", 1.6, -12.0)
	var thr := float(d.sticks.get("throttle", 0.0))
	_t += dt
	match _state:
		0:
			if thr > PUNCH_HI:
				_state = 1
				_hi_t = 0.0
		1:
			if thr > PUNCH_HI:
				_hi_t = 0.0
			else:
				_hi_t += dt
				if thr < PUNCH_LO and _hi_t < PUNCH_WINDOW:
					_state = 2
					_t = 0.0
				elif _hi_t >= PUNCH_WINDOW:
					_state = 0
		2:
			if thr > PUNCH_HI:
				_state = 1
				_hi_t = 0.0
				if dash_cd <= 0.0:
					_dash()
			elif _t > PUNCH_WINDOW * 2.5 or (_t > PUNCH_WINDOW and thr > PUNCH_LO):
				_state = 0
	if dash_t > 0.0:
		dash_t -= dt
		var fwd := d.linear_velocity
		if fwd.length() < 1.0 * s:
			fwd = _dir
		fwd = fwd.normalized()
		var along := d.linear_velocity.dot(fwd)
		if along < _speed:
			d.linear_velocity += fwd * minf(_speed - along, _speed * 4.0 * dt)


func _dash() -> void:
	dash_cd = DASH_CD
	dash_t = DASH_TIME
	_ready_shown = false
	var d := session.drone
	_dir = -d.camera.global_basis.z
	_speed = d.linear_velocity.length() * 1.4 + 4.0 * s
	session.hud.add_feed("DASH")
	Sound.play("launch", 1.6, -5.0)
