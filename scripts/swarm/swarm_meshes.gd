class_name SwarmMeshes
extends RefCounted
## Modellen van de insect-aliens. Gebouwd uit simpele vormen en samengevoegd tot een paar
## meshes per vijand (lijf + gloed in één mesh, poten links/rechts, vleugels links/rechts),
## zodat er honderden tegelijk kunnen rondlopen. Alles wordt één keer gebouwd en hergebruikt.
##
## Het model kijkt naar -Z (vooruit), lengte ongeveer 1, poten staan op y = 0.

const GLOW_SH := preload("res://shaders/glow_vc.gdshader")

static var _prims: Dictionary = {}
static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


static func prim(kind: String) -> Array:
	if _prims.has(kind):
		return _prims[kind]
	var pm: PrimitiveMesh
	match kind:
		"sphere":
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 12
			sm.rings = 7
			pm = sm
		"lowsphere":
			var ls := SphereMesh.new()
			ls.radius = 0.5
			ls.height = 1.0
			ls.radial_segments = 7
			ls.rings = 4
			pm = ls
		"box":
			pm = BoxMesh.new()
		"cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 0.5
			cm.height = 1.0
			cm.radial_segments = 7
			cm.rings = 1
			pm = cm
		"cone":
			var co := CylinderMesh.new()
			co.top_radius = 0.0
			co.bottom_radius = 0.5
			co.height = 1.0
			co.radial_segments = 8
			co.rings = 1
			pm = co
	var arr := pm.get_mesh_arrays()
	_prims[kind] = arr
	return arr


# ------------------------------------------------------------------ materialen

static func body_mat() -> StandardMaterial3D:
	if not _mats.has("body"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.32
		m.metallic = 0.35
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
		_mats["body"] = m
	return _mats["body"]


static func glow_mat() -> ShaderMaterial:
	if not _mats.has("glow"):
		var m := ShaderMaterial.new()
		m.shader = GLOW_SH
		_mats["glow"] = m
	return _mats["glow"]


static func wing_mat() -> StandardMaterial3D:
	if not _mats.has("wing"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.1
		m.metallic = 0.4
		m.emission_enabled = true
		m.emission = Color(0.35, 0.55, 0.7)
		m.emission_energy_multiplier = 0.35
		m.shadow_to_opacity = 1.0
		_mats["wing"] = m
	return _mats["wing"]


static func flash_mat() -> StandardMaterial3D:
	if not _mats.has("flash"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.6, 1.6, 1.6)
		_mats["flash"] = m
	return _mats["flash"]


# ------------------------------------------------------------------ bouwer

class Builder:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var gv := PackedVector3Array()
	var gn := PackedVector3Array()
	var gc := PackedColorArray()
	var gidx := PackedInt32Array()

	func add(kind: String, xf: Transform3D, col: Color, glow: bool = false, energy: float = 2.0) -> void:
		var arr: Array = SwarmMeshes.prim(kind)
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var nb := xf.basis.inverse().transposed()
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nc := PackedColorArray()
		nv.resize(pv.size())
		nn.resize(pv.size())
		nc.resize(pv.size())
		var cc := Color(col.r, col.g, col.b, clampf(energy / 8.0, 0.0, 1.0)) if glow else col
		for i in pv.size():
			nv[i] = xf * pv[i]
			nn[i] = (nb * pn[i]).normalized()
			nc[i] = cc
		var ni := PackedInt32Array()
		ni.resize(pi.size())
		var base := gv.size() if glow else v.size()
		for i in pi.size():
			ni[i] = pi[i] + base
		if glow:
			gv.append_array(nv)
			gn.append_array(nn)
			gc.append_array(nc)
			gidx.append_array(ni)
		else:
			v.append_array(nv)
			n.append_array(nn)
			c.append_array(nc)
			idx.append_array(ni)

	## Een staafje van a naar b (poten, antennes, sprieten).
	func seg(a: Vector3, b: Vector3, t: float, col: Color, glow: bool = false) -> void:
		var d := b - a
		var ln := d.length()
		if ln < 0.0001:
			return
		var q := Quaternion(Vector3.UP, d / ln)
		add("cyl", Transform3D(Basis(q) * Basis.from_scale(Vector3(t, ln, t)), (a + b) * 0.5), col, glow)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.size() > 0:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_INDEX] = idx
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.surface_set_material(m.get_surface_count() - 1, SwarmMeshes.body_mat())
		if gv.size() > 0:
			var g := []
			g.resize(Mesh.ARRAY_MAX)
			g[Mesh.ARRAY_VERTEX] = gv
			g[Mesh.ARRAY_NORMAL] = gn
			g[Mesh.ARRAY_COLOR] = gc
			g[Mesh.ARRAY_INDEX] = gidx
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g)
			m.surface_set_material(m.get_surface_count() - 1, SwarmMeshes.glow_mat())
		return m


static func T(pos: Vector3, scl: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)) * Basis.from_scale(scl), pos)


# ------------------------------------------------------------------ soorten

## Geeft {body, legs_l, legs_r, wing_l, wing_r, leg_pivot, wing_pivot} (meshes mogen null zijn).
static func parts(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var d: Dictionary
	match kind:
		"ant":
			d = _ant({c1 = Color(0.36, 0.1, 0.07), c2 = Color(0.13, 0.04, 0.04), g = Color(0.2, 1.0, 0.75)}, false)
		"queen":
			d = _ant({c1 = Color(0.3, 0.08, 0.32), c2 = Color(0.1, 0.03, 0.12), g = Color(1.0, 0.3, 0.85)}, true)
		"spitter":
			d = _beetle({c1 = Color(0.1, 0.32, 0.14), c2 = Color(0.05, 0.12, 0.06), g = Color(0.6, 1.0, 0.15), eye = Color(1.0, 0.5, 0.1)}, false)
		"titan":
			d = _beetle({c1 = Color(0.12, 0.1, 0.1), c2 = Color(0.05, 0.04, 0.04), g = Color(1.0, 0.45, 0.08), eye = Color(1.0, 0.15, 0.05)}, true)
		"fly":
			d = _fly()
		"wasp":
			d = _wasp({y = Color(1.0, 0.78, 0.08), k = Color(0.06, 0.05, 0.05), g = Color(1.0, 0.2, 0.7)}, false)
		"mother":
			d = _wasp({y = Color(0.85, 0.12, 0.08), k = Color(0.08, 0.03, 0.04), g = Color(1.0, 0.85, 0.2)}, true)
		"dragonfly":
			d = _dragonfly()
	_cache[kind] = d
	return d


static func _legs(pivot: Vector3, side: float, n_legs: int, span: float, body_y: float, t: float, col: Color, tip: Color) -> ArrayMesh:
	var b := Builder.new()
	for k in n_legs:
		var zk := (float(k) - (n_legs - 1) * 0.5) * span
		var hip := Vector3(side * 0.08, 0, zk * 0.5)
		var knee := Vector3(side * 0.32, body_y * 0.45, zk * 1.4)
		var foot := Vector3(side * 0.52, -body_y, zk * 2.2)
		b.seg(hip, knee, t, col)
		b.seg(knee, foot, t * 0.8, col)
		b.add("lowsphere", T(knee, Vector3.ONE * t * 1.4), col)
		b.add("lowsphere", T(foot, Vector3.ONE * t * 1.2), tip)
	return b.mesh()


static func _ant(p: Dictionary, boss: bool) -> Dictionary:
	var b := Builder.new()
	var c1: Color = p.c1
	var c2: Color = p.c2
	var g: Color = p.g
	var y := 0.28
	# Achterlijf met gloeiende alien-streep, taille, borststuk, kop
	b.add("sphere", T(Vector3(0, y + 0.05, 0.36), Vector3(0.38, 0.32, 0.5)), c1)
	b.add("sphere", T(Vector3(0, y + 0.19, 0.36), Vector3(0.1, 0.06, 0.34)), g, true, 3.0)
	for k in 3:
		b.add("sphere", T(Vector3(0, y + 0.05, 0.2 + k * 0.13), Vector3(0.39, 0.05, 0.06)), c2)
	b.add("sphere", T(Vector3(0, y, 0.1), Vector3(0.1, 0.1, 0.12)), c2)
	b.add("sphere", T(Vector3(0, y + 0.02, -0.05), Vector3(0.2, 0.18, 0.3)), c1)
	b.add("sphere", T(Vector3(0, y + 0.06, -0.3), Vector3(0.28, 0.22, 0.27)), c1)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.105, y + 0.1, -0.36), Vector3(0.09, 0.09, 0.09)), g, true, 4.0)
		# Kaken
		b.add("cone", T(Vector3(sx * 0.07, y - 0.02, -0.46), Vector3(0.05, 0.16, 0.05), Vector3(-90, 0, sx * 25)), c2)
		# Antennes
		var a0 := Vector3(sx * 0.06, y + 0.15, -0.38)
		var a1 := Vector3(sx * 0.14, y + 0.33, -0.48)
		var a2 := Vector3(sx * 0.2, y + 0.34, -0.66)
		b.seg(a0, a1, 0.022, c2)
		b.seg(a1, a2, 0.018, c2)
		b.add("lowsphere", T(a2, Vector3.ONE * 0.04), g, true, 4.0)
	if boss:
		# Kroon van gloeiende stekels en extra eierzakken
		for k in 5:
			var a := (k - 2) * 0.35
			b.add("cone", T(Vector3(sin(a) * 0.1, y + 0.2, -0.3 + cos(a) * 0.02), Vector3(0.04, 0.16, 0.04), Vector3(0, 0, -a * 40.0)), g, true, 4.0)
		for sx: float in [-1.0, 1.0]:
			b.add("sphere", T(Vector3(sx * 0.15, y + 0.1, 0.5), Vector3(0.12, 0.12, 0.14)), g, true, 2.5)
		for k in 4:
			b.add("cone", T(Vector3(0, y + 0.2, 0.15 + k * 0.12), Vector3(0.05, 0.14, 0.05), Vector3(-30, 0, 0)), c2)
	var pivot := Vector3(0, y, -0.05)
	return {body = b.mesh(), leg_pivot = pivot,
		legs_l = _legs(pivot, -1.0, 3, 0.13, y, 0.035, c2, c2),
		legs_r = _legs(pivot, 1.0, 3, 0.13, y, 0.035, c2, c2)}


static func _beetle(p: Dictionary, boss: bool) -> Dictionary:
	var b := Builder.new()
	var c1: Color = p.c1
	var c2: Color = p.c2
	var g: Color = p.g
	var y := 0.3
	# Schild in twee helften met naad, gloeiende zuurzak achterop
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.12, y + 0.1, 0.12), Vector3(0.34, 0.42, 0.82), Vector3(0, 0, sx * -8)), c1)
	b.add("box", T(Vector3(0, y + 0.3, 0.12), Vector3(0.02, 0.02, 0.7)), c2)
	b.add("sphere", T(Vector3(0, y + 0.18, 0.5), Vector3(0.36, 0.3, 0.32)), g, true, 3.0)
	for k in 4:
		b.add("sphere", T(Vector3(0, y + 0.22, -0.15 + k * 0.17), Vector3(0.5, 0.06, 0.06)), c2)
	b.add("sphere", T(Vector3(0, y + 0.02, -0.34), Vector3(0.36, 0.26, 0.24)), c2)
	b.add("sphere", T(Vector3(0, y + 0.04, -0.48), Vector3(0.26, 0.2, 0.18)), c1)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.09, y + 0.09, -0.54), Vector3(0.07, 0.07, 0.07)), p.eye, true, 4.0)
		b.add("cone", T(Vector3(sx * 0.07, y - 0.04, -0.62), Vector3(0.06, 0.2, 0.06), Vector3(-90, 0, sx * 30)), c2)
	# Spuitmond
	b.add("cyl", T(Vector3(0, y - 0.02, -0.6), Vector3(0.07, 0.1, 0.07), Vector3(-90, 0, 0)), g, true, 3.0)
	if boss:
		# Grote hoorns en stekels op het schild, lava-scheuren
		b.add("cone", T(Vector3(0, y + 0.22, -0.6), Vector3(0.1, 0.5, 0.1), Vector3(-60, 0, 0)), c2)
		for sx: float in [-1.0, 1.0]:
			b.add("cone", T(Vector3(sx * 0.16, y + 0.16, -0.5), Vector3(0.06, 0.3, 0.06), Vector3(-50, 0, sx * -30)), c2)
		for k in 7:
			var z := -0.2 + k * 0.1
			for sx: float in [-1.0, 1.0]:
				b.add("cone", T(Vector3(sx * 0.2, y + 0.3, z), Vector3(0.05, 0.14, 0.05), Vector3(0, 0, sx * -25)), c2)
		for k in 5:
			b.add("box", T(Vector3(randf_range(-0.2, 0.2), y + 0.3, -0.2 + k * 0.15), Vector3(0.18, 0.015, 0.02), Vector3(0, randf_range(-40, 40), 0)), g, true, 3.0)
	var pivot := Vector3(0, y, 0.0)
	return {body = b.mesh(), leg_pivot = pivot,
		legs_l = _legs(pivot, -1.0, 3, 0.17, y, 0.045, c2, c1),
		legs_r = _legs(pivot, 1.0, 3, 0.17, y, 0.045, c2, c1)}


static func _wing(wlen: float, w: float, side: float, col: Color, angle: float) -> Builder:
	var b := Builder.new()
	b.add("sphere", T(Vector3(side * wlen * 0.5, 0, 0), Vector3(wlen, 0.012, w), Vector3(0, side * angle, 0)), col)
	# Nerven
	b.seg(Vector3(0, 0.004, 0), Vector3(side * wlen * 0.95, 0.004, -w * 0.1 + sin(deg_to_rad(side * angle)) * wlen * -0.5), 0.008, Color(0.1, 0.12, 0.15, 0.8))
	return b


static func _fly() -> Dictionary:
	var b := Builder.new()
	var body := Color(0.14, 0.16, 0.2)
	var hair := Color(0.08, 0.08, 0.1)
	var eye := Color(1.0, 0.12, 0.1)
	b.add("sphere", T(Vector3(0, 0, 0), Vector3(0.46, 0.42, 0.5)), body)
	b.add("sphere", T(Vector3(0, -0.02, 0.38), Vector3(0.42, 0.36, 0.56)), Color(0.2, 0.3, 0.25))
	for k in 3:
		b.add("sphere", T(Vector3(0, -0.02, 0.26 + k * 0.12), Vector3(0.43, 0.37, 0.05)), hair)
	b.add("sphere", T(Vector3(0, 0.0, -0.32), Vector3(0.36, 0.32, 0.3)), body)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.13, 0.04, -0.38), Vector3(0.22, 0.26, 0.2)), eye, true, 3.0)
		for k in 3:
			var z := -0.12 + k * 0.12
			b.seg(Vector3(sx * 0.12, -0.15, z), Vector3(sx * 0.24, -0.35, z + 0.05), 0.025, hair)
			b.seg(Vector3(sx * 0.24, -0.35, z + 0.05), Vector3(sx * 0.22, -0.48, z + 0.12), 0.02, hair)
	# Snuit
	b.seg(Vector3(0, -0.12, -0.42), Vector3(0, -0.26, -0.48), 0.05, hair)
	var wc := Color(0.75, 0.85, 0.95, 0.35)
	return {body = b.mesh(), wing_pivot = Vector3(0, 0.2, -0.02),
		wing_l = _wing(0.62, 0.28, -1.0, wc, -18.0).mesh(), wing_r = _wing(0.62, 0.28, 1.0, wc, 18.0).mesh()}


static func _wasp(p: Dictionary, boss: bool) -> Dictionary:
	var b := Builder.new()
	var yc: Color = p.y
	var kc: Color = p.k
	var g: Color = p.g
	# Gestreept achterlijf (taps), angel
	for k in 5:
		var z := 0.08 + k * 0.11
		var r := 0.34 - absf(k - 1.5) * 0.06
		b.add("sphere", T(Vector3(0, -0.04 - k * 0.015, z), Vector3(r, r * 0.9, 0.16)), yc if k % 2 == 0 else kc)
	b.add("cone", T(Vector3(0, -0.1, 0.68), Vector3(0.05, 0.22, 0.05), Vector3(90, 0, 0)), g, true, 4.0)
	b.add("sphere", T(Vector3(0, 0, -0.02), Vector3(0.06, 0.06, 0.1)), kc)
	b.add("sphere", T(Vector3(0, 0.02, -0.2), Vector3(0.28, 0.26, 0.32)), kc)
	b.add("sphere", T(Vector3(0, 0.12, -0.2), Vector3(0.16, 0.06, 0.2)), yc)
	b.add("sphere", T(Vector3(0, 0.02, -0.44), Vector3(0.26, 0.24, 0.2)), yc)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.1, 0.06, -0.47), Vector3(0.1, 0.16, 0.12)), g, true, 3.5)
		b.add("cone", T(Vector3(sx * 0.05, -0.08, -0.53), Vector3(0.04, 0.1, 0.04), Vector3(-120, 0, sx * 20)), kc)
		b.seg(Vector3(sx * 0.05, 0.1, -0.5), Vector3(sx * 0.14, 0.26, -0.64), 0.02, kc)
		b.seg(Vector3(sx * 0.14, 0.26, -0.64), Vector3(sx * 0.17, 0.22, -0.78), 0.016, kc)
		for k in 3:
			var z := -0.28 + k * 0.08
			b.seg(Vector3(sx * 0.1, -0.1, z), Vector3(sx * 0.2, -0.3, z + 0.08), 0.022, yc)
			b.seg(Vector3(sx * 0.2, -0.3, z + 0.08), Vector3(sx * 0.18, -0.46, z + 0.2), 0.018, kc)
	if boss:
		for k in 6:
			b.add("cone", T(Vector3(0, 0.2, -0.3 + k * 0.17), Vector3(0.06, 0.22, 0.06), Vector3(-25, 0, 0)), kc)
		for sx: float in [-1.0, 1.0]:
			b.add("sphere", T(Vector3(sx * 0.22, 0.0, 0.3), Vector3(0.12, 0.12, 0.18)), g, true, 3.0)
	var wc := Color(0.7, 0.75, 0.85, 0.32)
	var wl := _wing(0.62, 0.22, -1.0, wc, -25.0)
	wl.add("sphere", T(Vector3(-0.22, -0.01, 0.08), Vector3(0.44, 0.012, 0.14), Vector3(0, -40, 0)), wc)
	var wr := _wing(0.62, 0.22, 1.0, wc, 25.0)
	wr.add("sphere", T(Vector3(0.22, -0.01, 0.08), Vector3(0.44, 0.012, 0.14), Vector3(0, 40, 0)), wc)
	return {body = b.mesh(), wing_pivot = Vector3(0, 0.15, -0.2), wing_l = wl.mesh(), wing_r = wr.mesh()}


static func _dragonfly() -> Dictionary:
	var b := Builder.new()
	var c1 := Color(0.08, 0.45, 0.6)
	var c2 := Color(0.04, 0.15, 0.22)
	var g := Color(0.3, 0.95, 1.0)
	# Lang achterlijf in segmenten
	for k in 8:
		var z := 0.1 + k * 0.11
		b.add("sphere", T(Vector3(0, -k * 0.01, z), Vector3(0.11 - k * 0.006, 0.1 - k * 0.006, 0.14)), c1 if k % 2 == 0 else c2)
		if k % 2 == 0:
			b.add("box", T(Vector3(0, 0.05 - k * 0.01, z), Vector3(0.03, 0.02, 0.06)), g, true, 3.0)
	b.add("sphere", T(Vector3(0, 0, -0.12), Vector3(0.22, 0.22, 0.32)), c1)
	b.add("sphere", T(Vector3(0, 0.02, -0.34), Vector3(0.22, 0.18, 0.16)), c2)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.1, 0.04, -0.37), Vector3(0.18, 0.2, 0.18)), g, true, 3.0)
		for k in 3:
			var z := -0.2 + k * 0.07
			b.seg(Vector3(sx * 0.06, -0.1, z), Vector3(sx * 0.14, -0.22, z - 0.06), 0.018, c2)
	var wc := Color(0.75, 0.9, 1.0, 0.28)
	var wl := _wing(0.85, 0.16, -1.0, wc, -6.0)
	wl.add("sphere", T(Vector3(-0.4, 0, 0.15), Vector3(0.8, 0.012, 0.15), Vector3(0, 8, 0)), wc)
	var wr := _wing(0.85, 0.16, 1.0, wc, 6.0)
	wr.add("sphere", T(Vector3(0.4, 0, 0.15), Vector3(0.8, 0.012, 0.15), Vector3(0, -8, 0)), wc)
	return {body = b.mesh(), wing_pivot = Vector3(0, 0.12, -0.12), wing_l = wl.mesh(), wing_r = wr.mesh()}
