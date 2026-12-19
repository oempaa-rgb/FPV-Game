class_name SwarmWorm
extends SwarmEnemy
## Worm uit de grond (vanaf golf 4 in de tuin). Kruipt onzichtbaar onder de grond naar je toe
## (stofspoor), komt omhoog, heft zich op (aankondiging) en slaat dan als een zweep naar je.
## Na een paar slagen gaat hij weer onder de grond en duikt ergens anders op.

const SEG := 12
var segs: Array[MeshInstance3D] = []
var base := Vector3.ZERO
var rise := 0.0
var lean := Vector3.FORWARD
var bend := 0.0
var L := 4.0
var _hit_done := false
var _whips := 0
var _bend_from := 0.0
static var _mats := {}


func init_worm(p: Vector3, scale_s: float, hp_mult: float, dmg_mult: float) -> void:
	kind = "worm"
	s = scale_s
	size = 1.0
	radius = 0.5 * s
	hp = 16.0 * hp_mult
	max_hp = hp
	dmg = 12.0 * dmg_mult
	speed = 6.0 * s
	xp = 3
	points = 60
	air = false
	anchored = true
	L = randf_range(3.6, 5.0)
	base = Vector3(p.x, 0.0, p.z)
	position = base
	body = MeshInstance3D.new()
	add_child(body)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	for i in SEG:
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		var key := "head" if i == SEG - 1 else ("band" if i == 4 or i == 5 else ("ring" if i % 3 == 0 else "skin"))
		mi.material_override = _mat(key)
		var r := (0.42 - 0.012 * i) * s
		if key == "band":
			r *= 1.12
		mi.scale = Vector3(r, r * 0.9, r) * 2.0
		add_child(mi)
		segs.append(mi)
	# Bek: gloeiende ring tanden op de kop
	var mouth := MeshInstance3D.new()
	mouth.mesh = sm
	mouth.material_override = _mat("mouth")
	mouth.scale = Vector3.ONE * 0.3 * s
	add_child(mouth)
	segs.append(mouth)
	state = 0
	timer = 3.0
	visible = false


static func _mat(key: String) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.roughness = 0.45
		match key:
			"skin": m.albedo_color = Color(0.72, 0.38, 0.4)
			"ring": m.albedo_color = Color(0.5, 0.24, 0.27)
			"band": m.albedo_color = Color(0.85, 0.45, 0.35)
			"head": m.albedo_color = Color(0.35, 0.14, 0.16)
			"mouth":
				m.albedo_color = Color(1.0, 0.5, 0.2)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.4, 0.1)
				m.emission_energy_multiplier = 3.0
		_mats[key] = m
	return _mats[key]


func update(dt: float, g: SwarmGame) -> void:
	anim += dt
	timer -= dt
	# Verplaatst door de spawner (te ver weg)? Dan daar verder
	if Vector2(position.x - base.x, position.z - base.z).length() > 15.0 * s:
		base = Vector3(position.x, 0.0, position.z)
		state = 0
		rise = 0.0
	var dp := g.dpos
	var flat := Vector3(dp.x - base.x, 0.0, dp.z - base.z)
	var fd := flat.length()
	if fd > 0.01:
		lean = lean.slerp(flat / fd, 1.0 - exp(-dt * (2.0 if state < 2 else 0.5)))
	match state:
		0:  # onder de grond naar een plek vlak bij de drone
			visible = false
			rise = 0.0
			var want := Vector3(dp.x, 0.0, dp.z) - flat.normalized() * 3.0 * s
			base += (want - base).limit_length(speed * dt)
			if randf() < 0.5:
				g.dirt(base, radius)
			if base.distance_to(want) < 0.6 * s or timer <= 0.0:
				state = 1
				timer = 1.2
				visible = true
				g.boss_blast_fx(base, 1.6 * s)
				g.play_at("boom", base, 1.6, -6.0)
				# Komt hij boven, dan zwermen er vuurvliegjes uit het gat
				if g.enemies.size() < 140:
					for i in 3:
						var a := randf() * TAU
						g.spawn_enemy("firefly", base + Vector3(cos(a), 0, sin(a)) * 0.8 * s + Vector3.UP * randf_range(1.2, 2.4) * s)
		1:  # boven, zwiepend; slaat als je binnen bereik bent
			rise = minf(1.0, rise + dt * 2.0)
			bend = 0.25 * sin(anim * 2.2 + seed_f)
			if rise >= 1.0 and timer <= 0.0:
				if fd < L + 1.0 * s and dp.y < L * s + 1.5 * s:
					state = 2
					timer = 0.55
					flash = 0.55
				elif timer < -4.0 or _whips >= 3:
					state = 4
		2:  # achterover (aankondiging)
			bend = lerpf(bend, -0.75, 1.0 - exp(-dt * 10.0))
			if timer <= 0.0:
				state = 3
				timer = 0.28
				_hit_done = false
				_bend_from = bend
				g.play_at("launch", position, 0.8, -2.0)
		3:  # zweepslag naar voren
			bend = lerpf(_bend_from, 2.0, 1.0 - timer / 0.28)
			if not _hit_done:
				_check_hit(g)
			if timer <= 0.0:
				_whips += 1
				state = 1
				timer = 1.4
		4:  # terug de grond in
			rise = maxf(0.0, rise - dt * 1.8)
			bend = lerpf(bend, 0.0, 1.0 - exp(-dt * 4.0))
			if rise <= 0.0:
				state = 0
				timer = 4.0
				_whips = 0
				g.boss_blast_fx(base, 1.2 * s)
	_pose()
	if flash > 0.0:
		flash -= dt
		var fm: Material = SwarmMeshes.flash_mat() if flash > 0.0 and state != 2 else null
		for mi in segs:
			mi.material_overlay = fm


## Lichaam langs een gebogen lijn: hoek groeit naar de kop toe.
func _seg_points() -> Array:
	var pts: Array = []
	var p := base + Vector3.UP * (rise - 1.0) * L * s * 0.9
	var step := L * s / SEG
	for i in SEG:
		var t := float(i) / (SEG - 1)
		var a := bend * pow(t, 1.4)
		p += (Vector3.UP * cos(a) + lean * sin(a)) * step
		pts.append(p)
	return pts


func _pose() -> void:
	var pts := _seg_points()
	var head: Vector3 = pts[SEG - 1]
	position = base + Vector3.UP * L * s * 0.45 * rise
	for i in SEG:
		segs[i].position = (pts[i] as Vector3) - position
		segs[i].visible = (pts[i] as Vector3).y > -0.2 * s
	var tip: Vector3 = pts[SEG - 1] - pts[SEG - 2]
	segs[SEG].position = head + tip.normalized() * 0.3 * s - position


func _check_hit(g: SwarmGame) -> void:
	var pts := _seg_points()
	for i in range(SEG / 2, SEG - 1):
		var cp := Geometry3D.get_closest_point_to_segment(g.dpos, pts[i], pts[i + 1])
		if cp.distance_to(g.dpos) < 0.55 * s:
			_hit_done = true
			g.hurt(dmg, "worm whip", lean)
			g.drone.linear_velocity += lean * 9.0 * s + Vector3.DOWN * 3.0 * s
			g.hud.show_message("WHIPPED!", Color(1.0, 0.5, 0.3), 0.8)
			g.add_shake(0.4)
			return
