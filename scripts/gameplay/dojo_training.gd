class_name DojoTraining
extends Node
## De Dojo: 100 levels puur bewegingstraining. Geen wapens, geen upgrades.
##
## Soorten levels (ze wisselen elkaar af, elk 10e level is een examen):
## - dodge:  overleef X seconden terwijl er vanaf de zijkanten ballen, balken en muren met een gat
##           over het veld komen. De lanceerplekken lichten eerst op.
## - gates:  vlieg in volgorde door de gates (geen verplichte tricks meer; lange parcoursen)
##           (Roll, Front Flip … Corkscrew). Later moet dat vlak vóór de gate.
## - laser:  laser-parkour: een baan van laserwanden (onder/over, slalom, een gat in een net,
##           draaiende en bewegende lasers) naar de groene ring aan het eind.
## - exam:   gates én ontwijken tegelijk.
## Eén aanraking (of te hoog, of de tijd op) = opnieuw. Lukt het, dan gaat het volgende level open.
##
## Geen resets: na een level (gehaald of niet) bouwt de dojo het volgende op en vlieg je naar de
## rode markering om het te starten. Sensei Kaito geeft tips (tekst, en spraak als die aan staat).
##
## Botsingen rekenen we zelf uit (bol tegen doos/capsule): de obstakels hebben geen physics.

const MAX_LEVEL := 100
const R_DRONE := 0.14
const HALF := DojoMap.HALF
const CEIL := 24.0
const MARK_R := 2.2
const MARK_H := 9.0
const BEAM_R := 0.05
const RETRY_DELAY := 1.3
const NEXT_DELAY := 1.6

## Tricks voor de trick-gates, met het level waarop ze erbij komen (geen tricks vóór level 10).
const TRICKS := [["Roll", 10], ["Front Flip", 13], ["Back Flip", 18], ["360 Yaw", 24],
	["Barrel Roll", 31], ["Split-S", 40], ["Power Loop", 48], ["Reverse Split-S", 57],
	["Matty Flip", 67], ["Corkscrew", 78]]
const TRICK_FROM := 10
const BELTS := [["WHITE BELT", Color(0.95, 0.95, 0.95)], ["YELLOW BELT", Color(1.0, 0.85, 0.2)],
	["GREEN BELT", Color(0.35, 0.9, 0.4)], ["BROWN BELT", Color(0.75, 0.45, 0.2)], ["BLACK BELT", Color(1.0, 0.3, 0.25)]]

var session: FlightSession
var drone: Drone
var hud: HUD
var s := 1.0
var lv := 1
## Hoe lang de drone al ergens op staat (Laser-ontwijken: landen is af)
var _land_t := 0.0
var kind := "dodge"
var d := 0.0
var god := false  # tests: nooit falen

var started := false
var over := false
var won := false
var mark_p := Vector3.ZERO
var _mark: Node3D
var _first_load := true
## Oefenmodus: "" = de 100 levels; "dodge" = Laser Survival (eindeloos, lasers blijven staan),
## "gates" = Endless Gates (rondes), "laser" = Parkour Run (rondes).
var practice := ""
var _gate_total := 0
var lane_xf := Transform3D.IDENTITY
var _in_lane := false
var _finish_warned := false
var sensei: Sensei
var _seen_kinds := {}
var _seen_tricks := {}
var run_t := 0.0
var time_limit := 0.0
var fail_reason := ""
var wait_t := 0.0
var attempts := 0
var _rng := RandomNumberGenerator.new()
var _root: Node3D
var _box: BoxMesh
var _cyl: CylinderMesh
var _ball: SphereMesh
var _mats := {}

# ontwijken
var survive_t := 0.0
var spawn_iv := 1.0
var _spawn_t := 0.0
var speed := 6.0
var projs: Array = []
var launchers: Array = []
var shots: Array = []
var lasers := 0
# gates
var gates: Array = []
var gate_i := 0
var _done_tricks := {}
var trick_window := INF
var _prev_p := Vector3.ZERO

## Opening racing line inspired by MultiGP obstacle design. Positions are in
## dojo units, not a reproduction of a qualifier course or real-world dimensions.
## Start/finish, S-slalom, sweeping climb, high flyover, angled dive, tight return corner.
const RACE_CENTERS := [
	Vector3(0, 2.4, 11), Vector3(-4.5, 2.3, 2), Vector3(3.5, 2.6, -6),
	Vector3(0, 2.8, -13), Vector3(9, 3.2, -17), Vector3(16, 4.4, -12),
	Vector3(17, 7.3, -3), Vector3(13, 10.0, 6), Vector3(5, 10.0, 9),
	Vector3(-8, 7.3, 8), Vector3(-15, 3.5, 3), Vector3(-17, 2.5, 12),
	Vector3(-10, 2.4, 17), Vector3(-3.5, 2.4, 17),
]
const RACE_GATE_SIZE := 2.65
const RACE_HINGE := RACE_GATE_SIZE * 0.5 + 0.09
const RACE_CORNER_SLOT := 4
const RACE_DIVE_SLOT := 9
var race_waiting_line := false
var race_length := 0.0
var race_last_lap := 0.0
var race_supports: Array[Dictionary] = []
var race_next_centers: Array[Vector3] = []
## Plan van de volgende ronde: per gate {p, b (Basis, optioneel), linked, shared, legs, extra, flag}.
var race_next_plan: Array[Dictionary] = []
var race_fallbacks := 0
var race_tries := 0
var gate_fallbacks := 0
var _cluster := 0
## Zachte ghost-gates van de volgende ronde (verschijnen na gate 12)
var _race_ghost: Node3D
## Halve gate + rand: afstand van het midden tot een gedeelde scharnierbalk (per parcours).
var _hinge := RACE_GATE_SIZE * 0.5 + 0.09
const RACE_COUNT := 14
const RACE_START := Vector3(0, 2.4, 11)
var race_next_slot := 1
# laser
var beams: Array = []
var finish_z := 0.0
var lane := 6.0
var lane_h := 6.0

var ui: DojoHUD


func setup(sess: FlightSession) -> void:
	session = sess
	drone = sess.drone
	hud = sess.hud
	# Dojo: geen OSD-info rechtsonder (spanning, mAh, link, bron)
	hud.osd_right.visible = false
	s = sess.level.s
	lv = clampi(int(sess.level_def.get("dojo_level", 1)), 1, MAX_LEVEL)
	practice = String(sess.level_def.get("dojo_practice", ""))


func _ready() -> void:
	_box = BoxMesh.new()
	_box.size = Vector3.ONE
	_cyl = CylinderMesh.new()
	_cyl.top_radius = 0.5
	_cyl.bottom_radius = 0.5
	_cyl.height = 1.0
	_cyl.radial_segments = 8
	_cyl.rings = 1
	_ball = SphereMesh.new()
	_ball.radius = 0.5
	_ball.height = 1.0
	_ball.radial_segments = 16
	_ball.rings = 8
	drone.infinite_battery = true
	hud.set_time_visible(false)
	hud.set_progress_visible(false)
	session.combo.trick_performed.connect(_on_trick)
	drone.crashed.connect(func(_i: float) -> void:
		if started and not over:
			_fail("CRASHED"))
	ui = DojoHUD.new()
	ui.g = self
	add_child(ui)
	sensei = Sensei.new()
	add_child(sensei)
	sensei.say("Welcome, young pilot. In this dojo there are no guns. Only you, your sticks and your patience.")
	_load_level(lv)


# ================================================================== levels

static func kind_of(n: int) -> String:
	if n % 10 == 0:
		return "exam"
	return ["dodge", "gates", "laser"][(n - 1) % 3]


static func belt(n: int) -> Array:
	return BELTS[clampi((n - 1) / 20, 0, 4)]


func title() -> String:
	if practice != "":
		return {"dodge": "LASER SURVIVAL", "gates": "ENDLESS GATES", "laser": "PARKOUR RUN"}[practice]
	match kind:
		"dodge":
			return "DODGE"
		"gates":
			return "GATES"
		"laser":
			return "LASER PARKOUR"
	return "BLACK BELT EXAM" if lv == MAX_LEVEL else "EXAM"


func task() -> String:
	match practice:
		"dodge":
			return "Lasers keep firing and never switch off. Your space gets smaller and smaller. How long do you last?"
		"gates":
			return "Follow the green gate. Each pass builds a new gate for the next lap. The timing gate stays put. Every lap has less time."
		"laser":
			return "Laser course after laser course, each one harder and somewhere else in the dojo."
	match kind:
		"dodge":
			return "Survive %d seconds. Every laser that fires stays on until the level ends: keep finding new space." % int(survive_t)
		"gates":
			return "Fly cleanly through %d gates in order. Touch a gate and the pass doesn't count." % gates.size()
		"laser":
			return "Reach the green ring. Don't touch a single laser."
	return "Fly all %d gates while the dojo fires lasers at you." % gates.size()


## Level waar tricks en moeilijkheid op afgestemd zijn (in de oefenmodus volgt het de ronde).
func eff_lv() -> int:
	return lv if practice == "" else 1 + int(d * 99.0)


func best() -> float:
	return float(GameState.dojo_best.get(practice, 0.0))


## Save the time/completed rounds on failure or voluntary exit, without giving
## ordinary trick-run credits or advancing the campaign's belt progression.
func save_practice_record() -> bool:
	if practice == "":
		return false
	var val := run_t if practice == "dodge" else float(lv if won else lv - 1)
	if val <= best():
		return false
	GameState.dojo_best[practice] = val
	GameState.save_game()
	return true


func unlocked() -> int:
	return mini(GameState.dojo_cleared + 1, MAX_LEVEL)


func _clear_level() -> void:
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	(session.level.get_parent() as Node3D).add_child(_root)
	projs.clear()
	launchers.clear()
	shots.clear()
	gates.clear()
	race_supports.clear()
	_race_ghost = null
	race_next_plan.clear()
	race_next_centers.clear()
	race_next_slot = 1
	beams.clear()
	_done_tricks.clear()
	gate_i = 0


func _load_level(n: int) -> void:
	if practice != "":
		lv = maxi(n, 1)
		kind = practice
		d = clampf(0.08 + (lv - 1) * 0.07, 0.0, 1.0) if practice != "dodge" else 0.1
		_rng.seed = int(Time.get_ticks_usec())
		if lv == 1:
			_gate_total = 0
	else:
		lv = clampi(n, 1, MAX_LEVEL)
		kind = kind_of(lv)
		d = float(lv - 1) / float(MAX_LEVEL - 1)
		# Elke poging een andere indeling (zelfde moeilijkheid)
		_rng.seed = 7919 * lv + 13 + attempts * 104729
	_clear_level()
	started = false
	over = false
	won = false
	run_t = 0.0
	lasers = 0
	_finish_warned = false
	lane_xf = Transform3D.IDENTITY
	wait_t = 0.0
	fail_reason = ""
	match kind:
		"dodge":
			_make_dodge(1.0)
		"gates":
			if practice == "gates":
				_make_race_gates()
			else:
				# Gates-levels: twee keer zo lang als eerst
				_make_gates(2.0)
		"laser":
			_make_laser()
		"exam":
			_make_gates(0.85)
			_make_dodge(0.6)
	_make_mark()
	if _first_load or practice == "gates":
		_first_load = false
		_reset_drone()
	_sensei_intro()


func _reset_drone() -> void:
	drone.recovering = 0.0
	drone.reset_to(session.level.spawn_transform)
	drone.input_enabled = true
	_prev_p = drone.global_position
	session.combo.bail()
	session.combo.score = 0


## Rode markering: vlieg erin om het level te starten. Zo hoeft de drone nooit gereset te worden.
func _make_mark() -> void:
	mark_p = lane_xf * Vector3(0, 0, HALF - 3.0) if kind == "laser" else (Vector3(0, 0, HALF - 3.0) if practice == "gates" else Vector3.ZERO)
	_mark = Node3D.new()
	_mark.position = mark_p * s
	_root.add_child(_mark)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = (MARK_R - 0.2) * s
	tm.outer_radius = MARK_R * s
	ring.mesh = tm
	ring.material_override = _mat(Color(1.0, 0.1, 0.08), 3.0)
	ring.position = Vector3(0, 0.06, 0) * s
	_mark.add_child(ring)
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = MARK_R * s
	cm.bottom_radius = MARK_R * s
	cm.height = MARK_H * s
	cm.cap_top = false
	cm.cap_bottom = false
	col.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.1, 0.05, 0.16)
	col.material_override = m
	col.position = Vector3(0, MARK_H * 0.5, 0) * s
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(col)
	# Oefenmodi: geen tekst boven de markering (zo min mogelijk tekst)
	if practice != "":
		return
	var lb := Label3D.new()
	lb.text = "LEVEL %d\n%s" % [lv, title()]
	lb.font_size = 96
	lb.pixel_size = 0.012 * s
	lb.outline_size = 14
	lb.modulate = Color(1.0, 0.35, 0.3)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = Vector3(0, MARK_H + 1.0, 0) * s
	_mark.add_child(lb)


func in_mark() -> bool:
	var p := drone.global_position / s - mark_p
	return Vector2(p.x, p.z).length() < MARK_R and p.y < MARK_H


func _begin() -> void:
	started = true
	run_t = 0.0
	_land_t = 0.0
	_mark.visible = false
	_done_tricks.clear()
	_prev_p = drone.global_position
	Sound.play("arm", 1.2)
	if practice != "gates":
		ui.flash("GO!", belt(lv)[1], 0.8)


# ------------------------------------------------------------------ ontwijken

func _make_dodge(mult: float) -> void:
	survive_t = roundf(lerpf(15.0, 40.0, d)) if practice == "" else INF
	spawn_iv = lerpf(2.4, 0.9, d) / mult
	speed = lerpf(6.0, 14.0, d)
	_spawn_t = 1.0
	time_limit = survive_t
	# Lanceerplekken voor balken en muren: 3 per zijde, in de rand
	for side in 4:
		for k in 3:
			var f := (k - 1) * HALF * 0.55
			var pos: Vector3
			var dir: Vector3
			match side:
				0:
					pos = Vector3(f, 0, -HALF - 0.4)
					dir = Vector3(0, 0, 1)
				1:
					pos = Vector3(f, 0, HALF + 0.4)
					dir = Vector3(0, 0, -1)
				2:
					pos = Vector3(-HALF - 0.4, 0, f)
					dir = Vector3(1, 0, 0)
				_:
					pos = Vector3(HALF + 0.4, 0, f)
					dir = Vector3(-1, 0, 0)
			var mi := _mesh(_box, Color(0.25, 0.2, 0.2), 0.2)
			mi.position = (pos + Vector3(0, 1.6, 0)) * s
			mi.scale = Vector3(1.4 if dir.x == 0.0 else 0.5, 1.2, 1.4 if dir.z == 0.0 else 0.5) * s
			_root.add_child(mi)
			launchers.append({pos = pos, dir = dir, mi = mi, glow = 0.0})


func _dodge_tick(dt: float) -> void:
	if practice == "dodge":
		# Elke 30 s overleefd: de sensei deelt een wijsheid
		if int(run_t / 30.0) > int((run_t - dt) / 30.0):
			sensei.wisdom("thumb")
		# Steeds iets sneller en preciezer gericht, maar de lasers zelf maken het pas echt krap
		d = minf(1.0, 0.1 + run_t / 120.0)
		spawn_iv = maxf(0.7, 1.7 - run_t * 0.012)
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = spawn_iv * _rng.randf_range(0.8, 1.2)
		_queue_shot()
	for sh: Dictionary in shots:
		sh.t = float(sh.t) - dt
		if sh.has("l"):
			var ln: Dictionary = launchers[int(sh.l)]
			ln.glow = maxf(float(ln.glow), 1.0)
		elif sh.has("mi"):
			# Waarschuwingslijn knippert sneller vlak voor hij aangaat
			(sh.mi as MeshInstance3D).visible = fmod(float(sh.t) * (6.0 if float(sh.t) > 0.3 else 14.0), 1.0) < 0.6
		if float(sh.t) <= 0.0:
			_fire(sh)
	shots = shots.filter(func(sh: Dictionary) -> bool: return float(sh.t) > 0.0)
	for ln: Dictionary in launchers:
		ln.glow = maxf(0.0, float(ln.glow) - dt * 3.0)
		var g := float(ln.glow)
		((ln.mi as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.2 + g * 4.0
	var keep: Array = []
	for pr: Dictionary in projs:
		pr.c = (pr.c as Vector3) + (pr.v as Vector3) * dt
		(pr.mi as Node3D).position = pr.c
		var c: Vector3 = pr.c
		if absf(c.x) > (HALF + 14.0) * s or absf(c.z) > (HALF + 14.0) * s:
			(pr.mi as Node3D).queue_free()
			continue
		keep.append(pr)
	projs = keep


func _queue_shot() -> void:
	var r := _rng.randf() if practice == "" else 1.0
	if d > 0.6 and r < 0.12:
		shots.append({l = _rng.randi_range(0, launchers.size() - 1), t = lerpf(1.2, 0.7, d), ty = "wall"})
	elif d > 0.25 and r < 0.3:
		shots.append({l = _rng.randi_range(0, launchers.size() - 1), t = lerpf(0.9, 0.5, d), ty = "bar"})
	else:
		_aim_laser()


## Een laser die dwars door het veld gaat, vlak bij waar je nu bent. Eerst een knipperende
## waarschuwingslijn, dan gaat hij aan en blijft hij aan tot het level klaar is.
func _aim_laser() -> void:
	var p := drone.global_position / s
	var spread := lerpf(3.5, 0.6, d)
	var tgt := p + Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(-spread, spread) * 0.6, _rng.randf_range(-spread, spread))
	tgt = Vector3(clampf(tgt.x, -HALF + 1.0, HALF - 1.0), clampf(tgt.y, 0.15, CEIL - 1.0), clampf(tgt.z, -HALF + 1.0, HALF - 1.0))
	# Op (of vlak boven) de grond is geen veilige plek: dan schiet de laser laag over de mat
	if p.y < 0.8:
		tgt.y = maxf(p.y, 0.12)
	# Richting: meestal vlak, later ook schuin omhoog/omlaag
	var ang := _rng.randf() * TAU
	var dir := Vector3(cos(ang), 0.0 if p.y < 0.8 else _rng.randf_range(-1.0, 1.0) * lerpf(0.05, 0.45, d), sin(ang)).normalized()
	var a := _box_exit(tgt, -dir)
	var b := _box_exit(tgt, dir)
	var line := _mesh(_cyl, Color(1.0, 0.85, 0.3), 1.5)
	_place_beam(line, a * s, b * s, 0.015 * s)
	_root.add_child(line)
	shots.append({a = a, b = b, mi = line, t = lerpf(1.1, 0.55, d), ty = "laser"})


## Waar een lijn vanaf punt p in richting dir het dojo-blok verlaat.
func _box_exit(p: Vector3, dir: Vector3) -> Vector3:
	var t := INF
	for ax in 3:
		var v := dir[ax]
		if absf(v) < 0.0001:
			continue
		var lim := (HALF if ax != 1 else (CEIL if v > 0.0 else 0.0))
		var edge := (lim if v > 0.0 else -lim) if ax != 1 else lim
		t = minf(t, (edge - p[ax]) / v)
	return p + dir * t


func _fire(sh: Dictionary) -> void:
	var sp := speed * s
	if String(sh.ty) == "laser":
		(sh.mi as MeshInstance3D).queue_free()
		_beam(sh.a, sh.b)
		lasers += 1
		Sound.play("ding", 0.5, -4.0)
		return
	var ln: Dictionary = launchers[int(sh.l)]
	var dir: Vector3 = ln.dir
	var side := Vector3(dir.z, 0, -dir.x)
	match String(sh.ty):
		"bar":
			# Lange balk die het hele veld oversteekt: eroverheen of eronderdoor
			var h := _rng.randf_range(1.2, 3.6 + 6.0 * d)
			var mi := _mesh(_box, Color(0.9, 0.2, 0.15), 1.0)
			var half := Vector3(absf(side.x) * HALF + 0.2, 0.25, absf(side.z) * HALF + 0.2)
			mi.scale = half * 2.0 * s
			_root.add_child(mi)
			var c := Vector3((ln.pos as Vector3).x * absf(dir.x), h, (ln.pos as Vector3).z * absf(dir.z)) * s
			projs.append({c = c, v = dir * sp * 0.6, h = half * s, mi = mi})
		"wall":
			# Muur met 2-3 ramen (open, je kijkt erdoorheen): kies zelf je lijn
			var gap := lerpf(3.4, 2.4, d)
			var top := 9.0
			var base := Vector3((ln.pos as Vector3).x * absf(dir.x), 0, (ln.pos as Vector3).z * absf(dir.z))
			var holes: Array = []  # [x, y], gesorteerd op x, niet overlappend
			var want := _rng.randi_range(2, 3)
			for _try in 40:
				if holes.size() >= want:
					break
				var hx := _rng.randf_range(-HALF + 3.0, HALF - 3.0)
				var ok := true
				for h: Array in holes:
					if absf(float(h[0]) - hx) < gap + 1.6:
						ok = false
				if ok:
					holes.append([hx, _rng.randf_range(1.5, 6.0)])
			holes.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
			var parts: Array = []
			var x := -HALF
			for h: Array in holes:
				var hx := float(h[0])
				var hy := float(h[1])
				parts.append([x, hx - gap * 0.5, 0.0, top])
				parts.append([hx - gap * 0.5, hx + gap * 0.5, 0.0, hy - gap * 0.5])
				parts.append([hx - gap * 0.5, hx + gap * 0.5, hy + gap * 0.5, top])
				x = hx + gap * 0.5
			parts.append([x, HALF, 0.0, top])
			for pt: Array in parts:
				var a := float(pt[0])
				var b := float(pt[1])
				var y0 := float(pt[2])
				var y1 := float(pt[3])
				if b - a < 0.05 or y1 - y0 < 0.05:
					continue
				var mid := (a + b) * 0.5
				var half := Vector3(absf(side.x) * (b - a) * 0.5 + absf(dir.x) * 0.2, (y1 - y0) * 0.5, absf(side.z) * (b - a) * 0.5 + absf(dir.z) * 0.2)
				var c := (base + side.abs() * mid + Vector3(0, (y0 + y1) * 0.5, 0)) * s
				var mi := _bamboo(b - a, y1 - y0, side.abs())
				_root.add_child(mi)
				projs.append({c = c, v = dir * sp * 0.45, h = half * s, mi = mi, top = top * s})
			# Gloeiende lijst rond elk raam (alleen de rand, het raam zelf is open)
			for h: Array in holes:
				var hc := base + side.abs() * float(h[0]) + Vector3(0, float(h[1]), 0)
				var t := 0.12
				for e: Array in [[Vector3(0, gap * 0.5, 0), Vector3(gap, t, gap)], [Vector3(0, -gap * 0.5, 0), Vector3(gap, t, gap)],
						[side.abs() * gap * 0.5, Vector3(t, gap, t)], [-side.abs() * gap * 0.5, Vector3(t, gap, t)]]:
					var sz: Vector3 = e[1]
					var rim := _mesh(_box, Color(1.0, 0.18, 0.08), 2.2)  # rood gloeiend kozijn
					rim.scale = Vector3(absf(side.x) * sz.x + absf(dir.x) * 0.45, sz.y, absf(side.z) * sz.z + absf(dir.z) * 0.45) * s
					_root.add_child(rim)
					projs.append({c = (hc + (e[0] as Vector3)) * s, v = dir * sp * 0.45, h = Vector3.ZERO, mi = rim, ghost = true})
	Sound.play("ding", 0.7, -6.0)


## Een stuk bamboemuur (breedte w langs 'along', hoogte h, dojo-eenheden), gecentreerd:
## staande stengels in afwisselende groentinten met knopen, en twee touwbanden dwars.
func _bamboo(w: float, h: float, along: Vector3) -> Node3D:
	var n := Node3D.new()
	var cols := [Color(0.42, 0.62, 0.22), Color(0.55, 0.7, 0.28), Color(0.36, 0.52, 0.2), Color(0.62, 0.68, 0.32)]
	var dia := 0.44
	var cnt := maxi(1, int(round(w / dia)))
	var step := w / float(cnt)
	for i in cnt:
		var x := -w * 0.5 + step * (float(i) + 0.5)
		var hh := h + (0.0 if h < 8.0 else _rng.randf_range(-0.3, 0.25))
		var pole := _mesh(_cyl, cols[(i * 7 + int(x * 3.0)) % cols.size()], 0.0)
		pole.scale = Vector3(step * 0.95, hh, step * 0.95) * s
		pole.position = (along * x + Vector3(0, (hh - h) * 0.5, 0)) * s
		n.add_child(pole)
		# knopen: iets dikkere, lichtere ringen
		var k := 0.9 + fmod(float(i) * 0.37, 0.6)
		while k < hh - 0.2:
			var knot := _mesh(_cyl, Color(0.75, 0.78, 0.45), 0.0)
			knot.scale = Vector3(step * 1.05, 0.07, step * 1.05) * s
			knot.position = (along * x + Vector3(0, -h * 0.5 + k, 0)) * s
			n.add_child(knot)
			k += 1.6
	# touwbanden
	for fy in [0.25, 0.75]:
		if h < 1.2:
			continue
		var rope := _mesh(_box, Color(0.55, 0.38, 0.2), 0.0)
		rope.scale = (along * w + Vector3(0, 0.12, 0) + (Vector3.ONE - along - Vector3.UP) * (step * 1.15)) * s
		rope.position = Vector3(0, -h * 0.5 + h * fy, 0) * s
		n.add_child(rope)
	return n


# ------------------------------------------------------------------ gates

## Rolling queue: the fixed timing gate separates this lap from the next.
## The opening line is known; future gates appear one at a time as old gates pass.
func _make_race_gates() -> void:
	race_waiting_line = true
	race_last_lap = 0.0
	trick_window = INF
	_hinge = RACE_HINGE
	# De openingsronde is per run hetzelfde (lijn leren); daarna is elke ronde nieuw.
	_rng.seed = 424242
	var opening := _race_generate(1)
	_rng.seed = int(Time.get_ticks_usec())
	race_length = _plan_length(opening)
	var count := opening.size()
	for i in count:
		var j := (i + 1) % count
		_make_race_gate(opening, j, 1)
		if j == 0:
			var yaw := (gates.back().node as Node3D).rotation.y
			var p: Vector3 = opening[0].p
			for tile in 8:
				var patch := _mesh(_box, Color(0.93, 0.90, 0.74) if tile % 2 == 0 else Color(0.13, 0.16, 0.19), 0.0)
				patch.basis = Basis(Vector3.UP, yaw)
				patch.position = (p * Vector3(1, 0, 1) + patch.basis.x * (float(tile) - 3.5) * 0.42 + Vector3.UP * 0.055) * s
				patch.scale = Vector3(0.42, 0.025, 0.48) * s
				_root.add_child(patch)
	_race_set_limit()
	_race_visuals()


func _make_race_gate(plan: Array[Dictionary], j: int, lap: int) -> void:
	var e: Dictionary = plan[j]
	var count := plan.size()
	var p: Vector3 = e.p
	var prev: Vector3 = plan[(j + count - 1) % count].p
	var after: Vector3 = plan[(j + 1) % count].p
	_add_gate(p, 0.0, RACE_GATE_SIZE, "", j, _plan_basis(plan, j))
	var gate: Dictionary = gates.back()
	var node := gate.node as Node3D
	gate.race_number = j + 1
	gate.race_lap = 0 if j == 0 else lap
	gate.race_linked = bool(e.get("linked", false))
	gate.race_kind = String(e.get("kind", ""))
	gate.col = Color(1.0, 0.74, 0.27) if j == 0 else (Color(0.95, 0.45, 0.85) if e.get("linked", false) or e.get("pair", false) else Color(0.25, 0.76, 0.92))
	(gate.label as Label3D).text = "START / FINISH" if j == 0 else "%02d" % (j + 1)
	var decor := Node3D.new()
	_root.add_child(decor)
	gate.race_decor = decor
	_add_race_supports(node, decor, int(gate.race_lap), int(e.get("legs", 0)))
	if e.get("flag", false):
		_add_race_flag(node, (p - prev).normalized(), (after - p).normalized(), decor)
	var arrows := Node3D.new()
	decor.add_child(arrows)
	gate.race_arrows = arrows
	if not e.get("linked", false):
		_add_race_arrows(prev, p, arrows)
	# De gedeelde scharnierbalk van een gekoppeld paar: alleen de eerste gate laat hem zien.
	# Zodra die gepasseerd is, laat de tweede hem weer zien (zie _race_replace_gate).
	if e.has("shared"):
		var idx := _nearest_piece(gate, e.shared)
		gate.race_shared_bar = idx
		(gate.pieces[idx].mi as MeshInstance3D).visible = false


## Welk van de vier frame-stukken ligt het dichtst bij een punt (dojo-eenheden)?
func _nearest_piece(gate: Dictionary, world_pt: Vector3) -> int:
	var node := gate.node as Node3D
	var best_i := 0
	var best_d := INF
	for i in gate.pieces.size():
		var c: Vector3 = node.transform * (gate.pieces[i].c as Vector3)
		var dd := c.distance_to(world_pt * s)
		if dd < best_d:
			best_d = dd
			best_i = i
	return best_i


## De stand van een gate in het plan: vast (gekoppelde gates) of langs de vlieglijn.
func _plan_basis(plan: Array[Dictionary], j: int) -> Basis:
	var e: Dictionary = plan[j]
	if e.has("b"):
		return e.b
	var count := plan.size()
	var p: Vector3 = e.p
	var prev: Vector3 = plan[(j + count - 1) % count].p
	var after: Vector3 = plan[(j + 1) % count].p if (j + 1 < count or count == RACE_COUNT) else p + (p - prev)
	var t := ((p - prev).normalized() + (after - p).normalized())
	var flat := Vector3(t.x, 0, t.z)
	if flat.length() < 0.05:
		flat = Vector3(p.x - prev.x, 0, p.z - prev.z)
	if flat.length() < 0.05:
		flat = Vector3.FORWARD
	return Basis.looking_at(flat.normalized(), Vector3.UP)


func _plan_length(plan: Array[Dictionary]) -> float:
	var total := 0.0
	for j in plan.size():
		total += (plan[j].p as Vector3).distance_to(plan[(j + 1) % plan.size()].p) + float(plan[j].get("extra", 0.0))
	return total


## Een nieuwe gesloten ronde: start/finish blijft staan, de rest wordt elke ronde opnieuw
## opgebouwd uit bouwstenen. Na het eerste lap steeds iets moeilijker.
func _race_generate(lap: int) -> Array[Dictionary]:
	var dd := clampf(float(lap - 1) / 12.0, 0.0, 1.0)
	for attempt in 120:
		race_tries += 1
		var plan := _course_try(RACE_START, Vector3.FORWARD, RACE_COUNT - 1, dd, true)
		if plan.size() == RACE_COUNT and _plan_clear(plan, true):
			return plan
	race_fallbacks += 1
	# Noodplan (zelden nodig): het oude vaste rondje, zonder gekoppelde gates
	var fallback: Array[Dictionary] = []
	for c: Vector3 in RACE_CENTERS:
		fallback.append({p = c})
	fallback[0].b = Basis.looking_at(Vector3.FORWARD, Vector3.UP)
	return fallback


## Bouw een parcours van n gates vanaf `start` in richting `f`. Met `closed` komt het eerste
## element (de start/finish) vooraan en draaien de laatste gates terug naar de start.
func _course_try(start: Vector3, f: Vector3, n: int, dd: float, closed: bool) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	if closed:
		plan.append({p = start, b = Basis.looking_at(f, Vector3.UP)})
	var c := start
	var after_linked := true
	var pref := 1.0 if _rng.randf() < 0.5 else -1.0
	var budget := n - (2 if closed else 0)
	var added := 0
	while added < budget:
		# Per bouwsteen een paar pogingen; alleen plekken die binnen de dojo en vrij liggen
		var ok := false
		for tries in 14:
			var ang := _rng.randf_range(-0.55, 0.55) if after_linked else deg_to_rad(_rng.randf_range(50.0, 115.0)) * (pref if tries < 7 else -pref)
			# Racecircuit: de eerste gate staat recht voor de finish (zie je meteen als je over de lijn bent)
			var first := closed and added == 0
			if first:
				ang = 0.0
			var nf := f.rotated(Vector3.UP, ang)
			nf = Vector3(nf.x, 0, nf.z).normalized()
			var res := _module("single" if first else _pick_module(dd, budget - added), c, nf, dd)
			if not _spots_free(plan, res.gates, closed):
				continue
			_cluster += 1
			for e: Dictionary in res.gates:
				e.cl = _cluster
				plan.append(e)
			added += res.gates.size()
			c = res.c
			f = res.f
			after_linked = res.linked
			if _rng.randf() < 0.65:
				pref = -pref
			ok = true
			break
		if not ok:
			return []
	if closed:
		# Terug naar de start/finish: een of twee gates met een knik, de laatste recht ervoor
		var rem := RACE_COUNT - plan.size()
		var ok := false
		for tries in 14:
			var tail: Array[Dictionary] = []
			var pf := Vector3(_rng.randf_range(-6.0, 6.0), _rng.randf_range(2.4, 4.0), 17.5)
			for k in range(maxi(rem - 1, 0)):
				var t := float(k + 1) / float(rem)
				var m := c.lerp(pf, t)
				var side := (pf - c).cross(Vector3.UP).normalized()
				m += side * _rng.randf_range(2.5, 5.5) * (1.0 if (k + tries) % 2 == 0 else -1.0)
				m.y = clampf(m.y + _rng.randf_range(-1.0, 1.5), 2.2, 12.0)
				tail.append({p = m})
			if rem >= 1:
				tail.append({p = pf})
			if _spots_free(plan, tail, false):
				plan.append_array(tail)
				ok = true
				break
		if not ok:
			return []
	return plan


## Liggen de nieuwe gates binnen de dojo en ver genoeg van alle andere (en van de startlijn)?
func _spots_free(plan: Array[Dictionary], add: Array, keep_start_clear: bool) -> bool:
	for i in add.size():
		var e: Dictionary = add[i]
		var p: Vector3 = e.p
		if absf(p.x) > 18.5 or absf(p.z) > 18.5 or p.y < 1.8 or p.y > 16.0:
			return false
		if keep_start_clear and p.distance_to(RACE_START) < 6.0 and p.z > RACE_START.z - 2.0:
			return false
		for k in plan.size():
			if (plan[k].p as Vector3).distance_to(p) < 3.6:
				return false
		for k in i:
			if not e.get("linked", false) and (add[k].p as Vector3).distance_to(p) < 3.6:
				return false
	return true


## Hoe dicht een punt bij de rand ligt (hoger = slechter).
func _wall_score(p: Vector3) -> float:
	return maxf(absf(p.x), absf(p.z))


func _pick_module(dd: float, left: int) -> String:
	var opts := [["single", 2.0], ["corner", 2.4], ["chicane", 1.4]]
	if dd >= 0.05:
		opts.append(["dive", 1.3])
	if dd >= 0.15:
		opts.append(["hairpin", 1.4])
	if dd >= 0.45:
		opts.append(["stack", 0.9])
	# Clusters van 3 en 4 gekoppelde gates
	if left >= 3:
		opts.append(["zigzag", 1.2])
		opts.append(["dive3", 1.0 if dd >= 0.05 else 0.5])
	if left >= 4 and dd >= 0.12:
		opts.append(["diamond", 1.0])
	# Geïnspireerd op echte time-trial-banen: twee parallelle gates onder 45° en een
	# U-bocht om een vlag
	if dd >= 0.08:
		opts.append(["angle45", 1.0])
	if left >= 3 and dd >= 0.1:
		opts.append(["flagturn", 1.0])
	if left < 2:
		return "single"
	var tot := 0.0
	for o: Array in opts:
		tot += float(o[1])
	var r := _rng.randf() * tot
	for o: Array in opts:
		r -= float(o[1])
		if r <= 0.0:
			return String(o[0])
	return "single"


## Eén bouwsteen. Geeft {gates, c (nieuw beginpunt), f (nieuwe richting), linked}.
## Gekoppelde gates delen één balk (het scharnier), zoals echte LED-gates die tegen elkaar staan.
func _module(mod: String, c: Vector3, f: Vector3, dd: float) -> Dictionary:
	var up := Vector3.UP
	var r := f.cross(up).normalized()
	var sgn := 1.0 if _rng.randf() < 0.5 else -1.0
	var hg := _hinge
	var y := _rng.randf_range(2.2, 4.5 + 7.0 * dd)
	var a := c + f * _rng.randf_range(6.0, 8.5)
	a.y = y
	var ba := Basis.looking_at(f, up)
	match mod:
		"chicane":
			var p1 := c + f * 5.0 + r * sgn * 2.6
			p1.y = y
			var p2 := p1 + f * 4.6 - r * sgn * 5.2
			p2.y = clampf(y + _rng.randf_range(-1.0, 1.5), 2.2, 14.0)
			return {gates = [{p = p1}, {p = p2, flag = true}], c = p2, f = f, linked = false}
		"corner":
			# 90°: door de eerste, meteen haaks opzij door de tweede
			var hinge := a + r * sgn * hg
			var b := hinge + f * hg
			var side := int(signf((hinge - a).dot(ba.x)))
			return {gates = [{p = a, b = ba, legs = side, pair = true},
				{p = b, b = Basis.looking_at(r * sgn, up), shared = hinge, linked = true, extra = 1.5, kind = "corner"}],
				c = b, f = r * sgn, linked = true}
		"dive":
			# Hoog door de eerste, dan omlaag door de liggende gate eronder
			a.y = _rng.randf_range(5.5, 6.5 + 6.0 * dd)
			var hinge := a - up * hg
			var b := hinge + f * hg
			var nc := b - up * 2.5
			nc.y = maxf(nc.y, 2.2)
			return {gates = [{p = a, b = ba, pair = true},
				{p = b, b = Basis.looking_at(Vector3.DOWN, f), shared = hinge, linked = true, legs = 2, free_exit = true, extra = 2.0, kind = "dive"}],
				c = nc, f = f, linked = true}
		"hairpin":
			# Twee gates naast elkaar: erdoor, 180° omdraaien en terug door de buurgate
			var hinge := a + r * sgn * hg
			var b := a + r * sgn * hg * 2.0
			var side := int(signf((hinge - a).dot(ba.x)))
			return {gates = [{p = a, b = ba, legs = side, pair = true},
				{p = b, b = Basis.looking_at(-f, up), shared = hinge, linked = true, extra = 7.0, kind = "hairpin"}],
				c = b, f = -f, linked = true}
		"stack":
			# Twee gates op elkaar: onderdoor, dan in een loop terug door de bovenste
			a.y = _rng.randf_range(1.9, 2.6)
			var hinge := a + up * hg
			var b := a + up * hg * 2.0
			return {gates = [{p = a, b = ba, pair = true},
				{p = b, b = Basis.looking_at(-f, up), shared = hinge, linked = true, legs = 2, extra = 8.0, kind = "stack"}],
				c = b, f = -f, linked = true}
		"zigzag":
			# Trap van drie: door de eerste, haaks opzij door de tweede, weer haaks vooruit door de derde
			var h1 := a + r * sgn * hg
			var b := h1 + f * hg
			var h2 := h1 + f * hg * 2.0
			var c3 := h2 + r * sgn * hg
			var side := int(signf((h1 - a).dot(ba.x)))
			return {gates = [{p = a, b = ba, legs = side, pair = true},
				{p = b, b = Basis.looking_at(r * sgn, up), shared = h1, linked = true, extra = 1.5, kind = "corner"},
				{p = c3, b = ba, shared = h2, linked = true, extra = 1.5, kind = "zig"}],
				c = c3, f = f, linked = true}
		"dive3":
			# Hoog erdoor, omlaag door de liggende gate, en onderlangs vooruit door de hangende gate
			a.y = _rng.randf_range(5.4, 6.6 + 4.0 * dd)
			var h1 := a - up * hg
			var b := h1 + f * hg
			var h2 := h1 + f * hg * 2.0
			var c3 := h2 - up * hg
			return {gates = [{p = a, b = ba, pair = true},
				{p = b, b = Basis.looking_at(Vector3.DOWN, f), shared = h1, linked = true, legs = 2, extra = 2.0, kind = "dive"},
				{p = c3, b = ba, shared = h2, linked = true, legs = 2, extra = 2.0, kind = "dive3"}],
				c = c3, f = f, linked = true}
		"diamond":
			# Ruit: vier gates rond een vierkant (van boven gezien een ruit). Achter erin, rechts eruit,
			# om de hoek, voor erin, links eruit.
			var m := a + f * hg
			var pa := m - f * hg
			var pb := m + r * sgn * hg
			var pc := m + f * hg
			var pd := m - r * sgn * hg
			return {gates = [{p = pa, b = ba, pair = true},
				{p = pb, b = Basis.looking_at(r * sgn, up), shared = m + (r * sgn - f) * hg, linked = true, extra = 1.5, kind = "corner"},
				{p = pc, b = Basis.looking_at(-f, up), shared = m + (r * sgn + f) * hg, linked = true, extra = 6.0, kind = "diamond"},
				{p = pd, b = Basis.looking_at(-r * sgn, up), shared = m + (f - r * sgn) * hg, linked = true, extra = 1.5, kind = "diamond"}],
				c = pd, f = -r * sgn, linked = true}
		"angle45":
			# Twee parallelle gates onder 45° achter elkaar (time-trial-stijl): schuin erin, rechtdoor eruit
			var f45 := (f + r * sgn).normalized()
			var b45 := Basis.looking_at(f45, up)
			var q1 := c + f * 5.5 + r * sgn * 1.5
			q1.y = y
			var q2 := q1 + f45 * 4.8
			q2.y = y
			return {gates = [{p = q1, b = b45}, {p = q2, b = b45}], c = q2, f = f45, linked = false}
		"flagturn":
			# Lange U-bocht om een vlag (time-trial-stijl): erdoor, ver vooruit om de vlag, parallel terug
			var u2 := a + f * 7.0 + r * sgn * 3.0
			var u3 := a + r * sgn * 6.0
			u3.y = clampf(y + _rng.randf_range(-0.8, 0.8), 2.2, 14.0)
			return {gates = [{p = a, b = ba}, {p = u2, b = Basis.looking_at(r * sgn, up), flag = true},
				{p = u3, b = Basis.looking_at(-f, up)}], c = u3, f = -f, linked = false}
	return {gates = [{p = a, flag = _rng.randf() < 0.3}], c = a, f = f, linked = false}


## Controle van een plan: binnen de dojo, niet te dicht op elkaar, vlieglijnen die passen bij
## hoe de gates staan, en geen lijn dwars door een frame of poot.
func _plan_clear(plan: Array[Dictionary], closed: bool) -> bool:
	var count := plan.size()
	for e: Dictionary in plan:
		var p: Vector3 = e.p
		if absf(p.x) > 19.0 or absf(p.z) > 19.0 or p.y < 1.8 or p.y > 16.0:
			return false
	for i in count:
		for j in range(i + 1, count):
			if (j == i + 1 and plan[j].get("linked", false)) or int(plan[i].get("cl", -1)) == int(plan[j].get("cl", -2)):
				continue
			if (plan[i].p as Vector3).distance_to(plan[j].p) < 3.4:
				return false
	var bases: Array[Basis] = []
	for j in count:
		bases.append(_plan_basis(plan, j))
	var segs: Array = []
	var last := count if closed else count - 1
	for j in last:
		var k := (j + 1) % count
		if plan[k].get("linked", false):
			continue
		var a: Vector3 = plan[j].p
		var b: Vector3 = plan[k].p
		if a.distance_to(b) < 4.5:
			return false
		var dir := (b - a).normalized()
		if not plan[j].get("free_exit", false) and -bases[j].z.dot(dir) < 0.3:
			return false
		if -bases[k].z.dot(dir) < 0.3:
			return false
		segs.append([a * s, b * s])
	var half := _hinge - 0.09
	for j in count:
		var xf := Transform3D(bases[j], (plan[j].p as Vector3) * s)
		var inv := xf.affine_inverse()
		for sg: Array in segs:
			var a: Vector3 = inv * (sg[0] as Vector3)
			var b: Vector3 = inv * (sg[1] as Vector3)
			for side: float in [-1.0, 1.0]:
				if _race_segment_box(a, b, Vector3(0, side * (half + 0.09), 0) * s, Vector3(half + 0.18, 0.09, 0.09) * s):
					return false
				if _race_segment_box(a, b, Vector3(side * (half + 0.09), 0, 0) * s, Vector3(0.09, half, 0.09) * s):
					return false
	return true


## Gehaalde gate verdwijnt. Er komt niets bij: de volgende ronde verschijnt pas in zijn geheel
## als je door de finish gaat (dat was te verwarrend als gates één voor één bijkwamen).
func _race_replace_gate(gate: Dictionary) -> void:
	_race_remove_gate(gate)
	gates.pop_front()
	# Na gate 12: de volgende ronde alvast als zachte ghost-gates laten zien
	if int(gate.race_number) == 12 and _race_ghost == null:
		race_next_plan = _race_generate(lv + 1)
		_race_ghost = Node3D.new()
		_root.add_child(_race_ghost)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.75, 0.8, 1.0, 0.16)
		var half := RACE_GATE_SIZE * 0.5
		var t := 0.18
		for j in range(1, race_next_plan.size()):
			var holder := Node3D.new()
			holder.transform = Transform3D(_plan_basis(race_next_plan, j), (race_next_plan[j].p as Vector3) * s)
			_race_ghost.add_child(holder)
			for k in 4:
				var mi := MeshInstance3D.new()
				mi.mesh = _box
				mi.material_override = gm
				mi.position = (Vector3(0, half + t * 0.5, 0) if k == 0 else Vector3(0, -half - t * 0.5, 0) if k == 1 else Vector3(-half - t * 0.5, 0, 0) if k == 2 else Vector3(half + t * 0.5, 0, 0)) * s
				mi.scale = (Vector3((half + t) * 2.0, t, t) if k < 2 else Vector3(t, half * 2.0, t)) * s
				holder.add_child(mi)
	# The remaining half of a linked obstacle keeps its visible hinge.
	if not gates.is_empty() and gates.front().has("race_shared_bar"):
		var next: Dictionary = gates.front()
		(next.pieces[int(next.race_shared_bar)].mi as MeshInstance3D).visible = true


func _race_remove_gate(gate: Dictionary) -> void:
	var node := gate.node as Node3D
	var decor := gate.race_decor as Node3D
	race_supports = race_supports.filter(func(support: Dictionary) -> bool: return support.owner != node)
	_root.remove_child(node)
	_root.remove_child(decor)
	node.queue_free()
	decor.queue_free()


## Door de finish: meteen een compleet nieuw circuit, met de eerste gate recht voor je.
func _race_complete_lap() -> void:
	var finish: Dictionary = gates.pop_front()
	for g: Dictionary in gates:
		_race_remove_gate(g)
	gates.clear()
	race_last_lap = run_t
	lv += 1
	run_t = 0.0
	# Het plan van de ghost-gates wordt de echte ronde (anders alsnog een nieuw plan)
	if _race_ghost != null:
		_root.remove_child(_race_ghost)
		_race_ghost.queue_free()
		_race_ghost = null
	else:
		race_next_plan = _race_generate(lv)
	race_length = _plan_length(race_next_plan)
	for j in range(1, race_next_plan.size()):
		_make_race_gate(race_next_plan, j, lv)
	gates.append(finish)
	finish.race_style = -1
	var arrows := finish.race_arrows as Node3D
	for child in arrows.get_children():
		arrows.remove_child(child)
		child.queue_free()
	_add_race_arrows(race_next_plan.back().p, race_next_plan.front().p, arrows)
	race_next_slot = 1
	_race_reset_touches()
	_race_set_limit()


func _race_set_limit() -> void:
	# Gradually increase pace, with consistent gate size and line.
	# Iets ruimer: tempo loopt langzamer op (over 30 rondes) en 4 s speling per ronde.
	var pace := lerpf(3.4, 9.0, clampf(float(lv - 1) / 30.0, 0.0, 1.0))
	time_limit = ceilf(race_length / pace + 4.0)


func race_active_index() -> int:
	return gates.size() - 1 if race_waiting_line else gate_i


func _add_race_supports(_node: Node3D, _decor: Node3D, _lap: int, _legs: int) -> void:
	# Gates zweven: geen poten meer (die waren dodelijk en zaten in de weg).
	pass


func _add_race_flag(node: Node3D, incoming: Vector3, outgoing: Vector3, decor: Node3D) -> void:
	# Inside-of-turn flags attached to gates, rather than hidden checkpoints.
	var side := -signf(incoming.cross(outgoing).y)
	if side == 0.0:
		side = 1.0
	var top := node.transform * (Vector3(side * (RACE_GATE_SIZE * 0.5 + 0.12), RACE_GATE_SIZE * 0.5 + 0.18, 0) * s)
	var post := _mesh(_box, Color(0.25, 0.29, 0.31), 0.0)
	post.position = top + Vector3.UP * 0.82 * s
	post.scale = Vector3(0.10, 1.64, 0.10) * s
	decor.add_child(post)
	var panel := _mesh(_box, Color(0.90, 0.63, 0.20), 0.65)
	panel.basis = Basis(Vector3.UP, node.rotation.y)
	panel.position = top + Vector3.UP * 0.95 * s + panel.basis.x * side * 0.40 * s
	panel.scale = Vector3(0.78, 1.22, 0.045) * s
	decor.add_child(panel)


func _add_race_arrows(a: Vector3, b: Vector3, decor: Node3D) -> void:
	var direction := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var sideways := direction.cross(Vector3.UP).normalized()
	var mid := a.lerp(b, 0.54)
	mid.y = 0.060
	for side: float in [-1.0, 1.0]:
		var start := (mid - direction * 0.68 + sideways * side * 0.56) * s
		var end := (mid + direction * 0.27) * s
		var arm := _mesh(_box, Color(0.19, 0.53, 0.57), 0.22)
		var along := end - start
		arm.basis = Basis.looking_at(along.normalized(), Vector3.UP)
		arm.position = (start + end) * 0.5
		arm.scale = Vector3(0.19 * s, 0.025 * s, along.length())
		decor.add_child(arm)


func _make_gates(mult: float) -> void:
	var n := int(lerpf(4.0, 10.0, d) * mult)
	var gsize := lerpf(3.4, 1.7, d)
	var pool: Array = []
	for t: Array in TRICKS:
		if eff_lv() >= int(t[1]):
			pool.append(String(t[0]))
	# Geen verplichte tricks meer bij de gates (puur vliegen)
	var trick_p := 0.0
	trick_window = INF if eff_lv() < 40 else lerpf(6.0, 2.5, (d - 0.4) / 0.6)
	var per_gate := lerpf(9.0, 5.0, d)
	time_limit = 6.0
	_hinge = gsize * 0.5 + 0.09
	var plan: Array[Dictionary] = []
	var heading := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	for attempt in 150:
		plan = _course_try(Vector3(0, 2.0, 0), heading, n, d, false)
		if plan.size() >= n and _plan_clear(plan, false):
			break
		plan = []
	if plan.is_empty():
		gate_fallbacks += 1
		# Noodplan: losse gates op een rondje
		for i in n:
			var ang := TAU * float(i) / float(n)
			plan.append({p = Vector3(sin(ang) * 12.0, 2.5 + 2.0 * d * float(i % 3), cos(ang) * 12.0)})
	for i in plan.size():
		var e: Dictionary = plan[i]
		var trick := ""
		var linked: bool = e.get("linked", false) or e.get("pair", false)
		if not linked and not pool.is_empty() and _rng.randf() < trick_p:
			# Vaker de nieuwste tricks
			var k := pool.size() - 1 - int(pow(_rng.randf(), 1.6) * pool.size())
			trick = String(pool[clampi(k, 0, pool.size() - 1)])
		_add_gate(e.p, 0.0, gsize, trick, i, _plan_basis(plan, i), not e.get("linked", false))
		if e.has("shared"):
			var g: Dictionary = gates.back()
			g.shared_idx = _nearest_piece(g, e.shared)
			(g.pieces[g.shared_idx].mi as MeshInstance3D).visible = false
		time_limit += per_gate + (2.5 if trick != "" else 0.0) + float(e.get("extra", 0.0)) * 0.4
	time_limit = roundf(time_limit)


func _add_gate(pos: Vector3, yaw: float, size: float, trick: String, idx: int, basis: Variant = null, pole_ok: bool = true) -> void:
	var node := Node3D.new()
	node.position = pos * s
	node.rotation.y = yaw
	if basis != null:
		node.basis = basis
	_root.add_child(node)
	var t := 0.18
	var half := size * 0.5
	var pieces: Array = []
	var col := Color(0.3, 0.9, 1.0) if trick == "" else Color(1.0, 0.75, 0.2)
	for k in 4:
		var c: Vector3
		var h: Vector3
		match k:
			0:
				c = Vector3(0, half + t * 0.5, 0)
				h = Vector3(half + t, t * 0.5, t * 0.5)
			1:
				c = Vector3(0, -half - t * 0.5, 0)
				h = Vector3(half + t, t * 0.5, t * 0.5)
			2:
				c = Vector3(-half - t * 0.5, 0, 0)
				h = Vector3(t * 0.5, half, t * 0.5)
			_:
				c = Vector3(half + t * 0.5, 0, 0)
				h = Vector3(t * 0.5, half, t * 0.5)
		var mi := _mesh(_box, col, 1.0)
		mi.position = c * s
		mi.scale = h * 2.0 * s
		node.add_child(mi)
		pieces.append({c = c * s, h = h * s, mi = mi})
	# Geen paal: alle Dojo-gates zweven.
	var lb := Label3D.new()
	lb.text = ("%d" % (idx + 1)) + ("\n" + trick.to_upper() if trick != "" else "")
	lb.font_size = 72
	lb.pixel_size = 0.01 * s
	lb.outline_size = 12
	lb.modulate = col
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = false
	lb.position = Vector3(0, (half + 0.9), 0) * s
	node.add_child(lb)
	gates.append({node = node, half = half * s, pieces = pieces, trick = trick, label = lb, col = col, touch_t = -99.0})


func _gates_tick() -> void:
	if practice == "gates":
		_race_gates_tick()
		return
	var p := drone.global_position
	for i in gates.size():
		var g: Dictionary = gates[i]
		var node := g.node as Node3D
		var cur := i == gate_i
		var done := i < gate_i
		node.visible = not done
		# Gekoppelde gate: de gedeelde balk komt terug zodra de partner gehaald is
		if g.has("shared_idx"):
			(g.pieces[int(g.shared_idx)].mi as MeshInstance3D).visible = i <= gate_i
		var touched := run_t - float(g.touch_t) < 0.6
		var c: Color = Color(1.0, 0.2, 0.15) if touched else (Color(0.4, 1.0, 0.5) if cur and _trick_ok(g) else g.col)
		for pc: Dictionary in g.pieces:
			var m := (pc.mi as MeshInstance3D).material_override as StandardMaterial3D
			m.albedo_color = c
			m.emission = c
			m.emission_energy_multiplier = 2.2 if cur else 0.25
		(g.label as Label3D).modulate = Color(c, 1.0 if cur else 0.5)
		(g.label as Label3D).visible = i <= gate_i + 1
	if gate_i >= gates.size():
		return
	var g: Dictionary = gates[gate_i]
	var node := g.node as Node3D
	var inv := node.global_transform.affine_inverse()
	var a := inv * _prev_p
	var b := inv * p
	if signf(a.z) != signf(b.z) and a.z != 0.0:
		var f := a.z / (a.z - b.z)
		var hit := a.lerp(b, f)
		var h := float(g.half)
		if absf(hit.x) < h and absf(hit.y) < h:
			if run_t - float(g.touch_t) < 0.6:
				Sound.play("ding", 0.5)
				ui.flash("TOUCHED THE GATE: DOESN'T COUNT", Color(1.0, 0.45, 0.3), 1.3)
				sensei.tip("A gate you touch does not count. Come around and pass it cleanly.", "touch", "angry")
			elif _trick_ok(g):
				gate_i += 1
				_gate_total += 1
				_done_tricks.clear()
				Sound.play("gap", 1.0 + 0.05 * gate_i)
				if gate_i >= gates.size():
					if kind == "gates" or kind == "exam":
						_win()
					else:
						ui.flash("ALL GATES! NOW THE GREEN RING", UI.GOOD, 1.0)
				else:
					ui.flash("GATE %d / %d" % [gate_i, gates.size()], UI.GOOD, 0.7)
			else:
				Sound.play("ding", 0.6)
				ui.flash("NEED A %s FIRST!" % String(g.trick).to_upper(), Color(1.0, 0.6, 0.2), 1.4)


## Conservative swept sphere/box check prevents clipping a bar between physics ticks.
func _race_segment_box(a: Vector3, b: Vector3, center: Vector3, half: Vector3) -> bool:
	var expanded := half + Vector3.ONE * R_DRONE * s
	return AABB(center - expanded, expanded * 2.0).intersects_segment(a, b) != null


## Kleurtaal: de gate waar je nu doorheen moet is fel groen, de volgende geel, de derde
## zachter oranje, en alles daarna vaag. Zo zie je de lijn drie gates vooruit.
const RACE_STEP_COLS := [Color(0.36, 1.0, 0.5), Color(1.0, 0.86, 0.2), Color(1.0, 0.5, 0.22), Color(0.55, 0.7, 0.8)]
const RACE_STEP_GLOW := [2.4, 1.3, 0.7, 0.08]
const RACE_STEP_ALPHA := [1.0, 1.0, 0.75, 0.28]


func _race_visuals() -> void:
	if gates.is_empty():
		return
	var current := race_active_index()
	var n := gates.size()
	for i in n:
		var g: Dictionary = gates[i]
		var k := mini((i - current + n) % n, 3)
		var finish := int(g.race_number) == 1
		var touched := k == 0 and run_t - float(g.touch_t) < 0.6
		var style := 9 if touched else k
		if int(g.get("race_style", -1)) == style:
			continue
		g.race_style = style
		var c: Color = Color(1.0, 0.24, 0.13) if touched else RACE_STEP_COLS[k]
		if finish and k == 3:
			c = Color(1.0, 0.74, 0.27)
		var alpha: float = RACE_STEP_ALPHA[k] if not (finish and k == 3) else 0.6
		for piece: Dictionary in g.pieces:
			var mat := (piece.mi as MeshInstance3D).material_override as StandardMaterial3D
			mat.albedo_color = Color(c, alpha)
			mat.emission = c
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
			mat.emission_energy_multiplier = RACE_STEP_GLOW[k]
		(g.race_decor as Node3D).visible = k < 3 or finish
		var label := g.label as Label3D
		label.modulate = Color(c, maxf(alpha, 0.5))
		label.visible = k < 3 or finish


func _race_gates_tick() -> void:
	if gates.is_empty():
		return
	var sweep_start := _prev_p
	var sweep_end := drone.global_position
	# Linked gates can both be crossed in a single fast physics step. Consume
	# only the forward remainder of the sweep, never a skipped or reverse gate.
	for step in 4:
		var crossing: Variant = _race_crossing(sweep_start, sweep_end)
		if crossing == null:
			break
		sweep_start = crossing
	_race_visuals()


func _race_crossing(sweep_start: Vector3, sweep_end: Vector3) -> Variant:
	var index := race_active_index()
	var gate: Dictionary = gates[index]
	var node := gate.node as Node3D
	var inv := node.global_transform.affine_inverse()
	var a := inv * sweep_start
	var b := inv * sweep_end
	for piece: Dictionary in gate.pieces:
		if _race_segment_box(a, b, piece.c, piece.h):
			if run_t - float(gate.touch_t) >= 0.6:
				Sound.play("hit", 1.25, -6.0)
			gate.touch_t = run_t
			break
	# Correct direction only: enter from the positive local Z (back) side.
	if a.z > 0.0 and b.z <= 0.0:
		var hit := a.lerp(b, a.z / (a.z - b.z))
		var clear := float(gate.half) - R_DRONE * s
		if absf(hit.x) < clear and absf(hit.y) < clear and run_t - float(gate.touch_t) >= 0.6:
			var world_hit := node.global_transform * hit
			if race_waiting_line:
				race_waiting_line = false
				gate_i = 0
				run_t = 0.0
				_race_reset_touches()
				Sound.play("checkpoint")
			else:
				_gate_total += 1
				if int(gate.race_number) == 1:
					_race_complete_lap()
					Sound.play("checkpoint")
				else:
					_race_replace_gate(gate)
					Sound.play("gap", 1.0 + 0.025 * (race_next_slot - 2))
			return world_hit
	return null


func _race_reset_touches() -> void:
	for gate: Dictionary in gates:
		gate.touch_t = -99.0


func _trick_ok(g: Dictionary) -> bool:
	var t := String(g.trick)
	if t == "":
		return true
	if not _done_tricks.has(t):
		return false
	return run_t - float(_done_tricks[t]) <= trick_window


func _on_trick(n: String, _p: int) -> void:
	if not started or over:
		return
	_done_tricks[n] = run_t
	# Een Barrel Roll telt ook als Roll
	if n == "Barrel Roll":
		_done_tricks["Roll"] = run_t
	if gate_i < gates.size() and String(gates[gate_i].trick) == n and _trick_ok(gates[gate_i]):
		ui.flash(n.to_upper() + "  ✓", Color(0.4, 1.0, 0.5), 0.8)


# ------------------------------------------------------------------ laser

func _make_laser() -> void:
	lane = lerpf(7.0, 5.0, d)
	lane_h = lerpf(7.0, 10.0, d)
	# Elke baan ligt ergens anders: een van vier richtingen en een stukje opzij
	var yaw := float(_rng.randi_range(0, 3)) * PI * 0.5
	var off := _rng.randf_range(-(HALF - lane - 2.0), HALF - lane - 2.0)
	var bas := Basis(Vector3.UP, yaw)
	lane_xf = Transform3D(bas, bas * Vector3(off, 0, 0))
	_in_lane = true
	var z0 := HALF - 7.0
	finish_z = -HALF + 3.0
	var spacing := lerpf(5.6, 3.6, d)
	var z := z0
	var kinds := ["hbar", "vbars"]
	if d > 0.12:
		kinds.append("net")
	if d > 0.25:
		kinds.append("sweep")
	if d > 0.4:
		kinds.append("mover")
	if d > 0.6:
		kinds.append("double")
	var drift_p := lerpf(0.35, 0.9, d)
	var prev_y := 2.5
	var walls: Array = []
	while z > finish_z + 2.0:
		var k := String(kinds[_rng.randi_range(0, kinds.size() - 1)])
		walls.append(z)
		match k:
			"hbar":
				var y := _rng.randf_range(1.0, lane_h - 1.0)
				var b := _beam(Vector3(-lane, y, z), Vector3(lane, y, z))
				if _rng.randf() < drift_p:
					_drift(b, Vector3.UP, _rng.randf_range(0.6, 1.6), _rng.randf_range(0.25, 0.6))
			"vbars":
				var gap := lerpf(3.4, 1.8, d)
				var x := -lane + _rng.randf_range(0.3, 1.5)
				var drift := _rng.randf() < drift_p
				var sp := _rng.randf_range(0.2, 0.5)
				var ph := _rng.randf() * TAU
				while x < lane:
					var b := _beam(Vector3(x, 0.0, z), Vector3(x, lane_h, z))
					if drift:
						_drift(b, Vector3.RIGHT, minf(1.0, gap * 0.3), sp, ph)
					x += gap + _rng.randf_range(0.0, 0.8)
			"net", "double":
				var hole := lerpf(2.8, 1.6, d)
				var hx := _rng.randf_range(-lane + hole, lane - hole)
				var hy := clampf(prev_y + _rng.randf_range(-2.5, 2.5), hole * 0.5 + 0.5, lane_h - hole * 0.5 - 0.3)
				prev_y = hy
				_net(z, hx, hy, hole)
				if k == "double":
					var z2 := z - spacing * 0.6
					var hx2 := clampf(hx + _rng.randf_range(-4.0, 4.0), -lane + hole, lane - hole)
					var hy2 := clampf(hy + _rng.randf_range(-2.5, 2.5), hole * 0.5 + 0.5, lane_h - hole * 0.5 - 0.3)
					_net(z2, hx2, hy2, hole)
					z = z2
			"sweep":
				var c := Vector3(_rng.randf_range(-lane * 0.4, lane * 0.4), lane_h * 0.5, z)
				var b := _beam(c, c)
				b.rot = lerpf(0.5, 1.6, d) * (1.0 if _rng.randf() < 0.5 else -1.0)
				b.len = lane * 1.1
				b.ang = _rng.randf() * TAU
				b.center = lane_xf * c * s
				b.ax = bas * Vector3.RIGHT
			"mover":
				var b := _beam(Vector3(-lane, lane_h * 0.5, z), Vector3(lane, lane_h * 0.5, z))
				_drift(b, Vector3.UP, (lane_h - 2.0) * 0.5, lerpf(0.8, 1.8, d))
		z -= spacing
	# Gates in de baan, tussen de laserwanden in
	var n_g := 1 + int(d * 3.0)
	var slots := range(walls.size() - 1)
	slots.shuffle()
	slots = slots.slice(0, mini(n_g, slots.size()))
	slots.sort()
	var gsize := lerpf(2.6, 1.7, d)
	var gi := 0
	for si: int in slots:
		var gz := (float(walls[si]) + float(walls[si + 1])) * 0.5
		var gp := Vector3(_rng.randf_range(-lane + gsize, lane - gsize), _rng.randf_range(gsize * 0.5 + 0.6, lane_h - gsize * 0.5 - 0.4), gz)
		_add_gate(lane_xf * gp, yaw, gsize, "", gi)
		gi += 1
	# Zijkanten en plafond van de baan: lange lasers, zodat je er niet omheen vliegt
	var zl := z0 + 2.0
	for sx: float in [-1.0, 1.0]:
		var y := 0.6
		while y < lane_h:
			_beam(Vector3(sx * (lane + 0.2), y, zl), Vector3(sx * (lane + 0.2), y, finish_z), Color(1.0, 0.2, 0.5))
			y += 1.1
	var x := -lane
	while x <= lane + 0.01:
		_beam(Vector3(x, lane_h + 0.2, zl), Vector3(x, lane_h + 0.2, finish_z), Color(1.0, 0.2, 0.5))
		x += 2.0
	_in_lane = false
	# Finish-ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.6 * s
	tm.outer_radius = 1.85 * s
	ring.mesh = tm
	ring.material_override = _mat(Color(0.3, 1.0, 0.45), 2.5)
	ring.transform = Transform3D(bas * Basis(Vector3.RIGHT, PI * 0.5), lane_xf * Vector3(0, lane_h * 0.5, finish_z) * s)
	_root.add_child(ring)
	time_limit = roundf(lerpf(45.0, 32.0, d)) + 4.0 * gates.size()


## Laat een laser langzaam heen en weer bewegen (richting in baan-coördinaten).
func _drift(b: Dictionary, dir: Vector3, amp: float, sp: float, ph: float = -1.0) -> void:
	b.base_a = b.a
	b.base_b = b.b
	b.mv = lane_xf.basis * dir * amp * s
	b.sp = sp
	b.ph = _rng.randf() * TAU if ph < 0.0 else ph


func _net(z: float, hx: float, hy: float, hole: float) -> void:
	var step := 0.9
	var y := 0.45
	while y < lane_h:
		if absf(y - hy) > hole * 0.5:
			_beam(Vector3(-lane, y, z), Vector3(lane, y, z))
		else:
			_beam(Vector3(-lane, y, z), Vector3(hx - hole * 0.5, y, z))
			_beam(Vector3(hx + hole * 0.5, y, z), Vector3(lane, y, z))
		y += step
	var x := -lane + 0.45
	while x < lane:
		if absf(x - hx) > hole * 0.5:
			_beam(Vector3(x, 0.0, z), Vector3(x, lane_h, z))
		else:
			_beam(Vector3(x, 0.0, z), Vector3(x, hy - hole * 0.5, z))
			_beam(Vector3(x, hy + hole * 0.5, z), Vector3(x, lane_h, z))
		x += step
	# Gele rand om het gat
	var h := hole * 0.5
	var cs := [Vector2(hx - h, hy - h), Vector2(hx + h, hy - h), Vector2(hx + h, hy + h), Vector2(hx - h, hy + h)]
	for k in 4:
		var p0: Vector2 = cs[k]
		var p1: Vector2 = cs[(k + 1) % 4]
		var m := _mesh(_cyl, Color(1.0, 0.9, 0.3), 2.0)
		_place_beam(m, lane_xf * Vector3(p0.x, p0.y, z) * s, lane_xf * Vector3(p1.x, p1.y, z) * s, 0.03 * s)
		_root.add_child(m)


func _beam(a: Vector3, b: Vector3, col: Color = Color(1.0, 0.08, 0.06)) -> Dictionary:
	var mi := _mesh(_cyl, col, 1.1 if col.g < 0.15 else 0.7)
	_root.add_child(mi)
	if _in_lane:
		a = lane_xf * a
		b = lane_xf * b
	var bm := {a = a * s, b = b * s, mi = mi}
	_place_beam(mi, bm.a, bm.b, BEAM_R * s)
	beams.append(bm)
	return bm


func _place_beam(mi: MeshInstance3D, a: Vector3, b: Vector3, r: float) -> void:
	var dv := b - a
	var l := maxf(dv.length(), 0.001)
	var y := dv / l
	var x := y.cross(Vector3.FORWARD) if absf(y.dot(Vector3.FORWARD)) < 0.9 else y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x * r * 2.0, y * l, z * r * 2.0), (a + b) * 0.5)


func _laser_tick() -> void:
	var t := run_t
	for bm: Dictionary in beams:
		if bm.has("rot"):
			var ang := float(bm.ang) + float(bm.rot) * t
			var off := ((bm.ax as Vector3) * cos(ang) + Vector3.UP * sin(ang)) * float(bm.len) * s
			bm.a = (bm.center as Vector3) - off
			bm.b = (bm.center as Vector3) + off
			_place_beam(bm.mi, bm.a, bm.b, BEAM_R * s)
		elif bm.has("mv"):
			var o := (bm.mv as Vector3) * sin(t * float(bm.sp) + float(bm.ph))
			bm.a = (bm.base_a as Vector3) + o
			bm.b = (bm.base_b as Vector3) + o
			_place_beam(bm.mi, bm.a, bm.b, BEAM_R * s)
	if started and not over and (lane_xf.affine_inverse() * (drone.global_position / s)).z < finish_z:
		if gate_i >= gates.size():
			_win()
		elif not _finish_warned:
			_finish_warned = true
			ui.flash("PASS ALL GATES FIRST!", Color(1.0, 0.6, 0.2), 1.4)


# ================================================================== lus

func _physics_process(dt: float) -> void:
	if over:
		wait_t -= dt
		if wait_t <= 0.0:
			if won:
				_load_level(lv + 1 if practice != "" else mini(lv + 1, MAX_LEVEL))
			else:
				attempts += 1
				_load_level(1 if practice != "" else lv)
		return
	if kind == "laser":
		_laser_tick()
	if not started:
		_wait_start()
		_prev_p = drone.global_position
		return
	run_t += dt
	if practice == "gates" and not race_waiting_line and run_t >= time_limit:
		_fail("TIME'S UP")
		return
	if kind == "dodge" or kind == "exam":
		_dodge_tick(dt)
	if kind == "gates" or kind == "exam" or (kind == "laser" and not gates.is_empty()):
		_gates_tick()
	_check_hits()
	if kind == "dodge" and run_t >= survive_t and not over:
		_win()
	elif kind != "dodge" and run_t >= time_limit and not over and not (practice == "gates" and race_waiting_line):
		_fail("TIME'S UP")
	_prev_p = drone.global_position
	session.combo.score = lv


## Free-flight between lessons must never interpret flight axes or UI navigation
## actions as level selection. Only a confirmed choice in the paused menu does that.
func _wait_start() -> void:
	if drone.armed and in_mark():
		_begin()


func select_level(n: int) -> bool:
	if practice != "" or n < 1 or n > unlocked():
		return false
	attempts = 0
	_load_level(n)
	_reset_drone()
	return true


func _sdf_box(p: Vector3, c: Vector3, h: Vector3) -> float:
	var q := (p - c).abs() - h
	return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _check_hits() -> void:
	var p := drone.global_position
	var r := R_DRONE * s
	for pr: Dictionary in projs:
		if bool(pr.get("ghost", false)):
			continue
		if pr.has("r"):
			if p.distance_to(pr.c) < float(pr.r) + r:
				_fail("HIT BY A BALL")
				return
		elif pr.has("top") and p.y > float(pr.top) and _sdf_box(Vector3(p.x, (pr.c as Vector3).y, p.z), pr.c, pr.h) < r:
			_fail("OVER THE WALL")  # over een muur heen vliegen is vals spelen
			return
		elif _sdf_box(p, pr.c, pr.h) < r:
			_fail("HIT BY A BEAM" if (pr.h as Vector3).y < 0.4 * s else "HIT THE WALL")
			return
	# Lasers: het midden van de drone én elke propeller (met zijn eigen straal) telt, en ook
	# het punt halverwege de vorige physics-stap (snel door een laser heen schieten telt ook).
	var pts: Array = [[p, r], [p.lerp(_prev_p, 0.5), r]]
	var pr_r := drone.build.size_m() * 0.24
	for prop: Node3D in drone._props:
		if is_instance_valid(prop):
			pts.append([prop.global_position, pr_r])
	for bm: Dictionary in beams:
		for pt: Array in pts:
			if _seg_dist(pt[0], bm.a, bm.b) < BEAM_R * s + float(pt[1]):
				_fail("TOUCHED A LASER")
				return
	if practice == "gates":
		for support in race_supports:
			if int(support.lap) > lv:
				continue
			if _race_segment_box(_prev_p, p, support.c, support.h):
				_fail("HIT THE GATE SUPPORT")
				return
	else:
		for i in range(gate_i, gates.size()):
			var g: Dictionary = gates[i]
			var lp := (g.node as Node3D).global_transform.affine_inverse() * p
			for pc: Dictionary in g.pieces:
				if _sdf_box(lp, pc.c, pc.h) < r:
					if run_t - float(g.touch_t) > 0.6:
						Sound.play("hit", 1.4, -6.0)
					g.touch_t = run_t
	# Te hoog is af; de muren van de dojo niet (je mag er gewoon even buiten komen).
	if p.y > CEIL * s:
		_fail("TOO HIGH")
		return
	# Laser-ontwijken: landen of ergens op blijven staan (vloer, paal, rand, muur) is af.
	# Een korte tik (stuiteren) mag; langer dan 0,3 s contact telt als landen.
	if kind == "dodge":
		if absf(p.x) > (HALF + 1.6) * s or absf(p.z) > (HALF + 1.6) * s:  # voorbij de echte muur (op HALF + 0,9)
			_fail("LEFT THE DOJO")
			return
		var step := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
		_land_t = _land_t + step if drone.touching else 0.0
		if _land_t > 0.3:
			_fail("LANDED")


func _fail(reason: String) -> void:
	if over or god:
		return
	over = true
	won = false
	fail_reason = reason
	wait_t = RETRY_DELAY
	if practice != "":
		var rec := save_practice_record()
		var res := ("SURVIVED %.1f s · %d LASERS" % [run_t, lasers]) if practice == "dodge" else ("%d ROUNDS · %d GATES" % [lv - 1, _gate_total])
		fail_reason = reason + "   ·   " + res + ("   ·   NEW BEST!" if rec else "")
		wait_t = 0.8 if practice == "gates" else RETRY_DELAY + 1.2
	Sound.play("crash", 1.0)
	ui.fail()
	# Landen/te hoog/buiten de dojo = boos; geraakt = huilen
	sensei.fail_mood = "angry" if reason in ["LANDED", "TOO HIGH", "LEFT THE DOJO", "OVER THE WALL"] else "cry"
	sensei.fail_tip(reason)


func _win() -> void:
	if over:
		return
	over = true
	won = true
	wait_t = NEXT_DELAY
	attempts = 0
	if practice != "":
		Sound.play("checkpoint")
		ui.flash("ROUND %d CLEAR" % lv, UI.GOOD, NEXT_DELAY)
		sensei.react("thumb", 1.6)
		if practice == "gates":
			wait_t = 0.6
		return
	var first := lv > GameState.dojo_cleared
	if first:
		GameState.dojo_cleared = lv
		GameState.save_game()
	Sound.play("fanfare" if lv % 10 == 0 or lv == MAX_LEVEL else "checkpoint")
	var nb := lv % 20 == 0
	ui.flash(("%s EARNED!" % belt(lv + 1)[0]) if nb and lv < MAX_LEVEL else ("DOJO MASTERED!" if lv == MAX_LEVEL else "LEVEL %d CLEAR" % lv), UI.GOOD, NEXT_DELAY)
	if nb and lv < MAX_LEVEL:
		sensei.say("A new belt. Wear it with humility, and keep training.", "laugh")
	elif lv == MAX_LEVEL:
		sensei.say("There is nothing left for me to teach you. Now you teach yourself.", "laugh")
	else:
		if kind == "dodge" and _rng.randf() < 0.5:
			sensei.wisdom("thumb")
		else:
			sensei.say(["Good.", "Your hands are learning.", "Better. Again.", "Calm. That was calm.", "Hm. Not bad."][_rng.randi_range(0, 4)], "thumb")


## Tips van de sensei bij het begin van een level: per soort level en per nieuwe trick.
func _sensei_intro() -> void:
	if practice != "" and not _seen_kinds.has("p_" + practice):
		_seen_kinds["p_" + practice] = true
		_seen_kinds[kind] = true
		match practice:
			"dodge":
				sensei.say("Here the lasers never switch off. Your space gets smaller and smaller. Use every corner and all of the height.")
			"gates":
				sensei.say("Follow the green gate. Each gate you pass builds another for your next lap. The timing gate stays in place. Smooth turns and a clean dive will save more time than frantic sticks.")
			"laser":
				sensei.say("Course after course, each one somewhere else. Read the lasers before you enter.")
		return
	if not _seen_kinds.has(kind):
		_seen_kinds[kind] = true
		match kind:
			"dodge":
				sensei.say("Each laser that fires stays on until you finish. Do not fly into old mistakes: keep space around you, and use the height.")
			"gates":
				sensei.say("Gates. A gate you touch does not count. Look through the next gate before you reach this one.")
			"laser":
				sensei.say("Lasers. Slow is smooth, smooth is fast. Small corrections on the right stick.")
			"exam":
				sensei.say("An exam. Breathe. Everything you learned, all at once.")
		return
	for g: Dictionary in gates:
		var t := String(g.trick)
		if t != "" and not _seen_tricks.has(t):
			_seen_tricks[t] = true
			sensei.say(Sensei.TRICK_TIPS.get(t, "A new trick: %s. Do it before the gate." % t))
			return
	if lv == 40 and kind != "laser":
		sensei.say("From now on the trick must come just before the gate. Not long before.")


# ================================================================== helpers

func _mat(col: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


func _mesh(mesh: Mesh, col: Color, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	# Eigen materiaal voor gates en lanceerplekken (die kleuren verspringen), gedeeld voor de rest
	var key := "%s_%.2f" % [col.to_html(), glow]
	if mesh == _cyl or mesh == _ball:
		if not _mats.has(key):
			_mats[key] = _mat(col, glow)
		mi.material_override = _mats[key]
	else:
		mi.material_override = _mat(col, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ================================================================== HUD

class DojoHUD:
	extends CanvasLayer
	var g: DojoTraining
	var _c: Control
	var _msg := ""
	var _msg_col := Color.WHITE
	var _msg_t := 0.0
	var _fail_t := -1.0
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

	func fail() -> void:
		_fail_t = 0.0

	func _process(dt: float) -> void:
		_msg_t -= dt
		if _fail_t >= 0.0:
			_fail_t += dt
			if not g.over:
				_fail_t = -1.0
		# De sensei huilt (of is boos) in zijn intercom zolang je af bent
		if g.sensei != null:
			g.sensei.fail_on = _fail_t >= 0.0
		_c.queue_redraw()

	func _text(p: Vector2, t: String, size: int, col: Color, outline: int = 6) -> void:
		var f := ThemeDB.fallback_font
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := p - Vector2(w * 0.5, 0)
		if outline > 0:
			_c.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.8 * col.a))
		_c.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

	func _draw_hud() -> void:
		var sz := _c.size
		var cx := sz.x * 0.5
		var b: Array = DojoTraining.belt(g.lv)
		var col: Color = b[1]
		if g.practice != "":
			# Oefenmodi: alleen één kleine regel bovenin, geen kader of titel
			var line := ""
			match g.practice:
				"dodge":
					line = ("%.1f s   ·   BEST %.1f s" % [g.run_t, g.best()]) if g.started else ("BEST %.1f s" % g.best())
				"gates":
					if g.started and not g.gates.is_empty():
						var active := g.race_active_index()
						var n := int(g.gates[active].race_number)
						line = "START" if g.race_waiting_line else ("FINISH" if n == 1 else "%02d / %02d" % [n, g.gates.size()]) + "   ·   %.1f s" % maxf(0.0, g.time_limit - g.run_t)
					else:
						line = "LAP %d   ·   BEST %d" % [g.lv, maxi(int(g.best()), g.lv - 1)]
				_:
					line = ("ROUND %d   ·   %.0f s" % [g.lv, maxf(0.0, g.time_limit - g.run_t)]) if g.started else ("ROUND %d   ·   BEST %d" % [g.lv, int(g.best())])
			_text(Vector2(cx, 30), line, 18, Color(1, 1, 1, 0.75))
			_draw_mark_hint(sz, cx)
			return
		var pr := Rect2(cx - 260, 14, 520, 96)
		_c.draw_rect(pr, Color(0.05, 0.02, 0.02, 0.65))
		_c.draw_rect(pr, Color(col, 0.8), false, 2.0)
		if g.practice == "":
			_c.draw_rect(Rect2(pr.position + Vector2(0, pr.size.y - 6), Vector2(pr.size.x * float(g.lv) / DojoTraining.MAX_LEVEL, 6)), col)
			_text(Vector2(cx, 40), "DOJO  ·  LEVEL %d / %d  ·  %s" % [g.lv, DojoTraining.MAX_LEVEL, b[0]], 18, col)
		elif g.practice == "dodge":
			_text(Vector2(cx, 40), "DOJO PRACTICE  ·  BEST %.1f s" % g.best(), 18, col)
		elif g.practice == "gates":
			_text(Vector2(cx, 40), "DOJO RACING  |  LAP %d  |  BEST %d" % [g.lv, maxi(int(g.best()), g.lv - 1)], 18, col)
		else:
			_text(Vector2(cx, 40), "DOJO PRACTICE  ·  ROUND %d  ·  BEST %d" % [g.lv, int(g.best())], 18, col)
		_text(Vector2(cx, 78), g.title(), 32, Color.WHITE)
		# Status
		var st := ""
		if g.started:
			match g.kind:
				"dodge":
					if g.practice == "dodge":
						st = "TIME  %.1f s   ·   LASERS %d" % [g.run_t, g.lasers]
					else:
						st = "SURVIVE  %.1f s   ·   LASERS %d" % [maxf(0.0, g.survive_t - g.run_t), g.lasers]
				"laser":
					st = "GATES %d / %d   ·   TIME  %.1f s" % [g.gate_i, g.gates.size(), maxf(0.0, g.time_limit - g.run_t)]
				_:
					var nxt := ""
					if g.gate_i < g.gates.size() and String(g.gates[g.gate_i].trick) != "":
						nxt = "   ·   NEXT: " + String(g.gates[g.gate_i].trick).to_upper()
					st = "GATE %d / %d%s   ·   %.0f s" % [mini(g.gate_i + 1, g.gates.size()), g.gates.size(), nxt, maxf(0.0, g.time_limit - g.run_t)]
		if g.started and g.practice == "gates" and not g.gates.is_empty():
			var active := g.race_active_index()
			var n := int(g.gates[active].race_number)
			st = "START / FINISH" if g.race_waiting_line else ("FINISH" if n == 1 else "GATE %02d / %02d" % [n, g.gates.size()]) + "  |  %.1f s" % maxf(0.0, g.time_limit - g.run_t)
			if g.race_last_lap > 0.0:
				st += "  |  LAST %.1f s" % g.race_last_lap
		if st != "":
			_text(Vector2(cx, 140), st, 22, Color(1, 1, 1, 0.95))
		_draw_mark_hint(sz, cx)


	## Arm-hint, pijl naar de rode markering, korte meldingen en TRY AGAIN (ook in de oefenmodi).
	func _draw_mark_hint(sz: Vector2, cx: float) -> void:
		if not g.started and not g.over:
			# Subtiel: een kleine regel net onder je OSD-marker (geen overlap), geen grote box
			var ty := sz.y * 0.5 + sz.y * 0.15
			# Alleen nog de arm-hint; "terug naar je plek" doet de pijl/animatie al
			if not g.drone.armed:
				_text(Vector2(cx, ty), "THROTTLE DOWN TO ARM", 17, Color(1, 1, 1, 0.55))
			if g.practice == "":
				_text(Vector2(cx, ty + 24), "pause menu: choose level", 12, Color(1, 1, 1, 0.3))
			# Pijl naar de rode markering
			var cam := g.drone.camera
			var mp := g.mark_p * g.s + Vector3(0, 1.0, 0) * g.s
			if cam != null and not g.in_mark():
				var behind := cam.is_position_behind(mp)
				# De camera zit in een (kleinere) SubViewport: omrekenen naar schermpixels
				var vs := cam.get_viewport().get_visible_rect().size
				var sp := cam.unproject_position(mp) * (sz / vs)
				var vr := Rect2(Vector2(40, 40), sz - Vector2(80, 80))
				if behind or not vr.has_point(sp):
					var dir2 := (sp - sz * 0.5).normalized() * (-1.0 if behind else 1.0)
					var at := sz * 0.5 + dir2 * minf(sz.x, sz.y) * 0.42
					var n := Vector2(-dir2.y, dir2.x)
					_c.draw_colored_polygon(PackedVector2Array([at + dir2 * 22, at - dir2 * 10 + n * 14, at - dir2 * 10 - n * 14]), Color(1.0, 0.2, 0.15, 0.9))
				else:
					_c.draw_arc(sp, 26.0, 0.0, TAU, 24, Color(1.0, 0.2, 0.15, 0.9), 3.0)
		if _msg_t > 0.0:
			var a := clampf(_msg_t * 3.0, 0.0, 1.0)
			_text(Vector2(cx, sz.y * 0.3), _msg, 36, Color(_msg_col, a))
		if _fail_t >= 0.0:
			# Geen tekst: alleen een rode waas; de sensei huilt in zijn intercom linksonder
			var a := clampf(_fail_t * 8.0, 0.0, 1.0)
			_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.6, 0.0, 0.0, 0.22 * a))



# ================================================================== sensei

## Sensei Kaito: een oude meester linksonder in beeld die tips geeft (tekst, en spraak als die aan staat).
class Sensei:
	extends CanvasLayer

	const TRICK_TIPS := {
		"Roll": "Your first trick: a roll. Snap the right stick sideways, keep some throttle, level out. Then the gate.",
		"Front Flip": "A front flip. Pitch forward hard, ease the throttle at the top, punch it when you see the floor again.",
		"Back Flip": "A back flip. Pull the right stick back, let the drone turn over, catch it with the throttle.",
		"360 Yaw": "Spin on the yaw: left stick sideways, keep your height with the throttle. Eyes calm.",
		"Barrel Roll": "A barrel roll. Roll while you keep moving forward. Wide and smooth, not fast and sharp.",
		"Split-S": "Split-S: half roll upside down, then pull through. You come out lower, going the other way.",
		"Power Loop": "Power loop. Full throttle, pull back over the top, cut the throttle when inverted, catch it on the way down.",
		"Reverse Split-S": "Reverse Split-S: pull up into a half loop, then roll level. You end up higher, going back.",
		"Matty Flip": "Matty flip: a backwards flip while you keep moving forward. Punch out at the end.",
		"Corkscrew": "The corkscrew. Roll and pull at the same time. Do not force it. Let it flow.",
	}
	const FAIL_TIPS := {
		"HIT BY A BALL": ["You watched the ball. Watch the space it will leave behind."],
		"TOUCHED A LASER": ["The laser did not move. You did.", "Find the space first, then fly into it."],
		"HIT BY A BEAM": ["When the beam comes, go over it or under it. Never wait for it.", "Height is your friend."],
		"HIT THE WALL": ["Every wall has more than one window. Pick yours early.", "Look through the windows: the best one is the one that leads to open space."],
		"TIME'S UP": ["Find a line through the gates before you go.", "Smooth lines are faster than sharp ones."],
		"LEFT THE DOJO": ["Respect the walls of the dojo."],
		"TOO HIGH": ["The sky is not part of the lesson."],
		"OVER THE WALL": ["A wall is not a hill. Go through the window, not over the top.", "The window was the lesson. The sky was the shortcut."],
		"LANDED": ["A dodger who lands is a target. Stay in the air.", "No resting on the floor or the pillars. Keep moving."],
		"CRASHED": ["Land the drone in your mind before you land it in the dojo.", "Recover, breathe, return to the red mark."],
	}
	const FACE := [
		"....ssssss....",
		"...ssssssss...",
		"..rrrrrrrrrr..",
		"..ssssssssss..",
		".wwwwsssswwww.",
		"..sksssssks...",
		"..ssssnnssss..",
		"..swwwwwwwws..",
		"..wwwwwwwwww..",
		"...wwwwwwww...",
		"dd..wwwwww..dd",
		"ddd..wwww..ddd",
		"dddd..ww..dddd",
	]
	const PAL := {s = Color("d9a77a"), k = Color("1c1414"), n = Color("b98455"), w = Color("f2efe8"), r = Color("c0201a"), d = Color("3a2a50")}

	var _c: Control
	var _queue: Array = []
	var _line := ""
	var _t := 0.0
	var _shown := 0.0
	var _said := {}
	var _rng := RandomNumberGenerator.new()
	## Intercom: de 3D-pixelkop (zelfde stijl als Starbreaker) met een stemming
	var _bust: SBBust
	## Zolang je af bent: huilen of boos, zonder tekst
	var fail_on := false
	var fail_mood := "cry"
	var _line_mood := ""
	var _react := ""
	var _react_t := 0.0
	const PORT := Vector2(170, 190)

	func _ready() -> void:
		layer = 6
		_rng.randomize()
		_c = Control.new()
		_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.draw.connect(_draw_it)
		add_child(_c)
		_bust = SBBust.new()
		_bust.who = "sensei"
		_bust.frame = false
		_bust.pixel_res = 60
		_bust.custom_minimum_size = PORT
		_bust.size = PORT
		_bust.visible = false
		add_child(_bust)

	## Iets zeggen (met een stemming: "" praten, "thumb", "laugh", "angry", "cry").
	func say(t: String, mood: String = "") -> void:
		if t == _line:
			return
		for q: Array in _queue:
			if String(q[0]) == t:
				return
		if _queue.size() >= 2:
			_queue.pop_front()
		_queue.append([t, mood])

	## Alleen een reactie in de intercom, zonder tekst (bv. duim omhoog).
	func react(mood: String, dur: float) -> void:
		_react = mood
		_react_t = dur

	## Een tip maar één keer per sessie.
	func tip(t: String, key: String, mood: String = "") -> void:
		if _said.has(key):
			return
		_said[key] = true
		say(t, mood)

	## Wijsheden: de lasers als leermeester. Komen na een val, na een gehaald level en als je
	## lang overleeft in Laser Survival.
	const WISDOM := [
		"Every laser that stays on is a choice you made. The room remembers. So does life.",
		"The lasers do not hunt you. They only show you where you should not be.",
		"A small room is still a room. Freedom is not space. It is knowing where the space is.",
		"Do not fight the beam. Water does not fight the rock. It finds the gap.",
		"You cannot dodge what you do not see. Look ahead. The present is already too late.",
		"Panic is a second laser, and it fires from inside you.",
		"The red line teaches patience. It waits. So can you.",
		"Each mistake stays lit, like a memory. Fly around your past. Do not fly through it.",
		"The floor feels safe. That is why it is a trap. Comfort is where the lesson ends.",
		"A master is not someone who is never hit. He is someone who stands up calmer each time.",
		"Height is a way out. When the ground is crowded, rise. In flight as in life.",
		"Slow hands, clear mind. The beam is fast. Your thoughts do not have to be.",
		"Every gap closes, sooner or later. Leave it before it leaves you.",
		"The dojo grows smaller, not you. Stay as large as your calm.",
		"You did not lose. The laser simply finished its sentence before you finished yours.",
		"The way through is never the way you came. Turn. Look. Choose again.",
	]
	var _wis_i := -1

	## Een wijsheid (nooit twee keer achter elkaar dezelfde).
	func wisdom(mood: String = "") -> void:
		var i := _rng.randi_range(0, WISDOM.size() - 1)
		if i == _wis_i:
			i = (i + 1) % WISDOM.size()
		_wis_i = i
		say(String(WISDOM[i]), mood)

	func fail_tip(reason: String) -> void:
		# Bij lasers/balken/muren soms een wijsheid in plaats van een praktische tip
		if reason in ["TOUCHED A LASER", "HIT BY A BEAM", "HIT BY A BALL", "HIT THE WALL", "LANDED"] and _rng.randf() < 0.45:
			wisdom()
			return
		if not FAIL_TIPS.has(reason):
			return
		var arr: Array = FAIL_TIPS[reason]
		if not _said.has(reason) or _rng.randf() < 0.35:
			_said[reason] = true
			say(String(arr[_rng.randi_range(0, arr.size() - 1)]))

	func _process(dt: float) -> void:
		Speech.poll()
		if _t > 0.0:
			_t -= dt
			_shown += dt * 45.0
		elif not _queue.is_empty() and not fail_on:
			var q: Array = _queue.pop_front()
			_line = String(q[0])
			_line_mood = String(q[1])
			_t = 2.8 + _line.length() * 0.055
			_shown = 0.0
			Speech.speak(_line, Speech.voice(2), GameState.vol_master * 85.0, 0.7, 0.85)
		_react_t -= dt
		var talking := _t > 0.0 and _line != "" and not fail_on
		var mood := ""
		if fail_on:
			mood = fail_mood
		elif _react_t > 0.0:
			mood = _react
		elif talking:
			mood = _line_mood
		_bust.visible = fail_on or _react_t > 0.0 or talking
		_bust.mood = mood
		_bust.talk = talking and _shown < _line.length() + 6.0
		_bust.position = _port_rect().position + Vector2(8, 8)
		_c.queue_redraw()

	func _port_rect() -> Rect2:
		return Rect2(Vector2(16, _c.size.y - 352), PORT + Vector2(16, 16))

	func _draw_it() -> void:
		if not _bust.visible:
			return
		var pr := _port_rect()
		var talking := _t > 0.0 and _line != "" and not fail_on
		var a := clampf(_t * 3.0, 0.0, 1.0) if talking else 1.0
		# Intercom: kader om de kop, en bij tekst een tekstvak ernaast (zelfde stijl)
		var box := pr
		if talking:
			box = Rect2(pr.position, Vector2(620, pr.size.y))
		_c.draw_rect(box, Color(0.08, 0.04, 0.03, 0.82))
		_c.draw_rect(box, Color(1.0, 0.75, 0.35, 0.85), false, 2.0)
		if talking:
			_c.draw_line(Vector2(pr.end.x, pr.position.y + 8), Vector2(pr.end.x, pr.end.y - 8), Color(1.0, 0.75, 0.35, 0.4), 2.0)
			var f := ThemeDB.fallback_font
			var tx := Vector2(pr.end.x + 16, pr.position.y + 30)
			_c.draw_string(f, tx, "SENSEI KAITO", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.75, 0.35, a))
			var shown := _line.substr(0, int(_shown))
			_c.draw_multiline_string(f, tx + Vector2(0, 26), shown, HORIZONTAL_ALIGNMENT_LEFT, box.end.x - tx.x - 14, 17, 5, Color(1, 1, 1, a))
