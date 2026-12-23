class_name ThemeDress
extends RefCounted
## Aankleding van de lineaire levels: elk thema krijgt een eigen interieur, zodat een woonkamer
## echt als een woonkamer voelt en een loods als een loods. Alles staat langs de muren,
## zodat het midden vrij blijft voor de obstakels.
##
## Stijlen:
##   home       – houten vloer, loper, behang, schilderijen, bank, boekenkast, kerstlampjes
##   garage     – gereedschapswand, werkbank, banden, fiets aan de muur, tl-buizen
##   warehouse  – palletstellingen met dozen, gele looplijnen, hallampen, heftruck
##   gym        – sportvloer met lijnen, wandmatten, wandrek, basketbalbord, hoge ramen
##   parking    – night drive: weg, lantaarns, vangrail + pilaren, parkeervakken, auto's, EXIT
##   skatepark  – buiten: quarter pipes, graffiti, parklampen, bomen, hekken
##   bando      – night drive + kapotte muren, graffiti, brandende tonnen, puin
##   quarry     – rotswanden, zandvloer, bouwlampen, lopende band, kiepwagen

var L: Level
var s: float
var r := RandomNumberGenerator.new()
var style: String = "home"

const XMAS := [Color(1.0, 0.2, 0.2), Color(0.3, 1.0, 0.4), Color(1.0, 0.85, 0.2), Color(0.3, 0.6, 1.0), Color(1.0, 0.4, 0.9)]
const GRAFFITI := [Color("ff3d7f"), Color("3dd6ff"), Color("ffd23f"), Color("7dff3d"), Color("b44dff"), Color("ff7a1a")]


func _init(level: Level, st: String) -> void:
	L = level
	s = level.s
	style = st


## Gebruikt deze stijl de night-drive-weg (lijnen, lantaarnpalen, vangrail)?
func night_drive() -> bool:
	return style in ["parking", "bando"]


func floor_colors() -> Array:
	match style:
		"home":
			return [Color("4a3222"), Color("432c1e")]
		"gym":
			return [Color("8a5a32"), Color("7e5230")]
		"warehouse":
			return [Color("3a3c40"), Color("35373b")]
		"garage":
			return [Color("3c3d42"), Color("36373c")]
		"skatepark":
			return [Color("4a4c52"), Color("45474c")]
		"quarry":
			return [Color("6a5038"), Color("634a33")]
	return [L.theme.floor_a, L.theme.floor_b]


func wall_color() -> Color:
	match style:
		"home":
			return Color("4a3f5a")
		"gym":
			return Color("3a4c6a")
		"warehouse":
			return Color("3c4450")
		"garage":
			return Color("4a4a52")
		"skatepark":
			return Color("50525a")
		"quarry":
			return Color("6a4a34")
	return L.theme.wall


func dress(z0: float, z1: float, w: float, h: float) -> void:
	r.seed = int(z0 * 31.0 / s) + L.rng.seed * 7 + 3
	call("_d_" + style, z0, z1, w, h)


# =================================================================== helpers

func box(pos: Vector3, size: Vector3, c: Color, collide: bool = false) -> Node3D:
	return L._box(pos, size, c, collide) if collide else L._jbox(pos, size, c, false)


func glow(pos: Vector3, size: Vector3, c: Color, e: float = 3.0) -> void:
	L._neon_box(pos, size, c, e, false)


func cyl(pos: Vector3, rad: float, hh: float, c: Color, rot: Vector3 = Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = hh
	cm.radial_segments = 12
	cm.material = mat if mat != null else L._mat(c)
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot
	L.add_child(mi)
	return mi


func ring(pos: Vector3, rad: float, th: float, mat: Material, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.outer_radius = rad
	tm.inner_radius = rad - th
	tm.rings = 20
	tm.ring_segments = 6
	tm.material = mat
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot
	L.add_child(mi)


func sphere(pos: Vector3, size: Vector3, c: Color, mat: Material = null) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = mat if mat != null else L._mat(c)
	mi.mesh = sm
	mi.scale = size
	mi.position = pos
	L.add_child(mi)


func omni(pos: Vector3, c: Color, e: float, rng_m: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = e
	l.omni_range = rng_m
	l.omni_attenuation = 1.2
	L.add_child(l)


func spot_down(pos: Vector3, c: Color, e: float, rng_m: float, angle: float = 55.0) -> void:
	var sp := SpotLight3D.new()
	sp.position = pos
	sp.rotation_degrees = Vector3(-90, 0, 0)
	sp.light_color = c
	sp.light_energy = e
	sp.spot_range = rng_m
	sp.spot_angle = angle
	L.add_child(sp)


func label(pos: Vector3, text: String, c: Color, px: float, yaw: float) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.modulate = c
	lb.outline_modulate = Color(0, 0, 0, 0.6)
	lb.pixel_size = px
	lb.font_size = 64
	lb.position = pos
	lb.rotation_degrees = Vector3(0, yaw, 0)
	lb.shaded = false
	L.add_child(lb)


## x vlak voor de muur aan kant `side`, `inset` naar binnen.
func wx(side: float, w: float, inset: float) -> float:
	return side * (w * 0.5 - inset)


## Gelijkmatig verdeelde plekken langs een kamer.
func slots(z0: float, z1: float, step: float) -> Array[float]:
	var out: Array[float] = []
	var n := maxi(1, int((z0 - z1) / step))
	for k in n:
		out.append(z0 - (k + 0.5) * (z0 - z1) / n)
	return out


func side_of(k: int) -> float:
	return -1.0 if k % 2 == 0 else 1.0


# =================================================================== woonkamer

func _d_home(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Houten planken: donkere voegen in de lengte
	var nx := int(w / (0.32 * s))
	for k in nx:
		var x := -w * 0.5 + (k + 0.5) * w / nx
		box(Vector3(x, 0.002 * s, mid), Vector3(0.012 * s, 0.004 * s, ln), Color("2a1a10"))
	# Loper in het midden met een rand
	var rug_c: Color = [Color("7a2030"), Color("1f3f7a"), Color("2a6a4a"), Color("7a5a20")][r.randi() % 4]
	box(Vector3(0, 0.006 * s, mid), Vector3(w * 0.42, 0.008 * s, ln * 0.8), rug_c)
	for sx: float in [-1.0, 1.0]:
		box(Vector3(sx * w * 0.19, 0.012 * s, mid), Vector3(0.05 * s, 0.006 * s, ln * 0.78), Color("e0c070"))
	for side: float in [-1.0, 1.0]:
		var x := wx(side, w, 0.0)
		# Behang-banen en plint
		var stripe := Color("5a4a6a") if side < 0 else Color("4a5a6a")
		var zz := z0 - 0.25 * s
		while zz > z1:
			box(Vector3(x - side * 0.005 * s, h * 0.5, zz), Vector3(0.01 * s, h, 0.18 * s), stripe)
			zz -= 0.6 * s
		box(Vector3(x - side * 0.02 * s, 0.07 * s, mid), Vector3(0.04 * s, 0.14 * s, ln), Color("e8e0d0"))
		box(Vector3(x - side * 0.02 * s, h * 0.62, mid), Vector3(0.03 * s, 0.05 * s, ln), Color("d8d0c0"))
	# Meubels om en om langs de muren
	var spots := slots(z0, z1, 2.6 * s)
	for k in spots.size():
		var side := side_of(k + r.randi() % 2)
		var z: float = spots[k]
		match r.randi() % 5:
			0:
				_sofa(side, z, w)
			1:
				_bookshelf(side, z, w, h)
			2:
				_sideboard(side, z, w)
			3:
				_plant(Vector3(wx(side, w, 0.25 * s), 0, z))
			_:
				_window(side, z, w, h)
		# Schilderij er tegenover
		_painting(-side, z + r.randf_range(-0.4, 0.4) * s, w, h)
	# Kerstlampjes langs het plafond (het is december!)
	for side: float in [-1.0, 1.0]:
		var n := int(ln / (0.28 * s))
		for i in n:
			var z := z0 - (i + 0.5) * ln / n
			var sag := absf(sin(i * 0.9)) * 0.12 * s
			glow(Vector3(wx(side, w, 0.06 * s), h - 0.1 * s - sag, z), Vector3(0.04, 0.05, 0.04) * s, XMAS[i % XMAS.size()], 4.0)
	# Warm licht van een wandlampje
	var ls := side_of(r.randi())
	glow(Vector3(wx(ls, w, 0.06 * s), h * 0.7, mid), Vector3(0.1, 0.16, 0.1) * s, Color(1.0, 0.75, 0.4), 4.0)
	omni(Vector3(wx(ls, w, 0.4 * s), h * 0.7, mid), Color(1.0, 0.72, 0.42), 1.6, w * 1.1)


func _sofa(side: float, z: float, w: float) -> void:
	var c: Color = [Color("2f4a7a"), Color("7a3a2a"), Color("3a6a4a"), Color("6a4a7a")][r.randi() % 4]
	var x := wx(side, w, 0.28 * s)
	box(Vector3(x, 0.22 * s, z), Vector3(0.5, 0.26, 1.7) * s, c, true)
	box(Vector3(wx(side, w, 0.08 * s), 0.45 * s, z), Vector3(0.14, 0.5, 1.7) * s, c.darkened(0.15), true)
	for e: float in [-1.0, 1.0]:
		box(Vector3(x, 0.34 * s, z + e * 0.8 * s), Vector3(0.52, 0.3, 0.14) * s, c.darkened(0.25), true)
	for k in 2:
		box(Vector3(x + side * 0.05 * s, 0.42 * s, z - 0.35 * s + k * 0.7 * s), Vector3(0.12, 0.3, 0.3) * s, [Color("e0b040"), Color("d06070"), Color("70c0d0")][r.randi() % 3])


func _bookshelf(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.16 * s)
	var wood := Color("5a3a22")
	var hh := minf(h * 0.85, 2.0 * s)
	box(Vector3(x, hh * 0.5, z), Vector3(0.3 * s, hh, 1.2 * s), wood.darkened(0.3), true)
	var shelves := int(hh / (0.4 * s))
	for i in shelves:
		var y := 0.08 * s + i * 0.4 * s
		box(Vector3(x - side * 0.02 * s, y, z), Vector3(0.3 * s, 0.03 * s, 1.15 * s), wood)
		var bz := z - 0.52 * s
		while bz < z + 0.5 * s:
			var bw := r.randf_range(0.04, 0.09) * s
			var bh := r.randf_range(0.22, 0.33) * s
			box(Vector3(x - side * 0.04 * s, y + bh * 0.5 + 0.015 * s, bz), Vector3(0.22 * s, bh, bw), [Color("a03030"), Color("3050a0"), Color("30804a"), Color("c09030"), Color("703080"), Color("d0d0c0")][r.randi() % 6])
			bz += bw + 0.008 * s


func _sideboard(side: float, z: float, w: float) -> void:
	var x := wx(side, w, 0.22 * s)
	box(Vector3(x, 0.35 * s, z), Vector3(0.4, 0.7, 1.4) * s, Color("3a2a1e"), true)
	for k in 3:
		box(Vector3(x - side * 0.21 * s, 0.35 * s, z - 0.45 * s + k * 0.45 * s), Vector3(0.01, 0.55, 0.4) * s, Color("5a4030"))
	# Lampje met kap
	cyl(Vector3(x, 0.85 * s, z + 0.4 * s), 0.02 * s, 0.3 * s, Color("c0a060"))
	var shade := cyl(Vector3(x, 1.05 * s, z + 0.4 * s), 0.12 * s, 0.16 * s, Color("f0d8a0"), Vector3.ZERO, L._neon(Color(1.0, 0.8, 0.5), 2.0))
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fotolijstjes en een vaas
	box(Vector3(x, 0.8 * s, z - 0.3 * s), Vector3(0.03, 0.16, 0.12) * s, Color("e0c070"))
	cyl(Vector3(x, 0.82 * s, z), 0.05 * s, 0.22 * s, Color("3a7ac0"))


func _plant(p: Vector3) -> void:
	cyl(p + Vector3(0, 0.18 * s, 0), 0.16 * s, 0.36 * s, Color("b0603a"))
	for k in 7:
		var leaf := box(p + Vector3(0, 0.55 * s, 0), Vector3(0.06, 0.5, 0.02) * s, Color("3a9a40").darkened(r.randf() * 0.3))
		leaf.rotation = Vector3(r.randf_range(-0.6, 0.6), k * 0.9, r.randf_range(-0.6, 0.6))
	sphere(p + Vector3(0, 0.75 * s, 0), Vector3(0.45, 0.4, 0.45) * s, Color("2f8a3a"))


func _window(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.0)
	var wy := h * 0.55
	var ww := 1.2 * s
	var wh := minf(1.1 * s, h * 0.5)
	# Uitzicht: nachtelijke stad (donkerblauw met lichtjes)
	box(Vector3(x - side * 0.01 * s, wy, z), Vector3(0.01 * s, wh, ww), Color("101a3a"))
	for k in 12:
		glow(Vector3(x - side * 0.015 * s, wy + r.randf_range(-0.45, 0.2) * wh, z + r.randf_range(-0.45, 0.45) * ww), Vector3(0.005, 0.03, 0.03) * s, [Color(1.0, 0.85, 0.4), Color(0.6, 0.8, 1.0)][r.randi() % 2], 3.0)
	glow(Vector3(x - side * 0.015 * s, wy + wh * 0.35, z - ww * 0.3), Vector3(0.005, 0.12, 0.12) * s, Color(0.95, 0.95, 1.0), 2.0)  # maan
	# Kozijn + kruis
	for e: float in [-1.0, 1.0]:
		box(Vector3(x - side * 0.03 * s, wy, z + e * ww * 0.5), Vector3(0.06 * s, wh + 0.06 * s, 0.06 * s), Color("e8e0d0"))
		box(Vector3(x - side * 0.03 * s, wy + e * wh * 0.5, z), Vector3(0.06 * s, 0.06 * s, ww), Color("e8e0d0"))
	box(Vector3(x - side * 0.03 * s, wy, z), Vector3(0.04 * s, wh, 0.04 * s), Color("e8e0d0"))
	# Gordijnen
	var cc: Color = [Color("8a2030"), Color("2a4a8a"), Color("c09040")][r.randi() % 3]
	for e: float in [-1.0, 1.0]:
		box(Vector3(x - side * 0.08 * s, wy + 0.05 * s, z + e * (ww * 0.5 + 0.12 * s)), Vector3(0.05 * s, wh + 0.4 * s, 0.3 * s), cc)
	glow(Vector3(x - side * 0.02 * s, wy, z), Vector3(0.005 * s, wh * 0.9, ww * 0.9), Color(0.25, 0.35, 0.7), 0.3)


func _painting(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.0)
	var pw := r.randf_range(0.5, 0.9) * s
	var ph := r.randf_range(0.4, 0.7) * s
	var y := h * 0.55
	box(Vector3(x - side * 0.02 * s, y, z), Vector3(0.03 * s, ph + 0.08 * s, pw + 0.08 * s), Color("c8a050"))
	# Abstract kunstwerk: twee of drie kleurvlakken die licht geven
	var a: Color = GRAFFITI[r.randi() % GRAFFITI.size()]
	var b: Color = GRAFFITI[r.randi() % GRAFFITI.size()]
	glow(Vector3(x - side * 0.04 * s, y, z), Vector3(0.01 * s, ph, pw), a.darkened(0.5), 1.0)
	glow(Vector3(x - side * 0.045 * s, y + r.randf_range(-0.1, 0.1) * ph, z + r.randf_range(-0.2, 0.2) * pw), Vector3(0.01 * s, ph * 0.45, pw * 0.4), b, 1.6)
	if r.randf() < 0.5:
		var sun := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = ph * 0.18
		cm.bottom_radius = ph * 0.18
		cm.height = 0.01 * s
		cm.material = L._neon(Color(1.0, 0.85, 0.3), 2.0)
		sun.mesh = cm
		sun.position = Vector3(x - side * 0.05 * s, y + ph * 0.2, z - pw * 0.25)
		sun.rotation_degrees = Vector3(0, 0, 90)
		L.add_child(sun)


# =================================================================== garage

func _d_garage(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Olievlekken
	for k in 3:
		var ol := cyl(Vector3(r.randf_range(-0.35, 0.35) * w, 0.004 * s, r.randf_range(z1, z0)), r.randf_range(0.2, 0.5) * s, 0.004 * s, Color("15151a"))
		ol.scale = Vector3(1, 1, r.randf_range(0.6, 1.4))
	# Gele lijnen langs de kant
	for side: float in [-1.0, 1.0]:
		box(Vector3(wx(side, w, 0.7 * s), 0.004 * s, mid), Vector3(0.08 * s, 0.006 * s, ln), Color("e0b020"))
	var spots := slots(z0, z1, 2.4 * s)
	for k in spots.size():
		var side := side_of(k)
		var z: float = spots[k]
		match (k + r.randi() % 2) % 4:
			0:
				_pegboard(side, z, w, h)
			1:
				_shelves(side, z, w, h)
			2:
				_tires(side, z, w)
			_:
				_bike(side, z, w, h)
	# Garagedeur-ribben op één muur
	var ds := side_of(r.randi())
	for i in 6:
		box(Vector3(wx(ds, w, 0.01 * s), 0.25 * s + i * 0.35 * s, mid + ln * 0.25), Vector3(0.02 * s, 0.04 * s, 2.4 * s), Color("8a8a90"))
	# Tl-buizen aan het plafond (langs de kanten, zodat het midden vrij is)
	for side: float in [-1.0, 1.0]:
		for z: float in slots(z0, z1, 3.5 * s):
			box(Vector3(side * w * 0.28, h - 0.04 * s, z), Vector3(0.1, 0.05, 1.3) * s, Color("50505a"))
			glow(Vector3(side * w * 0.28, h - 0.075 * s, z), Vector3(0.05, 0.02, 1.2) * s, Color(0.85, 0.95, 1.0), 4.0)
	spot_down(Vector3(-w * 0.28, h - 0.1 * s, mid), Color(0.85, 0.95, 1.0), 2.5, h * 1.6, 70.0)
	spot_down(Vector3(w * 0.28, h - 0.1 * s, mid), Color(0.85, 0.95, 1.0), 2.5, h * 1.6, 70.0)


func _pegboard(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.0)
	var y := h * 0.5
	box(Vector3(x - side * 0.02 * s, y, z), Vector3(0.03 * s, 0.9 * s, 1.6 * s), Color("a07850"))
	for i in 7:
		for j in 4:
			box(Vector3(x - side * 0.036 * s, y - 0.35 * s + j * 0.23 * s, z - 0.7 * s + i * 0.23 * s), Vector3(0.004, 0.02, 0.02) * s, Color("50402a"))
	# Gereedschap: sleutels, hamers, een zaag (silhouetten)
	for k in 6:
		var tz := z - 0.6 * s + k * 0.24 * s
		var ln := r.randf_range(0.2, 0.4) * s
		var t := box(Vector3(x - side * 0.05 * s, y + r.randf_range(-0.15, 0.15) * s, tz), Vector3(0.02 * s, ln, 0.04 * s), [Color("c0c4cc"), Color("d03a2a"), Color("2a6ad0"), Color("e0b020")][r.randi() % 4])
		t.rotation.x = r.randf_range(-0.3, 0.3)
	# Werkbank met bankschroef eronder
	box(Vector3(wx(side, w, 0.3 * s), 0.45 * s, z), Vector3(0.6, 0.06, 1.8) * s, Color("6a4a2a"), true)
	for e: float in [-1.0, 1.0]:
		box(Vector3(wx(side, w, 0.3 * s), 0.21 * s, z + e * 0.8 * s), Vector3(0.5, 0.42, 0.06) * s, Color("40404a"), true)
	box(Vector3(wx(side, w, 0.5 * s), 0.55 * s, z + 0.6 * s), Vector3(0.12, 0.14, 0.18) * s, Color("2a5aa0"))
	cyl(Vector3(wx(side, w, 0.25 * s), 0.56 * s, z - 0.5 * s), 0.07 * s, 0.16 * s, Color("d03a2a"))


func _shelves(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.2 * s)
	var hh := minf(h * 0.8, 1.8 * s)
	for e: float in [-1.0, 1.0]:
		box(Vector3(x, hh * 0.5, z + e * 0.7 * s), Vector3(0.36, hh, 0.04) * s, Color("707078"), true)
	for i in 4:
		var y := 0.1 * s + i * hh / 4.0
		box(Vector3(x, y, z), Vector3(0.36 * s, 0.03 * s, 1.44 * s), Color("808088"), true)
		var bz := z - 0.6 * s
		while bz < z + 0.55 * s:
			if r.randf() < 0.5:
				cyl(Vector3(x, y + 0.1 * s, bz), 0.07 * s, 0.18 * s, [Color("d03a2a"), Color("2a8a4a"), Color("e0b020"), Color("e0e0e0")][r.randi() % 4])
				bz += 0.17 * s
			else:
				var bw := r.randf_range(0.2, 0.35) * s
				box(Vector3(x, y + 0.11 * s, bz + bw * 0.5), Vector3(0.3 * s, 0.2 * s, bw), Color("b08a5a").darkened(r.randf() * 0.3))
				bz += bw + 0.03 * s


func _tires(side: float, z: float, w: float) -> void:
	var tm := L._mat(Color("1a1a1e"))
	for k in r.randi_range(3, 5):
		ring(Vector3(wx(side, w, 0.35 * s), 0.1 * s + k * 0.19 * s, z), 0.32 * s, 0.12 * s, tm, Vector3(0, 0, 0))
	# Jerrycan + gereedschapskist
	box(Vector3(wx(side, w, 0.3 * s), 0.18 * s, z + 0.9 * s), Vector3(0.18, 0.36, 0.3) * s, Color("c02a2a"), true)
	box(Vector3(wx(side, w, 0.3 * s), 0.14 * s, z - 0.9 * s), Vector3(0.3, 0.28, 0.55) * s, Color("2a4a9a"), true)


func _bike(side: float, z: float, w: float, h: float) -> void:
	var x := wx(side, w, 0.12 * s)
	var y := h * 0.55
	var fm := L._mat(Color("1a1a1e"))
	for e: float in [-1.0, 1.0]:
		ring(Vector3(x, y, z + e * 0.5 * s), 0.33 * s, 0.04 * s, fm, Vector3(0, 0, 90))
	var c: Color = [Color("d03a8a"), Color("3ad0c0"), Color("e0b020")][r.randi() % 3]
	box(Vector3(x, y + 0.1 * s, z), Vector3(0.03, 0.03, 1.0) * s, c)
	var down := box(Vector3(x, y + 0.02 * s, z + 0.15 * s), Vector3(0.03, 0.03, 0.6) * s, c)
	down.rotation.x = 0.5
	box(Vector3(x, y + 0.32 * s, z + 0.4 * s), Vector3(0.4, 0.03, 0.03) * s, Color("202024"))
	# Haken in de muur
	box(Vector3(wx(side, w, 0.04 * s), y + 0.4 * s, z), Vector3(0.08, 0.02, 0.02) * s, Color("a0a0a8"))


# =================================================================== loods

func _d_warehouse(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Looppad: gele lijnen + gearceerde vakken
	for side: float in [-1.0, 1.0]:
		box(Vector3(wx(side, w, 0.95 * s), 0.004 * s, mid), Vector3(0.1 * s, 0.006 * s, ln), Color("f0c020"))
	var zz := z0 - 0.5 * s
	while zz > z1:
		box(Vector3(0, 0.004 * s, zz), Vector3(0.6 * s, 0.006 * s, 0.08 * s), Color("f0c020"))
		zz -= 3.0 * s
	# Palletstellingen aan beide kanten
	for side: float in [-1.0, 1.0]:
		_racking(side, z0, z1, w, h)
	# Hallampen
	for z: float in slots(z0, z1, 4.0 * s):
		for side: float in [-1.0, 1.0]:
			var lx := side * w * 0.22
			box(Vector3(lx, h - 0.3 * s, z), Vector3(0.01, 0.6, 0.01) * s, Color("202024"))
			var cone := cyl(Vector3(lx, h - 0.65 * s, z), 0.25 * s, 0.2 * s, Color("3a3a40"))
			(cone.mesh as CylinderMesh).top_radius = 0.08 * s
			glow(Vector3(lx, h - 0.76 * s, z), Vector3(0.3, 0.02, 0.3) * s, Color(1.0, 0.92, 0.7), 5.0)
	spot_down(Vector3(0, h - 0.8 * s, mid), Color(1.0, 0.92, 0.75), 3.0, h * 1.5, 75.0)
	# Hangende zone-borden
	var zone := "ABCDEFGH"[r.randi() % 8]
	label(Vector3(wx(-1.0, w, 0.02 * s), h * 0.82, mid), "ZONE " + zone, Color("f0c020"), 0.004 * s, 90)
	label(Vector3(wx(1.0, w, 0.02 * s), h * 0.82, mid), "ZONE " + zone, Color("f0c020"), 0.004 * s, -90)
	# Soms een heftruck langs de kant
	if r.randf() < 0.45:
		_forklift(side_of(r.randi()), r.randf_range(z1 + 2.0 * s, z0 - 2.0 * s), w)


func _racking(side: float, z0: float, z1: float, w: float, h: float) -> void:
	var depth := 0.55 * s
	var x := wx(side, w, depth * 0.5 + 0.02 * s)
	var hh := minf(h * 0.85, 3.0 * s)
	var bay := 1.4 * s
	var levels := maxi(2, int(hh / (0.75 * s)))
	var z := z0 - 0.2 * s
	while z - bay > z1:
		for e: float in [0.0, 1.0]:
			box(Vector3(x, hh * 0.5, z - e * bay), Vector3(depth, hh, 0.05 * s), Color("2a5aa0"), true)
		for i in levels:
			var y := 0.05 * s + i * hh / levels
			box(Vector3(x, y, z - bay * 0.5), Vector3(depth, 0.06 * s, bay), Color("e06a1a"), true)
			if r.randf() < 0.85:
				# Pallet met dozen
				box(Vector3(x, y + 0.06 * s, z - bay * 0.5), Vector3(depth * 0.9, 0.06 * s, bay * 0.85), Color("a08050"))
				var nb := r.randi_range(1, 3)
				for b in nb:
					var bh := r.randf_range(0.25, 0.5) * s
					box(Vector3(x, y + 0.09 * s + bh * 0.5, z - bay * (b + 0.5) / nb), Vector3(depth * 0.8, bh, bay * 0.8 / nb), Color("c09a60").darkened(r.randf() * 0.25))
		z -= bay


func _forklift(side: float, z: float, w: float) -> void:
	var x := wx(side, w, 0.9 * s)
	box(Vector3(x, 0.35 * s, z), Vector3(0.6, 0.5, 1.0) * s, Color("f0b020"), true)
	box(Vector3(x, 0.8 * s, z + 0.15 * s), Vector3(0.6, 0.04, 0.6) * s, Color("202024"))
	for e: float in [-1.0, 1.0]:
		box(Vector3(x + e * 0.25 * s, 0.6 * s, z + 0.15 * s), Vector3(0.04, 0.4, 0.04) * s, Color("202024"))
	box(Vector3(x, 0.9 * s, z - 0.55 * s), Vector3(0.5, 1.7, 0.08) * s, Color("404048"), true)
	for e: float in [-1.0, 1.0]:
		box(Vector3(x + e * 0.15 * s, 0.1 * s, z - 0.95 * s), Vector3(0.08, 0.04, 0.7) * s, Color("606068"))
	for e: float in [-1.0, 1.0]:
		cyl(Vector3(x + e * 0.32 * s, 0.13 * s, z + 0.3 * s), 0.13 * s, 0.1 * s, Color("1a1a1e"), Vector3(0, 0, 90))
	glow(Vector3(x, 1.0 * s, z + 0.15 * s), Vector3(0.08, 0.06, 0.08) * s, Color(1.0, 0.6, 0.1), 5.0)


# =================================================================== gymzaal

func _d_gym(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Lijnen op de sportvloer
	for side: float in [-1.0, 1.0]:
		box(Vector3(wx(side, w, 0.5 * s), 0.004 * s, mid), Vector3(0.05 * s, 0.006 * s, ln), Color(0.95, 0.95, 0.95))
		box(Vector3(wx(side, w, 0.8 * s), 0.004 * s, mid), Vector3(0.05 * s, 0.006 * s, ln), Color("d03a3a"))
	var cl := cyl(Vector3(0, 0.005 * s, mid), w * 0.18, 0.006 * s, Color(0.95, 0.95, 0.95))
	var hole := cyl(Vector3(0, 0.006 * s, mid), w * 0.18 - 0.05 * s, 0.006 * s, floor_colors()[0])
	cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(Vector3(0, 0.004 * s, z0 - 0.02 * s), Vector3(w, 0.006 * s, 0.05 * s), Color("2a6ad0"))
	for side: float in [-1.0, 1.0]:
		var x := wx(side, w, 0.0)
		# Blauwe wandmatten onderaan
		var mz := z0 - 0.5 * s
		while mz > z1 + 0.4 * s:
			box(Vector3(x - side * 0.05 * s, 0.75 * s, mz), Vector3(0.1, 1.5, 0.95) * s, Color("2a4ab0"), true)
			mz -= 1.0 * s
		# Hoge ramen
		for z: float in slots(z0, z1, 2.2 * s):
			glow(Vector3(x - side * 0.01 * s, h - 0.5 * s, z), Vector3(0.01, 0.6, 1.4) * s, Color(0.55, 0.7, 1.0), 1.2)
			box(Vector3(x - side * 0.02 * s, h - 0.5 * s, z), Vector3(0.02, 0.62, 0.04) * s, Color("e0e0e0"))
		# Vlaggetjes langs het plafond
		var n := int(ln / (0.5 * s))
		for i in n:
			var f := box(Vector3(wx(side, w, 0.25 * s), h - 0.25 * s, z0 - (i + 0.5) * ln / n), Vector3(0.01, 0.25, 0.2) * s, GRAFFITI[i % GRAFFITI.size()])
			f.rotation.x = 0.0
	# Wandrek, basketbalbord en klimtouwen
	var ws := side_of(r.randi())
	var wz := mid + r.randf_range(-0.2, 0.2) * ln
	for i in 6:
		box(Vector3(wx(ws, w, 0.14 * s), minf(h * 0.45, 1.3 * s), wz - 0.75 * s + i * 0.3 * s), Vector3(0.05 * s, minf(h * 0.9, 2.6 * s), 0.05 * s), Color("c09050"), true)
	for j in 8:
		box(Vector3(wx(ws, w, 0.14 * s), 0.2 * s + j * 0.3 * s, wz), Vector3(0.04 * s, 0.04 * s, 1.6 * s), Color("d0a060"))
	var hs := -ws
	var bz := mid + r.randf_range(-0.25, 0.25) * ln
	box(Vector3(wx(hs, w, 0.04 * s), h * 0.62, bz), Vector3(0.04, 0.8, 1.2) * s, Color(0.95, 0.95, 0.95))
	box(Vector3(wx(hs, w, 0.06 * s), h * 0.58, bz), Vector3(0.02, 0.35, 0.45) * s, Color("d03a3a"))
	ring(Vector3(wx(hs, w, 0.3 * s), h * 0.5, bz), 0.24 * s, 0.025 * s, L._neon(Color(1.0, 0.45, 0.1), 2.5), Vector3.ZERO)
	for k in 3:
		cyl(Vector3(wx(ws, w, 0.6 * s), h * 0.55, z0 - (k + 1) * ln / 4.0), 0.025 * s, h * 0.9, Color("c0a070"))
	# Scorebord
	var sb := Vector3(wx(hs, w, 0.03 * s), h * 0.8, mid - ln * 0.35)
	box(sb, Vector3(0.05, 0.45, 1.1) * s, Color("15151a"))
	label(sb + Vector3(-hs * 0.04 * s, 0, 0), "HOME 3 : 2 GUEST", Color(1.0, 0.3, 0.2), 0.0025 * s, -90 * hs)
	# Grote lampen
	for z: float in slots(z0, z1, 3.5 * s):
		for side: float in [-1.0, 1.0]:
			cyl(Vector3(side * w * 0.3, h - 0.05 * s, z), 0.3 * s, 0.06 * s, Color(0.95, 0.95, 1.0), Vector3.ZERO, L._neon(Color(0.95, 0.97, 1.0), 3.0))
	spot_down(Vector3(0, h - 0.1 * s, mid), Color(1.0, 0.97, 0.9), 3.5, h * 1.5, 80.0)


# =================================================================== parkeergarage (night drive)

func _d_parking(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	for side: float in [-1.0, 1.0]:
		# Pilaren met geel-zwarte strepen
		for z: float in slots(z0, z1, 3.3 * s):
			var px := wx(side, w, 0.35 * s)
			box(Vector3(px, h * 0.5, z), Vector3(0.4 * s, h, 0.4 * s), Color("6a6a70"), true)
			for i in 4:
				box(Vector3(px, 0.1 * s + i * 0.2 * s, z), Vector3(0.42, 0.1, 0.42) * s, Color("f0c020") if i % 2 == 0 else Color("1a1a1e"))
		# Parkeervakken (witte strepen dwars) + een auto in sommige vakken
		var zz := z0 - 0.3 * s
		while zz > z1:
			box(Vector3(wx(side, w, 0.75 * s), 0.004 * s, zz), Vector3(0.9 * s, 0.006 * s, 0.06 * s), Color(0.9, 0.9, 0.92))
			if r.randf() < 0.3 and zz - 1.2 * s > z1:
				_parked_car(side, zz - 0.6 * s, w)
			zz -= 1.2 * s
		# Leidingen langs het plafond
		cyl(Vector3(wx(side, w, 0.3 * s), h - 0.15 * s, mid), 0.08 * s, ln, Color("8a8a90"), Vector3(90, 0, 0))
		cyl(Vector3(wx(side, w, 0.55 * s), h - 0.12 * s, mid), 0.05 * s, ln, Color("c04a2a"), Vector3(90, 0, 0))
	# EXIT- en P-borden
	var es := side_of(r.randi())
	var ez := mid + r.randf_range(-0.3, 0.3) * ln
	box(Vector3(wx(es, w, 0.02 * s), h * 0.75, ez), Vector3(0.03, 0.3, 0.7) * s, Color("1a8a3a"))
	label(Vector3(wx(es, w, 0.04 * s), h * 0.75, ez), "EXIT →", Color(0.8, 1.0, 0.85), 0.003 * s, -90 * es)
	omni(Vector3(0, h * 0.7, mid), Color(0.8, 0.9, 1.0), 1.2, w * 1.2)
	label(Vector3(wx(-es, w, 0.03 * s), h * 0.5, mid), "P-%d" % (r.randi() % 4 + 1), Color(0.3, 0.6, 1.0), 0.008 * s, 90 * es)


func _parked_car(side: float, z: float, w: float) -> void:
	var x := wx(side, w, 0.75 * s)
	var c: Color = SickObstacles.CAR_COLORS[r.randi() % SickObstacles.CAR_COLORS.size()]
	box(Vector3(x, 0.3 * s, z), Vector3(0.75, 0.35, 0.95) * s, c, true)
	box(Vector3(x, 0.6 * s, z + 0.05 * s), Vector3(0.65, 0.28, 0.6) * s, Color("2a3a4a"))
	glow(Vector3(x - side * 0.38 * s, 0.35 * s, z + 0.3 * s), Vector3(0.01, 0.06, 0.12) * s, Color(1.0, 0.95, 0.8), 3.0)
	glow(Vector3(x - side * 0.38 * s, 0.35 * s, z - 0.3 * s), Vector3(0.01, 0.06, 0.12) * s, Color(1.0, 0.95, 0.8), 3.0)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			cyl(Vector3(x + e * 0.3 * s, 0.12 * s, z + f * 0.32 * s), 0.12 * s, 0.1 * s, Color("15151a"), Vector3(0, 0, 90))


# =================================================================== skatepark (buiten)

func _d_skatepark(z0: float, z1: float, w: float, h: float) -> void:
	# Een echt skatepark bij zonsondergang: lage betonnen muurtjes met coping, daarboven een
	# gaashek waar je doorheen kijkt (de echte grens is onzichtbaar), bankjes, prullenbakken,
	# boards tegen de muur, graffiti-murals, parklampen en bomen erachter.
	var concrete := Color("9a9890")
	var ledge_h := 0.9 * s
	var fence_h := minf(h * 0.55, 3.2 * s)
	if _fence_mat == null:
		_fence_mat = ShaderMaterial.new()
		_fence_mat.shader = load("res://shaders/chain_fence.gdshader")
		_fence_mat.set_shader_parameter("cell", 0.2 * s)
		_fence_mat.set_shader_parameter("thick", 0.045)
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Dilatatievoegen in de vloer
	var jz := z0 - 1.25 * s
	while jz > z1:
		box(Vector3(0, 0.004 * s, jz), Vector3(w, 0.008 * s, 0.03 * s), Color("5a5852"))
		jz -= 2.5 * s
	box(Vector3(0, 0.004 * s, mid), Vector3(0.03 * s, 0.008 * s, ln), Color("5a5852"))
	for side: float in [-1.0, 1.0]:
		# Laag muurtje (ledge) met stalen coping erop
		box(Vector3(wx(side, w, 0.25 * s), ledge_h * 0.5, mid), Vector3(0.5 * s, ledge_h, ln), concrete, true)
		cyl(Vector3(wx(side, w, 0.02 * s), ledge_h + 0.03 * s, mid), 0.045 * s, ln, Color("c8ccd2"), Vector3(90, 0, 0))
		box(Vector3(wx(side, w, 0.25 * s), ledge_h + 0.005 * s, mid), Vector3(0.5 * s, 0.01 * s, ln), Color("6a6862"))
		# Gaashek met palen
		var fx := wx(side, w, 0.45 * s)
		var fm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.02 * s, fence_h, ln)
		fm.mesh = bm
		fm.material_override = _fence_mat
		fm.position = Vector3(fx, ledge_h + fence_h * 0.5, mid)
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.add_child(fm)
		cyl(Vector3(fx, ledge_h + fence_h, mid), 0.03 * s, ln, Color("8a8e94"), Vector3(90, 0, 0))
		for z: float in slots(z0, z1, 2.5 * s):
			cyl(Vector3(fx, ledge_h + fence_h * 0.5, z), 0.04 * s, fence_h, Color("7a7e84"))
		# Graffiti-mural op de ledge (felle verf in vlekken)
		if r.randf() < 0.75:
			var gw := r.randf_range(2.0, 4.0) * s
			var gm := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.01 * s, ledge_h * 0.8, gw)
			gm.mesh = gb
			gm.material_override = _graffiti()
			gm.position = Vector3(wx(side, w, 0.505 * s), ledge_h * 0.45, r.randf_range(z1 + gw * 0.5, z0 - gw * 0.5))
			L.add_child(gm)
		# Rommel langs de kant: bankje, prullenbak, board tegen de muur, pion
		var dz := r.randf_range(z1 + 1.0 * s, z0 - 1.0 * s)
		# Bankjes nog maar af en toe (er waren er veel te veel)
		match r.randi() % 7:
			0:
				_bench(Vector3(wx(side, w, 0.95 * s), 0, dz), side)
			1, 4, 5, 6:
				cyl(Vector3(wx(side, w, 0.8 * s), 0.35 * s, dz), 0.22 * s, 0.7 * s, Color("2f5a3a"))
				cyl(Vector3(wx(side, w, 0.8 * s), 0.72 * s, dz), 0.24 * s, 0.05 * s, Color("1f3a26"))
			2:
				_leaning_board(Vector3(wx(side, w, 0.56 * s), 0, dz), side)
				_leaning_board(Vector3(wx(side, w, 0.56 * s), 0, dz + 0.35 * s), side)
			3:
				var cone := cyl(Vector3(wx(side, w, 0.8 * s), 0.25 * s, dz), 0.16 * s, 0.5 * s, Color("ff6a1a"))
				(cone.mesh as CylinderMesh).top_radius = 0.02 * s
		# Parklamp met warm licht
		for z: float in slots(z0, z1, 6.0 * s):
			var lx := wx(side, w, 0.45 * s)
			cyl(Vector3(lx, (ledge_h + h * 0.75) * 0.5, z), 0.05 * s, h * 0.75 - ledge_h, Color("2a2a30"))
			box(Vector3(lx - side * 0.3 * s, h * 0.75, z), Vector3(0.6 * s, 0.06 * s, 0.12 * s), Color("2a2a30"))
			sphere(Vector3(lx - side * 0.55 * s, h * 0.74, z), Vector3(0.22, 0.12, 0.22) * s, Color.WHITE, L._neon(Color(1.0, 0.8, 0.5), 2.5))
		# Bomen achter het hek
		for k in 2:
			var tz := r.randf_range(z1, z0)
			var tx := side * (w * 0.5 + r.randf_range(1.0, 3.0) * s)
			cyl(Vector3(tx, 1.2 * s, tz), 0.14 * s, 2.4 * s, Color("4a3020"))
			sphere(Vector3(tx, 2.9 * s, tz), Vector3(2.2, 1.9, 2.2) * s, Color("3f7a2a").lightened(r.randf() * 0.15))
			sphere(Vector3(tx + 0.4 * s, 3.5 * s, tz - 0.3 * s), Vector3(1.4, 1.2, 1.4) * s, Color("4a8a32").lightened(r.randf() * 0.1))
	omni(Vector3(0, h * 0.7, mid), Color(1.0, 0.75, 0.5), 1.2, w * 1.4)
	if r.randf() < 0.45:
		label(Vector3(wx(-1.0, w, 0.52 * s), ledge_h * 0.5, mid), ["SKATE OR DIE", "FPV", "SEND IT", "GRIND", "GAP!", "LOCALS ONLY"][r.randi() % 6],
			GRAFFITI[r.randi() % GRAFFITI.size()], 0.007 * s, 90)


var _fence_mat: ShaderMaterial
var _graf_mat: ShaderMaterial


func _graffiti() -> ShaderMaterial:
	if _graf_mat == null:
		_graf_mat = ShaderMaterial.new()
		_graf_mat.shader = load("res://shaders/theme_skin.gdshader")
		_graf_mat.set_shader_parameter("mode", 7)
		_graf_mat.set_shader_parameter("col_b", Color(0.55, 0.54, 0.5))
		_graf_mat.set_shader_parameter("scale", s * 0.6)
	return _graf_mat


func _bench(p: Vector3, side: float) -> void:
	var wood := Color("8a5a32")
	box(p + Vector3(0, 0.45 * s, 0), Vector3(0.45 * s, 0.06 * s, 1.6 * s), wood, true)
	box(p + Vector3(side * 0.2 * s, 0.75 * s, 0), Vector3(0.05 * s, 0.35 * s, 1.6 * s), wood)
	for k: float in [-0.65, 0.65]:
		box(p + Vector3(0, 0.22 * s, k * s), Vector3(0.4 * s, 0.44 * s, 0.06 * s), Color("2a2a2e"))


## Skateboard schuin tegen de muur.
func _leaning_board(p: Vector3, side: float) -> void:
	var deck := box(p + Vector3(-side * 0.12 * s, 0.4 * s, 0), Vector3(0.03 * s, 0.82 * s, 0.22 * s), GRAFFITI[r.randi() % GRAFFITI.size()])
	deck.rotation.z = side * 0.3
	for k: float in [-0.28, 0.28]:
		var wl := cyl(p + Vector3(-side * (0.2 + k * 0.25) * s, (0.4 + k) * s, 0), 0.03 * s, 0.2 * s, Color("f0e8d0"), Vector3(90, 0, 0))
		wl.position.x -= side * 0.03 * s


## Skatepark: de zijmuren zijn onzichtbaar (je kijkt door het hek naar buiten).
func open_walls() -> bool:
	return style == "skatepark"


# =================================================================== bando / sloopterrein (night drive)

func _d_bando(z0: float, z1: float, w: float, h: float) -> void:
	var mid := (z0 + z1) * 0.5
	for side: float in [-1.0, 1.0]:
		var x := wx(side, w, 0.0)
		# Graffiti en kapotte stukken muur
		var gz := z0 - 0.5 * s
		while gz > z1:
			var gw := r.randf_range(0.6, 1.6) * s
			if r.randf() < 0.6:
				glow(Vector3(x - side * 0.11 * s, r.randf_range(0.4, 1.5) * s, gz), Vector3(0.01 * s, r.randf_range(0.4, 1.0) * s, gw), GRAFFITI[r.randi() % GRAFFITI.size()], 0.8)
			gz -= gw + r.randf_range(0.5, 1.5) * s
		# Puinhopen
		for k in 2:
			var p := Vector3(wx(side, w, r.randf_range(0.3, 0.6) * s), 0, r.randf_range(z1, z0))
			for j in 5:
				var c := box(p + Vector3(r.randf_range(-0.3, 0.3), r.randf_range(0.05, 0.2), r.randf_range(-0.4, 0.4)) * s, Vector3(r.randf_range(0.15, 0.4), r.randf_range(0.1, 0.25), r.randf_range(0.15, 0.4)) * s, Color("5a5550").darkened(r.randf() * 0.3))
				c.rotation = Vector3(r.randf(), r.randf() * 3.0, r.randf())
	# Brandende ton
	if r.randf() < 0.7:
		var bs := side_of(r.randi())
		var bp := Vector3(wx(bs, w, 0.5 * s), 0, r.randf_range(z1 + 1.0 * s, z0 - 1.0 * s))
		cyl(bp + Vector3(0, 0.3 * s, 0), 0.22 * s, 0.6 * s, Color("6a3a20"))
		for k in 3:
			var fl := cyl(bp + Vector3(r.randf_range(-0.08, 0.08) * s, 0.65 * s + k * 0.08 * s, 0), 0.15 * s - k * 0.04 * s, 0.2 * s, Color.WHITE, Vector3.ZERO, L._neon([Color(1.0, 0.5, 0.1), Color(1.0, 0.75, 0.2), Color(1.0, 0.3, 0.05)][k], 4.0))
			(fl.mesh as CylinderMesh).top_radius = 0.0
		omni(bp + Vector3(0, 1.0 * s, 0), Color(1.0, 0.55, 0.2), 2.5, 4.0 * s)
	# Prikkeldraad bovenop de muur
	for side: float in [-1.0, 1.0]:
		cyl(Vector3(wx(side, w, 0.05 * s), h * 0.95, mid), 0.03 * s, z0 - z1, Color("8a8a90"), Vector3(90, 0, 0))


# =================================================================== groeve

func _d_quarry(z0: float, z1: float, w: float, h: float) -> void:
	var ln := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Rotswanden: klonten steen tegen de muren
	for side: float in [-1.0, 1.0]:
		var rz := z0
		while rz > z1:
			var sz := r.randf_range(0.8, 1.8) * s
			sphere(Vector3(wx(side, w, sz * 0.15), r.randf_range(0.2, 1.0) * h, rz), Vector3(sz * 0.6, sz, sz * 1.2), Color("8a6a4a").darkened(r.randf() * 0.3))
			rz -= sz * 0.7
		# Lagen in de rots (strepen)
		for i in 3:
			box(Vector3(wx(side, w, 0.02 * s), h * (0.3 + i * 0.25), mid), Vector3(0.04 * s, 0.08 * s, ln), Color("a0805a"))
	# Bandensporen in het zand
	for e: float in [-1.0, 1.0]:
		box(Vector3(e * 0.6 * s, 0.004 * s, mid), Vector3(0.25 * s, 0.006 * s, ln), Color("4a3828"))
	# Bouwlampen op masten (om en om)
	for k in 2:
		var ls := side_of(k + r.randi() % 2)
		var lp := Vector3(wx(ls, w, 0.3 * s), 0, z0 - (k + 0.5) * ln * 0.5)
		cyl(lp + Vector3(0, h * 0.4, 0), 0.05 * s, h * 0.8, Color("e0b020"))
		box(lp + Vector3(-ls * 0.2 * s, h * 0.8, 0), Vector3(0.5, 0.25, 0.6) * s, Color("2a2a30"))
		glow(lp + Vector3(-ls * 0.46 * s, h * 0.8, 0), Vector3(0.02, 0.2, 0.5) * s, Color(1.0, 0.95, 0.8), 6.0)
		spot_down(lp + Vector3(-ls * 0.5 * s, h * 0.78, 0), Color(1.0, 0.92, 0.75), 5.0, h * 1.6, 75.0)
	omni(Vector3(0, h * 0.6, mid), Color(1.0, 0.8, 0.55), 1.5, w * 1.2)
	# Pionnen en een lopende band of kiepwagen
	for k in 4:
		var cp := Vector3(wx(side_of(k), w, r.randf_range(0.5, 0.9) * s), 0.15 * s, r.randf_range(z1, z0))
		var cone := cyl(cp, 0.1 * s, 0.3 * s, Color("ff6a1a"))
		(cone.mesh as CylinderMesh).top_radius = 0.01 * s
	if r.randf() < 0.5:
		var cs := side_of(r.randi())
		var belt := box(Vector3(wx(cs, w, 0.4 * s), h * 0.35, mid), Vector3(0.5 * s, 0.08 * s, ln * 0.8), Color("2a2a2e"))
		belt.rotation.x = 0.12
		for k in 5:
			box(Vector3(wx(cs, w, 0.4 * s), h * 0.35 - 0.3 * s + k * 0.05 * s, mid - ln * 0.3 + k * ln * 0.15), Vector3(0.45, 0.08, 0.2) * s, Color("c09060"))
	else:
		_dump_truck(side_of(r.randi()), mid, w)


func _dump_truck(side: float, z: float, w: float) -> void:
	var x := wx(side, w, 0.9 * s)
	box(Vector3(x, 0.9 * s, z - 0.4 * s), Vector3(1.4, 0.9, 2.2) * s, Color("f0b020"), true)
	box(Vector3(x, 0.9 * s, z + 1.1 * s), Vector3(1.3, 1.0, 0.9) * s, Color("e0a010"), true)
	glow(Vector3(x, 1.25 * s, z + 1.56 * s), Vector3(1.0, 0.35, 0.02) * s, Color(0.4, 0.6, 0.8), 0.6)
	for e: float in [-1.0, 1.0]:
		for f: float in [-0.9, 0.2, 1.1]:
			cyl(Vector3(x + e * 0.7 * s, 0.35 * s, z + f * s), 0.35 * s, 0.3 * s, Color("1a1a1e"), Vector3(0, 0, 90))
	sphere(Vector3(x, 1.4 * s, z - 0.4 * s), Vector3(1.2, 0.6, 1.8) * s, Color("8a6a4a"))
	glow(Vector3(x, 1.7 * s, z + 1.1 * s), Vector3(0.15, 0.1, 0.15) * s, Color(1.0, 0.6, 0.1), 5.0)
