class_name SwarmWebs
extends Node3D
## Spinnenwebben van de webspin. Een web is een plat, rond net dwars op je vliegroute, met
## spankabels naar de grond. Vlieg je erin, dan zit je even vast (drone wordt afgeremd) en
## kost het pantser. Je kan webben kapotschieten, opblazen, of doorsnijden met de rotormessen.

const MAX_WEBS := 10
const LIFE := 30.0

var game: SwarmGame
var s := 1.0
var webs: Array = []
var _mat: StandardMaterial3D
var _drop_mat: ShaderMaterial
var _threads: MeshInstance3D
var _im: ImmediateMesh
var shots: Array = []  # draad die nog onderweg is: {from, to, t, web}
var rng := RandomNumberGenerator.new()


func setup(g: SwarmGame) -> void:
	game = g
	s = g.s
	rng.seed = int(Time.get_ticks_usec()) + 7
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color(1.25, 1.25, 1.35, 0.85)
	_im = ImmediateMesh.new()
	_threads = MeshInstance3D.new()
	_threads.mesh = _im
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.albedo_color = Color(1.6, 1.6, 1.7)
	_threads.material_override = tm
	_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_threads)


## Een web voor de drone uit spinnen. De spin schiet eerst een draad, daarna ontvouwt het web.
func shoot(from: Vector3) -> void:
	if webs.size() >= MAX_WEBS:
		var oldest: Dictionary = webs[0]
		_remove(oldest, false)
	var dp := game.dpos
	var v := game.dvel
	var fwd := v if v.length() > 3.0 * s else game.cam_fwd
	fwd.y *= 0.3
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	# Ver genoeg voor je zodat je kan uitwijken, verder naarmate je harder vliegt
	var ahead := clampf(v.length() * 0.75, 5.0 * s, 14.0 * s)
	var c := dp + fwd * ahead + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), rng.randf_range(-1, 1)) * 0.8 * s
	var radius := rng.randf_range(2.0, 3.0) * s
	c.y = maxf(c.y, radius * 0.6)
	var w := _make(c, fwd, radius)
	shots.append({from = from, to = c, t = 0.0, web = w})
	game.play_at("launch", from, 2.2, -6.0)


## Groot web tussen twee echte grassprieten: beide spinnen trekken een draad.
func make_grass_trap(a: Vector3, b: Vector3) -> Dictionary:
	if webs.size() >= MAX_WEBS:
		_remove(webs[0], false)
	var mid := (a + b) * 0.5
	var across := b - a
	var normal := across.cross(Vector3.UP).normalized()
	if normal.length_squared() < 0.01:
		normal = Vector3.FORWARD
	var radius := clampf(across.length() * 0.5, 2.8 * s, 5.5 * s)
	var w := _make(mid, normal, radius, [a, b])
	w.hp *= 2.0
	w.life = 45.0
	shots.append({from = a, to = mid, t = 0.0, web = w})
	shots.append({from = b, to = mid, t = 0.0, web = w})
	return w


func _make(c: Vector3, normal: Vector3, radius: float, anchors: Array = []) -> Dictionary:
	var mi := MeshInstance3D.new()
	var b := Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT)
	b = b * Basis(Vector3.FORWARD, rng.randf() * TAU)
	mi.mesh = _build_mesh(radius, c, b, anchors)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(b.scaled(Vector3.ONE * 0.01), c)
	add_child(mi)
	var w := {node = mi, c = c, n = b.z, basis = b, r = radius, hp = 5.0 + 2.0 * game.wave, life = LIFE, grow = -1.0, wob = 0.0}
	webs.append(w)
	return w


## Het net: spaken, een spiraal en spankabels naar de grond. Platte lintjes in het vlak (XY).
func _build_mesh(radius: float, c: Vector3, b: Basis, anchors: Array = []) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.06 * s
	var spokes := 14
	var angs: Array[float] = []
	for i in spokes:
		angs.append(TAU * i / spokes + rng.randf_range(-0.12, 0.12))
	var radii: Array[float] = []
	for i in spokes:
		radii.append(radius * rng.randf_range(0.88, 1.05))
	for i in spokes:
		_ribbon(st, Vector3.ZERO, Vector3(cos(angs[i]), sin(angs[i]), 0) * radii[i], w, Color(1, 1, 1, 0.9))
	# Spiraal van binnen naar buiten
	var rings := 11
	for ring in rings:
		var f := 0.14 + 0.84 * float(ring) / (rings - 1)
		for i in spokes:
			var j := (i + 1) % spokes
			var a := Vector3(cos(angs[i]), sin(angs[i]), 0) * radii[i] * f
			var e := Vector3(cos(angs[j]), sin(angs[j]), 0) * radii[j] * (f + 0.84 / (rings - 1) / spokes)
			# Een beetje doorhangen
			var mid := (a + e) * 0.5 * 0.96
			_ribbon(st, a, mid, w * 0.8, Color(1, 1, 1, 0.75))
			_ribbon(st, mid, e, w * 0.8, Color(1, 1, 1, 0.75))
	# Een vleugje glans over het hele net, zodat je het ook van ver ziet
	for i in spokes:
		var j := (i + 1) % spokes
		st.set_color(Color(0.85, 0.9, 1.0, 0.09))
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(0.85, 0.9, 1.0, 0.09))
		st.add_vertex(Vector3(cos(angs[i]), sin(angs[i]), 0) * radii[i])
		st.set_color(Color(0.85, 0.9, 1.0, 0.09))
		st.add_vertex(Vector3(cos(angs[j]), sin(angs[j]), 0) * radii[j])
	# Hartje
	for i in 6:
		var a1 := TAU * i / 6.0
		var a2 := TAU * (i + 1) / 6.0
		_ribbon(st, Vector3(cos(a1), sin(a1), 0) * radius * 0.07, Vector3(cos(a2), sin(a2), 0) * radius * 0.07, w * 1.5, Color(1, 1, 1, 1))
	# Spankabels naar de grond (in lokale ruimte omrekenen)
	var inv := b.inverse()
	for k in 3:
		var a := -PI * 0.5 + (k - 1) * 0.9 + rng.randf_range(-0.2, 0.2)
		var edge := Vector3(cos(a), sin(a), 0) * radius
		var world_edge := c + b * edge
		var ground := world_edge + (b * Vector3(cos(a), 0, 0)) * radius * 0.6
		ground.y = 0.0
		_ribbon(st, edge, inv * (ground - c), w * 0.7, Color(1, 1, 1, 0.6))
	# Een paar ankerdraden naar boven-opzij, alsof het aan grassprieten hangt
	for k in 2:
		var a := PI * 0.5 + (k - 0.5) * 1.4
		var edge := Vector3(cos(a), sin(a), 0) * radius
		_ribbon(st, edge, edge * 1.8 + Vector3(0, radius * 0.5, 0), w * 0.6, Color(1, 1, 1, 0.45))
	for anchor: Vector3 in anchors:
		var local := inv * (anchor - c)
		var edge := Vector3(local.x, local.y, 0).normalized() * radius
		_ribbon(st, edge, local, w * 1.4, Color(1, 1, 1, 0.95))
	st.generate_normals()
	var m := st.commit()
	# Dauwdruppels: kleine gloeiende bolletjes langs de spiraal
	var drops := SphereMesh.new()
	drops.radius = 0.5
	drops.height = 1.0
	drops.radial_segments = 6
	drops.rings = 3
	var arr := drops.get_mesh_arrays()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cc := PackedColorArray()
	var idx := PackedInt32Array()
	var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in 26:
		var a := rng.randf() * TAU
		var r := radius * rng.randf_range(0.2, 0.95)
		var p := Vector3(cos(a), sin(a), 0) * r
		var sc := rng.randf_range(0.1, 0.17) * s
		var base := v.size()
		for i in pv.size():
			v.append(p + pv[i] * sc)
			n.append(pn[i])
			cc.append(Color(0.75, 0.95, 1.0, 0.95))
		for i in pi:
			idx.append(i + base)
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = v
	a2[Mesh.ARRAY_NORMAL] = n
	a2[Mesh.ARRAY_COLOR] = cc
	a2[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return m


func _ribbon(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.0001:
		return
	# Lint in het vlak van het web, plus een kruislint zodat het ook schuin zichtbaar blijft
	var side := d.cross(Vector3(0, 0, 1)).normalized() * w * 0.5
	var side2 := Vector3(0, 0, w * 0.5)
	for sd: Vector3 in [side, side2]:
		st.set_color(col)
		st.add_vertex(a - sd)
		st.set_color(col)
		st.add_vertex(a + sd)
		st.set_color(col)
		st.add_vertex(b + sd)
		st.set_color(col)
		st.add_vertex(a - sd)
		st.set_color(col)
		st.add_vertex(b + sd)
		st.set_color(col)
		st.add_vertex(b - sd)


func update(dt: float) -> void:
	# Draden die onderweg zijn
	var keep_shots: Array = []
	for sh: Dictionary in shots:
		sh.t += dt * 2.2
		if sh.t >= 1.0:
			var w: Dictionary = sh.web
			w.grow = 0.0
		else:
			keep_shots.append(sh)
	shots = keep_shots
	var keep: Array = []
	for w: Dictionary in webs:
		if not is_instance_valid(w.node):
			continue
		w.life -= dt
		if float(w.grow) >= 0.0 and float(w.grow) < 1.0:
			w.grow = minf(1.0, float(w.grow) + dt * 2.5)
		w.wob = maxf(0.0, float(w.wob) - dt * 2.0)
		var k := 0.0 if float(w.grow) < 0.0 else ease(float(w.grow), 0.4)
		if float(w.life) < 1.5:
			k *= maxf(0.0, float(w.life) / 1.5)
		var wob := sin(game.time * 30.0) * 0.08 * float(w.wob)
		var b: Basis = w.basis
		(w.node as MeshInstance3D).transform = Transform3D(b.scaled(Vector3.ONE * maxf(k, 0.01) * (1.0 + wob)), w.c)
		if float(w.life) <= 0.0:
			(w.node as Node).queue_free()
			continue
		keep.append(w)
	webs = keep
	_draw_threads()


func _draw_threads() -> void:
	_im.clear_surfaces()
	if shots.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_LINES)
	for sh: Dictionary in shots:
		var a: Vector3 = sh.from
		var b: Vector3 = sh.to
		var t: float = sh.t
		var tip := a.lerp(b, t) + Vector3(0, sin(t * PI) * 1.5 * s, 0)
		var prev := a
		for i in 8:
			var f := float(i + 1) / 8.0
			var q := a.lerp(tip, f) + Vector3(0, sin(f * PI) * 0.4 * s * t, 0)
			_im.surface_add_vertex(prev)
			_im.surface_add_vertex(q)
			prev = q
	_im.surface_end()


## Is het web (helemaal uitgevouwen) in de buurt van punt p, binnen marge m?
func _touch(w: Dictionary, p: Vector3, m: float) -> bool:
	if float(w.grow) < 0.6:
		return false
	var to: Vector3 = p - (w.c as Vector3)
	var nrm: Vector3 = w.n
	var dn := to.dot(nrm)
	if absf(dn) > m:
		return false
	var lateral := to - nrm * dn
	return lateral.length() < float(w.r) * 0.95


## Raakt de drone een web? Dan zit hij vast. Geeft true als dat gebeurde.
func drone_check(p: Vector3, cut := false) -> bool:
	for w: Dictionary in webs:
		if _touch(w, p, 0.3 * s):
			_remove(w, not cut, 100 if cut else 22)
			return true
	return false


## Projectiel-veegtest: kruist het stuk van a naar b een web? Doet schade, geeft true als geraakt.
func hit_segment(a: Vector3, b: Vector3, dmg: float) -> bool:
	for w: Dictionary in webs:
		if float(w.grow) < 0.6:
			continue
		var nrm: Vector3 = w.n
		var c: Vector3 = w.c
		var da := (a - c).dot(nrm)
		var db := (b - c).dot(nrm)
		if da * db > 0.0:
			continue
		var t := da / (da - db) if absf(da - db) > 0.00001 else 0.0
		var p := a.lerp(b, t)
		if p.distance_to(c) < float(w.r) * 0.95:
			damage(w, dmg, p)
			return true
	return false


## Explosie, schokgolf of rotormes: schade aan webben binnen straal r.
func blast(p: Vector3, r: float, dmg: float) -> void:
	for w: Dictionary in webs.duplicate():
		if float(w.grow) < 0.3:
			continue
		var c: Vector3 = w.c
		if p.distance_to(c) < r + float(w.r) * 0.8 and absf((p - c).dot(w.n as Vector3)) < r:
			damage(w, dmg, p)


func damage(w: Dictionary, dmg: float, p: Vector3) -> void:
	w.hp = float(w.hp) - dmg
	w.wob = 1.0
	game.spark(p, Color(1, 1, 1), 3)
	if float(w.hp) <= 0.0:
		_remove(w, false)
		game.combo.add_bonus(50)


func _remove(w: Dictionary, stuck: bool, fragments := 22) -> void:
	webs.erase(w)
	var c: Vector3 = w.c
	var r: float = w.r
	for k in fragments:
		var a := rng.randf() * TAU
		var p: Vector3 = c + (w.basis as Basis) * (Vector3(cos(a), sin(a), 0) * r * rng.randf())
		game.debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.6), rng.randf_range(-1, 1)) * (5.0 if fragments == 100 else 1.5) * s,
			t = 1.2, life = 1.2, col = Color(0.95, 0.95, 1.0), sz = 0.06 * s, g = 1.5})
	game.play_at("hit", c, 0.5 if stuck else 1.4, -4.0)
	if is_instance_valid(w.node):
		(w.node as Node).queue_free()
