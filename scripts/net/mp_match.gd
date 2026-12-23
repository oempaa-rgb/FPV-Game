class_name MpMatch
extends Node
## Een multiplayer-potje (1v1) in een FlightSession: DOGFIGHT of RACE.
##
## Elke speler is de baas over zijn eigen drone en stuurt 30× per seconde zijn positie.
## De drone van de ander is hier een "proxy": een AnimatableBody3D met het echte model, die
## vloeiend naar de ontvangen positie schuift. Je kunt er tegenaan botsen (en hem wegduwen).
##
## Dogfight: je pulslaser vuurt vanzelf zodra de ander in je vizier zit (en niets ertussen).
##   De schutter bepaalt of het raak is en stuurt "hit"; wie op 0 HP komt meldt "dead" en
##   respawnt. Wie het eerst KILLS_TO_WIN kills heeft, wint.
## Race: dezelfde baan met gates, 3-2-1-GO tegelijk; wie het eerst alle gates heeft, wint.
## Dash (alleen dogfight): throttle punch, hard gas, los en meteen weer hard gas.

const SEND_RATE := 30.0
const KILLS_TO_WIN := 5
const MAX_HP := 100.0
const FIRE_RATE := 6.0
const SHOT_DMG := 6.0
const RAM_DMG := 25.0
const FIRE_CONE := 8.0
const PUNCH_HI := 0.8
const PUNCH_LO := 0.25
const PUNCH_WINDOW := 0.6
const DASH_TIME := 0.5
const DASH_CD := 2.5

var session: FlightSession
var mode := "dogfight"

# Cooperative mission state: host evaluates both occupied nodes from local/remote poses
# and sends one authoritative state to the guest. Stage transitions are monotonic.
var coop_stage := 0
var coop_open := false
var coop_blue := false
var coop_gold := false
var coop_charge := 0.0
var _coop_send_t := 0.0
const COOP_HOLD := 0.55
var host := true
var s := 1.0
var size := 0.1
var proxy: AnimatableBody3D
var _tag: Label3D
var _hud: CanvasLayer
var _top: Label
var _big: Label
var _hpbar: ColorRect
var _hpbar_bg: ColorRect

# Andere speler
var opp_p := Vector3.ZERO
var opp_q := Quaternion.IDENTITY
var opp_v := Vector3.ZERO
var _opp_age := 99.0
var opp_gate := 0
var opp_finished := -1.0
var opp_ready := false
var opp_gone := false

# Wedstrijd
var started := false
var count_t := -1.0
var over := false
var _over_t := 0.0
var hp := MAX_HP
var kills := 0
var deaths := 0
var inv := 0.0
var dead_t := 0.0
var my_finish := -1.0
var _send_t := 0.0
var _fire_cd := 0.0
var _shots: Array = []  # [MeshInstance3D, life]
var _shot_mat: StandardMaterial3D
var _opp_shot_mat: StandardMaterial3D
var _flash := 0.0

# Dash
var dash_t := 0.0
var dash_cd := 0.0
var _rammed := false
var _p_state := 0
var _p_hi_t := 99.0
var _p_t := 0.0
var _dash_dir := Vector3.FORWARD
var _dash_speed := 0.0
var spawn := Transform3D.IDENTITY


func setup(sess: FlightSession) -> void:
	session = sess
	var mp: Dictionary = sess.level_def.mp
	mode = String(mp.get("mode", "dogfight"))
	host = bool(mp.get("host", true))
	s = sess.level.s
	size = sess.drone.build.size_m()


func _ready() -> void:
	_build_proxy()
	_build_hud()
	# Startplek: de gast staat een stukje naast de host
	spawn = session.level.spawn_transform
	if not host:
		spawn.origin += spawn.basis.x * maxf(size * 5.0, 0.6 * s)
	session.drone.global_transform = spawn
	session.drone.input_enabled = false
	Net.message.connect(_on_msg)
	Net.peer_left.connect(_on_peer_left)
	_shot_mat = _glow(Color(0.4, 1.0, 1.0))
	_opp_shot_mat = _glow(Color(1.0, 0.3, 0.25))
	Net.send({t = "ready"})
	_set_big("WAITING FOR YOUR PARTNER…" if mode == "coop" else "WAITING FOR YOUR RIVAL…", Color(0.8, 0.85, 1.0))


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 3.0
	return m


## De drone van de ander: het echte model (zijn onderdelen) in een rood-gloeiende rand, met naambordje.
func _build_proxy() -> void:
	proxy = AnimatableBody3D.new()
	proxy.sync_to_physics = false
	var ids: Dictionary = Net.peer_info.get("build", {})
	var b := DroneBuild.from_ids(ids) if not ids.is_empty() else session.drone.build
	if not b.is_valid():
		b = session.drone.build
	var sz := b.size_m()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(sz * 0.85, sz * 0.3, sz * 0.85)
	cs.shape = box
	proxy.add_child(cs)
	if mode == "coop":
		proxy.collision_layer = 0
		proxy.collision_mask = 0
	proxy.add_child(DroneModel.build(b))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = sz * 0.75
	tm.inner_radius = sz * 0.7
	ring.mesh = tm
	ring.material_override = _glow((CoopRelayMap.GOLD_ROLE if host else CoopRelayMap.BLUE_ROLE) if mode == "coop" else Color(1.0, 0.25, 0.2))
	proxy.add_child(ring)
	_tag = Label3D.new()
	_tag.text = String(Net.peer_info.get("name", "RIVAL"))
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.fixed_size = true
	_tag.pixel_size = 0.0012
	_tag.font_size = 22
	_tag.outline_size = 6
	_tag.modulate = (CoopRelayMap.GOLD_ROLE if host else CoopRelayMap.BLUE_ROLE) if mode == "coop" else Color(1.0, 0.35, 0.3)
	_tag.no_depth_test = true
	_tag.position = Vector3(0, sz * 1.2, 0)
	proxy.add_child(_tag)
	session.world.add_child(proxy)
	proxy.global_position = session.level.spawn_transform.origin + Vector3(0, -1000, 0)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 30
	add_child(_hud)
	_top = UI.label("", 22, Color(1, 1, 1), 6)
	_top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.position = Vector2(-450, 56)
	_top.size = Vector2(900, 30)
	_hud.add_child(_top)
	_big = UI.label("", 54, Color(1, 1, 1), 10)
	_big.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.position = Vector2(-600, -130)
	_big.size = Vector2(1200, 70)
	_hud.add_child(_big)
	if mode == "dogfight":
		_hpbar_bg = ColorRect.new()
		_hpbar_bg.color = Color(0, 0, 0, 0.6)
		_hpbar_bg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_hpbar_bg.position = Vector2(-150, 90)
		_hpbar_bg.size = Vector2(300, 10)
		_hud.add_child(_hpbar_bg)
		_hpbar = ColorRect.new()
		_hpbar.color = Color(0.4, 1.0, 0.6)
		_hpbar.position = Vector2(0, 0)
		_hpbar.size = Vector2(300, 10)
		_hpbar_bg.add_child(_hpbar)


func _set_big(t: String, c: Color) -> void:
	_big.text = t
	_big.add_theme_color_override("font_color", c)


# ================================================================== netwerk

func _on_msg(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"s":
			var p: Array = m.p
			var q: Array = m.q
			var v: Array = m.v
			opp_p = Vector3(p[0], p[1], p[2])
			opp_q = Quaternion(q[0], q[1], q[2], q[3]).normalized()
			opp_v = Vector3(v[0], v[1], v[2])
			_opp_age = 0.0
		"ready":
			# Wie het eerst geladen is, mist misschien het "ready" van de ander: de gast antwoordt
			# daarom één keer terug, en de host start het aftellen.
			var first := not opp_ready
			opp_ready = true
			if host and not started and count_t < 0.0:
				Net.send({t = "go"})
				_start_count()
			elif not host and first:
				Net.send({t = "ready"})
		"go":
			if not started and count_t < 0.0:
				_start_count()
		"coop_state":
			if mode == "coop" and not host and not over:
				_apply_coop_snapshot(m)
		"gate":
			opp_gate = clampi(int(m.n), opp_gate, session.race_total()) if mode == "race" else 0
		"fin":
			opp_finished = float(m.time)
			if my_finish < 0.0:
				session.hud.show_message("YOUR RIVAL FINISHED!", Color(1.0, 0.4, 0.3), 2.0)
				Sound.play("ding", 0.7)
		"z":
			var a: Array = m.a
			var b: Array = m.b
			_tracer(Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]), _opp_shot_mat)
			Sound.play("zap", 1.3, -12.0)
		"hit":
			_take_hit(float(m.d))
		"dead":
			kills += 1
			session.hud.show_message("SPLASH! %d - %d" % [kills, deaths], Color(0.5, 1.0, 0.6), 1.6)
			Sound.play("boom_big", 0.9)
			_boom(opp_p)
			if kills >= KILLS_TO_WIN:
				Net.send({t = "won"})
				_end(true)
		"won":
			_end(false)


## De host stuurt "go" zodra de gast klaar is; als de gast eerder klaar was, stuurt de host
## "go" bij zijn eigen "ready" (en de gast antwoordt dan niet meer).
func _start_count() -> void:
	count_t = 3.99
	Sound.play("ding", 0.8)


func _on_peer_left() -> void:
	opp_gone = true
	if not over:
		if mode == "coop":
			_end(false, "PARTNER DISCONNECTED")
			return
		if mode == "race" and opp_finished >= 0.0:
			_end(false, "RIVAL FINISHED")
			return
		session.hud.show_message("YOUR RIVAL LEFT", Color(1.0, 0.6, 0.3), 3.0)
		_end(true, "RIVAL LEFT")


func _send_state() -> void:
	var d := session.drone
	var p := d.global_position
	var q := d.global_basis.get_rotation_quaternion()
	var v := d.linear_velocity
	Net.send({t = "s", p = [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)],
		q = [snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)],
		v = [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]})


# ================================================================== elke frame

func _physics_process(dt: float) -> void:
	# De proxy volgt de ontvangen positie (een klein stukje vooruit voorspeld)
	_opp_age += dt
	if _opp_age < 1.5:
		var want := opp_p + opp_v * minf(_opp_age, 0.15)
		var cur := proxy.global_transform
		var k := 1.0 - exp(-dt * 18.0)
		var pos := cur.origin.lerp(want, k) if cur.origin.distance_to(want) < 5.0 * s else want
		var rot := cur.basis.get_rotation_quaternion().slerp(opp_q, k)
		proxy.global_transform = Transform3D(Basis(rot), pos)


func _process(dt: float) -> void:
	# Geen dubbele tekst: de gewone HUD-melding ("Throttle down to arm") wijkt voor de grote MP-tekst
	if session.hud != null and session.hud.message != null:
		session.hud.message.visible = _big.text == ""
	_send_t -= dt
	if _send_t <= 0.0:
		_send_t = 1.0 / SEND_RATE
		_send_state()
	_update_shots(dt)
	if count_t > 0.0:
		var before := ceili(count_t)
		count_t -= dt
		if count_t <= 0.0:
			count_t = -1.0
			started = true
			if mode == "race" and session.is_circuit():
				# Both timers begin at GO, never at individually delayed first crossings.
				session.race_started = true
			session.drone.input_enabled = true
			_set_big("GO!", Color(0.4, 1.0, 0.5))
			Sound.play("checkpoint", 1.2)
			get_tree().create_timer(0.9).timeout.connect(func() -> void:
				if not over:
					_big.text = "")
		else:
			if ceili(count_t) != before:
				Sound.play("ding", 0.8 + (3 - ceili(count_t)) * 0.1)
			_set_big(str(ceili(count_t)), Color(1.0, 0.85, 0.3))
	if over:
		_over_t += dt
		if _over_t > 6.0:
			_leave()
		return
	if started:
		if mode == "dogfight":
			_update_dash(dt)
			_update_dogfight(dt)
		elif mode == "coop":
			_update_coop(dt)
	_update_top()


func _update_top() -> void:
	if mode == "coop":
		var role := "BLUE" if host else "GOLD"
		var count := CoopRelayMap.STAGE_COUNT
		_top.text = "%s  ·  %d/%d   %s %s   %s" % [role, mini(coop_stage + 1, count), count, "●" if coop_blue else "○", "●" if coop_gold else "○", "OPEN" if coop_open else "HOLD BOTH NODES"]
		_top.add_theme_color_override("font_color", CoopRelayMap.BLUE_ROLE if host else CoopRelayMap.GOLD_ROLE)
	elif mode == "dogfight":
		_top.text = "YOU  %d  -  %d  RIVAL    ·    first to %d    ·    ping %d ms" % [kills, deaths, KILLS_TO_WIN, Net.ping_ms]
		_hpbar.size.x = 300.0 * clampf(hp / MAX_HP, 0.0, 1.0)
		_hpbar.color = Color(0.4, 1.0, 0.6) if hp > 35.0 else Color(1.0, 0.35, 0.25)
	else:
		var total := session.race_total()
		var me := session.race_next
		var my_progress := session.circuit_sector_progress(session.drone.global_position, me) if session.is_circuit() else session.level.progress(session.drone.global_position)
		var their_progress := session.circuit_sector_progress(proxy.global_position, opp_gate) if session.is_circuit() else session.level.progress(proxy.global_position)
		var first := me > opp_gate or (me == opp_gate and my_progress >= their_progress)
		if my_finish >= 0.0:
			first = opp_finished < 0.0 or my_finish <= opp_finished
		if session.is_circuit():
			var laps := int(session.level_def.circuit_laps)
			_top.text = "%s    ·    LAP %d/%d    ·    RIVAL %d/%d    ·    %d ms" % ["P1" if first else "P2", session.race_lap(me), laps, session.race_lap(opp_gate), laps, Net.ping_ms]
		else:
			_top.text = "%s    ·    you %d/%d    rival %d/%d    ·    ping %d ms" % ["P1" if first else "P2", me, total, opp_gate, total, Net.ping_ms]
		_top.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if first else Color(1.0, 0.6, 0.4))


# ================================================================== cooperative relay

func _update_coop(dt: float) -> void:
	var map := session.level.bando as CoopRelayMap
	if map == null:
		return
	if host and coop_stage < map.stages.size():
		var me := session.drone.global_position
		var peer_live := _opp_age < 0.5
		coop_blue = map.contains_node(coop_stage, 0, me)
		coop_gold = peer_live and map.contains_node(coop_stage, 1, opp_p)
		if not coop_open:
			coop_charge = minf(COOP_HOLD, coop_charge + dt) if coop_blue and coop_gold else 0.0
			if coop_charge >= COOP_HOLD:
				coop_open = true
				Sound.play("checkpoint", 1.5)
		elif peer_live and map.crossed(coop_stage, me) and map.crossed(coop_stage, opp_p):
			coop_stage += 1
			coop_open = false
			coop_blue = false
			coop_gold = false
			coop_charge = 0.0
		_coop_send_t -= dt
		if _coop_send_t <= 0.0 or coop_stage == map.stages.size():
			_coop_send_t = 0.08
			Net.send({t = "coop_state", stage = coop_stage, opened = coop_open, blue = coop_blue, gold = coop_gold})
	map.animate_state(coop_stage, coop_open, coop_blue, coop_gold, dt)
	if coop_stage >= map.stages.size():
		_end(true, "TOGETHER!")


func _apply_coop_snapshot(m: Dictionary) -> void:
	var incoming := int(m.get("stage", -1))
	if incoming < coop_stage or incoming > CoopRelayMap.STAGE_COUNT:
		return
	var before := coop_open
	if incoming > coop_stage:
		coop_open = false
		before = false
	coop_stage = incoming
	# Once opened, a stage remains open until both players have crossed it.
	coop_open = coop_open or bool(m.get("opened", false))
	coop_blue = bool(m.get("blue", false))
	coop_gold = bool(m.get("gold", false))
	if coop_open and not before:
		Sound.play("checkpoint", 1.5)


# ================================================================== race

func on_gate(n: int) -> void:
	Net.send({t = "gate", n = n})


## De FlightSession meldt dat jij over de finish bent.
func local_finished(t: float) -> void:
	if my_finish >= 0.0 or over:
		return
	my_finish = t
	Net.send({t = "fin", time = t})
	var won := opp_finished < 0.0 or t <= opp_finished
	_end(won)


# ================================================================== dogfight

func _update_dogfight(dt: float) -> void:
	inv = maxf(0.0, inv - dt)
	if dead_t > 0.0:
		dead_t -= dt
		if dead_t <= 0.0:
			_respawn()
		return
	_fire_cd -= dt
	if _fire_cd > 0.0 or _opp_age > 1.0:
		return
	var cam := session.drone.camera
	var from := cam.global_position
	var fwd := -cam.global_basis.z
	var to := proxy.global_position
	var d := to - from
	var reach := 40.0 * s
	if d.length() > reach or fwd.angle_to(d) > deg_to_rad(FIRE_CONE):
		return
	# Niets ertussen (muur, boom)?
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [session.drone.get_rid(), proxy.get_rid()]
	var hit := session.drone.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return
	_fire_cd = 1.0 / FIRE_RATE
	var muzzle := session.drone.global_position + fwd * size * 3.0
	_tracer(muzzle, to, _shot_mat)
	Sound.play("zap", 1.5, -10.0)
	Net.send({t = "z", a = [muzzle.x, muzzle.y, muzzle.z], b = [to.x, to.y, to.z]})
	Net.send({t = "hit", d = SHOT_DMG})


func _take_hit(d: float) -> void:
	if mode != "dogfight" or dead_t > 0.0 or inv > 0.0 or over:
		return
	hp -= d
	Sound.play("hit", 1.0, -4.0)
	session.hud.add_feed("Hit! %d HP" % int(maxf(hp, 0.0)))
	if hp <= 0.0:
		hp = 0.0
		deaths += 1
		dead_t = 2.5
		Net.send({t = "dead"})
		_boom(session.drone.global_position)
		Sound.play("boom_big", 0.8)
		session.drone.input_enabled = false
		_set_big("SHOT DOWN  %d - %d" % [kills, deaths], Color(1.0, 0.35, 0.3))


func _respawn() -> void:
	hp = MAX_HP
	inv = 2.0
	session.drone.global_transform = spawn
	session.drone.linear_velocity = Vector3.ZERO
	session.drone.angular_velocity = Vector3.ZERO
	session.drone.input_enabled = true
	_big.text = ""


func _tracer(a: Vector3, b: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var l := a.distance_to(b)
	bm.size = Vector3(size * 0.04, size * 0.04, l)
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	session.world.add_child(mi)
	if l > 0.001:
		mi.global_transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.RIGHT), (a + b) * 0.5)
	_shots.append([mi, 0.08])


func _boom(p: Vector3) -> void:
	for k in 8:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = size * 0.6
		sm.height = size * 1.2
		mi.mesh = sm
		mi.material_override = _glow(Color(1.0, 0.55 + 0.05 * k, 0.15))
		session.world.add_child(mi)
		mi.global_position = p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 2.0
		_shots.append([mi, 0.5])


func _update_shots(dt: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var sh: Array = _shots[i]
		sh[1] = float(sh[1]) - dt
		var mi: MeshInstance3D = sh[0]
		if float(sh[1]) <= 0.0:
			if is_instance_valid(mi):
				mi.queue_free()
			_shots.remove_at(i)
		elif is_instance_valid(mi) and mi.mesh is SphereMesh:
			mi.scale *= 1.0 + dt * 4.0


# ================================================================== dash (throttle punch)

func _update_dash(dt: float) -> void:
	dash_cd = maxf(0.0, dash_cd - dt)
	var thr := float(session.drone.sticks.get("throttle", 0.0))
	_p_t += dt
	match _p_state:
		0:
			if thr > PUNCH_HI:
				_p_state = 1
				_p_hi_t = 0.0
		1:
			if thr > PUNCH_HI:
				_p_hi_t = 0.0
			else:
				_p_hi_t += dt
				if thr < PUNCH_LO and _p_hi_t < PUNCH_WINDOW:
					_p_state = 2
					_p_t = 0.0
				elif _p_hi_t >= PUNCH_WINDOW:
					_p_state = 0
		2:
			if thr > PUNCH_HI:
				_p_state = 1
				_p_hi_t = 0.0
				if dash_cd <= 0.0:
					_dash()
			elif _p_t > PUNCH_WINDOW and thr > PUNCH_LO:
				_p_state = 0
			elif _p_t > PUNCH_WINDOW * 2.5:
				_p_state = 0
	if dash_t > 0.0:
		dash_t -= dt
		var d := session.drone
		var fwd := d.linear_velocity
		if fwd.length() < 1.0 * s:
			fwd = _dash_dir
		fwd = fwd.normalized()
		var along := d.linear_velocity.dot(fwd)
		if along < _dash_speed:
			d.linear_velocity += fwd * minf(_dash_speed - along, _dash_speed * 4.0 * dt)
		# Rammen in de dogfight
		if mode == "dogfight" and not _rammed and d.global_position.distance_to(proxy.global_position) < size * 1.6:
			_rammed = true
			Net.send({t = "hit", d = RAM_DMG})
			session.hud.show_message("RAM!", Color(0.5, 1.0, 0.6), 0.8)
			Sound.play("crash", 1.2)


func _dash() -> void:
	dash_cd = DASH_CD
	dash_t = DASH_TIME
	_rammed = false
	_dash_dir = -session.drone.camera.global_basis.z
	_dash_speed = session.drone.linear_velocity.length() * 1.4 + 4.0 * s
	session.hud.add_feed("DASH")
	Sound.play("launch", 1.6, -5.0)


# ================================================================== einde

func _end(won: bool, why := "") -> void:
	if over:
		return
	over = true
	_over_t = 0.0
	session.drone.input_enabled = false
	var t := "YOU WIN!" if won else "YOU LOSE"
	if why != "":
		t = why
	elif mode == "race" and my_finish >= 0.0:
		t += "   %s" % UI.format_time(my_finish)
	_set_big(t, Color(0.4, 1.0, 0.55) if won else Color(1.0, 0.35, 0.3))
	Sound.play("fanfare" if won else "done_soft")


func _leave() -> void:
	set_process(false)
	Net.leave()
	session.quit_requested.emit()


func _exit_tree() -> void:
	if Net.message.is_connected(_on_msg):
		Net.message.disconnect(_on_msg)
	if Net.peer_left.is_connected(_on_peer_left):
		Net.peer_left.disconnect(_on_peer_left)
