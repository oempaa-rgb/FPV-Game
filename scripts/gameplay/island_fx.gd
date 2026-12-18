class_name IslandFx
extends Node
## Natuur op het Verloren Eiland die je drone raakt:
## - door een boomkruin vliegen: bladeren dwarrelen rond je drone en je hoort ze ritselen;
## - te dicht boven de lava van de vulkaan: de drone wordt heet en verbrandt;
## - water raken (zee, rivier, de poel): de drone is kapot. Door het gordijn van de waterval
##   vliegen mag wel (dat doen we alsof hij dat overleeft).
## Na een vernietiging sta je na een paar seconden weer bij het laatste checkpoint.

const LAVA_HEAT_H := 7.0  # zo hoog boven de lava word je al heet
const BURN_TIME := 1.1  # zo lang mag je erboven hangen

var session: FlightSession
var map: IslandMap
var drone: Drone
var s := 1.0

var _grid: Dictionary = {}  # Vector2i -> Array[int] (index in map.canopies)
const GRID := 24.0
var _leaves: CPUParticles3D
var _in_leaves := 0.0
var _rustle_cd := 0.0
var heat := 0.0
var _dead_t := 0.0
var _smoke: CPUParticles3D
var _check_t := 0.0


func setup(sess: FlightSession, the_map: IslandMap) -> void:
	session = sess
	map = the_map
	drone = sess.drone
	s = sess.level.s


func _ready() -> void:
	for i in map.canopies.size():
		var c: Vector4 = map.canopies[i]
		var r := c.w
		for gx in range(int(floor((c.x - r) / GRID)), int(floor((c.x + r) / GRID)) + 1):
			for gz in range(int(floor((c.z - r) / GRID)), int(floor((c.z + r) / GRID)) + 1):
				var key := Vector2i(gx, gz)
				if not _grid.has(key):
					_grid[key] = []
				(_grid[key] as Array).append(i)
	_leaves = _make_particles(Color(0.35, 0.62, 0.22), Color(0.6, 0.78, 0.3), 0.07, 46, 1.6)
	_leaves.gravity = Vector3(0, -1.2, 0) * s
	_smoke = _make_particles(Color(1.0, 0.5, 0.15, 0.9), Color(0.2, 0.18, 0.16), 0.045, 30, 0.9)
	_smoke.gravity = Vector3(0, 2.5, 0) * s


func _make_particles(c1: Color, c2: Color, size: float, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 0.7) * s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * s
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.3 * s
	p.initial_velocity_max = 1.6 * s
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.damping_min = 0.6 * s
	p.damping_max = 1.4 * s
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, Color(c2, 0.0))
	p.color_ramp = g
	p.color_initial_ramp = null
	var tgt: Node = session.world if session.world != null else session.level
	tgt.add_child(p)
	return p


func _process(delta: float) -> void:
	if drone == null or not is_instance_valid(drone):
		return
	var p := drone.global_position / s
	# --- Bladeren ---
	var inside := _in_canopy(p)
	_rustle_cd -= delta
	if inside:
		_in_leaves = 0.25
		_leaves.global_position = drone.global_position
		if not _leaves.emitting:
			_leaves.emitting = true
		var sp := drone.linear_velocity.length() / s
		if _rustle_cd <= 0.0:
			_rustle_cd = clampf(0.55 - sp * 0.02, 0.18, 0.55)
			Sound.play("rustle", randf_range(0.85, 1.25), clampf(-10.0 + sp * 0.6, -10.0, 0.0))
	else:
		_in_leaves -= delta
		if _in_leaves <= 0.0 and _leaves.emitting:
			_leaves.emitting = false
	# --- Vernietigd: even wachten, dan terug ---
	if _dead_t > 0.0:
		_dead_t -= delta
		_smoke.global_position = drone.global_position
		if _dead_t <= 0.0:
			_smoke.emitting = false
			heat = 0.0
			session._reset_to_checkpoint()
		return
	if not drone.armed:
		heat = maxf(0.0, heat - delta)
		return
	# --- Lava ---
	var hot := 0.0
	for lv: Vector4 in map.lava_pools:
		var d := Vector2(p.x - lv.x, p.z - lv.z).length()
		if d < lv.w + 2.0 and p.y < lv.y + LAVA_HEAT_H:
			hot = maxf(hot, 1.0 - clampf((p.y - lv.y) / LAVA_HEAT_H, 0.0, 1.0))
	if hot > 0.0:
		heat += delta * (0.4 + hot * 1.6) / BURN_TIME
		_smoke.global_position = drone.global_position
		_smoke.emitting = heat > 0.3
		if heat > 0.3:
			session.hud.show_message("TOO HOT!  %d%%" % int(minf(heat, 1.0) * 100.0), Color(1.0, 0.45, 0.1), 0.3)
		if heat >= 1.0 or p.y < map.lava_pools[0].y + 0.4:
			_destroy("BURNED IN THE LAVA!", "sizzle")
			return
	else:
		heat = maxf(0.0, heat - delta * 0.8)
		if _smoke.emitting and _dead_t <= 0.0:
			_smoke.emitting = false
	# --- Water ---
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.05
		var wet := ""
		# Zee: alleen als er open water boven de bodem is (niet in de bunker diep onder de berg)
		if p.y < 0.05 and p.y > -2.0 and map.gy(p.x, p.z) < p.y:
			wet = "SPLASH! THE SEA TOOK YOUR DRONE"
		elif Vector2(p.x - IslandMap.POOL.x, p.z - IslandMap.POOL.z).length() < 16.5 and p.y < 19.85 and p.y > 17.0:
			wet = "SPLASH! DRONE DROWNED IN THE POOL"
		else:
			var rd := map._river_dist(p.x, p.z)
			if rd.x < 4.5 and p.y < rd.y - 0.15 and p.y > rd.y - 3.0:
				wet = "SPLASH! DRONE DROWNED IN THE RIVER"
		if wet != "":
			_destroy(wet, "gap")


func _in_canopy(p: Vector3) -> bool:
	var key := Vector2i(int(floor(p.x / GRID)), int(floor(p.z / GRID)))
	if not _grid.has(key):
		return false
	for i: int in _grid[key]:
		var c: Vector4 = map.canopies[i]
		var d := Vector3(p.x - c.x, (p.y - c.y) * 1.7, p.z - c.z)
		if d.length() < c.w:
			return true
	return false


func _destroy(msg: String, sfx: String) -> void:
	if _dead_t > 0.0:
		return
	_dead_t = 2.6
	session.crashes += 1
	session.combo.bail()
	drone.input_enabled = false
	drone.motor_output = 0.0
	Sound.play("crash", 0.7)
	Sound.play(sfx, 0.8)
	_smoke.global_position = drone.global_position
	_smoke.emitting = sfx == "sizzle"
	session.hud.show_message(msg, UI.BAD, 2.4)
	session.hud.add_feed("Drone destroyed. Back to the last checkpoint...")
