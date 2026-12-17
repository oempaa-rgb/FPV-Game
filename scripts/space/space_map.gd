class_name SpaceMap
extends BandoMap
## Het Sterrenfort: een ruimtestation zo groot als een kleine maan. Je vliegt er helemaal omheen;
## de zwaartekracht trekt naar het midden van de bol, dus "omlaag" is overal de romp.
##
## Op de romp: panelen, groeven met lichtjes, torens met knipperlichten, een geul (trench) die
## helemaal rond loopt en een grote lenskrater. De drone start op de "noordpool" (y = 0).

const HULL_SH := preload("res://shaders/station_hull.gdshader")
const RADIUS := 140.0
const TRENCH_HALF := 5.0
const TRENCH_WALL := 6.0

var R := 140.0
var C := Vector3.ZERO
var trench_n := Vector3.RIGHT
var crater_dir := Vector3.UP
var crater_ang := 0.2
var hull: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _body: StaticBody3D
## Plekken waar geschutskoepels kunnen opduiken worden willekeurig gekozen; torens vermijden we.
var towers: Array = []  # [richting, straal]


func build_map() -> void:
	s = L.s
	R = RADIUS * s
	C = Vector3(0, -R, 0)
	_rng.seed = 4242
	# De geul loopt rond, 18 eenheden naast de startplek
	var a := asin(18.0 / RADIUS)
	trench_n = Vector3(cos(a), sin(a), 0).normalized()
	crater_dir = Vector3(0.55, 0.45, -0.7).normalized()
	crater_ang = 30.0 / RADIUS
	_body = StaticBody3D.new()
	L.add_child(_body)
	_hull()
	_gravity()
	_trench()
	_towers_and_greebles()
	_crater()
	_pad()
	var decor := SpaceDecor.new()
	decor.name = "Decor"
	decor.setup(self)
	L.add_child(decor)
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3 * s, 0))


func alt(p: Vector3) -> float:
	return (p - C).length() - R


func up_at(p: Vector3) -> Vector3:
	var d := p - C
	return d / maxf(d.length(), 0.0001)


## Basis op de romp: Y = omhoog (weg van het midden), willekeurige draai om Y.
func surface_basis(dir: Vector3, yaw: float = 0.0) -> Basis:
	var u := dir.normalized()
	var ax := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(ax, u, ax.cross(u)) * Basis(Vector3.UP, yaw)


func _hull() -> void:
	hull = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R
	sm.height = R * 2.0
	sm.radial_segments = 256
	sm.rings = 128
	var m := ShaderMaterial.new()
	m.shader = HULL_SH
	m.set_shader_parameter("inv_s", 1.0 / s)
	m.set_shader_parameter("trench_n", trench_n)
	m.set_shader_parameter("trench_half", TRENCH_HALF)
	m.set_shader_parameter("crater_dir", crater_dir)
	m.set_shader_parameter("crater_ang", crater_ang)
	sm.material = m
	hull.mesh = sm
	hull.position = C
	L.add_child(hull)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = R
	cs.shape = sh
	cs.position = C
	_body.add_child(cs)


## Zwaartekracht naar het midden van de bol (Area3D met puntzwaartekracht).
func _gravity() -> void:
	var area := Area3D.new()
	area.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	area.gravity_point = true
	area.gravity_point_center = Vector3.ZERO
	area.gravity_point_unit_distance = 0.0
	area.gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	area.monitoring = true
	area.monitorable = false
	area.position = C
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = R * 6.0
	cs.shape = sh
	area.add_child(cs)
	L.add_child(area)


## Een doos op de romp: richting (vanaf het midden), afmetingen, draai om de lokale as.
func _box_xf(dir: Vector3, size: Vector3, yaw: float, lift: float = 0.0) -> Transform3D:
	var b := surface_basis(dir, yaw)
	return Transform3D(b.scaled(size), C + dir.normalized() * (R + size.y * 0.5 - 0.3 * s + lift))


func _collide(xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	_body.add_child(cs)


func _mm(mesh: Mesh, xfs: Array, cols: Array, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	L.add_child(mi)


func _hull_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.55
	m.roughness = 0.55
	return m


func _light_mat(c: Color, e: float, blink: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\nuniform vec3 col;\nuniform float e;\nuniform bool blink;\nvoid fragment() {\n\tfloat k = 1.0;\n\tif (blink) { k = step(0.55, fract(TIME * 0.6 + COLOR.r * 7.0)) * 0.9 + 0.1; }\n\tALBEDO = col * e * k;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("e", e)
	m.set_shader_parameter("blink", blink)
	return m


## De geul: twee muren die over de hele bol rondlopen, met lichtjes en buizen aan de binnenkant.
func _trench() -> void:
	var t1 := trench_n.cross(Vector3.UP).normalized()
	if t1.length() < 0.1:
		t1 = trench_n.cross(Vector3.FORWARD).normalized()
	var t2 := trench_n.cross(t1).normalized()
	var seg := 4.0 * s
	var n := int(TAU * R / seg)
	var wall: Array = []
	var wall_c: Array = []
	var bits: Array = []
	var bits_c: Array = []
	var lights: Array = []
	var box := BoxMesh.new()
	for i in n:
		var ang := TAU * i / n
		var dir := (t1 * cos(ang) + t2 * sin(ang)).normalized()
		var tang := (-t1 * sin(ang) + t2 * cos(ang)).normalized()
		for side: float in [-1.0, 1.0]:
			var off := trench_n * side * (TRENCH_HALF + 0.8) * s
			var h := TRENCH_WALL * s * (1.0 if i % 9 != 0 else 1.35)
			var size := Vector3(1.6 * s, h, seg * 1.02)
			var b := Basis(trench_n, dir, tang).orthonormalized()
			var pos := C + dir * (R + h * 0.5 - 0.3 * s) + off
			var xf := Transform3D(b.scaled(size), pos)
			wall.append(xf)
			var g := 0.2 + _rng.randf() * 0.1
			wall_c.append(Color(g, g, g * 1.05))
			_collide(xf, size)
			# Buizen en kastjes aan de binnenkant
			if _rng.randf() < 0.7:
				var bs := Vector3(0.5, _rng.randf_range(0.4, 1.6), _rng.randf_range(0.8, 3.0)) * s
				var bpos := C + dir * (R + _rng.randf_range(0.8, h / s - 1.0) * s) + trench_n * side * (TRENCH_HALF - 0.05) * s
				bits.append(Transform3D(b.scaled(bs), bpos))
				var bg := 0.12 + _rng.randf() * 0.14
				bits_c.append(Color(bg, bg, bg))
			# Lichtjes op de muur
			if i % 3 == 0:
				var lpos := C + dir * (R + h * 0.75) + trench_n * side * (TRENCH_HALF - 0.02) * s
				lights.append(Transform3D(b.scaled(Vector3(0.1, 0.25, 0.7) * s), lpos))
	_mm(box, wall, wall_c, _hull_mat())
	_mm(box, bits, bits_c, _hull_mat())
	_mm(box, lights, [], _light_mat(Color(1.0, 0.6, 0.25), 3.0, false))


## Torens met knipperlichten en duizenden kleine blokjes op de romp.
func _towers_and_greebles() -> void:
	var box := BoxMesh.new()
	var tow: Array = []
	var tow_c: Array = []
	var gre: Array = []
	var gre_c: Array = []
	var tips: Array = []
	var tips_c: Array = []
	var wins: Array = []
	var up0 := Vector3.UP
	for i in 5200:
		var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		if dir.angle_to(up0) * RADIUS < 9.0:
			continue
		if absf(dir.dot(trench_n)) * RADIUS < TRENCH_HALF + 2.5:
			continue
		if dir.angle_to(crater_dir) < crater_ang * 1.05:
			continue
		var size := Vector3(_rng.randf_range(0.8, 4.5), _rng.randf_range(0.2, 1.6), _rng.randf_range(0.8, 4.5)) * s
		if _rng.randf() < 0.1:
			size.y *= 2.2
		gre.append(_box_xf(dir, size, _rng.randf() * TAU))
		var g := 0.28 + _rng.randf() * 0.2
		gre_c.append(Color(g, g, g * 1.04))
	for i in 170:
		var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		if dir.angle_to(up0) * RADIUS < 16.0:
			continue
		if absf(dir.dot(trench_n)) * RADIUS < TRENCH_HALF + 5.0:
			continue
		if dir.angle_to(crater_dir) < crater_ang * 1.15:
			continue
		var w := _rng.randf_range(2.0, 4.5) * s
		var h := _rng.randf_range(4.0, 15.0) * s
		var yaw := _rng.randf() * TAU
		var size := Vector3(w, h, w * _rng.randf_range(0.8, 1.6))
		var xf := _box_xf(dir, size, yaw)
		tow.append(xf)
		var g := 0.3 + _rng.randf() * 0.12
		tow_c.append(Color(g, g, g * 1.05))
		_collide(xf, size)
		towers.append([dir, w])
		# Dak-opbouw en antenne met rood knipperlicht
		var b := surface_basis(dir, yaw)
		var roof := C + dir * (R + h - 0.3 * s)
		gre.append(Transform3D(b.scaled(Vector3(w * 0.6, 0.8 * s, w * 0.5)), roof + dir * 0.4 * s))
		gre_c.append(Color(0.25, 0.25, 0.27))
		gre.append(Transform3D(b.scaled(Vector3(0.12, 3.0, 0.12) * s), roof + dir * 1.5 * s))
		gre_c.append(Color(0.5, 0.5, 0.52))
		tips.append(Transform3D(b.scaled(Vector3.ONE * 0.35 * s), roof + dir * 3.1 * s))
		tips_c.append(Color(_rng.randf(), 0, 0))
		# Raamstroken
		var rows := int(h / (1.4 * s))
		for r in rows:
			if _rng.randf() < 0.35:
				continue
			var y := R - 0.3 * s + (r + 0.6) * 1.4 * s
			for side: float in [-1.0, 1.0]:
				wins.append(Transform3D(b.scaled(Vector3(w * 0.8, 0.22 * s, 0.05 * s)), C + dir * y + b.z * side * size.z * 0.51))
	_mm(box, gre, gre_c, _hull_mat())
	_mm(box, tow, tow_c, _hull_mat())
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 6
	sph.rings = 3
	_mm(sph, tips, tips_c, _light_mat(Color(1.0, 0.12, 0.08), 5.0, true))
	_mm(box, wins, [], _light_mat(Color(1.0, 0.88, 0.6), 2.2, false))


## De lenskrater: ringen die precies op de bolling liggen en een gloeiende kern met spijlen.
func _crater() -> void:
	var rad := crater_ang * R
	var b := surface_basis(crater_dir)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.3, 0.3, 0.33)
	ring_mat.metallic = 0.6
	ring_mat.roughness = 0.45
	for k in 4:
		var r := rad * (1.0 - k * 0.24)
		var torus := TorusMesh.new()
		torus.inner_radius = r - (1.2 if k == 0 else 0.5) * s
		torus.outer_radius = r + (1.2 if k == 0 else 0.5) * s
		torus.rings = 96
		torus.ring_segments = 8
		torus.material = ring_mat
		var mi := MeshInstance3D.new()
		mi.mesh = torus
		# Hoogte zo dat de ring op de bolle romp rust
		var a := (1.0 if k == 0 else 0.4) * s - r * r / (2.0 * R)
		mi.transform = Transform3D(b, C + crater_dir * (R + a))
		L.add_child(mi)
	# Kern: een gloeiende bol met spijlen eromheen
	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 2.2 * s
	cs.height = 4.4 * s
	cs.material = _light_mat(Color(1.0, 0.25, 0.12), 4.0, false)
	core.mesh = cs
	core.position = C + crater_dir * (R + 0.8 * s)
	L.add_child(core)
	var spike := CylinderMesh.new()
	spike.top_radius = 0.05 * s
	spike.bottom_radius = 0.45 * s
	spike.height = 9.0 * s
	spike.material = ring_mat
	for k in 8:
		var a := TAU * k / 8.0
		var outward := (b.x * cos(a) + b.z * sin(a))
		var base := C + crater_dir * R + outward * 5.0 * s
		var top := C + crater_dir * (R + 6.0 * s) + outward * 1.0 * s
		var mi := MeshInstance3D.new()
		mi.mesh = spike
		var d := (top - base).normalized()
		var bb := Basis(Quaternion(Vector3.UP, d))
		mi.transform = Transform3D(bb, (base + top) * 0.5)
		L.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.3, 0.15)
	light.omni_range = 26.0 * s
	light.light_energy = 3.0
	light.position = C + crater_dir * (R + 4.0 * s)
	L.add_child(light)
	var col := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 2.4 * s
	col.shape = sh
	col.position = core.position
	_body.add_child(col)


## Lanceerplatform op de noordpool.
func _pad() -> void:
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.4 * s
	cyl.bottom_radius = 2.6 * s
	cyl.height = 0.3 * s
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.22, 0.23, 0.26)
	pm.metallic = 0.6
	cyl.material = pm
	pad.mesh = cyl
	pad.position = Vector3(0, 0.0, 0)
	L.add_child(pad)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.0 * s
	tm.outer_radius = 2.15 * s
	tm.material = _light_mat(Color(1.0, 0.55, 0.15), 3.0, false)
	ring.mesh = tm
	ring.position = Vector3(0, 0.16 * s, 0)
	L.add_child(ring)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var l := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.12, 1.2) * s
		bm.material = _light_mat(Color(1.0, 0.85, 0.4), 2.5, true)
		l.mesh = bm
		l.position = Vector3(cos(a), 0.0, sin(a)) * 3.2 * s + Vector3(0, 0.1 * s, 0)
		l.rotation.y = -a
		L.add_child(l)


func update(_p: Vector3) -> void:
	pass
