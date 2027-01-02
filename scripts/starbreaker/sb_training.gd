class_name SBTraining
extends Node
## Starbreaker-simulator: eindeloze oefenparcoursen (zie SBStory.COURSES).
##
## - Rijen hologram-obstakels komen steeds sneller en dichter op elkaar.
## - Throttle/Yaw: de simulator vliegt je vooruit en je hebt maar één stick-as.
## - Full Control/Ace: je vliegt zelf vooruit; een "purge wall" jaagt je op.
## - Eén botsing (of de vloer, het plafond, de baanrand, de muur) = einde run.
##
## Botsingen rekenen we zelf uit (bol tegen doos): de obstakels hebben geen physics, dus de
## drone stuitert nergens vanaf en de uitslag is eerlijk en voorspelbaar.

const R_DRONE := 0.14
const START_Z := -22.0
const PASS_CLOSE := 0.45
const RETRY_DELAY := 0.65
const RETRY_COUNTDOWN := 0.65

var session: FlightSession
var drone: Drone
var hud: HUD
var s := 1.0
var course: Dictionary
var W := SBSimMap.LANE_W
var H := SBSimMap.LANE_H

var started := false
var over := false
var counting := 0.0
var run_t := 0.0
var dist := 0.0
var best := 0.0
var score := 0
var bonus := 0
var streak := 0
var rows_passed := 0
var close_calls := 0
var wall_z := 12.0
var wall_on := false
var crash_reason := ""
var record := false
var unlocked_now := false
var retry_t := 0.0
var retries := 0
var persist_retries := true
var _new_module := false

var rows: Array = []
var _next_z := START_Z
var _prev_y := 3.0
var _prev_x := 0.0
var _kind_bag: Array = []
var _next_marker := 50.0
var _milestones_done := {}
var _rng := RandomNumberGenerator.new()

var _box: BoxMesh
var _mats := {}
var _floor: MeshInstance3D
var _ceil: MeshInstance3D
var _fences: Array[MeshInstance3D] = []
var _fortress: MeshInstance3D
var _wall_mi: MeshInstance3D
var _markers: Array = []
## Rivalen van het leaderboard: [{name, dist}] oplopend; vlaggen in de baan en "ingehaald"-meldingen.
var rivals: Array = []
var _rival_flag_i := 0
var _rival_pass_i := 0
var passed_rivals: Array = []
var voice: SBVoice
var ui: TrainHUD


func setup(sess: FlightSession) -> void:
	session = sess
	drone = sess.drone
	hud = sess.hud
	s = sess.level.s
	course = SBStory.course(String(sess.level_def.get("sb_id", "throttle")))
	best = SBSave.best_dist(course.id)
	_rng.seed = int(Time.get_ticks_usec())


func _ready() -> void:
	var world := session.level.get_parent() as Node3D
	_box = BoxMesh.new()
	_box.size = Vector3.ONE
	# Vloer, plafond en hekken
	_floor = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(W * 8.0, 420.0) * s
	_floor.mesh = pm
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/sb_grid.gdshader")
	fm.set_shader_parameter("lane_half", W * 0.5)
	fm.set_shader_parameter("inv_s", 1.0 / s)
	fm.set_shader_parameter("lane_col", Vector3(course.col.r, course.col.g, course.col.b))
	_floor.material_override = fm
	world.add_child(_floor)
	_ceil = _wire_plane(world, Vector2(W, 420.0) * s, Color(course.col, 1.0), 0.25, 210.0)
	_ceil.rotation_degrees = Vector3(180, 0, 0)
	for sx: float in [-1.0, 1.0]:
		var f := _wire_plane(world, Vector2(H, 420.0) * s, Color(0.3, 0.6, 1.0), 0.22, 210.0)
		f.rotation_degrees = Vector3(0, 0, 90.0 * sx)
		_fences.append(f)
	# Hologram van het Sterrenfort in de verte: het doel van al dit oefenen
	_fortress = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 64
	sm.rings = 32
	_fortress.mesh = sm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/sb_wire.gdshader")
	wm.set_shader_parameter("col", Color(1.0, 0.3, 0.2))
	wm.set_shader_parameter("density", 36.0)
	wm.set_shader_parameter("strength", 0.35)
	wm.set_shader_parameter("sphere", true)
	_fortress.material_override = wm
	_fortress.scale = Vector3.ONE * 260.0 * s
	world.add_child(_fortress)
	# Purge wall
	_wall_mi = _holo(world, Color(1.0, 0.12, 0.08), 0.6, 2.5)
	_wall_mi.scale = Vector3(W, H, 0.3) * s
	_wall_mi.visible = course.chase
	# Drone in de juiste stand
	drone.assist = String(course.assist)
	drone.assist_hold = drone.assist != ""
	drone.assist_alt = 2.5 * s
	drone.assist_heading = 0.0
	drone.assist_tilt_vis = clampf(GameState.camera_angle_for(drone.build) * 0.85, 0.0, 35.0)
	drone.infinite_battery = true
	hud.set_time_visible(false)
	hud.set_progress_visible(false)
	voice = SBVoice.new()
	add_child(voice)
	voice.say(course.intro)
	ui = TrainHUD.new()
	ui.g = self
	add_child(ui)
	_setup_rivals()
	for k in 14:
		_spawn_row()
	_update_world()


func _setup_rivals() -> void:
	rivals.clear()
	var f: float = SBStory.RIVAL_F.get(course.id, 1.0)
	for r: Array in SBStory.RIVALS:
		rivals.append({name = String(r[0]), dist = float(r[1]) * f})
	rivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) < float(b.dist))
	_rival_flag_i = 0
	_rival_pass_i = 0
	passed_rivals.clear()


## Plek op het leaderboard als je nu zou stoppen (alleen rivalen, 1 = bovenaan).
func live_rank() -> int:
	return rivals.size() - _rival_pass_i + 1


## Vlag van een rivaal in de baan, op zijn afstand.
func _rival_flag(r: Dictionary) -> void:
	var n := Node3D.new()
	(session.level.get_parent() as Node3D).add_child(n)
	var z := -float(r.dist) * s
	var col := Color(1.0, 0.55, 0.85)
	for k in 2:
		var mi := _holo(n, col, 0.5, 2.2)
		mi.position = Vector3((-1.0 if k == 0 else 1.0) * (W * 0.5 - 0.4) * s, H * 0.5 * s, z)
		mi.scale = Vector3(0.12, H, 0.12) * s
	var lb := Label3D.new()
	lb.text = "%s  ·  %d M" % [String(r.name), int(r.dist)]
	lb.font_size = 72
	lb.pixel_size = 0.011 * s
	lb.modulate = col
	lb.shaded = false
	lb.position = Vector3(0, (H - 1.2) * s, z)
	n.add_child(lb)
	_markers.append({z = z, node = n})
	_markers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.z) > float(b.z))


func _update_rivals() -> void:
	while _rival_flag_i < rivals.size() and float(rivals[_rival_flag_i].dist) * s < -drone.global_position.z + 150.0 * s:
		_rival_flag(rivals[_rival_flag_i])
		_rival_flag_i += 1
	while _rival_pass_i < rivals.size() and dist >= float(rivals[_rival_pass_i].dist):
		var r: Dictionary = rivals[_rival_pass_i]
		_rival_pass_i += 1
		passed_rivals.append(String(r.name))
		bonus += 250 * mult()
		ui.flash("▲ PASSED %s  ·  RANK #%d" % [String(r.name), live_rank()], Color(1.0, 0.55, 0.85), 1.6)
		Sound.play("gap", 1.5)


func _wire_plane(world: Node3D, size: Vector2, col: Color, strength: float, density_per: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sb_wire.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("density", density_per * 0.5)
	m.set_shader_parameter("strength", strength)
	mi.material_override = m
	world.add_child(mi)
	return mi


func _holo(parent: Node3D, col: Color, fill: float = 0.1, glow: float = 1.6) -> MeshInstance3D:
	var key := "%s_%.2f_%.2f" % [col.to_html(), fill, glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/sb_holo.gdshader")
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("fill", fill)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("edge_w", 0.07 * s)
		_mats[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _box
	mi.material_override = _mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ================================================================== lus

func _physics_process(dt: float) -> void:
	if over:
		retry_t -= dt
		if retry_t <= 0.0:
			# Let a newly unlocked module show its result/next button; otherwise retry in place.
			if _new_module:
				retry_t = INF
				session.finish_now()
			else:
				_retry_run()
		return
	var p := drone.global_position
	if not started:
		_wait_start(dt)
	else:
		run_t += dt
		dist = maxf(dist, -p.z / s)
		var d := difficulty()
		if course.auto:
			var sp := lerpf(5.5, 10.5, d) * s * clampf(run_t / 1.2, 0.0, 1.0)
			drone.assist_speed = sp
		if course.chase:
			var ws := (lerpf(3.0, 8.5, d) if course.id == "ace" else lerpf(2.2, 6.5, d)) * s
			wall_z -= ws * minf(run_t / 2.0, 1.0) * dt
			# De muur blijft nooit al te ver achter (anders kun je eindeloos treuzelen)
			wall_z = minf(wall_z, p.z + 16.0 * s)
		_update_rows(dt)
		_update_rivals()
		_check_crash(p)
	_update_world()
	score = int(dist * 10.0) + bonus
	session.combo.score = score
	session.extra_result = make_result()


func _wait_start(dt: float) -> void:
	if counting > 0.0:
		var before := ceili(counting)
		counting -= dt
		if ceili(counting) != before and counting > 0.0:
			Sound.play("ding", 1.0 + (3 - ceili(counting)) * 0.1)
		if counting <= 0.0:
			_go()
		return
	if drone.armed:
		if course.assist == "":
			# Ace: geen aftellen, de run start als je opstijgt
			if drone.sticks.throttle > 0.12:
				_go()
		else:
			counting = RETRY_COUNTDOWN if retries > 0 else 3.0
			hud.show_message("", UI.TEXT, 0.01)
			Sound.play("ding", 1.0)


func _go() -> void:
	started = true
	drone.assist_hold = false
	wall_on = course.chase
	wall_z = 12.0 * s
	Sound.play("arm", 1.2)
	ui.flash("GO!", course.col)


## Hoe zwaar het parcours nu is (0..1, bij Insanity tot 1,2). Hangt af van hoe ver je bent en
## van de moeilijkheid op het titelscherm: Easy loopt trager op, Hard en Insanity beginnen al hoger.
func difficulty() -> float:
	match SBSave.difficulty:
		0:
			return clampf(dist / 1100.0, 0.0, 0.85)
		2:
			return clampf(0.15 + dist / 650.0, 0.0, 1.0)
		3:
			return clampf(0.3 + dist / 500.0, 0.0, 1.2)
	return clampf(dist / 800.0, 0.0, 1.0)


func _update_world() -> void:
	var p := drone.global_position
	var zc := snappedf(p.z, 5.0 * s) - 150.0 * s
	_floor.position = Vector3(0, 0, zc)
	_ceil.position = Vector3(0, H * s, zc)
	_fences[0].position = Vector3(-W * 0.5 * s, H * 0.5 * s, zc)
	_fences[1].position = Vector3(W * 0.5 * s, H * 0.5 * s, zc)
	_fortress.position = Vector3(80.0 * s, 90.0 * s, p.z - 900.0 * s)
	_fortress.rotation.y += 0.0004
	_wall_mi.position = Vector3(0, H * 0.5 * s, wall_z)


# ================================================================== rijen

func _spawn_row() -> void:
	var d := clampf(-_next_z / 800.0, 0.0, 1.0)
	if _kind_bag.is_empty():
		_kind_bag = (course.kinds as Array).duplicate()
		_kind_bag.shuffle()
		# Bewegende obstakels pas na een tijdje
		if d < 0.3:
			_kind_bag = _kind_bag.filter(func(k: String) -> bool: return not k.ends_with("m"))
			if _kind_bag.is_empty():
				_kind_bag = ["slot_h"] if course.id != "yaw" else ["slot_v"]
	var kind: String = _kind_bag.pop_back()
	var row := {z = _next_z, half = 0.25 * s, pieces = [], node = Node3D.new(), passed = false, minc = INF, kind = kind}
	(session.level.get_parent() as Node3D).add_child(row.node)
	var z := _next_z
	var hw := W * 0.5
	var extra := 0.0
	match kind:
		"slot_h", "slot_hm":
			var mv := kind == "slot_hm"
			var sh := lerpf(3.0, 2.0, d)
			var amp := 1.3 if mv else 0.0
			var y := clampf(_prev_y + _rng.randf_range(-1.0, 1.0) * lerpf(2.5, 4.5, d), 0.7 + sh * 0.5 + amp, H - 0.7 - sh * 0.5 - amp)
			_prev_y = y
			_slot_h(row, z, y, sh, Color(1.0, 0.35, 0.2) if not mv else Color(1.0, 0.2, 0.9), amp, lerpf(0.9, 1.7, d))
		"stairs":
			var sh := lerpf(3.0, 2.1, d)
			var y1 := _rng.randf_range(0.8 + sh * 0.5, H * 0.45)
			var y2 := _rng.randf_range(H * 0.55, H - 0.8 - sh * 0.5)
			if _rng.randf() < 0.5:
				var t := y1
				y1 = y2
				y2 = t
			_slot_h(row, z, y1, sh, Color(1.0, 0.55, 0.15), 0.0, 0.0)
			var gap := lerpf(5.5, 4.2, d)
			_slot_h(row, z - gap, y2, sh, Color(1.0, 0.55, 0.15), 0.0, 0.0)
			_prev_y = y2
			extra = gap
		"low":
			var h := _rng.randf_range(1.8, 3.4 + 1.2 * d)
			var dep := _rng.randf_range(2.0, 4.0)
			_piece(row, Vector3(0, h * 0.5, z - dep * 0.5), Vector3(W, h, dep), Color(0.2, 0.75, 1.0))
			_prev_y = h + 1.5
			extra = dep
		"high":
			var y0 := _rng.randf_range(2.4, 4.6 - d)
			var dep := _rng.randf_range(2.0, 4.0)
			_piece(row, Vector3(0, (y0 + H) * 0.5, z - dep * 0.5), Vector3(W, H - y0, dep), Color(0.2, 0.75, 1.0))
			_prev_y = y0 * 0.5
			extra = dep
		"slot_v", "slot_vm":
			var mv := kind == "slot_vm"
			var sw := lerpf(3.4, 2.2, d)
			var amp := 1.6 if mv else 0.0
			var x := clampf(_prev_x + _rng.randf_range(-1.0, 1.0) * lerpf(3.0, 6.5, d), -hw + 0.6 + sw * 0.5 + amp, hw - 0.6 - sw * 0.5 - amp)
			_prev_x = x
			_slot_v(row, z, x, sw, Color(1.0, 0.3, 0.45) if not mv else Color(1.0, 0.2, 0.9), amp, lerpf(0.8, 1.5, d))
		"pillars":
			var n := 2 if d < 0.4 else 3
			var pw := _rng.randf_range(1.0, 1.5)
			var free := W - n * pw
			var gaps: Array = []
			for k in n + 1:
				gaps.append(_rng.randf_range(0.5, 1.5))
			var tot := 0.0
			for g: float in gaps:
				tot += g
			var x := -hw
			for k in n:
				x += free * float(gaps[k]) / tot
				_piece(row, Vector3(x + pw * 0.5, H * 0.5, z), Vector3(pw, H, pw), Color(0.85, 0.4, 1.0))
				x += pw
		"side":
			var frac := _rng.randf_range(0.48, 0.62 + 0.08 * d)
			var sx := -1.0 if _rng.randf() < 0.5 else 1.0
			var w := W * frac
			_piece(row, Vector3(sx * (hw - w * 0.5), H * 0.5, z), Vector3(w, H, 0.6), Color(1.0, 0.3, 0.45))
			_prev_x = -sx * (hw - (W - w) * 0.5)
		"slalom":
			var gap := lerpf(6.0, 4.5, d)
			var sx := -1.0 if _rng.randf() < 0.5 else 1.0
			for k in 2:
				var w := W * 0.56
				var ss := sx if k == 0 else -sx
				_piece(row, Vector3(ss * (hw - w * 0.5), H * 0.5, z - gap * k), Vector3(w, H, 0.5), Color(1.0, 0.75, 0.2))
			_prev_x = sx * (hw - W * 0.22)
			extra = gap
		"door", "door_lift", "door_win":
			# Deur in een volle wand: open en dicht op een timer. Hoogte: in "tilt" ligt de hoogte
			# vast, dus de opening loopt van de vloer tot hoog genoeg; anders een raam op wisselende hoogte.
			var ow := lerpf(4.2, 3.0, d)
			var y0 := 0.0
			var y1 := H - 1.6
			if kind == "door_win" or course.id != "tilt":
				var sh := lerpf(3.4, 2.6, d)
				var y := clampf(_prev_y + _rng.randf_range(-1.0, 1.0) * 2.5, 0.8 + sh * 0.5, H - 0.8 - sh * 0.5)
				_prev_y = y
				y0 = y - sh * 0.5
				y1 = y + sh * 0.5
			_door(row, z, y0, y1, ow, kind == "door_lift", lerpf(3.8, 2.6, d), _rng.randf() * TAU)
		"airlock":
			# Twee deuren vlak na elkaar, in tegenfase: rem tussen de twee af of wacht op het goede moment.
			var ow := lerpf(4.2, 3.2, d)
			var y0 := 0.0
			var y1 := H - 1.6
			if course.id != "tilt":
				var y := clampf(_prev_y, 2.5, H - 2.5)
				y0 = y - 1.6
				y1 = y + 1.6
			var gap := lerpf(7.0, 5.5, d)
			var per := lerpf(4.0, 3.0, d)
			var ph := _rng.randf() * TAU
			_door(row, z, y0, y1, ow, false, per, ph)
			_door(row, z - gap, y0, y1, ow, true, per, ph + PI * 0.75)
			extra = gap
		_:  # window
			var ws := lerpf(3.1, 2.2, d)
			var x := clampf(_prev_x + _rng.randf_range(-1.0, 1.0) * 4.0, -hw + 0.7 + ws * 0.5, hw - 0.7 - ws * 0.5)
			var y := clampf(_prev_y + _rng.randf_range(-1.0, 1.0) * 3.0, 0.8 + ws * 0.5, H - 0.8 - ws * 0.5)
			_prev_x = x
			_prev_y = y
			var col := Color(1.0, 0.45, 0.2)
			_piece(row, Vector3((-hw + x - ws * 0.5) * 0.5, H * 0.5, z), Vector3(x - ws * 0.5 + hw, H, 0.5), col)
			_piece(row, Vector3((hw + x + ws * 0.5) * 0.5, H * 0.5, z), Vector3(hw - x - ws * 0.5, H, 0.5), col)
			_piece(row, Vector3(x, (y - ws * 0.5) * 0.5, z), Vector3(ws, y - ws * 0.5, 0.5), col)
			_piece(row, Vector3(x, (y + ws * 0.5 + H) * 0.5, z), Vector3(ws, H - y - ws * 0.5, 0.5), col)
	row.z_front = z * s + 0.3 * s
	row.z_back = (z - extra) * s - 0.3 * s - 2.0 * s
	rows.append(row)
	var spacing := lerpf(11.0, 7.0, d) if course.auto else lerpf(10.0, 7.5, d)
	_next_z = z - extra - spacing
	# Afstandsboog elke 50 meter
	while -_next_z > _next_marker:
		_marker(_next_marker)
		_next_marker += 50.0


func _slot_h(row: Dictionary, z: float, y: float, sh: float, col: Color, amp: float, sp: float) -> void:
	var mv := Vector3(0, amp, 0)
	var ph := _rng.randf() * TAU
	# Met beweging worden de stukken langer (ze schuiven door de vloer/het plafond heen)
	var lo := y - sh * 0.5 + amp
	var hi := H + amp - (y + sh * 0.5)
	_piece(row, Vector3(0, (y - sh * 0.5 - amp) * 0.5, z), Vector3(W, lo, 0.5), col, mv, sp, ph)
	_piece(row, Vector3(0, (y + sh * 0.5 + H + amp) * 0.5, z), Vector3(W, hi, 0.5), col, mv, sp, ph)


func _slot_v(row: Dictionary, z: float, x: float, sw: float, col: Color, amp: float, sp: float) -> void:
	var hw := W * 0.5
	var mv := Vector3(amp, 0, 0)
	var ph := _rng.randf() * TAU
	var lw := x - sw * 0.5 + hw + amp
	var rw := hw - x - sw * 0.5 + amp
	_piece(row, Vector3(x - sw * 0.5 - lw * 0.5, H * 0.5, z), Vector3(lw, H, 0.5), col, mv, sp, ph)
	_piece(row, Vector3(x + sw * 0.5 + rw * 0.5, H * 0.5, z), Vector3(rw, H, 0.5), col, mv, sp, ph)


## Een deur: vaste omlijsting + schuivende panelen (of één paneel dat omhoog gaat).
## Opening x in [-ow/2, ow/2] (midden van de baan), y in [y0, y1]. Boven de deur een lampje: groen = open.
func _door(row: Dictionary, z: float, y0: float, y1: float, ow: float, lift: bool, period: float, ph: float) -> void:
	var hw := W * 0.5
	var col := Color(0.75, 0.45, 1.0) if course.id == "tilt" else Color(1.0, 0.6, 0.2)
	var fc := Color(0.35, 0.55, 1.0)
	_piece(row, Vector3((-hw - ow * 0.5) * 0.5, H * 0.5, z), Vector3(hw - ow * 0.5, H, 0.5), fc)
	_piece(row, Vector3((hw + ow * 0.5) * 0.5, H * 0.5, z), Vector3(hw - ow * 0.5, H, 0.5), fc)
	_piece(row, Vector3(0, y0 * 0.5, z), Vector3(ow, y0, 0.5), fc)
	_piece(row, Vector3(0, (y1 + H) * 0.5, z), Vector3(ow, H - y1, 0.5), fc)
	var sp := TAU / period
	var dh := y1 - y0
	if lift:
		_piece(row, Vector3(0, (y0 + y1) * 0.5, z), Vector3(ow, dh, 0.3), col, Vector3(0, dh + 0.2, 0), sp, ph)
		(row.pieces as Array).back().door = true
	else:
		for sx: float in [-1.0, 1.0]:
			_piece(row, Vector3(sx * ow * 0.25, (y0 + y1) * 0.5, z), Vector3(ow * 0.5, dh, 0.3), col, Vector3(sx * (ow * 0.5 + 0.1), 0, 0), sp, ph)
			(row.pieces as Array).back().door = true
	# Lampjes boven de deur (geen botsing)
	var lamps := {}
	for k: String in ["go", "stop"]:
		var mi := _holo(row.node, UI.GOOD if k == "go" else Color(1.0, 0.2, 0.15), 0.9, 3.0)
		mi.position = Vector3(0, minf(y1 + 0.35, H - 0.2), z + 0.3) * s
		mi.scale = Vector3(ow * 0.6, 0.18, 0.12) * s
		lamps[k] = mi
	if not row.has("lamps"):
		row.lamps = []
	(row.lamps as Array).append({go = lamps.go, stop = lamps.stop, sp = sp, ph = ph})


## Hoe ver een deur open staat (0 dicht .. 1 open): blijft een tijdje helemaal open en helemaal dicht.
static func door_open(t: float, sp: float, ph: float) -> float:
	return clampf(0.5 + 0.9 * sin(t * sp + ph), 0.0, 1.0)


func _piece(row: Dictionary, c: Vector3, size: Vector3, col: Color, mv: Vector3 = Vector3.ZERO, sp: float = 0.0, ph: float = 0.0) -> void:
	if size.x <= 0.02 or size.y <= 0.02 or size.z <= 0.02:
		return
	var mi := _holo(row.node, col, 0.09 if mv == Vector3.ZERO else 0.13)
	var base := c * s
	mi.position = base
	mi.scale = size * s
	(row.pieces as Array).append({base = base, c = base, h = size * s * 0.5, mv = mv * s, sp = sp, ph = ph, mi = mi})


func _marker(m: float) -> void:
	var n := Node3D.new()
	(session.level.get_parent() as Node3D).add_child(n)
	var z := -m * s
	var col := Color(0.3, 0.9, 1.0) if int(m) % 250 != 0 else Color(1.0, 0.85, 0.2)
	for k in 3:
		var mi := _holo(n, col, 0.4, 2.0)
		if k < 2:
			mi.position = Vector3((-1.0 if k == 0 else 1.0) * W * 0.5 * s, H * 0.5 * s, z)
			mi.scale = Vector3(0.08, H, 0.08) * s
		else:
			mi.position = Vector3(0, H * s, z)
			mi.scale = Vector3(W, 0.08, 0.08) * s
	var lb := Label3D.new()
	lb.text = "%d M" % int(m) if int(m) != int(SBSave.PASS_DIST) else "%d M  ·  PASS" % int(m)
	lb.font_size = 96
	lb.pixel_size = 0.012 * s
	lb.modulate = col
	lb.outline_size = 0
	lb.shaded = false
	lb.position = Vector3(0, (H - 0.6) * s, z)
	n.add_child(lb)
	_markers.append({z = z, node = n})


func _update_rows(dt: float) -> void:
	var p := drone.global_position
	var t := run_t
	for row: Dictionary in rows:
		for pc: Dictionary in row.pieces:
			if pc.get("door", false):
				pc.c = (pc.base as Vector3) + (pc.mv as Vector3) * door_open(t, float(pc.sp), float(pc.ph))
				(pc.mi as MeshInstance3D).position = pc.c
			elif (pc.mv as Vector3) != Vector3.ZERO:
				pc.c = (pc.base as Vector3) + (pc.mv as Vector3) * sin(t * float(pc.sp) + float(pc.ph))
				(pc.mi as MeshInstance3D).position = pc.c
		for lp: Dictionary in row.get("lamps", []):
			var op := door_open(t, float(lp.sp), float(lp.ph)) > 0.75
			(lp.go as MeshInstance3D).visible = op
			(lp.stop as MeshInstance3D).visible = not op
		# Langs deze rij: krapste afstand bijhouden, en punten als je erdoor bent
		if not row.passed:
			if p.z < float(row.z_front) + 1.0 * s:
				row.minc = minf(float(row.minc), _row_clear(row, p))
			if p.z < float(row.z_back):
				row.passed = true
				rows_passed += 1
				streak += 1
				var mult := mult()
				bonus += 50 * mult
				if float(row.minc) < PASS_CLOSE * s + R_DRONE * s:
					close_calls += 1
					bonus += 150 * mult
					ui.flash("CLOSE CALL  +%d" % (150 * mult), Color(1.0, 0.85, 0.3), 0.8)
					Sound.play("gap", 1.2)
				else:
					Sound.play("ding", 1.4 + 0.02 * mini(streak, 20), -8.0)
	# Opruimen achter je en nieuwe rijen vooruit
	while not rows.is_empty() and float(rows[0].z_back) > p.z + 12.0 * s and float(rows[0].z_back) > wall_z:
		(rows[0].node as Node3D).queue_free()
		rows.pop_front()
	while _next_z * s > p.z - 160.0 * s:
		_spawn_row()
	while not _markers.is_empty() and float(_markers[0].z) > p.z + 20.0 * s:
		(_markers[0].node as Node3D).queue_free()
		_markers.pop_front()
	# Mijlpalen
	for m: int in SBStory.MILESTONES:
		if dist >= m and not _milestones_done.has(m):
			_milestones_done[m] = true
			if m == int(SBSave.PASS_DIST):
				if best < SBSave.PASS_DIST:
					unlocked_now = true
					voice.say([SBStory.MILESTONES[m]])
					ui.flash("MODULE PASSED!", UI.GOOD, 2.0)
					Sound.play("fanfare")
			elif m > 100 or best < 100:
				voice.say([SBStory.MILESTONES[m]])


func mult() -> int:
	return mini(1 + streak / 8, 6)


func _sdf_box(p: Vector3, c: Vector3, h: Vector3) -> float:
	var q := (p - c).abs() - h
	return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)


func _row_clear(row: Dictionary, p: Vector3) -> float:
	var best_c := INF
	for pc: Dictionary in row.pieces:
		best_c = minf(best_c, _sdf_box(p, pc.c, pc.h))
	return best_c


func _check_crash(p: Vector3) -> void:
	var r := R_DRONE * s
	for row: Dictionary in rows:
		if p.z > float(row.z_front) + 2.0 * s or p.z < float(row.z_back) - 2.0 * s:
			continue
		for pc: Dictionary in row.pieces:
			if _sdf_box(p, pc.c, pc.h) < r:
				_crash("HIT AN OBSTACLE")
				return
	var on_pad := absf(p.x) < 1.3 * s and absf(p.z) < 1.3 * s
	if p.y < r * 0.6 and not on_pad and run_t > 0.4:
		_crash("HIT THE DECK")
	elif p.y > H * s - r:
		_crash("TOO HIGH: OUT OF THE SIM")
	elif absf(p.x) > W * 0.5 * s - r:
		_crash("OFF THE LANE")
	elif wall_on and p.z > wall_z - 0.2 * s:
		_crash("CAUGHT BY THE PURGE WALL")


func _crash(reason: String) -> void:
	if over:
		return
	over = true
	crash_reason = reason
	drone.assist = "throttle"
	drone.assist_hold = true
	drone.input_enabled = false
	Sound.play("crash", 1.0)
	Sound.play("boom", 0.8, -4.0)
	# Save the attempt before resetting: personal records and module unlocks survive retries.
	score = int(dist * 10.0) + bonus
	record = dist > best
	_new_module = unlocked_now and best < SBSave.PASS_DIST and SBStory.course_index(String(course.id)) + 1 < SBStory.COURSES.size()
	if persist_retries and not _new_module:
		SBSave.record_training(course.id, dist, score)
	voice.clear()
	ui.crash()
	session.extra_result = make_result()
	retry_t = RETRY_DELAY


func _retry_run() -> void:
	# Keep the world, camera, shaders, sounds and HUD alive; only regenerate obstacle rows.
	for row: Dictionary in rows:
		(row.node as Node3D).queue_free()
	for marker: Dictionary in _markers:
		(marker.node as Node3D).queue_free()
	rows.clear()
	_markers.clear()
	_kind_bag.clear()
	_milestones_done.clear()
	_next_z = START_Z
	_next_marker = 50.0
	_setup_rivals()
	_prev_y = 3.0
	_prev_x = 0.0
	best = maxf(best, dist)
	started = false
	over = false
	counting = 0.0
	run_t = 0.0
	dist = 0.0
	score = 0
	bonus = 0
	streak = 0
	rows_passed = 0
	close_calls = 0
	wall_z = 12.0 * s
	wall_on = false
	crash_reason = ""
	record = false
	unlocked_now = false
	retry_t = 0.0
	retries += 1
	session.timer_running = false
	session.run_time = 0.0
	session.crashes = 0
	session.combo.bail()
	session.combo.score = 0
	session.extra_result = make_result()
	drone.assist = String(course.assist)
	drone.assist_hold = drone.assist != ""
	drone.assist_alt = 2.5 * s
	drone.assist_heading = 0.0
	drone.assist_speed = 0.0
	drone.recovering = 0.0
	drone.reset_to(session.level.spawn_transform)
	drone.input_enabled = true
	for k in 14:
		_spawn_row()
	ui.reset_attempt()
	hud.show_message("", UI.TEXT, 0.01)
	_update_world()


func make_result() -> Dictionary:
	return {sb = "training", course = course.id, dist = dist, sb_score = score, crashed = over,
		reason = crash_reason, close_calls = close_calls, rows = rows_passed, record = dist > best,
		passed = passed_rivals.duplicate()}


# ================================================================== HUD

class TrainHUD:
	extends CanvasLayer
	var g: SBTraining
	var _c: Control
	var _msg := ""
	var _msg_col := Color.WHITE
	var _msg_t := 0.0
	var _crash_t := -1.0

	func _ready() -> void:
		layer = 5
		_c = Control.new()
		_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.draw.connect(_draw_hud)
		add_child(_c)

	func flash(t: String, col: Color, dur: float = 1.0) -> void:
		_msg = t
		_msg_col = col
		_msg_t = dur

	func crash() -> void:
		_crash_t = 0.0

	func reset_attempt() -> void:
		_crash_t = -1.0
		_msg_t = 0.0

	func _process(d: float) -> void:
		_msg_t -= d
		if _crash_t >= 0.0:
			_crash_t += d
		_c.queue_redraw()

	func _text(p: Vector2, t: String, size: int, col: Color, center: bool = true, outline: int = 6) -> void:
		var f := ThemeDB.fallback_font
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if center else 0.0
		var at := p - Vector2(w * 0.5, 0)
		if outline > 0:
			_c.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.8 * col.a))
		_c.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

	func _draw_hud() -> void:
		var sz := _c.size
		var cx := sz.x * 0.5
		var col: Color = g.course.col
		# Bovenpaneel
		var pr := Rect2(cx - 230, 14, 460, 118)
		_c.draw_rect(pr, Color(0.0, 0.02, 0.05, 0.6))
		_c.draw_rect(pr, Color(col, 0.7), false, 2.0)
		_text(Vector2(cx, 40), "SIMULATOR  ·  " + String(g.course.name), 18, col)
		_text(Vector2(cx, 88), "%d m" % int(g.dist), 44, Color.WHITE)
		_text(Vector2(cx, 120), "SCORE %s   ×%d      BEST %d m" % [_fmt(g.score), g.mult(), int(maxf(g.best, g.dist))], 17, UI.DIM)
		# Voortgang naar "geslaagd"
		if g.best < SBSave.PASS_DIST:
			var f := clampf(g.dist / SBSave.PASS_DIST, 0.0, 1.0)
			var br := Rect2(cx - 200, 138, 400, 8)
			_c.draw_rect(br, Color(0, 0, 0, 0.6))
			_c.draw_rect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), UI.GOOD if f >= 1.0 else col)
			_text(Vector2(cx, 164), "PASS AT %d m" % int(SBSave.PASS_DIST) if f < 1.0 else "MODULE PASSED", 14, UI.GOOD if f >= 1.0 else UI.DIM)
		# Volgende rivaal op het leaderboard
		if g._rival_pass_i < g.rivals.size():
			var r: Dictionary = g.rivals[g._rival_pass_i]
			_text(Vector2(cx, 194), "NEXT: %s  %d m   ·   RANK #%d" % [String(r.name), int(r.dist), g.live_rank()], 15, Color(1.0, 0.55, 0.85))
		else:
			_text(Vector2(cx, 194), "👑 TOP OF THE LEADERBOARD", 16, Color("ffd23f"))
		# Snelheid
		_text(Vector2(cx + 300, 60), "%.1f m/s" % (g.drone.linear_velocity.length() / g.s), 18, Color(1, 1, 1, 0.8))
		# Purge wall
		if g.course.chase and g.started:
			var behind := (g.wall_z - g.drone.global_position.z) / g.s
			var f := clampf(1.0 - behind / 16.0, 0.0, 1.0)
			var br := Rect2(cx - 220, sz.y - 70, 440, 14)
			_c.draw_rect(br, Color(0, 0, 0, 0.6))
			_c.draw_rect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), Color(1.0, 0.25 + 0.5 * (1.0 - f), 0.1))
			_text(Vector2(cx, sz.y - 78), "PURGE WALL  %.1f m" % behind, 16, Color(1.0, 0.4, 0.3) if f > 0.6 else UI.DIM)
		# Aftellen / start
		if not g.started and not g.over:
			if g.counting > 0.0:
				_text(Vector2(cx, sz.y * 0.45), str(ceili(g.counting)), 110, Color(col, 0.95))
			elif not g.drone.armed:
				_text(Vector2(cx, sz.y * 0.42), "THROTTLE DOWN TO ARM", 30, Color.WHITE)
			elif g.course.assist == "":
				_text(Vector2(cx, sz.y * 0.42), "THROTTLE UP TO START", 30, Color.WHITE)
			var dr := Rect2(cx - 380, sz.y * 0.42 + 18, 760, 66)
			_c.draw_rect(dr, Color(0, 0.02, 0.05, 0.7))
			_c.draw_rect(dr, Color(col, 0.5), false, 1.0)
			var f := ThemeDB.fallback_font
			_c.draw_multiline_string(f, dr.position + Vector2(14, 24), String(g.course.desc), HORIZONTAL_ALIGNMENT_CENTER, dr.size.x - 28, 15, 3, Color(1, 1, 1, 0.85))
		# Melding
		if _msg_t > 0.0:
			var a := clampf(_msg_t * 3.0, 0.0, 1.0)
			_text(Vector2(cx, sz.y * 0.3), _msg, 34, Color(_msg_col, a))
		_sticks(Vector2(sz.x - 290, sz.y - 170))
		if _crash_t >= 0.0:
			var a := clampf(_crash_t * 8.0, 0.0, 1.0)
			_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.6, 0.0, 0.0, 0.25 * a * (1.0 if _crash_t < 0.25 else 0.5)))
			var cr := Rect2(cx - 300, sz.y * 0.36, 600, 190)
			_c.draw_rect(cr, Color(0.03, 0.0, 0.0, 0.8 * a))
			_c.draw_rect(cr, Color(1.0, 0.3, 0.2, a), false, 2.0)
			_text(Vector2(cx, cr.position.y + 56), "CRASHED", 48, Color(1.0, 0.35, 0.25, a))
			_text(Vector2(cx, cr.position.y + 92), g.crash_reason, 20, Color(1, 1, 1, a))
			_text(Vector2(cx, cr.position.y + 136), "%d m   ·   SCORE %s" % [int(g.dist), _fmt(g.score)], 26, Color(1, 1, 1, a))
			if g.record:
				_text(Vector2(cx, cr.position.y + 172), "NEW BEST!", 22, Color(1.0, 0.85, 0.3, a))

	## Welke sticks doen iets in dit parcours (mode 2: links gas/yaw, rechts pitch/roll).
	func _sticks(o: Vector2) -> void:
		var st: Dictionary = g.course.sticks
		var sticks: Dictionary = g.drone.sticks
		var col: Color = g.course.col
		var box := 110.0
		for k in 2:
			var c := o + Vector2(k * 140.0 + box * 0.5, box * 0.5)
			var r := Rect2(c - Vector2(box, box) * 0.5, Vector2(box, box))
			_c.draw_rect(r, Color(0, 0, 0, 0.45))
			_c.draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)
			var v_on: bool = st.get("throttle" if k == 0 else "pitch", false)
			var h_on: bool = st.get("yaw" if k == 0 else "roll", false)
			_c.draw_line(c - Vector2(0, box * 0.45), c + Vector2(0, box * 0.45), Color(col, 0.95) if v_on else Color(1, 1, 1, 0.1), 3.0 if v_on else 1.0)
			_c.draw_line(c - Vector2(box * 0.45, 0), c + Vector2(box * 0.45, 0), Color(col, 0.95) if h_on else Color(1, 1, 1, 0.1), 3.0 if h_on else 1.0)
			var sx: float = sticks.yaw if k == 0 else sticks.roll
			var sy: float = (float(sticks.throttle) * 2.0 - 1.0) if k == 0 else float(sticks.pitch)
			_c.draw_circle(c + Vector2(sx, -sy) * box * 0.42, 7.0, Color.WHITE if (v_on or h_on) else Color(1, 1, 1, 0.3))
			var names := (["THROTTLE" if v_on else "", "YAW" if h_on else ""] if k == 0 else ["PITCH" if v_on else "", "ROLL" if h_on else ""])
			var lab := " + ".join(PackedStringArray(names.filter(func(n: String) -> bool: return n != "")))
			_text(c + Vector2(0, box * 0.5 + 18), lab if lab != "" else "LOCKED", 13, Color(col, 0.9) if lab != "" else Color(1, 1, 1, 0.3), true, 3)

	func _fmt(n: int) -> String:
		var t := str(n)
		var out := ""
		while t.length() > 3:
			out = "," + t.substr(t.length() - 3) + out
			t = t.substr(0, t.length() - 3)
		return t + out
