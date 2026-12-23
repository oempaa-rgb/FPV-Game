extends RefCounted
## Experimental acro model. SI units: seconds, metres, Newtons, radians.
## The motor/prop coefficients are starting estimates, NOT measured thrust-stand data.
## Godot integrates the rigid body; this script never sets its attitude or angular velocity.

const IDLE := 0.005 # normalized thrust, when armed
const YAW_COLLECTIVE_MARGIN := 0.12
const SPIN := [1.0, -1.0, -1.0, 1.0] # alternating diagonal pairs
var _arms: Array[Vector3] = []
var _ax := 0.023
var _az := 0.023
var _yaw_lever := 0.002
var _tau_up := 0.025
var _tau_down := 0.034
var _rpm := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _integral := Vector3.ZERO
var _setpoint := Vector3.ZERO
var _last_gyro := Vector3.ZERO
var _gyro_accel := Vector3.ZERO
var _was_saturated := false
var _initialized := false

var mean_speed := 0.0
var current_amps := 0.0
var voltage_ratio := 1.0
var net_force := Vector3.ZERO
## Raakt de drone iets (muur, vloer)? De regeling blijft dan gewoon werken, zoals bij een
## echte drone, maar de I-term loopt niet op (anders schiet hij na het loskomen weg).
var contact := false


func configure(b: DroneBuild) -> void:
	var tier := clampi(b.tier() - 1, 0, 3)
	var wheelbase := float([0.065, 0.075, 0.14, 0.215][tier])
	var diameter := float([0.031, 0.040, 0.0762, 0.127][tier])
	_ax = wheelbase / (2.0 * sqrt(2.0))
	_az = _ax
	if b.part("frame").id == "frame_5in_race":
		_ax *= 0.9
		_az *= 1.1
	_arms.assign([Vector3(-_ax, 0.0, -_az), Vector3(_ax, 0.0, -_az),
		Vector3(-_ax, 0.0, _az), Vector3(_ax, 0.0, _az)])
	# Q/T ratio has dimensions of length. Approximate until measured prop data is available.
	_yaw_lever = diameter * 0.085
	var nominal_response := float([14.0, 17.0, 22.0, 30.0][tier])
	_tau_up = clampf(float([0.025, 0.028, 0.034, 0.045][tier]) * nominal_response
		/ maxf(1.0, b.part("motors").response * b.part("props").response_mult), 0.012, 0.070)
	_tau_down = _tau_up * 1.35
	reset()


func reset() -> void:
	_rpm.fill(0.0)
	mean_speed = 0.0
	current_amps = 0.0
	voltage_ratio = 1.0
	net_force = Vector3.ZERO
	_reset_controller()


func _reset_controller() -> void:
	_integral = Vector3.ZERO
	_setpoint = Vector3.ZERO
	_last_gyro = Vector3.ZERO
	_gyro_accel = Vector3.ZERO
	_was_saturated = false
	_initialized = false


## Airmode-style desaturation: fit pitch/roll first, shift collective if necessary,
## then fit as much yaw as possible without undoing pitch/roll. All inputs are in
## normalized thrust units (not linear motor PWM). Result [4] = saturation flag.
static func mix(collective: float, pitch: float, roll: float, yaw: float) -> PackedFloat32Array:
	var rp := PackedFloat32Array([pitch - roll, pitch + roll, -pitch - roll, -pitch + roll])
	var rp_min := minf(minf(rp[0], rp[1]), minf(rp[2], rp[3]))
	var rp_max := maxf(maxf(rp[0], rp[1]), maxf(rp[2], rp[3]))
	var scale_rp := minf(1.0, (1.0 - IDLE - 0.00001) / maxf(0.000001, rp_max - rp_min))
	for i in 4:
		rp[i] *= scale_rp
	rp_min *= scale_rp
	rp_max *= scale_rp
	var base := clampf(collective, IDLE - rp_min, 1.0 - rp_max)
	# Search feasible yaw authority. Collective may move slightly to retain yaw at idle.
	var low := 0.0
	var high := 1.0
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var shift := base
	for iteration in 10:
		var a := 1.0 if iteration == 0 else (low + high) * 0.5
		var lo := maxf(IDLE, base - YAW_COLLECTIVE_MARGIN)
		var hi := minf(1.0, base + YAW_COLLECTIVE_MARGIN)
		for i in 4:
			var diff := rp[i] + float(SPIN[i]) * yaw * a
			lo = maxf(lo, IDLE - diff)
			hi = minf(hi, 1.0 - diff)
		if lo <= hi:
			low = a
			shift = clampf(base, lo, hi)
			if a == 1.0:
				break
		else:
			high = a
	for i in 4:
		out[i] = clampf(shift + rp[i] + float(SPIN[i]) * yaw * low, IDLE, 1.0)
	out[4] = 1.0 if scale_rp < 0.999 or low < 0.999 or absf(shift - collective) > 0.001 else 0.0
	return out


func step(state: PhysicsDirectBodyState3D, throttle: float, rates: Vector3,
		armed: bool, suppress_control: bool, charge: float, max_thrust: float,
		drag: float, max_amps: float, body_mass: float) -> void:
	var dt := state.step
	var basis := state.transform.basis.orthonormalized()
	var gyro := basis.transposed() * state.angular_velocity
	var load_fraction := 0.0
	for i in 4:
		load_fraction += pow(_rpm[i], 3.0) * 0.25
	# Simple Thevenin-like voltage proxy; current demand causes instant sag and recovery.
	# Force scales with squared rotor speed and approximately squared voltage.
	voltage_ratio = clampf(0.80 + 0.20 * sqrt(clampf(charge, 0.0, 1.0))
		- 0.10 * load_fraction, 0.60, 1.0)
	var max_motor_force := maxf(0.001, max_thrust * voltage_ratio * voltage_ratio * 0.25)
	var collective := pow(clampf(throttle, 0.0, 1.0), 1.55)
	var commands := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	if armed and not suppress_control:
		if not _initialized:
			_last_gyro = gyro
			_setpoint = rates
			_initialized = true
		var previous := _setpoint
		_setpoint = _setpoint.lerp(rates, 1.0 - exp(-dt / 0.008))
		var ff := (_setpoint - previous) / dt
		_gyro_accel = _gyro_accel.lerp((gyro - _last_gyro) / dt, 1.0 - exp(-dt / 0.018))
		_last_gyro = gyro
		var error := _setpoint - gyro
		if not _was_saturated and not contact:
			_integral += error * dt
			_integral = _integral.clamp(Vector3(-2.0, -2.0, -2.0), Vector3(2.0, 2.0, 2.0))
		else:
			_integral *= exp(-dt * 3.0)
		# Dimensional gains, not Betaflight PID numbers. Filtered derivative on gyro and
		# setpoint feedforward, with bounded acceleration demand.
		var accel := error * Vector3(18.0, 12.0, 18.0) + _integral * 3.0 + ff * 0.12 - _gyro_accel * 0.10
		accel = accel.clamp(Vector3(-650.0, -450.0, -650.0), Vector3(650.0, 450.0, 650.0))
		# The current symmetric collision box has body-aligned principal inertia axes.
		# Use Jolt's actual inertia, including changes in body mass.
		var inv := state.inverse_inertia
		var inertia := Vector3(1.0 / maxf(inv.x, 0.000001), 1.0 / maxf(inv.y, 0.000001),
			1.0 / maxf(inv.z, 0.000001))
		var torque := accel * inertia
		# r × F for local +Y thrust: torque.x = -z*F, torque.z = x*F.
		commands = mix(collective, torque.x / (4.0 * _az * max_motor_force),
			torque.z / (4.0 * _ax * max_motor_force), torque.y / (4.0 * _yaw_lever * max_motor_force))
		_was_saturated = commands[4] > 0.5
	else:
		_reset_controller()
		for i in 4:
			commands[i] = maxf(IDLE, collective) if armed else 0.0

	net_force = Vector3.ZERO
	mean_speed = 0.0
	current_amps = 0.3 if armed else 0.0
	var yaw_torque := 0.0
	for i in 4:
		var target := sqrt(commands[i])
		var tau := _tau_up if target > _rpm[i] else _tau_down
		_rpm[i] += (target - _rpm[i]) * (1.0 - exp(-dt / tau))
		var force := basis.y * (_rpm[i] * _rpm[i] * max_motor_force)
		# World-oriented offset from the body origin, not a world-space position.
		state.apply_force(force, basis * _arms[i])
		net_force += force
		yaw_torque += float(SPIN[i]) * force.length() * _yaw_lever
		mean_speed += _rpm[i] * 0.25
		current_amps += max_amps * pow(_rpm[i], 3.0) * 0.25
	state.apply_torque(basis.y * yaw_torque)

	# Body-relative drag: different frontal/side/vertical areas + linear rotor drag.
	# Still-air approximation; every component dissipates energy.
	var local_v := basis.transposed() * state.linear_velocity
	var local_drag := -local_v * local_v.length() * drag * Vector3(1.0, 1.35, 0.72)
	local_drag -= Vector3(local_v.x, 0.0, local_v.z) * body_mass * 0.55 * mean_speed
	var world_drag := basis * local_drag
	state.apply_central_force(world_drag)
	net_force += world_drag
