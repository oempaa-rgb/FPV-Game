class_name SpaceEnemy
extends SwarmEnemy
## Vijanden rond het Sterrenfort. Het schieten en raken gaat via SwarmGame (zelfde wapens,
## energie en upgrades als de zwerm), alleen het gedrag en de modellen zijn anders.
##
## Geschutskoepel: komt uit de romp omhoog, draait mee en schiet dubbele lasers met voorhouden.
## Jager:          aanvalsvluchten: recht op je af, vuren als hij je in het vizier heeft,
##                 langs je heen schieten, wegdraaien en opnieuw.
## Bommenwerper:   langzamer, cirkelt op afstand en schiet trage plasmabollen.
## Schaduw-ace:    baas. Snelle zwarte jager met rode gloed, salvo's, ontwijkt als je raakt.
## Kruiser:        baas. Enorm schip dat langzaam rond je cirkelt, overal geschut heeft en
##                 jagers lanceert.

const SPACE := {
	# size, radius, speed, hp, dmg, xp, punten
	"turret": [1.0, 0.95, 0.0, 9.0, 5.0, 2, 40],
	"fighter": [1.0, 0.75, 15.0, 4.0, 4.0, 2, 35],
	"bomber": [1.35, 1.1, 8.0, 13.0, 9.0, 4, 60],
	"ace": [1.5, 1.2, 19.0, 240.0, 9.0, 50, 5000],
	"cruiser": [1.0, 8.0, 3.5, 700.0, 10.0, 80, 8000],
	"carrier": [1.0, 9.0, 3.2, 760.0, 10.0, 90, 9000],
}
const SPACE_NAMES := {"ace": "SHADOW ACE", "cruiser": "CRUISER", "carrier": "ESCORT CARRIER"}
const SPACE_DUTCH := {"turret": "turret", "fighter": "fighter", "bomber": "bomber"}

var head: MeshInstance3D
var turn := 1.6
var _fire_cd := 0.0
var _burst := 0
var _bank := 0.0
var _rise := 0.0
var _fwd := Vector3.FORWARD
var _jink := Vector3.ZERO
var _hard := 0  # volgende geschutspositie van de kruiser
var _probe_t := 0.0
var _avoid := Vector3.ZERO
var _avoid_t := 0.0


func setup_space(k: String, scale_s: float, hp_mult: float, speed_mult: float, dmg_mult: float) -> void:
	kind = k
	s = scale_s
	var st: Array = SPACE[k]
	size = st[0]
	radius = float(st[1]) * s
	speed = float(st[2]) * s * speed_mult
	hp = float(st[3]) * hp_mult
	max_hp = hp
	dmg = float(st[4]) * dmg_mult
	xp = st[5]
	points = st[6]
	air = k != "turret"
	anchored = k == "turret"
	boss = SPACE_NAMES.has(k)
	turn = {"fighter": 1.7, "bomber": 0.9, "ace": 2.6, "cruiser": 0.25, "carrier": 0.22}.get(k, 1.0)
	seed_f = randf() * 100.0
	timer = randf_range(0.5, 2.0)
	_fire_cd = randf_range(0.8, 2.0)
	var p := SpaceMeshes.get_parts(k)
	body = MeshInstance3D.new()
	body.mesh = p.body
	add_child(body)
	if p.has("head"):
		head = MeshInstance3D.new()
		head.mesh = p.head
		head.position = Vector3(0, float(p.head_y), 0)
		add_child(head)
	if k == "turret":
		_rise = 0.0
	scale = Vector3.ONE * size * s


func display_name() -> String:
	if title != "":
		return title
	return SPACE_NAMES.get(kind, SPACE_DUTCH.get(kind, kind))


func update(dt: float, g: SwarmGame) -> void:
	var dp := g.dpos
	var to := dp - position
	var dist := to.length()
	timer -= dt
	timer2 -= dt
	_fire_cd -= dt * g.enemy_fire_mult
	anim += dt
	match kind:
		"turret":
			_turret(dt, g, dp, to, dist)
		"fighter", "ace":
			_fighter(dt, g, dp, to, dist)
		"bomber":
			_bomber(dt, g, dp, to, dist)
		"cruiser", "carrier":
			_cruiser(dt, g, dp, to, dist)
	if flash > 0.0:
		flash -= dt
		body.material_override = SwarmMeshes.flash_mat() if flash > 0.0 else null
		if head != null:
			head.material_override = body.material_override


# ------------------------------------------------------------------ geschutskoepel

func _turret(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	var u := g.up_at(position)
	# Opduiken uit de romp
	if _rise < 1.0:
		_rise = minf(1.0, _rise + dt / 1.3)
	var ax := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	var bas := Basis(ax, u, ax.cross(u))
	var sink := (1.0 - ease(_rise, 0.4)) * 1.6 * s
	transform = Transform3D(bas.scaled(Vector3.ONE * size * s), g.ground_point(position) - u * sink)
	if _rise < 1.0 or head == null:
		return
	# Kop draait naar de drone (in de lokale ruimte van de voet)
	var local := bas.inverse() * to
	var yaw := atan2(-local.x, -local.z)
	var pitch := atan2(local.y - 0.75 * s, Vector2(local.x, local.z).length())
	head.rotation = Vector3(clampf(pitch, -0.1, 1.3), lerp_angle(head.rotation.y, yaw, 1.0 - exp(-dt * 4.0)), 0)
	# Vuren als de drone boven de horizon van de koepel is
	var visible := to.dot(u) > 0.5 * s and dist < 40.0 * s
	if visible and _fire_cd <= 0.0:
		_fire_cd = randf_range(1.8, 2.8)
		var hb := head.global_basis
		var muzzle := head.global_position - hb.z.normalized() * 1.3 * s
		var sp := 30.0 * s
		var t := dist / sp
		var aim := dp + g.dvel * t * 0.85 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.9 * s
		var d := (aim - muzzle).normalized()
		var side := hb.x.normalized() * 0.22 * s
		g.enemy_laser(muzzle + side, d * sp, dmg)
		g.enemy_laser(muzzle - side, d * sp, dmg)
		g.play_at("zap", muzzle, 0.7, -6.0)


# ------------------------------------------------------------------ jagers

## Stuur de vliegrichting naar want, met een maximale draaisnelheid (zoals een echt vliegtuig).
## Vijanden kijken vooruit (raycast): zit er een toren, muur, schip of missiedoel in de weg,
## dan sturen ze eromheen. En ze vliegen nooit dwars door iets heen.
func _steer(dt: float, want: Vector3, sp: float, g: SwarmGame) -> void:
	if want.length() < 0.001:
		want = _fwd
	want = want.normalized()
	# Niet tegen de romp: onder de 3 meter omhoog sturen
	var u := g.up_at(position)
	var a := g.alt(position)
	if a < 4.0 * s:
		want = (want + u * (4.0 * s - a) / (2.0 * s)).normalized()
	var sg := g as SpaceGame
	if sg != null:
		_probe_t -= dt
		if _probe_t <= 0.0:
			_probe_t = randf_range(0.1, 0.16)
			var look := maxf(sp * 1.5, radius * 3.0 + 4.0 * s)
			var hit := sg.probe(position, position + _fwd * look)
			if not hit.is_empty():
				var n: Vector3 = hit.normal
				var urg := 1.0 - clampf((hit.position as Vector3).distance_to(position) / look, 0.0, 1.0)
				# Langs het obstakel: de normaal plus een stukje omhoog en opzij
				var side := n.cross(u)
				if side.dot(want) < 0.0:
					side = -side
				_avoid = (n * (1.0 + 2.0 * urg) + u * 0.6 + side.normalized() * 0.5).normalized()
				_avoid_t = 0.6
		if _avoid_t > 0.0:
			_avoid_t -= dt
			want = (want * 0.3 + _avoid).normalized()
	var ang := _fwd.angle_to(want)
	var old := _fwd
	if ang > 0.0001:
		var k := minf(1.0, turn * (2.2 if _avoid_t > 0.0 else 1.0) * dt / ang)
		_fwd = _fwd.slerp(want, k).normalized()
	# Hellen in de bocht
	var turn_side := old.cross(_fwd).dot(u)
	_bank = lerpf(_bank, clampf(-turn_side / maxf(dt, 0.001) * 0.6, -1.2, 1.2), 1.0 - exp(-dt * 5.0))
	vel = _fwd * sp
	var from := position
	position += vel * dt
	if sg != null:
		# Nooit door iets heen: stop vóór het oppervlak en ketsen
		var hit := sg.probe(from, position + _fwd * radius * 0.5)
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			position = (hit.position as Vector3) + n * radius * 1.05
			_fwd = (_fwd.bounce(n) * 0.5 + n * 0.5 + u * 0.3).normalized()
			_avoid = _fwd
			_avoid_t = 0.5
	position = g.keep_above(position, 2.0 * s)
	_face(u)


func _face(u: Vector3) -> void:
	var f := _fwd
	var up := u - f * f.dot(u)
	if up.length() < 0.01:
		up = Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT
	var b := Basis.looking_at(f, up.normalized())
	b = b * Basis(Vector3.FORWARD, _bank)
	transform = Transform3D(b.scaled(Vector3.ONE * size * s), position)


func _fighter(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	var ace := kind == "ace"
	var sp := speed
	match state:
		0:  # aanvalsvlucht
			var t := dist / maxf(sp * 2.0, 0.001)
			var want := (dp + g.dvel * t) - position + _jink
			_steer(dt, want, sp, g)
			var ang := _fwd.angle_to(to)
			if dist < (38.0 if ace else 32.0) * s and ang < deg_to_rad(12.0) and _fire_cd <= 0.0:
				_shoot_pair(g, dp, dist)
				_burst += 1
				if _burst >= (4 if ace else 2):
					_burst = 0
					_fire_cd = randf_range(1.0, 1.6) if not ace else 0.9
				else:
					_fire_cd = 0.16 if ace else 0.22
			if dist < 6.0 * s:
				# Langs je heen: wegdraaien
				state = 1
				timer = randf_range(1.6, 2.6)
				var u := g.up_at(position)
				dir = (_fwd + _fwd.cross(u) * randf_range(-1.0, 1.0) + u * randf_range(0.2, 0.9)).normalized()
		1:  # wegvliegen en omkeren
			_steer(dt, dir, sp * 1.1, g)
			if timer <= 0.0:
				state = 0
	_jink = _jink.lerp(Vector3.ZERO, 1.0 - exp(-dt * 1.5))
	if ace:
		# Ontwijken als hij geraakt wordt, en af en toe escorte oproepen
		if flash > 0.0 and timer2 <= 0.0:
			timer2 = 2.5
			var u := g.up_at(position)
			_jink = _fwd.cross(u).normalized() * randf_range(-1.0, 1.0) * 10.0 * s + u * 3.0 * s
		if timer <= -6.0:
			timer = 0.0
		if fmod(anim + seed_f, 14.0) < dt:
			for k in 2:
				var e := g.spawn_space("fighter", position + _fwd.cross(g.up_at(position)) * (k * 2 - 1) * 4.0 * s)
				(e as SpaceEnemy)._fwd = _fwd
			g.hud.add_feed("The Shadow Ace calls in escorts!")


func _shoot_pair(g: SwarmGame, dp: Vector3, dist: float) -> void:
	var sp := 34.0 * s
	var t := dist / sp
	var aim := dp + g.dvel * t * 0.7
	var b := global_basis.orthonormalized()
	var nose := position + _fwd * radius * 0.9
	for sx: float in [-1.0, 1.0]:
		var m := nose + b.x * sx * 0.16 * size * s - b.y * 0.2 * size * s
		var d := (aim - m).normalized()
		d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.02).normalized()
		g.enemy_laser(m, d * sp, dmg, Color(1.0, 0.15, 0.1) if kind == "ace" else Color(0.35, 1.0, 0.35))
	g.play_at("zap", position, 1.3 if kind == "fighter" else 0.9, -8.0)


func _bomber(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	# Cirkelt op 18 meter rond de drone, een stukje hoger
	var u := g.up_at(dp)
	var ax := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	var az := ax.cross(u)
	var a := anim * 0.25 + seed_f
	var target := dp + (ax * cos(a) + az * sin(a)) * 18.0 * s + u * 5.0 * s
	_steer(dt, target - position, speed, g)
	if _fire_cd <= 0.0 and dist < 40.0 * s:
		_fire_cd = randf_range(2.2, 3.0)
		var sp := 11.0 * s
		var d := ((dp + g.dvel * dist / sp * 0.6) - position).normalized()
		g.enemy_plasma(position + d * radius, d * sp, dmg)
		g.play_at("launch", position, 0.6, -4.0)


# ------------------------------------------------------------------ kruiser

const HARDPOINTS := [
	Vector3(-1.5, 2.0, -8.0), Vector3(1.5, 2.0, -5.0), Vector3(-1.5, 2.0, -2.0), Vector3(1.5, 2.0, 1.0),
	Vector3(-1.5, 2.0, 4.0), Vector3(4.6, 0.2, -12.5), Vector3(-4.6, 0.2, -12.5), Vector3(0, -2.0, 0.0),
]


func _cruiser(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	# Langzaam rond de drone cirkelen, op 24 meter hoogte en 32 meter afstand
	var u := g.up_at(dp)
	var ax := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	var az := ax.cross(u)
	var a := anim * 0.08 + seed_f
	var target := dp + (ax * cos(a) + az * sin(a)) * 32.0 * s + u * 20.0 * s
	var want := target - position
	_steer(dt, want if want.length() > 4.0 * s else _fwd, speed * clampf(want.length() / (10.0 * s), 0.4, 2.0), g)
	position = g.keep_above(position, 14.0 * s)
	_face(g.up_at(position))
	# Geschut: om de beurt een koepel die vuurt
	if _fire_cd <= 0.0 and dist < 70.0 * s:
		_fire_cd = 0.35
		var hp_l: Vector3 = HARDPOINTS[_hard % HARDPOINTS.size()]
		_hard += 1
		var m := global_transform * hp_l
		var sp := 30.0 * s
		var aim := dp + g.dvel * (m.distance_to(dp) / sp) * 0.8
		g.enemy_laser(m, (aim - m).normalized() * sp, dmg, Color(0.35, 1.0, 0.35))
		if _hard % 3 == 0:
			g.play_at("zap", m, 0.6, -2.0)
	# Jagers lanceren uit de hangar
	if timer2 <= 0.0:
		# De carrier lanceert vaker jagers, uit zijn hangarmond voorop
		timer2 = 14.0 if kind != "carrier" else 10.0
		for k in 3:
			var p := global_transform * (Vector3((k - 1) * 3.0, -2.5, 2.0) if kind != "carrier" else Vector3((k - 1) * 2.0, -0.4, -15.0))
			var e := g.spawn_space("fighter", p)
			(e as SpaceEnemy)._fwd = (to.normalized() + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))).normalized()
		g.hud.add_feed("The %s launches fighters!" % ("carrier" if kind == "carrier" else "cruiser"))
		g.play_at("launch", position, 0.4, 4.0)
