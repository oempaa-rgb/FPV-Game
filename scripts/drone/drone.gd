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

const REAL_FLIGHT := preload("res://scripts/drone/realistic_flight.gd")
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
## Opt-in per flight; the old arcade controller remains intact.
var realistic_physics: bool = false
var _real_flight := REAL_FLIGHT.new()
var used_mah: float = 0.0
var camera: Camera3D
var touching: bool = false
## Contact met iets onder de drone (vloer, dak, tafel), niet met een muur.
var on_floor: bool = false
var recovering: float = 0.0
var crash_recovery: bool = true
## Races: tegen een muur stuiter je terug in plaats van stil te vallen.
var wall_bounce: bool = false
var garden_ground_bounce: bool = false # alleen de vlakke insecten-Survival
var _floor_bounce_cd := 0.0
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
	if realistic_physics:
		_real_flight.configure(b)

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


## OSD values from exactly the same model that drives thrust and consumes charge.
func simulated_voltage() -> float:
	return 4.2 * build.part("battery").cells * _real_flight.voltage_ratio


func simulated_current() -> float:
	return _real_flight.current_amps


func speed() -> float:
	return linear_velocity.length()


## Zet de drone terug (bijv. naar een checkpoint). Moet opnieuw armen.
## R (1x): rechtzetten waar je bent, zoals turtle mode, met een klein sprongetje omhoog.
func flip_upright() -> void:
	input_enabled = true
	recovering = RECOVERY_TIME * 1.6
	linear_velocity += ref_up * 1.8 * sqrt(build.size_m() / 0.085)
	recovered.emit("turtle")


func reset_to(t: Transform3D) -> void:
	_pending_reset = t
	motor_output = 0.0
	_real_flight.reset()
	_set_armed(false)


func _set_armed(v: bool) -> void:
	if armed != v:
		armed = v
		if v and input_enabled and stick_override.is_empty():
			Calibration.auto_center()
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
	# Ligt hij op de vloer (contact van onderen) of tikt hij alleen een muur/plafond?
	on_floor = false
	for i in state.get_contact_count():
		if state.get_contact_local_normal(i).dot(ref_up) > 0.6:
			on_floor = true
			break
	_crash_cooldown = maxf(0.0, _crash_cooldown - dt)
	if touching and _crash_cooldown <= 0.0:
		var impact := (state.linear_velocity - _prev_velocity).length()
		if wall_bounce and impact > _crash_speed * 0.35:
			_bounce(state)
		if impact > _crash_speed:
			_crash_cooldown = 1.0
			if crash_recovery:
				recovering = RECOVERY_TIME
			crashed.emit.call_deferred(impact)
	if garden_ground_bounce:
		_recover_garden_ground(state, dt)

	# --- Input ---
	if not stick_override.is_empty():
		sticks = stick_override.duplicate()
	elif input_enabled:
		sticks = Calibration.get_sticks(dt)
	else:
		sticks = {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
	var throttle: float = sticks["throttle"]
	if not armed and input_enabled and throttle < ARM_THROTTLE and not switch_disarmed:
		_set_armed.call_deferred(true)

	# --- Motoren & thrust ---
	var target := throttle if armed else 0.0
	if assist != "":
		motor_output += (target - motor_output) * (1.0 - exp(-dt * _motor_resp))
		_assist(state, dt)
		_prev_velocity = state.linear_velocity
		return

	var charge := battery_charge()
	var v := state.linear_velocity
	var net_force := Vector3.ZERO
	var amps := 0.0
	if realistic_physics:
		_real_flight.contact = touching
		var active := armed and (input_enabled or not stick_override.is_empty())
		# Op de grond met (bijna) dicht gas: geen regeling. Anders vecht de regelaar tegen de
		# vloer en gaat de drone vanzelf tollen/kantelen.
		# Alleen als hij echt op de vloer ligt en (bijna) stilstaat. Tegen een muur met het gas
		# dicht blijft de regelaar werken (airmode), anders tolt hij los langs de muur.
		var resting := on_floor and target < 0.15 and v.length() < 1.5
		_real_flight.step(state, target, _target_body_rates() if active else Vector3.ZERO,
			active, recovering > 0.0 or resting, charge, _max_thrust, _drag, _max_amps, mass)
		motor_output = _real_flight.mean_speed
		net_force = _real_flight.net_force
		amps = _real_flight.current_amps
	else:
		motor_output += (target - motor_output) * (1.0 - exp(-dt * _motor_resp))
		# Original arcade thrust and drag (unchanged).
		var sag := 0.45 + 0.55 * sqrt(charge) if charge > 0.0 else 0.3
		var thrust := pow(motor_output, THRUST_EXPO) * _max_thrust * sag
		net_force = state.transform.basis.y * thrust - v * v.length() * _drag
		state.apply_central_force(net_force)
		amps = _max_amps * pow(motor_output, THRUST_EXPO) + 0.3

	if armed and not infinite_battery:
		used_mah += amps * dt / 3.6

	# --- Turtle mode: op z'n kop op de grond + gas = omdraaien ---
	var up := state.transform.basis.y
	# Ook met de rechter stick: een flinke tik opzij of naar voren/achteren draait je weer om
	# (zoals turtle mode op een echte drone). Werkt ook als je op je zij ligt.
	var rs := maxf(absf(float(sticks.get("roll", 0.0))), absf(float(sticks.get("pitch", 0.0))))
	var stick_turtle := rs > 0.4
	var resting := touching or v.length() < 0.4
	if armed and (crash_recovery or stick_turtle) and resting and up.dot(ref_up) < 0.25 and v.length() < 1.5 and (throttle > 0.15 or stick_turtle):
		_turtle_time += dt
		if _turtle_time > TURTLE_DELAY:
			_turtle_time = 0.0
			recovering = RECOVERY_TIME
			state.linear_velocity += ref_up * 2.2 * sqrt(build.size_m() / 0.085)
			recovered.emit.call_deferred("turtle")
	else:
		_turtle_time = 0.0

	# --- Crash recovery: automatisch rechtzetten ---
	if recovering > 0.0:
		recovering -= dt
		var axis := up.cross(ref_up)
		var angle := up.angle_to(ref_up)
		var level_w := Vector3.ZERO
		if axis.length() > 0.001:
			level_w = axis.normalized() * angle * 14.0
		elif angle > 3.0:
			level_w = state.transform.basis.z * 14.0  # precies op z'n kop: om de roll-as
		state.angular_velocity = state.angular_velocity.lerp(level_w, 1.0 - exp(-dt * 25.0))
	# --- Original arcade rate mode ---
	elif armed and not realistic_physics:
		var target_w := state.transform.basis * _target_body_rates()
		var k := 1.0 - exp(-dt * _ang_resp)
		state.angular_velocity = state.angular_velocity.lerp(target_w, k)

	_prev_velocity = state.linear_velocity + net_force / mass * dt + state.total_gravity * dt


## Stuiter: spiegel de snelheid van vóór de klap in de muurnormaal (60% terug, langs de muur 80%).
func _bounce(state: PhysicsDirectBodyState3D) -> void:
	var n := Vector3.ZERO
	for i in state.get_contact_count():
		n += state.get_contact_local_normal(i)
	if n.length() < 0.01:
		return
	n = n.normalized()
	var v := _prev_velocity
	var vn := v.dot(n)
	if vn >= 0.0:
		return
	var tangent := v - n * vn
	state.linear_velocity = tangent * 0.8 - n * vn * 0.6 + n * 0.6 * sqrt(build.size_m() / 0.085)


func _target_body_rates() -> Vector3:
	var rp: Dictionary = GameState.rate_for("pitch")
	var ry: Dictionary = GameState.rate_for("yaw")
	var rr: Dictionary = GameState.rate_for("roll")
	var pitch_rate := deg_to_rad(DroneBuild.actual_rate(sticks["pitch"], rp["center"], rp["max"], rp["expo"]))
	var yaw_rate := deg_to_rad(DroneBuild.actual_rate(sticks["yaw"], ry["center"], ry["max"], ry["expo"]))
	var roll_rate := deg_to_rad(DroneBuild.actual_rate(sticks["roll"], rr["center"], rr["max"], rr["expo"]))
	# Same stick directions and Betaflight Actual rate curve in both models.
	return Vector3(-pitch_rate, -yaw_rate, -roll_rate)


## De tuin heeft een oneindig vlak op y=0. Houd zowel het gekantelde frame als de
## FPV-camera boven dat vlak, ook als een snelle duik tussen twee physics-ticks doorschiet.
## Bewaar horizontale snelheid; geef alleen een kleine veer omhoog en zo nodig crash recovery.
func _recover_garden_ground(state: PhysicsDirectBodyState3D, dt: float) -> void:
	_floor_bounce_cd = maxf(0.0, _floor_bounce_cd - dt)
	var tr := state.transform
	var size := build.size_m()
	var b := tr.basis
	# Steunhoogte van het echte BoxShape, rekening houdend met pitch/roll.
	var half_height := size * 0.5 * (absf(b.x.y) * 0.85 + absf(b.y.y) * 0.30 + absf(b.z.y) * 0.85)
	var cam_offset := (b * camera.position).y
	var cam_clearance := camera.near * 1.5 - cam_offset
	var floor_y := maxf(half_height + size * 0.04, cam_clearance)
	var vel := state.linear_velocity
	if tr.origin.y > floor_y and tr.origin.y + minf(vel.y, 0.0) * dt > floor_y:
		return
	var down := maxf(0.0, maxf(-vel.y, -_prev_velocity.y))
	# Geen teleport naar een checkpoint: corrigeer uitsluitend de hoogte bij contact.
	tr.origin.y = maxf(tr.origin.y, floor_y + size * 0.12)
	state.transform = tr
	if not armed:
		state.linear_velocity.y = maxf(0.0, vel.y)
		return
	if _floor_bounce_cd <= 0.0 and (down > 0.12 or vel.y <= 0.0):
		_floor_bounce_cd = 0.20
		var scale0 := sqrt(size / 0.085)
		vel.x *= 0.90
		vel.z *= 0.90
		vel.y = maxf(vel.y, clampf(down * 0.32, 1.8 * scale0, 4.5 * scale0))
		state.linear_velocity = vel
		# Bij een harde klap blijft de normale crash-schade gelden, ook bij een swept recovery.
		if down > _crash_speed and _crash_cooldown <= 0.0:
			_crash_cooldown = 1.0
			crashed.emit.call_deferred(down)
		if b.y.dot(Vector3.UP) < 0.35 or (crash_recovery and down > _crash_speed):
			recovering = maxf(recovering, 0.28)
			state.angular_velocity *= 0.35
	elif vel.y < 0.0:
		state.linear_velocity.y = 0.0


## Geraakt door iets dat beweegt (steen van een aap…): telt als crash, met een duw.
var last_hit: String = ""
## "Omhoog" voor rechtzetten na een crash. Normaal de wereld-as; op het ruimtestation (een bol)
## zet het spel dit elke frame naar de richting weg van het midden van de bol.
var ref_up: Vector3 = Vector3.UP
## Vrij vliegen: de accu raakt niet leeg.
var infinite_battery: bool = false


## Starbreaker-simulator: hulpstand waarin maar een paar sticks iets doen.
## ""         = gewoon acro (rate mode).
## "throttle" = alleen gas: omhoog/omlaag. Koers en snelheid liggen vast (assist_speed).
## "yaw"      = yaw + roll (acro): draaien en opzij kantelen/schuiven. Hoogte (assist_alt) en snelheid liggen vast.
## "pitch"    = alleen pitch (acro): kantel naar voren om te versnellen, terug om te remmen.
##              Hoogte (assist_alt), koers en zijwaartse positie liggen vast.
## "pitch_throttle" = gas + pitch (acro): echte stuwkracht langs de gekantelde drone, geen zijwaarts.
## "angle"    = gas + yaw + pitch, zelfnivellerend: kantel naar voren om zelf vooruit te vliegen.
var assist: String = ""
## Alleen voor automatische tests: vaste stickwaarden in plaats van de zender.
var stick_override: Dictionary = {}
## Uitgezet met de arm-knop (LB): niet vanzelf weer armen tot je opnieuw op de knop drukt.
var switch_disarmed := false


## Arm-knop (LB): armed -> disarm; disarmed -> weer armen zodra het gas laag is.
func toggle_arm() -> void:
	if armed:
		switch_disarmed = true
		motor_output = 0.0
		_real_flight.reset()
		_set_armed(false)
	else:
		switch_disarmed = false
var assist_speed: float = 0.0
## Vastgezet op het startplatform (aftellen).
var assist_hold: bool = false
var assist_alt: float = 2.5
## Koers in radialen (0 = recht vooruit, -Z). Wordt begrensd tot ±assist_heading_max.
var assist_heading: float = 0.0
var assist_heading_max: float = 1.25
var assist_max_tilt: float = 38.0
var assist_yaw_rate: float = 160.0
## Kantelhoek (graden) waarmee de drone "vooruit vliegt" in de vaste-snelheid-standen,
## zodat de camera (met uptilt) ongeveer recht vooruit kijkt.
var assist_tilt_vis: float = 0.0
## Kanteling opzij (graden) in de "yaw"-stand: acro, blijft staan tot je terugrolt.
var assist_bank: float = 0.0
var assist_bank_max: float = 60.0
## Kanteling voor/achter (graden) in de "pitch"-standen: acro, blijft staan tot je terugkantelt.
var assist_pitch: float = 0.0
var assist_pitch_max: float = 55.0


func _assist(state: PhysicsDirectBodyState3D, dt: float) -> void:
	var g := state.total_gravity
	var gl := maxf(g.length(), 0.001)
	var pos := state.transform.origin
	# Zwaartekracht van de engine opheffen: we rekenen de beweging hier zelf uit.
	state.apply_central_force(-g * mass)
	state.angular_velocity = Vector3.ZERO
	if assist_hold or not armed:
		assist_bank = 0.0
		assist_pitch = 0.0
		state.linear_velocity = Vector3.ZERO
		state.transform = Transform3D(_assist_basis(assist_tilt_vis if not assist in ["angle", "pitch", "pitch_throttle"] else 0.0, 0.0), pos)
		return
	var yaw_in: float = sticks["yaw"]
	var pitch_in: float = sticks["pitch"]
	var roll_in: float = sticks["roll"]
	# Roll werkt als acro: de stick geeft een draaisnelheid (je rates), de drone blijft gekanteld
	# staan tot je hem zelf terugdraait. Schuin hangen = zijwaarts glijden.
	if assist == "yaw":
		var r: Dictionary = GameState.rate_for("roll")
		assist_bank = clampf(assist_bank + DroneBuild.actual_rate(roll_in, r["center"], r["max"], r["expo"]) * dt, -assist_bank_max, assist_bank_max)
	elif assist == "angle":
		assist_bank = roll_in * assist_max_tilt
	else:
		assist_bank = 0.0
	if assist == "pitch" or assist == "pitch_throttle":
		var rp: Dictionary = GameState.rate_for("pitch")
		assist_pitch = clampf(assist_pitch + DroneBuild.actual_rate(pitch_in, rp["center"], rp["max"], rp["expo"]) * dt, -assist_pitch_max * 0.7, assist_pitch_max)
	var bank_deg := assist_bank
	var bank := -deg_to_rad(bank_deg)
	if assist == "yaw" or assist == "angle":
		var r := deg_to_rad(DroneBuild.actual_rate(yaw_in, 70.0, assist_yaw_rate, 0.35))
		assist_heading = clampf(assist_heading - r * dt, -assist_heading_max, assist_heading_max)
	var h := assist_heading
	var fwd := Vector3(-sin(h), 0.0, -cos(h))
	var right := Vector3(cos(h), 0.0, -sin(h))
	# Gas -> stuwkracht: zweven bij ~40% gas, maximaal ruim 3g.
	var f := clampf(pow(motor_output / 0.4, 1.3), 0.0, 3.2) * gl
	var v := state.linear_velocity
	var tilt := assist_tilt_vis
	match assist:
		"throttle":
			var vy := v.y + (f - gl) * dt
			vy -= vy * absf(vy) * 0.22 * dt
			v = fwd * assist_speed + Vector3.UP * vy
		"yaw":
			var vy := clampf((assist_alt - pos.y) * 3.0, -4.0, 4.0)
			# Zijwaartse snelheid uit de kanteling (roll), met luchtweerstand
			var side := v.dot(right)
			side += tan(deg_to_rad(bank_deg)) * gl * dt
			side -= (side * 1.2 + side * absf(side) * 0.2) * dt
			v = fwd * assist_speed + right * side + Vector3.UP * vy
		"pitch":
			# Hoogte vast; de kanteling bepaalt de versnelling vooruit (tan(hoek) * g), met luchtweerstand.
			tilt = assist_pitch
			var vy := clampf((assist_alt - pos.y) * 3.0, -4.0, 4.0)
			var vf := v.dot(fwd)
			vf += tan(deg_to_rad(tilt)) * gl * dt
			vf -= (vf * 0.35 + vf * absf(vf) * 0.03) * dt
			v = fwd * vf + Vector3.UP * vy
		"pitch_throttle":
			# Echte stuwkracht langs de gekantelde drone: hoe schuiner, hoe meer gas nodig.
			tilt = assist_pitch
			var b := _assist_basis(tilt, 0.0)
			var acc := b.y * f - Vector3.UP * gl
			acc -= v * v.length() * _drag / mass
			v += acc * dt
			v -= right * v.dot(right)
		"angle":
			tilt = pitch_in * assist_max_tilt
			var b := _assist_basis(tilt, bank)
			var acc := b.y * f - Vector3.UP * gl
			acc -= v * v.length() * _drag / mass
			v += acc * dt
			# Zijwaarts glijden wordt wat gedempt, maar met roll kan je opzij schuiven.
			var side := v.dot(right)
			v -= right * side * (1.0 - exp(-dt * (1.5 if absf(roll_in) > 0.05 else 3.5)))
	state.linear_velocity = v
	state.transform = Transform3D(_assist_basis(tilt, bank), pos)


func _assist_basis(tilt_deg: float, bank: float) -> Basis:
	return Basis(Vector3.UP, assist_heading) * Basis(Vector3.RIGHT, -deg_to_rad(tilt_deg)) * Basis(Vector3.BACK, bank)


func hit(dir: Vector3, strength: float, what: String = "") -> void:
	if _crash_cooldown > 0.0 or not armed:
		return
	_crash_cooldown = 1.0
	last_hit = what
	if crash_recovery:
		recovering = RECOVERY_TIME
	var d := dir.normalized() if dir.length() > 0.001 else Vector3.BACK
	apply_central_impulse(d * strength * mass)
	apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * mass * 0.02)
	crashed.emit(strength)


func _process(delta: float) -> void:
	var spin := (motor_output * 300.0 + (8.0 if armed else 0.0)) * delta
	for i in _props.size():
		_props[i].rotate_y(spin if i % 2 == 0 else -spin)
	_keep_camera_out()


## De FPV-camera mag nooit door een muur of de grond kijken: straal van het midden van de drone
## naar de camera en een stukje vóór de lens; raakt die iets, dan schuift de camera terug naar
## binnen (en iets van het vlak af). Daarnaast nooit onder het oneindige tuinvlak (y=0).
var _cam_home := Vector3.ZERO
func _keep_camera_out() -> void:
	if camera == null or not is_inside_tree():
		return
	if _cam_home == Vector3.ZERO:
		_cam_home = camera.position
	var space := get_world_3d().direct_space_state
	var center := global_position
	var margin := maxf(camera.near * 4.0, build.size_m() * 0.06)
	var want := global_transform * _cam_home
	var ex: Array[RID] = [get_rid()]
	var q := PhysicsRayQueryParameters3D.create(center, want + (want - center).normalized() * margin)
	q.exclude = ex
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	var pos := want
	if not hit.is_empty():
		var hp: Vector3 = hit.position
		var d := (want - center).normalized()
		pos = hp - d * margin
		if (pos - center).dot(d) < 0.0:
			pos = center
	# Vooruit kijken: zit er vlak voor de lens een vlak, schuif de camera daarvan weg
	var fwd := -camera.global_basis.z
	var q2 := PhysicsRayQueryParameters3D.create(pos, pos + fwd * margin)
	q2.exclude = ex
	q2.hit_back_faces = true
	var h2 := space.intersect_ray(q2)
	if not h2.is_empty():
		pos = (h2.position as Vector3) - fwd * margin
		var n: Vector3 = h2.normal
		pos += n * margin * 0.3
	# Oneindig tuinvlak op y=0 (heeft geen botsvorm overal)
	if garden_ground_bounce and pos.y < margin:
		pos.y = margin
	camera.position = global_transform.affine_inverse() * pos


func _build_shape_and_visual() -> void:
	var s := build.size_m()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s * 0.85, s * 0.3, s * 0.85)
	shape.shape = box
	add_child(shape)
	# Visueel model uit de echte onderdelen (zie DroneModel).
	var model := DroneModel.build(build)
	model.position.y = -s * 0.05
	add_child(model)
	# Het frame (ducts/prop guards) niet in je eigen FPV-beeld: eigen render-laag die de
	# drone-camera overslaat. Schaduwen en andere camera's (garage) zien hem nog wel.
	_hide_from_fpv(model)
	for p in model.get_meta("props", []):
		_props.append(p)


const MODEL_LAYER := 1 << 19


func _hide_from_fpv(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = MODEL_LAYER
	for c in n.get_children():
		_hide_from_fpv(c)


## Camerahoek live aanpassen (graden uptilt).
func set_camera_angle(deg: float) -> void:
	camera.rotation_degrees.x = deg


func _build_camera() -> void:
	_cam_home = Vector3.ZERO
	var s := build.size_m()
	camera = Camera3D.new()
	camera.position = Vector3(0.0, s * 0.08, -s * 0.25)
	camera.rotation_degrees.x = GameState.camera_angle_for(build)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	# Echte FPV-camera's hebben fisheye; een rechtlijnige projectie met dezelfde
	# FOV oogt te uitgerekt, dus we schalen hem iets terug.
	# Met fisheye (instelling) kijkt de camera breder en vervormt de post-shader het beeld.
	camera.fov = GameState.fisheye_fov(build.camera_fov())
	camera.near = 0.01
	camera.cull_mask = camera.cull_mask & ~MODEL_LAYER
	camera.far = 3000.0
	add_child(camera)
