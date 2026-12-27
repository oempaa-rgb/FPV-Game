class_name SBGround
extends SBMission
## Campagne 2 "Ground War": missies op het oppervlak van Calder's World (SBPlanetMap).
##
## Alles van de missies rond het Sterrenfort blijft (wapens, level-ups, golven, eindbazen),
## maar dan boven heuvels, bossen en een kloof. Nieuw:
## - Night Owls: drie AI-squadleden (SBWing) die formatie vliegen, zelf schieten en roepen.
##   Bevelen met de bevelknop: ATTACK, COVER ME, REGROUP.
## - Interceptors in elementen van 2 tot 4 (met een leider), lock-on en raketten.
## - Zoeklichten met een alarmmeter (Whisper: bij vol alarm mislukt de missie).
## - Nieuwe fasen: reach, listen (afluisteren), recon (scannen), dogfight, extract (naar de LZ).

const ORDERS := ["attack", "cover", "regroup"]
const ORDER_NAMES := {"attack": "ATTACK", "cover": "COVER ME", "regroup": "REGROUP"}

var pmap: SBPlanetMap
var squad: Array = []
var order := "attack"
var missiles: Array = []
var alarm := 0.0
var spotted := false
var _unseen_t := 0.0
var _alarm_warn := {}
var listen_p := 0.0
var in_listen := false
var _chat_i := 0
var reach_p := Vector3.ZERO
var recon_pts: Array = []
var recon_i := 0
var lz := Vector3.ZERO
## Lock-on op de speler (0..1) en door wie; raketten die op de speler afkomen.
var lock_k := 0.0
var lock_by: SpaceEnemy = null
var missile_in: Dictionary = {}
var _lock_beep := 0.0
var _six_t := 0.0
var _said_t := {}
var _order_t := 0.0
var _streaks: Array = []
var _streak_mats := {}
var gh: GroundHUD
## Silent drone (Whisper): maximale hoogte boven de grond en geluid (0..1) bij hard vliegen.
var max_alt := 0.0
var noise := 0.0
var _noise_warn := 0.0
## Baken: lichtzuil + ring op de grond bij het volgende missiepunt.
var beacon: Node3D
var _beacon_ring: MeshInstance3D
## Fragiele drone (Whisper): botsen kost veel, landen breekt de propellers.
var _ground_t := 0.0
var _lore_said := false
## Benoemde Dominion-azen (First Contact): {e, id, half}. Ze komen pas als je de grot uit bent.
var aces: Array = []
var aces_pending := false

# Nieuwe fasen (missie 3-9)
var plant_pts: Array = []
var plant_i := 0
var plant_p := 0.0
var bombs: Array = []
var det_t := 0.0
var det_done := false
var trucks: Array = []  # {t, d}
var truck_path: Array = []
var truck_len := 0.0
var hold_t := 0.0
var hold_c := Vector3.ZERO
var _hold_spawn := 0.0
var front := 0.0
var front_delay := 0.0
var _fire_cd := 0.0
var _boom_cd := 0.0
var gfires: Array = []  # [MeshInstance3D, life, max, grow]
var _fire_mat: StandardMaterial3D
var front_light: OmniLight3D
var squad_off := false
var _alarm_waves := 0
## Levens van sabotagedoelen op de planeet (de Pulslaser doet maar 2 per schot).
const SAB_HP := 0.4
## Val gesprongen: alle zoeklichten worden rood en volgen je.
var trap_on := false
## Eindbaas van Blackout (zie SBNightjar).
var nightjar: SBNightjar
## Air Superiority: bij de start slaan granaten en luchtafweer om je heen in (alleen beeld en
## geluid, ze doen geen schade). Telt af vanaf de eerste fase.
var _barrage_t := -1.0
var _barrage_cd := 0.0


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	orbs_fall = false
	if bool(mission.get("spy", false)):
		# Ongewapende spionagedrone
		weapons = {}
	max_alt = float(mission.get("max_alt", 0.0))


## Start op onze landingsplaats in het zuiden, neus naar het noorden. De squad staat naast je.
func _build_start() -> void:
	pmap = smap as SBPlanetMap
	lz = pmap.spots.lz
	var xf := Transform3D(Basis.IDENTITY, lz + Vector3(0, 0.35 * s, 0))
	var in_tunnel := String(mission.get("start_in", "")) == "tunnel" and pmap.spots.has("tunnel_start")
	if in_tunnel:
		pmap.under = true
		xf = Transform3D(Basis.IDENTITY, pmap.spots.tunnel_start)
	level.spawn_transform = xf
	if level.checkpoints.is_empty():
		level.checkpoints.append(xf)
	else:
		level.checkpoints[0] = xf
	level.last_checkpoint = 0
	drone.global_transform = xf
	drone.linear_velocity = Vector3.ZERO
	# Startbeeld: achter en boven het platform, uitkijkend over het land naar het noorden
	launch_cam = Camera3D.new()
	launch_cam.fov = 72.0
	launch_cam.far = 3000.0 * s
	var eye := lz + Vector3(4.0, 5.0, 10.0) * s
	launch_cam.transform = Transform3D(Basis.IDENTITY, eye).looking_at(lz + Vector3(-2.0, 2.0, -45.0) * s, Vector3.UP)
	if in_tunnel:
		var st: Vector3 = pmap.spots.tunnel_start
		launch_cam.transform = Transform3D(Basis.IDENTITY, st + Vector3(1.5, 1.5, 3.0) * s).looking_at(st + Vector3(0, 0, -30.0) * s, Vector3.UP)
	level.get_parent().add_child.call_deferred(launch_cam)
	_use_launch_cam.call_deferred()
	if bool(mission.get("squad", false)):
		var spots := [Vector3(-3.5, 0.4, 2.0), Vector3(3.5, 0.4, 2.0), Vector3(0, 0.4, 4.5)]
		var ids := ["brannock", "spark", "bolt"]
		for i in 3:
			var w := SBWing.new()
			w.setup(ids[i], self)
			w.position = lz + spots[i] * s
			w.fwd = Vector3.FORWARD
			squad.append(w)
			level.get_parent().add_child.call_deferred(w)


func _ready() -> void:
	super._ready()
	gh = GroundHUD.new()
	gh.g = self
	add_child(gh)
	if bool(mission.get("spy", false)) and loot != null:
		# Geen kisten met upgrades: die heb je met de spionagedrone niet nodig
		loot._next_chest = 1e9
	_build_beacon()


func _intro() -> void:
	hud.add_feed("CALDER'S WORLD · MISSION %s: %s" % [String(mission.id).substr(1), mission.title])
	hud.add_feed(String(mission.goal))
	if not squad.is_empty():
		hud.add_feed("Squad orders: Q / Tab (or a free button on your radio): ATTACK, COVER ME, REGROUP")
	if bool(mission.get("silent", false)):
		hud.add_feed("SILENT DRONE: max %d m above the ground. Flying fast makes noise!" % int(max_alt))


func hud_head() -> String:
	return "C2 · MISSION %s" % String(mission.id).substr(1)


# ================================================================== wereld (vlak terrein)

## Missiepunt op de grondhoogte van de map (net erboven), zodat het nooit onder de grond zit.
func _gp(p: Vector3) -> Vector3:
	return Vector3(p.x, pmap.height(p.x, p.z) + 1.5 * s, p.z)


## Afstand over de grond (hoogte telt niet mee): je bent er zodra je erboven of ernaast vliegt.
func _hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func ground_point(p: Vector3) -> Vector3:
	return Vector3(p.x, pmap.height(p.x, p.z), p.z)


func spawn_rel(angle: float, d: float, h: float) -> Vector3:
	var f := Vector2(cam_fwd.x, cam_fwd.z)
	var a := (atan2(f.y, f.x) if f.length() > 0.01 else -PI * 0.5) + angle
	var lim := 420.0 * s
	var x := clampf(dpos.x + cos(a) * d, -lim, lim)
	var z := clampf(dpos.z + sin(a) * d, -lim, lim)
	return Vector3(x, pmap.height(x, z) + h, z)


func _space_point(_k: String) -> Vector3:
	return spawn_rel(rng.randf_range(-1.2, 1.2), rng.randf_range(150.0, 190.0) * s, rng.randf_range(26.0, 40.0) * s)


## Geen vijanden uit het niets: alles komt uit de fasen van de missie.
func _spawn(_dt: float) -> void:
	pass


func _relocate(e: SwarmEnemy) -> void:
	var se := e as SpaceEnemy
	# Grondgeschut (koepels, sluipschutters, koepels op trucks) blijft altijd staan
	if se != null and (se.kind == "turret" or se.kind == "sniper"):
		return
	if se != null and (se.kind == "interceptor" or se.kind == "talon"):
		# Te ver weggevlogen: terug het gevecht in
		if se.position.distance_to(dpos) > 280.0 * s:
			se.position = _space_point(se.kind)
			se._fwd = (dpos - se.position).normalized()
			se.state = 0
		return
	super._relocate(e)


func lock_time() -> float:
	return [3.2, 2.5, 2.0, 1.6][clampi(diff, 0, 3)]


# ================================================================== fasen

func _custom_phase() -> void:
	match String(phase.type):
		"reach":
			reach_p = _gp(pmap.point(String(phase.point)))
			hud.show_message("FLY TO: %s" % String(phase.label), Color(0.5, 0.8, 1.0), 2.5)
		"listen":
			reach_p = _gp(pmap.point(String(phase.get("point", "antenna"))))
			listen_p = 0.0
			_chat_i = 0
			hud.show_message("EAVESDROP: HOVER NEAR THE ANTENNA", Color(0.5, 0.8, 1.0), 3.0)
		"recon":
			recon_pts = []
			for k: String in phase.points:
				recon_pts.append(_gp(pmap.point(k)))
			# Verhaalplek bij het verkenningspunt (bv. het wrak van Owl Four)
			if String(phase.get("prop", "")) == "owl_wreck":
				var bx := pmap.owl_wreck(String(phase.points[0]))
				recon_pts[0] = _gp(bx)
			recon_i = 0
			hud.show_message("RECON: SCAN %d POINTS" % recon_pts.size(), Color(0.5, 0.8, 1.0), 2.5)
		"dogfight":
			var els: Array = phase.elements
			var list: Array = []
			var base_ang := rng.randf_range(-0.6, 0.6)
			for i in els.size():
				var lead := bool(phase.get("lead", false)) and i == 0
				list.append_array(_element(int(els[i]), base_ang + (i - (els.size() - 1) * 0.5) * 0.9, lead))
			objectives = list
			if bool(phase.get("trap", false)):
				_spring_trap()
			else:
				hud.show_message("BANDITS INBOUND!", Color(1.0, 0.5, 0.25), 2.5)
			Sound.play("launch", 0.7, -2.0)
		"nightjar":
			trap_on = false
			nightjar = SBNightjar.new()
			add_child(nightjar)
			nightjar.setup(self, pmap.point(String(phase.get("point", "halo"))), float(phase.get("hp", 1.0)))
			hud.show_message("⚠  SOMETHING BIG IS COMING  ⚠", Color(1.0, 0.3, 0.2), 3.0)
		"extract":
			trap_on = false
			reach_p = lz
			hud.show_message("RETURN TO THE LZ", Color(0.5, 1.0, 0.6), 2.5)
		"sabotage":
			_spawn_sabotage()
		"aces":
			if String(phase.get("exit", "cave_mouth")) == "":
				_spawn_aces()
			else:
				aces_pending = true
				reach_p = pmap.point(String(phase.get("exit", "cave_mouth")))
				hud.show_message("GET OUT OF THE CAVE!", Color(1.0, 0.6, 0.3), 2.5)
		"plant":
			plant_pts = []
			for p: Vector3 in _spot_list(String(phase.at)):
				plant_pts.append(p)
			plant_i = 0
			plant_p = 0.0
			hud.show_message(String(phase.get("msg", "PLANT THE CHARGES")), Color(1.0, 0.85, 0.3), 2.5)
		"detonate":
			det_t = float(phase.get("time", 14.0))
			det_done = false
			hud.show_message("CHARGES ARMED! GET CLEAR!", Color(1.0, 0.35, 0.2), 2.5)
			Sound.play("arm")
		"trucks":
			_spawn_trucks()
		"hold":
			hold_t = 0.0
			hold_c = _gp(pmap.point(String(phase.point)))
			_hold_spawn = 2.0
			hud.show_message("HOLD THE AREA!", Color(1.0, 0.6, 0.3), 2.5)
		"outrun":
			front = pmap.tunnels.length() + 10.0 * s
			front_delay = float(phase.get("delay", 2.5))
			reach_p = pmap.tunnels.route[0]
			hud.show_message("RUN! THE BLAST IS COMING!", Color(1.0, 0.35, 0.15), 3.0)
			Sound.play("boom_big", 0.7)
			front_light = OmniLight3D.new()
			front_light.light_color = Color(1.0, 0.5, 0.15)
			front_light.light_energy = 6.0
			front_light.omni_range = 22.0 * s
			level.get_parent().add_child(front_light)
		"warp":
			_warp(String(phase.spot))
	if phase.has("turrets"):
		for p: Vector3 in _spot_list(String(phase.turrets)):
			spawn_space("turret", p)


## Lijst met punten van een spot (array) of één punt.
func _spot_list(k: String) -> Array:
	var v: Variant = pmap.spots.get(k, null)
	if v is Array:
		return v
	if v is Vector3:
		return [v]
	return [pmap.point(k)]


## Naar de tunnels (of terug): de squad blijft achter.
func _warp(k: String) -> void:
	var p: Vector3 = pmap.spots.get(k, lz)
	pmap.under = k == "tunnel_start"
	drone.global_transform = Transform3D(Basis.IDENTITY, p)
	drone.linear_velocity = Vector3.ZERO
	dpos = p
	squad_off = pmap.under
	for w: SBWing in squad:
		if is_instance_valid(w):
			w.visible = not squad_off
	for e in enemies.duplicate():
		if not e.objective:
			_kill(e)
	Sound.play("launch", 0.6)


## Konvooi: tankwagens rijden door de kloof naar het westen.
func _spawn_trucks() -> void:
	truck_path = []
	var pts: Array = SBPlanetMap.CANYON
	for i in range(int(phase.get("from", 7)), int(phase.get("to", 1)) - 1, -1):
		var c: Vector2 = pts[i]
		truck_path.append(Vector3(c.x * s, 0.0, c.y * s))
	truck_len = 0.0
	for i in range(1, truck_path.size()):
		truck_len += (truck_path[i] as Vector3).distance_to(truck_path[i - 1])
	trucks = []
	var list: Array = []
	for i in int(phase.count):
		var tr := SBTarget.new()
		tr.setup_target("truck", s, float(phase.get("hp", 1.0)))
		level.get_parent().add_child(tr)
		enemies.append(tr)
		list.append(tr)
		var entry := {t = tr, d = -i * 16.0 * s}
		# Een paar trucks hebben een geschutskoepel op het dak
		if i in phase.get("turret_trucks", []):
			var tur := spawn_space("turret", _truck_pos(0.0)) as SpaceEnemy
			if tur != null:
				tur.mount_h = 2.85 * s  # bovenop de tank (truck: midden 1,4 + tank 1,45)
				tur.size = 1.25
				tur.scale = Vector3.ONE * tur.size * s
				entry.turret = tur
		trucks.append(entry)
	objectives = list
	# Sluipschutters op de randen van de kloof, om en om links en rechts van de route
	var ns := int(phase.get("snipers", 0))
	for i in ns:
		var d := truck_len * (i + 1.0) / (ns + 1.0)
		var p := _truck_pos(d)
		var q := _truck_pos(d + 4.0 * s)
		var side := (q - p).cross(Vector3.UP).normalized() * (1.0 if i % 2 == 0 else -1.0)
		var at := p + side * rng.randf_range(20.0, 28.0) * s
		spawn_space("sniper", Vector3(at.x, pmap.height(at.x, at.z), at.z))
	for n: int in phase.get("escort", []):
		_element(n, rng.randf_range(-1.0, 1.0), false)
	_move_trucks(0.0)
	reach_p = _truck_pos(0.0)
	hud.show_message("CONVOY: %d FUEL TRUCKS" % list.size(), Color(1.0, 0.85, 0.3), 2.5)


## Zicht tussen twee punten: zit er geen terrein (canyonwand, heuvel) tussen?
func los_clear(a: Vector3, b: Vector3) -> bool:
	for i in range(1, 12):
		var p := a.lerp(b, i / 12.0)
		if pmap.height(p.x, p.z) > p.y + 0.4 * s:
			return false
	return true


## Tijdens de konvooi-aanval: om de zoveel tijd duikt er een element interceptors op je neer
## (zolang er nog trucks rijden), zodat je tegelijk moet dogfighten.
var _raid_t := 12.0
func _truck_raids(dt: float) -> void:
	var every := float(phase.get("raid_every", 0.0))
	if every <= 0.0 or _alive_objectives() == 0:
		return
	_raid_t -= dt
	if _raid_t > 0.0:
		return
	var alive := 0
	for e in enemies:
		var se := e as SpaceEnemy
		if se != null and se.hp > 0.0 and (se.kind == "interceptor" or se.kind == "talon"):
			alive += 1
	_raid_t = every
	if alive >= 6:
		return
	for e: SpaceEnemy in _element(2 + rng.randi_range(0, 1), rng.randf_range(-0.8, 0.8), false):
		e.state = 0
		e.tgt = null
	hud.show_message("INTERCEPTORS INBOUND", Color(1.0, 0.45, 0.3), 1.8)


func _truck_pos(d: float) -> Vector3:
	d = clampf(d, 0.0, truck_len)
	var acc := 0.0
	for i in range(1, truck_path.size()):
		var a: Vector3 = truck_path[i - 1]
		var b: Vector3 = truck_path[i]
		var l := a.distance_to(b)
		if acc + l >= d:
			var p := a.lerp(b, (d - acc) / maxf(l, 0.001))
			p.y = pmap.height(p.x, p.z)
			return p
		acc += l
	var e: Vector3 = truck_path[-1]
	return Vector3(e.x, pmap.height(e.x, e.z), e.z)


func _move_trucks(dt: float) -> void:
	var sp := float(phase.get("speed", 7.0)) * s
	var lead := -1e9
	for tk: Dictionary in trucks:
		# Eerst controleren: een kapotgeschoten truck is al vrijgegeven (toewijzen aan een getypte var faalt dan)
		if not is_instance_valid(tk.t) or (tk.t as SBTarget).hp <= 0.0:
			# Truck kapot: de koepel erop gaat mee
			if tk.has("turret") and is_instance_valid(tk.turret) and (tk.turret as SpaceEnemy).hp > 0.0:
				damage_direct(tk.turret, (tk.turret as SpaceEnemy).hp + 1.0, (tk.turret as SpaceEnemy).position)
			continue
		var tr: SBTarget = tk.t
		tk.d = float(tk.d) + sp * dt
		var p := _truck_pos(maxf(float(tk.d), 0.0))
		var q := _truck_pos(maxf(float(tk.d), 0.0) + 4.0 * s)
		var dir := q - p
		dir.y = 0.0
		var b := Basis.looking_at(dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD, Vector3.UP)
		tr.place(p, b)
		if tk.has("turret") and is_instance_valid(tk.turret):
			(tk.turret as SpaceEnemy).position = p
		lead = maxf(lead, float(tk.d))
		reach_p = p
	if lead >= truck_len:
		_fail_with("THE CONVOY GOT THROUGH", [["reyes", "The convoy made it to Iron Root. Fall back, Thomas."]])


## Sabotagedoelen op de grond rond een punt (of precies op een spot, zoals de pomp in de grot).
func _spawn_sabotage() -> void:
	var k := String(phase.get("kind", "relay"))
	var n := int(phase.get("count", 1))
	var pk := String(phase.point)
	var c := pmap.point(pk)
	reach_p = _gp(c)
	var spread := float(phase.get("spread", 9.0)) * s
	var list: Array = []
	var fixed: Array = _spot_list(String(phase.at)) if phase.has("at") else []
	if not fixed.is_empty():
		n = fixed.size()
	for i in n:
		var p := c
		if not fixed.is_empty():
			p = fixed[i]
		else:
			if n > 1:
				var a := TAU * i / n + 0.5
				p = c + Vector3(cos(a), 0.0, sin(a)) * spread
			p.y = pmap.height(p.x, p.z)
		var t := SBTarget.new()
		# Grondmissies: doelen zakken sneller in, zodat je meteen ziet dat je raakt
		t.setup_target(k, s, float(phase.get("hp", 1.0)) * SAB_HP)
		t.title = String(phase.get("name", ""))
		level.get_parent().add_child(t)
		t.place(p, Basis(Vector3.UP, rng.randf() * TAU))
		enemies.append(t)
		list.append(t)
	objectives = list
	hud.show_message("SABOTAGE: %d × %s" % [n, String(phase.get("name", SBTarget.TNAMES.get(k, k)))], Color(1.0, 0.85, 0.3), 2.5)


func _update_barrage(dt: float) -> void:
	if _barrage_t < 0.0:
		_barrage_t = 0.0
		hud.show_message("YOU'RE UNDER FIRE!", Color(1.0, 0.4, 0.2), 2.5)
	_barrage_t += dt
	var dur := float(mission.barrage)
	if _barrage_t > dur:
		return
	_barrage_cd -= dt
	if _barrage_cd > 0.0:
		return
	# In het begin het heftigst, daarna dunt het uit
	var k := 1.0 - _barrage_t / dur
	_barrage_cd = lerpf(0.9, 0.18, k) * rng.randf_range(0.6, 1.3)
	var a := rng.randf() * TAU
	var near := rng.randf() < 0.25
	var dist := rng.randf_range(9.0, 16.0) if near else rng.randf_range(16.0, 60.0)
	var p := dpos + Vector3(cos(a), 0, sin(a)) * dist * s
	if rng.randf() < 0.35:
		# Luchtafweer: zwarte rookwolk met een flits in de lucht
		p.y = dpos.y + rng.randf_range(4.0, 22.0) * s
		add_fx(p, 0.3 * s, 3.5 * s, 0.35, Color(1.0, 0.85, 0.5, 0.9))
		add_fx(p, 1.0 * s, 5.0 * s, 1.6, Color(0.08, 0.08, 0.09, 0.8))
		play_at("boom", p, rng.randf_range(1.3, 1.6), -4.0)
	else:
		# Inslag op de grond: vuurbal, aarde en rook, een brandend gat
		p.y = pmap.height(p.x, p.z)
		add_fx(p, 0.5 * s, rng.randf_range(5.0, 8.0) * s, 0.6, Color(1.0, 0.6, 0.2, 0.95))
		add_fx(p, 0.3 * s, 3.0 * s, 0.25, Color(1.0, 1.0, 0.85, 1.0))
		add_fx(p + Vector3(0, 2.0 * s, 0), 1.5 * s, 7.0 * s, 2.2, Color(0.12, 0.1, 0.09, 0.7))
		for j in 14:
			debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.8, 2.2), rng.randf_range(-1, 1)) * 7.0 * s,
				t = 1.6, life = 1.6, col = Color(0.3, 0.22, 0.15) if j % 3 else Color(1.0, 0.6, 0.2), sz = 0.3 * s, g = 9.0 * s})
		_gfire(p, rng.randf_range(2.0, 3.5), rng.randf_range(4.0, 8.0))
		play_at("boom_big" if near else "boom", p, rng.randf_range(0.7, 1.0), 0.0)
	if near:
		add_shake(0.45)


## Het is een val: sirene, alle zoeklichten rood op jou, het scherm schudt en van alle
## kanten komt een zwerm interceptors aan (de elementen staan in een kring om je heen).
func _spring_trap() -> void:
	trap_on = true
	Sound.play("siren", 1.0, 0.0)
	Sound.play("boss", 0.8, -2.0)
	add_shake(0.6)
	hud.show_message("IT'S A TRAP!", Color(1.0, 0.2, 0.15), 3.5)
	add_fx(dpos, 1.0 * s, 60.0 * s, 0.8, Color(1.0, 0.15, 0.1, 0.6))


## De azen verschijnen buiten, tussen jou en de LZ, met hun escorte.
func _spawn_aces() -> void:
	aces_pending = false
	var list: Array = []
	var defs: Array = phase.aces
	for i in defs.size():
		var d: Array = defs[i]
		var p := spawn_rel(-0.7 + 0.7 * i, rng.randf_range(110.0, 130.0) * s, 30.0 * s)
		var e := spawn_space("talon", p) as SpaceEnemy
		e.title = String(d[1])
		e.hp *= float(d[2])
		e.max_hp = e.hp
		aces.append({e = e, id = String(d[0]), half = false})
		list.append(e)
	for n: int in phase.get("escort", []):
		list.append_array(_element(n, rng.randf_range(-1.0, 1.0), false))
	objectives = list
	obj_total = list.size()
	_last_alive = obj_total
	voice.say(phase.get("taunts", []))
	hud.show_message("⚠  DOMINION ACES  ⚠", Color(1.0, 0.3, 0.2), 3.0)
	Sound.play("boss", 0.8)


## Een element interceptors in formatie (eerste = leider), ver weg op de rand van het gevecht.
func _element(n: int, ang: float, lead: bool) -> Array:
	var c := spawn_rel(ang, rng.randf_range(150.0, 180.0) * s, rng.randf_range(28.0, 38.0) * s)
	var to := (dpos - c)
	to.y = 0.0
	to = to.normalized()
	var right := to.cross(Vector3.UP)
	var slots := [Vector3.ZERO, Vector3(-4.5, 0.0, 4.0), Vector3(4.5, 0.0, 4.0), Vector3(0.0, 1.5, 8.0)]
	var out: Array = []
	var first: SpaceEnemy = null
	for i in n:
		var sl: Vector3 = slots[i % slots.size()]
		var p := c + right * sl.x * s + Vector3.UP * sl.y * s - to * sl.z * s
		var e := spawn_space("talon" if lead and i == 0 else "interceptor", p) as SpaceEnemy
		e._fwd = to
		if i == 0:
			first = e
		else:
			e.leader = first
			e.slot = sl
		out.append(e)
	return out


func _custom_done() -> bool:
	match String(phase.get("type", "")):
		"reach":
			if _hd(dpos, reach_p) < float(phase.get("radius", 14.0)) * s:
				Sound.play("ding", 1.2)
				return true
		"listen":
			return listen_p >= 1.0
		"recon":
			return recon_i >= recon_pts.size()
		"dogfight", "sabotage":
			return _alive_objectives() == 0
		"aces":
			return not aces_pending and _alive_objectives() == 0
		"extract":
			var flat := Vector2(dpos.x - lz.x, dpos.z - lz.z).length()
			return flat < 9.0 * s and alt(dpos) < 6.0 * s
		"plant":
			return plant_i >= plant_pts.size()
		"detonate":
			return det_done and det_t < -1.5
		"trucks":
			return _alive_objectives() == 0
		"hold":
			return hold_t >= float(phase.time)
		"nightjar":
			return nightjar != null and nightjar.done
		"outrun":
			return pmap.tunnels.progress(dpos) < 6.0 * s
		"warp":
			return true
	return false


func custom_line() -> String:
	match String(phase.get("type", "")):
		"reach":
			return "%s  %d m" % [phase.label, int(_hd(dpos, reach_p) / s)]
		"listen":
			return "EAVESDROP  %d%%%s" % [int(listen_p * 100.0), "" if in_listen else "  ·  get closer"]
		"recon":
			if recon_i < recon_pts.size():
				return "RECON %d / %d  ·  %d m" % [recon_i, recon_pts.size(), int(_hd(dpos, recon_pts[recon_i]) / s)]
		"dogfight":
			return "%s  %d / %d" % [phase.label, obj_total - _alive_objectives(), obj_total]
		"extract":
			return "RETURN TO LZ  %d m" % int(_hd(dpos, lz) / s)
		"sabotage":
			return "%s  %d / %d  ·  %d m" % [phase.label, obj_total - _alive_objectives(), obj_total, int(_hd(dpos, reach_p) / s)]
		"aces":
			if aces_pending:
				return "GET OUT OF THE CAVE"
			return "%s  %d / %d" % [phase.label, obj_total - _alive_objectives(), obj_total]
		"plant":
			if plant_i < plant_pts.size():
				return "%s %d / %d  ·  %d%%  ·  %d m" % [phase.label, plant_i + 1, plant_pts.size(), int(plant_p * 100.0), int(dpos.distance_to(plant_pts[plant_i]) / s)]
		"detonate":
			return "GET CLEAR  %d s  ·  %d / %d m" % [maxi(0, ceili(det_t)), int(_bomb_dist() / s), int(phase.get("radius", 60.0))]
		"trucks":
			return "%s  %d / %d left" % [phase.label, _alive_objectives(), obj_total]
		"nightjar":
			if nightjar == null:
				return "NIGHTJAR"
			var st := ["INCOMING", "STAGE 1/3 · LANTERNS", "STAGE 2/3 · TWIN BLADES", "STAGE 3/3 · THE HEART", "GOING DOWN"]
			var line := "NIGHTJAR  ·  " + String(st[clampi(nightjar.stage, 0, 4)])
			if nightjar.trans > 0.0:
				line = "NIGHTJAR  ·  TRANSFORMING..."
			elif nightjar.stage == 1 or nightjar.stage == 2:
				line += "  ·  %d left" % _alive_objectives()
			elif nightjar.stage == 3 and is_instance_valid(nightjar.heart):
				line += "  ·  %d%%" % int(nightjar.heart.hp / nightjar.heart.max_hp * 100.0)
			return line
		"hold":
			var inr := _hd(dpos, hold_c) < float(phase.get("radius", 45.0)) * s
			return "%s  %d s%s" % [phase.label, maxi(0, ceili(float(phase.time) - hold_t)), "" if inr else "  ·  GET BACK IN THE ZONE"]
		"outrun":
			var gap := (front - pmap.tunnels.progress(dpos)) / s
			return "%s  ·  EXIT %d m  ·  BLAST %d m BEHIND" % [phase.label, int(pmap.tunnels.progress(dpos) / s), maxi(0, int(gap))]
	return ""


func extra_marks() -> Array:
	if pmap != null and pmap.under and pmap.tunnels != null and String(phase.get("type", "")) == "sabotage" and _alive_objectives() > 0:
		# In de tunnels: een pijl een stukje verder langs de route, zodat je de weg vindt
		var tn := pmap.tunnels
		if tn.progress(dpos) < tn.length() - 10.0 * s:
			return [[tn.point_at(tn.progress(dpos) + 24.0 * s), "THIS WAY", 1.0, true]]
	match String(phase.get("type", "")):
		"reach":
			return [[reach_p, String(phase.label), 1.0, true]]
		"listen":
			return [[reach_p, "ANTENNA", listen_p, true]]
		"recon":
			if recon_i < recon_pts.size():
				return [[recon_pts[recon_i], "SCAN POINT %d" % (recon_i + 1), 1.0, true]]
		"extract":
			return [[lz + Vector3.UP * 2.0 * s, "LZ", 1.0, true]]
		"sabotage":
			if _hd(dpos, reach_p) > 40.0 * s:
				return [[reach_p + Vector3.UP * 4.0 * s, String(phase.label), 1.0, true]]
		"aces":
			if aces_pending:
				return [[reach_p, "EXIT", 1.0, true]]
		"plant":
			if plant_i < plant_pts.size():
				return [[plant_pts[plant_i], String(phase.get("mark", "PLANT")), plant_p, true]]
		"hold":
			return [[hold_c + Vector3.UP * 3.0 * s, "HOLD", clampf(hold_t / float(phase.time), 0.0, 1.0), true]]
		"outrun":
			return [[pmap.tunnels.route[0], "EXIT", 1.0, true]]
	return []


func radar_friends() -> Array:
	var out: Array = []
	for w: SBWing in squad:
		if is_instance_valid(w) and not w.out:
			out.append(w.global_position)
	return out


func radar_hazards() -> Array:
	if not bool(mission.get("lights", false)):
		return []
	var out: Array = []
	for l: Dictionary in pmap.lights:
		out.append((l.pivot as Node3D).global_position)
	return out


func radar_range() -> float:
	return 220.0


## In de tunnels zie je de vijanden aan de oppervlakte niet op je radar.
func radar_shows(e: SwarmEnemy) -> bool:
	if pmap != null and pmap.under and e.position.y > pmap.height(e.position.x, e.position.z) - 1.0 * s:
		return false
	return super.radar_shows(e)


## Testpiloot: waar kijkt hij heen als hij er is (afluisteren: naar de antenne).
func test_look() -> Variant:
	if String(phase.get("type", "")) == "listen":
		return reach_p
	return null


func test_point() -> Variant:
	match String(phase.get("type", "")):
		"reach":
			return reach_p
		"listen":
			return _gp(reach_p + Vector3(12.0, 0.0, 14.0) * s)
		"recon":
			if recon_i < recon_pts.size():
				return recon_pts[recon_i]
		"extract":
			return lz + Vector3.UP * 2.0 * s
		"sabotage":
			if pmap.under and pmap.tunnels != null:
				if pmap.tunnels.progress(dpos) < pmap.tunnels.length() - 4.0 * s:
					return pmap.tunnels.point_at(pmap.tunnels.progress(dpos) + 14.0 * s)
				return null
			if _hd(dpos, reach_p) > 30.0 * s:
				return reach_p + Vector3.UP * 6.0 * s
		"aces":
			if aces_pending:
				return reach_p + Vector3(0, 6.0, 30.0) * s
		"plant":
			if plant_i < plant_pts.size():
				return plant_pts[plant_i] + Vector3.UP * 1.5 * s
		"detonate":
			return _gp(_bomb_center() + Vector3(0, 0, 90.0) * s)
		"hold":
			return hold_c + Vector3.UP * 8.0 * s
		"outrun":
			return pmap.tunnels.point_at(pmap.tunnels.progress(dpos) - 14.0 * s)
	return null


# ================================================================== elke frame

func _process(delta: float) -> void:
	super._process(delta)
	if pmap != null:
		if trap_on:
			for l: Dictionary in pmap.lights:
				l.lock = 1.0
				l.seen = 1.0
		pmap.animate(delta, dpos)
		pmap.under_y = dpos.y
	_update_beacon(delta)
	_update_streaks(delta)
	if not started or failed or success:
		if started and success:
			for w: SBWing in squad:
				if is_instance_valid(w):
					w.step(delta, "regroup")
		return
	var dt := delta
	_order_t -= dt
	if not squad_off:
		for w: SBWing in squad:
			if is_instance_valid(w):
				w.step(dt, order)
	_update_fires(dt)
	_update_missiles(dt)
	_update_lock(dt)
	_callouts(dt)
	if bool(mission.get("lights", false)):
		_update_alarm(dt)
	if bool(mission.get("silent", false)):
		_update_silent(dt)
	if bool(mission.get("fragile", false)):
		_update_fragile(dt)
	if mission.has("barrage") and phase_i >= 0:
		_update_barrage(dt)
	match String(phase.get("type", "")):
		"listen":
			in_listen = _hd(dpos, reach_p) < float(phase.get("radius", 24.0)) * s
			if in_listen:
				listen_p = minf(1.0, listen_p + dt / float(phase.get("time", 40.0)))
				var chat: Array = phase.get("chatter", [])
				if _chat_i < chat.size() and listen_p >= float(chat[_chat_i][0]):
					voice.say([[chat[_chat_i][1], chat[_chat_i][2]]])
					_chat_i += 1
		"recon":
			if recon_i < recon_pts.size() and _hd(dpos, recon_pts[recon_i]) < float(phase.get("radius", 18.0)) * s:
				recon_i += 1
				Sound.play("ding", 1.1 + recon_i * 0.1)
				hud.show_message("SCANNED %d / %d" % [recon_i, recon_pts.size()], Color(0.5, 0.8, 1.0), 1.5)
				if recon_i < recon_pts.size():
					voice.say([["kit", "Scan complete. Next point marked."]])
				else:
					voice.say(phase.get("reached", []))
		"extract":
			_check_lore()
		"plant":
			_update_plant(dt)
		"detonate":
			_update_detonate(dt)
		"trucks":
			_move_trucks(dt)
			_truck_raids(dt)
		"hold":
			_update_hold(dt)
		"nightjar":
			if nightjar != null:
				nightjar.step(dt)
		"outrun":
			_update_outrun(dt)
		"aces":
			if aces_pending and _hd(dpos, pmap.spots.cave) > 32.0 * s:
				_spawn_aces()
			for a: Dictionary in aces:
				if a.half or not is_instance_valid(a.e):
					continue
				var e: SwarmEnemy = a.e
				if e.hp < e.max_hp * 0.5:
					a.half = true
					var ln: Dictionary = SBStory.ACE_LINES.get(String(a.id), {})
					if ln.has("half"):
						voice.say([[a.id, String(ln.half)]])


## Fragiel: de grond raken (landen) breekt de propellers. Alleen op de LZ mag je neerzetten.
func _update_fragile(dt: float) -> void:
	if alt(dpos) < 0.55 * s and _hd(dpos, lz) > 12.0 * s:
		_ground_t -= dt
		if _ground_t <= 0.0:
			_ground_t = 0.5
			hurt(7.0, "props")
			Sound.play("hit", 0.7, -3.0)
			hud.show_message("PROPS HITTING THE GROUND!", Color(1.0, 0.35, 0.25), 1.2)
	else:
		_ground_t = 0.0


## Botsen met een fragiele drone kost veel meer dan normaal.
func _on_crash(impact: float) -> void:
	if not bool(mission.get("fragile", false)):
		super._on_crash(impact)
		return
	if started and not over:
		hurt(clampf(12.0 + impact * 2.0, 14.0, 40.0), "crash")
		hud.show_message("HULL DAMAGE! FLY CAREFULLY", Color(1.0, 0.35, 0.25), 1.5)


## Terugvlucht: zodra je ver genoeg van alle zoeklichten bent vertelt de radio wie de vijand is.
func _check_lore() -> void:
	if _lore_said or not mission.has("lore"):
		return
	for l: Dictionary in pmap.lights:
		if _hd(dpos, (l.pivot as Node3D).global_position) < 80.0 * s:
			return
	_lore_said = true
	voice.say(mission.lore)


# ================================================================== squad

func _input(event: InputEvent) -> void:
	if squad.is_empty() or not started or over or choosing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_Q, KEY_TAB:
				cycle_order()
			KEY_1:
				set_order("attack")
			KEY_2:
				set_order("cover")
			KEY_3:
				set_order("regroup")
	elif event is InputEventJoypadButton and event.pressed:
		var jb := event as InputEventJoypadButton
		if jb.device == Calibration.device and jb.button_index == Calibration.reset_button:
			return
		if jb.button_index == JOY_BUTTON_Y:
			return
		cycle_order()


func cycle_order() -> void:
	if _order_t > 0.0:
		return
	set_order(ORDERS[(ORDERS.find(order) + 1) % ORDERS.size()])


func set_order(o: String) -> void:
	_order_t = 0.35
	order = o
	hud.show_message("ORDER: %s" % ORDER_NAMES[o], Color(0.6, 0.9, 1.0), 1.4)
	Sound.play("click", 1.2)
	var alive := squad.filter(func(w: SBWing) -> bool: return is_instance_valid(w) and not w.out)
	if not alive.is_empty():
		var w: SBWing = alive[rng.randi() % alive.size()]
		squad_say(w.id, o, true)
	for w: SBWing in alive:
		w.target = null


## Een squadlid zegt iets. Niet belangrijk = alleen als de radio vrij is (en niet te vaak).
func squad_say(id: String, ev: String, important := false) -> void:
	var lines: Dictionary = SBStory.SQUAD_LINES.get(ev, {})
	if not lines.has(id):
		return
	var now := time
	var key := ev + id
	if not important:
		if voice.busy() or now - float(_said_t.get(key, -99.0)) < 8.0 or now - float(_said_t.get("any", -99.0)) < 3.0:
			return
	_said_t[key] = now
	_said_t["any"] = now
	var opts: Array = lines[id]
	voice.say([[id, String(opts[rng.randi() % opts.size()])]])


## Een interceptor schiet op een squadlid: lasers zien, kans op raak.
func squad_shot(e: SpaceEnemy, w: Node3D) -> void:
	var wing := w as SBWing
	if wing == null or wing.out:
		return
	var from := e.position + e._fwd * e.radius
	var hit := rng.randf() < 0.42
	var to := wing.global_position + (Vector3.ZERO if hit else Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 2.5 * s)
	_streak(from, to, Color(1.0, 0.5, 0.15), 0.12)
	play_at("zap", from, 1.2, -10.0)
	if hit:
		wing.hurt(e.dmg * 1.3)


## Bolt schiet met zijn lange straal.
func squad_beam(w: SBWing, from: Vector3, t: SwarmEnemy) -> void:
	_streak(from, t.position, w.col(), 0.22, 0.09)
	play_at("zap", from, 0.6, -6.0)
	var keep := dmg_src
	dmg_src = "squad_bolt"
	damage(t, float(w.st.dmg) * _mult_dmg(), from)
	dmg_src = keep


func _kill(e: SwarmEnemy) -> void:
	var src := dmg_src
	for a: Dictionary in aces:
		if a.e == e:
			var ln: Dictionary = SBStory.ACE_LINES.get(String(a.id), {})
			if ln.has("die"):
				voice.say([[a.id, String(ln.die)]])
			hud.show_message("%s DOWN!" % (e as SpaceEnemy).title, Color(0.5, 1.0, 0.5), 2.5)
			combo.add_bonus(3000)
	super._kill(e)
	if src.begins_with("squad_"):
		var id := src.trim_prefix("squad_")
		for w: SBWing in squad:
			if is_instance_valid(w) and w.id == id:
				w.kills += 1
		if rng.randf() < 0.5:
			squad_say(id, "kill")


## "Bandit on your six!": een interceptor zit achter je en jaagt op jou.
func _callouts(dt: float) -> void:
	_six_t -= dt
	if _six_t > 0.0 or squad.is_empty():
		return
	_six_t = 0.5
	for e in enemies:
		var se := e as SpaceEnemy
		if se == null or se.tgt != null or se.hp <= 0.0 or not (se.kind == "interceptor" or se.kind == "talon"):
			continue
		var d := se.position - dpos
		if d.length() < 35.0 * s and cam_fwd.angle_to(d) > deg_to_rad(130.0):
			var alive := squad.filter(func(w: SBWing) -> bool: return is_instance_valid(w) and not w.out)
			if not alive.is_empty():
				var w: SBWing = alive[rng.randi() % alive.size()]
				if time - float(_said_t.get("six", -99.0)) > 14.0:
					_said_t["six"] = time
					squad_say(w.id, "six", true)
				# Wie dekt, valt die bandiet meteen aan
				for ww: SBWing in alive:
					if order == "cover":
						ww.target = se
			return


# ================================================================== lock-on en raketten

func _update_lock(dt: float) -> void:
	lock_k = 0.0
	lock_by = null
	for e in enemies:
		var se := e as SpaceEnemy
		if se != null and se.tgt == null and se.lock_t > 0.0:
			var k := se.lock_t / lock_time()
			if k > lock_k:
				lock_k = k
				lock_by = se
	_lock_beep -= dt
	if not missile_in.is_empty():
		if _lock_beep <= 0.0:
			var d: float = (missile_in.p as Vector3).distance_to(dpos)
			_lock_beep = clampf(d / (60.0 * s), 0.08, 0.35)
			Sound.play("ding", 2.3, -6.0)
	elif lock_k > 0.05 and _lock_beep <= 0.0:
		_lock_beep = lerpf(0.5, 0.12, lock_k)
		Sound.play("ding", 1.7, -10.0)


func fire_missile(e: SpaceEnemy, t: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06 * s
	cm.bottom_radius = 0.09 * s
	cm.height = 0.7 * s
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.85, 0.85)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.4, 0.1)
	m.emission_energy_multiplier = 1.5
	mi.material_override = m
	level.get_parent().add_child(mi)
	var p := e.position + e._fwd * (e.radius + 0.5 * s) - Vector3.UP * 0.3 * s
	missiles.append({p = p, v = e._fwd * 16.0 * s + e.vel * 0.5, t = t, life = 7.0, mi = mi, lost = false, smoke = 0.0})
	play_at("launch", p, 1.4, 0.0)
	if t == null:
		hud.show_message("MISSILE!  BREAK!", Color(1.0, 0.25, 0.2), 1.5)
		var alive := squad.filter(func(w: SBWing) -> bool: return is_instance_valid(w) and not w.out)
		if not alive.is_empty():
			squad_say((alive[rng.randi() % alive.size()] as SBWing).id, "missile", true)
		elif squad.is_empty():
			if time - float(_said_t.get("kit_missile", -99.0)) > 10.0:
				_said_t["kit_missile"] = time
				voice.say([["kit", "Missile! Turn hard!"]])


func _update_missiles(dt: float) -> void:
	missile_in = {}
	var nearest := 1e9
	var turn: float = [1.5, 1.9, 2.2, 2.5][clampi(diff, 0, 3)]
	for m: Dictionary in missiles.duplicate():
		m.life = float(m.life) - dt
		var t: Node3D = m.t
		var to_player := t == null
		if t != null and (not is_instance_valid(t) or bool(t.get("out"))):
			m.lost = true
		var tp: Vector3 = dpos if to_player else (t.global_position if is_instance_valid(t) else m.p)
		var v: Vector3 = m.v
		var sp := minf(v.length() + 30.0 * s * dt, 34.0 * s)
		var to: Vector3 = tp - (m.p as Vector3)
		if not bool(m.lost):
			# Voorbij geschoten (te scherpe bocht): het doel kwijt
			if v.angle_to(to) > deg_to_rad(95.0) and to.length() > 3.0 * s:
				m.lost = true
				if to_player:
					hud.show_message("MISSILE EVADED!", Color(0.5, 1.0, 0.5), 1.2)
			else:
				var lead: Vector3 = (dvel if to_player else Vector3(t.get("vel"))) * (to.length() / sp) * 0.5
				var want := (to + lead).normalized()
				var ang := v.normalized().angle_to(want)
				var nd := v.normalized()
				if ang > 0.0001:
					nd = nd.slerp(want, minf(1.0, turn * dt / ang)).normalized()
				v = nd * sp
		else:
			v = v.normalized() * sp
		m.v = v
		m.p = (m.p as Vector3) + v * dt
		var mi: MeshInstance3D = m.mi
		mi.global_position = m.p
		mi.global_basis = Basis(Quaternion(Vector3.UP, v.normalized()))
		m.smoke = float(m.smoke) - dt
		if float(m.smoke) <= 0.0:
			m.smoke = 0.03
			debris.append({p = m.p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.4 * s,
				t = 0.9, life = 0.9, col = Color(0.75, 0.75, 0.75), sz = 0.22 * s, g = 0.0})
		var boom := float(m.life) <= 0.0 or alt(m.p) < 0.2 * s
		var hit_r := 1.4 * s
		if not bool(m.lost) and to.length() < hit_r:
			boom = true
			if to_player:
				hurt(18.0 * float(DIFF[diff][2]), "missile", -to.normalized())
				add_shake(0.6)
			else:
				(t as SBWing).hurt(30.0)
		if boom:
			add_fx(m.p, 0.3 * s, 3.0 * s, 0.45, Color(1.0, 0.6, 0.25, 0.9))
			play_at("boom", m.p, 1.1, 0.0)
			mi.queue_free()
			missiles.erase(m)
			continue
		if to_player and not bool(m.lost) and to.length() < nearest:
			nearest = to.length()
			missile_in = m


# ================================================================== zoeklichten en alarm

func _update_alarm(dt: float) -> void:
	var seen := 0.0
	for l: Dictionary in pmap.lights:
		var k := pmap.light_sees(l, dpos)
		if k > 0.0:
			var o := (l.pivot as Node3D).global_position
			var hit := probe(o + (dpos - o).normalized() * 1.0 * s, dpos)
			if not hit.is_empty():
				k = 0.0
		# Valsspelen kan niet: wie in de buurt boven de lamp hangt, wordt door de wachtpost gezien
		var lo := (l.pivot as Node3D).global_position
		if dpos.y > lo.y - 1.0 * s and Vector2(dpos.x - lo.x, dpos.z - lo.z).length() < 35.0 * s:
			k = maxf(k, 0.8)
		if k > 0.0:
			l.seen = minf(1.0, float(l.seen) + dt * 3.0)
			l.lock = 1.0
			seen = maxf(seen, k)
		else:
			l.seen = maxf(0.0, float(l.seen) - dt * 1.5)
	spotted = seen > 0.0
	var rate: float = [0.28, 0.4, 0.55, 0.75][clampi(diff, 0, 3)]
	if spotted:
		_unseen_t = 0.0
		alarm = minf(1.0, alarm + dt * rate * (0.5 + seen))
	else:
		_unseen_t += dt
		if _unseen_t > 2.0:
			alarm = maxf(0.0, alarm - dt * 0.07)
	if alarm < 0.2:
		_alarm_warn.clear()
	for w: float in [0.5, 0.8]:
		if alarm >= w and not _alarm_warn.has(w):
			_alarm_warn[w] = true
			voice.say([["kit", "They are getting suspicious. Get out of the light!" if w < 0.6 else "Alarm almost triggered! Hide!"]])
			Sound.play("ding", 0.8)
	if alarm >= 1.0 and bool(mission.get("alarm_fail", false)):
		_alarm_fail()
	elif alarm >= 1.0 and bool(mission.get("alarm_spawn", false)):
		# Alarm: geen mislukte missie, maar er komen interceptors op je af
		alarm = 0.35
		_alarm_waves += 1
		_alarm_warn.clear()
		_element(2 + mini(_alarm_waves, 2), rng.randf_range(-1.0, 1.0), false)
		voice.say([["dom", "Intruder at Halo! Talon wing, scramble!"], ["kit", "They saw you! Interceptors inbound!"]])
		hud.show_message("ALARM! INTERCEPTORS SCRAMBLED", Color(1.0, 0.3, 0.2), 2.5)
		Sound.play("boss", 0.6)


## Silent drone: boven de maximale hoogte zakt hij vanzelf terug (de stille rotors dragen niet
## hoger), en wie hard vliegt maakt lawaai: dat laat de alarmmeter oplopen.
func _update_silent(dt: float) -> void:
	if max_alt > 0.0:
		var a := alt(dpos) / s
		if a > max_alt:
			var v := drone.linear_velocity
			var over := a - max_alt
			v.y = minf(v.y, -over * 2.5 * s)
			drone.linear_velocity = v
	var spd := drone.linear_velocity.length() / s
	var quiet := float(mission.get("quiet_speed", 9.0))
	var want := clampf((spd - quiet) / 8.0, 0.0, 1.0)
	noise = lerpf(noise, want, 1.0 - exp(-dt * 4.0))
	if session != null and session.motor_sound != null:
		# Bijna stil; alleen als je hard gaat hoor je hem
		session.motor_sound.volume_db = lerpf(-30.0, -6.0, noise)
	if noise > 0.15:
		var rate: float = [0.12, 0.18, 0.25, 0.32][clampi(diff, 0, 3)]
		alarm = minf(1.0, alarm + dt * rate * noise)
		_unseen_t = 0.0
		_noise_warn -= dt
		if _noise_warn <= 0.0 and noise > 0.5:
			_noise_warn = 12.0
			voice.say([["kit", "Too loud! Slow down, they can hear the rotors."]])
		if alarm >= 1.0 and bool(mission.get("alarm_fail", false)):
			_alarm_fail()


## Baken bij het volgende missiepunt: een zachte lichtzuil vanaf de grond en een ring.
func _build_beacon() -> void:
	beacon = Node3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.35, 0.75, 1.0, 0.22)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5 * s
	cm.bottom_radius = 0.9 * s
	cm.height = 70.0 * s
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 12
	var beam := MeshInstance3D.new()
	beam.mesh = cm
	beam.material_override = m
	beam.position = Vector3(0, 35.0 * s, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beam)
	var rm := m.duplicate() as StandardMaterial3D
	rm.albedo_color = Color(0.45, 0.85, 1.0, 0.7)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.94
	tm.outer_radius = 1.0
	tm.rings = 32
	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.mesh = tm
	_beacon_ring.material_override = rm
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(_beacon_ring)
	beacon.visible = false
	level.get_parent().add_child.call_deferred(beacon)


func _update_beacon(_dt: float) -> void:
	if beacon == null or not beacon.is_inside_tree():
		return
	var marks := extra_marks()
	if marks.is_empty() or not started or success or failed or pmap.under:
		beacon.visible = false
		return
	var p: Vector3 = marks[0][0]
	beacon.visible = true
	beacon.global_position = ground_point(p) + Vector3.UP * 0.3 * s
	var r := float(phase.get("radius", 14.0)) * s
	if String(phase.get("type", "")) == "extract":
		r = 9.0 * s
	var pulse := 1.0 + 0.05 * sin(time * 4.0)
	_beacon_ring.scale = Vector3(r, r * 0.4, r) * pulse


## Missie mislukt met een eigen melding.
func _fail_with(msg: String, lines: Array) -> void:
	if failed or success:
		return
	failed = true
	ending = true
	over = true
	drone.input_enabled = false
	hud.show_message(msg, Color(1.0, 0.25, 0.2), 0.0)
	Sound.play("boss", 0.8)
	voice.say_now(lines)
	_finish_later(4.5)


func _alarm_fail() -> void:
	if failed or success:
		return
	failed = true
	ending = true
	over = true
	drone.input_enabled = false
	hud.show_message("ALARM! YOU'VE BEEN SPOTTED", Color(1.0, 0.25, 0.2), 0.0)
	Sound.play("boss", 0.8)
	voice.say_now(mission.get("fail", SBStory.FAIL_DEFAULT))
	_finish_later(4.5)


# ================================================================== lasersporen

func _streak(a: Vector3, b: Vector3, col: Color, life: float, w := 0.05) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var len := a.distance_to(b)
	bm.size = Vector3(w * s, w * s, len)
	mi.mesh = bm
	var key := col.to_html()
	if not _streak_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col * 3.0
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_mats[key] = m
	mi.material_override = _streak_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.get_parent().add_child(mi)
	var mid := (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up), mid)
	_streaks.append([mi, life])


func _update_streaks(dt: float) -> void:
	for st: Array in _streaks.duplicate():
		st[1] = float(st[1]) - dt
		if float(st[1]) <= 0.0:
			(st[0] as Node).queue_free()
			_streaks.erase(st)


# ================================================================== HUD

## Extra HUD voor de planeet: squadpaneel, naamlabels, lock-on- en raketwaarschuwing,
## alarmmeter en de download-meter bij het afluisteren.
class GroundHUD:
	extends CanvasLayer
	var g: SBGround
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

	func _edge_arrow(cam: Camera3D, p: Vector3, col: Color, label: String) -> void:
		var sz := _c.size
		var mid := sz * 0.5
		var local := cam.global_transform.affine_inverse() * p
		var d2 := Vector2(local.x, -local.y)
		if d2.length() < 0.001:
			d2 = Vector2(0, 1)
		d2 = d2.normalized()
		var r := minf(mid.x, mid.y) * 0.62
		var e := mid + d2 * r
		var ang := d2.angle()
		var tri := PackedVector2Array([e + Vector2(26, 0).rotated(ang), e + Vector2(-12, 16).rotated(ang), e + Vector2(-12, -16).rotated(ang)])
		_c.draw_colored_polygon(tri, col)
		_txt(e + Vector2(-60, 38), label, 15, col, HORIZONTAL_ALIGNMENT_CENTER, 120)

	func _draw_it() -> void:
		if g == null or not g.started or g.drone == null:
			return
		var sz := _c.size
		var cam := g.drone.camera
		# Squadpaneel links
		if not g.squad.is_empty():
			var pr := Rect2(20, sz.y * 0.36, 250, 36 + 30 * g.squad.size())
			_c.draw_rect(pr, Color(0.0, 0.02, 0.05, 0.55))
			_c.draw_rect(pr, Color(0.6, 0.85, 1.0, 0.6), false, 2.0)
			_txt(pr.position + Vector2(12, 22), "NIGHT OWLS · %s" % SBGround.ORDER_NAMES[g.order], 15, Color(0.6, 0.9, 1.0))
			var y := pr.position.y + 50
			for w: SBWing in g.squad:
				if not is_instance_valid(w):
					continue
				var c := w.col()
				_c.draw_circle(Vector2(pr.position.x + 18, y - 5), 6, c if not w.out else Color(0.4, 0.4, 0.4))
				_txt(Vector2(pr.position.x + 32, y), w.callsign(), 14, c if not w.out else UI.DIM)
				if w.out:
					_txt(Vector2(pr.position.x + 140, y), "OUT", 14, Color(1.0, 0.3, 0.25))
				else:
					var br := Rect2(pr.position.x + 140, y - 11, 96, 8)
					_c.draw_rect(br, Color(0, 0, 0, 0.6))
					var k := w.hp / w.max_hp
					_c.draw_rect(Rect2(br.position, Vector2(br.size.x * k, br.size.y)), c if k > 0.35 else Color(1.0, 0.3, 0.2))
				y += 30
			_txt(Vector2(pr.position.x + 4, pr.end.y + 18), "Q / Tab / radio button: order", 12, UI.DIM)
			# Naamlabels boven de squadleden
			for w: SBWing in g.squad:
				if not is_instance_valid(w) or w.out or not w.visible:
					continue
				var p := w.global_position + Vector3.UP * 0.8 * g.s
				if cam.is_position_behind(p):
					continue
				var sp := _to_screen(cam, p)
				var c := w.col()
				_c.draw_colored_polygon(PackedVector2Array([sp + Vector2(-6, -8), sp + Vector2(6, -8), sp + Vector2(0, 0)]), c)
				_txt(sp + Vector2(-50, -14), w.callsign(), 13, c, HORIZONTAL_ALIGNMENT_CENTER, 100)
		# Lock-on en raketten
		if not g.missile_in.is_empty():
			var on := fmod(_t, 0.3) < 0.18
			_txt(Vector2(sz.x * 0.5 - 250, 196), "⚠  MISSILE  ·  BREAK!  ⚠", 34, Color(1.0, 0.2, 0.15) if on else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 500)
			var mp: Vector3 = g.missile_in.p
			_edge_arrow(cam, mp, Color(1.0, 0.25, 0.2), "%d m" % int(mp.distance_to(g.dpos) / g.s))
		elif g.lock_k > 0.05 and g.lock_by != null and is_instance_valid(g.lock_by):
			var col := Color(1.0, 0.7, 0.2).lerp(Color(1.0, 0.2, 0.15), g.lock_k)
			if fmod(_t, lerpf(0.6, 0.2, g.lock_k)) < 0.12:
				col = Color.WHITE
			_txt(Vector2(sz.x * 0.5 - 250, 196), "LOCK WARNING", 28, col, HORIZONTAL_ALIGNMENT_CENTER, 500)
			var br := Rect2(sz.x * 0.5 - 110, 206, 220, 8)
			_c.draw_rect(br, Color(0, 0, 0, 0.6))
			_c.draw_rect(Rect2(br.position, Vector2(br.size.x * minf(g.lock_k, 1.0), br.size.y)), col)
			_edge_arrow(cam, g.lock_by.position, col, "LOCKING")
		# Alarmmeter
		if bool(g.mission.get("lights", false)):
			var ar := Rect2(sz.x * 0.5 - 160, 100, 320, 14)
			_c.draw_rect(ar, Color(0, 0, 0, 0.6))
			var ac := Color(0.5, 0.9, 1.0).lerp(Color(1.0, 0.2, 0.1), g.alarm)
			_c.draw_rect(Rect2(ar.position, Vector2(ar.size.x * g.alarm, ar.size.y)), ac)
			_c.draw_rect(ar, Color(1, 1, 1, 0.5), false, 1.0)
			_txt(Vector2(ar.position.x, ar.position.y - 6), "ALARM", 15, ac)
			if bool(g.mission.get("silent", false)):
				# Geluidsmeter + hoogte van de silent drone
				var nr := Rect2(ar.position + Vector2(0, 30), Vector2(150, 8))
				_c.draw_rect(nr, Color(0, 0, 0, 0.6))
				var nc := Color(0.5, 0.9, 0.6).lerp(Color(1.0, 0.3, 0.15), g.noise)
				_c.draw_rect(Rect2(nr.position, Vector2(nr.size.x * g.noise, nr.size.y)), nc)
				_txt(nr.position + Vector2(0, 24), "NOISE" if g.noise < 0.15 else "TOO LOUD! SLOW DOWN", 14, nc)
				var a := maxf(0.0, g.alt(g.dpos) / g.s)
				var hr := Rect2(ar.end.x - 150, ar.position.y + 30, 150, 8)
				_c.draw_rect(hr, Color(0, 0, 0, 0.6))
				var hk := clampf(a / maxf(g.max_alt, 1.0), 0.0, 1.0)
				var hc := Color(0.6, 0.8, 1.0) if hk < 0.95 else Color(1.0, 0.7, 0.2)
				_c.draw_rect(Rect2(hr.position, Vector2(hr.size.x * hk, hr.size.y)), hc)
				_txt(Vector2(hr.position.x, hr.position.y + 24), "ALT %d / %d m%s" % [int(a), int(g.max_alt), "  MAX" if hk >= 0.95 else ""], 14, hc)
			_txt(Vector2(ar.end.x - 60, ar.position.y - 6), "%d%%" % int(g.alarm * 100.0), 15, ac, HORIZONTAL_ALIGNMENT_RIGHT, 60)
			if g.spotted:
				var on2 := fmod(_t, 0.4) < 0.25
				_txt(Vector2(sz.x * 0.5 - 200, 146), "SPOTTED! BREAK THE BEAM", 24, Color(1.0, 0.25, 0.2) if on2 else Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 400)
		# Downloadmeter bij het afluisteren
		if String(g.phase.get("type", "")) == "listen":
			var c2 := Vector2(sz.x * 0.5 - 60, 205)
			var col2 := Color(0.5, 0.85, 1.0) if g.in_listen else Color(0.5, 0.55, 0.6)
			_c.draw_arc(c2, 34, 0, TAU, 40, Color(0, 0, 0, 0.5), 8)
			_c.draw_arc(c2, 34, -PI * 0.5, -PI * 0.5 + TAU * g.listen_p, 40, col2, 8)
			_txt(c2 + Vector2(-40, 6), "%d%%" % int(g.listen_p * 100.0), 18, col2, HORIZONTAL_ALIGNMENT_CENTER, 80)
			_txt(c2 + Vector2(48, -12), "DOWNLOADING" if g.in_listen else "OUT OF RANGE · GET CLOSER", 16, col2)
			if g.in_listen:
				for i in 4:
					var hh := 6.0 + i * 5.0
					var on3 := fmod(_t * 3.0 + i * 0.3, 1.0) < 0.7
					_c.draw_rect(Rect2(c2 + Vector2(48 + i * 8, 14 - hh), Vector2(5, hh)), col2 if on3 else Color(col2, 0.3))


# ================================================================== bommen, konvooi, vasthouden, wegracen

func _update_plant(dt: float) -> void:
	if plant_i >= plant_pts.size():
		return
	var p: Vector3 = plant_pts[plant_i]
	if dpos.distance_to(p) < float(phase.get("radius", 7.0)) * s:
		plant_p = minf(1.0, plant_p + dt / float(phase.get("time", 3.0)))
		if plant_p >= 1.0:
			plant_p = 0.0
			plant_i += 1
			if bool(phase.get("bomb", true)):
				bombs.append(p)
				var b := pmap._lamp(level.get_parent(), p / s, Color(1.0, 0.15, 0.1), 0.35, true)
				b.set_meta("bomb", true)
			else:
				pmap._lamp(level.get_parent(), p / s + Vector3.UP * 0.5, Color(0.3, 1.0, 0.45), 0.35, false)
			Sound.play("arm" if bool(phase.get("bomb", true)) else "ding", 1.0)
			hud.show_message("%s %d / %d" % [String(phase.get("done_msg", "CHARGE PLANTED")), plant_i, plant_pts.size()], Color(1.0, 0.85, 0.3), 1.5)
			var said: Array = phase.get("each", [])
			if plant_i - 1 < said.size():
				voice.say([said[plant_i - 1]])
	else:
		plant_p = maxf(0.0, plant_p - dt * 0.5)


func _bomb_center() -> Vector3:
	if bombs.is_empty():
		return dpos
	var c := Vector3.ZERO
	for b: Vector3 in bombs:
		c += b
	return c / bombs.size()


func _bomb_dist() -> float:
	var d := 1e9
	for b: Vector3 in bombs:
		d = minf(d, _hd(dpos, b))
	return d


func _update_detonate(dt: float) -> void:
	det_t -= dt
	if not det_done and det_t <= 0.0:
		det_done = true
		for b: Vector3 in bombs:
			for k in 6:
				_gfire(b + Vector3(rng.randf_range(-6, 6), rng.randf_range(0, 10), rng.randf_range(-6, 6)) * s, rng.randf_range(7.0, 12.0), 2.2)
		Sound.play("boom_big", 0.6)
		Sound.play("boom_big", 0.9)
		if _bomb_dist() < float(phase.get("radius", 60.0)) * s:
			hurt(55.0, "blast", (dpos - _bomb_center()).normalized())
			hud.show_message("TOO CLOSE!", Color(1.0, 0.3, 0.2), 2.0)
		else:
			hud.show_message("BOOM!", Color(1.0, 0.6, 0.2), 2.0)
		bombs.clear()


func _update_hold(dt: float) -> void:
	if _hd(dpos, hold_c) < float(phase.get("radius", 45.0)) * s:
		hold_t += dt
	_hold_spawn -= dt
	if _hold_spawn <= 0.0 and hold_t < float(phase.time) - 5.0:
		_hold_spawn = float(phase.get("every", 14.0))
		var els: Array = phase.get("elements", [2])
		_element(int(els[rng.randi() % els.size()]), rng.randf_range(-1.4, 1.4), false)
		hud.show_message("MORE BANDITS!", Color(1.0, 0.5, 0.25), 1.5)


## De explosie raast door de tunnel achter je aan, van het diepste punt naar de uitgang.
func _update_outrun(dt: float) -> void:
	var tn := pmap.tunnels
	if front_delay > 0.0:
		front_delay -= dt
	else:
		var sp: float = [10.0, 11.5, 13.0, 14.5][clampi(diff, 0, 3)] * float(phase.get("speed", 1.0)) * s
		front -= sp * dt
	var fp := tn.point_at(front)
	if front_light != null:
		front_light.global_position = fp
	_fire_cd -= dt
	if _fire_cd <= 0.0:
		_fire_cd = 0.05
		for k in 2:
			var back := tn.point_at(front + rng.randf_range(0.0, 10.0) * s)
			_gfire(back + Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)) * s, rng.randf_range(3.0, 6.0), 0.9)
	var me := tn.progress(dpos)
	var gap := front - me
	_boom_cd -= dt
	if _boom_cd <= 0.0:
		_boom_cd = clampf(gap / (40.0 * s), 0.25, 1.2)
		Sound.play("boom_big", rng.randf_range(0.7, 1.0), clampf(-gap / (6.0 * s), -18.0, 0.0))
	_fire_msg_t -= dt
	if gap < 3.0 * s:
		hurt(dt * 45.0, "blast", Vector3.ZERO)
		if _fire_msg_t <= 0.0:
			_fire_msg_t = 1.0
			hud.show_message("THE BLAST IS ON YOU! FASTER!", Color(1.0, 0.3, 0.15), 0.8)


var _fire_msg_t := 0.0


## Vuurbal: groeit, vervaagt en verdwijnt.
func _gfire(p: Vector3, size: float, life: float) -> void:
	if _fire_mat == null:
		_fire_mat = StandardMaterial3D.new()
		_fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fire_mat.vertex_color_use_as_albedo = true
		_fire_mat.albedo_color = Color(1, 1, 1)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5 * s
	sm.height = 1.0 * s
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	var m := _fire_mat.duplicate() as StandardMaterial3D
	m.albedo_color = Color(1.0, rng.randf_range(0.45, 0.75), 0.15, 0.95)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = p
	mi.scale = Vector3.ONE * size * 0.3
	level.get_parent().add_child(mi)
	gfires.append([mi, life, life, size])


func _update_fires(dt: float) -> void:
	for i in range(gfires.size() - 1, -1, -1):
		var f: Array = gfires[i]
		var mi: MeshInstance3D = f[0]
		f[1] = float(f[1]) - dt
		var k := 1.0 - float(f[1]) / float(f[2])
		if float(f[1]) <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			gfires.remove_at(i)
			continue
		mi.scale = Vector3.ONE * float(f[3]) * (0.3 + 0.7 * ease(k, 0.4))
		var m := mi.material_override as StandardMaterial3D
		m.albedo_color = Color(1.0, lerpf(0.7, 0.2, k), lerpf(0.2, 0.05, k), (1.0 - k) * 0.95)
