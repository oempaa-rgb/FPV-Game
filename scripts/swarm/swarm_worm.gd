class_name SwarmWorm
extends SwarmEnemy
## Levende mierentoren (vanaf golf 4 in de tuin). De klasse behoudt de oude interne
## naam voor compatibiliteit, maar er wordt geen worm-model meer gebruikt.
## Mieren stapelen zich op, buigen achterover en slaan gezamenlijk naar de drone.
## Timing, schade en bereik blijven; na de zweepslag valt de toren uiteen in echte mieren.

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
static var _ant_mesh: ArrayMesh


func init_ant_tower(p: Vector3, scale_s: float, hp_mult: float, dmg_mult: float) -> void:
	kind = "ant_tower"
	title = "Ant Tower"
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
	# Eén gedeelde, samengestelde mierenmesh per laag: geen extra AI of rendernodes per poot.
	var mesh := _tower_ant_mesh()
	for i in SEG:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		segs.append(mi)
	state = 0
	timer = 3.0
	visible = false


## Hergebruik alle echte mierenonderdelen (kop, achterlijf, zes poten en kaken).
## Combineer oppervlakken met hetzelfde materiaal tot één gecachte ArrayMesh.
static func _tower_ant_mesh() -> ArrayMesh:
	if _ant_mesh != null:
		return _ant_mesh
	var parts := SwarmMeshes.parts("ant")
	var center := Vector3(0, -0.28, 0)
	var pieces: Array = [[parts.body, center], [parts.abdomen, center + parts.abd_pivot]]
	for leg: Dictionary in parts.legs:
		pieces.append([leg.mesh, center + leg.pos])
	for jaw: Dictionary in parts.jaws:
		pieces.append([jaw.mesh, center + jaw.pos])
	var surfaces := {}
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		var xf := Transform3D(Basis.IDENTITY, piece[1])
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if not surfaces.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				surfaces[mat] = st
			var st: SurfaceTool = surfaces[mat]
			st.append_from(mesh, i, xf)
	_ant_mesh = ArrayMesh.new()
	for st: SurfaceTool in surfaces.values():
		st.commit(_ant_mesh)
	return _ant_mesh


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
				# Bij het opbouwen blijft de bestaande vuurvliegjes-aanval behouden.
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
				_pose()
				_disassemble(g)
				return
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


## Every visible layer becomes a real ground ant, with gravity and its normal AI
## after landing. No kills or XP are awarded for the harmless tower replacement.
func _disassemble(g: SwarmGame) -> void:
	if is_queued_for_deletion():
		return
	for i in SEG:
		var at := segs[i].global_position
		var a := i * TAU / SEG
		var off := Vector3(cos(a), 0, sin(a))
		var ant := g.spawn_enemy("ant", at)
		ant.position = g.keep_above(at, 0.1 * s)
		ant.state = 1
		ant.vel = off * randf_range(1.5, 3.2) * s + Vector3.UP * randf_range(0.3, 1.7) * s
		ant.timer = 1.5
	g.add_fx(base + Vector3.UP * 0.3 * s, 0.2 * s, 2.2 * s, 0.4, Color(0.55, 0.33, 0.14, 0.5))
	g.enemies.erase(self)
	queue_free()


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
	position = base + Vector3.UP * L * s * 0.45 * rise
	# Gebruik de oude slaglijn, maar bouw de mieren nu van onder naar boven op.
	var build_offset := Vector3.UP * (1.0 - rise) * L * s * 0.9
	var step := L * s / SEG
	for i in SEG:
		var assembled := clampf(rise * SEG - float(i), 0.0, 1.0)
		var mi := segs[i]
		mi.visible = assembled > 0.01
		if not mi.visible:
			continue
		var point: Vector3 = pts[i]
		var before: Vector3 = pts[maxi(0, i - 1)]
		var after: Vector3 = pts[mini(SEG - 1, i + 1)]
		var tangent := (after - before).normalized()
		# Elke mier staat rechtop tegen de volgende en grijpt de laag erboven vast.
		var outward := lean - tangent * lean.dot(tangent)
		if outward.length_squared() < 0.01:
			outward = tangent.cross(Vector3.RIGHT) if absf(tangent.dot(Vector3.RIGHT)) < 0.8 else tangent.cross(Vector3.FORWARD)
		var twist := (0.32 if i % 2 == 0 else -0.32) + 0.07 * sin(anim * 5.0 + float(i) * 0.8)
		var basis := Basis(tangent, twist) * Basis.looking_at(tangent, outward.normalized())
		# De losse mieren schuiven op hun plek en blijven herkenbaar tijdens de slag.
		mi.position = point + build_offset - position - tangent * step * (1.0 - assembled)
		var ant_scale := step * lerpf(1.55, 1.35, float(i) / float(SEG - 1)) * lerpf(0.65, 1.0, assembled)
		if i == 0:
			# De onderste mier staat met zes poten op de grond en draagt de kolom.
			basis = Basis.looking_at(lean, Vector3.UP)
			mi.position = base - position + Vector3.UP * 0.28 * ant_scale
		elif i < SEG - 1:
			# Kleine afwisselende verspringing: losse mieren, geen starre rups.
			mi.position += lean.cross(Vector3.UP).normalized() * step * 0.14 * (1.0 if i % 2 == 0 else -1.0)
			# Sluit de ruimte boven de horizontale draagmier aan; top blijft op het slagpunt.
			mi.position -= tangent * step * 0.42 * (1.0 - float(i - 1) / float(SEG - 2))
		mi.basis = basis.scaled(Vector3.ONE * ant_scale)

func _check_hit(g: SwarmGame) -> void:
	var pts := _seg_points()
	for i in range(SEG / 2, SEG - 1):
		var cp := Geometry3D.get_closest_point_to_segment(g.dpos, pts[i], pts[i + 1])
		if cp.distance_to(g.dpos) < 0.55 * s:
			_hit_done = true
			g.hurt(dmg, "ant tower strike", lean)
			g.drone.linear_velocity += lean * 9.0 * s + Vector3.DOWN * 3.0 * s
			g.hud.show_message("ANT TOWER STRIKE!", Color(1.0, 0.5, 0.3), 0.8)
			g.add_shake(0.4)
			return
