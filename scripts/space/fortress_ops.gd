class_name FortressOps
extends SBMission
## Eindeloze Star Fortress (survival). Waar de insectenkaart een invasie is die op je af komt,
## is het fort een reeks geregisseerde operaties, eindeloos achter elkaar en steeds zwaarder:
##
##   1. NAVIGEREN: een nieuwe operatiezone op de romp wordt gemarkeerd; vlieg erheen.
##   2. DOEL:      wisselend - sensorrelais saboteren, door schildbellen breken om de
##                 generator te raken (de bel valt pas weg als je erin vliegt), zware
##                 geschutsbatterijen en vriestorens uitschakelen, of een konvooi
##                 vrachtschepen in een baan om het fort tegenhouden.
##   3. GEVECHT:   een gerichte golf: jagers in V-formatie, interceptors met een leider,
##                 bommenwerpers en zware kanonneerschepen.
##   4. BAAS:      elke derde operatie (Schaduw-ace, kruiser, escort carrier; om de 8 het
##                 vlaggenschip). Daarna een level-up.
## Tussendoor praten KIT en Reyes via de radio. Leven, wapens, upgrades en kisten zijn als
## in de gewone survival; de run eindigt als je drone kapot is.

const OPS := ["sabotage", "breach", "gunline", "convoy"]
const OP_NAMES := {"sabotage": "SABOTAGE", "breach": "SHIELD BREACH", "gunline": "GUN LINE",
	"convoy": "CONVOY RAID", "boss": "HUNTER KILLER", "capital": "IRON VERDICT"}
const OP_BOSSES := ["ace", "cruiser", "carrier"]

var op_n := 0
var op_kind := ""
var nav_pos := Vector3.INF
var _nav_said := false


func _load_mission(_sess: FlightSession) -> Dictionary:
	return {id = "op", title = "OPERATION 1", goal = "Endless operations around the Star Fortress.", level = 1,
		col = Color(1.0, 0.6, 0.25), phases = [], campaign = 1, spawn = true,
		start = [["reyes", "Pilot, the fortress is wide open. We hit it one operation at a time."],
			["kit", "Marking the first operation zone now."]],
		fail = [["reyes", "We lost the drone. Good flying out there, pilot."]]}


func _is_endless() -> bool:
	return true


func _mission_diff() -> int:
	return clampi(GameState.swarm_difficulty, 0, 2)


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	hp_per_wave = 0.12
	wave = 1


func _intro() -> void:
	hud.add_feed("STAR FORTRESS (%s): endless operations" % DIFF[diff][0])
	hud.add_feed("Follow the marker to each operation zone.")


func hud_head() -> String:
	return "OPERATION %d" % maxi(op_n, 1)


func best_key() -> String:
	return "space_best"


func make_result() -> Dictionary:
	var r := super.make_result()
	# Geen campagne-uitslag: dit is survival (zelfde eindscherm als de zwerm)
	r.erase("sb")
	r.erase("mission")
	r.erase("success")
	r.erase("sb_time")
	r.space = true
	r.ops = op_n
	return r


func _game_over() -> void:
	if ending:
		return
	super._game_over()
	var best: Dictionary = GameState.get(best_key())
	if wave > int(best.get("wave", 0)) or (wave == int(best.get("wave", 0)) and time > float(best.get("time", 0.0))):
		GameState.set(best_key(), {"wave": wave, "time": time, "kills": kills, "lvl": lvl})
		GameState.save_game()
		session.extra_result = make_result()
		session.extra_result.swarm_record = true


## Is de vorige operatie klaar? Dan de volgende plannen en erachter plakken.
func _next_phase() -> void:
	if phase_i + 1 >= (mission.phases as Array).size():
		_plan_op()
	super._next_phase()


func _plan_op() -> void:
	op_n += 1
	wave = op_n
	mission.level = mini(1 + op_n / 2, 8)
	var lv := int(mission.level)
	var boss_op := op_n % 3 == 0
	var capital := op_n % 8 == 0
	op_kind = "capital" if capital else ("boss" if boss_op else OPS[(op_n - 1 - (op_n - 1) / 3) % OPS.size()])
	mission.title = "OP %d: %s" % [op_n, OP_NAMES[op_kind]]
	var ph: Array = mission.phases
	match op_kind:
		"sabotage":
			ph.append({type = "nav", label = "FLY TO OP ZONE",
				lines = [["kit", "New op: sensor relays. Zone marked, fly there."]]})
			ph.append({type = "targets", kind = "relay", count = mini(3 + op_n / 4, 6), label = "SENSOR RELAYS"})
		"breach":
			ph.append({type = "nav", label = "FLY TO OP ZONE",
				lines = [["kit", "Shield generators ahead. Their bubbles stop your shots."],
					["reyes", "So fly inside the bubble and hit them up close."]]})
			ph.append({type = "targets", kind = "shieldgen", count = mini(2 + op_n / 5, 5), label = "SHIELD GENERATORS"})
		"gunline":
			ph.append({type = "nav", label = "FLY TO OP ZONE",
				lines = [["kit", "Heavy gun batteries dug into the hull. Stay low and fast."]]})
			ph.append({type = "targets", kind = "battery", count = mini(3 + op_n / 4, 6), label = "GUN BATTERIES"})
			if lv >= 3:
				ph.append({type = "targets", kind = "freezer", count = 2, label = "FREEZE TURRETS",
					lines = [["kit", "Freeze turrets coming online. Don't let them hit you."]]})
		"convoy":
			ph.append({type = "convoy", count = mini(2 + op_n / 6, 4), label = "FREIGHTERS",
				lines = [["reyes", "Supply convoy in orbit. Shoot out their engines!"]]})
		"boss":
			var k: String = OP_BOSSES[(op_n / 3 - 1) % OP_BOSSES.size()]
			ph.append({type = "boss", kind = k, label = String({"ace": "SHADOW ACE", "cruiser": "CRUISER", "carrier": "CARRIER"}.get(k, k.to_upper())),
				hp = 1.0 + 0.3 * (op_n / 3), dist = 50.0 if k == "ace" else 110.0,
				lines = [["kit", "Big contact inbound!"], ["reyes", "That's their hunter. Take it down."]]})
		"capital":
			ph.append({type = "capital", label = "IRON VERDICT",
				lines = [["vorn", "You will not leave my fortress, little drone."],
					["kit", "Flagship! Batteries and engines first, then the bridge."]]})
	# Gerichte golf: jagers, en later interceptors en kanonneerschepen
	if op_kind != "boss" and op_kind != "capital":
		ph.append({type = "wave", fighters = mini(3 + op_n / 2, 7), bombers = mini(op_n / 3, 3), label = "ENEMY WAVE",
			lines = [["kit", "Enemy wave inbound!"]]})
	else:
		ph.append({type = "levelup"})
	hud.show_message(String(mission.title), Color(1.0, 0.6, 0.25), 2.5)
	Sound.play("ding", 0.8)


## De golf van de operatie: bovenop de jagers en bommenwerpers van SBMission komen
## vanaf operatie 4 interceptors met een leider en vanaf operatie 5 kanonneerschepen.
func _custom_phase() -> void:
	match String(phase.type):
		"nav":
			nav_pos = _pick_zone()
			_nav_said = false
			hud.show_message("NEW OP ZONE  %d m" % int(nav_pos.distance_to(dpos) / s), Color(0.45, 0.9, 1.0), 2.5)


func _custom_done() -> bool:
	if String(phase.type) == "nav":
		var d := nav_pos.distance_to(dpos)
		if d < 26.0 * s:
			nav_pos = Vector3.INF
			hud.show_message("OP ZONE REACHED", Color(0.45, 0.9, 1.0), 1.6)
			Sound.play("checkpoint", 1.0, -2.0)
			return true
	return false


## Na elke golf-start van SBMission: extra speciale vijanden voor de operatie-golf.
func _process(delta: float) -> void:
	var before := phase_i
	super._process(delta)
	if phase_i != before and String(phase.get("type", "")) == "wave":
		if op_n >= 4:
			objectives.append_array(_element(2 + mini(op_n / 4, 2)))
		if op_n >= 5:
			for i in mini(1 + op_n / 6, 3):
				var gs := spawn_space("gunship", _space_point("bomber"))
				objectives.append(gs)
			hud.add_feed("Gunships in the wave!")
		obj_total = objectives.size()
		_last_alive = obj_total


## Element interceptors in formatie, de eerste is een TALON-leider.
func _element(n: int) -> Array:
	var c := _space_point("fighter")
	var to := (dpos - c).normalized()
	var u := up_at(c)
	var right := to.cross(u).normalized()
	var slots := [Vector3.ZERO, Vector3(-4.5, 0.0, 4.0), Vector3(4.5, 0.0, 4.0), Vector3(0.0, 1.5, 8.0)]
	var out: Array = []
	var first: SpaceEnemy = null
	for i in n:
		var sl: Vector3 = slots[i % slots.size()]
		var p := c + right * sl.x * s + u * sl.y * s - to * sl.z * s
		var e := spawn_space("talon" if i == 0 else "interceptor", p) as SpaceEnemy
		e._fwd = to
		if i == 0:
			first = e
		else:
			e.leader = first
			e.slot = sl
		out.append(e)
	hud.add_feed("Interceptor element with a TALON lead!")
	return out


## Nieuwe operatiezone: een vrije plek op de romp, 110 tot 170 m verderop (niet in de geul of krater).
func _pick_zone() -> Vector3:
	var u0 := up_at(dpos)
	var t1 := u0.cross(Vector3.FORWARD if absf(u0.z) < 0.9 else Vector3.RIGHT).normalized()
	var best := Vector3.ZERO
	for tries in 40:
		var axis := t1.rotated(u0, rng.randf() * TAU)
		var d := u0.rotated(axis, rng.randf_range(110.0, 170.0) * s / smap.R).normalized()
		if absf(d.dot(smap.trench_n)) * SpaceMap.RADIUS < SpaceMap.TRENCH_HALF + 9.0:
			continue
		if d.angle_to(smap.crater_dir) < smap.crater_ang * 1.4:
			continue
		best = d
		break
	if best == Vector3.ZERO:
		best = u0.rotated(t1, 140.0 * s / smap.R).normalized()
	return smap.C + best * (smap.R + 10.0 * s)


func custom_line() -> String:
	if String(phase.get("type", "")) == "nav" and nav_pos != Vector3.INF:
		return "FLY TO OP ZONE  %d m" % int(nav_pos.distance_to(dpos) / s)
	return ""


func extra_marks() -> Array:
	if String(phase.get("type", "")) == "nav" and nav_pos != Vector3.INF:
		return [[nav_pos, "OP ZONE", 1.0, true]]
	return []


## Testpiloot (--opsfly): naar de OP-zone, daarna boven het eerste levende doel hangen
func test_point() -> Variant:
	if String(phase.get("type", "")) == "nav" and nav_pos != Vector3.INF:
		return nav_pos
	for o in objectives:
		if is_instance_valid(o) and (o as SwarmEnemy).hp > 0.0:
			var p: Vector3 = (o as Node3D).global_position
			return p + up_at(p) * 8.0 * s
	return null
