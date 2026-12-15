class_name UtopiaMap
extends BandoMap
## Vrije map "Utopia": een lang, droomachtig dal bij zonsopkomst.
## Bloemenweides · stenen boog · tempeltje · meer met zwanen en flamingo's · regenboog ·
## rivier met houten brug · waterval met een grot erachter · plateau met de holle reuzenboom ·
## zwevende eilanden · luchtballonnen · en heel veel soorten vogels.
##
## De zon komt op recht voor je (richting -Z). Start bij z = 8.

const GRASS := Color(0.32, 0.58, 0.24)
const GRASS_D := Color(0.22, 0.45, 0.18)
const ROCK := Color(0.55, 0.5, 0.46)
const ROCK_D := Color(0.42, 0.38, 0.36)
const BARK := Color(0.4, 0.27, 0.16)
const WATER := Color(0.25, 0.55, 0.8)
const FALL_Z := -266.0  # voorkant waterval
const CLIFF_H := 30.0
const Z_END := -440.0


func build_map() -> void:
	s = L.s
	W = 100.0
	H = 60.0
	_valley()
	_bounds()
	_lake()
	_river_and_bridge()
	_waterfall()
	_plateau()
	_arch()
	_temple()
	_rainbow()
	_trees()
	_flowers()
	_floating_islands()
	_balloons()
	_utopia_birds()
	_aqueduct(-36.0)
	_lighthouse(v(14, 0, -182))
	_village(v(60, 0, -168))
	_path()
	_butterflies()
	if L.def.get("race", false):
		_race_course()


func _water_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(WATER, 0.82)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.4
	m.roughness = 0.04
	m.emission_enabled = true
	m.emission = WATER * 0.25
	return m


func _valley() -> void:
	bx(L, v(0, -0.25, (20 + FALL_Z) * 0.5), v(220, 0.5, 20 - FALL_Z + 10), mat(GRASS, 0.95))
	# Kleurvlekken in het gras
	for i in 40:
		var c := v(rng.randf_range(-90, 90), 0.01, rng.randf_range(FALL_Z + 10, 15))
		bx(L, c, v(rng.randf_range(8, 22), 0.02, rng.randf_range(8, 22)), mat(pick([GRASS_D, GRASS.lightened(0.12), Color(0.45, 0.6, 0.25)]), 0.95), v(0, rng.randf_range(0, 90), 0), false)
	# Glooiende heuvels aan de zijkanten (half in de grond)
	for side: float in [-1.0, 1.0]:
		var z := 10.0
		while z > FALL_Z - 20:
			var r := rng.randf_range(26, 46)
			part(L, "hemi", v(side * rng.randf_range(78, 100), -r * 0.12, z), v(r * 2, r * rng.randf_range(0.5, 0.9), 0), mat(pick([GRASS, GRASS_D, Color(0.38, 0.55, 0.22)]), 0.95))
			z -= rng.randf_range(24, 38)
	# Bergen aan de horizon (achter het plateau), met sneeuwtoppen
	for k in 9:
		var x := -100.0 + k * 25.0 + rng.randf_range(-6, 6)
		var hgt := rng.randf_range(70, 110)
		var base := v(x, CLIFF_H - 1, Z_END - 20 - rng.randf_range(0, 25))
		part(L, "cone", base + v(0, hgt * 0.5, 0), v(hgt * 0.9, hgt, 0), mat(Color(0.45, 0.42, 0.55), 0.9), Vector3.ZERO, false)
		part(L, "cone", base + v(0, hgt * 0.86, 0), v(hgt * 0.9 * 0.28, hgt * 0.28, 0), mat(Color(1.0, 0.92, 0.9), 0.6), Vector3.ZERO, false)
	# Startheuveltje
	bx(L, v(0, 0.05, 8), v(2.4, 0.1, 2.4), mat(ROCK))
	for k in 4:
		var a := k * PI * 0.5
		bx(L, v(sin(a) * 1.2, 0.11, 8 + cos(a) * 1.2), v(2.4 if k % 2 == 0 else 0.08, 0.02, 0.08 if k % 2 == 0 else 2.4), neon(ORANGE, 2.0), Vector3.ZERO, false)


func _bounds() -> void:
	var zc := (20 + Z_END) * 0.5
	var zl := 20 - Z_END
	for side: float in [-1.0, 1.0]:
		_wall_inv(v(side * 100, 60, zc), v(1, 120, zl))
	_wall_inv(v(0, 60, 20), v(200, 120, 1))
	_wall_inv(v(0, 60, Z_END), v(200, 120, 1))
	_wall_inv(v(0, 120, zc), v(200, 1, zl))


func _lake() -> void:
	var w := _water_mat()
	part(L, "cyl", v(0, 0.04, -170), v(70, 0.04, 0), w, Vector3.ZERO, false)
	part(L, "cyl", v(-18, 0.045, -158), v(40, 0.04, 0), w, Vector3.ZERO, false)
	part(L, "cyl", v(20, 0.045, -182), v(40, 0.04, 0), w, Vector3.ZERO, false)
	# Zandstrandje en riet
	part(L, "cyl", v(-28, 0.02, -145), v(30, 0.03, 0), mat(Color(0.85, 0.75, 0.55)), Vector3.ZERO, false)
	for k in 40:
		var a := rng.randf() * TAU
		var p := v(cos(a) * 36, 0.6, -170 + sin(a) * 36)
		bx(L, p, v(0.08, 1.2, 0.08), mat(Color(0.5, 0.55, 0.25)), v(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12)), false)
	# Waterlelies
	for k in 30:
		var p := v(rng.randf_range(-30, 30), 0.07, -170 + rng.randf_range(-25, 25))
		part(L, "cyl", p, v(1.2, 0.02, 0), mat(Color(0.25, 0.55, 0.25)), Vector3.ZERO, false)
		if k % 3 == 0:
			part(L, "sphere", p + v(0, 0.12, 0), v(0.35, 0.25, 0), neon(Color(1.0, 0.75, 0.85), 1.0), Vector3.ZERO, false)


func _river_and_bridge() -> void:
	var w := _water_mat()
	# Kronkelende rivier van de waterval naar het meer
	var prev := v(0, 0.05, FALL_Z + 2)
	for k in 9:
		var z := FALL_Z + 2 + (k + 1) * (FALL_Z * -1 - 205 + 2) / 9.0
		var p := v(sin(k * 0.9) * 8.0, 0.05, z)
		var mid := (prev + p) * 0.5
		var d := p - prev
		bx(L, mid, v(9, 0.03, d.length() + 2), w, v(0, rad_to_deg(atan2(d.x, d.z)), 0), false)
		prev = p
	# Houten boogbrug over de rivier
	var bz := -228.0
	var bxp := sin(4 * 0.9) * 8.0
	var wood := mat(BARK.lightened(0.1))
	for k in 9:
		var t := (k - 4) / 4.0
		var y := 3.2 * (1.0 - t * t)
		bx(L, v(bxp + t * 9, y + 0.3, bz), v(2.3, 0.25, 3.2), wood, v(0, 0, -rad_to_deg(atan(-6.4 * t / 9.0))))
		for side: float in [-1.0, 1.0]:
			bx(L, v(bxp + t * 9, y + 1.1, bz + side * 1.5), v(0.12, 1.3, 0.12), wood)
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var t0 := (k - 4) / 4.0
			var t1 := (k - 3) / 4.0
			var a := v(bxp + t0 * 9, 3.2 * (1 - t0 * t0) + 1.7, bz + side * 1.5)
			var b := v(bxp + t1 * 9, 3.2 * (1 - t1 * t1) + 1.7, bz + side * 1.5)
			_beam(a, b, 0.12, wood, false)
	gapr("Under The Bridge", 400, v(bxp, 1.2, bz), v(6, 2.2, 3), v(0, 0, 0), true)
	# Lantaarntjes op de brug
	for side: float in [-1.0, 1.0]:
		part(L, "sphere", v(bxp + side * 9, 1.6, bz + 1.5), v(0.4, 0.4, 0), neon(Color(1.0, 0.75, 0.4), 3.0), Vector3.ZERO, false)


func _waterfall() -> void:
	var rock := mat(ROCK, 0.9)
	var rock_d := mat(ROCK_D, 0.9)
	var face := FALL_Z - 2.0  # rotswand
	var back := FALL_Z - 9.0  # achterkant van de grot
	var cave_w := 11.0
	var cave_h := 9.0
	var depth := face - Z_END
	# Rotswand links en rechts van de grot
	for side: float in [-1.0, 1.0]:
		var x0 := cave_w
		var x1 := 100.0
		bx(L, v(side * (x0 + x1) * 0.5, CLIFF_H * 0.5, (face + Z_END) * 0.5), v(x1 - x0, CLIFF_H, depth), rock)
	# Boven de grot
	bx(L, v(0, (cave_h + CLIFF_H) * 0.5, (face + Z_END) * 0.5), v(cave_w * 2, CLIFF_H - cave_h, depth), rock)
	# Achter de grot
	bx(L, v(0, cave_h * 0.5, (back + Z_END) * 0.5), v(cave_w * 2, cave_h, back - Z_END), rock_d)
	# Rotsblokken op de wand voor wat reliëf
	for k in 26:
		var x := rng.randf_range(-95, 95)
		if absf(x) < cave_w + 3:
			continue
		part(L, "sphere", v(x, rng.randf_range(3, CLIFF_H - 2), face + 0.5), v(rng.randf_range(4, 9), rng.randf_range(3, 7), 0), pick([rock, rock_d]))
	# Mos/klimop
	for k in 30:
		bx(L, v(rng.randf_range(-90, 90), rng.randf_range(5, CLIFF_H), face + 0.05), v(rng.randf_range(1, 4), rng.randf_range(2, 8), 0.1), mat(GRASS_D), Vector3.ZERO, false)
	# Het watergordijn (niet botsbaar, een beetje doorzichtig)
	var sheet := StandardMaterial3D.new()
	sheet.albedo_color = Color(0.75, 0.88, 1.0, 0.55)
	sheet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.emission_enabled = true
	sheet.emission = Color(0.5, 0.7, 0.9)
	sheet.emission_energy_multiplier = 0.4
	sheet.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in 7:
		var x := -7.5 + k * 2.5
		var wobble := grp(v(x, CLIFF_H * 0.5, FALL_Z + rng.randf_range(-0.2, 0.2)), Vector3.ZERO, {"mode": "bob", "axis": Vector3.FORWARD, "amount": 0.25, "speed": 3.0 + k * 0.4}, false)
		bx(wobble, Vector3.ZERO, v(2.6, CLIFF_H, 0.15), sheet, Vector3.ZERO, false)
	# Rivier bovenop die over de rand stroomt
	bx(L, v(0, CLIFF_H + 0.06, (face + Z_END) * 0.5), v(16, 0.04, depth), _water_mat(), Vector3.ZERO, false)
	# Nevel en spetters onderaan
	particles(v(0, 1.0, FALL_Z + 2), v(9, 0.8, 2), 140, 2.0, v(0, 0.3, 0), Vector2(0.5, 2.0), [Color(0.9, 0.95, 1.0, 0.6)], 0.5, 70.0)
	particles(v(0, CLIFF_H * 0.5, FALL_Z + 0.3), v(8, CLIFF_H * 0.5, 0.2), 120, 1.4, v(0, -9.0, 0), Vector2(0.5, 1.5), [Color(0.85, 0.95, 1.0, 0.7)], 0.25, 20.0, Vector3.DOWN)
	# Gloeiende kristallen in de grot
	for k in 8:
		var p := v(rng.randf_range(-cave_w + 1, cave_w - 1), rng.randf_range(0.5, cave_h - 1), back + 0.5)
		part(L, "cone", p, v(0.6, 1.6, 0), neon(pick([Color(0.4, 0.9, 1.0), Color(0.8, 0.5, 1.0)]), 3.0), v(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), false)
	light(v(0, 4, back + 2), Color(0.5, 0.8, 1.0), 2.0, 12.0)
	# Achter de waterval langs: zijwaarts door de grot
	gapr("Behind The Falls", 800, v(0, 4, (FALL_Z + back) * 0.5 - 0.5), v(5.5, 7, 3), v(0, 90, 0), true, true)


func _plateau() -> void:
	# Gras bovenop de klif
	bx(L, v(0, CLIFF_H + 0.02, (FALL_Z - 2 + Z_END) * 0.5), v(200, 0.04, FALL_Z - 2 - Z_END), mat(GRASS.lightened(0.05), 0.95), Vector3.ZERO, false)
	# De holle reuzenboom
	var tp := v(-30, CLIFF_H, -340)
	var bark := mat(BARK)
	tube(L, tp + v(0, 3.5, 0), Vector3.ZERO, 3.6, 7, 14, 1.0, bark, [2, 3, 4, 9, 10, 11])
	tube(L, tp + v(0, 13, 0), Vector3.ZERO, 3.2, 12, 14, 1.0, bark)
	bx(L, tp + v(0, 7.4, 0), v(7, 0.6, 7), bark)
	for k in 6:
		var a := k * TAU / 6.0
		bx(L, tp + v(cos(a) * 4.5, 0.6, sin(a) * 4.5), v(4, 1.0, 1.2), bark, v(0, -rad_to_deg(a), 18))
	for c: Vector3 in [v(0, 22, 0), v(-6, 20, 3), v(6, 21, -2), v(2, 25, 4), v(-3, 24, -5)]:
		part(L, "sphere", tp + c, v(rng.randf_range(10, 14), rng.randf_range(7, 9), 0), mat(Color(0.3, 0.6, 0.25)))
	# Hangende lampionnetjes in de boom
	for k in 10:
		part(L, "sphere", tp + v(rng.randf_range(-7, 7), rng.randf_range(15, 19), rng.randf_range(-7, 7)), v(0.5, 0.6, 0), neon(pick([Color(1.0, 0.8, 0.4), Color(1.0, 0.5, 0.6)]), 3.0), Vector3.ZERO, false)
	gapr("Hollow Giant", 700, tp + v(0, 3, 0), v(3.6, 4.5, 7), Vector3.ZERO, true, true)
	# Bloesembomen op het plateau
	for k in 14:
		var p := v(rng.randf_range(-90, 90), CLIFF_H, rng.randf_range(FALL_Z - 20, Z_END + 10))
		if p.distance_to(tp) < 15 or absf(p.x) < 12:
			continue
		_tree(p, rng.randf_range(0.8, 1.4), pick([Color(1.0, 0.7, 0.8), Color(0.35, 0.62, 0.28), Color(1.0, 0.8, 0.85)]))
	# Windmolen
	var wm := v(50, CLIFF_H, -330)
	part(L, "cone", wm + v(0, 8, 0), v(7, 16, 0), mat(Color(0.95, 0.92, 0.85)))
	var rotor := grp(wm + v(0, 14, 3.2), Vector3.ZERO, {"mode": "spin", "axis": Vector3.FORWARD, "speed": 0.7})
	for k in 4:
		bx(rotor, Vector3.ZERO, v(0.6, 18, 0.15), mat(Color(0.6, 0.4, 0.3)), v(0, 0, k * 45.0 + 0.0 if k < 2 else k * 45.0))
	bx(rotor, Vector3.ZERO, v(18, 0.6, 0.15), mat(Color(0.6, 0.4, 0.3)))


func _tree(p: Vector3, sc: float, leaf: Color) -> void:
	part(L, "cyl", p + v(0, 3 * sc, 0), v(0.9 * sc, 6 * sc, 0), mat(BARK))
	part(L, "sphere", p + v(0, 7 * sc, 0), v(6 * sc, 5 * sc, 0), mat(leaf, 0.85))
	part(L, "sphere", p + v(1.5 * sc, 8.5 * sc, 1 * sc), v(4 * sc, 3.5 * sc, 0), mat(leaf.lightened(0.1), 0.85), Vector3.ZERO, false)


func _arch() -> void:
	# Natuurlijke rotsboog midden in het dal
	var c := v(-14, 0, -70)
	var rock := mat(Color(0.75, 0.55, 0.42), 0.9)
	var r := 12.0
	for k in 15:
		var a := PI * k / 14.0
		var p := c + v(cos(a) * r, sin(a) * r * 1.3, 0)
		part(L, "sphere", p, v(5.5, 5.5, 0), rock)
	for side: float in [-1.0, 1.0]:
		part(L, "sphere", c + v(side * r, 0, 0), v(8, 5, 0), rock)
	gapr("Sky Arch", 400, c + v(0, 6, 0), v(16, 11, 3), Vector3.ZERO, true)
	# Mini-boog ernaast: krap!
	var c2 := c + v(26, 0, -14)
	for k in 9:
		var a := PI * k / 8.0
		part(L, "sphere", c2 + v(cos(a) * 3, sin(a) * 3.6, 0), v(2.2, 2.2, 0), rock)
	gapr("Eye Of The Needle", 600, c2 + v(0, 1.6, 0), v(3.2, 2.6, 1.5), Vector3.ZERO, true, true)


func _temple() -> void:
	# Klein wit tempeltje met zuilen op een heuveltje
	var t := v(32, 0, -118)
	var marble := mat(Color(0.95, 0.94, 0.9), 0.4)
	part(L, "hemi", t + v(0, -1, 0), v(26, 6, 0), mat(GRASS))
	bx(L, t + v(0, 1.8, 0), v(12, 0.6, 9), marble)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			part(L, "cyl", t + v(-5 + i * 2.5, 4.6, side * 3.6), v(0.9, 5, 0), marble)
	bx(L, t + v(0, 7.3, 0), v(13, 0.6, 9.6), marble)
	part(L, "cone", t + v(0, 8.6, 0), v(12, 2.2, 0), marble, v(0, 45, 0))
	part(L, "sphere", t + v(0, 4, 0), v(1.2, 1.2, 0), neon(Color(1.0, 0.85, 0.5), 3.0), Vector3.ZERO, false)
	light(t + v(0, 4, 0), Color(1.0, 0.85, 0.5), 2.0, 10.0)
	gapr("Temple Run", 350, t + v(0, 4.5, 0), v(9.5, 4.5, 6), v(0, 90, 0), true)
	# Door twee zuilen heen (krap)
	gapr("Column Thread", 250, t + v(-3.75, 4.5, 3.6), v(1.5, 4.5, 1), v(0, 0, 0), true)


func _rainbow() -> void:
	var cols := [Color(1, 0.2, 0.2), Color(1, 0.55, 0.15), Color(1, 0.9, 0.2), Color(0.3, 0.9, 0.3), Color(0.2, 0.5, 1), Color(0.35, 0.25, 0.9), Color(0.7, 0.3, 0.9)]
	for k in cols.size():
		var m := neon(cols[k], 1.2)
		var gm := m.duplicate() as StandardMaterial3D
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(cols[k], 0.45)
		part(L, "torus", v(40, -4, -205), v(110 - k * 3.2, 0, 1.6), gm, v(90, 15, 0), false)


func _trees() -> void:
	var n := 0
	while n < 60:
		var p := v(rng.randf_range(-92, 92), 0, rng.randf_range(FALL_Z + 8, -8))
		if absf(p.x) < 10 or absf(p.z + 36.0) < 6.0 or (p.x > 40 and p.z < -140 and p.z > -200):
			continue  # middenpad, aquaduct en dorpje vrijhouden
		if p.distance_to(v(0, 0, -170)) < 40 or p.distance_to(v(-14, 0, -70)) < 18 or p.distance_to(v(32, 0, -118)) < 15:
			continue
		var leaf: Color = pick([Color(0.3, 0.6, 0.25), Color(0.38, 0.66, 0.3), Color(1.0, 0.72, 0.8), Color(0.95, 0.6, 0.25), Color(0.25, 0.5, 0.22)])
		_tree(p, rng.randf_range(0.7, 1.5), leaf)
		n += 1


## Duizenden bloemetjes als één MultiMesh.
func _flowers() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.22, 0.22) * s
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 0.8
	fm.emission_enabled = true
	fm.emission = Color(0.15, 0.1, 0.1)
	bm.material = fm
	mm.mesh = bm
	var count := 3500
	mm.instance_count = count
	var cols := [Color(1, 0.3, 0.4), Color(1, 0.85, 0.2), Color(0.95, 0.95, 1), Color(0.6, 0.35, 1), Color(1, 0.55, 0.2), Color(0.3, 0.5, 1)]
	for i in count:
		# Bloemen in plukjes
		var cl := v(rng.randf_range(-92, 92), 0, rng.randf_range(FALL_Z + 6, 12))
		if absf(cl.x) < 2.5 or cl.distance_to(v(0, 0, -170)) < 36:
			cl.x += 40.0 * signf(cl.x + 0.01)
		var p := cl + v(rng.randf_range(-1.5, 1.5), rng.randf_range(0.12, 0.45), rng.randf_range(-1.5, 1.5))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)), p * s))
		mm.set_instance_color(i, cols[(i / 7) % cols.size()])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.add_child(mi)


func _floating_islands() -> void:
	var specs := [[v(-45, 32, -40), 12.0], [v(50, 40, -95), 15.0], [v(-30, 48, -205), 13.0], [v(35, 58, -300), 16.0]]
	for i in specs.size():
		var c: Vector3 = specs[i][0]
		var r: float = specs[i][1]
		var isl := grp(c, Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": 1.2, "speed": 0.35 + i * 0.07, "phase": i * 1.7})
		part(isl, "cone", v(0, -r * 0.55, 0), v(r * 1.9, r * 1.1, 0), mat(ROCK_D), v(180, 0, 0))
		part(isl, "cyl", v(0, 0, 0), v(r * 2, 0.8, 0), mat(GRASS))
		part(isl, "cyl", v(r * 0.2, 3, 0), v(0.6, 6, 0), mat(BARK))
		part(isl, "sphere", v(r * 0.2, 6.5, 0), v(5, 4, 0), mat(Color(1.0, 0.72, 0.8)))
		# Eigen watervalletje van de rand
		var fall := StandardMaterial3D.new()
		fall.albedo_color = Color(0.75, 0.88, 1.0, 0.5)
		fall.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fall.emission_enabled = true
		fall.emission = Color(0.5, 0.7, 0.9)
		fall.emission_energy_multiplier = 0.4
		bx(isl, v(-r * 0.95, -r * 0.6, 0), v(0.1, r * 1.2, 1.5), fall, Vector3.ZERO, false)
		# Gouden ring eronder om doorheen te vliegen
		part(L, "torus", c + v(0, -r * 1.6, 0), v(8, 0, 0.6), neon(Color(1.0, 0.8, 0.3), 2.5), v(90, 0, 0))
		gapr("Sky Ring", 300, c + v(0, -r * 1.6, 0), v(6, 6, 1), Vector3.ZERO, true)


func _balloons() -> void:
	var cols := [[Color(1.0, 0.35, 0.3), Color(1.0, 0.85, 0.3)], [Color(0.3, 0.6, 1.0), Color(1, 1, 1)], [Color(0.6, 0.35, 1.0), Color(1.0, 0.6, 0.8)]]
	var pos := [v(25, 28, -30), v(-40, 45, -150), v(10, 55, -250)]
	for i in 3:
		var b := grp(pos[i], Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": 3.0, "speed": 0.25 + i * 0.05, "phase": i * 2.0})
		for k in 8:
			bx(b, v(0, 0, 0), v(0.3, 9, 9.6), mat(cols[i][k % 2]), v(0, k * 22.5, 0))
		part(b, "sphere", v(0, 0, 0), v(9.4, 10, 0), mat(cols[i][0]))
		part(b, "cone", v(0, -6, 0), v(5, 3, 0), mat(cols[i][1]), v(180, 0, 0))
		bx(b, v(0, -9.5, 0), v(1.6, 1.2, 1.6), mat(BARK))
		part(b, "sphere", v(0, -7.8, 0), v(0.7, 0.9, 0), neon(Color(1.0, 0.6, 0.2), 4.0), Vector3.ZERO, false)


func _utopia_birds() -> void:
	var specs := [
		{kind = "swan", center = v(0, 0, -170), radius = Vector2(24, 20), height = Vector2(3, 6), speed = 5.0, count = 8, size = 0.8},
		{kind = "swallow", center = v(0, 0, -60), radius = Vector2(40, 55), height = Vector2(1.5, 5), speed = 11.0, count = 14, size = 0.6},
		{kind = "parrot", center = v(-50, 0, -100), radius = Vector2(25, 30), height = Vector2(8, 14), speed = 7.0, count = 12, size = 0.7},
		{kind = "parrot", center = v(55, 0, -210), radius = Vector2(20, 26), height = Vector2(9, 15), speed = 7.0, count = 10, size = 0.7},
		{kind = "eagle", center = v(0, 0, -300), radius = Vector2(60, 50), height = Vector2(55, 70), speed = 6.0, count = 3, size = 1.0},
		{kind = "eagle", center = v(30, 0, -120), radius = Vector2(40, 40), height = Vector2(45, 55), speed = 5.5, count = 2, size = 1.0},
		{kind = "dove", center = v(32, 0, -118), radius = Vector2(14, 14), height = Vector2(9, 13), speed = 6.0, count = 10, size = 0.6},
		{kind = "gull", center = v(0, 0, -200), radius = Vector2(50, 40), height = Vector2(18, 26), speed = 5.0, count = 7, size = 0.7},
		{kind = "starling", center = v(0, 0, -250), radius = Vector2(70, 60), height = Vector2(20, 30), speed = 8.0, count = 18, size = 0.6},
		{kind = "swallow", center = v(0, 0, -330), radius = Vector2(50, 40), height = Vector2(32, 38), speed = 11.0, count = 10, size = 0.6},
	]
	for sp in specs:
		var f := BirdFlock.new()
		f.kind = sp.kind
		f.center = sp.center * s
		f.radius = sp.radius * s
		f.height = sp.height * s
		f.speed = sp.speed * s
		f.count = sp.count
		f.bird_size = float(sp.size) * s
		L.add_child(f)
		flocks.append(f)
	# Flamingo's staan aan de oever en vliegen op als je langskomt
	var fl := BirdFlock.new()
	fl.kind = "flamingo"
	fl.center = v(-10, 0, -170) * s
	fl.radius = Vector2(30, 24) * s
	fl.height = Vector2(6, 10) * s
	fl.speed = 5.0 * s
	fl.count = 12
	fl.bird_size = 0.8 * s
	fl.perched = true
	fl.startle_radius = 7.0 * s
	for k in 12:
		var a := -2.6 + k * 0.13
		fl.perch_points.append(v(cos(a) * 33, 1.2, -170 + sin(a) * 33) * s)
	L.add_child(fl)
	flocks.append(fl)
	# Zwanen dobberen op het meer
	var sw := BirdFlock.new()
	sw.kind = "swan"
	sw.center = v(10, 0, -175) * s
	sw.radius = Vector2(20, 16) * s
	sw.height = Vector2(4, 8) * s
	sw.speed = 4.5 * s
	sw.count = 6
	sw.bird_size = 0.8 * s
	sw.perched = true
	sw.startle_radius = 6.0 * s
	for k in 6:
		sw.perch_points.append(v(rng.randf_range(-20, 25), 0.35, -170 + rng.randf_range(-18, 18)) * s)
	L.add_child(sw)
	flocks.append(sw)


func _race_course() -> void:
	var pts := [
		[v(0, 3, -15), 0.0], [v(-14, 6, -70), 0.0], [v(12, 2, -84), 0.0], [v(32, 4.5, -118), 90.0],
		[v(10, 6, -160), 0.0], [v(-20, 3, -190), 0.0], [v(sin(4 * 0.9) * 8.0, 1.2, -228), 0.0],
		[v(0, 4, -262), 90.0], [v(0, CLIFF_H + 6, -300), 0.0], [v(-30, CLIFF_H + 3, -340), 0.0],
		[v(20, CLIFF_H + 12, -380), 120.0], [v(0, CLIFF_H + 20, -250), 180.0],
	]
	for p in pts:
		L.add_race_gate((p[0] as Vector3) * s, float(p[1]), Vector2(4, 3.5) * s)


# =================================================================== aquaduct, vuurtoren, dorp

## Romeins aquaduct dwars door het dal: een rij bogen = een ketting van gaps.
func _aqueduct(z: float) -> void:
	var stone := mat(Color(0.85, 0.75, 0.6), 0.85)
	var stone_d := mat(Color(0.75, 0.65, 0.5), 0.85)
	var span := 9.0
	var ph := 9.0
	var n := 20
	var x0 := -span * n * 0.5
	for k in n + 1:
		var x := x0 + k * span
		bx(L, v(x, ph * 0.5, z), v(1.8, ph, 2.4), stone)
	for k in n:
		var cx := x0 + (k + 0.5) * span
		# Boog: blokjes in een halve cirkel
		for j in 9:
			var a := PI * j / 8.0
			bx(L, v(cx + cos(a) * (span * 0.5 - 0.9), ph + sin(a) * 2.6, z), v(1.4, 1.0, 2.4), stone_d, v(0, 0, rad_to_deg(a) - 90.0))
		bx(L, v(cx, ph + 3.4, z), v(span, 1.0, 2.6), stone)
		gapr("Aqueduct Arch", 150, v(cx, ph * 0.5 + 1.0, z), v(span - 2.4, ph + 1.0, 2.0), Vector3.ZERO, true)
	# Bovenste rij: kleinere boogjes met het waterkanaal erop
	for k in n * 2 + 1:
		var x := x0 + k * span * 0.5
		bx(L, v(x, ph + 5.6, z), v(1.0, 3.4, 1.8), stone)
	for k in n * 2:
		gapr("Upper Arch", 250, v(x0 + (k + 0.5) * span * 0.5, ph + 5.4, z), v(span * 0.5 - 1.3, 2.6, 1.6), Vector3.ZERO, true)
	bx(L, v(0, ph + 7.6, z), v(span * n + 2, 0.6, 2.2), stone)
	bx(L, v(0, ph + 7.95, z), v(span * n, 0.1, 1.2), _water_mat(), Vector3.ZERO, false)
	# Klimop langs de pilaren
	for k in 30:
		bx(L, v(x0 + rng.randf_range(0, span * n), rng.randf_range(2, ph + 6), z + 1.25 * pick([-1.0, 1.0])), v(rng.randf_range(0.6, 1.6), rng.randf_range(1.5, 4), 0.05), mat(Color(0.3, 0.55, 0.25)), Vector3.ZERO, false)


func _lighthouse(p: Vector3) -> void:
	# Eilandje met vuurtoren in het meer, met een draaiend lichtbaken
	part(L, "hemi", p + v(0, -1.0, 0), v(12, 3.5, 0), mat(Color(0.6, 0.55, 0.45)))
	part(L, "hemi", p + v(0, -0.6, 0), v(9, 3.0, 0), mat(GRASS))
	var th := 16.0
	for k in 8:
		var r0 := 2.2 - k * 0.12
		part(L, "cyl", p + v(0, 1.0 + k * th / 8.0 + th / 16.0, 0), v(r0 * 2.0, th / 8.0, 0), mat(Color(0.95, 0.95, 0.95) if k % 2 == 0 else Color(0.85, 0.15, 0.15)))
	bx(L, p + v(0, th + 1.2, 0), v(3.4, 0.25, 3.4), mat(Color(0.2, 0.2, 0.22)))
	part(L, "cyl", p + v(0, th + 2.2, 0), v(2.0, 1.8, 0), glass(Color(1.0, 0.95, 0.7), 0.35), Vector3.ZERO, false)
	part(L, "cone", p + v(0, th + 3.8, 0), v(2.6, 1.6, 0), mat(Color(0.85, 0.15, 0.15)))
	part(L, "sphere", p + v(0, th + 2.2, 0), v(0.9, 0.9, 0), neon(Color(1.0, 0.95, 0.6), 6.0), Vector3.ZERO, false)
	var beam := grp(p + v(0, th + 2.2, 0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 1.2}, false)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.95, 0.7, 0.18)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for e: float in [-1.0, 1.0]:
		part(beam, "cone", v(0, 0, e * 9.0), v(3.0, 18.0, 0), bm, v(e * -90.0, 0, 0), false)
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.95, 0.7)
	sp.light_energy = 6.0
	sp.spot_range = 60.0 * s
	sp.spot_angle = 12.0
	beam.add_child(sp)
	# Railing + deur
	part(L, "torus", p + v(0, th + 1.4, 0), v(3.6, 0, 0.06), mat(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)
	bx(L, p + v(0, 1.8, 2.1), v(0.9, 1.6, 0.2), mat(BARK))
	L.add_pole(p * s + v(0, 1, 0) * s, th * s, 1.8 * s)


func _village(c: Vector3) -> void:
	var walls := [Color(0.95, 0.9, 0.8), Color(0.95, 0.85, 0.7), Color(0.85, 0.9, 0.95), Color(1.0, 0.85, 0.85)]
	var roofs := [Color(0.75, 0.3, 0.2), Color(0.35, 0.4, 0.6), Color(0.45, 0.3, 0.2)]
	for k in 7:
		var p := c + v(rng.randf_range(-12, 12), 0, -15 + k * 5.2 + rng.randf_range(-1, 1))
		var hw := rng.randf_range(4, 6)
		var hd := rng.randf_range(3.5, 5)
		var hh := rng.randf_range(3, 4.5)
		var yaw := rng.randf_range(-20, 20)
		var g := sub(L, p, v(0, yaw, 0))
		bx(g, v(0, hh * 0.5, 0), v(hw, hh, hd), mat(walls[k % walls.size()]))
		var rc: Color = roofs[k % roofs.size()]
		for e: float in [-1.0, 1.0]:
			bx(g, v(0, hh + hd * 0.25, e * hd * 0.27), v(hw + 0.6, 0.25, hd * 0.68), mat(rc), v(e * -38.0, 0, 0))
		# Ramen die warm gloeien, deur, bloembak
		for wx: float in [-hw * 0.28, hw * 0.28]:
			bx(g, v(wx, hh * 0.55, hd * 0.5 + 0.02), v(0.8, 0.8, 0.05), neon(Color(1.0, 0.8, 0.45), 2.0), Vector3.ZERO, false)
			bx(g, v(wx, hh * 0.55 - 0.5, hd * 0.5 + 0.15), v(0.9, 0.18, 0.25), mat(Color(0.5, 0.3, 0.2)), Vector3.ZERO, false)
			for f in 3:
				bx(g, v(wx - 0.3 + f * 0.3, hh * 0.55 - 0.35, hd * 0.5 + 0.15), v(0.15, 0.15, 0.15), neon(pick([PINK, YELLOW, RED]), 1.2), Vector3.ZERO, false)
		bx(g, v(0, 0.9, hd * 0.5 + 0.02), v(0.9, 1.8, 0.05), mat(BARK), Vector3.ZERO, false)
		# Schoorsteen met rook
		bx(g, v(hw * 0.3, hh + hd * 0.4, 0), v(0.6, 1.6, 0.6), mat(Color(0.6, 0.35, 0.25)))
		particles(p + v(0, hh + hd * 0.4 + 1.0, 0), v(0.2, 0.1, 0.2), 30, 4.0, v(0.3, 0.6, 0), Vector2(0.2, 0.5), [Color(0.55, 0.55, 0.6, 0.3)], 0.35, 15.0)
	light(c + v(0, 4, 0), Color(1.0, 0.8, 0.5), 1.5, 16.0)
	# Waterput in het midden
	part(L, "cyl", c + v(0, 0.5, 2), v(2.0, 1.0, 0), mat(Color(0.6, 0.6, 0.62)))
	for e: float in [-0.9, 0.9]:
		part(L, "cyl", c + v(e, 1.6, 2), v(0.15, 1.4, 0), mat(BARK))
	bx(L, c + v(0, 2.4, 2), v(2.6, 0.2, 1.4), mat(Color(0.75, 0.3, 0.2)), v(0, 0, 0))


## Stenen paadje vanaf de start, langs de boog en de tempel naar het meer
func _path() -> void:
	var pts := [v(0, 0, 6), v(-4, 0, -20), v(-10, 0, -50), v(-4, 0, -85), v(14, 0, -105), v(22, 0, -125), v(10, 0, -138)]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := int(a.distance_to(b) / 1.3)
		for k in n:
			var p := a.lerp(b, float(k) / n) + v(rng.randf_range(-0.4, 0.4), 0.03, 0)
			part(L, "cyl", p, v(rng.randf_range(0.7, 1.1), 0.06, 0), mat(Color(0.75, 0.72, 0.68)), Vector3.ZERO, false)


## Vlinders boven de bloemen, libellen boven het meer en bloesemblaadjes in de lucht
func _butterflies() -> void:
	for c: Vector3 in [v(-30, 1.5, -20), v(30, 1.5, -40), v(-40, 1.5, -110), v(45, 1.5, -80), v(-20, 1.5, -230), v(0, 1.5, -10)]:
		particles(c, v(14, 1.0, 14), 60, 6.0, v(0, 0.02, 0), Vector2(0.4, 1.2), [PINK, YELLOW, Color(0.5, 0.7, 1.0), ORANGE, WHITE], 0.18, 180.0)
	particles(v(0, 1.2, -170), v(28, 0.6, 26), 50, 4.0, Vector3.ZERO, Vector2(1.5, 3.0), [Color(0.3, 0.9, 1.0), Color(0.3, 1.0, 0.5)], 0.12, 180.0)
	particles(v(0, 12, -150), v(80, 8, 140), 700, 10.0, v(0.15, -0.25, 0), Vector2(0.1, 0.4), [Color(1.0, 0.75, 0.85), Color(1.0, 0.9, 0.95)], 0.12, 180.0)
