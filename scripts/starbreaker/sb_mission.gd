class_name SBMission
extends SpaceGame
## Starbreaker-missie rond het Sterrenfort (zie SBStory.MISSIONS).
##
## Alles van de ruimte-survival blijft: koepels, jagers, bommenwerpers, energie, level-ups en
## upgrades. Daarbovenop heeft elke missie fasen met een doel:
## - targets: vaste doelen op de romp kapotschieten (relais, schildgeneratoren, pilaren, kern…)
## - boss:    een baas (de Schaduw-ace)
## - convoy:  vrachtschepen in een baan rond het station; schiet hun motoren kapot
## - capital: het vlaggenschip; eerst de batterijen en motoren, dan de brug
## - escape:  na de reactor: klim zo snel mogelijk naar veilige hoogte
## Sommige fasen hebben een tijdslimiet (vrachtschepen docken, het kanon vuurt).
## Tussendoor praten Reyes, KIT, Thomas en admiraal Vorn met je via de radio.

var mission: Dictionary
var phase_i := -1
var phase: Dictionary = {}
var objectives: Array = []
var obj_total := 0
var ships: Array = []
var fail_t := -1.0
var fail_total := 0.0
var fail_label := ""
var escape_t := -1.0
var ending := false
var failed := false
var success := false
var voice: SBVoice
var mui: MissionHUD
var _low_said := false
var _last_alive := 0
var _warn_said := {}
var _shake := 0.0
var _boom_t := 0.0
var _flash := 0.0
var _blast: MeshInstance3D
var _blast_t := -1.0
## Moederschip (startplek buiten het fort), satellieten (missie 1) en de stargate.
var carrier: Node3D
## Startbeeld: een camera op het platform die uitkijkt over het fort, tot je opstijgt.
var launch_cam: Camera3D
var sats: Array = []
var gate: Node3D
var gate_r := 7.0
var _gate_xf := Transform3D()
var _gate_prev := 0.0
var _wave_no := 0
## Golvenregisseur: eerst rust, dan om de zoveel tijd (of zodra alles weg is) een nieuwe golf
var _dir_t := 12.0
var _dir_wave := 0
var _turret_up := 0.0


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	orbs_fall = false
	mission = _load_mission(sess)
	# Elke missie eindigt met de stargate: pas als je erdoor bent ben je weg
	var ph: Array = mission.phases
	if _is_endless():
		pass
	elif int(mission.get("campaign", 1)) == 2:
		# Campagne 2 (op de planeet): je eindigt altijd terug op de landingsplaats
		# (na een race uit de tunnels ben je al veilig: dan geen terugvlucht)
		if not (String((ph.back() as Dictionary).type) in ["extract", "outrun"]):
			ph.append({type = "extract", label = "RETURN TO LZ"})
	elif String((ph.back() as Dictionary).type) != "gate":
		var after_escape := String((ph.back() as Dictionary).type) == "escape"
		ph.append({type = "gate", chasers = 0 if after_escape else 2, label = "STARGATE",
			lines = [["kit", "Objective complete. Stargate open: fly through the ring to jump home!"]]})
	# Moeilijkheid uit het Starbreaker-titelscherm (Easy, Medium, Hard, Insanity)
	diff = _mission_diff()
	wave = int(mission.level)
	# Missies: vijanden in golven, schieten wat minder snel en worden minder snel taai
	enemy_fire_mult = [0.45, 0.6, 0.8, 1.05][diff]
	hp_per_wave = 0.15
	# Geen automatische baas aan het einde van een "golf": de missie bepaalt wanneer.
	boss_spawned = true
	_build_start()


## Voor subklassen (FortressOps): de missie zelf opbouwen, eindeloos doorgaan, moeilijkheid.
func _load_mission(sess: FlightSession) -> Dictionary:
	return SBStory.mission(String(sess.level_def.get("sb_id", "m1"))).duplicate(true)


func _is_endless() -> bool:
	return false


func _mission_diff() -> int:
	return clampi(SBSave.difficulty, 0, 3)


## Start buiten het fort, op het dek van het moederschip. In missie 1 hangen er drie
## sensorsatellieten rond het fort (eerst met schild; één voor één gaan ze open).
func _build_start() -> void:
	var up := Vector3.UP
	var toward := Vector3(0.35, 0, -1).normalized()
	var nsat := int(mission.get("sats", 0))
	var sat_dirs: Array = []
	for i in nsat:
		var a := deg_to_rad([0.0, 115.0, -120.0][i % 3])
		var arc: float = float([62.0, 78.0, 84.0][i % 3]) * s / smap.R
		var t := toward.rotated(up, a)
		sat_dirs.append(up.rotated(up.cross(t).normalized(), arc).normalized())
	if not sat_dirs.is_empty():
		var d0: Vector3 = sat_dirs[0]
		toward = (d0 - up * d0.dot(up)).normalized()
	# Moederschip: een eind van het fort af in de ruimte, schuin erboven, met de boeg naar het fort.
	# Zo zie je bij de start het hele fort voor je liggen.
	var sdir := (toward * 0.92 + up * 0.4).normalized()
	var z := sdir
	var x := up.cross(z).normalized()
	var cb := Basis(x, z.cross(x).normalized(), z)
	carrier = SBProps.carrier(s)
	carrier.transform = Transform3D(cb, smap.C + sdir * (smap.R * 2.6 + 60.0 * s))
	level.get_parent().add_child.call_deferred(carrier)
	var deck: Vector3 = carrier.get_meta("deck")
	var xf := Transform3D(cb, carrier.transform * deck)
	level.spawn_transform = xf
	if level.checkpoints.is_empty():
		level.checkpoints.append(xf)
	else:
		level.checkpoints[0] = xf
	level.last_checkpoint = 0
	drone.global_transform = xf
	drone.linear_velocity = Vector3.ZERO
	# Startcamera: iets achter en boven de drone op het dek, schuin omlaag over het fort heen
	launch_cam = Camera3D.new()
	launch_cam.fov = 70.0
	launch_cam.far = 4000.0 * s
	# Aan de rand van het platform, schuin naar buiten en 52° omlaag: het fort (de bol) vult de
	# onderste helft, de ruimte erboven, een stukje dek op de voorgrond
	var eye := xf.origin + up * 3.0 * s + x * 7.0 * s + z * 4.0 * s
	var look_dir := (toward * cos(deg_to_rad(52.0)) - up * sin(deg_to_rad(52.0)) + x * 0.2).normalized()
	launch_cam.transform = Transform3D(Basis.IDENTITY, eye).looking_at(eye + look_dir, up)
	level.get_parent().add_child.call_deferred(launch_cam)
	_use_launch_cam.call_deferred()
	for i in sat_dirs.size():
		var d: Vector3 = sat_dirs[i]
		var t := SBTarget.new()
		t.setup_target("satellite", s, 1.0)
		t.shielded = true
		var h := 24.0 * s
		var b := smap.surface_basis(d, rng.randf() * TAU)
		level.get_parent().add_child.call_deferred(t)
		t.place(smap.C + d * (smap.R + h), b)
		sats.append(t)
	# De stargate: ver weg aan de andere kant, 55 m hoog, dwars op de bol (vlieg er recht doorheen)
	var gd := up.rotated(up.cross(-toward).normalized(), 95.0 * s / smap.R).normalized()
	var gz := (-toward - gd * (-toward).dot(gd)).normalized()
	var gx := gd.cross(gz).normalized()
	_gate_xf = Transform3D(Basis(gx, gd, gz), smap.C + gd * (smap.R + 55.0 * s))
	gate_r = 7.0 * s


func _ready() -> void:
	super._ready()
	voice = SBVoice.new()
	add_child(voice)
	mui = MissionHUD.new()
	mui.g = self
	add_child(mui)


func _intro() -> void:
	hud.add_feed("MISSION %s: %s" % [String(mission.id).substr(1), mission.title])
	hud.add_feed(String(mission.goal))


func _use_launch_cam() -> void:
	if launch_cam != null:
		launch_cam.current = true


## Bij het opstijgen (gas erop of van het dek af) naar de FPV-camera van de drone.
func _check_launch() -> void:
	if launch_cam == null:
		return
	var moved := drone.global_position.distance_to(level.spawn_transform.origin) > 0.8 * s
	if drone.sticks.throttle > 0.15 or moved:
		drone.camera.current = true
		launch_cam.queue_free()
		launch_cam = null


func _on_start() -> void:
	for t in sats:
		if is_instance_valid(t) and not enemies.has(t):
			enemies.append(t)
	hud.show_message(String(mission.title), mission.col, 2.5)
	Sound.play("boss", 1.3, -6.0)
	voice.say(mission.start)
	_next_phase()


func hud_head() -> String:
	return "MISSION %s" % String(mission.id).substr(1)


func best_key() -> String:
	return "space_best"


func make_result() -> Dictionary:
	var r := super.make_result()
	r.sb = "mission"
	r.mission = mission.id
	r.success = success
	r.sb_time = time
	return r


func _wave_kinds() -> Dictionary:
	match int(mission.level):
		1:
			return {"fighter": 5.0, "turret": 3.0}
		2:
			return {"fighter": 5.0, "turret": 3.0, "bomber": 0.8}
	return {"fighter": 5.0, "turret": 3.0, "bomber": 1.6}


func _spawn(dt: float) -> void:
	if ending:
		return
	# Missie 1 heeft vaste golven, maar bij de stargate blijven ze komen tot jij springt
	var gate_phase := String(phase.get("type", "")) == "gate"
	# Geschutskoepels op de romp, in elke missie (na de rustige start)
	_turret_up -= dt
	if _turret_up <= 0.0 and _dir_t < 6.0:
		_turret_up = 16.0
		if _count("turret") < 2 + int(mission.level) / 2:
			spawn_space("turret", _space_point("turret"))
	if not bool(mission.get("spawn", true)) and not gate_phase:
		return
	var hostile := 0
	for e in enemies:
		if not e.objective and e != boss and not e.kind == "turret" and not e is SBTarget:
			hostile += 1
	var lvl := int(mission.level)
	var cap := 5 + mini(lvl, 5) + (2 if gate_phase else 0)
	_dir_t -= dt
	# Alles opgeruimd: de volgende golf komt sneller
	if hostile == 0 and _dir_t > 5.0 and _dir_wave > 0:
		_dir_t = 5.0
	if _dir_t > 0.0 or hostile >= cap:
		return
	_dir_wave += 1
	_dir_t = maxf(18.0, 32.0 - 1.5 * lvl - 0.5 * _dir_wave) if not gate_phase else 14.0
	var room := cap - hostile
	var nf := mini(2 + _dir_wave / 2 + (lvl - 1) / 2, mini(6, room))
	_squadron(nf)
	var nb := 0
	if lvl >= 2 and _dir_wave % 2 == 0:
		nb = 1 + (1 if lvl >= 5 and _dir_wave > 3 else 0)
	for i in mini(nb, maxi(0, room - nf)):
		spawn_space("bomber", _space_point("bomber"))
	hud.add_feed("Enemy wave %d incoming!" % _dir_wave)


## Eskader jagers in V-formatie, op afstand, die op je af komen.
func _squadron(n: int) -> Array:
	var list: Array = []
	var c := _space_point("fighter")
	var to := (dpos - c).normalized()
	var side := to.cross(up_at(c)).normalized()
	for i in n:
		var e := spawn_space("fighter", c + side * (i - (n - 1) * 0.5) * 3.0 * s - to * absf(i - (n - 1) * 0.5) * 2.0 * s) as SpaceEnemy
		e._fwd = to
		list.append(e)
	Sound.play("launch", 0.8, -6.0)
	return list


## Missiedoelen en scheepsonderdelen blijven waar ze zijn.
func _relocate(e: SwarmEnemy) -> void:
	if e.objective or e is SBTarget:
		return
	super._relocate(e)


func damage(e: SwarmEnemy, amount: float, from: Vector3) -> void:
	var t := e as SBTarget
	if t != null and t.shielded:
		t.shield_hit()
		if rng.randf() < 0.15:
			play_at("hit", t.position, 2.2, -10.0)
		return
	super.damage(e, amount, from)


func _kill(e: SwarmEnemy) -> void:
	var obj := e.objective
	var pos := e.position
	var r := e.radius
	super._kill(e)
	if not obj:
		return
	# Grote explosie voor missiedoelen
	add_fx(pos, 0.5 * s, r * 4.0, 0.7, Color(1.0, 0.65, 0.25, 0.9))
	add_fx(pos, 0.3 * s, r * 2.5, 0.4, Color(1.0, 0.95, 0.7, 1.0))
	for k in 30:
		debris.append({p = pos, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 12.0 * s,
			t = 1.4, life = 1.4, col = Color(1.0, 0.6, 0.25) if k % 2 == 0 else Color(0.2, 0.2, 0.22), sz = 0.25 * s, g = 0.0})
	Sound.play("boom_big", rng.randf_range(0.9, 1.1))
	_shake = maxf(_shake, 0.5)
	heal(10.0, "Objective destroyed")


func _boss_dead(e: SwarmEnemy) -> void:
	boss = null
	add_fx(e.position, 1.0 * s, 14.0 * s, 0.8, Color(1.0, 0.8, 0.3, 0.8))
	Sound.play("boom_big")
	combo.add_bonus(5000)
	hp = minf(max_hp, hp + 35.0)
	hud.show_message("%s DESTROYED!" % e.display_name(), Color(0.5, 1.0, 0.5), 3.0)


## Starbreaker: geen afstandsgrens voor het richtvierkant (1 km is verder dan je kunt zien).
func aim_reach() -> float:
	return 1000.0


func add_shake(v: float) -> void:
	_shake = maxf(_shake, v)


func run_ended() -> bool:
	return over or ending


func _game_over() -> void:
	if ending:
		return
	over = true
	failed = true
	if choosing:
		get_tree().paused = false
		choosing = false
	hud.show_message("DRONE DESTROYED", Color(1.0, 0.25, 0.2), 0.0)
	Sound.play("boom_big")
	explode(dpos, 2.0 * s, 0.0)
	drone.input_enabled = false
	ui.game_over()
	voice.say_now(mission.get("fail", SBStory.FAIL_DEFAULT) if escape_t < 0.0 else mission.fail)
	_finish_later(4.5)


# ================================================================== fasen

func _next_phase() -> void:
	phase_i += 1
	objectives.clear()
	var phases: Array = mission.phases
	if phase_i >= phases.size():
		_complete()
		return
	phase = phases[phase_i]
	if phase.has("lines"):
		voice.say(phase.lines)
	if String(phase.type) == "boss":
		fail_t = -1.0  # tijdens een eindbaas geen tijdsdruk
	if phase.has("fail_timer"):
		fail_t = float(phase.fail_timer)
		fail_total = fail_t
		fail_label = String(phase.fail_label)
	match String(phase.type):
		"targets":
			_spawn_targets(String(phase.kind), int(phase.count))
		"boss":
			var k := String(phase.kind)
			# Grote schepen komen van ver aanvliegen (niet pal op je neus)
			var far := float(phase.get("dist", 50.0))
			var p := spawn_rel(0.0, far * s, alt(dpos) + (10.0 if far < 80.0 else 30.0) * s)
			boss = spawn_space(k, p)
			if phase.has("name"):
				(boss as SpaceEnemy).title = String(phase.name)
			boss.hp *= float(phase.get("hp", 1.3))
			boss.max_hp = boss.hp
			objectives = [boss]
			hud.show_message("⚠  %s APPROACHING  ⚠" % boss.display_name(), Color(1.0, 0.3, 0.2), 3.0)
			Sound.play("boss")
		"convoy":
			for k in int(phase.count):
				var ax := Vector3(cos(k * 2.1 + 0.4), 0, sin(k * 2.1 + 0.4)).normalized()
				var a0 := deg_to_rad(-38.0 - 16.0 * k)
				_add_ship("freighter", ax, a0, 20.0 + 6.0 * k, 5.5)
			hud.show_message("FREIGHTERS INBOUND", Color(1.0, 0.85, 0.3), 2.5)
		"capital":
			var sh := _add_ship("dreadnought", Vector3(1, 0, 0.35).normalized(), deg_to_rad(-45.0), 34.0, 3.2)
			for p: Array in sh.parts:
				if (p[0] as SBTarget).kind != "bridge":
					objectives.append(p[0])
			hud.show_message("⚠  IRON VERDICT  ⚠", Color(1.0, 0.3, 0.2), 3.0)
			Sound.play("boss", 0.7)
		"sat":
			var t: SBTarget = sats[int(phase.index)]
			t.shielded = false
			objectives = [t]
			hud.show_message("TARGET: SENSOR SATELLITE %d" % (int(phase.index) + 1), Color(1.0, 0.85, 0.3), 2.5)
		"levelup":
			gain_xp(maxi(1, xp_need - xp))
			hud.show_message("LEVEL UP!", Color(0.5, 1.0, 0.5), 2.0)
		"wave":
			_wave_no += 1
			var list: Array = _squadron(int(phase.get("fighters", 3)))
			for i in int(phase.get("bombers", 0)):
				list.append(spawn_space("bomber", _space_point("bomber")))
			objectives = list
			hud.show_message("WAVE %d" % _wave_no, Color(1.0, 0.55, 0.3), 2.0)
			Sound.play("launch", 0.8, -4.0)
		"gate":
			gate = SBProps.stargate(s, gate_r)
			gate.transform = _gate_xf
			gate.scale = Vector3.ONE * 0.05
			level.get_parent().add_child(gate)
			_gate_prev = (_gate_xf.affine_inverse() * dpos).z
			var tw := gate.create_tween()
			tw.tween_property(gate, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			hud.show_message("FLY THROUGH THE STARGATE!", Color(0.4, 0.85, 1.0), 3.0)
			Sound.play("levelup", 0.6)
			for i in int(phase.get("chasers", 0)):
				spawn_space("fighter", _space_point("fighter"))
		"escape":
			escape_t = float(phase.time)
			ending = true
			for e in enemies.duplicate():
				if not e.objective:
					_kill(e)
			hud.show_message("CLIMB TO %d m!" % int(phase.alt), Color(1.0, 0.3, 0.25), 3.0)
			Sound.play("boss", 0.6)
		_:
			_custom_phase()
	obj_total = objectives.size()
	_last_alive = obj_total


func _add_ship(k: String, ax: Vector3, a0: float, altitude: float, sp: float) -> SBShip:
	var sh := SBShip.new()
	sh.setup(k, self, smap, ax, a0, altitude, sp)
	level.get_parent().add_child(sh)
	ships.append(sh)
	for p: Array in sh.parts:
		var t := p[0] as SBTarget
		level.get_parent().add_child(t)
		enemies.append(t)
		if k == "freighter" and t.objective:
			objectives.append(t)
	sh.step(0.0)
	return sh


## Plekken op de romp voor de doelen van deze fase.
func _spawn_targets(k: String, n: int) -> void:
	var dirs: Array = []
	var C := smap.C
	var R := smap.R
	match k:
		"pylon":
			var b := smap.surface_basis(smap.crater_dir)
			for i in n:
				var a := TAU * i / n + 0.4
				var off := (b.x * cos(a) + b.z * sin(a))
				dirs.append((smap.crater_dir * cos(smap.crater_ang * 1.18) + off * sin(smap.crater_ang * 1.18)).normalized())
		"core", "reactor":
			dirs.append(smap.crater_dir)
		"vent":
			var tn := smap.trench_n
			var d0 := (Vector3.UP - tn * Vector3.UP.dot(tn)).normalized()
			for a: float in [22.0, -38.0, 62.0]:
				dirs.append(d0.rotated(tn, deg_to_rad(a)))
		_:
			dirs = _hull_sites(n)
	for i in dirs.size():
		var d: Vector3 = dirs[i]
		var t := SBTarget.new()
		t.setup_target(k, s, 1.0 + 0.2 * (wave - 1))
		var b := smap.surface_basis(d, rng.randf() * TAU)
		var base := C + d * R
		if k == "core" or k == "reactor":
			base = C + d * (R + 0.5 * s)
		level.get_parent().add_child(t)
		t.place(base, b)
		if k == "reactor":
			t.rise = 0.0
		enemies.append(t)
		objectives.append(t)
	hud.show_message("TARGETS: %d × %s" % [dirs.size(), SBTarget.TNAMES.get(k, k)], Color(1.0, 0.85, 0.3), 2.5)


## Vrije plekken op de romp, verspreid rond de drone, 30 tot 85 meter verderop.
func _hull_sites(n: int) -> Array:
	var out: Array = []
	var u0 := up_at(dpos)
	var t1 := u0.cross(Vector3.FORWARD if absf(u0.z) < 0.9 else Vector3.RIGHT).normalized()
	var start := rng.randf() * TAU
	for i in n:
		var best := Vector3.ZERO
		for tries in 60:
			var a := start + TAU * i / n + rng.randf_range(-0.35, 0.35)
			var arc := rng.randf_range(30.0, 85.0) * s / smap.R
			var axis := t1.rotated(u0, a)
			var d := u0.rotated(axis, arc).normalized()
			if absf(d.dot(smap.trench_n)) * SpaceMap.RADIUS < SpaceMap.TRENCH_HALF + 9.0:
				continue
			if d.angle_to(smap.crater_dir) < smap.crater_ang * 1.4:
				continue
			var ok := true
			for o: Vector3 in out:
				if o.angle_to(d) * smap.R < 30.0 * s:
					ok = false
			var base := smap.C + d * smap.R
			if ok and not clear_spot(base + d * 3.5 * s, 3.0 * s):
				ok = false
			if ok:
				best = d
				break
		if best == Vector3.ZERO:
			best = u0.rotated(t1.rotated(u0, start + TAU * i / n), 50.0 * s / smap.R)
		out.append(best)
	return out


func _phase_done() -> bool:
	match String(phase.get("type", "")):
		"targets", "convoy", "sat", "wave":
			return _alive_objectives() == 0
		"levelup":
			return not choosing and pending == 0
		"gate":
			if gate == null:
				return false
			var lp := gate.global_transform.affine_inverse() * dpos
			var crossed := signf(lp.z) != signf(_gate_prev) and Vector2(lp.x, lp.y).length() < gate_r
			_gate_prev = lp.z
			if crossed:
				_hyperjump()
				_complete()
			return false
		"boss":
			return boss == null or not is_instance_valid(boss) or boss.hp <= 0.0
		"capital":
			var sh: SBShip = ships[0] if not ships.is_empty() else null
			if sh == null:
				return true
			# Eerst batterijen en motoren, dan valt het schild van de brug weg
			if _alive_objectives() == 0 and objectives.size() > 0:
				for p: Array in sh.parts:
					if not is_instance_valid(p[0]):
						continue
					var t := p[0] as SBTarget
					if t.kind == "bridge" and t.shielded:
						t.shielded = false
						objectives = [t]
						obj_total = 1
						voice.say([["kit", "Bridge shields failing. Target the bridge!"]])
						hud.show_message("BRIDGE EXPOSED!", Color(1.0, 0.85, 0.3), 2.5)
						return false
				return objectives.size() == 1 and _alive_objectives() == 0
			return false
	return _custom_done()


## Voor subklassen (SBGround): eigen fasetypes starten en afronden.
func _custom_phase() -> void:
	pass


func _custom_done() -> bool:
	return false


## Voor subklassen: eigen regel in het missiepaneel ("" = standaard).
func custom_line() -> String:
	return ""


## Voor subklassen: extra markeringen [positie, naam, hp 0..1, blauw (schild/doel)].
func extra_marks() -> Array:
	return []


## Radar: posities van eigen toestellen (groen) en gevaren zoals zoeklichten (oranje).
func radar_friends() -> Array:
	return []


func radar_hazards() -> Array:
	return []


## Bereik van de radar in meters.
func radar_range() -> float:
	return 260.0


## Radar: alleen vijanden die echt in de wereld zijn (zichtbaar, niet meer onder de romp
## of de grond) en niet ver boven/onder je (de radar is plat; anders lijken ze vlakbij).
func radar_shows(e: SwarmEnemy) -> bool:
	if not e.is_visible_in_tree():
		return false
	var se := e as SpaceEnemy
	if se != null and (se.kind == "turret" or se.kind == "sniper") and se._rise < 1.0:
		return false
	var up := up_at(dpos)
	return absf((e.position - dpos).dot(up)) < radar_range() * s * 0.35


## Voor de testpiloot: waar kijkt hij heen? (null = in de vliegrichting)
func test_look() -> Variant:
	return null


## Voor de testpiloot: waar moet hij nu heen? (null = bij de doelen zweven)
func test_point() -> Variant:
	return null


func _alive_objectives() -> int:
	var n := 0
	for o in objectives:
		if is_instance_valid(o) and (o as SwarmEnemy).hp > 0.0:
			n += 1
	return n


func _process(delta: float) -> void:
	var before := _last_alive
	_check_launch()
	super._process(delta)
	if not started or failed:
		_update_ships(delta)
		_fx_extra(delta)
		return
	_update_ships(delta)
	_fx_extra(delta)
	if success:
		return
	var after := _alive_objectives()
	_last_alive = after
	if after < before and String(phase.get("type", "")) in ["targets", "convoy"] and after > 0:
		var k := "freighter" if String(phase.type) == "convoy" else String(phase.get("kind", ""))
		if SBStory.TARGET_LINES.has(k):
			voice.say([["kit", String(SBStory.TARGET_LINES[k]) % after]])
		# Pilaren vertragen het kanon
		if k == "pylon" and fail_t > 0.0:
			fail_t += 20.0
	if not _low_said and hp < max_hp * 0.3:
		_low_said = true
		voice.say([SBStory.LOW_HP[rng.randi() % SBStory.LOW_HP.size()]])
	if fail_t > 0.0:
		# Missie 3: zolang er gevochten wordt kunnen de vrachtschepen niet docken
		if not fight_hold():
			fail_t -= delta
		for w: int in [60, 30, 10]:
			if fail_t < w and not _warn_said.has(w) and fail_total > w + 5:
				_warn_said[w] = true
				voice.say([["kit", "%s: %d seconds!" % [fail_label.capitalize(), w]]])
				Sound.play("ding", 0.7)
		if fail_t <= 0.0:
			_fail_timer()
			return
	if escape_t > 0.0:
		_escape(delta)
		return
	if _phase_done():
		_next_phase()


## Staat de dock-timer stil omdat er vijanden in de buurt zijn?
func fight_hold() -> bool:
	if not bool(phase.get("fight_pause", false)):
		return false
	for e in enemies:
		if is_instance_valid(e) and not e.objective and not e is SBTarget and e.hp > 0.0 and e.position.distance_to(dpos) < 90.0 * s:
			return true
	return false


func _update_ships(dt: float) -> void:
	for sh: SBShip in ships.duplicate():
		if not is_instance_valid(sh):
			ships.erase(sh)
			continue
		sh.step(dt)
		if not sh.dead and sh.kind == "freighter" and sh.alive_goals().is_empty():
			_ship_down(sh)
		elif not sh.dead and sh.kind == "dreadnought" and sh.alive_parts().is_empty():
			_ship_down(sh)


func _ship_down(sh: SBShip) -> void:
	sh.dead = true
	# Wat er nog op zit (vries-turret) gaat mee de lucht in
	for pa: Array in sh.alive_parts():
		_kill(pa[0])
	var p := sh.global_position
	var big := sh.kind == "dreadnought"
	for k in (14 if big else 6):
		var off := sh.global_basis * Vector3(rng.randf_range(-1, 1) * 4.0, rng.randf_range(-1, 1) * 2.0, rng.randf_range(-1, 1) * sh.length * 0.5) * s
		add_fx(p + off, 1.0 * s, (10.0 if big else 6.0) * s, rng.randf_range(0.5, 1.1), Color(1.0, 0.6, 0.2, 0.85))
	add_fx(p, 2.0 * s, (sh.length * 0.9) * s, 1.2, Color(1.0, 0.95, 0.7, 0.9))
	for k in 60:
		debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 16.0 * s,
			t = 2.0, life = 2.0, col = Color(0.3, 0.3, 0.32) if k % 3 else Color(1.0, 0.6, 0.2), sz = 0.5 * s, g = 0.0})
	Sound.play("boom_big", 0.6)
	_shake = 1.0
	combo.add_bonus(4000 if not big else 15000)
	hud.show_message(("FREIGHTER DESTROYED" if not big else "IRON VERDICT DESTROYED!"), Color(0.5, 1.0, 0.5), 2.5)
	ships.erase(sh)
	sh.queue_free()


func _fail_timer() -> void:
	failed = true
	ending = true
	over = true
	drone.input_enabled = false
	_flash = 1.0
	hud.show_message("MISSION FAILED", Color(1.0, 0.25, 0.2), 0.0)
	Sound.play("boom_big", 0.5)
	if String(mission.id) == "m4":
		_beam()
	voice.say_now(mission.get("fail", SBStory.FAIL_DEFAULT))
	_finish_later(5.0)


## Het superlaserkanon vuurt (missie mislukt).
func _beam() -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.0 * s
	cm.bottom_radius = 3.0 * s
	cm.height = 600.0 * s
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.4, 0.2) * 4.0
	mi.material_override = m
	var d := smap.crater_dir
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, d)), smap.C + d * (smap.R + 300.0 * s))
	level.get_parent().add_child(mi)


## Laatste fase van missie 6: de reactor ontploft, klim naar veilige hoogte.
func _escape(dt: float) -> void:
	escape_t -= dt
	_shake = maxf(_shake, 0.35)
	_boom_t -= dt
	if _boom_t <= 0.0:
		_boom_t = rng.randf_range(0.25, 0.6)
		var p := ground_point(dpos + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 40.0 * s)
		add_fx(p, 1.0 * s, rng.randf_range(5.0, 12.0) * s, 0.9, Color(1.0, 0.5, 0.2, 0.9))
		play_at("boom", p, rng.randf_range(0.5, 0.8), 6.0)
	if alt(dpos) >= float(phase.alt) * s:
		escape_t = -1.0
		_station_blows()
		# Veilig: nu nog door de stargate
		_next_phase()
	elif escape_t <= 0.0:
		escape_t = -1.0
		failed = true
		over = true
		drone.input_enabled = false
		_station_blows()
		hud.show_message("TOO LOW... DRONE LOST", Color(1.0, 0.25, 0.2), 0.0)
		voice.say_now(mission.fail)
		_finish_later(6.0)


## Het Sterrenfort ontploft: witte flits, een uitdijende vuurbal en het station verdwijnt.
func _station_blows() -> void:
	_flash = 1.0
	Sound.play("boom_big", 0.4)
	Sound.play("boom_big", 0.7)
	_blast = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	_blast.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.7, 0.35, 0.9)
	_blast.material_override = m
	_blast.position = smap.C
	_blast.scale = Vector3.ONE * smap.R
	level.get_parent().add_child(_blast)
	_blast_t = 0.0
	level.visible = false
	for e in enemies.duplicate():
		_kill(e)
	for sh: SBShip in ships.duplicate():
		sh.queue_free()
	ships.clear()


func _fx_extra(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 0.6)
	_shake = maxf(0.0, _shake - dt * 0.8)
	var cam := drone.camera
	if _shake > 0.0:
		cam.h_offset = rng.randf_range(-1, 1) * 0.03 * s * _shake
		cam.v_offset = rng.randf_range(-1, 1) * 0.03 * s * _shake
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	if _blast_t >= 0.0 and _blast != null:
		_blast_t += dt
		var k := _blast_t / 4.0
		_blast.scale = Vector3.ONE * smap.R * (1.0 + 2.5 * ease(minf(k, 1.0), 0.4))
		(_blast.material_override as StandardMaterial3D).albedo_color.a = clampf(0.9 - k * 0.8, 0.0, 1.0)
		if k > 1.3:
			_blast.queue_free()
			_blast = null
			_blast_t = -1.0


## Door de stargate: sterren rekken uit tot strepen, het beeld wordt wit en je bent weg.
func _hyperjump() -> void:
	Sound.play("launch", 0.4)
	Sound.play("boss", 1.8, -4.0)
	hud.show_message("HYPERSPACE JUMP!", Color(0.5, 0.9, 1.0), 3.0)
	drone.input_enabled = false
	drone.freeze = true
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float k = 0.0;
float h(float n) { return fract(sin(n * 91.7) * 43758.5453); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(16.0 / 9.0, 1.0);
	float r = length(p);
	float a = atan(p.y, p.x);
	float lane = floor((a / 6.2832 + 0.5) * 220.0);
	float sp = 0.4 + h(lane) * 1.6;
	float pos = fract(h(lane + 7.0) + TIME * sp * (0.5 + k * 3.0));
	float len = 0.02 + k * k * 0.6;
	float d = r - pos * 1.2;
	float streak = smoothstep(-len, 0.0, d) * smoothstep(0.01, 0.0, d) * step(0.35, h(lane + 3.0));
	vec3 col = mix(vec3(0.5, 0.8, 1.0), vec3(1.0), h(lane + 11.0));
	float tunnel = smoothstep(0.1, 0.9, r) * k * 0.35;
	vec3 c = col * streak * (0.4 + k) + vec3(0.2, 0.45, 1.0) * tunnel;
	float white = smoothstep(0.75, 1.0, k);
	COLOR = vec4(mix(c, vec3(1.0), white), clamp(streak * k * 1.5 + tunnel + white, 0.0, 1.0));
}"""
	sm.shader = sh
	rect.material = sm
	layer.add_child(rect)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("k", v), 0.0, 0.7, 1.4).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(drone.camera, "fov", minf(drone.camera.fov + 40.0, 140.0), 1.6).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("k", v), 0.7, 1.0, 0.8)
	tw.tween_interval(1.0)
	tw.tween_method(func(v: float) -> void: sm.set_shader_parameter("k", v), 1.0, 0.85, 1.5)


func _complete() -> void:
	if success:
		return
	success = true
	ending = true
	close_choice()
	inv = 9999.0
	fail_t = -1.0
	hud.show_message("MISSION COMPLETE", Color(0.5, 1.0, 0.5), 0.0)
	Sound.play("fanfare")
	combo.add_bonus(10000 * int(mission.level))
	for e in enemies.duplicate():
		if not e.objective:
			_kill(e)
	voice.say(mission.done)
	SBSave.record_mission(String(mission.id), time, kills)
	_finish_later(7.0)


func _finish_later(t: float) -> void:
	session.extra_result = make_result()
	await get_tree().create_timer(t).timeout
	# Wacht tot de radio klaar is (maar niet eindeloos)
	var w := 0.0
	while voice.busy() and w < 8.0:
		await get_tree().create_timer(0.25).timeout
		w += 0.25
	if is_inside_tree():
		close_choice()
		session.extra_result = make_result()
		session.finish_now()


# ================================================================== HUD

## Missiepaneel (rechtsboven) en markeringen op de doelen, met pijlen aan de rand als ze
## buiten beeld zijn. Ook de tijdsdruk (kanon, vrachtschepen) en de ontsnappingshoogte.
class MissionHUD:
	extends CanvasLayer
	var g: SBMission
	var _c: Control
	var _t := 0.0

	func _ready() -> void:
		layer = 4
		_c = Control.new()
		_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_c.draw.connect(_draw_it)
		add_child(_c)

	func _process(d: float) -> void:
		_t += d
		_c.queue_redraw()

	func _txt(p: Vector2, t: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		var f := ThemeDB.fallback_font
		_c.draw_string_outline(f, p, t, align, w, size, 5, Color(0, 0, 0, 0.8 * col.a))
		_c.draw_string(f, p, t, align, w, size, col)

	func _to_screen(cam: Camera3D, p: Vector3) -> Vector2:
		var vp := cam.get_viewport().get_visible_rect().size
		var sc := _c.size / vp
		return GameState.fisheye_point(cam.unproject_position(p) * sc, _c.size)

	func _draw_it() -> void:
		var sz := _c.size
		var m: Dictionary = g.mission
		var col: Color = m.col
		# Paneel rechtsboven
		var pr := Rect2(sz.x - 380, 120, 360, 112)
		_c.draw_rect(pr, Color(0.0, 0.02, 0.05, 0.62))
		_c.draw_rect(pr, Color(col, 0.75), false, 2.0)
		_txt(pr.position + Vector2(14, 26), "MISSION %s  ·  %s" % [String(m.id).substr(1), m.title], 17, col)
		var ph: Dictionary = g.phase
		var line := g.custom_line()
		if line != "" and not g.success and not g.failed:
			pass
		elif g.success:
			line = "MISSION COMPLETE"
		elif g.failed:
			line = "MISSION FAILED"
		elif ph.is_empty():
			line = "THROTTLE DOWN TO ARM"
		elif String(ph.type) == "escape":
			line = "%s  %d / %d m" % [ph.get("label", "CLIMB"), int(g.alt(g.dpos) / g.s), int(ph.alt)]
		elif String(ph.type) == "boss":
			line = "DESTROY: %s" % ph.get("label", "BOSS")
		elif String(ph.type) == "levelup":
			line = "PICK AN UPGRADE"
		elif String(ph.type) == "gate":
			line = "ESCAPE: STARGATE  %d m" % int((g.gate.global_position.distance_to(g.dpos) if g.gate != null else 0.0) / g.s)
		else:
			var done := g.obj_total - g._alive_objectives()
			line = "%s  %d / %d" % [ph.get("label", "TARGETS"), done, g.obj_total]
		_txt(pr.position + Vector2(14, 56), line, 19, Color.WHITE)
		_txt(pr.position + Vector2(14, 80), "Phase %d / %d" % [clampi(g.phase_i + 1, 1, (m.phases as Array).size()), (m.phases as Array).size()], 14, UI.DIM)
		# Tijdsdruk
		if g.fail_t > 0.0 and not g.success:
			var f := clampf(g.fail_t / maxf(g.fail_total, 1.0), 0.0, 1.0)
			var br := Rect2(pr.position + Vector2(14, 90), Vector2(332, 10))
			_c.draw_rect(br, Color(0, 0, 0, 0.6))
			var bc := Color(1.0, 0.75, 0.2).lerp(Color(1.0, 0.15, 0.1), 1.0 - f)
			if g.fail_t < 15.0 and fmod(_t, 0.5) < 0.25:
				bc = Color.WHITE
			_c.draw_rect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), bc)
			var held := g.fight_hold()
			if held:
				bc = Color(0.5, 0.9, 1.0)
			_txt(Vector2(sz.x * 0.5, 150), "%s  %d:%02d%s" % [g.fail_label, int(g.fail_t) / 60, int(g.fail_t) % 60, "   ·   HELD: DOGFIGHT" if held else ""], 22, bc, HORIZONTAL_ALIGNMENT_CENTER, -1)
		if g.escape_t > 0.0:
			var ec := Color(1.0, 0.3, 0.2) if fmod(_t, 0.4) < 0.2 else Color.WHITE
			_txt(Vector2(sz.x * 0.5 - 220, sz.y * 0.3), "CLIMB!  %.1f s" % g.escape_t, 44, ec, HORIZONTAL_ALIGNMENT_CENTER, 440)
			var a := g.alt(g.dpos) / g.s
			_txt(Vector2(sz.x * 0.5 - 220, sz.y * 0.3 + 40), "ALTITUDE %d / %d m" % [int(a), int(g.phase.alt)], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 440)
		# Markeringen
		if not g.success and not g.failed:
			var cam := g.drone.camera
			var shown_ship := {}
			for o in g.objectives:
				if not is_instance_valid(o) or (o as SwarmEnemy).hp <= 0.0:
					continue
				var t := o as SwarmEnemy
				var host: Variant = (t as SBTarget).host if t is SBTarget else null
				_mark(cam, t.position, t.display_name(), t.hp / maxf(t.max_hp, 1.0), t is SBTarget and (t as SBTarget).shielded, sz)
				if host != null and is_instance_valid(host):
					shown_ship[host] = true
			if g.gate != null and String(g.phase.get("type", "")) == "gate":
				_mark(cam, g.gate.global_position, "STARGATE", 1.0, true, sz)
			for em: Array in g.extra_marks():
				_mark(cam, em[0], String(em[1]), float(em[2]), bool(em[3]), sz, true)
		if g.started and not g.success and not g.failed:
			_radar(sz)
		# Flits (station ontploft / kanon vuurt)
		if g._flash > 0.0:
			_c.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.95, 0.85, g._flash))

	## Mini-radar rechtsonder: koers-boven (wat voor je ligt staat bovenaan). Vijanden rood,
	## doelen geel, missiepunten blauw, squad groen, zoeklichten oranje. Wat buiten bereik is
	## staat als streepje op de rand: zo zie je van welke kant ze aankomen.
	func _radar(sz: Vector2) -> void:
		var R := 92.0
		var c := Vector2(sz.x - R - 28.0, sz.y - R - 120.0)
		var rng_m := g.radar_range() * g.s
		var cam := g.drone.camera
		var up := g.up_at(g.dpos)
		var fwd := -cam.global_basis.z
		fwd -= up * fwd.dot(up)
		if fwd.length() < 0.01:
			fwd = cam.global_basis.y
			fwd -= up * fwd.dot(up)
		fwd = fwd.normalized()
		var right := fwd.cross(up).normalized()
		_c.draw_circle(c, R + 4.0, Color(0.0, 0.03, 0.06, 0.7))
		_c.draw_arc(c, R + 4.0, 0, TAU, 48, Color(0.4, 0.9, 1.0, 0.7), 2.0)
		_c.draw_arc(c, R * 0.5, 0, TAU, 32, Color(0.4, 0.9, 1.0, 0.18), 1.0)
		_c.draw_line(c - Vector2(R, 0), c + Vector2(R, 0), Color(0.4, 0.9, 1.0, 0.12), 1.0)
		_c.draw_line(c - Vector2(0, R), c + Vector2(0, R), Color(0.4, 0.9, 1.0, 0.12), 1.0)
		# Draaiende sweep
		var sa := fmod(_t * 2.2, TAU) - PI * 0.5
		for k in 6:
			_c.draw_line(c, c + Vector2.from_angle(sa - k * 0.06) * R, Color(0.4, 0.9, 1.0, 0.16 - k * 0.025), 2.0)
		var to2 := func(p: Vector3) -> Vector2:
			var d := p - g.dpos
			return Vector2(d.dot(right), -d.dot(fwd)) / rng_m * R
		var blip := func(p: Vector3, col: Color, kind: int) -> void:
			var v: Vector2 = to2.call(p)
			if v.length() > R:
				# Buiten bereik: streepje op de rand
				var dir := v.normalized()
				_c.draw_line(c + dir * (R - 6.0), c + dir * (R + 6.0), col, 4.0)
				return
			var q := c + v
			match kind:
				0:
					_c.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), col)
				1:
					_c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(6, 0), q + Vector2(0, 6), q + Vector2(-6, 0)]), col)
				2:
					_c.draw_circle(q, 3.5, col)
		for p in g.radar_hazards():
			blip.call(p, Color(1.0, 0.6, 0.2, 0.85), 2)
		for em: Array in g.extra_marks():
			blip.call(em[0], Color(0.45, 0.85, 1.0), 1)
		if g.gate != null and String(g.phase.get("type", "")) == "gate":
			blip.call(g.gate.global_position, Color(0.45, 0.85, 1.0), 1)
		var objs := {}
		for o in g.objectives:
			if is_instance_valid(o) and (o as SwarmEnemy).hp > 0.0:
				objs[o] = true
				blip.call((o as SwarmEnemy).position, Color(1.0, 0.85, 0.25), 1)
		for e in g.enemies:
			if is_instance_valid(e) and e.hp > 0.0 and not objs.has(e) and not (e is SBTarget) and g.radar_shows(e):
				blip.call(e.position, Color(1.0, 0.25, 0.2), 0)
		for p in g.radar_friends():
			blip.call(p, Color(0.4, 1.0, 0.5), 2)
		# Jij in het midden
		_c.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c + Vector2(0, 3), c + Vector2(-6, 6)]), Color.WHITE)
		_txt(c + Vector2(-R, R + 22), "RADAR  %d m" % int(g.radar_range()), 13, Color(0.5, 0.9, 1.0, 0.8))

	func _mark(cam: Camera3D, p: Vector3, nm: String, hpk: float, shielded: bool, sz: Vector2, plain := false) -> void:
		var mid := sz * 0.5
		var dist := p.distance_to(g.dpos) / g.s
		var col := Color(1.0, 0.85, 0.25) if not shielded else Color(0.4, 0.8, 1.0)
		var behind := cam.is_position_behind(p)
		var sp := _to_screen(cam, p)
		var on := not behind and sp.x > 30 and sp.y > 30 and sp.x < sz.x - 30 and sp.y < sz.y - 30
		if on:
			var r := clampf(900.0 / maxf(dist, 1.0), 14.0, 46.0)
			var pulse := 1.0 + 0.08 * sin(_t * 6.0)
			var pts := PackedVector2Array([sp + Vector2(0, -r) * pulse, sp + Vector2(r, 0) * pulse, sp + Vector2(0, r) * pulse, sp + Vector2(-r, 0) * pulse, sp + Vector2(0, -r) * pulse])
			_c.draw_polyline(pts, col, 2.0)
			var hb := Rect2(sp + Vector2(-r, r + 8), Vector2(r * 2.0, 5))
			_c.draw_rect(hb, Color(0, 0, 0, 0.6))
			_c.draw_rect(Rect2(hb.position, Vector2(hb.size.x * clampf(hpk, 0.0, 1.0), hb.size.y)), col)
			_txt(sp + Vector2(r + 8, -4), nm, 13, col)
			_txt(sp + Vector2(r + 8, 14), ("SHIELDED · get close  " if shielded and nm == "SHIELD GENERATOR" else ("SHIELDED  " if shielded and nm != "STARGATE" and not plain else "")) + "%d m" % int(dist), 13, Color(1, 1, 1, 0.8))
			return
		var local := cam.global_transform.affine_inverse() * p
		var d2 := Vector2(local.x, -local.y)
		if d2.length() < 0.001:
			d2 = Vector2(0, 1)
		d2 = d2.normalized()
		var kx := (mid.x - 60.0) / maxf(absf(d2.x), 0.0001)
		var ky := (mid.y - 60.0) / maxf(absf(d2.y), 0.0001)
		var e := mid + d2 * minf(kx, ky)
		var ang := d2.angle()
		var tri := PackedVector2Array([e + Vector2(20, 0).rotated(ang), e + Vector2(-10, 13).rotated(ang), e + Vector2(-10, -13).rotated(ang)])
		_c.draw_colored_polygon(tri, col)
		_txt(e + Vector2(-30, 32), "%d m" % int(dist), 13, col)
