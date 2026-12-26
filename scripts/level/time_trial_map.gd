class_name TimeTrialMap
extends BandoMap
## Time-trial banen nagebouwd van echte, openbare "universal time trial"-baantekeningen: overal
## ter wereld zetten piloten exact dezelfde baan neer en vergelijken hun tijden.
##  - tt_whoop:   whoop-baan in een kamer (5 kleine gates, start op een stoel onder 45°).
##  - tt_prairie: buitenbaan op een grasveld (5 gates en 5 vlaggen, coördinaten in meters).
##  - tt_gym:     gymzaalbaan op een basketbalveld (5 gates en 3 vlaggen, maten in voet).
## Per baan een lijst met elementen in echte meters (x, z), hoogte en eventueel de richting.
## K vergroot de echte maten naar de spelwereld (die is in "whoop-meters").
## Vlaggen worden als smalle gate naast de vlaggenmast gebouwd: je vliegt er aan de buitenkant
## omheen. Gates tellen in beide richtingen (zoals alle race-gates in de vrije maps).

const FT := 0.3048

var track := "tt_prairie"


## Elementen: {p = Vector2(x, z) meters, y = hoogte midden, kind = "gate"/"flag", yaw (graden,
## optioneel; anders de bisectrice van de vlieglijn), side (vlag: kant van de mast, +1/-1)}.
func _layout() -> Dictionary:
	match track:
		"tt_whoop":
			# Gate 3 links, gate 2 + 1 naast elkaar, gate 4 + 5 parallel onder 45° rechts.
			# De stoel staat 3' voor en 4' naast gate 3, ook onder 45°.
			return {k = 4.5, gate = Vector2(0.483, 0.483), start = Vector2(1.22, 0.91), start_yaw = 45.0,
				items = [
					{p = Vector2(1.70, 0.0), y = 0.30, kind = "gate", yaw = 0.0},
					{p = Vector2(1.22, 0.0), y = 0.30, kind = "gate", yaw = 0.0},
					{p = Vector2(0.0, 0.0), y = 0.30, kind = "gate", yaw = -45.0},
					{p = Vector2(3.10, -0.10), y = 0.30, kind = "gate", yaw = 45.0},
					{p = Vector2(3.40, 0.20), y = 0.30, kind = "gate", yaw = 45.0},
				]}
		"tt_gym":
			# Maten in voet vanaf de START-pad (x rechts, z naar voren = -z in het spel)
			return {k = 2.5, gate = Vector2(36.0, 30.0) * 0.0254, start = Vector2(0, 0), start_yaw = 0.0,
				items = [
					{p = Vector2(0, -10) * FT, y = 0.45, kind = "gate", yaw = 0.0},
					{p = Vector2(8, -26.5) * FT, y = 0.45, kind = "gate"},
					{p = Vector2(11.5, -16.5) * FT, y = 0.9, kind = "flag", side = -1.0},
					{p = Vector2(11.5, -6.5) * FT, y = 0.9, kind = "flag", side = 1.0},
					{p = Vector2(-3.5, -1.5) * FT, y = 0.9, kind = "flag", side = 1.0},
					{p = Vector2(-13, -4.5) * FT, y = 0.45, kind = "gate", yaw = 0.0},
					{p = Vector2(-13, -7.6) * FT, y = 0.45, kind = "gate", yaw = 0.0},
					{p = Vector2(-6, -17) * FT, y = 0.45, kind = "gate"},
				]}
		_:
			# Coördinaten van de tekening (meters, raster 1 m), start bij (0, 0)
			return {k = 1.6, gate = Vector2(1.52, 1.52), start = Vector2(0, 4), start_yaw = 0.0,
				items = [
					{p = Vector2(0, 0), y = 0.8, kind = "gate", yaw = 90.0},
					{p = Vector2(24, 0), y = 1.4, kind = "flag", side = 1.0},
					{p = Vector2(14, -18), y = 1.4, kind = "flag", side = -1.0},
					{p = Vector2(24, -32), y = 1.4, kind = "flag", side = 1.0},
					{p = Vector2(0, -36), y = 0.8, kind = "gate"},
					{p = Vector2(0, -28), y = 0.8, kind = "gate", yaw = 0.0},
					{p = Vector2(0, -27), y = 1.4, kind = "flag", side = -1.0},
					{p = Vector2(3, -14), y = 1.4, kind = "flag", side = -1.0},
					{p = Vector2(6, -14), y = 0.8, kind = "gate", yaw = 90.0},
					{p = Vector2(3, -14), y = 1.4, kind = "flag", side = 1.0},
					{p = Vector2(-8, -14), y = 0.8, kind = "gate", yaw = 90.0},
				]}


func build_map() -> void:
	s = L.s
	W = 60.0
	H = 20.0
	var lay := _layout()
	var k: float = lay.k
	match track:
		"tt_whoop":
			_room(k)
		"tt_gym":
			_gym(k)
		_:
			_prairie(k)
	# Posities in spelmaten
	var pts: Array[Vector3] = []
	for e: Dictionary in lay.items:
		var p2: Vector2 = e.p
		pts.append(Vector3(p2.x, float(e.y), p2.y) * k)
	var n := pts.size()
	var gsz: Vector2 = lay.gate
	var made: Array[Vector3] = []
	for i in n:
		var e: Dictionary = lay.items[i]
		var p := pts[i]
		var prev := pts[posmod(i - 1, n)]
		var next := pts[(i + 1) % n]
		var dir := (p - prev).normalized() + (next - p).normalized()
		dir.y = 0.0
		if dir.length() < 0.05:
			dir = Vector3(p.x - prev.x, 0, p.z - prev.z)
		dir = dir.normalized()
		var basis := Basis.looking_at(dir, Vector3.UP)
		if e.has("yaw"):
			basis = Basis(Vector3.UP, deg_to_rad(-float(e.yaw)))
		var gate := RaceGate.new()
		var size := gsz * k
		var center := p
		if e.kind == "flag":
			# Vlaggenmast op het punt, de gate ernaast: je vliegt om de mast heen
			_flag(p, k)
			size = Vector2(gsz.x * 0.9, gsz.y * 1.4) * k
			center = p + basis.x * float(e.get("side", 1.0)) * (size.x * 0.5 + 0.1 * k)
			center.y = size.y * 0.5 + 0.05 * k
		else:
			_gate_stand(center, basis, size)
		# Twee keer langs dezelfde vlag (prairie): niet exact op elkaar
		for q in made:
			if q.distance_to(center) < 0.3:
				center += basis.z * 0.4 * k
		made.append(center)
		gate.transform = Transform3D(basis, center * s)
		L.add_child(gate)
		gate.setup(i, size * s, 0.06 * k * s)
		L.race_gates.append(gate)
	var st: Vector2 = lay.start
	var sp := Vector3(st.x, 0.0, st.y) * k
	if track == "tt_whoop":
		sp.y = 0.47 * k
	var look := (pts[0] - sp)
	look.y = 0.0
	L.spawn_transform = Transform3D(Basis.looking_at(look.normalized(), Vector3.UP), (sp + Vector3.UP * 0.05) * s)


## Poten en voetplaten onder een staande gate (de gate zelf tekent RaceGate).
func _gate_stand(c: Vector3, b: Basis, size: Vector2) -> void:
	var bottom := c.y - size.y * 0.5
	if bottom < 0.05:
		return
	for side: float in [-1.0, 1.0]:
		var foot := c + b.x * side * size.x * 0.5
		var leg := L._box(Vector3(foot.x, bottom * 0.5, foot.z) * s, Vector3(0.05, bottom, 0.05) * s, Color(0.85, 0.86, 0.9), true)
		leg.rotation.y = b.get_euler().y
		L._box(Vector3(foot.x, 0.01, foot.z) * s, Vector3(0.35, 0.02, 0.06) * s, Color(0.5, 0.5, 0.55), false)


## Veervlag: mast met een gebogen doek (rood/wit), zoals bij echte FPV-races.
func _flag(p: Vector3, k: float) -> void:
	var h := 2.6 * k * 0.62
	L._box(Vector3(p.x, h * 0.5, p.z) * s, Vector3(0.05, h, 0.05) * k * Vector3(1, 0, 1) * s + Vector3(0, h * s, 0), Color(0.8, 0.8, 0.82), true)
	var cloth := 0.38 * k
	L._box(Vector3(p.x + cloth * 0.5, h * 0.62, p.z) * s, Vector3(cloth, h * 0.72, 0.02 * k) * s, Color(0.85, 0.12, 0.14), false)
	L._box(Vector3(p.x + cloth * 0.5, h * 0.62, p.z + 0.012 * k) * s, Vector3(cloth * 0.35, h * 0.5, 0.01 * k) * s, Color(0.96, 0.96, 0.96), false)
	L._neon_box(Vector3(p.x, h + 0.04 * k, p.z) * s, Vector3(0.1, 0.06, 0.1) * k * s, Color(1.0, 0.3, 0.2), 2.0)


## Prairie: groot grasveld met een rasterlijn per 4 m, hekje rondom en een paar hooibalen.
func _prairie(k: float) -> void:
	L._box(Vector3(8, -0.5, -18) * k * s, Vector3(90, 1, 90) * k * s, Color(0.32, 0.52, 0.24), true)
	for i in 13:
		var x := -16.0 + i * 4.0
		L._box(Vector3(x, 0.006, -18) * k * s, Vector3(0.04, 0.01, 52) * k * s, Color(0.4, 0.6, 0.3), false)
		var z := -42.0 + i * 4.0
		L._box(Vector3(8, 0.006, z) * k * s, Vector3(52, 0.01, 0.04) * k * s, Color(0.4, 0.6, 0.3), false)
	# Startpad
	L._box(Vector3(0, 0.01, 4) * k * s, Vector3(1.2, 0.02, 1.2) * k * s, Color(0.2, 0.8, 0.35), false)
	# Hek rondom (op afstand) en hooibalen als oriëntatie
	for i in 24:
		var a := float(i) / 24.0 * TAU
		var q := Vector3(8 + cos(a) * 40.0, 0.5, -18 + sin(a) * 40.0)
		L._box(q * k * s, Vector3(0.15, 1.0, 0.15) * k * s, Color(0.45, 0.32, 0.2), false)
	for q: Vector3 in [Vector3(34, 0.5, 6), Vector3(-18, 0.5, -30), Vector3(36, 0.5, -40), Vector3(-14, 0.5, 6)]:
		L._box(q * k * s, Vector3(1.6, 1.0, 1.0) * k * s, Color(0.85, 0.72, 0.36), true)


## Gymzaal: houten basketbalveld met lijnen, muren en een plafond met lampen.
func _gym(k: float) -> void:
	var w := 15.0  # veld 28 × 15 m
	var l := 28.0
	var cz := -3.5
	L._box(Vector3(0, -0.25, cz) * k * s, Vector3(w + 6, 0.5, l + 6) * k * s, Color(0.72, 0.5, 0.3), true)
	for i in 30:
		L._box(Vector3(-w * 0.5 - 3 + i * 0.7, 0.003, cz) * k * s, Vector3(0.01, 0.006, l + 6) * k * s, Color(0.62, 0.42, 0.25), false)
	var white := Color(0.95, 0.95, 0.92)
	L._box(Vector3(0, 0.008, cz) * k * s, Vector3(w, 0.01, 0.06) * k * s, white, false)
	for zz: float in [cz - l * 0.5, cz + l * 0.5]:
		L._box(Vector3(0, 0.008, zz) * k * s, Vector3(w, 0.01, 0.06) * k * s, white, false)
	for xx: float in [-w * 0.5, w * 0.5]:
		L._box(Vector3(xx, 0.008, cz) * k * s, Vector3(0.06, 0.01, l) * k * s, white, false)
	for i in 24:
		var a := float(i) / 24.0 * TAU
		L._box(Vector3(cos(a) * 1.8, 0.008, cz + sin(a) * 1.8) * k * s, Vector3(0.5, 0.01, 0.06) * k * s, white, false).rotation.y = -a + PI * 0.5
	# Startpad (groen) en finishstreep (rood) zoals op de tekening
	L._box(Vector3(0, 0.012, 0.2) * k * s, Vector3(0.9, 0.02, 0.3) * k * s, Color(0.2, 0.85, 0.3), false)
	L._box(Vector3(0, 0.012, -10 * FT) * k * s, Vector3(0.9, 0.02, 0.25) * k * s, Color(0.9, 0.15, 0.12), false)
	# Muren en plafond
	var wall := Color(0.82, 0.8, 0.74)
	var hh := 8.0
	L._box(Vector3(-w * 0.5 - 3, hh * 0.5, cz) * k * s, Vector3(0.3, hh, l + 6) * k * s, wall, true)
	L._box(Vector3(w * 0.5 + 3, hh * 0.5, cz) * k * s, Vector3(0.3, hh, l + 6) * k * s, wall, true)
	L._box(Vector3(0, hh * 0.5, cz - l * 0.5 - 3) * k * s, Vector3(w + 6, hh, 0.3) * k * s, wall, true)
	L._box(Vector3(0, hh * 0.5, cz + l * 0.5 + 3) * k * s, Vector3(w + 6, hh, 0.3) * k * s, wall, true)
	L._box(Vector3(0, hh, cz) * k * s, Vector3(w + 6, 0.3, l + 6) * k * s, Color(0.3, 0.3, 0.33), true)
	for i in 3:
		for j in 4:
			L._neon_box(Vector3(-5 + i * 5, hh - 0.2, cz - 10 + j * 6.6) * k * s, Vector3(1.6, 0.1, 0.5) * k * s, Color(1.0, 0.97, 0.9), 1.6)
	# Basketbalborden aan de korte kanten
	for zz: float in [cz - l * 0.5 + 1.2, cz + l * 0.5 - 1.2]:
		L._box(Vector3(0, 3.3, zz) * k * s, Vector3(1.8, 1.05, 0.05) * k * s, white, true)
		L._neon_box(Vector3(0, 3.05, zz + signf(cz - zz) * 0.3) * k * s, Vector3(0.45, 0.03, 0.45) * k * s, Color(1.0, 0.45, 0.1), 1.2)


## Kamer voor de whoop-baan: houten vloer, kleed, muren, de stoel om vanaf te starten.
func _room(k: float) -> void:
	var cx := 1.7
	var cz := 0.2
	var w := 5.5
	var l := 5.0
	L._box(Vector3(cx, -0.1, cz) * k * s, Vector3(w, 0.2, l) * k * s, Color(0.55, 0.38, 0.24), true)
	L._box(Vector3(cx, 0.004, cz) * k * s, Vector3(4.2, 0.008, 2.6) * k * s, Color(0.36, 0.45, 0.6), false)
	var wall := Color(0.86, 0.82, 0.74)
	var hh := 2.5
	L._box(Vector3(cx - w * 0.5, hh * 0.5, cz) * k * s, Vector3(0.1, hh, l) * k * s, wall, true)
	L._box(Vector3(cx + w * 0.5, hh * 0.5, cz) * k * s, Vector3(0.1, hh, l) * k * s, wall, true)
	L._box(Vector3(cx, hh * 0.5, cz - l * 0.5) * k * s, Vector3(w, hh, 0.1) * k * s, wall, true)
	L._box(Vector3(cx, hh * 0.5, cz + l * 0.5) * k * s, Vector3(w, hh, 0.1) * k * s, wall, true)
	L._box(Vector3(cx, hh, cz) * k * s, Vector3(w, 0.1, l) * k * s, Color(0.95, 0.95, 0.93), true)
	L._neon_box(Vector3(cx, hh - 0.08, cz) * k * s, Vector3(0.6, 0.05, 0.6) * k * s, Color(1.0, 0.92, 0.75), 1.8)
	# Stoel onder 45° (de start)
	var chair := Node3D.new()
	chair.position = Vector3(1.22, 0, 0.91) * k * s
	chair.rotation.y = deg_to_rad(45.0)
	L.add_child(chair)
	var wood := Color(0.75, 0.55, 0.32)
	var seat := 0.45
	_part(chair, Vector3(0, seat, 0), Vector3(0.44, 0.04, 0.44), wood, k)
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.19, 0.19]:
			_part(chair, Vector3(x, seat * 0.5, z), Vector3(0.04, seat, 0.04), wood, k)
	_part(chair, Vector3(0, seat + 0.25, 0.2), Vector3(0.44, 0.5, 0.04), wood, k)
	# Bank en kast langs de muren voor sfeer
	L._box(Vector3(cx, 0.22, cz - l * 0.5 + 0.45) * k * s, Vector3(2.0, 0.45, 0.8) * k * s, Color(0.3, 0.32, 0.4), true)
	L._box(Vector3(cx + w * 0.5 - 0.25, 0.9, cz + 1.2) * k * s, Vector3(0.4, 1.8, 1.0) * k * s, Color(0.4, 0.28, 0.18), true)


func _part(parent: Node3D, pos: Vector3, size: Vector3, col: Color, k: float) -> void:
	var n := L._box(Vector3.ZERO, size * k * s, col, true)
	n.get_parent().remove_child(n)
	n.position = pos * k * s
	parent.add_child(n)
