class_name IslandKit
extends BandoMap
## Bouwdoos voor grote, gedetailleerde open maps (het Verloren Eiland).
##
## - Batching: alle statische onderdelen (bx/part/tube/…) worden per stuk kaart (CHUNK) en per
##   materiaalsoort samengevoegd tot één mesh. Zo kun je duizenden details neerzetten zonder dat
##   de framerate instort. Botsvormen gaan in één StaticBody per chunk.
## - Materialen: "verweerd" (vuilstrepen, roest, houtnerf, mos) via shaders/weathered.gdshader.
##   Kleur zit in de vertex-kleur, mos in de alpha. Maak ze met surf(kleur, soort, mos).
## - Terrein: hoogtekaart-mesh met vertex-kleuren + botsing, gaten mogelijk (grotten, luiken).
## - Planten en stenen: eigen low-poly meshes (blobs, palmbladeren, varens, gras) als MultiMesh.
##
## Alle maten in whoop-eenheden (× s), net als in BandoMap.

const WEATHERED := preload("res://shaders/weathered.gdshader")
const GLOW_VC := preload("res://shaders/glow_vc.gdshader")
const TERRAIN := preload("res://shaders/terrain.gdshader")
const OCEAN := preload("res://shaders/ocean.gdshader")
const FOLIAGE := preload("res://shaders/foliage.gdshader")
const BARK_SH := preload("res://shaders/bark.gdshader")

const CHUNK := 70.0
const SMALL := 1.3  # onderdelen kleiner dan dit verdwijnen op afstand

## Instellingen per materiaalsoort voor de verweerd-shader.
const KINDS_W := {
	"paint": {roughness = 0.8, grime = 0.55, variation = 0.3},
	"plaster": {roughness = 0.92, grime = 0.7, variation = 0.4, speckle = 0.3},
	"concrete": {roughness = 0.95, grime = 0.85, variation = 0.45, speckle = 0.8},
	"wood": {roughness = 0.9, grime = 0.45, grain = 1.0, variation = 0.45},
	"metal": {roughness = 0.45, metallic = 0.55, grime = 0.5, rust = 0.55, variation = 0.25},
	"rust": {roughness = 0.75, metallic = 0.3, grime = 0.4, rust = 1.0, variation = 0.4},
	"steel": {roughness = 0.3, metallic = 0.85, grime = 0.3, rust = 0.12, variation = 0.15},
	"rock": {roughness = 0.95, grime = 0.2, speckle = 0.6, variation = 0.6},
	"fabric": {roughness = 1.0, grime = 0.6, variation = 0.3},
	"plastic": {roughness = 0.5, grime = 0.35, variation = 0.15},
	"rubber": {roughness = 0.9, grime = 0.15, variation = 0.1},
	"leaf": {roughness = 0.8, grime = 0.1, variation = 0.5},
}

class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var mat: Material
	var shadow := true
	var vis := 0.0

class Scat:
	var mesh: Mesh
	var xf: Array[Transform3D] = []
	var cols := PackedColorArray()
	var shadow := true
	var vis := 0.0
	var mat: Material

var batching := true
var default_moss := 0.25
var _batches: Dictionary = {}
var _bodies: Dictionary = {}
var _scats: Dictionary = {}
var _kind_mats: Dictionary = {}
static var _prims: Dictionary = {}
static var _meshes: Dictionary = {}

# Terrein-raster (voor gy())
var tx0 := 0.0
var tz0 := 0.0
var tcell := 3.0
var tnx := 0
var tnz := 0
var theights := PackedFloat32Array()
var height_tex: ImageTexture


# =================================================================== materialen

## Verweerd materiaal: kleur, soort (paint/wood/metal/concrete/…) en mos (0..1).
func surf(c: Color, kind: String = "paint", moss: float = -1.0) -> StandardMaterial3D:
	var mo := default_moss if moss < 0.0 else moss
	var key := "w%s%s%.2f" % [c.to_html(), kind, mo]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		m.set_meta("wk", kind)
		m.set_meta("moss", mo)
		_mats[key] = m
	return _mats[key]


## Lichtgevend, wordt ook samengevoegd. e = sterkte (zoals neon()).
func glo(c: Color, e: float = 2.0) -> StandardMaterial3D:
	var key := "gl%s%.2f" % [c.to_html(), e]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e * 0.55
		_mats[key] = m
	return _mats[key]


func _kind_mat(kind: String) -> Material:
	if _kind_mats.has(kind):
		return _kind_mats[kind]
	var sm := ShaderMaterial.new()
	if kind == "glow":
		sm.shader = GLOW_VC
	elif kind == "glowflicker":
		sm.shader = GLOW_VC
		sm.set_shader_parameter("flicker", 0.6)
	elif kind == "bark":
		sm.shader = BARK_SH
		sm.set_shader_parameter("inv_scale", 1.0 / s)
	else:
		sm.shader = WEATHERED
		sm.set_shader_parameter("inv_scale", 1.0 / s)
		var p: Dictionary = KINDS_W.get(kind, KINDS_W["paint"])
		for k in p:
			sm.set_shader_parameter(k, p[k])
	_kind_mats[kind] = sm
	return sm


# =================================================================== batching

func _is_static(parent: Node) -> bool:
	return parent == L or (parent.has_meta("static") and not parent is CollisionObject3D)


func sub(parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var n := super(parent, pos, rot_deg)
	if _is_static(parent):
		n.set_meta("static", true)
	return n


func _rel_xf(node: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var p := node
	while p != null and p != L:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _chunk_key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / (CHUNK * s)), floori(p.z / (CHUNK * s)))


func _body(ck: Vector2i) -> StaticBody3D:
	if not _bodies.has(ck):
		var b := StaticBody3D.new()
		b.name = "IslandBody_%d_%d" % [ck.x, ck.y]
		L.add_child(b)
		_bodies[ck] = b
	return _bodies[ck]


func add_shape(shape: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	_body(_chunk_key(xf.origin)).add_child(cs)


func _prim(kind: String, segs: int, tr: float) -> Array:
	var key := "%s%d_%.3f" % [kind, segs, tr]
	if _prims.has(key):
		return _prims[key]
	var arr: Array
	if kind == "prism":
		arr = _prism_arrays()
	else:
		var m: PrimitiveMesh
		match kind:
			"box":
				var b := BoxMesh.new()
				b.size = Vector3.ONE
				m = b
			"cyl", "cone":
				var c := CylinderMesh.new()
				c.top_radius = 0.0 if kind == "cone" else 0.5
				c.bottom_radius = 0.5
				c.height = 1.0
				c.radial_segments = segs
				c.rings = 1
				m = c
			"sphere", "hemi":
				var sm := SphereMesh.new()
				sm.radius = 0.5
				sm.height = 1.0 if kind == "sphere" else 0.5
				sm.is_hemisphere = kind == "hemi"
				sm.radial_segments = segs
				sm.rings = maxi(4, segs / 2)
				m = sm
			"torus":
				var tm := TorusMesh.new()
				tm.outer_radius = 0.5
				tm.inner_radius = maxf(0.5 - tr, 0.001)
				tm.rings = segs
				tm.ring_segments = 8
				m = tm
		arr = m.get_mesh_arrays()
	_prims[key] = arr
	return arr


## Driehoekig prisma (dakpunt): driehoek in het YZ-vlak, uitgerekt langs X.
func _prism_arrays() -> Array:
	var a := Vector3(0, -0.5, -0.5)
	var b := Vector3(0, -0.5, 0.5)
	var t := Vector3(0, 0.5, 0)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var idx := PackedInt32Array()
	var faces := [
		[a + Vector3(-0.5, 0, 0), t + Vector3(-0.5, 0, 0), b + Vector3(-0.5, 0, 0)],
		[a + Vector3(0.5, 0, 0), b + Vector3(0.5, 0, 0), t + Vector3(0.5, 0, 0)],
		[a + Vector3(-0.5, 0, 0), a + Vector3(0.5, 0, 0), t + Vector3(0.5, 0, 0), t + Vector3(-0.5, 0, 0)],
		[b + Vector3(-0.5, 0, 0), t + Vector3(-0.5, 0, 0), t + Vector3(0.5, 0, 0), b + Vector3(0.5, 0, 0)],
		[a + Vector3(-0.5, 0, 0), b + Vector3(-0.5, 0, 0), b + Vector3(0.5, 0, 0), a + Vector3(0.5, 0, 0)],
	]
	for f: Array in faces:
		var p0: Vector3 = f[0]
		var p1: Vector3 = f[1]
		var p2: Vector3 = f[2]
		var nn := (p2 - p0).cross(p1 - p0).normalized()
		var base := vs.size()
		for q: Vector3 in f:
			vs.append(q)
			ns.append(nn)
		idx.append_array([base, base + 1, base + 2])
		if f.size() == 4:
			idx.append_array([base, base + 2, base + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func _batch(key: String, mat_: Material, shadow: bool, vis: float) -> Batch:
	if not _batches.has(key):
		var b := Batch.new()
		b.mat = mat_
		b.shadow = shadow
		b.vis = vis
		_batches[key] = b
	return _batches[key]


## Voeg ruwe mesh-arrays toe aan een batch (getransformeerd, met kleur).
func _append(bt: Batch, arr: Array, xf: Transform3D, col: Color) -> void:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nb := xf.basis.inverse().transposed()
	var base := bt.v.size()
	for k in vs.size():
		bt.v.append(xf * vs[k])
		bt.n.append((nb * ns[k]).normalized())
		bt.c.append(col)
	for k in idx.size():
		bt.i.append(base + idx[k])


## part() uit SickObstacles, maar statische onderdelen worden samengevoegd.
func part(parent: Node3D, kind: String, pos: Vector3, size: Vector3, m: Material,
		rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, phys: PhysicsMaterial = null) -> MeshInstance3D:
	if not batching or not _is_static(parent):
		return super(parent, kind, pos, size, m, rot_deg, collide, phys)
	var sz := size * s
	var segs := 14
	if kind in ["cyl", "cone"]:
		segs = 10 if sz.x < 0.5 * s else (16 if sz.x < 4.0 * s else 28)
	elif kind in ["sphere", "hemi"]:
		segs = 12 if sz.x < 1.0 * s else 20
	elif kind == "torus":
		segs = 24
	var tr := 0.0
	if kind == "torus":
		tr = snappedf(sz.z / maxf(sz.x, 0.0001), 0.005)
	var arr := _prim(kind, segs, tr)
	var rel := _rel_xf(parent) if parent != L else Transform3D.IDENTITY
	var rb := Basis.from_euler(rot_deg * (PI / 180.0))
	var xf0 := rel * Transform3D(rb, pos * s)  # zonder schaal (voor botsing)
	var sc := sz
	match kind:
		"cyl", "cone", "sphere", "hemi":
			sc = Vector3(sz.x, sz.y, sz.x)
		"torus":
			sc = Vector3(sz.x, sz.x, sz.x)
	var xf := Transform3D(xf0.basis * Basis.from_scale(sc), xf0.origin)
	# Materiaal -> batch
	var key := ""
	var col := Color.WHITE
	var mt: Material
	var shadow := true
	if m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		if sm.has_meta("wk"):
			var wk: String = sm.get_meta("wk")
			col = Color(sm.albedo_color, float(sm.get_meta("moss")))
			key = wk
			mt = _kind_mat(wk)
			if wk.begins_with("glow"):
				shadow = false
				if col.a < 0.01:
					col.a = 0.35
		elif sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			key = "t%d" % sm.get_instance_id()
			mt = sm
			shadow = false
		elif sm.emission_enabled:
			col = Color(sm.albedo_color, clampf(sm.emission_energy_multiplier / 8.0, 0.0, 1.0))
			key = "glow"
			mt = _kind_mat("glow")
			shadow = false
		elif sm.metallic > 0.8:
			col = Color(sm.albedo_color, 0.0)
			key = "steel"
			mt = _kind_mat("steel")
		else:
			col = Color(sm.albedo_color, default_moss)
			key = "metal" if sm.metallic > 0.3 else "paint"
			mt = _kind_mat(key)
	else:
		key = "x%d" % m.get_instance_id()
		mt = m
		shadow = false
	var small := maxf(sz.x, maxf(sz.y, sz.z)) < SMALL * s
	var ck := _chunk_key(xf0.origin)
	var bkey := "%s|%d|%d|%s" % [key, ck.x, ck.y, "s" if small else "b"]
	var bt := _batch(bkey, mt, shadow, 160.0 * s if small else 0.0)
	_append(bt, arr, xf, col)
	if collide:
		var shape: Shape3D
		match kind:
			"box":
				var bs := BoxShape3D.new()
				bs.size = sz
				shape = bs
			"cyl":
				var cs := CylinderShape3D.new()
				cs.radius = sz.x * 0.5
				cs.height = sz.y
				shape = cs
			"sphere":
				var ss := SphereShape3D.new()
				ss.radius = sz.x * 0.5
				shape = ss
			"torus":
				var faces := PackedVector3Array()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				for k in idx.size():
					faces.append(vs[idx[k]] * sc)
				var tri := ConcavePolygonShape3D.new()
				tri.set_faces(faces)
				shape = tri
			_:
				var pts := PackedVector3Array()
				var vs2: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for q in vs2:
					pts.append(q * sc)
				var cv := ConvexPolygonShape3D.new()
				cv.points = pts
				shape = cv
		add_shape(shape, xf0)
	return null


## Voeg een eigen mesh (ArrayMesh, 1 surface) toe aan een batch met een materiaalsoort.
func add_mesh(arr: Array, xf_whoop: Transform3D, kind: String, col: Color) -> void:
	var xf := Transform3D(xf_whoop.basis * s, xf_whoop.origin * s)
	var ck := _chunk_key(xf.origin)
	var bt := _batch("%s|%d|%d|b" % [kind, ck.x, ck.y], _kind_mat(kind), kind != "glow", 0.0)
	_append(bt, arr, xf, col)


## Alle batches en verspreide planten omzetten naar echte meshes. Aanroepen aan het eind.
func flush() -> void:
	for key in _batches:
		var bt: Batch = _batches[key]
		if bt.v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = bt.v
		arr[Mesh.ARRAY_NORMAL] = bt.n
		arr[Mesh.ARRAY_COLOR] = bt.c
		arr[Mesh.ARRAY_INDEX] = bt.i
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, bt.mat)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		if not bt.shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if bt.vis > 0.0:
			mi.visibility_range_end = bt.vis
			mi.visibility_range_end_margin = 10.0 * s
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		L.add_child(mi)
	_batches.clear()
	for key in _scats:
		var sc: Scat = _scats[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = sc.mesh
		mm.instance_count = sc.xf.size()
		for k in sc.xf.size():
			mm.set_instance_transform(k, sc.xf[k])
			mm.set_instance_color(k, sc.cols[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if sc.mat != null:
			mmi.material_override = sc.mat
		if not sc.shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if sc.vis > 0.0:
			mmi.visibility_range_end = sc.vis
			mmi.visibility_range_end_margin = 12.0 * s
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		L.add_child(mmi)
	_scats.clear()


## Een plant/steen neerzetten (MultiMesh). xf in whoop-eenheden.
func inst(mkey: String, mesh: Mesh, xf_whoop: Transform3D, col: Color, mat_: Material = null, shadow: bool = true, vis: float = 0.0) -> void:
	var xf := Transform3D(xf_whoop.basis * s, xf_whoop.origin * s)
	var ck := _chunk_key(xf.origin)
	var key := "%s|%d|%d" % [mkey, ck.x, ck.y]
	if not _scats.has(key):
		var sc := Scat.new()
		sc.mesh = mesh
		sc.shadow = shadow
		sc.vis = vis * s
		sc.mat = mat_
		_scats[key] = sc
	var scat: Scat = _scats[key]
	scat.xf.append(xf)
	scat.cols.append(col)


func foliage_mat(wind: float = 0.08, transl: float = 0.35) -> ShaderMaterial:
	var key := "fol%.3f%.2f" % [wind, transl]
	if not _kind_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FOLIAGE
		m.set_shader_parameter("wind", wind)
		m.set_shader_parameter("inv_scale", 1.0 / s)
		m.set_shader_parameter("translucency", transl)
		_kind_mats[key] = m
	return _kind_mats[key]


func bark_mat() -> ShaderMaterial:
	return _kind_mat("bark") as ShaderMaterial


func rock_mat() -> ShaderMaterial:
	return _kind_mat("rock") as ShaderMaterial


# =================================================================== eigen meshes

func _arrays_to_mesh(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## Ruwe arrays (voor add_mesh) van een mesh die blob_mesh/... maakte.
func mesh_arrays(m: ArrayMesh) -> Array:
	return m.surface_get_arrays(0)


## Hobbelige low-poly bol (bladerbos, struik, rots). sub = 1 of 2 onderverdelingen.
## flat = onderkant plat (stenen), rough = hoe hobbelig.
func blob_mesh(variant: int, sub_n: int = 1, rough: float = 0.35, flat: float = -1.0) -> ArrayMesh:
	var key := "blob%d_%d_%.2f_%.2f" % [variant, sub_n, rough, flat]
	if _meshes.has(key):
		return _meshes[key]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for k in verts.size():
		verts[k] = verts[k].normalized()
	for _it in sub_n:
		var mid := {}
		var nf: Array = []
		for f: Array in faces:
			var m3: Array[int] = []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var ek := Vector2i(mini(a, b), maxi(a, b))
				if not mid.has(ek):
					verts.append(((verts[a] + verts[b]) * 0.5).normalized())
					mid[ek] = verts.size() - 1
				m3.append(mid[ek])
			nf.append([f[0], m3[0], m3[2]])
			nf.append([f[1], m3[1], m3[0]])
			nf.append([f[2], m3[2], m3[1]])
			nf.append([m3[0], m3[1], m3[2]])
		faces = nf
	var fn := FastNoiseLite.new()
	fn.seed = 101 + variant * 7
	fn.frequency = 1.4
	for k in verts.size():
		var p := verts[k]
		var d := 1.0 + rough * fn.get_noise_3dv(p * 1.3)
		p *= d * 0.5
		if flat > -1.0:
			p.y = maxf(p.y, flat * 0.5)
		verts[k] = p
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 77 + variant
	for f: Array in faces:
		var a := verts[f[0]]
		var b := verts[f[1]]
		var c := verts[f[2]]
		var nn := (b - a).cross(c - a).normalized()
		if nn.dot(a + b + c) < 0.0:
			nn = -nn
			var tmp := b
			b = c
			c = tmp
		var sh := r2.randf_range(0.82, 1.08) * (0.88 + 0.12 * nn.y)
		var base := vs.size()
		for q: Vector3 in [a, c, b]:
			vs.append(q)
			ns.append(nn)
			cs.append(Color(sh, sh, sh, 1.0))
		idx.append_array([base, base + 1, base + 2])
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


## Strip van een blad (gebogen ribbe met breedte), toegevoegd aan de arrays.
func _frond(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, idx: PackedInt32Array,
		dir: Vector3, up_start: float, droop: float, length: float, width: float, col: Color, seg: int = 7, fold: float = 0.5) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var prev_l := -1
	for k in seg + 1:
		var t := float(k) / seg
		var p := dir * (t * length) + Vector3.UP * (up_start * t * length - droop * t * t * length)
		var w := width * sin(minf(t * 1.15, 1.0) * PI) + 0.01
		var ctr := p
		var l := p + side * w - Vector3.UP * w * fold
		var r := p - side * w - Vector3.UP * w * fold
		var nrm := Vector3.UP
		var shade := 0.8 + 0.3 * t
		var base := vs.size()
		for q: Vector3 in [l, ctr, r]:
			vs.append(q)
			ns.append(nrm)
			cs.append(Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
		if prev_l >= 0:
			idx.append_array([prev_l, base, prev_l + 1, prev_l + 1, base, base + 1])
			idx.append_array([prev_l + 1, base + 1, prev_l + 2, prev_l + 2, base + 1, base + 2])
		prev_l = base


## Palmkroon: n bladeren die naar buiten en omlaag buigen (straal ~1).
func palm_crown_mesh(variant: int) -> ArrayMesh:
	var key := "palm%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 300 + variant
	var n := 9 + variant % 3
	for k in n:
		var a := TAU * k / n + r2.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var g := r2.randf_range(0.85, 1.1)
		_frond(vs, ns, cs, idx, dir, r2.randf_range(0.3, 0.7), r2.randf_range(0.7, 1.1), r2.randf_range(0.9, 1.15), 0.16,
			Color(0.75 * g, 1.0 * g, 0.55 * g), 8, 0.6)
	# Een paar jonge bladeren recht omhoog
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		_frond(vs, ns, cs, idx, Vector3(cos(a), 0, sin(a)), 2.2, 0.3, 0.45, 0.09, Color(0.85, 1.05, 0.6), 5, 0.4)
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


## Varen: bladeren die schuin omhoog groeien en overhangen (hoogte ~0.6, straal ~1).
func fern_mesh(variant: int) -> ArrayMesh:
	var key := "fern%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 500 + variant
	var n := 7 + variant % 4
	for k in n:
		var a := TAU * k / n + r2.randf_range(-0.3, 0.3)
		var g := r2.randf_range(0.85, 1.12)
		_frond(vs, ns, cs, idx, Vector3(cos(a), 0, sin(a)), r2.randf_range(1.1, 1.8), r2.randf_range(1.0, 1.6),
			r2.randf_range(0.75, 1.05), 0.13, Color(0.8 * g, 1.0 * g, 0.6 * g), 7, 0.3)
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


## Grote bladeren (olifantsoor/banaan): brede ovale bladeren op steeltjes.
func bigleaf_mesh(variant: int) -> ArrayMesh:
	var key := "bigleaf%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 700 + variant
	var n := 5 + variant % 3
	for k in n:
		var a := TAU * k / n + r2.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), 0, sin(a))
		var g := r2.randf_range(0.8, 1.1)
		# steel
		_frond(vs, ns, cs, idx, dir, 3.0, 0.4, 0.45, 0.02, Color(0.55, 0.75, 0.35), 3, 0.0)
		# blad: begint aan het eind van de steel
		var off := dir * 0.45 + Vector3.UP * (3.0 * 0.45 - 0.4 * 0.45)
		var b0 := vs.size()
		_frond(vs, ns, cs, idx, dir, r2.randf_range(0.2, 0.6), r2.randf_range(0.6, 1.0), r2.randf_range(0.7, 0.95), 0.3,
			Color(0.6 * g, 0.95 * g, 0.45 * g), 7, 0.25)
		for q in range(b0, vs.size()):
			vs[q] += off
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


## Graspol: dunne sprieten (hoogte ~1).
func grass_mesh(variant: int) -> ArrayMesh:
	var key := "grass%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 900 + variant
	for k in 14:
		var a := r2.randf() * TAU
		var r := r2.randf_range(0.0, 0.3)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var lean := Vector3(cos(a), 0, sin(a)) * r2.randf_range(0.1, 0.45)
		var h := r2.randf_range(0.5, 1.0)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.035
		var tip := base + lean + Vector3.UP * h
		var g := r2.randf_range(0.8, 1.15)
		var b0 := vs.size()
		for q: Vector3 in [base - side, base + side, tip]:
			vs.append(q)
			ns.append(Vector3.UP)
		cs.append_array([Color(0.55 * g, 0.7 * g, 0.4 * g), Color(0.55 * g, 0.7 * g, 0.4 * g), Color(1.0 * g, 1.1 * g, 0.7 * g)])
		idx.append_array([b0, b0 + 1, b0 + 2])
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


## Taps toelopende stam met wortelvoet (hoogte 1, straal onder 0.5).
func trunk_mesh(variant: int, top_r: float = 0.32, bend: float = 0.0) -> ArrayMesh:
	var key := "trunk%d_%.2f_%.2f" % [variant, top_r, bend]
	if _meshes.has(key):
		return _meshes[key]
	var rings := [[0.0, 0.85], [0.06, 0.6], [0.15, 0.5], [0.45, 0.42], [0.75, (0.42 + top_r) * 0.5], [1.0, top_r]]
	var seg := 10
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var fn := FastNoiseLite.new()
	fn.seed = 40 + variant
	fn.frequency = 2.0
	for ri in rings.size():
		var y: float = rings[ri][0]
		var r: float = rings[ri][1]
		var off := Vector3(bend * y * y, 0, 0)
		for k in seg + 1:
			var a := TAU * k / seg
			var rr := r * (1.0 + 0.12 * fn.get_noise_2d(a * 3.0, y * 5.0) + (0.25 * absf(sin(a * 2.5)) if ri == 0 else 0.0))
			var d := Vector3(cos(a), 0, sin(a))
			vs.append(d * rr + Vector3(0, y, 0) + off)
			ns.append(d)
			cs.append(Color(1, 1, 1, clampf(0.9 - y, 0.0, 1.0)))
	for ri in rings.size() - 1:
		for k in seg:
			var a := ri * (seg + 1) + k
			var b := a + seg + 1
			idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	_meshes[key] = am
	return am


# =================================================================== terrein

## Bouw het terrein. hfun(x, z) -> hoogte, cfun(x, z, h, steilheid) -> kleur (whoop-eenheden).
## holes: Array van Rect2 (x, z, breedte, diepte) waar het terrein open is.
func build_terrain(hfun: Callable, cfun: Callable, x0: float, z0: float, x1: float, z1: float, cell: float, holes: Array) -> void:
	tx0 = x0
	tz0 = z0
	tcell = cell
	tnx = int((x1 - x0) / cell) + 1
	tnz = int((z1 - z0) / cell) + 1
	theights.resize(tnx * tnz)
	for j in tnz:
		var z := z0 + j * cell
		for i in tnx:
			theights[j * tnx + i] = hfun.call(x0 + i * cell, z)
	# Normalen en kleuren
	var nrm := PackedVector3Array()
	nrm.resize(tnx * tnz)
	var col := PackedColorArray()
	col.resize(tnx * tnz)
	for j in tnz:
		for i in tnx:
			var hl := theights[j * tnx + maxi(i - 1, 0)]
			var hr := theights[j * tnx + mini(i + 1, tnx - 1)]
			var hd := theights[maxi(j - 1, 0) * tnx + i]
			var hu := theights[mini(j + 1, tnz - 1) * tnx + i]
			var n := Vector3(hl - hr, 2.0 * cell, hd - hu).normalized()
			nrm[j * tnx + i] = n
			col[j * tnx + i] = cfun.call(x0 + i * cell, z0 + j * cell, theights[j * tnx + i], 1.0 - n.y)
	var tmat := ShaderMaterial.new()
	tmat.shader = TERRAIN
	tmat.set_shader_parameter("inv_scale", 1.0 / s)
	var faces := PackedVector3Array()
	var CH := 36
	var cj := 0
	while cj < tnz - 1:
		var ci := 0
		while ci < tnx - 1:
			var vs := PackedVector3Array()
			var ns := PackedVector3Array()
			var cs := PackedColorArray()
			var idx := PackedInt32Array()
			var map := {}
			var i_end := mini(ci + CH, tnx - 1)
			var j_end := mini(cj + CH, tnz - 1)
			for j in range(cj, j_end):
				for i in range(ci, i_end):
					var cx := x0 + (i + 0.5) * cell
					var cz := z0 + (j + 0.5) * cell
					var skip := false
					for hr: Rect2 in holes:
						if hr.has_point(Vector2(cx, cz)):
							skip = true
							break
					if skip:
						continue
					var q := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
					var ids: Array[int] = []
					for g: Vector2i in q:
						if not map.has(g):
							map[g] = vs.size()
							var gi := g.y * tnx + g.x
							vs.append(Vector3(x0 + g.x * cell, theights[gi], z0 + g.y * cell) * s)
							ns.append(nrm[gi])
							cs.append(col[gi])
						ids.append(map[g])
					idx.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
					for t in [0, 1, 2, 0, 2, 3]:
						faces.append(vs[ids[t]])
			if not idx.is_empty():
				var am := _arrays_to_mesh(vs, ns, cs, idx)
				am.surface_set_material(0, tmat)
				var mi := MeshInstance3D.new()
				mi.mesh = am
				L.add_child(mi)
			ci += CH
		cj += CH
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var body := StaticBody3D.new()
	body.name = "Terrain"
	var cs2 := CollisionShape3D.new()
	cs2.shape = shape
	body.add_child(cs2)
	L.add_child(body)
	# Hoogtekaart-texture (voor de zee: ondiep/diep en schuim)
	var img := Image.create(256, 256, false, Image.FORMAT_RF)
	for y in 256:
		for x in 256:
			var wx := x0 + (x1 - x0) * (x + 0.5) / 256.0
			var wz := z0 + (z1 - z0) * (y + 0.5) / 256.0
			img.set_pixel(x, y, Color(clampf((gy(wx, wz) + 30.0) / 60.0, 0.0, 1.0), 0, 0))
	height_tex = ImageTexture.create_from_image(img)


## Terreinhoogte (whoop-eenheden), bilineair uit het raster.
func gy(x: float, z: float) -> float:
	if tnx == 0:
		return 0.0
	var fx := clampf((x - tx0) / tcell, 0.0, tnx - 1.001)
	var fz := clampf((z - tz0) / tcell, 0.0, tnz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var w := fz - j
	var h00 := theights[j * tnx + i]
	var h10 := theights[j * tnx + i + 1]
	var h01 := theights[(j + 1) * tnx + i]
	var h11 := theights[(j + 1) * tnx + i + 1]
	return lerpf(lerpf(h00, h10, u), lerpf(h01, h11, u), w)


## Helling op (x, z): 0 = vlak, 1 = verticaal.
func gslope(x: float, z: float) -> float:
	var e := tcell
	var dx := gy(x + e, z) - gy(x - e, z)
	var dz := gy(x, z + e) - gy(x, z - e)
	return 1.0 - Vector3(-dx, 2.0 * e, -dz).normalized().y


func ocean(x0: float, z0: float, x1: float, z1: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000) * s
	pm.subdivide_width = 160
	pm.subdivide_depth = 160
	var sm := ShaderMaterial.new()
	sm.shader = OCEAN
	sm.set_shader_parameter("inv_scale", 1.0 / s)
	sm.set_shader_parameter("height_map", height_tex)
	sm.set_shader_parameter("map_rect", Vector4(x0, z0, x1 - x0, z1 - z0))
	sm.set_shader_parameter("h_min", -30.0)
	sm.set_shader_parameter("h_max", 30.0)
	pm.material = sm
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(0, 0, (z0 + z1) * 0.5) * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.add_child(mi)


## Waterlint (rivier) langs een lijn punten [Vector3(x, waterhoogte, z)], breedte w.
func river_mesh(pts: Array, w: float, mat_: Material) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var samples: Array[Vector3] = []
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var n := maxi(2, int(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) / 3.0))
		for q in n:
			var t := float(q) / n
			var p := a.lerp(b, t)
			var ww := w * (0.85 + 0.3 * sin((p.x + p.z) * 0.07))
			p.x += sin(p.z * 0.05) * 1.5
			samples.append(Vector3(p.x, p.y, p.z))
			samples[samples.size() - 1] = Vector3(p.x, p.y, p.z)
			samples.append(Vector3(ww, 0, 0))  # breedte meegeven
	var cnt := samples.size() / 2
	for k in cnt:
		var p := samples[k * 2]
		var ww := samples[k * 2 + 1].x
		var nxt := samples[mini(k + 1, cnt - 1) * 2]
		var prv := samples[maxi(k - 1, 0) * 2]
		var d := Vector3(nxt.x - prv.x, 0, nxt.z - prv.z).normalized()
		var side := Vector3(-d.z, 0, d.x)
		vs.append((p + side * ww * 0.5) * s)
		vs.append((p - side * ww * 0.5) * s)
		ns.append_array([Vector3.UP, Vector3.UP])
		cs.append_array([Color.WHITE, Color.WHITE])
		if k > 0:
			var b0 := (k - 1) * 2
			idx.append_array([b0, b0 + 2, b0 + 1, b0 + 1, b0 + 2, b0 + 3])
	var am := _arrays_to_mesh(vs, ns, cs, idx)
	am.surface_set_material(0, mat_)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.add_child(mi)


## Alleen de trick-zone van een paal (Orbit / Barber Pole), zonder zichtbare paal.
func pole_zone(base: Vector3, h: float, r: float) -> void:
	var tz := TrickZone.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = (r + 1.4) * s
	cyl.height = h * s
	tz.position = (base + Vector3(0, h * 0.5, 0)) * s
	L.add_child(tz)
	tz.setup("pole", "Paal", ["Trippy Spin", "360 Yaw"], 500, cyl)
	tz.orbit_radius = (r + 2.2) * s
	L.trick_zones.append(tz)


## Tekst (bord, graffiti, stencil). Label3D, plat op een vlak.
func label(pos: Vector3, text: String, c: Color, px: float, yaw: float = 0.0, pitch: float = 0.0,
		outline: bool = false, font_size: int = 64, shaded: bool = true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = px * s
	l.modulate = c
	l.outline_size = 10 if outline else 0
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.shaded = shaded
	l.double_sided = false
	l.position = pos * s
	l.rotation_degrees = Vector3(pitch, yaw, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	L.add_child(l)
	return l
