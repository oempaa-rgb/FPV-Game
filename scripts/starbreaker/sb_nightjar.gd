class_name SBNightjar
extends Node3D
## Eindbaas van Blackout (campagne 2, missie 6): de NIGHTJAR, een nachtjager-moederschip van
## de Dominion in de vorm van een nachtzwaluw (mot-achtige vleugels, twee rode ogen).
##
## Fase 1 – LANTERNS: het schip cirkelt boven Halo. Onder de vleugels hangen vier lantaarns
##   met rode zoeklichten die je zoeken. Houdt een lantaarn je in zijn bundel, dan vuurt hij een
##   salvo. Het schip zelf is onkwetsbaar; elke 18 s laat het twee interceptors los.
## Fase 2 – TWIN BLADES: zijn de lantaarns kapot, dan breekt het schip open. De twee vleugels
##   worden draaiende zeisbladen: ze cirkelen om je heen, richten (rode lijn) en stormen dan
##   langs die lijn op je af. De romp schiet ondertussen trage plasmabollen.
## Fase 3 – THE HEART: de romp vouwt open als een kroon van vier bloembladen; het hart ligt bloot.
##   Open: drie draaiende laserstralen vegen rond (ontwijk ze door hoger/lager te vliegen) en het
##   hart is kwetsbaar. Dicht: schild aan en een salvo plasmabollen. Hart kapot = schip stort neer.

## Hoe groot het schip is (romp, vleugels en kroon; de hitboxen blijven even groot).
const SIZE := 1.6

var g: SBGround
var s := 1.0
var hp_mult := 1.0
## 1, 2, 3 = fasen, 0 = binnenvliegen, 4 = neergestort. `trans` > 0: overgang tussen fasen.
var stage := 0
var trans := 0.0
var done := false
var t := 0.0
var center := Vector3.ZERO
var ground_y := 0.0
var ang := 0.0

var hull: Node3D
var body: Node3D
var wings: Array[Node3D] = []
var eyes: Array[StandardMaterial3D] = []
var crown: Node3D
var petals: Array[Node3D] = []
var _petal_open := 0.0

var pods: Array = []      # {e: SBTarget, local: Vector3, pivot: Node3D, cone: MeshInstance3D, seen: float, cd: float}
var blades: Array = []    # {e: SBTarget, mode: String, t: float, dir: Vector3, line: MeshInstance3D, a: float}
var heart: SBTarget
var beams: Array = []     # [Node3D pivot, MeshInstance3D]
var _open := false
var _cycle := 0.0
var _drop_cd := 12.0
var _orb_cd := 3.0
var _beam_hurt := 0.0
var _beam_a := 0.0
var _crash_v := 0.0
var _boom_cd := 0.0


func setup(game: SBGround, c: Vector3, hpm: float) -> void:
	g = game
	s = g.s
	hp_mult = hpm
	center = c
	ground_y = g.pmap.height(c.x, c.z)
	_build_hull()
	# Komt van ver aanvliegen, laag over de heuvels
	hull.global_position = c + Vector3(0, ground_y - c.y + 45.0 * s, -160.0 * s)
	Sound.play("boss", 0.6)


# ================================================================== bouwen

func _m(c: Color, emit := 0.0, metal := 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.45
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _glow_add(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size * s
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos * s
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, pos: Vector3, r: float, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * s
	sm.height = r * 2.0 * s
	sm.radial_segments = 20
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos * s
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _build_hull() -> void:
	var dark := _m(Color(0.1, 0.1, 0.14))
	var plate := _m(Color(0.2, 0.19, 0.25))
	var seam := _m(Color(0.75, 0.25, 1.0), 3.0)
	var red := _m(Color(1.0, 0.12, 0.08), 4.0)
	hull = Node3D.new()
	g.level.get_parent().add_child(hull)
	hull.scale = Vector3.ONE * SIZE
	# Romp: platte, lange druppel met een rugkam en een staart (neus = -Z)
	body = Node3D.new()
	hull.add_child(body)
	_ball(body, Vector3.ZERO, 5.0, dark, Vector3(1.15, 0.5, 1.7))
	_box(body, Vector3(0, 2.0, 1.0), Vector3(1.2, 1.4, 9.0), plate)
	_box(body, Vector3(0, 0.4, 9.5), Vector3(2.4, 0.6, 5.0), plate, Vector3(8, 0, 0))
	for sx in [-1.0, 1.0]:
		_box(body, Vector3(sx * 3.2, 0.2, 12.0), Vector3(3.5, 0.3, 2.2), dark, Vector3(0, sx * 25.0, 0))
		# Nachtzwaluw-ogen
		var em := _m(Color(1.0, 0.15, 0.1), 5.0)
		eyes.append(em)
		_ball(body, Vector3(sx * 1.6, 0.7, -7.6), 0.55, em)
	# Gloeiende naden aan de buikzijde
	for k in 4:
		_box(body, Vector3(0, -2.35, -4.0 + k * 2.6), Vector3(3.6 - k * 0.5, 0.12, 0.25), seam)
	# Vleugels: elk op een eigen node, want in fase 2 vliegen ze los
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(sx * 4.5, 0, 1.0) * s
		hull.add_child(w)
		_box(w, Vector3(sx * 7.0, 0, 1.5), Vector3(14.0, 0.5, 6.5), plate, Vector3(0, sx * -18.0, sx * -4.0))
		_box(w, Vector3(sx * 7.5, 0.1, -1.6), Vector3(13.0, 0.25, 0.4), seam, Vector3(0, sx * -18.0, sx * -4.0))
		_box(w, Vector3(sx * 9.0, -0.1, 5.0), Vector3(9.0, 0.35, 3.5), dark, Vector3(0, sx * -30.0, sx * -4.0))
		_ball(w, Vector3(sx * 14.2, -0.8, 3.6), 0.45, red)
		wings.append(w)
	# Lantaarns onder de vleugels
	var spots := [Vector3(-7.0, -1.8, 0.5), Vector3(7.0, -1.8, 0.5), Vector3(-12.0, -1.6, 3.0), Vector3(12.0, -1.6, 3.0)]
	for p: Vector3 in spots:
		var e := SBTarget.new()
		e.setup_target("nj_pod", s, hp_mult)
		e.title = "LANTERN"
		g.level.get_parent().add_child(e)
		var pivot := Node3D.new()
		e.add_child(pivot)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4 * s
		cm.bottom_radius = 9.0 * s
		cm.height = 55.0 * s
		cm.radial_segments = 16
		cone.mesh = cm
		cone.material_override = _glow_add(Color(1.0, 0.2, 0.12, 0.13))
		cone.position = Vector3(0, -27.5 * s, 0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		pods.append({e = e, local = p * s, pivot = pivot, cone = cone, seen = 0.0, cd = randf_range(0.5, 1.5), sweep = randf() * TAU})
	# Kroon voor fase 3: vier bloembladen rond het hart (eerst verborgen, dicht)
	crown = Node3D.new()
	crown.visible = false
	hull.add_child(crown)
	for k in 4:
		var pv := Node3D.new()
		pv.rotation.y = TAU * k / 4.0
		crown.add_child(pv)
		var hinge := Node3D.new()
		hinge.position = Vector3(0, -1.0, -3.6) * s
		pv.add_child(hinge)
		_box(hinge, Vector3(0, 3.6, 0), Vector3(4.2, 7.5, 0.5), plate)
		_box(hinge, Vector3(0, 3.6, 0.3), Vector3(0.3, 6.8, 0.1), seam)
		_ball(hinge, Vector3(0, 7.2, 0.2), 0.35, red)
		petals.append(hinge)
	_ball(crown, Vector3(0, -1.6, 0), 3.2, dark, Vector3(1.4, 0.6, 1.4))


# ================================================================== per frame

func step(dt: float) -> void:
	if done:
		return
	t += dt
	for em in eyes:
		em.emission_energy_multiplier = 3.0 + 2.5 * absf(sin(t * 2.2))
	if trans > 0.0:
		trans -= dt
		_transition(dt)
		if trans <= 0.0:
			_begin(stage + 1)
		return
	match stage:
		0:
			_approach(dt)
		1:
			_lanterns(dt)
		2:
			_blades(dt)
		3:
			_heart(dt)
		4:
			_crash(dt)


func _hover_y(h: float) -> float:
	return ground_y + h * s


func _approach(dt: float) -> void:
	var target := _orbit_point(0.0)
	var p := hull.global_position
	var d := target - p
	if d.length() < 3.0 * s:
		_begin(1)
		return
	var v := d.normalized() * minf(d.length(), 22.0 * s * dt * 2.0)
	hull.global_position = p + v * 0.5
	_face(d)


func _orbit_point(a: float) -> Vector3:
	return Vector3(center.x + cos(a) * 50.0 * s, _hover_y(42.0) + sin(t * 0.6) * 1.5 * s, center.z + sin(a) * 50.0 * s)


func _face(dir: Vector3, k := 0.04) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var want := Basis.looking_at(dir.normalized(), Vector3.UP)
	hull.global_basis = hull.global_basis.orthonormalized().slerp(want, k).scaled(Vector3.ONE * SIZE)


func _begin(n: int) -> void:
	stage = n
	match n:
		1:
			g.objectives = pods.map(func(p: Dictionary) -> SBTarget: return p.e)
			for p: Dictionary in pods:
				g.enemies.append(p.e)
			g.hud.show_message("⚠  THE NIGHTJAR  ⚠", Color(1.0, 0.25, 0.2), 3.0)
			g.voice.say([["dom", "Meet the Nightjar. It hunts in the dark, little drone."],
				["kit", "Four lanterns under the wings! Each one is a searchlight with a gun. Stay out of the red beams!"]])
		2:
			_spawn_blades()
			g.voice.say([["kit", "The wings broke off... they're coming back as blades! Watch for the red line, then dodge!"],
				["brannock", "Sidestep when they charge, Thomas. Hit them when they turn."]])
		3:
			_spawn_heart()
			g.voice.say([["kit", "It's opening up like a flower... that's the heart! Hit it when the petals are open!"],
				["brannock", "Those beams sweep flat. Go over them or under them!"]])
		4:
			_crash_v = 0.0
			g.voice.say([["kit", "The heart is gone! It's going down!"], ["dom", "No... NO! Pull up, pull UP!"]])


# ------------------------------------------------------------------ fase 1

func _lanterns(dt: float) -> void:
	ang += dt * 0.16
	var want := _orbit_point(ang)
	var p := hull.global_position
	hull.global_position = p.lerp(want, 1.0 - exp(-dt * 1.2))
	_face(want - p + Vector3(-sin(ang), 0, cos(ang)) * s)
	var alive := 0
	for pd: Dictionary in pods:
		if not is_instance_valid(pd.e) or (pd.e as SBTarget).hp <= 0.0:
			continue
		var e: SBTarget = pd.e
		alive += 1
		e.global_transform = Transform3D(hull.global_basis.orthonormalized(), hull.global_transform * (pd.local as Vector3))
		_pod_aim(pd, dt)
	_drop_cd -= dt
	if _drop_cd <= 0.0:
		_drop_cd = 18.0
		g._element(2, randf_range(-1.2, 1.2), false)
		g.hud.show_message("THE NIGHTJAR LAUNCHES FIGHTERS", Color(1.0, 0.5, 0.25), 1.5)
	if alive == 0:
		_start_trans(3.0, "THE NIGHTJAR IS BREAKING APART!")


## Zoeklicht van een lantaarn: zwaait rond en schuift naar de drone toe. Zit je in de bundel,
## dan laadt de lantaarn op en vuurt hij een salvo van drie lasers.
func _pod_aim(pd: Dictionary, dt: float) -> void:
	var e: SBTarget = pd.e
	var pivot: Node3D = pd.pivot
	var to := g.dpos - e.global_position
	pd.sweep = float(pd.sweep) + dt * 0.7
	var wander := Vector3(sin(float(pd.sweep)) * 14.0, 0, cos(float(pd.sweep) * 1.3) * 14.0) * s
	var aim := g.dpos + wander * (1.0 - float(pd.seen))
	var dir := (aim - e.global_position).normalized()
	# De kegel hangt langs -Y van de pivot: draai -Y naar de richting
	var cur := -pivot.global_basis.y
	var nd := cur.slerp(dir, 1.0 - exp(-dt * 1.4)).normalized()
	var side := nd.cross(Vector3.FORWARD if absf(nd.z) < 0.9 else Vector3.RIGHT).normalized()
	pivot.global_basis = Basis(side, -nd, side.cross(-nd)).orthonormalized()
	var inside := to.length() < 58.0 * s and nd.angle_to(to.normalized()) < deg_to_rad(9.0)
	pd.seen = clampf(float(pd.seen) + (dt * 1.4 if inside else -dt * 0.8), 0.0, 1.0)
	var cone: MeshInstance3D = pd.cone
	(cone.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.2, 0.12, 0.1 + 0.25 * float(pd.seen))
	pd.cd = float(pd.cd) - dt
	if float(pd.seen) > 0.55 and float(pd.cd) <= 0.0:
		pd.cd = 1.6
		var sp := 34.0 * s
		for k in 3:
			var lead := g.dpos + g.dvel * (to.length() / sp) * (0.5 + 0.25 * k)
			g.enemy_laser(e.global_position, (lead - e.global_position).normalized() * sp, 6.0, Color(1.0, 0.25, 0.15))
		g.play_at("zap", e.global_position, 0.5, -2.0)


# ------------------------------------------------------------------ overgangen

func _start_trans(dur: float, msg: String) -> void:
	trans = dur
	_boom_cd = 0.0
	g.objectives = []
	g.hud.show_message(msg, Color(1.0, 0.35, 0.2), 3.0)
	Sound.play("boss", 0.7, -2.0)
	g.add_shake(0.5)


func _transition(dt: float) -> void:
	# Schudden, vonken en explosies langs de romp
	hull.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.12 * s
	_boom_cd -= dt
	if _boom_cd <= 0.0:
		_boom_cd = 0.25
		var p := hull.global_transform * (Vector3(randf_range(-10, 10), randf_range(-1, 2), randf_range(-6, 8)) * s)
		g.add_fx(p, 0.3 * s, randf_range(3.0, 6.0) * s, 0.5, Color(1.0, 0.6, 0.2, 0.9))
		g.play_at("boom", p, randf_range(0.8, 1.2), -2.0)
	match stage:
		1:
			# De vleugels scheuren los en zweven naar buiten
			for i in wings.size():
				var w := wings[i]
				var sx := -1.0 if i == 0 else 1.0
				w.position += Vector3(sx * 4.0, 0.6, 0) * s * dt
				w.rotation.z += sx * dt * 0.5
		2:
			# De romp vouwt om tot een kroon: body krimpt weg, kroon groeit
			var k := clampf(1.0 - trans / 3.0, 0.0, 1.0)
			body.scale = Vector3.ONE * maxf(0.01, 1.0 - k)
			crown.visible = true
			crown.scale = Vector3.ONE * maxf(0.01, k)
			hull.global_basis = hull.global_basis.orthonormalized().slerp(Basis.IDENTITY, dt * 2.0).scaled(Vector3.ONE * SIZE)


# ------------------------------------------------------------------ fase 2

func _spawn_blades() -> void:
	var list: Array = []
	for i in wings.size():
		var w := wings[i]
		var e := SBTarget.new()
		e.setup_target("nj_blade", s, hp_mult)
		e.title = "LEFT BLADE" if i == 0 else "RIGHT BLADE"
		g.level.get_parent().add_child(e)
		e.global_position = w.global_position
		g.enemies.append(e)
		w.visible = false
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 0.25, 1.0) * s
		line.mesh = bm
		line.material_override = _glow_add(Color(1.0, 0.15, 0.1, 0.5))
		line.visible = false
		line.top_level = true
		hull.add_child(line)
		blades.append({e = e, mode = "orbit", t = 2.0 + i * 2.5, dir = Vector3.ZERO, line = line, a = PI * i, ring = 2.0 + i})
		list.append(e)
	g.objectives = list
	Sound.play("launch", 0.6)


func _blades(dt: float) -> void:
	# De romp hangt boven Halo en schiet trage plasmabollen
	var home := Vector3(center.x, _hover_y(32.0), center.z)
	hull.global_position = hull.global_position.lerp(home, 1.0 - exp(-dt * 0.8))
	_face(g.dpos - hull.global_position, 0.03)
	_orb_cd -= dt
	if _orb_cd <= 0.0:
		_orb_cd = 2.6
		var from := hull.global_position - Vector3(0, 2.5 * s, 0)
		g.enemy_plasma(from, (g.dpos - from).normalized() * 15.0 * s, 9.0)
	var alive := 0
	for b: Dictionary in blades:
		var line: MeshInstance3D = b.line
		if not is_instance_valid(b.e) or (b.e as SBTarget).hp <= 0.0:
			line.visible = false
			continue
		var e: SBTarget = b.e
		alive += 1
		_blade(b, e, line, dt)
	if alive == 0:
		_start_trans(3.0, "IT'S CHANGING SHAPE!")


func _blade(b: Dictionary, e: SBTarget, line: MeshInstance3D, dt: float) -> void:
	b.t = float(b.t) - dt
	match String(b.mode):
		"orbit":
			# Cirkelen om de drone op ±26 m en af en toe een ring kogels
			b.a = float(b.a) + dt * 0.9
			var want := g.dpos + Vector3(cos(float(b.a)) * 26.0, 6.0 + sin(t + float(b.a)) * 3.0, sin(float(b.a)) * 26.0) * s
			want.y = maxf(want.y, g.pmap.height(want.x, want.z) + 4.0 * s)
			e.global_position = e.global_position.lerp(want, 1.0 - exp(-dt * 1.6))
			b.ring = float(b.ring) - dt
			if float(b.ring) <= 0.0:
				b.ring = 3.2
				for k in 8:
					var a := TAU * k / 8.0 + t
					var d := Vector3(cos(a), 0.0, sin(a))
					d = (d + (g.dpos - e.global_position).normalized() * 1.2).normalized()
					g.enemy_laser(e.global_position, d * 20.0 * s, 5.0, Color(1.0, 0.3, 0.6))
				g.play_at("zap", e.global_position, 0.7, -4.0)
			# Om de beurt aanvallen: wacht tot het andere blad niet ook al aanvalt
			if float(b.t) <= 0.0 and not _other_charging(b):
				b.mode = "aim"
				b.t = 1.3
				Sound.play("blip", 0.6, -2.0)
		"aim":
			# Rode lijn op de drone; de richting staat vast vlak voor de aanval
			if float(b.t) > 0.35:
				b.dir = (g.dpos - e.global_position).normalized()
			_draw_line(line, e.global_position, e.global_position + (b.dir as Vector3) * 70.0 * s, 0.6 + 0.4 * sin(t * 30.0))
			if float(b.t) <= 0.0:
				b.mode = "charge"
				b.t = 1.4
				g.play_at("launch", e.global_position, 0.6, 0.0)
		"charge":
			line.visible = false
			var v := (b.dir as Vector3) * 48.0 * s
			e.global_position += v * dt
			var floor_y := g.pmap.height(e.global_position.x, e.global_position.z) + 2.0 * s
			if e.global_position.y < floor_y:
				e.global_position.y = floor_y
			if e.global_position.distance_to(g.dpos) < e.radius + 1.2 * s:
				g.hurt(18.0, "Nightjar blade", b.dir)
				g.add_shake(0.4)
				b.t = 0.0
			if float(b.t) <= 0.0:
				b.mode = "orbit"
				b.t = randf_range(3.5, 5.0)
				b.a = atan2(e.global_position.z - g.dpos.z, e.global_position.x - g.dpos.x)


func _other_charging(me: Dictionary) -> bool:
	for b: Dictionary in blades:
		if b != me and is_instance_valid(b.e) and (b.e as SBTarget).hp > 0.0 and String(b.mode) != "orbit":
			return true
	return false


func _draw_line(mi: MeshInstance3D, a: Vector3, b: Vector3, k: float) -> void:
	mi.visible = true
	var d := b - a
	var z := d.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.global_transform = Transform3D(Basis(x, x.cross(z) * -1.0, z).scaled(Vector3(1, 1, d.length() / s)), (a + b) * 0.5)
	(mi.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.15, 0.1, 0.25 + 0.45 * k)


# ------------------------------------------------------------------ fase 3

func _spawn_heart() -> void:
	heart = SBTarget.new()
	heart.setup_target("nj_heart", s, hp_mult)
	heart.title = "NIGHTJAR HEART"
	g.level.get_parent().add_child(heart)
	g.enemies.append(heart)
	g.objectives = [heart]
	heart.shielded = true
	_open = false
	_cycle = 2.0
	for k in 3:
		var pv := Node3D.new()
		hull.add_child(pv)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.9, 70.0) * s
		mi.mesh = bm
		mi.material_override = _glow_add(Color(1.0, 0.25, 0.8, 0.85))
		mi.position = Vector3(0, 0, -36.0) * s
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pv.add_child(mi)
		pv.visible = false
		beams.append([pv, mi])


func _heart(dt: float) -> void:
	var home := Vector3(center.x, _hover_y(24.0) + sin(t * 0.8) * 2.0 * s, center.z)
	hull.global_position = hull.global_position.lerp(home, 1.0 - exp(-dt * 1.0))
	hull.global_basis = hull.global_basis.orthonormalized().slerp(Basis.IDENTITY, dt).scaled(Vector3.ONE * SIZE)
	if not is_instance_valid(heart) or heart.hp <= 0.0:
		for bm: Array in beams:
			(bm[0] as Node3D).visible = false
		_begin(4)
		return
	heart.global_position = hull.global_position + Vector3(0, 1.0 * s * SIZE, 0)
	_cycle -= dt
	if _cycle <= 0.0:
		_open = not _open
		_cycle = 6.5 if _open else 3.5
		heart.shielded = not _open
		if _open:
			g.hud.show_message("THE HEART IS OPEN!", Color(1.0, 0.4, 0.8), 1.5)
			Sound.play("zap", 0.4, 0.0)
		else:
			# Dicht: salvo plasmabollen in een waaier
			for k in 5:
				var from := heart.global_position
				var d := (g.dpos - from).normalized().rotated(Vector3.UP, (k - 2) * 0.25)
				g.enemy_plasma(from, d * 14.0 * s, 8.0)
	_petal_open = move_toward(_petal_open, 1.0 if _open else 0.0, dt * 1.5)
	for p: Node3D in petals:
		p.rotation.x = deg_to_rad(lerpf(-14.0, 62.0, ease(_petal_open, -2.0)))
	# Draaiende stralen (alleen als de kroon open is)
	var on := _petal_open > 0.8
	_beam_a += dt * 0.75
	_beam_hurt -= dt
	for i in beams.size():
		var pv: Node3D = beams[i][0]
		pv.visible = on
		pv.global_position = heart.global_position
		pv.global_basis = Basis(Vector3.UP, _beam_a + TAU * i / 3.0) * Basis(Vector3.RIGHT, deg_to_rad(sin(t * 0.9 + i) * 14.0))
		if on and _beam_hurt <= 0.0:
			var a := pv.global_position
			var b := pv.global_transform * (Vector3(0, 0, -72.0) * s)
			var cp := Geometry3D.get_closest_point_to_segment(g.dpos, a, b)
			if cp.distance_to(g.dpos) < 1.3 * s:
				_beam_hurt = 0.4
				g.hurt(12.0, "Nightjar beam", (g.dpos - cp).normalized())


# ------------------------------------------------------------------ neerstorten

func _crash(dt: float) -> void:
	_crash_v += 9.0 * s * dt
	hull.global_position += Vector3(0, -_crash_v * dt, 0)
	hull.rotate_z(dt * 0.6)
	hull.rotate_x(dt * 0.25)
	_boom_cd -= dt
	if _boom_cd <= 0.0:
		_boom_cd = 0.15
		var p := hull.global_position + Vector3(randf_range(-8, 8), randf_range(-3, 3), randf_range(-8, 8)) * s
		g.add_fx(p, 0.4 * s, randf_range(4.0, 8.0) * s, 0.6, Color(1.0, 0.55, 0.2, 0.9))
		g.play_at("boom", p, randf_range(0.7, 1.0), 0.0)
	if hull.global_position.y <= g.pmap.height(hull.global_position.x, hull.global_position.z) + 1.0 * s:
		var p := hull.global_position
		g.add_fx(p, 2.0 * s, 40.0 * s, 1.4, Color(1.0, 0.7, 0.3, 0.9))
		g.add_fx(p, 1.0 * s, 25.0 * s, 0.8, Color(1.0, 1.0, 0.85, 1.0))
		Sound.play("boom_big", 0.6)
		g.add_shake(1.0)
		g.hud.show_message("THE NIGHTJAR IS DOWN!", Color(0.5, 1.0, 0.5), 3.0)
		hull.queue_free()
		done = true
