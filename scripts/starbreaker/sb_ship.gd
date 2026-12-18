class_name SBShip
extends Node3D
## Grote schepen die in een vaste baan rond het Sterrenfort vliegen (Starbreaker-missies).
## - freighter:   vrachtschip met containers, 2 motoren (de zwakke plekken).
## - dreadnought: het vlaggenschip "Iron Verdict": 4 geschutsbatterijen, 2 grote motoren en
##                een brug die pas kwetsbaar wordt als de rest kapot is. Lanceert jagers.
##
## Het schip heeft een AnimatableBody3D (je kunt er niet doorheen vliegen en vijanden sturen
## eromheen). De onderdelen zijn SBTargets die elke frame met het schip mee worden gezet.

var kind := "freighter"
var g: SwarmGame
var s := 1.0
var C := Vector3.ZERO
var R := 140.0
var axis := Vector3.RIGHT
var ref := Vector3.UP
var ang := 0.0
var alt := 24.0
var speed := 5.0
var parts: Array = []  # [SBTarget, lokale positie, lokale basis]
var hull_body: AnimatableBody3D
var length := 24.0
var dead := false
var _launch_t := 12.0
var _mats := {}


func setup(k: String, game: SwarmGame, map: SpaceMap, orbit_axis: Vector3, start_ang: float, altitude: float, sp: float) -> void:
	kind = k
	g = game
	s = map.s
	C = map.C
	R = map.R
	axis = orbit_axis.normalized()
	ref = (Vector3.UP - axis * Vector3.UP.dot(axis)).normalized()
	ang = start_ang
	alt = altitude * s
	speed = sp * s


func _ready() -> void:
	hull_body = AnimatableBody3D.new()
	hull_body.sync_to_physics = false
	hull_body.set_meta("sb_ship", self)
	add_child(hull_body)
	if kind == "freighter":
		_build_freighter()
	else:
		_build_dreadnought()
	step(0.0)


func pos_dir() -> Vector3:
	return (ref * cos(ang) + axis.cross(ref) * sin(ang)).normalized()


func step(dt: float) -> void:
	ang += speed / (R + alt) * dt
	var d := pos_dir()
	var fwd := axis.cross(d).normalized()
	var b := Basis.looking_at(fwd, d)
	transform = Transform3D(b, C + d * (R + alt))
	for p: Array in parts:
		if not is_instance_valid(p[0]):
			continue
		var t := p[0] as SBTarget
		if t.hp > 0.0:
			t.transform = Transform3D(b * (p[2] as Basis), global_transform * (p[1] as Vector3))
	if kind == "dreadnought" and g != null and not dead:
		_launch_t -= dt
		if _launch_t <= 0.0 and g.dpos.distance_to(global_position) < 140.0 * s:
			_launch_t = 20.0
			for k in 3:
				var at := global_transform * (Vector3((k - 1) * 4.0, -6.0, 6.0) * s)
				var e := g.spawn_space("fighter", at) as SpaceEnemy
				e._fwd = (g.dpos - at).normalized()
			g.hud.add_feed("The dreadnought launches fighters!")
			g.play_at("launch", global_position, 0.4, 6.0)


## Alleen de onderdelen die meetellen (de vries-turret op een vrachtschip niet).
func alive_goals() -> Array:
	return alive_parts().filter(func(p: Array) -> bool: return (p[0] as SBTarget).objective)


func alive_parts() -> Array:
	return parts.filter(func(p: Array) -> bool: return is_instance_valid(p[0]) and (p[0] as SBTarget).hp > 0.0)


## Onderdeel toevoegen (lokale positie in eenheden, lokale draaiing in graden).
func add_part(k: String, local: Vector3, rot_deg: Vector3, hp_mult: float) -> SBTarget:
	var t := SBTarget.new()
	t.setup_target(k, s, hp_mult)
	t.host = self
	parts.append([t, local * s, Basis.from_euler(rot_deg * PI / 180.0)])
	return t


# ================================================================== modellen

func _mat(key: String, c: Color, metal: float = 0.6, emit: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.45
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


func _box(size: Vector3, pos: Vector3, m: Material, collide: bool = true, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size * s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos * s
	mi.rotation_degrees = rot
	add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size * s
		cs.shape = sh
		cs.position = pos * s
		cs.rotation_degrees = rot
		hull_body.add_child(cs)


func _lights(from: Vector3, to: Vector3, n: int, c: Color) -> void:
	var m := _mat("l" + c.to_html(), c, 0.0, 3.0)
	for k in n:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 0.25, 0.25) * s
		mi.mesh = bm
		mi.material_override = m
		mi.position = from.lerp(to, k / maxf(n - 1.0, 1.0)) * s
		add_child(mi)


## Vrachtschip: lang casco, containers bovenop, brugje voorin, 2 motoren achter (lokaal: -Z = voor).
func _build_freighter() -> void:
	length = 26.0
	var hull := _mat("fh", Color(0.38, 0.36, 0.33))
	var dark := _mat("fd", Color(0.16, 0.16, 0.18))
	_box(Vector3(6.0, 4.0, 24.0), Vector3(0, 0, 0), hull)
	_box(Vector3(4.0, 3.0, 4.0), Vector3(0, 0.3, -13.5), hull)
	_box(Vector3(3.6, 2.2, 3.0), Vector3(0, 3.0, -9.5), dark)
	_lights(Vector3(-1.4, 3.3, -11.05), Vector3(1.4, 3.3, -11.05), 6, Color(1.0, 0.85, 0.5))
	var cols := [Color(0.75, 0.3, 0.15), Color(0.2, 0.45, 0.7), Color(0.75, 0.65, 0.2), Color(0.3, 0.55, 0.35)]
	for k in 6:
		_box(Vector3(5.0, 2.2, 2.6), Vector3(0, 3.1, -5.5 + k * 3.0), _mat("c%d" % (k % 4), cols[(k * 7) % 4], 0.3))
	_box(Vector3(8.5, 0.6, 3.0), Vector3(0, -1.2, 9.0), dark)
	_lights(Vector3(-3.1, 0, -10), Vector3(-3.1, 0, 10), 6, Color(1.0, 0.25, 0.2))
	_lights(Vector3(3.1, 0, -10), Vector3(3.1, 0, 10), 6, Color(0.3, 1.0, 0.4))
	var hpm := 1.0 + 0.25 * (g.wave - 1) if g != null else 1.0
	add_part("engine", Vector3(-2.6, -0.5, 13.0), Vector3.ZERO, hpm)
	add_part("engine", Vector3(2.6, -0.5, 13.0), Vector3.ZERO, hpm)
	# Vries-turret tussen de containers: geen doel, wel lastig
	var fz := add_part("freezer", Vector3(0, 4.25, 2.5), Vector3.ZERO, hpm)
	fz.objective = false


## Het vlaggenschip: wigvormig, met een hoge brug achterop.
func _build_dreadnought() -> void:
	length = 72.0
	var hull := _mat("dh", Color(0.3, 0.3, 0.32))
	var dark := _mat("dd", Color(0.13, 0.13, 0.15))
	var red := _mat("dr", Color(0.45, 0.1, 0.08), 0.5)
	# Romp in plakken die naar voren smaller worden
	for k in 7:
		var z := -30.0 + k * 9.0
		var w := 6.0 + k * 3.2
		_box(Vector3(w, 7.0 + k * 0.6, 9.2), Vector3(0, 0, z), hull)
		_box(Vector3(w + 0.4, 0.8, 9.4), Vector3(0, -2.0, z), dark, false)
	_box(Vector3(10.0, 2.0, 40.0), Vector3(0, 4.5, 6.0), dark)
	_box(Vector3(2.0, 1.0, 50.0), Vector3(0, 5.8, -2.0), red, false)
	_box(Vector3(12.0, 6.0, 10.0), Vector3(0, 8.0, 22.0), hull)
	_box(Vector3(26.0, 3.0, 8.0), Vector3(0, -3.0, 30.0), dark)
	_lights(Vector3(-18, 0.5, 26), Vector3(-6, 0.5, -28), 14, Color(1.0, 0.25, 0.15))
	_lights(Vector3(18, 0.5, 26), Vector3(6, 0.5, -28), 14, Color(1.0, 0.25, 0.15))
	_lights(Vector3(-4, 5.6, -24), Vector3(-4, 5.6, 24), 12, Color(1.0, 0.8, 0.5))
	_lights(Vector3(4, 5.6, -24), Vector3(4, 5.6, 24), 12, Color(1.0, 0.8, 0.5))
	var hpm := 1.0 + 0.25 * (g.wave - 1) if g != null else 1.0
	add_part("battery", Vector3(-7.0, 6.5, -14.0), Vector3.ZERO, hpm)
	add_part("battery", Vector3(7.0, 6.5, -14.0), Vector3.ZERO, hpm)
	add_part("battery", Vector3(-11.0, 5.5, 6.0), Vector3.ZERO, hpm)
	add_part("battery", Vector3(11.0, 5.5, 6.0), Vector3.ZERO, hpm)
	add_part("engine_big", Vector3(-8.0, -1.0, 34.5), Vector3.ZERO, hpm)
	add_part("engine_big", Vector3(8.0, -1.0, 34.5), Vector3.ZERO, hpm)
	add_part("bridge", Vector3(0, 13.5, 22.0), Vector3.ZERO, hpm)
