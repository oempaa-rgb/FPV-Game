class_name SBWing
extends Node3D
## Een lid van de Night Owls, je squad in campagne 2. Vliegt zelf (geen physics, gestuurd zoals
## de vijanden), houdt formatie, zoekt doelen en schiet. Elk lid heeft een eigen stijl:
##   brannock  zwaar en voorzichtig: veel pantser, trage maar harde schoten, blijft dicht bij je
##   spark     jong en snel: draait scherp, vuurt snel, gaat er vol op af
##   bolt      sluipschutter: blijft achter, schiet van ver met een lange straal
## Bevelen (van de speler): attack, cover, regroup.

const STYLE := {
	"brannock": {hp = 170.0, speed = 24.0, turn = 1.9, range = 34.0, rate = 0.32, dmg = 2.6, slot = Vector3(-5.0, 1.0, 5.0), col = Color("7dff7a")},
	"spark": {hp = 95.0, speed = 30.0, turn = 2.9, range = 30.0, rate = 0.14, dmg = 1.3, slot = Vector3(5.0, 0.5, 5.0), col = Color("ff8a3d")},
	"bolt": {hp = 110.0, speed = 25.0, turn = 2.0, range = 75.0, rate = 1.25, dmg = 7.0, slot = Vector3(0.0, 3.5, 10.0), col = Color("4de0c8")},
}

var id := "brannock"
var g: SwarmGame
var s := 1.0
var hp := 100.0
var max_hp := 100.0
var out := false
var vel := Vector3.ZERO
var fwd := Vector3.FORWARD
var target: SwarmEnemy = null
var kills := 0
var st: Dictionary
var _fire_cd := 0.0
var _retarget := 0.0
var _bank := 0.0
var _hit_said := false
var _out_t := 0.0
var _smoke_t := 0.0
var _props: Array[Node3D] = []
var _avoid := Vector3.ZERO
var _avoid_t := 0.0
var _probe_t := 0.0


func setup(who: String, game: SwarmGame) -> void:
	id = who
	g = game
	s = game.s
	st = STYLE[who]
	max_hp = float(st.hp) * [1.3, 1.0, 0.9, 0.75][clampi(game.diff, 0, 3)]
	hp = max_hp
	_build()


func col() -> Color:
	return st.col


func callsign() -> String:
	return String(SBStory.CAST[id].name)


## Een quad in de kleur van het squadlid: X-frame, vier propellers, gekleurde kap en
## navigatielichten (rood links, groen rechts) zodat je ze in een gevecht terugvindt.
func _build() -> void:
	var c: Color = st.col
	var dark := Color(0.12, 0.13, 0.15)
	var body := StandardMaterial3D.new()
	body.albedo_color = c.darkened(0.35)
	body.metallic = 0.4
	body.roughness = 0.5
	var frame := StandardMaterial3D.new()
	frame.albedo_color = dark
	var glow := StandardMaterial3D.new()
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 3.0
	var k := 1.0 if id != "brannock" else 1.25
	_box(Vector3(0, 0, 0), Vector3(0.36, 0.14, 0.62) * k, body)
	_box(Vector3(0, 0.09, -0.1), Vector3(0.22, 0.06, 0.3) * k, glow)
	for i in 4:
		var sx := 1.0 if i % 2 == 0 else -1.0
		var sz := 1.0 if i < 2 else -1.0
		var arm := _box(Vector3(sx * 0.32, 0, sz * 0.32) * k, Vector3(0.62, 0.05, 0.07) * k, frame)
		arm.rotation.y = sx * sz * PI * 0.25
		var hub := Node3D.new()
		hub.position = Vector3(sx * 0.52, 0.06, sz * 0.52) * k * s
		add_child(hub)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.27 * k * s
		cm.bottom_radius = 0.27 * k * s
		cm.height = 0.01 * s
		disc.mesh = cm
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(c, 0.35)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc.material_override = pm
		hub.add_child(disc)
		_props.append(hub)
	var nav_l := StandardMaterial3D.new()
	nav_l.albedo_color = Color(1, 0.1, 0.1)
	nav_l.emission_enabled = true
	nav_l.emission = Color(1, 0.1, 0.1)
	nav_l.emission_energy_multiplier = 4.0
	var nav_r := nav_l.duplicate() as StandardMaterial3D
	nav_r.albedo_color = Color(0.1, 1, 0.2)
	nav_r.emission = Color(0.1, 1, 0.2)
	_box(Vector3(-0.2, 0, 0.0) * k, Vector3(0.05, 0.05, 0.05), nav_l)
	_box(Vector3(0.2, 0, 0.0) * k, Vector3(0.05, 0.05, 0.05), nav_r)
	if id == "bolt":
		# Lange loop onder de neus
		_box(Vector3(0, -0.08, -0.55), Vector3(0.05, 0.05, 0.7), frame)
	elif id == "brannock":
		# Pantserplaten
		_box(Vector3(0, -0.1, 0), Vector3(0.42, 0.06, 0.7) * k, frame)


func _box(pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size * s
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos * s
	add_child(mi)
	return mi


## Plek in de formatie (achter de speler, in zijn kijkrichting).
func formation_point(order: String) -> Vector3:
	var f := g.cam_fwd
	f.y = 0.0
	if f.length() < 0.05:
		f = Vector3.FORWARD
	f = f.normalized()
	var right := f.cross(Vector3.UP)
	var sl: Vector3 = st.slot
	if order == "cover":
		sl *= 0.7
	return g.dpos + right * sl.x * s + Vector3.UP * sl.y * s - f * sl.z * s


func hurt(amount: float) -> void:
	if out:
		return
	hp -= amount
	if hp < max_hp * 0.4 and not _hit_said:
		_hit_said = true
		g.call("squad_say", id, "hit", true)
	if hp <= 0.0:
		hp = 0.0
		out = true
		_out_t = 0.0
		g.call("squad_say", id, "out", true)
		g.add_fx(global_position, 0.3 * s, 2.5 * s, 0.5, Color(1.0, 0.6, 0.25, 0.9))
		g.play_at("boom", global_position, 1.2, 0.0)


func step(dt: float, order: String) -> void:
	for p in _props:
		p.rotate_y(dt * 60.0)
	if out:
		_fall(dt)
		return
	_fire_cd -= dt
	_retarget -= dt
	if target != null and (not is_instance_valid(target) or target.hp <= 0.0):
		target = null
	if _retarget <= 0.0:
		_retarget = 0.6
		target = _pick(order)
	var sp: float = float(st.speed) * s
	var want: Vector3
	var pos := global_position
	var home := formation_point(order)
	if target != null:
		var tp := target.position
		var to := tp - pos
		var d := to.length()
		if id == "bolt" and d < 40.0 * s:
			# Sluipschutter: afstand houden, cirkelen
			want = (-to.normalized() + to.normalized().cross(Vector3.UP) * 0.8) * 10.0 + Vector3.UP * 2.0
		elif id == "brannock" and d < 14.0 * s:
			want = to.normalized().cross(Vector3.UP) * 10.0 + to * 0.3
		else:
			want = tp + target.vel * (d / (sp * 1.6)) - pos
		# Niet te ver van de speler weg
		var leash := 90.0 if order == "attack" else 45.0
		if pos.distance_to(g.dpos) > leash * s:
			want = want.normalized() + (home - pos).normalized() * 1.5
		_try_fire(to, d)
	else:
		want = home - pos
		var dist := want.length()
		sp = clampf(dist / (2.0 * s), 0.0, 1.0) * sp * 1.3 + g.dvel.length() * 0.6
	_steer(dt, want, maxf(sp, 3.0 * s))


func _pick(order: String) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var bd := 1e9
	var center := g.dpos if order != "attack" else global_position
	var reach := 140.0 if order == "attack" else (55.0 if order == "cover" else 35.0)
	for e: SwarmEnemy in g.enemies:
		if not is_instance_valid(e) or e.hp <= 0.0 or e.anchored:
			continue
		var d := e.position.distance_to(center)
		if d > reach * s:
			continue
		var se := e as SpaceEnemy
		# Dekking: eerst wie op Thomas jaagt
		if order == "cover" and se != null and se.tgt == null and se.lock_t > 0.0:
			d *= 0.3
		if order == "attack" and target == e:
			d *= 0.7
		if d < bd:
			bd = d
			best = e
	return best


func _try_fire(to: Vector3, d: float) -> void:
	if _fire_cd > 0.0 or d > float(st.range) * s:
		return
	var ang := fwd.angle_to(to)
	if ang > deg_to_rad(18.0 if id != "bolt" else 6.0):
		return
	# Geen eigen vuur door de speler heen
	var pd := g.dpos - global_position
	if pd.length() < d and fwd.angle_to(pd) < deg_to_rad(6.0):
		return
	_fire_cd = float(st.rate) * randf_range(0.85, 1.15)
	var muzzle := global_position + fwd * 0.5 * s
	if id == "bolt":
		# Lange straal: raakt meteen, grote schade
		g.call("squad_beam", self, muzzle, target)
	else:
		var v := (target.position + target.vel * (d / (60.0 * s)) - muzzle).normalized() * 60.0 * s
		g.proj.append({p = muzzle, v = v, dmg = float(st.dmg) * g._mult_dmg(), life = float(st.range) * s / (60.0 * s),
			r = 0.12 * s, col = col(), pierce = 0, kind = "bolt", hit = [], src = "squad_" + id})
		if randf() < 0.35:
			g.play_at("zap", muzzle, 1.5 if id == "spark" else 1.0, -12.0)


## Sturen met een maximale draaisnelheid, met vooruitkijken (bomen, gebouwen, terrein).
func _steer(dt: float, want: Vector3, sp: float) -> void:
	if want.length() < 0.001:
		want = fwd
	want = want.normalized()
	var a := g.alt(global_position + fwd * 4.0 * s)
	if a < 5.0 * s:
		want = (want + Vector3.UP * (5.0 * s - a) / (2.0 * s)).normalized()
	_probe_t -= dt
	if _probe_t <= 0.0 and g.has_method("probe"):
		_probe_t = 0.12
		var look := maxf(sp * 1.2, 6.0 * s)
		var hit: Dictionary = g.call("probe", global_position, global_position + fwd * look)
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			_avoid = (n * 1.5 + Vector3.UP * 0.8).normalized()
			_avoid_t = 0.5
	if _avoid_t > 0.0:
		_avoid_t -= dt
		want = (want * 0.3 + _avoid).normalized()
	var old := fwd
	var ang := fwd.angle_to(want)
	if ang > 0.0001:
		fwd = fwd.slerp(want, minf(1.0, float(st.turn) * dt / ang)).normalized()
	var turn_side := old.cross(fwd).dot(Vector3.UP)
	_bank = lerpf(_bank, clampf(-turn_side / maxf(dt, 0.001) * 0.5, -1.0, 1.0), 1.0 - exp(-dt * 5.0))
	vel = vel.lerp(fwd * sp, 1.0 - exp(-dt * 3.0))
	var p := global_position + vel * dt
	p = g.keep_above(p, 2.5 * s)
	global_position = p
	_face()


func _face() -> void:
	var up := Vector3.UP - fwd * fwd.dot(Vector3.UP)
	if up.length() < 0.01:
		up = Vector3.BACK
	# Een quad helt voorover als hij hard vliegt
	var b := Basis.looking_at(fwd, up.normalized())
	b = b * Basis(Vector3.RIGHT, -clampf(vel.length() / (30.0 * s), 0.0, 1.0) * 0.45)
	b = b * Basis(Vector3.FORWARD, _bank)
	global_basis = b


## Uitgeschakeld: rokend wegglijden en neerstorten, daarna verdwijnen.
func _fall(dt: float) -> void:
	_out_t += dt
	vel += Vector3.DOWN * 9.0 * s * dt
	vel = vel * exp(-dt * 0.3)
	global_position += vel * dt
	rotate_object_local(Vector3.FORWARD, dt * 6.0)
	_smoke_t -= dt
	if _smoke_t <= 0.0:
		_smoke_t = 0.06
		g.debris.append({p = global_position, v = Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1)) * 0.6 * s,
			t = 1.2, life = 1.2, col = Color(0.15, 0.15, 0.15), sz = 0.3 * s, g = 0.0})
	if g.alt(global_position) < 0.3 * s or _out_t > 8.0:
		if visible:
			g.add_fx(global_position, 0.3 * s, 3.0 * s, 0.6, Color(1.0, 0.55, 0.2, 0.9))
			g.play_at("boom", global_position, 0.9, 0.0)
		visible = false
		vel = Vector3.ZERO
