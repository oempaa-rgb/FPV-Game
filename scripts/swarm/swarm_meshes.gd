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
	## Alles wordt t.o.v. dit punt gebouwd (handig voor losse lichaamsdelen met een eigen draaipunt).
	var off := Vector3.ZERO
	## Zolang dit een kleur heeft (alpha > 0) krijgt elk lichtgevend deel deze kleur: vijanden
	## hebben zo allemaal rode lichtjes (ogen, strepen, gloeiende achterlijven).
	static var glow_override := Color(0, 0, 0, 0)

	func add(kind: String, xf: Transform3D, col: Color, glow: bool = false, energy: float = 2.0) -> void:
		xf = Transform3D(xf.basis, xf.origin - off)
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
		if glow and glow_override.a > 0.0:
			# Rood, maar de helderheid van het origineel blijft (felle delen blijven fel)
			col = glow_override
			energy = minf(energy, 1.6)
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


## Kleur van alle lichtjes op vijanden.
const ENEMY_GLOW := Color(1.0, 0.02, 0.02)


static func T(pos: Vector3, scl: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)) * Basis.from_scale(scl), pos)


# ------------------------------------------------------------------ soorten

## Geeft {body, abdomen?, abd_pivot?, legs? (lijst), wing_l?, wing_r?, wing_pivot?}.
static func parts(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var d: Dictionary
	Builder.glow_override = ENEMY_GLOW
	match kind:
		"ant":
			d = _ant({c1 = Color(0.36, 0.1, 0.07), c2 = Color(0.13, 0.04, 0.04), g = Color(0.2, 1.0, 0.75)}, false)
		"flying_ant":
			d = _ant({c1 = Color(0.36, 0.1, 0.07), c2 = Color(0.13, 0.04, 0.04), g = Color(0.2, 1.0, 0.75)}, false)
			d.wing_l = _wing(0.72, 0.33, -1.0, Color(0.75, 0.90, 0.73), 12.0).mesh()
			d.wing_r = _wing(0.72, 0.33, 1.0, Color(0.75, 0.90, 0.73), 12.0).mesh()
			d.wing_pivot = Vector3(0, 0.39, 0.0)
		"shield_ant":
			d = _ant({c1 = Color(0.36, 0.1, 0.07), c2 = Color(0.13, 0.04, 0.04), g = Color(0.2, 1.0, 0.75)}, false)
			d.shield = _leaf_shield()
		"queen":
			d = _ant({c1 = Color(0.3, 0.08, 0.32), c2 = Color(0.1, 0.03, 0.12), g = Color(1.0, 0.3, 0.85)}, true)
		"spitter":
			d = _beetle({c1 = Color(0.1, 0.32, 0.14), c2 = Color(0.05, 0.12, 0.06), g = Color(0.6, 1.0, 0.15), eye = Color(1.0, 0.5, 0.1)}, false)
		"titan":
			d = _beetle({c1 = Color(0.12, 0.1, 0.1), c2 = Color(0.05, 0.04, 0.04), g = Color(1.0, 0.45, 0.08), eye = Color(1.0, 0.15, 0.05)}, true)
		"rocket_beetle":
			d = _rocket_beetle()
		"twig_aa":
			d = _twig_aa()
		"crossbow", "harpoon_launcher":
			d = _siege_bow(kind == "harpoon_launcher")
		"siege_laser":
			d = _siege_laser()
		"queen_larva":
			d = _queen_larva()
		"larva_generator":
			d = _larva_generator()
		"elite_wasp":
			d = _wasp({y = Color(0.94, 0.53, 0.10), k = Color(0.15, 0.06, 0.04), g = Color(0.95, 0.20, 0.1)}, true)
		"ant_catapult":
			d = _ant_catapult()
		"brood_carrier", "baby_beetle":
			d = _flying_beetle(kind == "brood_carrier")
		"sniper_spider":
			d = _sniper_cocoon()
		"fly":
			d = _fly()
		"wasp":
			d = _wasp({y = Color(1.0, 0.78, 0.08), k = Color(0.06, 0.05, 0.05), g = Color(1.0, 0.2, 0.7)}, false)
		"mother":
			d = _wasp({y = Color(0.85, 0.12, 0.08), k = Color(0.08, 0.03, 0.04), g = Color(1.0, 0.85, 0.2)}, true)
		"dragonfly":
			d = _dragonfly()
		"butterfly":
			d = _butterfly()
		"jumper":
			d = _jumper()
		"weaver":
			d = _weaver()
		"cricket":
			d = _cricket()
		"rat":
			d = _maniac_rat()
		"mouse":
			d = _rodent({fur = Color(0.55, 0.47, 0.38), belly = Color(0.85, 0.8, 0.72), skin = Color(0.95, 0.6, 0.62), tail = "rat", ear = 0.16})
		"squirrel":
			d = _rodent({fur = Color(0.62, 0.3, 0.12), belly = Color(0.92, 0.85, 0.75), skin = Color(0.35, 0.22, 0.18), tail = "bushy", ear = 0.1})
		"weakspot":
			# Gloeiende ring om de neus: hier doe je dubbele schade
			Builder.glow_override = Color(0, 0, 0, 0)
			var wb := Builder.new()
			wb.add("sphere", T(Vector3.ZERO, Vector3.ONE * 0.085), Color(1.0, 0.3, 0.7), true, 2.2)
			d = {body = wb.mesh()}
	Builder.glow_override = Color(0, 0, 0, 0)
	_cache[kind] = d
	return d


## Eén poot als losse mesh, met de heup in de oorsprong (zo kan hij los bewegen).
## knee/foot zijn t.o.v. de heup. Geeft ook een tweede, kleiner kniestuk voor spinnen.
static func _leg(knee: Vector3, foot: Vector3, t: float, col: Color, tip: Color, band: Color = Color(0, 0, 0, 0)) -> ArrayMesh:
	var b := Builder.new()
	b.seg(Vector3.ZERO, knee, t, col)
	b.seg(knee, foot, t * 0.8, col)
	b.add("lowsphere", T(Vector3.ZERO, Vector3.ONE * t * 1.5), col)
	b.add("lowsphere", T(knee, Vector3.ONE * t * 1.4), col if band.a == 0.0 else band)
	if band.a > 0.0:
		b.add("lowsphere", T(knee.lerp(foot, 0.5), Vector3.ONE * t * 1.15), band)
	b.add("lowsphere", T(foot, Vector3.ONE * t * 1.2), tip)
	return b.mesh()


## Zes (of acht) poten: lijst van {mesh, pos (heup), side, grp (welke helft van de pas), z}.
## zs = voet-posities voor/achter, hips = heup-z per poot, y = hoogte van het lijf.
## Twee losse kaken (links/rechts) met hun draaipunt aan de kop. Ze buigen als een tang naar
## binnen; bij een sprong klappen ze wijd open (zie SwarmEnemy._walk).
static func _jaws(x: float, y: float, z: float, ln: float, col: Color, g: Color) -> Array:
	var out: Array = []
	for sx: float in [-1.0, 1.0]:
		var jb := Builder.new()
		var piv := Vector3(sx * x, y, z)
		jb.off = piv
		var mid := piv + Vector3(sx * ln * 0.35, -0.01, -ln * 0.55)
		var tip := piv + Vector3(-sx * ln * 0.05, -0.03, -ln)
		jb.seg(piv, mid, ln * 0.2, col)
		jb.seg(mid, tip, ln * 0.14, col)
		jb.add("lowsphere", T(tip, Vector3.ONE * ln * 0.16), g, true, 3.0)
		out.append({mesh = jb.mesh(), pos = piv, side = sx})
	return out


static func _leg_set(y: float, hip_x: float, hips: Array, zs: Array, reach: float, knee_h: float, t: float,
		col: Color, tip: Color, band: Color = Color(0, 0, 0, 0), aerial_poses: bool = false) -> Array:
	var out: Array = []
	var n := zs.size()
	for side: float in [-1.0, 1.0]:
		for k in n:
			var hip := Vector3(side * hip_x, y, float(hips[k]))
			var zf: float = float(zs[k]) - float(hips[k])
			var r := reach * (1.0 if k != 0 and k != n - 1 else 0.92)
			var knee := Vector3(side * r * 0.55, knee_h, zf * 0.55)
			var foot := Vector3(side * r, -y, zf)
			# Om-en-om: links 0,2 + rechts 1,3 bewegen samen (driepoot- of vierpootgang)
			var grp := (k % 2 == 0) == (side < 0.0)
			var leg := {mesh = _leg(knee, foot, t, col, tip, band), pos = hip, side = side, grp = grp, k = k, n = n}
			if aerial_poses:
				# Cache several actual joint shapes, not scaled limbs or extra render nodes.
				# Front legs reach toward prey; rear legs trail from the push-off.
				var rank := float(k) / maxf(1.0, float(n - 1))
				var spread := 0.42 + 0.60 * sin(rank * PI)
				var aim := Vector3(side * spread, -0.10, lerpf(-1.0, 0.95, rank)).normalized()
				var l1 := knee.length()
				var l2 := (foot - knee).length()
				var ext_knee := aim * l1
				var ext_foot := ext_knee + (aim + Vector3.DOWN * 0.15).normalized() * l2
				var poses: Array[Mesh] = [leg.mesh]
				for step in range(1, 5):
					var blend := float(step) / 4.0
					var jk := knee.normalized().lerp(ext_knee.normalized(), blend).normalized() * l1
					var jf := jk + (foot - knee).normalized().lerp((ext_foot - ext_knee).normalized(), blend).normalized() * l2
					poses.append(_leg(jk, jf, t, col, tip, band))
				leg.jump_meshes = poses
				# In flight the femurs fold back and the lower legs curl under the thorax.
				var fk := Vector3(side * 0.42, -0.40, 0.70).normalized() * l1
				var ff := fk + Vector3(-side * 0.40, -0.18, 0.70).normalized() * l2
				leg.flight_mesh = _leg(fk, ff, t, col, tip, band)
			out.append(leg)
	return out


static func _ant(p: Dictionary, boss: bool) -> Dictionary:
	var b := Builder.new()
	var ab := Builder.new()
	var c1: Color = p.c1
	var c2: Color = p.c2
	var g: Color = p.g
	var y := 0.28
	# Achterlijf (los, zwiept mee bij het lopen) met gloeiende alien-streep
	var waist := Vector3(0, y, 0.12)
	ab.off = waist
	ab.add("sphere", T(Vector3(0, y + 0.05, 0.36), Vector3(0.38, 0.32, 0.5)), c1)
	ab.add("sphere", T(Vector3(0, y + 0.19, 0.36), Vector3(0.1, 0.06, 0.34)), g, true, 3.0)
	for k in 3:
		ab.add("sphere", T(Vector3(0, y + 0.05, 0.2 + k * 0.13), Vector3(0.39, 0.05, 0.06)), c2)
	ab.add("sphere", T(Vector3(0, y + 0.02, 0.6), Vector3(0.08, 0.06, 0.06)), g, true, 2.0)
	# Taille, borststuk, kop
	b.add("sphere", T(Vector3(0, y, 0.1), Vector3(0.1, 0.1, 0.12)), c2)
	b.add("sphere", T(Vector3(0, y + 0.02, -0.05), Vector3(0.2, 0.18, 0.3)), c1)
	b.add("sphere", T(Vector3(0, y + 0.06, -0.3), Vector3(0.28, 0.22, 0.27)), c1)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.105, y + 0.1, -0.36), Vector3(0.09, 0.09, 0.09)), g, true, 4.0)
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
			ab.add("sphere", T(Vector3(sx * 0.15, y + 0.1, 0.5), Vector3(0.12, 0.12, 0.14)), g, true, 2.5)
		for k in 4:
			ab.add("cone", T(Vector3(0, y + 0.2, 0.15 + k * 0.12), Vector3(0.05, 0.14, 0.05), Vector3(-30, 0, 0)), c2)
	return {body = b.mesh(), abdomen = ab.mesh(), abd_pivot = waist, jaws = _jaws(0.06, y - 0.02, -0.4, 0.2 if not boss else 0.24, c2, g),
		legs = _leg_set(y, 0.07, [-0.13, -0.05, 0.03], [-0.42, -0.04, 0.36], 0.46, 0.14, 0.035, c2, c2, Color(0, 0, 0, 0), true)}


static func _beetle(p: Dictionary, boss: bool, flying: bool = false) -> Dictionary:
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
	return {body = b.mesh(),
		legs = _leg_set(y, 0.14, [-0.2, 0.0, 0.2], [-0.55, 0.0, 0.55], 0.6, 0.12, 0.045, c2, c1, Color(0, 0, 0, 0), flying)}


## Takje met blad dat de werkmieren naar de bouwplaats dragen (één gedeelde mesh).
static func worker_bundle() -> Mesh:
	if not _cache.has("worker_bundle"):
		var b := Builder.new()
		b.seg(Vector3(-0.4, 0.02, 0.18), Vector3(0.42, 0.10, -0.2), 0.075, Color(0.45, 0.28, 0.12))
		b.add("lowsphere", T(Vector3(0.06, 0.10, -0.02), Vector3(0.42, 0.08, 0.65), Vector3(0, 28, 0)), Color(0.23, 0.57, 0.12))
		_cache["worker_bundle"] = {body = b.mesh()}
	return _cache["worker_bundle"].body


## Zware kever met twee raketbuizen op zijn pantser, geen baas-model.
static func _rocket_beetle() -> Dictionary:
	var p := _beetle({c1 = Color(0.22, 0.25, 0.16), c2 = Color(0.055, 0.085, 0.045), g = Color(1.0, 0.55, 0.15), eye = Color(1.0, 0.3, 0.1)}, false)
	var b := Builder.new()
	var dark := Color(0.12, 0.13, 0.10)
	var brass := Color(0.55, 0.35, 0.13)
	b.add("box", T(Vector3(0, -0.035, 0.04), Vector3(0.58, 0.13, 0.44)), dark)
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.235
		b.add("cyl", T(Vector3(x, 0.06, 0.0), Vector3(0.21, 0.64, 0.21), Vector3(-90, 0, 0)), dark)
		for z: float in [-0.22, 0.18]:
			b.add("cyl", T(Vector3(x, 0.06, z), Vector3(0.24, 0.075, 0.24), Vector3(-90, 0, 0)), brass)
		b.add("cyl", T(Vector3(x, 0.06, -0.33), Vector3(0.14, 0.025, 0.14), Vector3(-90, 0, 0)), Color(0.06, 0.03, 0.02))
		b.add("cone", T(Vector3(x, 0.06, -0.35), Vector3(0.10, 0.09, 0.10), Vector3(-90, 0, 0)), Color(1.0, 0.4, 0.08), true, 2.0)
		b.add("box", T(Vector3(x, 0.175, 0), Vector3(0.11, 0.025, 0.26)), Color(0.95, 0.57, 0.12))
	p.cannon = b.mesh()
	p.cannon_pivot = Vector3(0, 0.62, 0.08)
	return p


## Gebouwd van takjes, bladplaten, zaadjes en vezels; zonder metalen menselijk geschut.
static func _twig_aa() -> Dictionary:
	var b := Builder.new()
	var bark := Color(0.35, 0.18, 0.08)
	var pale := Color(0.62, 0.40, 0.19)
	var leaf := Color(0.20, 0.49, 0.11)
	var leaf2 := Color(0.30, 0.64, 0.16)
	var hub := Vector3(0, 0.79, 0)
	# Driehoekige steunen met secundaire diagonalen en vezels om de verbindingen.
	for i in 4:
		var a := i * TAU / 4.0 + 0.32
		var foot := Vector3(cos(a) * 0.62, 0.09, sin(a) * 0.62)
		var knee := foot * 0.53 + Vector3(0, 0.42, 0)
		b.seg(foot, knee, 0.105, bark)
		b.seg(knee, hub, 0.085, pale)
		b.seg(foot, Vector3(0, 0.23, 0), 0.08, bark)
		b.add("lowsphere", T(knee, Vector3.ONE * 0.17), pale)
		var lp := foot * 0.70 + Vector3(0, 0.15, 0)
		b.add("lowsphere", T(lp, Vector3(0.36, 0.08, 0.65), Vector3(25, rad_to_deg(-a), 0)), leaf if i % 2 == 0 else leaf2)
	b.add("lowsphere", T(Vector3(0, 0.18, 0), Vector3(0.73, 0.30, 0.73)), Color(0.24, 0.16, 0.07))
	b.add("cyl", T(Vector3(0, 0.82, 0), Vector3(0.35, 0.16, 0.35)), bark)
	for j in 3:
		b.add("cyl", T(Vector3(0, 0.74 + j * 0.045, 0), Vector3(0.33, 0.022, 0.33)), pale)
	var c := Builder.new()
	c.add("lowsphere", T(Vector3(0, 0.01, 0.04), Vector3(0.58, 0.26, 0.55)), leaf)
	# Holle riethalmen en bladkappen. De gloeiende zaadkernen verraden het schot.
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.15
		c.add("cyl", T(Vector3(x, 0.04, -0.20), Vector3(0.16, 0.68, 0.16), Vector3(-90, 0, 0)), pale)
		c.add("cyl", T(Vector3(x, 0.04, -0.52), Vector3(0.19, 0.08, 0.19), Vector3(-90, 0, 0)), bark)
		c.add("lowsphere", T(Vector3(x, 0.04, -0.57), Vector3.ONE * 0.09), Color(1.0, 0.5, 0.15), true, 2.0)
		c.add("lowsphere", T(Vector3(sx * 0.28, 0.035, -0.09), Vector3(0.10, 0.36, 0.54), Vector3(0, 0, sx * -25.0)), leaf2)
		c.seg(Vector3(sx * 0.28, 0.09, 0.14), Vector3(sx * 0.28, 0.09, -0.30), 0.025, pale)
	return {body = b.mesh(), cannon = c.mesh(), cannon_pivot = hub}


## Two visibly different twig-built bows: a compact recurve crossbow and a
## long harpoon launcher with a woven fibre spool and barbed leaf spear.
static func _siege_bow(harpoon: bool) -> Dictionary:
	var base := Builder.new()
	var bark := Color("#674327")
	var pale := Color("#b18753")
	var leaf := Color("#7d9d3e")
	var fibre := Color("#d6bd88")
	var hub := Vector3(0,0.87,0)
	for i in 4:
		var a := i*TAU/4+0.38
		var foot := Vector3(cos(a)*0.66,0.06,sin(a)*0.66)
		base.seg(foot,hub,0.11,bark)
		base.seg(foot,Vector3(0,0.27,0),0.075,pale)
		base.add("lowsphere",T(foot+Vector3.UP*0.08,Vector3(0.35,0.13,0.44)),leaf)
	base.add("cyl",T(hub,Vector3(0.34,0.16,0.34)),pale)
	var bow := Builder.new()
	var reach := 0.9 if harpoon else 0.58
	bow.seg(Vector3(0,0,0.51),Vector3(0,0,-reach),0.145,bark)
	bow.seg(Vector3(0,0.11,0.5),Vector3(0,0.11,-reach),0.065,pale)
	var width := 0.83 if harpoon else 0.72
	for sx: float in [-1,1]:
		var start := Vector3(0,0,-0.24)
		var elbow := Vector3(sx*width*0.67,0,-0.36)
		var tip := Vector3(sx*width,0,0.03)
		bow.seg(start,elbow,0.088,leaf)
		bow.seg(elbow,tip,0.075,bark)
		bow.seg(tip,Vector3(0,0.045,0.38),0.024,fibre)
	# Loaded bolt/harpoon head and its crossbar.
	bow.seg(Vector3(0,0.13,0.37),Vector3(0,0.13,-reach-0.18),0.055,pale)
	bow.add("cone",T(Vector3(0,0.13,-reach-0.12),Vector3(0.15,0.26,0.15),Vector3(-90,0,0)),Color("#e5c779"))
	if harpoon:
		for sx: float in [-1,1]:
			bow.seg(Vector3(0,0.13,-reach-0.14),Vector3(sx*0.16,0.13,-reach+0.07),0.045,leaf)
		bow.add("cyl",T(Vector3(0,0.0,0.50),Vector3(0.34,0.49,0.34),Vector3(0,0,90)),fibre)
		for i in 5:
			bow.add("cyl",T(Vector3((i-2)*0.08,0,0.50),Vector3(0.35,0.035,0.35),Vector3(0,0,90)),bark)
	return {body=base.mesh(),cannon=bow.mesh(),cannon_pivot=hub}


## Large, naturally engineered seed-lens cannon on a lattice of twigs.
static func _siege_laser() -> Dictionary:
	var b := Builder.new()
	var bark := Color(0.35, 0.20, 0.09)
	var pale := Color(0.65, 0.45, 0.23)
	var leaf := Color(0.26, 0.52, 0.12)
	var hub := Vector3(0, 1.14, 0)
	for i in 6:
		var a := i * TAU / 6.0
		var foot := Vector3(cos(a) * 0.67, 0.05, sin(a) * 0.67)
		var upper := Vector3(cos(a) * 0.22, 1.08, sin(a) * 0.22)
		var next := Vector3(cos(a + TAU / 6.0) * 0.67, 0.05, sin(a + TAU / 6.0) * 0.67)
		b.seg(foot, upper, 0.085, bark)
		b.seg(next, upper, 0.06, pale)
		b.seg(foot, next, 0.08, bark)
		b.add("lowsphere", T(foot.lerp(upper, 0.36), Vector3(0.30, 0.06, 0.62), Vector3(55, -rad_to_deg(a), 0)), leaf)
		b.add("lowsphere", T(upper, Vector3.ONE * 0.14), pale)
	b.add("cyl", T(Vector3(0, 1.04, 0), Vector3(0.61, 0.2, 0.61)), bark)
	var c := Builder.new()
	c.add("lowsphere", T(Vector3(0, 0, 0.24), Vector3(0.62, 0.52, 0.75)), leaf)
	c.add("cyl", T(Vector3(0, 0, -0.39), Vector3(0.42, 1.35, 0.42), Vector3(-90, 0, 0)), pale)
	for k in 5:
		c.add("cyl", T(Vector3(0, 0, 0.13 - k * 0.27), Vector3(0.49 - k * 0.025, 0.09, 0.49 - k * 0.025), Vector3(-90, 0, 0)), bark)
	for side: float in [-1.0, 1.0]:
		c.seg(Vector3(side * 0.37, 0, 0.31), Vector3(side * 0.24, 0, -0.93), 0.055, bark)
		c.add("lowsphere", T(Vector3(side * 0.30, 0.08, -0.12), Vector3(0.13, 0.40, 0.78), Vector3(0, 0, side * -22)), leaf)
	c.add("cyl", T(Vector3(0, 0, -1.06), Vector3(0.57, 0.15, 0.57), Vector3(-90, 0, 0)), bark)
	c.add("sphere", T(Vector3(0, 0, -1.15), Vector3(0.38, 0.38, 0.16)), Color(0.95, 0.2, 0.05), true, 4.5)
	return {body = b.mesh(), cannon = c.mesh(), cannon_pivot = hub}


## The immobile, fleshy larva is visible above the castle walls.
static func _queen_larva() -> Dictionary:
	var b := Builder.new()
	var skin := Color(0.78, 0.78, 0.44)
	var fold := Color(0.41, 0.49, 0.15)
	for i in 8:
		var z := -0.63 + i * 0.19
		var r := 0.39 + 0.13 * sin(float(i) / 7.0 * PI)
		b.add("sphere", T(Vector3(0, r * 0.89, z), Vector3(r * 2.0, r * 1.8, 0.40)), skin.lerp(Color(0.52, 0.75, 0.26), float(i) / 10.0))
		if i > 0:
			b.add("sphere", T(Vector3(0, r * 0.85, z - 0.1), Vector3(r * 1.96, r * 1.65, 0.075)), fold)
		for side: float in [-1.0, 1.0]:
			b.add("lowsphere", T(Vector3(side * r * 0.85, r * 1.05, z), Vector3(0.11, 0.10, 0.12)), Color(0.6, 1.0, 0.2), true, 1.4)
	b.add("sphere", T(Vector3(0, 0.43, -0.83), Vector3(0.72, 0.68, 0.60)), Color(0.40, 0.27, 0.12))
	for side: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(side * 0.21, 0.51, -1.03), Vector3(0.20, 0.22, 0.14)), Color(0.95, 0.18, 0.02), true, 2.5)
		b.seg(Vector3(side * 0.21, 0.65, -0.9), Vector3(side * 0.37, 0.93, -1.04), 0.035, fold)
	b.add("sphere", T(Vector3(0, 0.30, -1.10), Vector3(0.37, 0.26, 0.15)), Color(0.10, 0.025, 0.015))
	var mandibles: Array = []
	for side: float in [-1.0, 1.0]:
		var j := Builder.new()
		j.seg(Vector3.ZERO, Vector3(side * 0.10, -0.07, -0.23), 0.13, Color(0.38, 0.19, 0.10))
		j.seg(Vector3(side * 0.10, -0.07, -0.23), Vector3(-side * 0.08, -0.09, -0.29), 0.095, Color(0.94, 0.82, 0.48))
		mandibles.append({mesh = j.mesh(), pos = Vector3(side * 0.19, 0.32, -1.05), side = side})
	return {body = b.mesh(), jaws = mandibles, rage_wings = {
		wing_l = _wing(1.67, 0.65, -1.0, Color(0.95, 0.76, 0.45, 0.55), -18.0).mesh(),
		wing_r = _wing(1.67, 0.65, 1.0, Color(0.95, 0.76, 0.45, 0.55), 18.0).mesh(),
		wing_pivot = Vector3(0, 0.85, 0.15)}}


## A leaf cradle strapped to a grass blade, holding a luminous shield crystal.
static func _larva_generator() -> Dictionary:
	Builder.glow_override = Color(0, 0, 0, 0)
	var b := Builder.new()
	var bark := Color(0.35, 0.20, 0.09)
	var leaf := Color(0.26, 0.53, 0.15)
	for side: float in [-1.0, 1.0]:
		b.seg(Vector3(side * 0.37, 0.0, -0.5), Vector3(side * 0.31, 0.48, 0.5), 0.15, bark)
		b.add("lowsphere", T(Vector3(side * 0.33, 0.2, 0), Vector3(0.46, 0.24, 1.18), Vector3(0, 0, side * 33.0)), leaf)
		b.seg(Vector3(side * 0.38, 0.08, -0.47), Vector3(side * 0.36, 0.2, 0.47), 0.10, Color(0.76, 0.57, 0.29))
	for z: float in [-0.38, 0.38]:
		b.seg(Vector3(-0.49, 0.06, z), Vector3(0.49, 0.06, z), 0.16, bark)
	b.add("sphere", T(Vector3(0, 0.32, 0), Vector3(0.46, 0.48, 0.48)), Color(0.10, 0.85, 1.0), true, 3.0)
	b.add("cyl", T(Vector3(0, 0.21, 0), Vector3(0.8, 0.11, 0.8)), Color(0.15, 0.68, 0.78))
	return {body = b.mesh()}


## Cached fortress geometry in metre-like units; individual twigs, cord lashings,
## leaf roofs and organic crenellations, with a large open courtyard and gateway.
static func ant_castle() -> ArrayMesh:
	if _cache.has("ant_castle"):
		return _cache["ant_castle"].body
	var b := Builder.new()
	var bark := Color(0.34, 0.19, 0.08)
	var pale := Color(0.57, 0.36, 0.16)
	var leaf := Color(0.24, 0.50, 0.10)
	var leaf2 := Color(0.38, 0.63, 0.15)
	for side: float in [-1.0, 1.0]:
		for i in 17:
			var q := -8.0 + i
			var h := 3.5 + 0.5 * sin(i * 2.3)
			b.seg(Vector3(side * 9.0, 0, q), Vector3(side * 9.0 + 0.12 * sin(i), h, q), 0.48, bark.lerp(pale, float(i % 3) * 0.17))
			# The front wall leaves an entrance 5 m wide.
			if side > 0.0 and absf(q) < 3.0:
				continue
			b.seg(Vector3(q, 0, side * 9.0), Vector3(q, h, side * 9.0 + 0.12 * cos(i)), 0.48, bark.lerp(pale, float(i % 3) * 0.17))
		for y: float in [1.0, 2.9]:
			b.seg(Vector3(side * 9.0, y, -9.0), Vector3(side * 9.0, y, 9.0), 0.32, pale)
			if side < 0.0:
				b.seg(Vector3(-9.0, y, side * 9.0), Vector3(9.0, y, side * 9.0), 0.32, pale)
			else:
				for sx: float in [-1.0, 1.0]:
					b.seg(Vector3(sx * 3.0, y, 9.0), Vector3(sx * 9.0, y, 9.0), 0.32, pale)
		for i in 7:
			var z := -7.5 + i * 2.5
			b.add("lowsphere", T(Vector3(side * 9.0, 3.45, z), Vector3(2.4, 0.24, 2.65), Vector3(0, 0, side * 28)), leaf if i % 2 == 0 else leaf2)
		for sz: float in [-1.0, 1.0]:
			var pos := Vector3(side * 9.0, 0, sz * 9.0)
			# Tower cage, roof and a platform for the actual turret enemy.
			for i in 10:
				var a := i * TAU / 10.0
				var off := Vector3(cos(a), 0, sin(a)) * 1.7
				b.seg(pos + off, pos + off * 0.72 + Vector3.UP * 5.2, 0.52, bark if i % 2 == 0 else pale)
			for y: float in [1.0, 3.2, 5.1]:
				b.add("cyl", T(pos + Vector3.UP * y, Vector3(3.65, 0.20, 3.65)), bark)
			b.add("cyl", T(pos + Vector3.UP * 5.35, Vector3(3.35, 0.45, 3.35)), pale)
			for i in 6:
				var a := i * TAU / 6.0
				var off := Vector3(cos(a), 0, sin(a))
				b.add("lowsphere", T(pos + off * 1.55 + Vector3.UP * 4.65, Vector3(2.3, 0.22, 1.8), Vector3(35, -rad_to_deg(a), 0)), leaf2 if i % 2 else leaf)
	# Raised woven nest for the giant queen.
	b.add("cyl", T(Vector3(0, 0.65, 0), Vector3(10.5, 1.3, 10.5)), bark)
	for i in 16:
		var a := i * TAU / 16.0
		var off := Vector3(cos(a), 0, sin(a))
		b.seg(off * 5.5 + Vector3.UP * 0.15, off * 3.2 + Vector3.UP * 1.6, 0.32, pale)
		b.add("lowsphere", T(off * 4.2 + Vector3.UP * 1.15, Vector3(3.2, 0.25, 4.3), Vector3(15, -rad_to_deg(a), 0)), leaf if i % 2 == 0 else leaf2)
	var mesh := b.mesh()
	_cache["ant_castle"] = {body = mesh}
	return mesh


static func _leaf_shield() -> Mesh:
	var b := Builder.new()
	b.add("lowsphere", T(Vector3(0, 0.65, -0.52), Vector3(1.45, 1.22, 0.14), Vector3(-12, 0, 0)), Color(0.24, 0.56, 0.12))
	b.seg(Vector3(0, 0.12, -0.61), Vector3(0, 1.20, -0.65), 0.045, Color(0.68, 0.79, 0.23))
	for i in 4:
		var y := 0.32 + float(i) * 0.18
		for side: float in [-1.0, 1.0]:
			b.seg(Vector3(0, y, -0.61), Vector3(side * 0.48, y + 0.12, -0.60), 0.025, Color(0.48, 0.67, 0.19))
	return b.mesh()


static func _ant_catapult() -> Dictionary:
	var b := Builder.new()
	var bark := Color(0.37, 0.20, 0.09)
	var straw := Color(0.67, 0.46, 0.22)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(side * 0.55, 0.12, 0.65)
		var c := Vector3(side * 0.55, 0.12, -0.65)
		var peak := Vector3(side * 0.4, 0.78, 0)
		b.seg(a, c, 0.16, bark)
		b.seg(a, peak, 0.12, bark)
		b.seg(c, peak, 0.12, bark)
		b.add("lowsphere", T(a, Vector3(0.5, 0.12, 0.65)), Color(0.28, 0.46, 0.14))
	b.seg(Vector3(-0.56, 0.75, 0), Vector3(0.56, 0.75, 0), 0.15, straw)
	var arm := Builder.new()
	arm.seg(Vector3(0, 0, -0.4), Vector3(0, 0.08, 0.95), 0.13, straw)
	arm.add("lowsphere", T(Vector3(0, 0.09, 0.92), Vector3(0.56, 0.12, 0.58)), Color(0.29, 0.56, 0.16))
	arm.add("lowsphere", T(Vector3(0, 0.21, 0.92), Vector3(0.3, 0.32, 0.35)), Color(0.94, 0.50, 0.15), true, 1.7)
	return {body = b.mesh(), cannon = arm.mesh(), cannon_pivot = Vector3(0, 0.75, 0)}


## Een gesloten blad-zijdecocon met een beweegbare biologische schietbuis.
static func _sniper_cocoon() -> Dictionary:
	var h := Builder.new()
	var silk := Color(0.74, 0.71, 0.48)
	var dark := Color(0.38, 0.35, 0.20)
	var leaf := Color(0.35, 0.49, 0.19)
	# De voet van de cocon zit tegen de grasspriet, geen losse poten of zichtbare spin.
	h.add("lowsphere", T(Vector3(0, 0.10, 0.06), Vector3(1.05, 0.26, 1.65)), dark)
	h.add("sphere", T(Vector3(0, 0.55, 0.03), Vector3(1.15, 1.15, 1.70)), silk)
	h.add("lowsphere", T(Vector3(0, 0.56, 0.53), Vector3(0.98, 1.08, 0.75)), leaf)
	# Gesponnen vezels sluiten het omhulsel rond de kern.
	for k in 7:
		var z := -0.62 + float(k) * 0.20
		var rr := sqrt(maxf(0.22, 1.0 - pow(z / 0.88, 2.0)))
		h.add("lowsphere", T(Vector3(0, 0.55, z), Vector3(1.17 * rr, 1.19 * rr, 0.10), Vector3(0, 0, float(k % 2) * 11.0)), dark.lerp(silk, 0.45))
	# Kleine wortel-/bladklemmen verankeren de cocon op de spriet.
	for side: float in [-1.0, 1.0]:
		h.seg(Vector3(side * 0.64, -0.02, -0.52), Vector3(side * 0.38, 0.38, -0.23), 0.11, leaf)
		h.seg(Vector3(side * 0.65, -0.02, 0.54), Vector3(side * 0.38, 0.40, 0.27), 0.11, leaf)
	# Donkere draaikraag en lange organische naaldloop met gloeiend richtoog.
	var cannon := Builder.new()
	cannon.add("sphere", T(Vector3.ZERO, Vector3(0.46, 0.40, 0.48)), dark)
	cannon.add("cyl", T(Vector3(0, 0, -0.40), Vector3(0.22, 0.82, 0.22), Vector3(-90, 0, 0)), leaf)
	cannon.add("cyl", T(Vector3(0, 0, -0.78), Vector3(0.29, 0.14, 0.29), Vector3(-90, 0, 0)), dark)
	cannon.add("lowsphere", T(Vector3(0, 0, -0.87), Vector3(0.13, 0.13, 0.13)), Color(1.0, 0.16, 0.05), true, 3.5)
	return {body = h.mesh(), cannon = cannon.mesh(), cannon_pivot = Vector3(0, 1.08, -0.20)}

static func _flying_beetle(large: bool) -> Dictionary:
	var d := _beetle({c1 = Color(0.22, 0.30, 0.13), c2 = Color(0.07, 0.14, 0.06), g = Color(0.8, 1.0, 0.25), eye = Color(1.0, 0.45, 0.12)}, false, true)
	var col := Color(0.7, 0.9, 0.75, 0.45)
	var span := 1.42 if large else 0.93
	d.wing_pivot = Vector3(0, 0.62, 0.08)
	d.wing_l = _wing(span, 0.38, -1.0, col, -15.0).mesh()
	d.wing_r = _wing(span, 0.38, 1.0, col, 15.0).mesh()
	if large:
		var sacs := Builder.new()
		for i in 5:
			var a := TAU * float(i) / 5.0
			sacs.add("lowsphere", T(Vector3(cos(a) * 0.34, 0.68, 0.23 + sin(a) * 0.25), Vector3(0.25, 0.30, 0.27)), Color(0.78, 0.85, 0.36), true, 1.3)
		d.hut = sacs.mesh()
	return d


static func _wing(wlen: float, w: float, side: float, col: Color, angle: float) -> Builder:
	var b := Builder.new()
	b.add("sphere", T(Vector3(side * wlen * 0.5, 0, 0), Vector3(wlen, 0.012, w), Vector3(0, side * angle, 0)), col)
	# Nerven
	b.seg(Vector3(0, 0.004, 0), Vector3(side * wlen * 0.95, 0.004, -w * 0.1 + sin(deg_to_rad(side * angle)) * wlen * -0.5), 0.008, Color(0.1, 0.12, 0.15, 0.8))
	return b


## Vlinder: slank behaard lijf, voelsprieten met knopjes, vier grote vleugels met gloeiende ogen.
static func _butterfly() -> Dictionary:
	var b := Builder.new()
	var body := Color(0.12, 0.09, 0.08)
	var fuzz := Color(0.35, 0.25, 0.18)
	for k in 5:
		b.add("sphere", T(Vector3(0, 0, 0.05 + k * 0.11), Vector3(0.13 - k * 0.012, 0.13 - k * 0.012, 0.14)), body if k % 2 == 0 else fuzz)
	b.add("sphere", T(Vector3(0, 0.01, -0.12), Vector3(0.17, 0.16, 0.24)), fuzz)
	b.add("sphere", T(Vector3(0, 0.02, -0.3), Vector3(0.14, 0.13, 0.13)), body)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.06, 0.04, -0.34), Vector3(0.07, 0.08, 0.07)), Color(0.1, 0.9, 0.6), true, 4.0)
		b.seg(Vector3(sx * 0.03, 0.08, -0.36), Vector3(sx * 0.16, 0.3, -0.6), 0.008, body)
		b.add("sphere", T(Vector3(sx * 0.16, 0.3, -0.6), Vector3.ONE * 0.035), Color(1.0, 0.8, 0.3), true, 3.0)
		for k in 3:
			var z := -0.18 + k * 0.08
			b.seg(Vector3(sx * 0.05, -0.06, z), Vector3(sx * 0.13, -0.2, z + 0.03), 0.012, body)
	# Opgerolde roltong
	b.seg(Vector3(0, -0.04, -0.38), Vector3(0, -0.12, -0.42), 0.012, body)
	var wl := _bwing(-1.0)
	var wr := _bwing(1.0)
	return {body = b.mesh(), wing_pivot = Vector3(0, 0.07, -0.1), wing_l = wl.mesh(), wing_r = wr.mesh()}


static func _bwing(side: float) -> Builder:
	var b := Builder.new()
	var orange := Color(1.0, 0.5, 0.1)
	var black := Color(0.06, 0.04, 0.04)
	var white := Color(0.95, 0.92, 0.85)
	# Voorvleugel (groot, naar voren) en achtervleugel (rond, naar achteren); zwarte rand
	b.add("sphere", T(Vector3(side * 0.42, 0.0, -0.12), Vector3(0.86, 0.014, 0.52), Vector3(0, side * 22, 0)), black)
	b.add("sphere", T(Vector3(side * 0.4, 0.004, -0.11), Vector3(0.74, 0.016, 0.42), Vector3(0, side * 22, 0)), orange)
	b.add("sphere", T(Vector3(side * 0.3, 0.0, 0.24), Vector3(0.56, 0.014, 0.5), Vector3(0, side * -20, 0)), black)
	b.add("sphere", T(Vector3(side * 0.29, 0.004, 0.23), Vector3(0.46, 0.016, 0.4), Vector3(0, side * -20, 0)), orange.darkened(0.15))
	# Oogvlekken (gloeien) en witte stippen langs de rand
	b.add("sphere", T(Vector3(side * 0.5, 0.012, -0.12), Vector3(0.16, 0.01, 0.14)), black)
	b.add("sphere", T(Vector3(side * 0.5, 0.016, -0.12), Vector3(0.09, 0.01, 0.08)), Color(0.3, 0.8, 1.0), true, 4.0)
	b.add("sphere", T(Vector3(side * 0.33, 0.016, 0.26), Vector3(0.08, 0.01, 0.07)), Color(1.0, 0.3, 0.4), true, 4.0)
	for k in 5:
		var a := deg_to_rad(-60.0 + k * 22.0)
		b.add("sphere", T(Vector3(side * (0.42 + cos(a) * 0.38), 0.016, -0.12 + sin(a) * 0.2), Vector3.ONE * 0.04 * Vector3(1, 0.3, 1)), white)
	# Aders
	for k in 3:
		b.seg(Vector3(side * 0.02, 0.018, -0.06), Vector3(side * 0.75, 0.018, -0.32 + k * 0.14), 0.006, black)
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
		# Raketstekels: twee nette rijen op de rug (de baas schiet ze af)
		for k in 3:
			for sx: float in [-1.0, 1.0]:
				b.add("cone", T(Vector3(sx * 0.08, 0.17, -0.3 + k * 0.1), Vector3(0.03, 0.12, 0.03), Vector3(-40, 0, sx * -12)), g, true, 3.0)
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


## Springspin: harig, gestreept, met twee enorme gloeiende ogen voorop. Loopt in schokjes en springt.
static func _jumper() -> Dictionary:
	var b := Builder.new()
	var ab := Builder.new()
	var c1 := Color(0.09, 0.07, 0.07)
	var c2 := Color(0.22, 0.16, 0.12)
	var wht := Color(0.85, 0.82, 0.75)
	var g := Color(0.2, 1.0, 0.85)
	var y := 0.24
	var waist := Vector3(0, y + 0.02, 0.08)
	ab.off = waist
	ab.add("sphere", T(Vector3(0, y + 0.07, 0.3), Vector3(0.4, 0.34, 0.46)), c1)
	# Witte vlekken en een oranje band (net als een echte springspin)
	ab.add("sphere", T(Vector3(0, y + 0.2, 0.2), Vector3(0.22, 0.06, 0.08)), Color(1.0, 0.5, 0.15), true, 1.5)
	for sx: float in [-1.0, 1.0]:
		ab.add("sphere", T(Vector3(sx * 0.09, y + 0.19, 0.34), Vector3(0.08, 0.05, 0.07)), wht)
		ab.add("sphere", T(Vector3(sx * 0.07, y + 0.15, 0.45), Vector3(0.06, 0.04, 0.05)), wht)
	for k in 6:
		var a := k * 1.05
		ab.add("cone", T(Vector3(sin(a) * 0.16, y + 0.17, 0.22 + cos(a) * 0.12), Vector3(0.015, 0.07, 0.015), Vector3(-20, 0, sin(a) * -30)), c2)
	# Kopborststuk: hoekig en hoog voorop
	b.add("sphere", T(Vector3(0, y + 0.06, -0.1), Vector3(0.38, 0.27, 0.38)), c1)
	b.add("sphere", T(Vector3(0, y + 0.15, -0.12), Vector3(0.3, 0.1, 0.3)), c2)
	b.add("box", T(Vector3(0, y + 0.12, -0.06), Vector3(0.18, 0.02, 0.02)), wht)
	for sx: float in [-1.0, 1.0]:
		# Grote voorogen, kleine zij-ogen, gloeiende kaken
		b.add("sphere", T(Vector3(sx * 0.07, y + 0.08, -0.27), Vector3(0.12, 0.12, 0.08)), g, true, 5.0)
		b.add("sphere", T(Vector3(sx * 0.07, y + 0.08, -0.255), Vector3(0.135, 0.135, 0.08)), c1)
		b.add("sphere", T(Vector3(sx * 0.15, y + 0.1, -0.22), Vector3(0.05, 0.05, 0.05)), g, true, 3.0)
		b.add("sphere", T(Vector3(sx * 0.13, y + 0.17, -0.12), Vector3(0.04, 0.04, 0.04)), g, true, 2.0)
		b.add("sphere", T(Vector3(sx * 0.045, y - 0.03, -0.27), Vector3(0.07, 0.1, 0.07)), Color(0.15, 0.6, 0.55), true, 1.5)
		# Tasters met witte puntjes
		b.seg(Vector3(sx * 0.08, y - 0.02, -0.26), Vector3(sx * 0.12, y + 0.02, -0.38), 0.022, c2)
		b.add("lowsphere", T(Vector3(sx * 0.12, y + 0.02, -0.39), Vector3.ONE * 0.05), wht)
	return {body = b.mesh(), abdomen = ab.mesh(), abd_pivot = waist, jaws = _jaws(0.05, y - 0.05, -0.3, 0.2, c2, g),
		legs = _leg_set(y, 0.1, [-0.2, -0.12, -0.04, 0.04], [-0.48, -0.2, 0.12, 0.4], 0.5, 0.2, 0.042, c1, wht, wht, true)}


## Krekel: lang groen-bruin lijf, grote springpoten achter, lange sprieten en een gloeiende
## raketbuis op de rug (alien-krekel die vanaf een grasspriet raketten afvuurt).
static func _cricket() -> Dictionary:
	var b := Builder.new()
	var c1 := Color(0.22, 0.3, 0.1)
	var c2 := Color(0.1, 0.13, 0.05)
	var g := Color(1.0, 0.5, 0.1)
	var y := 0.22
	# Achterlijf, borststuk, kop
	b.add("sphere", T(Vector3(0, y + 0.02, 0.22), Vector3(0.3, 0.26, 0.55)), c1)
	for k in 4:
		b.add("sphere", T(Vector3(0, y + 0.02, 0.06 + k * 0.1), Vector3(0.31, 0.04, 0.05)), c2)
	b.add("sphere", T(Vector3(0, y + 0.06, -0.1), Vector3(0.28, 0.26, 0.28)), c1)
	b.add("sphere", T(Vector3(0, y + 0.05, -0.3), Vector3(0.24, 0.27, 0.22)), c1)
	# Vleugels plat op de rug
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.06, y + 0.15, 0.2), Vector3(0.14, 0.04, 0.6)), c2)
		# Ogen
		b.add("sphere", T(Vector3(sx * 0.1, y + 0.12, -0.35), Vector3(0.07, 0.08, 0.07)), g, true, 4.0)
		# Lange sprieten naar achteren gebogen
		var a0 := Vector3(sx * 0.05, y + 0.16, -0.4)
		var a1 := Vector3(sx * 0.18, y + 0.42, -0.62)
		var a2 := Vector3(sx * 0.32, y + 0.55, -0.4)
		b.seg(a0, a1, 0.014, c2)
		b.seg(a1, a2, 0.01, c2)
		# Grote springpoten: dij schuin omhoog naar achteren, scheen terug naar voren
		var hip := Vector3(sx * 0.15, y, 0.05)
		var knee := Vector3(sx * 0.24, y + 0.32, 0.45)
		var foot := Vector3(sx * 0.26, 0.0, 0.25)
		b.add("sphere", T((hip + knee) * 0.5, Vector3(0.09, 0.09, 0.46), Vector3(-36, 0, 0)), c1)
		b.seg(knee, foot, 0.035, c2)
		b.add("lowsphere", T(knee, Vector3.ONE * 0.07), c2)
	# Raketbuis op de rug met een gloeiende mond
	b.add("cyl", T(Vector3(0, y + 0.24, 0.02), Vector3(0.11, 0.36, 0.11), Vector3(-80, 0, 0)), Color(0.35, 0.35, 0.38))
	b.add("cyl", T(Vector3(0, y + 0.27, -0.16), Vector3(0.08, 0.02, 0.08), Vector3(-80, 0, 0)), g, true, 5.0)
	return {body = b.mesh(), legs = _leg_set(y, 0.08, [-0.28, -0.12], [-0.42, -0.15], 0.3, 0.12, 0.025, c2, c2)}


## Knaagdier-eindbaas (rat, muis, eekhoorn): groot vachtlijf, kop met snuit en een roze neus
## (de zwakke plek), oren, snorharen, vier pootjes en een staart.
## nose = waar de neus zit (modelruimte), zodat het spel daar de zwakke plek kan neerzetten.
## Reuzenrat (golf 10): gemuteerde rioolrat. Gebochelde gespierde schouders, benige rugstekels,
## schurftige plukken vacht, open ribben, littekens met hechtingen, een halsband met pinnen,
## uitpuilende bloeddoorlopen ogen, open bek met scheve knaagtanden en kwijl, gescheurde oren.
## De klauwen zitten AAN de poten (in de pootmesh), zodat ze meebewegen met lopen en meppen.
static func _maniac_rat() -> Dictionary:
	var b := Builder.new()
	# Vieze rioolrat: zwart/grijsbruine vacht, vaal-roze huid op oren, snuit, poten en staart
	var skin := Color(0.115, 0.098, 0.088)
	var dark := Color(0.045, 0.04, 0.038)
	var fur := Color(0.32, 0.27, 0.22)
	var pinkish := Color(0.52, 0.36, 0.35)
	var bone := Color(0.88, 0.82, 0.66)
	var metal := Color(0.22, 0.22, 0.25)
	var black := Color(0.03, 0.02, 0.03)
	var y := 0.34
	# Lijf: laag achterwerk, dikke buik, hoge gespierde bult op de schouders, nek naar voren
	b.add("sphere", T(Vector3(0, y + 0.08, 0.3), Vector3(0.5, 0.46, 0.5)), skin)
	b.add("sphere", T(Vector3(0, y + 0.1, 0.04), Vector3(0.54, 0.52, 0.62)), skin)
	b.add("sphere", T(Vector3(0, y - 0.02, 0.02), Vector3(0.44, 0.36, 0.56)), dark.lerp(skin, 0.5))
	b.add("sphere", T(Vector3(0, y + 0.24, -0.16), Vector3(0.62, 0.54, 0.46)), skin)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.17, y + 0.14, -0.2), Vector3(0.24, 0.3, 0.3)), skin)
	b.add("sphere", T(Vector3(0, y + 0.16, -0.38), Vector3(0.36, 0.34, 0.3)), skin)
	# Kop, laag en vooruit
	b.add("sphere", T(Vector3(0, y + 0.13, -0.54), Vector3(0.38, 0.34, 0.38)), skin)
	b.add("sphere", T(Vector3(0, y + 0.07, -0.74), Vector3(0.24, 0.2, 0.34), Vector3(-6, 0, 0)), skin)
	b.add("sphere", T(Vector3(0, y + 0.07, -0.83), Vector3(0.16, 0.13, 0.14)), pinkish.darkened(0.15))
	# Open bek: bovenkaak, donkere keel, onderkaak omlaag
	b.add("sphere", T(Vector3(0, y - 0.01, -0.7), Vector3(0.2, 0.1, 0.28)), Color(0.3, 0.03, 0.06))
	b.add("sphere", T(Vector3(0, y - 0.07, -0.66), Vector3(0.19, 0.08, 0.28), Vector3(16, 0, 0)), dark)
	var nose := Vector3(0, y + 0.1, -0.9)
	b.add("sphere", T(nose, Vector3(0.11, 0.09, 0.09)), black)
	b.add("sphere", T(nose + Vector3(-0.025, 0.03, -0.03), Vector3(0.03, 0.02, 0.02)), Color(0.9, 0.9, 0.9))
	# Twee enorme gele knaagtanden (scheef) + rij scherpe ondertanden + hoektanden
	for sx: float in [-1.0, 1.0]:
		# Knaagtand: bovenkant zit in de snuitpunt, steekt schuin omlaag uit de bek
		b.add("box", T(Vector3(sx * 0.019, y - 0.015, -0.855), Vector3(0.032, 0.1, 0.022), Vector3(12, 0, sx * -3.0)), Color(0.85, 0.72, 0.38))
		b.add("cone", T(Vector3(sx * 0.085, y - 0.06, -0.76), Vector3(0.03, 0.1, 0.03), Vector3(180, 0, sx * -12)), bone)
		for k in 3:
			b.add("cone", T(Vector3(sx * (0.03 + k * 0.03), y - 0.08, -0.74 + k * 0.03), Vector3(0.022, 0.06, 0.022), Vector3(10, 0, 0)), bone)
	# Ogen: uitpuilend, ongelijk, bloeddoorlopen; boze wenkbrauwrichel erboven
	for sx: float in [-1.0, 1.0]:
		var er := 0.16 if sx < 0.0 else 0.12
		var ep := Vector3(sx * 0.13, y + 0.25, -0.64)
		b.add("sphere", T(ep, Vector3.ONE * er), Color(0.9, 0.85, 0.66))
		var lk := Vector3(sx * 0.015, -0.01, -er * 0.46)
		b.add("sphere", T(ep + lk, Vector3(er * 0.5, er * 0.5, er * 0.2)), Color(0.95, 0.75, 0.08))
		b.add("sphere", T(ep + lk * 1.06, Vector3(er * 0.24, er * 0.36, er * 0.12)), Color(0.02, 0.02, 0.02))
		b.add("sphere", T(ep + lk * 1.1, Vector3(er * 0.08, er * 0.1, er * 0.06)), Color(1.0, 0.1, 0.05), true, 4.0)
		for k in 4:
			var a := k * 1.4 + (0.6 if sx > 0 else 0.0)
			var v0 := ep + Vector3(cos(a) * er * 0.48, sin(a) * er * 0.48, -er * 0.12)
			b.seg(v0, v0.lerp(ep + lk, 0.45), 0.005, Color(0.85, 0.08, 0.08))
		b.add("sphere", T(ep + Vector3(sx * 0.01, er * 0.62, -0.01), Vector3(er * 1.7, er * 0.5, er * 1.3), Vector3(0, 0, sx * 24)), skin)
	# Gescheurde oren met borstelharen
	for sx: float in [-1.0, 1.0]:
		var oc := Vector3(sx * 0.25, y + 0.44, -0.44)
		var orot := Vector3(-10, sx * 30, sx * -20)
		b.add("sphere", T(oc, Vector3(0.36, 0.36, 0.05), orot), skin)
		b.add("sphere", T(oc + Vector3(0, -0.01, -0.02), Vector3(0.26, 0.26, 0.04), orot), pinkish)
		# Snorharen
		for k in 3:
			var w0 := Vector3(sx * 0.08, y + 0.08, -0.84)
			b.seg(w0, w0 + Vector3(sx * 0.22, (k - 1) * 0.05, 0.02 + k * 0.03), 0.005, Color(0.15, 0.12, 0.12))
	# Donkere vieze vlekken en lichtere grijze plukken
	for k in 9:
		var a := k * 2.1
		b.add("sphere", T(Vector3(sin(a) * 0.24, y + 0.12 + cos(a * 1.3) * 0.1, -0.15 + k * 0.07), Vector3(0.14, 0.12, 0.16)), dark if k % 2 == 0 else fur.darkened(0.2))
	# Benige stekels over de rug (hoogst op de bult)
	for k in 11:
		var tt := k / 10.0
		var z := -0.3 + tt * 0.72
		var hump := exp(-pow((tt - 0.2) * 3.0, 2.0))
		var hy := y + 0.32 + hump * 0.16 - tt * 0.08
		b.add("cone", T(Vector3(0, hy, z), Vector3(0.05, 0.12 + hump * 0.16, 0.06), Vector3(30, 0, 0)), bone)
	# Schurftige plukken vacht over rug en flanken
	for k in 26:
		var a := k * 2.39996
		var z := -0.22 + fmod(k * 0.137, 0.62)
		var sx := cos(a)
		var py := y + 0.18 + absf(sin(a)) * 0.14
		b.add("cone", T(Vector3(sx * 0.23, py, z), Vector3(0.06, 0.14, 0.05), Vector3(50, 0, -sx * 55.0)), fur.lerp(skin, 0.25))
	# Open ribben op de linkerflank, litteken met hechtingen rechts
	for k in 4:
		var z := -0.06 + k * 0.08
		b.seg(Vector3(-0.27, y + 0.2, z), Vector3(-0.3, y + 0.05, z - 0.02), 0.02, bone)
		b.seg(Vector3(-0.3, y + 0.05, z - 0.02), Vector3(-0.24, y - 0.06, z - 0.03), 0.018, bone)
	b.add("sphere", T(Vector3(-0.255, y + 0.07, 0.06), Vector3(0.05, 0.24, 0.3)), Color(0.35, 0.05, 0.08))
	b.seg(Vector3(0.27, y + 0.24, -0.1), Vector3(0.29, y + 0.02, 0.22), 0.015, Color(0.55, 0.12, 0.15))
	for k in 5:
		var c := Vector3(0.27, y + 0.24, -0.1).lerp(Vector3(0.29, y + 0.02, 0.22), (k + 0.5) / 5.0)
		b.seg(c + Vector3(0.01, 0.03, -0.03), c + Vector3(0.01, -0.03, 0.03), 0.006, black)
	# Lange staart: dik begin, schubbige ringen, puntige stekelpunt, krul aan het eind
	var prev := Vector3(0, y + 0.06, 0.52)
	var th := 0.07
	for k in 14:
		var nxt := prev + Vector3(sin(k * 0.5) * 0.05, -0.03 if k < 4 else 0.015, 0.11)
		b.seg(prev, nxt, th, pinkish.darkened(0.25) if k % 2 == 0 else pinkish.darkened(0.4))
		prev = nxt
		th *= 0.9
	b.add("cone", T(prev + Vector3(0, 0.03, 0.04), Vector3(0.04, 0.12, 0.04), Vector3(60, 0, 0)), bone)
	var legs: Array = []
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var front := k == 0
			var hip := Vector3(side * 0.23, y + (0.04 if front else 0.0), -0.24 if front else 0.3)
			var knee := Vector3(side * 0.08, -0.18, 0.1 if front else -0.12)
			var foot := Vector3(side * 0.06, -hip.y, -0.12 if front else 0.04)
			var grp := (k % 2 == 0) == (side < 0.0)
			legs.append({mesh = _rat_leg(knee, foot, front, skin, pinkish.darkened(0.15), black), pos = hip, side = side, grp = grp, k = k, n = 2})
	var d := {body = b.mesh(), legs = legs}
	d["nose"] = nose
	return d


## Rattenpoot: gespierde dij, pees, platte poot met vier vingers en gekromde zwarte haakklauwen.
static func _rat_leg(knee: Vector3, foot: Vector3, front: bool, skin: Color, dark: Color, black: Color) -> ArrayMesh:
	var b := Builder.new()
	var th := 0.12 if front else 0.15
	b.add("sphere", T(Vector3(0, -0.02, 0), Vector3(th * 1.9, th * 2.2, th * 2.0)), skin)
	b.seg(Vector3.ZERO, knee, th, skin)
	b.add("sphere", T(knee, Vector3.ONE * th * 1.1), skin)
	b.seg(knee, foot + Vector3(0, 0.04, 0), th * 0.55, skin)
	b.add("sphere", T(foot + Vector3(0, 0.03, -0.02), Vector3(0.12, 0.06, 0.15)), dark)
	var flen := 0.1 if front else 0.06
	var c1 := 0.12 if front else 0.06
	var c2 := 0.09 if front else 0.045
	for i in 4:
		var yaw := deg_to_rad(-27.0 + i * 18.0)
		var fd := Vector3(sin(yaw) * 0.6, 0, -1).normalized().rotated(Vector3.UP, 0.0)
		var f0 := foot + Vector3((i - 1.5) * 0.03, 0.03, -0.06)
		var f1 := f0 + fd * flen + Vector3(0, 0.0, 0)
		b.seg(f0, f1, 0.022, dark)
		b.add("sphere", T(f1, Vector3.ONE * 0.03), dark)
		# Haakklauw: eerst naar voren, dan krom omlaag
		var yd := rad_to_deg(atan2(-fd.x, -fd.z))
		var d1 := Vector3(0, cos(deg_to_rad(-100.0)), sin(deg_to_rad(-100.0))).rotated(Vector3.UP, deg_to_rad(yd))
		var d2 := Vector3(0, cos(deg_to_rad(-160.0)), sin(deg_to_rad(-160.0))).rotated(Vector3.UP, deg_to_rad(yd))
		b.add("cone", T(f1 + d1 * c1 * 0.5, Vector3(0.03, c1, 0.03), Vector3(-100, yd, 0)), black)
		b.add("cone", T(f1 + d1 * c1 + d2 * c2 * 0.5, Vector3(0.022, c2, 0.022), Vector3(-160, yd, 0)), black)
	return b.mesh()


static func _rodent(p: Dictionary) -> Dictionary:
	var b := Builder.new()
	var fur: Color = p.fur
	var belly: Color = p.belly
	var skin: Color = p.skin
	var y := 0.24
	b.add("sphere", T(Vector3(0, y + 0.05, 0.1), Vector3(0.5, 0.42, 0.85)), fur)
	b.add("sphere", T(Vector3(0, y - 0.04, 0.05), Vector3(0.42, 0.3, 0.7)), belly)
	b.add("sphere", T(Vector3(0, y + 0.12, 0.3), Vector3(0.48, 0.42, 0.5)), fur)
	# Kop en snuit
	b.add("sphere", T(Vector3(0, y + 0.1, -0.38), Vector3(0.34, 0.3, 0.36)), fur)
	b.add("sphere", T(Vector3(0, y + 0.06, -0.55), Vector3(0.2, 0.17, 0.26)), fur)
	b.add("sphere", T(Vector3(0, y + 0.0, -0.56), Vector3(0.15, 0.08, 0.18)), belly)
	var nose := Vector3(0, y + 0.07, -0.68)
	b.add("sphere", T(nose, Vector3(0.07, 0.06, 0.06)), skin.lerp(Color(1.0, 0.45, 0.55), 0.5))
	# Tanden: lange gele knaagtanden en hoektanden uit de bek
	var bone := Color(0.9, 0.84, 0.62)
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 0.02, y - 0.06, -0.64), Vector3(0.035, 0.1, 0.018)), Color(0.95, 0.8, 0.35))
		b.add("cone", T(Vector3(sx * 0.07, y - 0.06, -0.58), Vector3(0.025, 0.09, 0.025), Vector3(180, 0, sx * 10)), bone)
	# Alien-mutant: benige stekels over de ruggengraat, gloeiende aderen, pantserplaten, littekens
	var vein := Color(1.0, 0.25, 0.08)
	var plate := Color(0.18, 0.18, 0.2)
	for k in 9:
		var tt := k / 8.0
		var z := -0.28 + tt * 0.85
		var hy := y + 0.27 + sin(tt * PI) * 0.1
		b.add("cone", T(Vector3(0, hy, z), Vector3(0.05, 0.12 + sin(tt * PI) * 0.12, 0.06), Vector3(25, 0, 0)), bone)
	for sx: float in [-1.0, 1.0]:
		# Schouderplaat met gloeiende klinknagels
		b.add("box", T(Vector3(sx * 0.23, y + 0.13, -0.12), Vector3(0.025, 0.13, 0.24), Vector3(0, 0, sx * 25)), plate)
		for k in 3:
			b.add("sphere", T(Vector3(sx * 0.245, y + 0.13, -0.2 + k * 0.08), Vector3.ONE * 0.022), vein, true, 4.0)
		# Aderen over de flank
		for k in 4:
			b.add("box", T(Vector3(sx * 0.245, y + 0.05 + k * 0.03, 0.05 + k * 0.1), Vector3(0.01, 0.012, 0.16), Vector3(0, sx * 15, k * 12.0)), vein, true, 3.0)
		# Grote klauwen aan de voorpoten (drie gekromde haken)
		for k in 3:
			var cx := sx * (0.15 + k * 0.035)
			b.add("cone", T(Vector3(cx, 0.03, -0.42), Vector3(0.03, 0.13, 0.03), Vector3(-105, 0, 0)), bone)
	# Derde oog op het voorhoofd en een litteken over de kop
	b.add("sphere", T(Vector3(0, y + 0.24, -0.45), Vector3(0.05, 0.05, 0.04)), Color(1.0, 0.85, 0.1), true, 6.0)
	b.add("box", T(Vector3(0.05, y + 0.22, -0.42), Vector3(0.015, 0.01, 0.18), Vector3(0, 30, 0)), Color(0.6, 0.15, 0.15))
	for sx: float in [-1.0, 1.0]:
		# Gloeiende alien-ogen
		b.add("sphere", T(Vector3(sx * 0.11, y + 0.17, -0.5), Vector3(0.07, 0.07, 0.06)), Color(1.0, 0.2, 0.1), true, 5.0)
		# Oren
		var er: float = p.ear
		b.add("sphere", T(Vector3(sx * 0.15, y + 0.3, -0.3), Vector3(er * 1.5, er * 1.6, er * 0.35), Vector3(0, sx * 20, sx * -25)), fur)
		b.add("sphere", T(Vector3(sx * 0.15, y + 0.3, -0.31), Vector3(er * 1.1, er * 1.2, er * 0.3), Vector3(0, sx * 20, sx * -25)), skin)
		# Snorharen
		for k in 3:
			var w0 := Vector3(sx * 0.07, y + 0.05, -0.62)
			b.seg(w0, w0 + Vector3(sx * 0.3, (k - 1) * 0.06, 0.04 + k * 0.03), 0.006, Color(0.9, 0.9, 0.85))
	# Staart
	if String(p.tail) == "bushy":
		for k in 7:
			var t := k / 6.0
			var c := Vector3(0, y + 0.15 + sin(t * 2.6) * 0.75, 0.55 + sin(t * 1.6) * 0.3 - t * t * 0.25)
			b.add("sphere", T(c, Vector3.ONE * (0.26 + sin(t * PI) * 0.14)), fur.lightened(0.1 * (k % 2)))
	else:
		var prev := Vector3(0, y + 0.02, 0.5)
		for k in 8:
			var nxt := prev + Vector3(sin(k * 0.8) * 0.06, -0.02 if k < 3 else 0.0, 0.14)
			b.seg(prev, nxt, 0.045 - k * 0.004, skin)
			prev = nxt
	var d := {body = b.mesh(), legs = _leg_set(y, 0.17, [-0.25, 0.3], [-0.3, 0.34], 0.07, -0.09, 0.075, fur, skin)}
	d["nose"] = nose
	return d


## Webspin: dikke ronde wielwebspin op hoge, dunne gestreepte poten, met een gloeiend kruis.
static func _weaver() -> Dictionary:
	var b := Builder.new()
	var ab := Builder.new()
	var c1 := Color(0.32, 0.2, 0.08)
	var c2 := Color(0.12, 0.07, 0.04)
	var g := Color(1.0, 0.85, 0.2)
	var y := 0.46
	var waist := Vector3(0, y + 0.05, 0.08)
	ab.off = waist
	ab.add("sphere", T(Vector3(0, y + 0.24, 0.36), Vector3(0.62, 0.55, 0.64)), c1)
	ab.add("sphere", T(Vector3(0, y + 0.1, 0.62), Vector3(0.08, 0.08, 0.08)), g, true, 3.0)
	# Gloeiend kruis + stippen
	ab.add("box", T(Vector3(0, y + 0.51, 0.34), Vector3(0.05, 0.03, 0.34), Vector3(-8, 0, 0)), g, true, 3.5)
	ab.add("box", T(Vector3(0, y + 0.51, 0.3), Vector3(0.28, 0.03, 0.05)), g, true, 3.5)
	for k in 6:
		var a := k * 1.047
		ab.add("sphere", T(Vector3(sin(a) * 0.24, y + 0.38 + cos(a) * 0.06, 0.36 + cos(a) * 0.18), Vector3.ONE * 0.05), Color(1.0, 0.95, 0.7))
	for sx: float in [-1.0, 1.0]:
		ab.add("sphere", T(Vector3(sx * 0.2, y + 0.3, 0.2), Vector3(0.12, 0.12, 0.12)), Color(0.5, 0.3, 0.12))
	b.add("sphere", T(Vector3(0, y + 0.03, -0.12), Vector3(0.26, 0.2, 0.3)), c2)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.05, y + 0.1, -0.25), Vector3(0.05, 0.05, 0.05)), Color(1.0, 0.2, 0.15), true, 4.0)
		b.add("sphere", T(Vector3(sx * 0.09, y + 0.08, -0.22), Vector3(0.035, 0.035, 0.035)), Color(1.0, 0.2, 0.15), true, 3.0)
	var band := Color(0.85, 0.65, 0.3)
	return {body = b.mesh(), abdomen = ab.mesh(), abd_pivot = waist, jaws = _jaws(0.04, y - 0.05, -0.3, 0.16, c2, g),
		legs = _leg_set(y, 0.08, [-0.2, -0.14, -0.08, -0.02], [-0.9, -0.35, 0.25, 0.75], 0.95, 0.42, 0.026, c2, c2, band)}


# ------------------------------------------------------------------ buit

## Schatkist: onderbak + deksel (deksel scharniert aan de achterkant, oorsprong = scharnier).
static func chest(gold: bool) -> Dictionary:
	var key := "chest_gold" if gold else "chest"
	if _cache.has(key):
		return _cache[key]
	var wood := Color(0.62, 0.34, 0.14) if not gold else Color(0.7, 0.18, 0.45)
	var dark := Color(0.2, 0.1, 0.05) if not gold else Color(0.25, 0.05, 0.15)
	var band := Color(1.0, 0.75, 0.2)
	var gem := Color(0.3, 1.0, 0.9) if not gold else Color(1.0, 0.4, 1.0)
	var b := Builder.new()
	b.add("box", T(Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.6)), wood)
	b.add("box", T(Vector3(0, 0.48, 0), Vector3(0.84, 0.04, 0.54)), dark)
	for x: float in [-0.3, 0.3]:
		b.add("box", T(Vector3(x, 0.25, 0), Vector3(0.07, 0.52, 0.62)), band, true, 1.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.add("box", T(Vector3(sx * 0.44, 0.25, sz * 0.29), Vector3(0.05, 0.52, 0.05)), band, true, 1.2)
	b.add("box", T(Vector3(0, 0.36, -0.31), Vector3(0.12, 0.16, 0.04)), band, true, 2.0)
	b.add("sphere", T(Vector3(0, 0.36, -0.335), Vector3.ONE * 0.06), gem, true, 5.0)
	# Gloed binnenin (zie je als het deksel opengaat)
	b.add("box", T(Vector3(0, 0.46, 0), Vector3(0.78, 0.02, 0.48)), Color(1.0, 0.85, 0.35), true, 6.0)
	var l := Builder.new()
	l.off = Vector3(0, 0.5, 0.3)
	l.add("box", T(Vector3(0, 0.56, 0), Vector3(0.92, 0.12, 0.62)), wood)
	l.add("cyl", T(Vector3(0, 0.62, 0), Vector3(0.3, 0.92, 0.62), Vector3(0, 0, 90)), wood)
	for x: float in [-0.3, 0.3]:
		l.add("cyl", T(Vector3(x, 0.62, 0), Vector3(0.32, 0.07, 0.65), Vector3(0, 0, 90)), band, true, 1.5)
	l.add("box", T(Vector3(0, 0.55, -0.31), Vector3(0.14, 0.1, 0.04)), band, true, 2.0)
	var d := {base = b.mesh(), lid = l.mesh(), hinge = Vector3(0, 0.5, 0.3)}
	_cache[key] = d
	return d


## Bevoorradingscapsule (ruimte-versie van de kist): een gepantserde capsule met
## landingspoten, waarschuwingsstrepen en lichtstrips. Het luik bovenop klapt open.
static func supply_pod(gold: bool) -> Dictionary:
	var key := "pod_gold" if gold else "pod"
	if _cache.has(key):
		return _cache[key]
	var hull := Color(0.55, 0.58, 0.64) if not gold else Color(0.35, 0.22, 0.4)
	var dark := Color(0.12, 0.13, 0.16)
	var hazard := Color(1.0, 0.72, 0.1)
	var glow := Color(0.3, 0.9, 1.0) if not gold else Color(1.0, 0.35, 1.0)
	var b := Builder.new()
	b.add("cyl", T(Vector3(0, 0.34, 0), Vector3(0.72, 0.56, 0.72)), hull)
	b.add("cyl", T(Vector3(0, 0.08, 0), Vector3(0.6, 0.12, 0.6)), dark)
	# Waarschuwingsband: gele en zwarte vakjes
	for k in 8:
		var a := TAU * k / 8.0
		b.add("box", T(Vector3(cos(a) * 0.37, 0.2, sin(a) * 0.37), Vector3(0.16, 0.1, 0.03), Vector3(0, -rad_to_deg(a) + 90.0, 0)),
			hazard if k % 2 == 0 else dark)
	# Lichtstrips en vier landingspoten
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var dir := Vector3(cos(a), 0, sin(a))
		b.add("box", T(dir * 0.365 + Vector3(0, 0.42, 0), Vector3(0.05, 0.22, 0.03), Vector3(0, -rad_to_deg(a) + 90.0, 0)), glow, true, 4.0)
		b.add("box", T(dir * 0.42 + Vector3(0, 0.12, 0), Vector3(0.06, 0.3, 0.06), Vector3(0, 0, 0) + Vector3(rad_to_deg(dir.z) * 0.35, 0, -rad_to_deg(dir.x) * 0.35)), dark)
		b.add("box", T(dir * 0.5 + Vector3(0, 0.01, 0), Vector3(0.14, 0.03, 0.14)), dark)
		b.add("box", T(dir * 0.3 + Vector3(0, 0.66, 0), Vector3(0.1, 0.08, 0.1)), dark)
	# Gloed binnenin (zie je als het luik opengaat)
	b.add("cyl", T(Vector3(0, 0.62, 0), Vector3(0.58, 0.02, 0.58)), glow.lightened(0.4), true, 6.0)
	var l := Builder.new()
	l.off = Vector3(0, 0.62, 0.36)
	l.add("sphere", T(Vector3(0, 0.63, 0), Vector3(0.7, 0.34, 0.7)), hull)
	l.add("cyl", T(Vector3(0, 0.66, 0), Vector3(0.74, 0.05, 0.74)), dark)
	l.add("cyl", T(Vector3(0, 0.8, 0), Vector3(0.22, 0.05, 0.22)), glow, true, 5.0)
	l.add("box", T(Vector3(0, 0.72, -0.25), Vector3(0.3, 0.06, 0.1)), hazard)
	var d := {base = b.mesh(), lid = l.mesh(), hinge = Vector3(0, 0.62, 0.36)}
	_cache[key] = d
	return d


## Larve (HP): dikke groene made die op zijn rug ligt, met een rood kruis op zijn buik.
## Geeft {body, leg}: het lijf in één mesh (lengte langs Z, buik naar boven) en een pootje.
static func larva() -> Dictionary:
	if _cache.has("larva"):
		return _cache["larva"]
	var green := Color(0.42, 0.9, 0.25)
	var belly := Color(0.75, 1.0, 0.55)
	var crease := Color(0.22, 0.55, 0.12)
	var red := Color(0.95, 0.08, 0.08)
	var b := Builder.new()
	# Dikke ringen van kop naar staart (in het midden het dikst)
	for i in 7:
		var z := -0.6 + i * 0.2
		var r := 0.34 - absf(i - 3.0) * 0.035
		b.add("sphere", T(Vector3(0, 0, z), Vector3(r * 2.1, r * 1.85, 0.34)), green)
		if i > 0:
			b.add("cyl", T(Vector3(0, 0, z - 0.1), Vector3(r * 1.98, 0.02, r * 1.74), Vector3(90, 0, 0)), crease)
	# Lichte buik bovenop (hij ligt op zijn rug) met een rood kruis
	b.add("sphere", T(Vector3(0, 0.2, 0), Vector3(0.5, 0.36, 1.1)), belly)
	b.add("box", T(Vector3(0, 0.385, 0), Vector3(0.11, 0.03, 0.42)), red, true, 1.5)
	b.add("box", T(Vector3(0, 0.385, -0.02), Vector3(0.36, 0.03, 0.11)), red, true, 1.5)
	# Kop met ogen en een open mondje (achterover)
	b.add("sphere", T(Vector3(0, 0.02, -0.78), Vector3(0.44, 0.4, 0.36)), Color(0.55, 0.95, 0.35))
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.09, 0.12, -0.9), Vector3(0.06, 0.07, 0.05)), Color(0.05, 0.05, 0.05))
		b.add("sphere", T(Vector3(sx * 0.08, 0.15, -0.93), Vector3(0.02, 0.02, 0.02)), Color(1, 1, 1))
	b.add("sphere", T(Vector3(0, 0.0, -0.95), Vector3(0.06, 0.035, 0.03)), Color(0.35, 0.05, 0.05))
	# Staartpuntje
	b.add("sphere", T(Vector3(0, -0.02, 0.72), Vector3(0.26, 0.22, 0.24)), green)
	var l := Builder.new()
	l.add("cyl", T(Vector3(0, 0.07, 0), Vector3(0.05, 0.07, 0.05)), crease)
	l.add("lowsphere", T(Vector3(0, 0.15, 0), Vector3.ONE * 0.06), Color(0.3, 0.65, 0.18))
	var d := {body = b.mesh(), leg = l.mesh()}
	_cache["larva"] = d
	return d


## Rups: één segment (hergebruikt) en een kop.
static func caterpillar() -> Dictionary:
	if _cache.has("cat"):
		return _cache["cat"]
	var green := Color(0.35, 0.85, 0.2)
	var spot := Color(1.0, 0.85, 0.15)
	var dark := Color(0.08, 0.1, 0.06)
	var b := Builder.new()
	b.add("sphere", T(Vector3.ZERO, Vector3(1.0, 0.95, 0.9)), green)
	b.add("sphere", T(Vector3(0, 0.38, 0), Vector3(0.32, 0.22, 0.3)), spot, true, 1.5)
	for sx: float in [-1.0, 1.0]:
		b.add("sphere", T(Vector3(sx * 0.4, 0.12, 0), Vector3(0.16, 0.16, 0.16)), dark)
		b.add("cyl", T(Vector3(sx * 0.25, -0.45, 0), Vector3(0.12, 0.2, 0.12)), Color(0.25, 0.55, 0.15))
	var h := Builder.new()
	h.add("sphere", T(Vector3.ZERO, Vector3(0.95, 0.9, 0.9)), Color(0.25, 0.6, 0.15))
	for sx: float in [-1.0, 1.0]:
		h.add("sphere", T(Vector3(sx * 0.25, 0.15, -0.35), Vector3(0.22, 0.22, 0.2)), dark)
		h.add("sphere", T(Vector3(sx * 0.27, 0.2, -0.43), Vector3(0.07, 0.07, 0.07)), Color(1, 1, 1), true, 2.0)
		h.seg(Vector3(sx * 0.15, 0.4, -0.1), Vector3(sx * 0.3, 0.85, -0.3), 0.05, dark)
		h.add("lowsphere", T(Vector3(sx * 0.3, 0.85, -0.3), Vector3.ONE * 0.12), Color(1.0, 0.5, 0.2), true, 3.0)
	var d := {seg = b.mesh(), head = h.mesh()}
	_cache["cat"] = d
	return d
