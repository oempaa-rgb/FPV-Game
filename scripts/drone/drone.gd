class_name Drone
extends RigidBody3D
## FPV-drone in acro (rate) mode.
##
## - Sticks bepalen de draaisnelheid (Betaflight actual rates), niet de hoek.
## - Er is geen auto-level: loslaten = blijven hangen in de huidige stand.
## - Throttle stuurt de motoren met vertraging (spool-up), thrust langs de lokale Y-as.
## - Batterij raakt leeg en de spanning zakt in (minder thrust).
## - Crash recovery: na een harde klap zet de drone zichzelf kort recht en vliegt door.
## - Turtle mode: op z'n kop op de grond + gas geven = automatisch omdraaien.

signal crashed(impact_speed: float)
signal armed_changed(is_armed: bool)
signal recovered(kind: String)

const ARM_THROTTLE := 0.05
## Thrust = output^THRUST_EXPO. Lager = meer punch onderin de throttle.
const THRUST_EXPO := 1.3
const RECOVERY_TIME := 0.45
const TURTLE_DELAY := 0.25

var build: DroneBuild
var armed: bool = false
var input_enabled: bool = true
var sticks: Dictionary = {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
var motor_output: float = 0.0
var used_mah: float = 0.0
var camera: Camera3D
var touching: bool = false
var recovering: float = 0.0
var crash_recovery: bool = true
var _turtle_time: float = 0.0

var _max_thrust: float
var _drag: float
var _motor_resp: float
var _ang_resp: float
var _max_amps: float
var _crash_speed: float
var _prev_velocity := Vector3.ZERO
var _pending_reset: Variant = null  # Transform3D of null
var _crash_cooldown: float = 0.0
var _props: Array[Node3D] = []


func setup(b: DroneBuild) -> void:
	build = b
	add_to_group("drone")
	mass = b.mass_kg()
	_max_thrust = b.max_thrust_n()
	_drag = b.drag()
	_motor_resp = b.motor_response()
	_ang_resp = b.angular_response()
	_max_amps = b.max_amps()
	_crash_speed = b.crash_speed()

	gravity_scale = 1.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	custom_integrator = false
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.35 if b.part("frame").ducted else 0.2
	mat.friction = 0.5
	physics_material_override = mat

	_build_shape_and_visual()
	_build_camera()


func battery_charge() -> float:
	return clampf(1.0 - used_mah / build.battery_mah(), 0.0, 1.0)


func speed() -> float:
	return linear_velocity.length()


## Zet de drone terug (bijv. naar een checkpoint). Moet opnieuw armen.
func reset_to(t: Transform3D) -> void:
	_pending_reset = t
	motor_output = 0.0
	_set_armed(false)


func _set_armed(v: bool) -> void:
	if armed != v:
		armed = v
		armed_changed.emit(v)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	if _pending_reset != null:
		state.transform = _pending_reset
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_prev_velocity = Vector3.ZERO
		_pending_reset = null
		return

	# --- Botsingen: grote snelheidssprong tijdens contact = crash ---
	touching = state.get_contact_count() > 0
	_crash_cooldown = maxf(0.0, _crash_cooldown - dt)
	if touching and _crash_cooldown <= 0.0:
		var impact := (state.linear_velocity - _prev_velocity).length()
		if impact > _crash_speed:
			_crash_cooldown = 1.0
			if crash_recovery:
				recovering = RECOVERY_TIME
			crashed.emit.call_deferred(impact)

	# --- Input ---
	if input_enabled:
		sticks = Calibration.get_sticks(dt)
	else:
		sticks = {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
	var throttle: float = sticks["throttle"]
	if not armed and input_enabled and throttle < ARM_THROTTLE:
		_set_armed.call_deferred(true)

	# --- Motoren & thrust ---
	var target := throttle if armed else 0.0
	motor_output += (target - motor_output) * (1.0 - exp(-dt * _motor_resp))
	var charge := battery_charge()
	# Spanning zakt in naarmate de lipo leeg raakt; helemaal leeg = nog maar 45%.
	var sag := 0.45 + 0.55 * sqrt(charge) if charge > 0.0 else 0.3
	var thrust := pow(motor_output, THRUST_EXPO) * _max_thrust * sag
	state.apply_central_force(state.transform.basis.y * thrust)

	# --- Luchtweerstand ---
	var v := state.linear_velocity
	state.apply_central_force(-v * v.length() * _drag)

	# --- Batterij ---
	if armed:
		used_mah += (_max_amps * pow(motor_output, THRUST_EXPO) + 0.3) * dt / 3.6

	# --- Turtle mode: op z'n kop op de grond + gas = omdraaien ---
	var up := state.transform.basis.y
	if armed and crash_recovery and touching and up.y < -0.2 and v.length() < 1.5 and throttle > 0.15:
		_turtle_time += dt
		if _turtle_time > TURTLE_DELAY:
			_turtle_time = 0.0
			recovering = RECOVERY_TIME
			state.linear_velocity += Vector3.UP * 2.2 * sqrt(build.size_m() / 0.085)
			recovered.emit.call_deferred("turtle")
	else:
		_turtle_time = 0.0

	# --- Crash recovery: automatisch rechtzetten ---
	if recovering > 0.0:
		recovering -= dt
		var axis := up.cross(Vector3.UP)
		var angle := up.angle_to(Vector3.UP)
		var level_w := Vector3.ZERO
		if axis.length() > 0.001:
			level_w = axis.normalized() * angle * 14.0
		elif angle > 3.0:
			level_w = state.transform.basis.z * 14.0  # precies op z'n kop: om de roll-as
		state.angular_velocity = state.angular_velocity.lerp(level_w, 1.0 - exp(-dt * 25.0))
	# --- Rate mode: sticks -> gewenste draaisnelheid ---
	elif armed:
		var r: Dictionary = GameState.rates
		var c: float = r["center"]
		var m: float = r["max"]
		var e: float = r["expo"]
		var pitch_rate := deg_to_rad(DroneBuild.actual_rate(sticks["pitch"], c, m, e))
		var yaw_rate := deg_to_rad(DroneBuild.actual_rate(sticks["yaw"], c, m, e))
		var roll_rate := deg_to_rad(DroneBuild.actual_rate(sticks["roll"], c, m, e))
		# Godot: X = rechts, Y = omhoog, -Z = vooruit.
		# pitch + = neus omlaag, yaw + = neus naar rechts, roll + = rechts omlaag.
		var local_w := Vector3(-pitch_rate, -yaw_rate, -roll_rate)
		var target_w := state.transform.basis * local_w
		var k := 1.0 - exp(-dt * _ang_resp)
		state.angular_velocity = state.angular_velocity.lerp(target_w, k)

	_prev_velocity = state.linear_velocity + (state.transform.basis.y * thrust / mass
		- v * v.length() * _drag / mass) * dt + state.total_gravity * dt


func _process(delta: float) -> void:
	var spin := (motor_output * 300.0 + (8.0 if armed else 0.0)) * delta
	for i in _props.size():
		_props[i].rotate_y(spin if i % 2 == 0 else -spin)


func _build_shape_and_visual() -> void:
	var s := build.size_m()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s * 0.85, s * 0.3, s * 0.85)
	shape.shape = box
	add_child(shape)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.12, 0.12, 0.14)
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.09, 0.09, 0.1)  # carbon; zichtbaar in beeld bij whoops
	var prop_mat := StandardMaterial3D.new()
	prop_mat.albedo_color = Color(0.2, 0.8, 1.0, 0.6)
	prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(s * 0.3, s * 0.12, s * 0.45)
	bm.material = body_mat
	body.mesh = bm
	add_child(body)

	var arm_off := s * 0.33
	var prop_r := s * (0.17 if build.part("frame").ducted else 0.2)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var pos := Vector3(corner.x * arm_off, 0.0, corner.y * arm_off)
		if build.part("frame").ducted:
			var duct := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = prop_r
			tm.outer_radius = prop_r * 1.15
			tm.material = accent
			duct.mesh = tm
			duct.position = pos
			add_child(duct)
		else:
			var arm := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(s * 0.06, s * 0.04, arm_off * 1.45)
			am.material = accent
			arm.mesh = am
			arm.position = pos * 0.5
			arm.rotation.y = atan2(pos.x, pos.z)
			add_child(arm)
		var prop := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = prop_r * 0.95
		pm.bottom_radius = prop_r * 0.95
		pm.height = s * 0.01
		pm.material = prop_mat
		prop.mesh = pm
		prop.position = pos + Vector3(0, s * 0.06, 0)
		add_child(prop)
		_props.append(prop)


func _build_camera() -> void:
	var s := build.size_m()
	camera = Camera3D.new()
	camera.position = Vector3(0.0, s * 0.08, -s * 0.25)
	camera.rotation_degrees.x = build.camera_tilt()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	# Echte FPV-camera's hebben fisheye; een rechtlijnige projectie met dezelfde
	# FOV oogt te uitgerekt, dus we schalen hem iets terug.
	camera.fov = clampf(build.camera_fov() * 0.85, 70.0, 125.0)
	camera.near = 0.01
	camera.far = 3000.0
	add_child(camera)
