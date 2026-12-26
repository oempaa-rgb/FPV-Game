class_name SBPlanetMap
extends SpaceMap
## Calder's World: het oppervlak van de planeet voor campagne 2 ("Ground War").
##
## Een stuk land van ongeveer 900 bij 900 meter met heuvels, een diepe kloof die er dwars
## doorheen slingert (met een weg op de bodem), bossen, rotsblokken en aan de randen bergen.
## Overal staan geheime Dominion-basissen:
##   post       afluisterpost in het noordwestelijke bos (antenne, bunker, zoeklichten)
##   halo       radarstation "Halo" in het noordoosten (draaiende schotels)
##   kessel     brandstofdepot "Kessel" in het oosten (grote tanks)
##   camp       kolonistenkamp in het zuidwesten (koepels, wachttorens)
##   iron_root  hoofdbasis "Iron Root" in het noorden, met een hangar in de berg
##   lz         onze eigen landingsplaats (Ember-voorpost) in het zuiden: hier start je
##
## Omhoog is hier gewoon +Y; alt() is de hoogte boven het terrein onder je.

const HALF := 520.0
const STEP := 5.0
const MOUNT_FROM := 430.0
const CANYON := [Vector2(-560, 200), Vector2(-330, 170), Vector2(-200, 90), Vector2(-90, 110), Vector2(20, 40),
	Vector2(140, 60), Vector2(250, -10), Vector2(360, 30), Vector2(560, 0)]
const CANYON_FLOOR := -22.0
const C_HALF := 4.0
## Basissen: middelpunt (x, z) en straal van het vlakke stuk.
const SITES := {
	"lz": [Vector2(0, 340), 26.0],
	"post": [Vector2(-230, -170), 32.0],
	"halo": [Vector2(230, -190), 40.0],
	"kessel": [Vector2(300, 200), 40.0],
	"camp": [Vector2(-320, 300), 34.0],
	"iron_root": [Vector2(0, -385), 50.0],
	"cave": [Vector2(60, -150), 30.0],
}
## Losse punten voor verkenning en route (x, z, hoogte boven het terrein).
const POINTS := {
	"forest_edge": Vector3(-150, -55, 8),
	"ridge": Vector3(95, -45, 14),
	"halo_w": Vector3(165, -175, 14),
	"halo_n": Vector3(250, -265, 16),
	"cave_mouth": Vector3(60, -132, 4),
	"cave_core": Vector3(60, -165, 0),
}

var N := 0
var heights := PackedFloat32Array()
## Hoogte van elke basis (vlak gemaakt).
var site_h := {}
## Belangrijke plekken in wereldcoördinaten (antenne, schotels, tanks, landingsplaats…).
var spots := {}
## Zoeklichten: {base, pivot, beam, spot, yaw0, amp, speed, phase, pitch, range, cone, lock}
var lights: Array = []
## Dingen die draaien (radarschotels) of knipperen.
var spinners: Array = []  # [Node3D, snelheid]
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _mat_cache := {}
var _t := 0.0
var tree_count := 0
## Tunnelcomplex van deze missie (mijn of de diepte onder Iron Root), of null.
var tunnels: SBTunnels = null
## Zit de drone in de tunnels? Dan is "de grond" de tunnelvloer (voor hoogte en geschut).
var under := false
## Hoogte van de drone (in de tunnels): de vloer is die van de cel op die hoogte, niet de bovenste.
var under_y := 0.0


func build_map() -> void:
	s = L.s
	R = 1.0e9  # niet gebruikt (geen bol), maar wel groot
	C = Vector3(0, -R, 0)
	_rng.seed = 7311
	_noise.seed = 91
	_noise.frequency = 0.0042
	_noise.fractal_octaves = 4
	_noise2.seed = 17
	_noise2.frequency = 0.012
	_forest.seed = 5
	_forest.frequency = 0.006
	_body = StaticBody3D.new()
	L.add_child(_body)
	# Eerst de hoogte van de basissen (ruw terrein op het middelpunt), daarna het hele raster
	for k: String in SITES:
		var c: Vector2 = SITES[k][0]
		site_h[k] = maxf(_h_raw(c.x, c.y, false), 3.0)
	_terrain()
	_forest_and_rocks()
	_lz()
	_listening_post()
	_halo()
	_kessel()
	_camp()
	_cave()
	_iron_root()
	var mid := String(L.def.get("sb_id", ""))
	if mid != "":
		match String(SBStory.mission(mid).get("tunnels", "")):
			"mine":
				_mine()
			"depths":
				_depths()
	var lz: Vector3 = spots.lz
	L.spawn_transform = Transform3D(Basis.IDENTITY, lz + Vector3(0, 0.35 * s, 0))


# ================================================================== hoogte

func alt(p: Vector3) -> float:
	return p.y - height(p.x, p.z)


func up_at(_p: Vector3) -> Vector3:
	return Vector3.UP


func surface_basis(_dir: Vector3, yaw: float = 0.0) -> Basis:
	return Basis(Vector3.UP, yaw)


## Terreinhoogte op (x, z), bilineair uit het raster.
func height(x: float, z: float) -> float:
	if N == 0:
		return 0.0
	if under and tunnels != null:
		return tunnels.floor_at(Vector3(x, under_y, z))
	var fx := clampf((x / s + HALF) / STEP, 0.0, N - 1.001)
	var fz := clampf((z / s + HALF) / STEP, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * N + ix]
	var h10 := heights[iz * N + ix + 1]
	var h01 := heights[(iz + 1) * N + ix]
	var h11 := heights[(iz + 1) * N + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz) * s


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


## Punt boven het terrein (x, z in meters, h boven de grond).
func above(x: float, z: float, h: float) -> Vector3:
	return Vector3(x * s, height(x * s, z * s) + h * s, z * s)


func canyon_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for i in CANYON.size() - 1:
		var a: Vector2 = CANYON[i]
		var b: Vector2 = CANYON[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func _h_raw(x: float, z: float, flatten := true) -> float:
	var h := _noise.get_noise_2d(x, z) * 16.0 + _noise2.get_noise_2d(x, z) * 3.5 + 7.0
	# Bergen langs de rand
	var r := maxf(absf(x), absf(z))
	var m := smoothstep(MOUNT_FROM - 60.0, HALF, r)
	h += m * (95.0 + absf(_noise2.get_noise_2d(x * 0.5, z * 0.5)) * 60.0)
	# De kloof: steile wanden, vlakke bodem met een weg
	var dc := canyon_dist(x, z)
	var wall := smoothstep(9.0, 30.0, dc)
	wall = pow(wall, 0.55)
	var floor_h := CANYON_FLOOR + _noise2.get_noise_2d(x * 2.0, z * 2.0) * 1.2 + smoothstep(4.0, 9.0, dc) * 2.0
	h = lerpf(floor_h, h, wall)
	if flatten:
		for k: String in SITES:
			var c: Vector2 = SITES[k][0]
			var sr: float = SITES[k][1]
			var d := Vector2(x, z).distance_to(c)
			var f := 1.0 - smoothstep(sr, sr + 30.0, d)
			if f > 0.0:
				h = lerpf(h, float(site_h[k]), f)
	return h


# ================================================================== terrein

func _terrain() -> void:
	N = int(HALF * 2.0 / STEP) + 1
	heights.resize(N * N)
	for iz in N:
		for ix in N:
			heights[iz * N + ix] = _h_raw(-HALF + ix * STEP, -HALF + iz * STEP)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(N * N)
	cols.resize(N * N)
	for iz in N:
		for ix in N:
			var x := -HALF + ix * STEP
			var z := -HALF + iz * STEP
			var h := heights[iz * N + ix]
			verts[iz * N + ix] = Vector3(x, h, z) * s
			# Helling uit de buren
			var hx := heights[iz * N + mini(ix + 1, N - 1)] - heights[iz * N + maxi(ix - 1, 0)]
			var hz := heights[mini(iz + 1, N - 1) * N + ix] - heights[maxi(iz - 1, 0) * N + ix]
			var slope := Vector2(hx, hz).length() / (2.0 * STEP)
			cols[iz * N + ix] = _ground_col(x, z, h, slope)
	for iz in N - 1:
		for ix in N - 1:
			var a := iz * N + ix
			idx.append_array([a, a + 1, a + N, a + 1, a + N + 1, a + N])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	# Fijne vlekjes over het hele terrein (triplanar ruis), zodat het niet zo vlak oogt
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.04
	nt.noise = fn
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.72, 0.72, 0.72))
	ramp.set_color(1, Color(1.08, 1.08, 1.08))
	nt.color_ramp = ramp
	m.albedo_texture = nt
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.06 / s
	mi.material_override = m
	L.add_child(mi)
	hull = mi
	var tb := StaticBody3D.new()
	L.add_child(tb)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	tb.add_child(cs)


func _ground_col(x: float, z: float, h: float, slope: float) -> Color:
	var n := _noise2.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5
	var grass := Color(0.17, 0.29, 0.14).lerp(Color(0.28, 0.36, 0.16), n)
	var dirt := Color(0.36, 0.28, 0.18)
	var rock := Color(0.42, 0.32, 0.27).lerp(Color(0.33, 0.3, 0.3), n)
	var c := grass.lerp(dirt, smoothstep(0.25, 0.5, _forest.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5) * 0.35)
	c = c.lerp(rock, smoothstep(0.45, 0.85, slope))
	# Kloofbodem: zand met een weg in het midden
	var dc := canyon_dist(x, z)
	if h < CANYON_FLOOR + 6.0:
		c = c.lerp(Color(0.52, 0.4, 0.27), 1.0 - smoothstep(CANYON_FLOOR + 2.0, CANYON_FLOOR + 6.0, h))
		if dc < 4.5:
			c = c.lerp(Color(0.25, 0.23, 0.21), 0.8)
	# Sneeuw op de bergtoppen
	c = c.lerp(Color(0.85, 0.87, 0.9), smoothstep(85.0, 120.0, h) * (1.0 - smoothstep(0.9, 1.4, slope)))
	# Basissen: aangestampte aarde
	for k: String in SITES:
		var d := Vector2(x, z).distance_to(SITES[k][0])
		var sr: float = SITES[k][1]
		c = c.lerp(Color(0.3, 0.27, 0.22), (1.0 - smoothstep(sr * 0.7, sr + 6.0, d)) * 0.7)
	return c


# ================================================================== bos en rotsen

func _tree_mesh(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.25, 0.17, 0.11)
	var leaf := Color(0.09, 0.2, 0.12) if variant == 0 else Color(0.14, 0.24, 0.1)
	_cone(st, Vector3.ZERO, 0.28, 0.2, 2.2, 5, trunk)
	if variant == 0:
		# Den: drie lagen kegels
		_cone(st, Vector3(0, 1.6, 0), 2.4, 0.0, 4.0, 7, leaf)
		_cone(st, Vector3(0, 3.6, 0), 1.9, 0.0, 3.6, 7, leaf.lightened(0.06))
		_cone(st, Vector3(0, 5.6, 0), 1.3, 0.0, 3.0, 6, leaf.lightened(0.12))
	else:
		# Loofboom: een bolle kruin van een paar platte kegels
		_cone(st, Vector3(0, 1.8, 0), 2.6, 2.2, 1.6, 7, leaf)
		_cone(st, Vector3(0, 3.4, 0), 2.2, 0.6, 2.4, 7, leaf.lightened(0.08))
	st.generate_normals()
	return st.commit()


func _cone(st: SurfaceTool, base: Vector3, rb: float, rt: float, h: float, seg: int, col: Color) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var b0 := base + Vector3(cos(a0) * rb, 0, sin(a0) * rb)
		var b1 := base + Vector3(cos(a1) * rb, 0, sin(a1) * rb)
		var t0 := base + Vector3(cos(a0) * rt, h, sin(a0) * rt)
		var t1 := base + Vector3(cos(a1) * rt, h, sin(a1) * rt)
		st.set_color(col.darkened(0.15))
		st.add_vertex(b0)
		st.set_color(col)
		st.add_vertex(t1)
		st.set_color(col.darkened(0.15))
		st.add_vertex(b1)
		if rt > 0.001:
			st.set_color(col.darkened(0.15))
			st.add_vertex(b0)
			st.set_color(col)
			st.add_vertex(t0)
			st.add_vertex(t1)


func _near_site(x: float, z: float, extra: float) -> bool:
	for k: String in SITES:
		var c: Vector2 = SITES[k][0]
		if Vector2(x, z).distance_to(c) < float(SITES[k][1]) + extra:
			return true
	return false


func _forest_and_rocks() -> void:
	# Bomen per vak van 120 m in een eigen MultiMesh: dan valt wat buiten beeld of ver weg is af
	var cells := {}
	var step := 8.0
	var x := -HALF + 40.0
	while x < HALF - 40.0:
		var z := -HALF + 40.0
		while z < HALF - 40.0:
			var px := x + _rng.randf_range(-3.5, 3.5)
			var pz := z + _rng.randf_range(-3.5, 3.5)
			z += step
			var f := _forest.get_noise_2d(px, pz)
			# Groot bos rond de afluisterpost (dekking voor de spionagedrone)
			if Vector2(px, pz).distance_to(Vector2(-215, -120)) < 150.0:
				f += 0.35
			if f < 0.12:
				continue
			if _rng.randf() > clampf((f - 0.12) * 3.0, 0.0, 0.9):
				continue
			var h := _h_raw(px, pz)
			if h > 70.0 or h < CANYON_FLOOR + 8.0 or canyon_dist(px, pz) < 32.0:
				continue
			if _near_site(px, pz, 8.0):
				continue
			# Niet op de verkenningspunten zelf
			var blocked := false
			for k: String in POINTS:
				var pp: Vector3 = POINTS[k]
				if Vector2(px, pz).distance_to(Vector2(pp.x, pp.z)) < 12.0:
					blocked = true
			if blocked:
				continue
			var v := 0 if _rng.randf() < 0.7 else 1
			var sc := _rng.randf_range(0.85, 1.5)
			var sy := sc * _rng.randf_range(0.9, 1.25)
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sy, sc) * s)
			var pos := Vector3(px, height(px * s, pz * s) / s - 0.3, pz) * s
			var ck := Vector2i(int(floor(px / 120.0)), int(floor(pz / 120.0)))
			if not cells.has(ck):
				cells[ck] = [[], []]
			cells[ck][v].append(Transform3D(b, pos))
			# Botsing zo breed als de kruin (anders vlieg je erin en blijf je aan de stam haken):
			# een korte stam-cilinder plus een kegelvormige kruin van twee cilinders
			var trunk := CollisionShape3D.new()
			var tc := CylinderShape3D.new()
			tc.radius = 0.5 * sc * s
			tc.height = 2.0 * sy * s
			trunk.shape = tc
			trunk.position = pos + Vector3(0, tc.height * 0.5, 0)
			_add_shape(trunk)
			var crowns := [[2.3, 1.6, 4.0], [1.6, 5.2, 3.4]] if v == 0 else [[2.5, 1.8, 3.6]]
			for c: Array in crowns:
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = float(c[0]) * sc * s
				cyl.height = float(c[2]) * sy * s
				cs.shape = cyl
				cs.position = pos + Vector3(0, (float(c[1]) + float(c[2]) * 0.5) * sy * s, 0)
				_add_shape(cs)
		x += step
	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	tm.roughness = 0.9
	# Kegels zonder bodem: van binnen/onder ook tekenen, dan zien ze er niet hol uit
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var meshes := [_tree_mesh(0), _tree_mesh(1)]
	var count := 0
	for ck: Vector2i in cells:
		for v in 2:
			var list: Array = cells[ck][v]
			if list.is_empty():
				continue
			count += list.size()
			_mm(meshes[v], list, [], tm)
			var mi := L.get_child(L.get_child_count() - 1) as MultiMeshInstance3D
			mi.visibility_range_end = 460.0 * s
			mi.visibility_range_end_margin = 40.0 * s
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	tree_count = count
	# Rotsblokken
	var rx := []
	var rc := []
	var sm := SphereMesh.new()
	sm.radial_segments = 7
	sm.rings = 4
	sm.radius = 1.0
	sm.height = 1.6
	for i in 260:
		var px := _rng.randf_range(-HALF + 60, HALF - 60)
		var pz := _rng.randf_range(-HALF + 60, HALF - 60)
		if _near_site(px, pz, 10.0):
			continue
		var sc := _rng.randf_range(1.0, 3.6)
		if canyon_dist(px, pz) < 35.0:
			sc *= 1.4  # grote brokken langs de kloofrand
		var pos := Vector3(px * s, height(px * s, pz * s), pz * s)
		var b := Basis.from_euler(Vector3(_rng.randf() * 0.5, _rng.randf() * TAU, _rng.randf() * 0.5)).scaled(Vector3(sc * 1.2, sc * 0.8, sc) * s)
		rx.append(Transform3D(b, pos))
		rc.append(Color(0.42, 0.37, 0.34).lerp(Color(0.3, 0.29, 0.3), _rng.randf()))
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = sc * 0.85 * s
		cs.shape = sp
		cs.position = pos
		_add_shape(cs)
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.roughness = 0.95
	_mm(sm, rx, rc, rm)


# ================================================================== bouwstenen

func _m(c: Color, emit := 0.0, metal := 0.2) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), emit, metal]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mat_cache[key] = m
	return m


func _bx(parent: Node3D, pos: Vector3, size: Vector3, col: Color, yaw := 0.0, solid := true, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size * s
	mi.mesh = bm
	mi.material_override = _m(col, emit)
	mi.position = pos * s
	mi.rotation.y = yaw
	parent.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size * s
		cs.shape = bs
		cs.transform = parent.transform * Transform3D(Basis(Vector3.UP, yaw), pos * s)
		_add_shape(cs)
	return mi


func _cy(parent: Node3D, pos: Vector3, rt: float, rb: float, h: float, col: Color, solid := true, emit := 0.0, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt * s
	cm.bottom_radius = rb * s
	cm.height = h * s
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = _m(col, emit)
	mi.position = pos * s
	mi.rotation_degrees = rot
	parent.add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(rt, rb) * s
		sh.height = h * s
		cs.shape = sh
		cs.transform = parent.transform * Transform3D(Basis.from_euler(rot * PI / 180.0), pos * s)
		_add_shape(cs)
	return mi


## Grot met pijpleidingen (First Contact): rotsheuvel met een tunnel naar een kamer met de pomp.
## Ingang op het zuiden (+z, richting de LZ). Het doel zelf zet de missie neer (spots.cave_core).
func _cave() -> void:
	var n := _site("cave")
	var rock := Color(0.3, 0.27, 0.24)
	var dark := Color(0.2, 0.18, 0.17)
	# Tunnel (binnen 8 breed, 6 hoog) van z=+14 tot z=-5
	for sx: float in [-1.0, 1.0]:
		_bx(n, Vector3(5.0 * sx, 3.0, 4.5), Vector3(2.0, 6.0, 19.0), dark)
	_bx(n, Vector3(0, 7.0, 4.5), Vector3(12.0, 2.0, 19.0), dark)
	# Kamer (binnen 18 breed, 10 hoog, 16 diep)
	for sx: float in [-1.0, 1.0]:
		_bx(n, Vector3(10.0 * sx, 5.0, -14.0), Vector3(2.0, 10.0, 18.0), dark)
		_bx(n, Vector3(7.5 * sx, 5.0, -5.0), Vector3(7.0, 10.0, 2.0), dark)
	_bx(n, Vector3(0, 8.0, -5.0), Vector3(8.0, 4.0, 2.0), dark)
	_bx(n, Vector3(0, 5.0, -23.0), Vector3(22.0, 10.0, 2.0), dark)
	_bx(n, Vector3(0, 11.0, -14.0), Vector3(22.0, 2.0, 18.0), dark)
	# Rotsheuvel er omheen (ruw: scheve blokken)
	_bx(n, Vector3(-14.0, 6.0, -6.0), Vector3(10.0, 13.0, 36.0), rock, 0.08)
	_bx(n, Vector3(14.0, 6.0, -6.0), Vector3(10.0, 13.0, 36.0), rock, -0.06)
	_bx(n, Vector3(0, 6.5, -28.0), Vector3(32.0, 13.0, 10.0), rock, 0.05)
	_bx(n, Vector3(0, 14.0, -9.0), Vector3(30.0, 4.0, 30.0), rock, 0.12)
	_bx(n, Vector3(0, 10.0, 6.0), Vector3(20.0, 6.0, 16.0), rock, -0.04)
	_bx(n, Vector3(-6.0, 17.0, -12.0), Vector3(12.0, 4.0, 14.0), rock, 0.5)
	_bx(n, Vector3(7.0, 16.5, -2.0), Vector3(9.0, 3.0, 10.0), rock, -0.4)
	for sx: float in [-1.0, 1.0]:
		_bx(n, Vector3(9.0 * sx, 4.0, 15.0), Vector3(6.0, 8.0, 5.0), rock, 0.3 * sx)
	# Pijpleidingen: van de tanks buiten, over de grond de tunnel in tot in de kamer
	var pipe := Color(0.42, 0.44, 0.47)
	for sx: float in [-1.0, 1.0]:
		var x := 2.6 * sx
		_cy(n, Vector3(x, 0.6, 7.0), 0.45, 0.45, 42.0, pipe, false, 0.0, Vector3(90, 0, 0))
		for k in 8:
			var z := 26.0 - k * 5.5
			_cy(n, Vector3(x, 0.6, z), 0.55, 0.55, 0.35, Color(1.0, 0.55, 0.15), false, 2.5, Vector3(90, 0, 0))
			_bx(n, Vector3(x, 0.1, z + 2.0), Vector3(1.2, 0.2, 0.4), dark, 0.0, false)
		_cy(n, Vector3(4.5 * sx, 2.6, 31.0), 2.4, 2.4, 5.2, Color(0.5, 0.48, 0.42))
		_lamp(n, Vector3(4.5 * sx, 5.4, 31.0), Color(1.0, 0.3, 0.2), 0.3, true)
	# Lampjes in de tunnel en licht in de kamer
	for k in 3:
		_lamp(n, Vector3(-3.8, 5.0, 12.0 - k * 7.0), Color(1.0, 0.6, 0.25), 0.22)
		_lamp(n, Vector3(3.8, 5.0, 12.0 - k * 7.0), Color(1.0, 0.6, 0.25), 0.22)
	for lp: Vector3 in [Vector3(0, 8.0, -14.0), Vector3(0, 4.5, 6.0)]:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.6, 0.3)
		ol.light_energy = 2.2
		ol.omni_range = 16.0 * s
		ol.position = lp * s
		n.add_child(ol)
	spots.cave_mouth = n.position + Vector3(0, 3.0, 16.0) * s
	spots.cave_core = n.position + Vector3(0, 0, -15.0) * s
	spots.cave = n.position


## Een lege "plek" op de basis: een Node3D op de grond van site k (lokaal: meters, Y omhoog).
func _site(k: String, yaw := 0.0) -> Node3D:
	var c: Vector2 = SITES[k][0]
	var n := Node3D.new()
	n.position = Vector3(c.x * s, float(site_h[k]) * s, c.y * s)
	n.rotation.y = yaw
	L.add_child(n)
	return n


## Gloeiend lampje (geen echt licht).
func _lamp(parent: Node3D, pos: Vector3, col: Color, r := 0.25, blink := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * s
	sm.height = r * 2.0 * s
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = _light_mat(col, 4.0, blink)
	mi.position = pos * s
	parent.add_child(mi)
	return mi


## Zoeklicht op een toren. pos = voet van de toren (lokaal in parent), yaw0 = midden van de zwaai.
func _searchlight(parent: Node3D, pos: Vector3, tower_h: float, yaw0: float, amp: float, speed: float, pitch_deg: float, reach := 62.0) -> void:
	_bx(parent, pos + Vector3(0, tower_h * 0.5, 0), Vector3(1.0, tower_h, 1.0), Color(0.22, 0.23, 0.25))
	for k in 4:
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sz := 1.0 if k < 2 else -1.0
		_bx(parent, pos + Vector3(sx * 0.9, tower_h * 0.35, sz * 0.9), Vector3(0.18, tower_h * 0.7, 0.18), Color(0.2, 0.2, 0.22), 0.0, false)
	_bx(parent, pos + Vector3(0, tower_h + 0.15, 0), Vector3(3.2, 0.3, 3.2), Color(0.25, 0.26, 0.28))
	var base := Node3D.new()
	base.position = (pos + Vector3(0, tower_h + 1.1, 0)) * s
	parent.add_child(base)
	var pivot := Node3D.new()
	base.add_child(pivot)
	# Lamphuis: cilinder langs -Z met een gloeiende voorkant
	var housing := _cy(pivot, Vector3(0, 0, 0.1), 0.65, 0.75, 1.4, Color(0.16, 0.17, 0.19), false, 0.0, Vector3(90, 0, 0))
	housing.name = "Housing"
	_cy(pivot, Vector3(0, 0, -0.62), 0.6, 0.6, 0.06, Color(1.0, 0.95, 0.8), false, 6.0, Vector3(90, 0, 0))
	# Lichtbundel: een doorzichtige kegel
	var cone := deg_to_rad(9.0)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55 * s
	cm.bottom_radius = tan(cone) * reach * s
	cm.height = reach * s
	cm.radial_segments = 20
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	var bm := ShaderMaterial.new()
	bm.shader = _beam_shader()
	bm.set_shader_parameter("col", Color(1.0, 0.95, 0.8))
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -reach * 0.5 - 0.6) * s)
	pivot.add_child(beam)
	var spot := SpotLight3D.new()
	spot.spot_range = reach * 1.1 * s
	spot.spot_angle = rad_to_deg(cone) * 1.3
	spot.light_energy = 6.0
	spot.light_color = Color(1.0, 0.95, 0.85)
	spot.shadow_enabled = false
	spot.position = Vector3(0, 0, -0.7) * s
	pivot.add_child(spot)
	lights.append({base = base, pivot = pivot, beam = beam, spot = spot, mat = bm, yaw0 = yaw0, amp = amp, speed = speed,
		phase = _rng.randf() * TAU, pitch = deg_to_rad(pitch_deg), range = reach * s, cone = cone, lock = 0.0, seen = 0.0})


static var _beam_sh: Shader


static func _beam_shader() -> Shader:
	if _beam_sh == null:
		_beam_sh = Shader.new()
		_beam_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col = vec3(1.0);
uniform float k = 0.16;
void fragment() {
	float along = UV.y;
	float rim = abs(dot(NORMAL, VIEW));
	ALBEDO = col * k * (1.0 - along * 0.85) * (0.35 + rim * 0.8);
}
"""
	return _beam_sh


## Zoeklichten bijwerken: heen en weer zwaaien, of het doel volgen als ze iets zien.
func animate(dt: float, target: Vector3) -> void:
	_t += dt
	for sp: Array in spinners:
		(sp[0] as Node3D).rotate_y(float(sp[1]) * dt)
	for l: Dictionary in lights:
		var pivot: Node3D = l.pivot
		var base: Node3D = l.base
		var lock: float = l.lock
		var yaw := float(l.yaw0) + sin(_t * float(l.speed) + float(l.phase)) * float(l.amp)
		var pitch := -float(l.pitch)
		if lock > 0.0:
			# Volg het doel (in de ruimte van de voet)
			var local := base.global_transform.affine_inverse() * target
			var ty := atan2(-local.x, -local.z)
			var tp := atan2(local.y, Vector2(local.x, local.z).length())
			yaw = lerp_angle(pivot.rotation.y, ty, minf(1.0, dt * 3.0 * lock))
			pitch = lerpf(pivot.rotation.x, tp, minf(1.0, dt * 3.0 * lock))
			l.lock = maxf(0.0, lock - dt * 0.35)
		else:
			yaw = lerp_angle(pivot.rotation.y, yaw, minf(1.0, dt * 1.5))
			pitch = lerpf(pivot.rotation.x, pitch, minf(1.0, dt * 1.5))
		pivot.rotation = Vector3(pitch, yaw, 0)
		var seen: float = l.seen
		var c := Color(1.0, 0.95, 0.8).lerp(Color(1.0, 0.25, 0.1), clampf(seen, 0.0, 1.0))
		(l.mat as ShaderMaterial).set_shader_parameter("col", c)
		(l.mat as ShaderMaterial).set_shader_parameter("k", 0.16 + 0.12 * seen)
		(l.spot as SpotLight3D).light_color = c


## Ziet een zoeklicht punt p? Geeft 0 (niet) tot 1 (pal in de bundel, dichtbij).
func light_sees(l: Dictionary, p: Vector3) -> float:
	var pivot: Node3D = l.pivot
	var o := pivot.global_position
	var d := p - o
	var dist := d.length()
	if dist > float(l.range) or dist < 0.5 * s:
		return 0.0
	var ax := -pivot.global_basis.z.normalized()
	var ang := ax.angle_to(d / dist)
	var cone: float = l.cone
	if ang > cone * 1.15:
		return 0.0
	return clampf(1.0 - ang / (cone * 1.15), 0.2, 1.0) * clampf(1.4 - dist / float(l.range), 0.3, 1.0)


# ================================================================== basissen

## Onze landingsplaats: platform met oranje ring, wat containers, een mast met blauw licht.
func _lz() -> void:
	var n := _site("lz")
	spots.lz = n.position + Vector3(0, 0.3 * s, 0)
	_cy(n, Vector3(0, 0.12, 0), 3.4, 3.6, 0.3, Color(0.22, 0.23, 0.26))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.9 * s
	tm.outer_radius = 3.05 * s
	tm.material = _light_mat(Color(1.0, 0.55, 0.15), 3.0, false)
	ring.mesh = tm
	ring.position = Vector3(0, 0.3 * s, 0)
	n.add_child(ring)
	for k in 6:
		var a := TAU * k / 6.0
		_lamp(n, Vector3(cos(a) * 4.2, 0.2, sin(a) * 4.2), Color(1.0, 0.8, 0.35), 0.18, true)
	# Containers en tenten
	for i in 4:
		var x := -14.0 + i * 3.2
		_bx(n, Vector3(x, 1.3, 9.0), Vector3(2.6, 2.6, 6.0), [Color(0.55, 0.3, 0.15), Color(0.2, 0.35, 0.5), Color(0.5, 0.48, 0.42), Color(0.3, 0.4, 0.25)][i])
	for i in 3:
		var tent := _cy(n, Vector3(12.0 + i * 5.0, 1.0, 6.0), 0.0, 2.6, 2.4, Color(0.35, 0.38, 0.28), true)
		tent.mesh.set("radial_segments", 4)
	_bx(n, Vector3(10, 7, -10), Vector3(0.5, 14, 0.5), Color(0.3, 0.32, 0.36))
	_lamp(n, Vector3(10, 14.3, -10), Color(0.3, 0.7, 1.0), 0.35, true)
	_bx(n, Vector3(-11, 0.6, -6), Vector3(5, 1.2, 3), Color(0.25, 0.27, 0.3))
	_lamp(n, Vector3(-11, 1.4, -6), Color(0.3, 1.0, 0.5), 0.15, true)


## Afluisterpost: een hoge antenne op een open plek in het bos, een bunker en zoeklichten.
func _listening_post() -> void:
	var n := _site("post")
	spots.antenna = n.position + Vector3(0, 16.0 * s, 0)
	_bx(n, Vector3(0, 0.15, 0), Vector3(16, 0.3, 16), Color(0.26, 0.26, 0.27))
	# Antennemast met dwarsbalken, een schotel en rode lampen
	_bx(n, Vector3(0, 17, 0), Vector3(0.7, 34, 0.7), Color(0.4, 0.4, 0.42))
	for k in 4:
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sz := 1.0 if k < 2 else -1.0
		_bx(n, Vector3(sx * 1.6, 7, sz * 1.6), Vector3(0.25, 14, 0.25), Color(0.35, 0.35, 0.37), 0.0, false)
	for y: float in [10.0, 20.0, 28.0]:
		_bx(n, Vector3(0, y, 0), Vector3(7.0 - y * 0.12, 0.25, 0.25), Color(0.4, 0.4, 0.42), 0.0, false)
		_bx(n, Vector3(0, y, 0), Vector3(0.25, 0.25, 7.0 - y * 0.12), Color(0.4, 0.4, 0.42), 0.0, false)
	var dish := _cy(n, Vector3(1.2, 24, 0), 2.0, 0.4, 0.9, Color(0.75, 0.76, 0.78), false, 0.0, Vector3(0, 0, -70))
	dish.name = "Dish"
	for y: float in [12.0, 22.0, 34.2]:
		_lamp(n, Vector3(0, y, 0.45), Color(1.0, 0.15, 0.1), 0.22, true)
	# Bunker met smalle ramen
	_bx(n, Vector3(-9, 2.0, 10), Vector3(12, 4, 8), Color(0.33, 0.34, 0.32))
	_bx(n, Vector3(-9, 4.2, 10), Vector3(12.6, 0.4, 8.6), Color(0.27, 0.28, 0.27))
	for i in 4:
		_bx(n, Vector3(-13.5 + i * 3.0, 2.6, 14.05), Vector3(1.6, 0.35, 0.1), Color(1.0, 0.6, 0.2), 0.0, false, 3.0)
	# Generator en kisten
	_bx(n, Vector3(9, 1.0, 9), Vector3(4, 2, 2.6), Color(0.3, 0.33, 0.28))
	for i in 3:
		_bx(n, Vector3(10 + i * 1.3, 0.5, -9), Vector3(1.1, 1.0, 1.1), Color(0.42, 0.34, 0.2))
	# Zoeklichten op de hoeken en twee langs de aanvliegroute door het bos
	_searchlight(n, Vector3(24, 0, 24), 12.0, deg_to_rad(-135.0), 0.9, 0.45, 26.0)
	_searchlight(n, Vector3(-24, 0, 24), 12.0, deg_to_rad(135.0), 0.9, 0.38, 26.0)
	_searchlight(n, Vector3(24, 0, -24), 12.0, deg_to_rad(-45.0), 0.9, 0.5, 26.0)
	_searchlight(n, Vector3(-24, 0, -24), 12.0, deg_to_rad(45.0), 0.9, 0.42, 26.0)
	for p: Vector2 in [Vector2(-195, -95), Vector2(-160, -140)]:
		var tn := Node3D.new()
		tn.position = Vector3(p.x * s, height(p.x * s, p.y * s) - 0.2 * s, p.y * s)
		L.add_child(tn)
		_bx(tn, Vector3(0, 0.2, 0), Vector3(5, 0.4, 5), Color(0.26, 0.26, 0.27))
		_searchlight(tn, Vector3.ZERO, 15.0, _rng.randf() * TAU, 1.4, 0.3, 22.0, 70.0)


## Radarstation Halo: drie draaiende schotels op torens, een controlegebouw en een hek.
func _halo() -> void:
	var n := _site("halo", 0.3)
	_bx(n, Vector3(0, 0.15, 0), Vector3(30, 0.3, 22), Color(0.27, 0.27, 0.28))
	_bx(n, Vector3(0, 3, 0), Vector3(10, 6, 8), Color(0.36, 0.37, 0.4))
	for i in 5:
		_bx(n, Vector3(-4 + i * 2.0, 4, 4.05), Vector3(1.2, 1.0, 0.1), Color(0.4, 0.9, 1.0), 0.0, false, 2.5)
	var dishes: Array = []
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var p := Vector3(cos(a) * 22.0, 0, sin(a) * 22.0)
		_bx(n, p + Vector3(0, 5, 0), Vector3(1.6, 10, 1.6), Color(0.3, 0.31, 0.33))
		var piv := Node3D.new()
		piv.position = (p + Vector3(0, 10.6, 0)) * s
		n.add_child(piv)
		var d := _cy(piv, Vector3(0, 1.4, 0), 4.0, 0.6, 1.6, Color(0.78, 0.79, 0.82), false, 0.0, Vector3(-60, 0, 0))
		d.name = "Dish"
		_lamp(piv, Vector3(0, 3.4, -1.4), Color(1.0, 0.2, 0.1), 0.25, true)
		spinners.append([piv, 0.6 + i * 0.25])
		dishes.append(n.transform * ((p + Vector3(0, 11.5, 0)) * s))
	spots.halo_dishes = dishes
	spots.halo = n.position
	for k in 16:
		var a := TAU * k / 16.0
		_bx(n, Vector3(cos(a) * 36, 1.2, sin(a) * 36), Vector3(0.2, 2.4, 0.2), Color(0.3, 0.3, 0.3), 0.0, false)
	# Zoeklichten bij de schotels (Blackout)
	for k in 4:
		var a := TAU * k / 4.0 + 0.2
		_searchlight(n, Vector3(cos(a) * 40, 0, sin(a) * 40), 11.0, a + PI, 1.0, 0.35 + k * 0.05, 24.0, 66.0)


## Brandstofdepot Kessel: drie grote tanks met leidingen en een pompgebouw.
func _kessel() -> void:
	var n := _site("kessel", -0.4)
	_bx(n, Vector3(0, 0.15, 0), Vector3(54, 0.3, 30), Color(0.25, 0.25, 0.26))
	var tanks: Array = []
	for i in 3:
		var p := Vector3(-18 + i * 18, 0, 0)
		_cy(n, p + Vector3(0, 5, 0), 6.0, 6.0, 10.0, Color(0.62, 0.6, 0.52))
		_cy(n, p + Vector3(0, 10.3, 0), 4.0, 6.0, 0.6, Color(0.5, 0.48, 0.42), false)
		_cy(n, p + Vector3(0, 2.5, 0), 6.05, 6.05, 0.5, Color(0.8, 0.55, 0.1), false)
		_lamp(n, p + Vector3(0, 10.8, 0), Color(1.0, 0.2, 0.1), 0.3, true)
		tanks.append(n.transform * ((p + Vector3(0, 10.6, 0)) * s))
	_bx(n, Vector3(0, 1.0, 6.8), Vector3(44, 0.5, 0.5), Color(0.5, 0.5, 0.48), 0.0, false)
	_bx(n, Vector3(0, 2.5, 12), Vector3(10, 5, 6), Color(0.34, 0.35, 0.33))
	spots.kessel_tanks = tanks
	spots.kessel = n.position
	var guns: Array = []
	for p: Vector3 in [Vector3(-30, 0.3, -12), Vector3(30, 0.3, -12), Vector3(0, 0.3, 20)]:
		_bx(n, p + Vector3(0, -0.1, 0), Vector3(5, 0.4, 5), Color(0.3, 0.3, 0.3), 0.0, false)
		guns.append(n.transform * (p * s))
	spots.kessel_guns = guns


## Kolonistenkamp: koepelhuizen achter een hek, met wachttorens van de Dominion.
func _camp() -> void:
	var n := _site("camp", 0.2)
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a) * 13.0, 0, sin(a) * 13.0)
		var dome := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 4.0 * s
		sm.height = 4.0 * s
		sm.is_hemisphere = true
		dome.mesh = sm
		dome.material_override = _m(Color(0.75, 0.74, 0.68))
		dome.position = p * s
		n.add_child(dome)
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 4.0 * s
		cs.shape = sp
		cs.position = n.transform * (p * s)
		_add_shape(cs)
		_lamp(n, p + Vector3(0, 1.2, 0) + p.normalized() * 3.9, Color(1.0, 0.85, 0.5), 0.3)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var p := Vector3(cos(a) * 28.0, 0, sin(a) * 28.0)
		_bx(n, p + Vector3(0, 5, 0), Vector3(2.2, 10, 2.2), Color(0.24, 0.24, 0.27))
		_bx(n, p + Vector3(0, 10.6, 0), Vector3(3.6, 1.2, 3.6), Color(0.3, 0.3, 0.33))
		_lamp(n, p + Vector3(0, 11.6, 0), Color(1.0, 0.2, 0.1), 0.25, true)
	spots.camp = n.position
	var doors: Array = []
	for i: int in [0, 2, 4]:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a))
		doors.append(n.transform * ((p * 19.0 + Vector3(0, 1.8, 0)) * s))
	spots.camp_domes = doors
	var towers: Array = []
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		towers.append(n.transform * (Vector3(cos(a) * 28.0, 11.2, sin(a) * 28.0) * s))
	spots.camp_towers = towers


## Iron Root: de hoofdbasis, half in de berg gebouwd met een enorme hangardeur.
func _iron_root() -> void:
	var n := _site("iron_root")
	_bx(n, Vector3(0, 0.15, 0), Vector3(80, 0.3, 60), Color(0.22, 0.22, 0.24))
	# Hangar: een blok tegen de berg met een donkere opening en waarschuwingslichten
	_bx(n, Vector3(0, 9, -28), Vector3(46, 18, 16), Color(0.28, 0.29, 0.31))
	_bx(n, Vector3(0, 6, -19.9), Vector3(26, 12, 0.4), Color(0.06, 0.06, 0.07), 0.0, false)
	for i in 8:
		_lamp(n, Vector3(-12 + i * 3.4, 12.6, -19.6), Color(1.0, 0.6, 0.1), 0.25, true)
	for sx: float in [-1.0, 1.0]:
		_bx(n, Vector3(sx * 30, 6, -6), Vector3(8, 12, 8), Color(0.3, 0.3, 0.33))
		_lamp(n, Vector3(sx * 30, 12.4, -6), Color(1.0, 0.2, 0.1), 0.3, true)
	# Landingsbaan met lichtjes
	for i in 10:
		for sx: float in [-1.0, 1.0]:
			_lamp(n, Vector3(sx * 8, 0.35, 26 - i * 5), Color(1.0, 0.85, 0.4), 0.16, true)
	spots.iron_root = n.position
	var aa: Array = []
	for p: Vector3 in [Vector3(-34, 0, 18), Vector3(34, 0, 18), Vector3(-30, 12.4, -6), Vector3(30, 12.4, -6), Vector3(0, 18.2, -28)]:
		aa.append(n.transform * (p * s))
	spots.root_aa = aa
	spots.root_hangar = n.transform * (Vector3(0, 6, -14) * s)


## Jolt kan niet onbeperkt veel vormen in één lichaam: na elke 200 een nieuw StaticBody3D.
var _shape_n := 0


func _add_shape(cs: CollisionShape3D) -> void:
	if _shape_n >= 200:
		_shape_n = 0
		_body = StaticBody3D.new()
		L.add_child(_body)
	_shape_n += 1
	_body.add_child(cs)


## Verhaalplek: het wrak van Owl Four, een verkenner van de Night Owls die vorige week bij Halo
## is neergeschoten. Een geknakte drone in een geul, gescheurd camouflagenet, losse onderdelen,
## de zwarte doos met een knipperend lampje en een blauwe bakenzuil waaraan je hem van ver ziet.
## Geeft de plek van de zwarte doos terug (wereldcoördinaten).
func owl_wreck(k: String) -> Vector3:
	var pt: Vector3 = POINTS[k]
	var n := Node3D.new()
	# POINTS = (x, z, hoogte)
	n.position = Vector3(pt.x * s, height(pt.x * s, pt.y * s), pt.y * s)
	n.rotation.y = 0.7
	L.add_child(n)
	var dark := Color(0.16, 0.17, 0.2)
	var owl := Color(0.32, 0.36, 0.3)
	var scorch := Color(0.06, 0.05, 0.05)
	# Schroeiplek en geul in de grond
	_cy(n, Vector3(0, 0.03, 0), 5.5, 6.0, 0.06, scorch, false)
	_bx(n, Vector3(0, 0.05, 2.5), Vector3(1.6, 0.1, 6.0), Color(0.12, 0.1, 0.08), 0.0, false)
	# Romp van de drone, schuin in de grond geboord
	var body := _bx(n, Vector3(0, 0.6, -0.6), Vector3(1.4, 0.45, 2.4), owl, 0.0, true)
	body.rotation = Vector3(deg_to_rad(-18), 0, deg_to_rad(12))
	_bx(n, Vector3(0.1, 0.95, -1.5), Vector3(0.6, 0.35, 0.7), dark, 0.2, false)
	# Armen: twee nog heel, één geknakt, één afgebroken en verderop
	_bx(n, Vector3(-1.3, 0.55, -1.6), Vector3(1.8, 0.14, 0.22), dark, 0.75, false)
	_bx(n, Vector3(1.2, 0.4, -1.5), Vector3(1.6, 0.14, 0.22), dark, -0.8, false)
	_bx(n, Vector3(-1.0, 0.35, 0.6), Vector3(1.4, 0.14, 0.22), dark, -0.5, false).rotation.z = deg_to_rad(-25)
	_bx(n, Vector3(3.4, 0.1, 2.8), Vector3(1.5, 0.14, 0.22), dark, 1.9, false)
	for q: Vector3 in [Vector3(-2.3, 0.62, -2.2), Vector3(2.1, 0.5, -2.1), Vector3(-1.8, 0.3, 1.1)]:
		_cy(n, q, 0.7, 0.7, 0.04, Color(0.5, 0.52, 0.55), false)
	_cy(n, Vector3(4.2, 0.05, 3.6), 0.7, 0.7, 0.04, Color(0.5, 0.52, 0.55), false, 0.0, Vector3(0, 0, 70))
	# Uil-embleem van de Night Owls (twee ogen) op de romp
	for sx in [-0.22, 0.22]:
		_cy(n, Vector3(sx, 0.86, 0.45), 0.13, 0.13, 0.03, Color(1.0, 0.8, 0.3), false, 1.6, Vector3(90 - 18, 0, 0))
	# Gescheurd camouflagenet op stokken: iemand van de Owls kwam haar nog zoeken
	for q: Vector3 in [Vector3(-3.0, 0.9, -3.4), Vector3(-0.6, 1.2, -4.2), Vector3(-3.8, 0.8, -1.2)]:
		_cy(n, q, 0.05, 0.05, q.y * 2.0, Color(0.35, 0.26, 0.16), false)
	_bx(n, Vector3(-2.4, 1.7, -2.9), Vector3(3.4, 0.05, 2.6), Color(0.24, 0.3, 0.18), 0.3, false).rotation.x = deg_to_rad(10)
	# Zwarte doos met knipperlicht, en een blauwe bakenzuil
	var box := Vector3(1.6, 0.25, 0.9)
	_bx(n, box, Vector3(0.5, 0.35, 0.4), Color(1.0, 0.45, 0.1), 0.4, false)
	_lamp(n, box + Vector3(0, 0.3, 0), Color(1.0, 0.2, 0.1), 0.12, true)
	_cy(n, box + Vector3(0, 12.0, 0), 0.18, 0.18, 24.0, Color(0.35, 0.65, 1.0), false, 2.5)
	_lamp(n, box + Vector3(0, 24.2, 0), Color(0.5, 0.8, 1.0), 0.5, true)
	return n.to_global(box * s)


## Plekken voor missies (x, z in meters, met hoogte boven het terrein).
func point(k: String) -> Vector3:
	if k == "cave_core" and spots.has(k):
		return spots[k]
	if POINTS.has(k):
		var p: Vector3 = POINTS[k]
		return above(p.x, p.z, p.y)
	if spots.has(k):
		return spots[k]
	return above(0, 0, 10)


func update(_p: Vector3) -> void:
	pass


# ================================================================== tunnels

## De mijn van Kessel: diep onder het depot. Ingang bij de lift, kronkelend omlaag naar de boor.
func _mine() -> void:
	var tn := SBTunnels.new(self, Vector3(300.0 * s, -260.0 * s, 200.0 * s), "mine")
	tn.carve_route([Vector3i(0, 0, 0), Vector3i(0, 0, -6), Vector3i(5, 0, -6), Vector3i(5, -2, -6), Vector3i(5, -2, -12),
		Vector3i(-2, -2, -12), Vector3i(-2, -2, -18), Vector3i(-2, -4, -18), Vector3i(4, -4, -18), Vector3i(4, -4, -24)])
	# Liftschacht bij de ingang en de grote kamer met de boor
	tn.carve_room(Vector3i(0, 1, 1), Vector3i(0, 3, 1))
	tn.carve_route_extra([Vector3i(0, 0, 1)])
	tn.carve_room(Vector3i(2, -4, -29), Vector3i(6, -3, -25))
	tn.build()
	tunnels = tn
	spots.tunnel_start = tn.world(Vector3i(0, 0, 0))
	spots.tunnel_dir = Vector3.FORWARD
	spots.mine_exit = tn.world(Vector3i(0, 0, 0))
	spots.mine_core = tn.world(Vector3i(4, -4, -27)) - Vector3(0, C_HALF * s, 0)
	spots.mine_turrets = [tn.world(Vector3i(3, 0, -6)), tn.world(Vector3i(5, -2, -9)), tn.world(Vector3i(-2, -2, -15)), tn.world(Vector3i(4, -4, -21))]
	# Daglicht boven in de liftschacht
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.8, 0.9, 1.0)
	ol.light_energy = 3.0
	ol.omni_range = 26.0 * s
	ol.position = tn.world(Vector3i(0, 3, 1))
	L.add_child(ol)
	_bx(tn.root, Vector3(0, 3.5 * SBTunnels.C, 1.0 * SBTunnels.C), Vector3(6, 0.3, 6), Color(0.9, 0.95, 1.0), 0.0, false, 3.0)


## De diepte onder Iron Root: stalen gangen naar de reactor van Marshal Kade.
func _depths() -> void:
	var tn := SBTunnels.new(self, Vector3(-300.0 * s, -260.0 * s, -300.0 * s), "base")
	tn.carve_route([Vector3i(0, 0, 0), Vector3i(0, 0, -5), Vector3i(-5, 0, -5), Vector3i(-5, -3, -5), Vector3i(-5, -3, -11),
		Vector3i(1, -3, -11), Vector3i(1, -3, -16), Vector3i(6, -3, -16), Vector3i(6, -5, -16), Vector3i(6, -5, -22)])
	tn.carve_room(Vector3i(4, -5, -27), Vector3i(8, -3, -23))
	tn.build()
	tunnels = tn
	spots.tunnel_start = tn.world(Vector3i(0, 0, 0))
	spots.tunnel_dir = Vector3.FORWARD
	spots.depth_exit = tn.world(Vector3i(0, 0, 0))
	spots.depth_core = tn.world(Vector3i(6, -5, -25)) - Vector3(0, C_HALF * s, 0)
	spots.depth_turrets = [tn.world(Vector3i(-3, 0, -5)), tn.world(Vector3i(-5, -3, -8)), tn.world(Vector3i(1, -3, -14)), tn.world(Vector3i(6, -5, -19))]
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.3, 0.9)
	ol.light_energy = 3.0
	ol.omni_range = 30.0 * s
	ol.position = tn.world(Vector3i(6, -4, -25))
	L.add_child(ol)
