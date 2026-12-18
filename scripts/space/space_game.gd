class_name SpaceGame
extends SwarmGame
## Survival rond het Sterrenfort. Zelfde wapens, upgrades, energie en kisten als de zwerm,
## maar dan op een bol in de ruimte:
## - geschutskoepels duiken op uit de romp,
## - jagers vliegen in groepjes aanvallen, bommenwerpers cirkelen en schieten plasma,
## - elke golf eindigt met een baas: de Schaduw-ace of een Kruiser (om en om, steeds sterker).

const SPACE_BOSSES := ["ace", "cruiser"]

var smap: SpaceMap
var _squad_t := 12.0
var _turret_t := 3.0


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	smap = level.bando as SpaceMap
	bolt_col = Color(1.0, 0.3, 0.2)
	hud.set_preset("space")


func _intro() -> void:
	hud.add_feed("STAR FORTRESS (%s): arm and fly!" % DIFF[diff][0])
	hud.add_feed("Turrets and fighters: keep moving. Weapons fire on their own.")


func best_key() -> String:
	return "space_best"


func has_caterpillars() -> bool:
	return false


func make_result() -> Dictionary:
	var r := super.make_result()
	r.space = true
	return r


func _process(delta: float) -> void:
	if smap != null:
		drone.ref_up = smap.up_at(drone.global_position)
		hud._space_alt = smap.alt(drone.global_position) / s
		hud._space_shield = clampf(hp / max_hp, 0.0, 1.0)
	super._process(delta)


# ------------------------------------------------------------------ botsingen

var _ray := PhysicsRayQueryParameters3D.new()
var _sphere_q := PhysicsShapeQueryParameters3D.new()


func _space_state() -> PhysicsDirectSpaceState3D:
	return drone.get_world_3d().direct_space_state


## Raycast door de wereld (zonder de drone). Voor schoten en voor vijanden die vooruitkijken.
func probe(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 0.000001:
		return {}
	_ray.from = a
	_ray.to = b
	_ray.exclude = [drone.get_rid()]
	_ray.collide_with_areas = false
	return _space_state().intersect_ray(_ray)


func world_block(a: Vector3, b: Vector3) -> Dictionary:
	return probe(a, b)


## Is er op deze plek (een bol met straal r) ruimte, zonder muren, torens of schepen?
func clear_spot(p: Vector3, r: float) -> bool:
	var sh := SphereShape3D.new()
	sh.radius = r
	_sphere_q.shape = sh
	_sphere_q.transform = Transform3D(Basis.IDENTITY, p)
	_sphere_q.exclude = [drone.get_rid()]
	_sphere_q.collide_with_areas = false
	return _space_state().intersect_shape(_sphere_q, 1).is_empty()


# ------------------------------------------------------------------ bol

func alt(p: Vector3) -> float:
	return smap.alt(p)


func up_at(p: Vector3) -> Vector3:
	return smap.up_at(p)


func ground_point(p: Vector3) -> Vector3:
	return smap.C + smap.up_at(p) * smap.R


## Over de bol "lopen": vanaf het punt onder de drone een afstand d over de romp, onder een hoek
## t.o.v. waar de camera heen kijkt, en dan h boven de romp.
func spawn_rel(angle: float, d: float, h: float) -> Vector3:
	var u := up_at(dpos)
	var f := cam_fwd - u * cam_fwd.dot(u)
	if f.length() < 0.05:
		f = drone.global_basis.y - u * drone.global_basis.y.dot(u)
	if f.length() < 0.05:
		f = u.cross(Vector3.RIGHT)
	f = f.normalized()
	var side := f.cross(u)
	var t := (f * cos(angle) + side * sin(angle)).normalized()
	var th := d / smap.R
	var dir := (u * cos(th) + t * sin(th)).normalized()
	return smap.C + dir * (smap.R + h)


# ------------------------------------------------------------------ spawnen

func _wave_kinds() -> Dictionary:
	if not force_kinds.is_empty():
		return force_kinds
	match wave:
		1:
			return {"fighter": 5.0, "turret": 3.0}
		2:
			return {"fighter": 5.0, "turret": 3.0, "bomber": 1.2}
	return {"fighter": 5.0, "turret": 3.0, "bomber": 2.0}


func _spawn(dt: float) -> void:
	var cap := int(minf(18.0 + wave * 10.0, 70.0) * [0.75, 1.0, 1.15, 1.35][diff])
	var rate := (0.55 + 0.3 * (wave - 1) + wave_time * 0.012) * float(DIFF[diff][4])
	if boss != null:
		rate *= 0.5
	_spawn_acc += rate * dt
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		if enemies.size() < cap:
			var k := _pick_kind()
			if k == "turret" and _count("turret") >= 6 + wave * 2:
				k = "fighter"
			spawn_space(k, _space_point(k))
	# Eskaders: drie jagers in formatie
	_squad_t -= dt
	if _squad_t <= 0.0:
		_squad_t = rng.randf_range(16.0, 24.0)
		var c := _space_point("fighter")
		var to := (dpos - c).normalized()
		var side := to.cross(up_at(c)).normalized()
		var n := 3 + mini(wave - 1, 3)
		for i in n:
			if enemies.size() < cap + 10:
				var e := spawn_space("fighter", c + side * (i - (n - 1) * 0.5) * 3.0 * s - to * absf(i - (n - 1) * 0.5) * 2.0 * s) as SpaceEnemy
				e._fwd = to
		hud.add_feed("Fighter squadron incoming!")
		Sound.play("launch", 0.8, -6.0)


func _count(k: String) -> int:
	var n := 0
	for e in enemies:
		if e.kind == k:
			n += 1
	return n


func _space_point(k: String) -> Vector3:
	var ang := rng.randf_range(-1.1, 1.1) if rng.randf() < 0.6 else rng.randf() * TAU
	if k == "turret":
		# Niet in een toren, muur of missiedoel laten opduiken
		var tp := spawn_rel(ang, rng.randf_range(12.0, 30.0) * s, 0.0)
		for i in 6:
			if clear_spot(ground_point(tp) + up_at(tp) * 2.2 * s, 1.5 * s):
				break
			tp = spawn_rel(rng.randf() * TAU, rng.randf_range(12.0, 30.0) * s, 0.0)
		return tp
	var h := clampf(alt(dpos) + rng.randf_range(-3.0, 12.0) * s, 4.0 * s, alt(dpos) + 18.0 * s)
	var p := spawn_rel(ang, rng.randf_range(38.0, 55.0) * s, h)
	for i in 4:
		if clear_spot(p, 2.0 * s):
			break
		p += up_at(p) * 6.0 * s
	return p


func spawn_space(k: String, p: Vector3) -> SwarmEnemy:
	var e := SpaceEnemy.new()
	var hpm := (1.0 + hp_per_wave * (wave - 1)) * float(DIFF[diff][3])
	e.setup_space(k, s, hpm, float(DIFF[diff][1]), float(DIFF[diff][2]))
	e.position = p if k != "turret" else ground_point(p)
	e._fwd = (dpos - p).normalized()
	level.get_parent().add_child(e)
	enemies.append(e)
	return e


## Zwerm-code roept spawn_enemy aan (bv. bij tests): stuur door naar de ruimtevijanden.
func spawn_enemy(k: String, p: Vector3) -> SwarmEnemy:
	return spawn_space(k, p)


func _relocate(e: SwarmEnemy) -> void:
	var se := e as SpaceEnemy
	if se.kind == "turret":
		# Koepels ver weg verdwijnen; er komen nieuwe in de buurt
		enemies.erase(e)
		e.queue_free()
		return
	se.position = _space_point(se.kind)
	se._fwd = (dpos - se.position).normalized()
	se.state = 0


func _spawn_boss() -> void:
	boss_spawned = true
	var k: String = SPACE_BOSSES[(wave - 1) % SPACE_BOSSES.size()]
	var cycle := (wave - 1) / SPACE_BOSSES.size()
	var p := spawn_rel(0.0, (45.0 if k == "ace" else 60.0) * s, alt(dpos) + (8.0 if k == "ace" else 22.0) * s)
	boss = spawn_space(k, p)
	boss.hp *= 1.0 + 0.6 * cycle
	boss.max_hp = boss.hp
	hud.show_message("⚠  %s APPROACHING  ⚠" % boss.display_name(), Color(1.0, 0.3, 0.2), 3.0)
	Sound.play("boss")


## In de ruimte vallen bommen nergens heen: hier krijg je de magneetklem.
func excluded_weapons() -> Array:
	return ["bombs"]
