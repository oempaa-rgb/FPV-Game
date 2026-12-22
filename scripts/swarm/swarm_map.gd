class_name SwarmMap
extends BandoMap
## Arena van de zwerm-survival: een micro-wereld zonder randen. Jij bent piepklein: kiezels zijn
## rotsen, grassprieten zijn torens, een paardenbloem is een wolkenkrabber. De grond gaat eindeloos
## door; decor wordt in blokken rond de drone gebouwd en verder weg weer opgeruimd.

const GROUND_SH := preload("res://shaders/swarm_ground.gdshader")
const CH := 50.0  # blokgrootte (whoop-eenheden)
const R := 3      # zoveel blokken rondom de drone

var ground: MeshInstance3D
var chunks := {}  # Vector2i -> Node3D
var _queue: Array[Vector2i] = []
var _center := Vector2i(999999, 999999)
var _smats := {}
var _meshes := {}
## Zitplekken voor krekels: halverwege een grasspriet (wereldpositie), per blok.
## Alien-korven (spawners): id -> {p (wereld), nodes, chunk}. Kapotte korven blijven kapot.
var hives := {}
var dead_hives := {}
var perches := {}  # Vector2i -> Array[Vector3]
## Visible nest mouths, cached in world coordinates with the streamed chunks.
var burrows: Dictionary = {}  # Vector2i -> Array[Vector3]
# Keep boss shield generator grass blades loaded until their phase ends.
var queen_perch_chunks: Dictionary = {}


func build_map() -> void:
	s = L.s
	# Onzichtbare, oneindige vloer
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	L.add_child(body)
	# Zichtbare grond die met de drone mee verhuist
	ground = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400) * s
	var gm := ShaderMaterial.new()
	gm.shader = GROUND_SH
	gm.set_shader_parameter("inv_scale", 1.0 / s)
	pm.material = gm
	ground.mesh = pm
	L.add_child(ground)
	# Startplek: een kleine steen als lanceerplatform met een gloeiende ring
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9 * s
	cyl.bottom_radius = 1.1 * s
	cyl.height = 0.12 * s
	cyl.material = _mat("pad", Color(0.5, 0.48, 0.45))
	pad.mesh = cyl
	pad.position = Vector3(0, 0.06 * s, 0)
	L.add_child(pad)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82 * s
	tm.outer_radius = 0.9 * s
	tm.material = _glow("pad_glow", Color(1.0, 0.5, 0.15), 3.0)
	ring.mesh = tm
	ring.position = Vector3(0, 0.13 * s, 0)
	L.add_child(ring)
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3 * s, 0))
	update(Vector3.ZERO)
	while not _queue.is_empty():
		_build_chunk(_queue.pop_front())


## Elke frame vanuit het spel: grond meeschuiven en blokken bij- of wegbouwen.
func update(p: Vector3) -> void:
	var step := 20.0 * s
	ground.position = Vector3(snappedf(p.x, step), 0, snappedf(p.z, step))
	var c := Vector2i(floori(p.x / (CH * s)), floori(p.z / (CH * s)))
	if c != _center:
		_center = c
		for k: Vector2i in chunks.keys():
			if not queen_perch_chunks.has(k) and (absi(k.x - c.x) > R + 1 or absi(k.y - c.y) > R + 1):
				(chunks[k] as Node3D).queue_free()
				chunks.erase(k)
				perches.erase(k)
				burrows.erase(k)
				for id: String in hives.keys():
					if hives[id].chunk == k:
						hives.erase(id)
		_queue.clear()
		var want: Array[Vector2i] = []
		for dx in range(-R, R + 1):
			for dz in range(-R, R + 1):
				var k := Vector2i(c.x + dx, c.y + dz)
				if not chunks.has(k):
					want.append(k)
		want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
		_queue = want
	# Maximaal twee blokken per frame bouwen (geen haperingen)
	for i in 2:
		if _queue.is_empty():
			break
		_build_chunk(_queue.pop_front())


func _build_chunk(k: Vector2i) -> void:
	if chunks.has(k):
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(k.x * 7919, k.y * 104729))
	var root := Node3D.new()
	root.position = Vector3(k.x * CH, 0, k.y * CH) * s
	L.add_child(root)
	chunks[k] = root
	var body := StaticBody3D.new()
	root.add_child(body)
	var start := k == Vector2i.ZERO or k == Vector2i(-1, -1) or k == Vector2i(-1, 0) or k == Vector2i(0, -1)
	var placed: Array = []
	var free_spot := func(rad: float) -> Vector3:
		for tries in 12:
			var p := Vector3(r.randf_range(rad, CH - rad), 0, r.randf_range(rad, CH - rad))
			var world := root.position / s + p
			if start and Vector2(world.x, world.z).length() < 14.0 + rad:
				continue
			var ok := true
			for q: Array in placed:
				if Vector2(p.x - q[0].x, p.z - q[0].z).length() < rad + float(q[1]):
					ok = false
					break
			if ok:
				placed.append([p, rad])
				return p
		return Vector3.INF
	# Kiezels (grote rotsen voor ons)
	for i in r.randi_range(1, 3):
		var rad := r.randf_range(2.0, 8.0)
		var p: Vector3 = free_spot.call(rad)
		if p == Vector3.INF:
			continue
		var v := r.randi_range(0, 4)
		var mi := MeshInstance3D.new()
		mi.mesh = _pebble(v)
		mi.position = (p + Vector3(0, -rad * 0.18, 0)) * s
		mi.rotation.y = r.randf() * TAU
		mi.scale = Vector3.ONE * rad * s
		mi.visibility_range_end = 260.0 * s
		root.add_child(mi)
		var pcs := CollisionShape3D.new()
		pcs.shape = (_meshes["pebble_shape%d" % v] as Shape3D)
		pcs.transform = mi.transform
		body.add_child(pcs)
	# Graspollen: torenhoge sprieten
	var grass_spots: Array[Vector3] = []
	for i in r.randi_range(1, 4):
		var p: Vector3 = free_spot.call(4.0)
		if p == Vector3.INF:
			continue
		_grass_tuft(root, body, p, r, k)
		grass_spots.append(p)
	# Klaverblad (een platform om onder door te vliegen of op te landen)
	if r.randf() < 0.3:
		var p: Vector3 = free_spot.call(5.0)
		if p != Vector3.INF:
			_clover(root, body, p, r)
	# Paardenbloem: een enorme toren met een pluizenbol
	if r.randf() < 0.12:
		var p: Vector3 = free_spot.call(4.0)
		if p != Vector3.INF:
			_dandelion(root, body, p, r)
	# Alien-korf: gloeiende kristallen (hier komt de zwerm vandaan)
	if r.randf() < 0.14 and not start:
		var p: Vector3 = free_spot.call(6.0)
		if p != Vector3.INF:
			_hive(root, body, p, r, k)
	# Dood blad op de grond
	if r.randf() < 0.35:
		var p: Vector3 = free_spot.call(5.0)
		if p != Vector3.INF:
			var leaf := MeshInstance3D.new()
			leaf.mesh = _leaf_mesh()
			leaf.position = (p + Vector3(0, 0.05, 0)) * s
			leaf.rotation = Vector3(r.randf_range(-0.05, 0.05), r.randf() * TAU, r.randf_range(-0.05, 0.05))
			leaf.scale = Vector3.ONE * r.randf_range(6.0, 10.0) * s
			leaf.visibility_range_end = 220.0 * s
			root.add_child(leaf)
	# A separate RNG preserves the original grass/rocks/leaf layout and grain pattern.
	_build_burrows(root, k, grass_spots, placed, start)
	# Korrels en steentjes (alleen beeld)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _grain_mesh()
	mm.instance_count = 45
	for i in 45:
		var gs := r.randf_range(0.12, 0.6)
		var gp := Vector3(r.randf_range(0, CH), gs * 0.2, r.randf_range(0, CH))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf() * TAU, r.randf())) * Basis.from_scale(Vector3(gs, gs * 0.7, gs * 0.9) * s), gp * s))
		mm.set_instance_color(i, Color(0.6, 0.5, 0.4).lerp(Color(0.85, 0.8, 0.7), r.randf()).darkened(r.randf() * 0.3))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _vc_mat()
	mmi.visibility_range_end = 120.0 * s
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


## One mouth near most grass tufts, plus scattered mouths in open soil.
func _build_burrows(root: Node3D, k: Vector2i, grass_spots: Array[Vector3], placed: Array, start: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(k.x * 12647 + 718, k.y * 37951 - 1103))
	var mouths: Array[Vector3] = []
	var targets: Array[Vector3] = grass_spots.duplicate()
	for i in r.randi_range(1, 2):
		targets.append(Vector3.INF)
	for tuft: Vector3 in targets:
		for attempt in 24:
			var radius := r.randf_range(0.85, 1.20)
			var extent := 1.85 * radius
			var p := Vector3.ZERO
			if tuft == Vector3.INF:
				p = Vector3(r.randf_range(extent, CH - extent), 0, r.randf_range(extent, CH - extent))
			else:
				var a := r.randf() * TAU
				p = tuft + Vector3(cos(a), 0, sin(a)) * r.randf_range(5.5, 8.5)
			if p.x < extent or p.z < extent or p.x > CH - extent or p.z > CH - extent:
				continue
			var world := root.position / s + p
			if start and Vector2(world.x, world.z).length() < 15.0 + extent:
				continue
			var free := true
			for q: Array in placed:
				if p.distance_to(q[0]) < extent + float(q[1]):
					free = false
					break
			if not free:
				continue
			placed.append([p, extent])
			var mi := MeshInstance3D.new()
			mi.name = "InsectBurrow"
			mi.mesh = _burrow_mesh(r.randi_range(0, 3))
			mi.position = p * s
			mi.rotation.y = r.randf() * TAU
			mi.scale = Vector3(radius, radius, radius * r.randf_range(0.88, 1.08)) * s
			mi.visibility_range_end = 145.0 * s
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			mouths.append(root.position + p * s)
			break
	burrows[k] = mouths


## A recessed-looking dark entrance surrounded by an irregular raised ring of earth.
## The infinite flight floor stays solid; this is a visual nest, not a drain/trap.
func _burrow_mesh(variant: int) -> ArrayMesh:
	var key := "burrow_%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var r := RandomNumberGenerator.new()
	r.seed = 22553 + variant * 1177
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_vc_mat())
	var rings: Array = []
	var colors: Array = []
	var radii := [0.0, 0.70, 0.94, 1.27, 1.80]
	var heights := [0.018, 0.025, 0.26, 0.14, 0.009]
	var palette := [Color(0.026, 0.018, 0.012), Color(0.07, 0.045, 0.028), Color(0.33, 0.19, 0.10), Color(0.44, 0.28, 0.15), Color(0.55, 0.39, 0.23)]
	const SIDES := 16
	var jitter: Array[float] = []
	for i in SIDES:
		jitter.append(r.randf_range(0.88, 1.12))
	for j in radii.size():
		var points: Array[Vector3] = []
		var cols: Array[Color] = []
		for i in SIDES:
			var angle := TAU * float(i) / float(SIDES)
			var rad := float(radii[j]) * jitter[i]
			var y := float(heights[j]) * (r.randf_range(0.65, 1.35) if j == 2 or j == 3 else 1.0)
			points.append(Vector3(cos(angle) * rad, y, sin(angle) * rad))
			cols.append((palette[j] as Color).darkened(r.randf_range(0.0, 0.20)))
		rings.append(points)
		colors.append(cols)
	# Clockwise triangles as seen from above (Godot's front face).
	for j in range(1, radii.size()):
		for i in SIDES:
			var next := (i + 1) % SIDES
			var tri := [[j-1,i], [j,i], [j,next], [j-1,i], [j,next], [j-1,next]] if j > 1 else [[0,i], [j,i], [j,next]]
			for v: Array in tri:
				st.set_color(colors[v[0]][v[1]])
				st.add_vertex(rings[v[0]][v[1]])
	st.generate_normals()
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


## Pick a real loaded hole close to the usual random spawn target. Distances are planar.
func burrow_near(origin: Vector3, preferred: Vector3, min_dist: float, max_dist: float) -> Vector3:
	var best := Vector3.INF
	var best_score := INF
	for k: Vector2i in burrows:
		for p: Vector3 in burrows[k]:
			var d := Vector2(p.x - origin.x, p.z - origin.z).length()
			if d < min_dist or d > max_dist:
				continue
			var score := Vector2(p.x - preferred.x, p.z - preferred.z).length_squared()
			if score < best_score:
				best_score = score
				best = p
	return best


func _grass_tuft(root: Node3D, body: StaticBody3D, p: Vector3, r: RandomNumberGenerator, ck: Vector2i) -> void:
	var n := r.randi_range(4, 9)
	var base_h := r.randf_range(14.0, 34.0)
	for i in n:
		var a := r.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.0, 2.2)
		var h := base_h * r.randf_range(0.6, 1.15)
		var w := r.randf_range(0.7, 1.3)
		var yaw := r.randf() * TAU
		var mi := MeshInstance3D.new()
		var bv := r.randi_range(0, 2)
		mi.mesh = _blade(bv)
		mi.position = (p + off) * s
		mi.rotation = Vector3(0, yaw, 0)
		mi.scale = Vector3(w, h, h) * s
		mi.visibility_range_end = 300.0 * s
		root.add_child(mi)
		# Een zitplek voor een krekel op ongeveer 60% van de hoogte: een punt óp het blad, met de
		# richting van het blad (omhoog langs de spriet) en de kant waar hij tegenaan hangt.
		if i < 3:
			var t := r.randf_range(0.5, 0.68)
			var yb := Basis(Vector3.UP, yaw)
			var bk := 1.0 + bv * 0.3
			var loc := yb * Vector3(0, t * h, _bend(t) * bk * h)
			var tan := (yb * Vector3(0, 1.0, 0.7 * t * bk)).normalized()
			var nrm := (yb * Vector3(0, -0.7 * t * bk, 1.0)).normalized() * (1.0 if i % 2 == 0 else -1.0)
			if not perches.has(ck):
				perches[ck] = []
			(perches[ck] as Array).append({p = root.position + (p + off) * s + loc * s, n = nrm, t = tan})
		# Botsing: twee schuine plankjes langs de onderste en middelste stukken van de spriet
		for seg in 2:
			var t0 := seg * 0.33
			var t1 := t0 + 0.33
			var c0 := Vector3(0, t0, _bend(t0)) * Vector3(w, h, h)
			var c1 := Vector3(0, t1, _bend(t1)) * Vector3(w, h, h)
			var mid := (c0 + c1) * 0.5
			var d := c1 - c0
			var bs := BoxShape3D.new()
			bs.size = Vector3(w * (1.0 - t0) * 0.9, d.length(), 0.25) * s
			var cs := CollisionShape3D.new()
			cs.shape = bs
			var tilt := atan2(d.z, d.y)
			cs.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt), (p + off) * s + Basis(Vector3.UP, yaw) * mid * s)
			body.add_child(cs)


static func _bend(t: float) -> float:
	return t * t * 0.35


func _clover(root: Node3D, body: StaticBody3D, p: Vector3, r: RandomNumberGenerator) -> void:
	var h := r.randf_range(6.0, 13.0)
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18 * s
	cm.bottom_radius = 0.25 * s
	cm.height = h * s
	cm.material = _mat("stem", Color(0.3, 0.55, 0.18))
	stem.mesh = cm
	stem.position = (p + Vector3(0, h * 0.5, 0)) * s
	root.add_child(stem)
	var scs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.25 * s
	cyl.height = h * s
	scs.shape = cyl
	scs.position = stem.position
	body.add_child(scs)
	var yaw := r.randf() * TAU
	for k in 3:
		var a := yaw + k * TAU / 3.0
		var lp := p + Vector3(cos(a) * 2.2, h + 0.1, sin(a) * 2.2)
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 16
		sm.rings = 6
		sm.material = _mat("clover", Color(0.22, 0.5, 0.16))
		leaf.mesh = sm
		leaf.position = lp * s
		leaf.rotation = Vector3(0, -a, r.randf_range(-0.12, 0.12))
		leaf.scale = Vector3(4.6, 0.12, 3.6) * s
		root.add_child(leaf)
		# Lichte streep op het blad
		var mark := MeshInstance3D.new()
		var mk := SphereMesh.new()
		mk.radius = 0.5
		mk.height = 1.0
		mk.radial_segments = 12
		mk.rings = 4
		mk.material = _mat("clover_mark", Color(0.55, 0.75, 0.45))
		mark.mesh = mk
		mark.position = (lp + Vector3(0, 0.05, 0)) * s
		mark.rotation = leaf.rotation
		mark.scale = Vector3(2.4, 0.06, 1.6) * s
		root.add_child(mark)
		var lcs := CollisionShape3D.new()
		var lc := CylinderShape3D.new()
		lc.radius = 1.9 * s
		lc.height = 0.25 * s
		lcs.shape = lc
		lcs.position = lp * s
		body.add_child(lcs)


func _dandelion(root: Node3D, body: StaticBody3D, p: Vector3, r: RandomNumberGenerator) -> void:
	var h := r.randf_range(28.0, 42.0)
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3 * s
	cm.bottom_radius = 0.45 * s
	cm.height = h * s
	cm.radial_segments = 10
	cm.material = _mat("dstem", Color(0.42, 0.55, 0.25))
	stem.mesh = cm
	stem.position = (p + Vector3(0, h * 0.5, 0)) * s
	root.add_child(stem)
	var scs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45 * s
	cyl.height = h * s
	scs.shape = cyl
	scs.position = stem.position
	body.add_child(scs)
	# Pluizenbol: honderden sprietjes met gloeiende puntjes
	var top := p + Vector3(0, h, 0)
	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.9 * s
	cs.height = 1.8 * s
	cs.material = _mat("dcore", Color(0.55, 0.45, 0.3))
	core.mesh = cs
	core.position = top * s
	root.add_child(core)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _seed_mesh()
	mm.instance_count = 160
	for i in 160:
		var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1)).normalized()
		var q := Quaternion(Vector3.UP, dir)
		mm.set_instance_transform(i, Transform3D(Basis(q) * Basis.from_scale(Vector3.ONE * s * 4.5), top * s))
		mm.set_instance_color(i, Color(0.95, 0.95, 0.9))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _seed_mat()
	root.add_child(mmi)
	var bcs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.4 * s
	bcs.shape = sph
	bcs.position = top * s
	body.add_child(bcs)


func _hive(root: Node3D, body: StaticBody3D, p: Vector3, r: RandomNumberGenerator, ck: Vector2i) -> void:
	var world := root.position + p * s
	var id := "%d_%d" % [roundi(world.x / s), roundi(world.z / s)]
	var dead := dead_hives.has(id)
	var nodes: Array = []
	# Korfheuvel van donkere was met gaten en gloeiende kristallen eromheen
	var mound := MeshInstance3D.new()
	mound.mesh = _pebble(4)
	mound.material_override = _mat("hive", Color(0.16, 0.1, 0.14))
	mound.position = (p + Vector3(0, -1.0, 0)) * s
	mound.scale = Vector3(5.0, 7.0, 5.0) * s
	root.add_child(mound)
	var mcs := CollisionShape3D.new()
	mcs.shape = _meshes["pebble_shape4"]
	mcs.transform = mound.transform
	body.add_child(mcs)
	var col: Color = [Color(0.7, 0.3, 1.0), Color(0.2, 1.0, 0.8), Color(1.0, 0.3, 0.6)][r.randi_range(0, 2)]
	if dead:
		# Kapotgeschoten: alleen de lege heuvel blijft
		mound.material_override = _mat("hive_dead", Color(0.08, 0.06, 0.06))
		return
	for k in r.randi_range(5, 9):
		var a := r.randf() * TAU
		var d := r.randf_range(2.0, 6.0)
		var h := r.randf_range(3.0, 14.0)
		var cp := p + Vector3(cos(a) * d, 0, sin(a) * d)
		var cr := MeshInstance3D.new()
		var pr := CylinderMesh.new()
		pr.top_radius = 0.0
		pr.bottom_radius = 0.5
		pr.height = 1.0
		pr.radial_segments = 6
		pr.rings = 1
		pr.material = _glow("crystal%s" % col.to_html(), col, 2.2)
		cr.mesh = pr
		cr.position = (cp + Vector3(0, h * 0.45, 0)) * s
		cr.rotation = Vector3(r.randf_range(-0.35, 0.35), r.randf() * TAU, r.randf_range(-0.35, 0.35))
		cr.scale = Vector3(h * 0.18, h, h * 0.18) * s
		root.add_child(cr)
		var ccs := CollisionShape3D.new()
		var cc := CylinderShape3D.new()
		cc.radius = h * 0.07 * s
		cc.height = h * 0.8 * s
		ccs.shape = cc
		ccs.transform = Transform3D(cr.basis.orthonormalized(), cr.position)
		body.add_child(ccs)
		nodes.append(cr)
		nodes.append(ccs)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 2.5
	l.omni_range = 18.0 * s
	l.position = (p + Vector3(0, 5.0, 0)) * s
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 120.0 * s
	root.add_child(l)
	nodes.append(l)
	hives[id] = {p = world, nodes = nodes, chunk = ck, mound = mound, light = l}


## Korf kapot: kristallen en licht weg, heuvel zwart. Blijft zo als het blok opnieuw gebouwd wordt.
func kill_hive(id: String) -> void:
	dead_hives[id] = true
	if not hives.has(id):
		return
	var h: Dictionary = hives[id]
	for n in h.nodes:
		if is_instance_valid(n):
			(n as Node).queue_free()
	if is_instance_valid(h.mound):
		(h.mound as MeshInstance3D).material_override = _mat("hive_dead", Color(0.08, 0.06, 0.06))
	hives.erase(id)


# ------------------------------------------------------------------ meshes / materialen

func _mat(key: String, c: Color) -> StandardMaterial3D:
	if not _smats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.75
		_smats[key] = m
	return _smats[key]


func _glow(key: String, c: Color, e: float) -> StandardMaterial3D:
	if not _smats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e
		m.roughness = 0.2
		_smats[key] = m
	return _smats[key]


func _vc_mat() -> StandardMaterial3D:
	if not _smats.has("vc"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.85
		_smats["vc"] = m
	return _smats["vc"]


## Kiezel: verbogen bol met kleurvlekjes. Mesh + botsvorm worden één keer per variant gemaakt.
func _pebble(v: int) -> ArrayMesh:
	var key := "pebble%d" % v
	if _meshes.has(key):
		return _meshes[key]
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 20
	sm.rings = 12
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var nz := FastNoiseLite.new()
	nz.seed = 50 + v
	nz.frequency = 1.6
	var base: Color = [Color(0.55, 0.52, 0.48), Color(0.62, 0.55, 0.45), Color(0.45, 0.43, 0.42), Color(0.7, 0.64, 0.55), Color(0.4, 0.36, 0.33)][v]
	var flat: float = [0.55, 0.7, 0.5, 0.62, 0.85][v]
	for i in verts.size():
		var p := verts[i]
		var d := 1.0 + nz.get_noise_3dv(p * 2.0) * 0.18
		verts[i] = Vector3(p.x * d * (1.0 + v * 0.06), p.y * d * flat, p.z * d)
		var spot := nz.get_noise_3dv(p * 9.0)
		cols[i] = base.darkened(0.15 + spot * 0.25).lerp(Color(0.85, 0.82, 0.75), clampf(-spot, 0.0, 1.0) * 0.4)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(m, 0)
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, _vc_mat())
	_meshes[key] = out
	_meshes["pebble_shape%d" % v] = out.create_convex_shape(true, true)
	return out


## Grasspriet: platte, taps toelopende strook die naar achteren buigt (hoogte 1).
func _blade(v: int) -> ArrayMesh:
	var key := "blade%d" % v
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var dark := Color(0.16, 0.32, 0.1)
	var light: Color = [Color(0.55, 0.78, 0.3), Color(0.68, 0.8, 0.32), Color(0.45, 0.7, 0.28)][v]
	var pts: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var w := 0.5 * (1.0 - t) * (1.0 - t * 0.2) + 0.01
		var z := _bend(t) * (1.0 + v * 0.3)
		var c := dark.lerp(light, pow(t, 0.7))
		pts.append([Vector3(-w, t, z), Vector3(0, t, z - 0.02 * (1.0 - t)), Vector3(w, t, z), c])
	for i in segs:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		for side in 2:
			var a0: Vector3 = a[side]
			var a1: Vector3 = a[side + 1]
			var b0: Vector3 = b[side]
			var b1: Vector3 = b[side + 1]
			for q: Array in [[a0, a[3]], [b0, b[3]], [a1, a[3]], [a1, a[3]], [b0, b[3]], [b1, b[3]]]:
				st.set_color(q[1])
				st.add_vertex(q[0])
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.6
	mat.backlight_enabled = true
	mat.backlight = Color(0.3, 0.45, 0.1)
	m.surface_set_material(0, mat)
	_meshes[key] = m
	return m


func _leaf_mesh() -> Mesh:
	if not _meshes.has("leaf"):
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 0.04
		sm.radial_segments = 14
		sm.rings = 4
		sm.material = _mat("deadleaf", Color(0.55, 0.32, 0.14))
		_meshes["leaf"] = sm
	return _meshes["leaf"]


func _grain_mesh() -> Mesh:
	if not _meshes.has("grain"):
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 6
		sm.rings = 3
		_meshes["grain"] = sm
	return _meshes["grain"]


func _seed_mesh() -> Mesh:
	if not _meshes.has("seed"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Steeltje (dun driehoekig prisma) + vlokje aan het eind
		var w := 0.012
		for k in 3:
			var a0 := k * TAU / 3.0
			var a1 := (k + 1) * TAU / 3.0
			var p0 := Vector3(cos(a0) * w, 0, sin(a0) * w)
			var p1 := Vector3(cos(a1) * w, 0, sin(a1) * w)
			for v in [p0, p1, p0 + Vector3.UP * 0.6, p1, p1 + Vector3.UP * 0.6, p0 + Vector3.UP * 0.6]:
				st.set_color(Color(0.9, 0.9, 0.85, 1.0))
				st.add_vertex(v)
		for k in 6:
			var a := k * TAU / 6.0
			var tip := Vector3(cos(a) * 0.12, 0.72, sin(a) * 0.12)
			for v in [Vector3(0, 0.6, 0), tip, Vector3(cos(a + 0.4) * 0.1, 0.7, sin(a + 0.4) * 0.1)]:
				st.set_color(Color(1.0, 1.0, 1.0, 0.8))
				st.add_vertex(v)
		st.generate_normals()
		_meshes["seed"] = st.commit()
	return _meshes["seed"]


func _seed_mat() -> StandardMaterial3D:
	if not _smats.has("seed"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.emission_enabled = true
		m.emission = Color(0.9, 0.9, 0.8)
		m.emission_energy_multiplier = 0.4
		_smats["seed"] = m
	return _smats["seed"]


## Een vrije zitplek op een grasspriet tussen rmin en rmax van p: {p, n (weg van het blad),
## t (omhoog langs het blad)}, of leeg als er geen is.
func perch_near(p: Vector3, rmin: float, rmax: float, rng: RandomNumberGenerator, taken: Array) -> Dictionary:
	var opts: Array = []
	for k: Vector2i in perches:
		for pd: Dictionary in perches[k]:
			var q: Vector3 = pd.p
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < rmin or d > rmax:
				continue
			var free := true
			for t: Vector3 in taken:
				if t.distance_squared_to(q) < 1.0 * s * s:
					free = false
					break
			if free:
				opts.append(pd)
	if opts.is_empty():
		return {}
	return opts[rng.randi() % opts.size()]
