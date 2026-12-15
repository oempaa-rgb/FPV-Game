class_name LivingMap
extends BandoMap
## Vrije map: huiskamer + keuken, gemaakt voor tinywhoops (1 eenheid = 1 meter bij een whoop).
## Bank om onderdoor te vliegen · salontafel · tv-meubel · boekenkast met gat · plafondventilator ·
## eettafel met stoelen · planten · keuken met kookeiland en hanglampen · kattenluik ·
## en overal neon whoop-gates.

const WALLPAPER := Color(0.62, 0.52, 0.5)
const WOOD := Color(0.45, 0.3, 0.18)
const WOOD_D := Color(0.3, 0.2, 0.12)
const FABRIC := Color(0.25, 0.32, 0.45)
const RH := 2.7  # plafondhoogte

const X0 := -5.0
const X1 := 5.0
const Z0 := 10.0  # achterwand woonkamer
const ZK := -2.0  # muur tussen woonkamer en keuken
const Z1 := -9.0  # achterwand keuken


func build_map() -> void:
	s = L.s
	W = 10.0
	H = RH
	_room_shell()
	_living()
	_kitchen()
	_lights()
	if L.def.get("race", false):
		_race_course()
	else:
		_whoop_gates()


func _room_shell() -> void:
	var wall := mat(WALLPAPER, 0.9)
	# Vloer: houten planken in twee tinten
	for k in 20:
		bx(L, v(X0 + 0.25 + k * 0.5, -0.05, (Z0 + Z1) * 0.5), v(0.5, 0.1, Z0 - Z1), mat(WOOD if k % 2 == 0 else WOOD.darkened(0.12), 0.6))
	bx(L, v(0, RH + 0.05, (Z0 + Z1) * 0.5), v(X1 - X0, 0.1, Z0 - Z1), mat(Color(0.75, 0.74, 0.7)))
	for side: float in [-1.0, 1.0]:
		bx(L, v(side * (X1 + 0.05), RH * 0.5, (Z0 + Z1) * 0.5), v(0.1, RH, Z0 - Z1), wall)
	bx(L, v(0, RH * 0.5, Z0 + 0.05), v(X1 - X0, RH, 0.1), wall)
	bx(L, v(0, RH * 0.5, Z1 - 0.05), v(X1 - X0, RH, 0.1), mat(Color(0.8, 0.8, 0.78)))
	# Plinten
	for side: float in [-1.0, 1.0]:
		bx(L, v(side * (X1 - 0.01), 0.05, (Z0 + Z1) * 0.5), v(0.02, 0.1, Z0 - Z1), mat(Color(0.9, 0.9, 0.88)), Vector3.ZERO, false)
	# Tussenmuur met deur (links), doorgeefluik (midden) en kattenluik (rechts onder)
	var door_x := -3.2
	var dw := 0.9
	var dh := 2.05
	var t := 0.12
	var segs := [[X0, door_x - dw * 0.5], [door_x + dw * 0.5, X1]]
	for sg in segs:
		var a: float = sg[0]
		var b: float = sg[1]
		if b - a > 0.01:
			# Gaten: doorgeefluik (x -0.6..0.6, y 1.1..1.6) en kattenluik (x 3.0..3.3, y 0.02..0.32)
			_wall_with_holes(a, b, ZK, t, wall, [Rect2(-0.6, 1.1, 1.2, 0.5), Rect2(3.0, 0.02, 0.3, 0.3)])
	bx(L, v(door_x, (dh + RH) * 0.5, ZK), v(dw, RH - dh, t), wall)
	# Kattenluik-klepje (beweegt mee)
	var flap := grp(v(3.15, 0.32, ZK + 0.07), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.5, "speed": 1.2}, false)
	bx(flap, v(0, -0.15, 0), v(0.28, 0.28, 0.01), glass(Color(0.7, 0.8, 0.9), 0.35), Vector3.ZERO, false)
	gapr("Cat Flap", 900, v(3.15, 0.17, ZK), v(0.26, 0.26, 0.4), Vector3.ZERO, true, true)
	gapr("Serving Hatch", 400, v(0, 1.35, ZK), v(1.1, 0.45, 0.4), Vector3.ZERO, true)
	gapr("Kitchen Door", 150, v(door_x, 1.0, ZK), v(0.8, 1.9, 0.4), Vector3.ZERO, true)
	# Raam met gordijnen in de zijmuur
	bx(L, v(X0 + 0.04, 1.5, 4), v(0.02, 1.2, 2.2), glass(Color(0.2, 0.3, 0.5), 0.5), Vector3.ZERO, false)
	for k in 2:
		var cur := grp(v(X0 + 0.15, RH - 0.1, 4 - 1.3 + k * 2.6), Vector3.ZERO, {"mode": "swing", "axis": Vector3.FORWARD, "amount": 0.05, "speed": 0.8}, false)
		bx(cur, v(0, -1.1, 0), v(0.05, 2.2, 0.5), mat(Color(0.55, 0.15, 0.2)), Vector3.ZERO, false)


## Muurstuk van x a tot b met rechthoekige gaten (x/y in wereld-whoopmeters).
func _wall_with_holes(a: float, b: float, z: float, t: float, m: Material, holes: Array) -> void:
	var xs := [a, b]
	for hr: Rect2 in holes:
		if hr.position.x >= a and hr.end.x <= b:
			xs.append(hr.position.x)
			xs.append(hr.end.x)
	xs.sort()
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.005:
			continue
		var cx := (x0 + x1) * 0.5
		var hole: Rect2 = Rect2()
		for hr: Rect2 in holes:
			if cx > hr.position.x and cx < hr.end.x:
				hole = hr
		if hole.size == Vector2.ZERO:
			bx(L, v(cx, RH * 0.5, z), v(x1 - x0, RH, t), m)
		else:
			if hole.position.y > 0.005:
				bx(L, v(cx, hole.position.y * 0.5, z), v(x1 - x0, hole.position.y, t), m)
			bx(L, v(cx, (hole.end.y + RH) * 0.5, z), v(x1 - x0, RH - hole.end.y, t), m)


func _living() -> void:
	# Kleed
	bx(L, v(0.5, 0.005, 4.5), v(3.5, 0.01, 2.5), mat(Color(0.55, 0.25, 0.2), 0.95), Vector3.ZERO, false)
	# Bank op pootjes: onder de bank door = Couch Dive
	var cb := v(0.5, 0, 6.8)
	bx(L, cb + v(0, 0.33, 0), v(2.4, 0.22, 0.9), mat(FABRIC))
	bx(L, cb + v(0, 0.65, 0.4), v(2.4, 0.6, 0.18), mat(FABRIC))
	for side: float in [-1.0, 1.0]:
		bx(L, cb + v(side * 1.25, 0.45, 0), v(0.18, 0.45, 0.9), mat(FABRIC.darkened(0.15)))
	for c: Vector2 in [Vector2(-1.1, -0.35), Vector2(1.1, -0.35), Vector2(-1.1, 0.35), Vector2(1.1, 0.35)]:
		bx(L, cb + v(c.x, 0.11, c.y), v(0.06, 0.22, 0.06), mat(WOOD_D))
	for k in 3:
		bx(L, cb + v(-0.75 + k * 0.75, 0.5, 0.05), v(0.65, 0.12, 0.65), mat(pick([Color(0.8, 0.5, 0.2), Color(0.3, 0.6, 0.5), FABRIC.lightened(0.2)])), v(0, 0, rng.randf_range(-6, 6)), false)
	gapr("Couch Dive", 600, cb + v(0, 0.11, 0), v(2.0, 0.16, 1.0), v(0, 0, 0), true)
	# Salontafel (glas)
	var ct := v(0.5, 0, 4.6)
	bx(L, ct + v(0, 0.42, 0), v(1.3, 0.03, 0.7), glass(Color(0.6, 0.8, 0.9), 0.35))
	for c: Vector2 in [Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(-0.6, 0.3), Vector2(0.6, 0.3)]:
		bx(L, ct + v(c.x, 0.21, c.y), v(0.04, 0.42, 0.04), mat(STEEL))
	gapr("Under The Table", 350, ct + v(0, 0.2, 0), v(1.1, 0.3, 0.6), v(0, 90, 0), true)
	# Tv-meubel + tv (gloeit blauw)
	var tv := v(0.5, 0, 1.2)
	bx(L, tv + v(0, 0.25, 0), v(2.2, 0.5, 0.45), mat(WOOD_D))
	bx(L, tv + v(0, 0.95, 0), v(1.6, 0.9, 0.05), mat(BLACK))
	bx(L, tv + v(0, 0.95, 0.03), v(1.5, 0.82, 0.01), psy(1.0, 0.3), Vector3.ZERO, false)
	light(tv + v(0, 1.0, 0.5), Color(0.3, 0.5, 1.0), 1.5, 3.0)
	# Vrijstaande boekenkast als roomdivider met een gat (vlieg door de kast!)
	var bk := v(X1 - 1.4, 0, 6.0)
	bx(L, bk + v(0, 1.1, -1.0), v(0.4, 2.2, 0.05), mat(WOOD))
	bx(L, bk + v(0, 1.1, 1.0), v(0.4, 2.2, 0.05), mat(WOOD))
	for k in 5:
		var sy := 0.05 + k * 0.5
		bx(L, bk + v(0, sy, 0), v(0.4, 0.04, 2.0), mat(WOOD))
		if k == 4:
			continue
		var bz := -0.9
		while bz < 0.9:
			var bw := rng.randf_range(0.04, 0.09)
			if k == 2 and bz > -0.35 and bz < 0.35:
				bz += 0.7  # het gat
				continue
			bx(L, bk + v(-0.02, sy + 0.2, bz), v(0.3, rng.randf_range(0.28, 0.4), bw), mat(pick([RED, BLUE, Color(0.2, 0.5, 0.3), Color(0.8, 0.7, 0.3)]).darkened(0.3)), Vector3.ZERO, false)
			bz += bw + 0.01
	gapr("Bookshelf Slot", 700, bk + v(0, 1.27, 0), v(0.6, 0.38, 0.5), v(0, -90, 0), true, true)
	# Plafondventilator met lamp (draait!)
	var fan := grp(v(0.5, RH - 0.35, 4.4), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 2.5})
	for k in 4:
		bx(fan, v(0, 0, 0), v(1.4, 0.02, 0.16), mat(WOOD), v(0, k * 45.0, 0))
	part(L, "sphere", v(0.5, RH - 0.45, 4.4), v(0.22, 0.18, 0), neon(Color(1.0, 0.85, 0.6), 2.5), Vector3.ZERO, false)
	L.add_pole(v(0.5, RH - 0.36, 4.4) * s, 0.36 * s, 0.025 * s)
	# Planten
	for p: Vector3 in [v(X0 + 0.4, 0, 9.4), v(X1 - 0.4, 0, 9.4), v(X0 + 0.4, 0, -1.4)]:
		part(L, "cyl", p + v(0, 0.2, 0), v(0.35, 0.4, 0), mat(Color(0.7, 0.4, 0.25)))
		for k in 6:
			bx(L, p + v(0, 0.6, 0), v(0.08, 0.6, 0.02), mat(Color(0.2, 0.5, 0.2)), v(rng.randf_range(-35, 35), k * 30.0, rng.randf_range(-35, 35)), false)
	# Eettafel met stoelen
	var dt := v(-2.8, 0, 3.0)
	bx(L, dt + v(0, 0.75, 0), v(1.0, 0.04, 1.8), mat(WOOD))
	for c: Vector2 in [Vector2(-0.45, -0.85), Vector2(0.45, -0.85), Vector2(-0.45, 0.85), Vector2(0.45, 0.85)]:
		bx(L, dt + v(c.x, 0.37, c.y), v(0.05, 0.74, 0.05), mat(WOOD_D))
	for k in 4:
		var cz := -0.5 + (k % 2) * 1.0
		var cx := (-0.75 if k < 2 else 0.75)
		bx(L, dt + v(cx, 0.45, cz), v(0.42, 0.04, 0.42), mat(WOOD_D))
		bx(L, dt + v(cx + signf(cx) * 0.2, 0.7, cz), v(0.04, 0.5, 0.42), mat(WOOD_D))
	gapr("Dinner Dash", 300, dt + v(0, 0.35, 0), v(0.9, 0.5, 1.6), v(0, 0, 0), true)
	# Lichtslinger langs het plafond
	for k in 18:
		bx(L, v(X0 + 0.3 + k * 0.55, RH - 0.15 - absf(sin(k * 0.6)) * 0.12, Z0 - 0.15), v(0.04, 0.04, 0.04),
			neon(pick([YELLOW, ORANGE, PINK, BLUE]), 4.0), Vector3.ZERO, false)


func _kitchen() -> void:
	var counter := mat(Color(0.85, 0.85, 0.82), 0.3)
	var cab := mat(Color(0.2, 0.3, 0.32))
	# Aanrecht langs de achterwand + bovenkastjes
	bx(L, v(0, 0.45, Z1 + 0.32), v(X1 - X0 - 0.2, 0.9, 0.6), cab)
	bx(L, v(0, 0.92, Z1 + 0.32), v(X1 - X0 - 0.2, 0.04, 0.64), counter)
	bx(L, v(-1.5, 1.85, Z1 + 0.2), v(5.5, 0.7, 0.35), cab)
	# Koelkast
	bx(L, v(X1 - 0.45, 0.95, Z1 + 0.45), v(0.75, 1.9, 0.7), mat(Color(0.8, 0.82, 0.85), 0.25))
	bx(L, v(X1 - 0.12, 1.3, Z1 + 0.82), v(0.03, 0.4, 0.03), mat(STEEL), Vector3.ZERO, false)
	# Kookeiland met open onderkant (vlieg erdoorheen)
	var isl := v(0.5, 0, -5.2)
	bx(L, isl + v(0, 0.92, 0), v(2.2, 0.06, 0.9), counter)
	for side: float in [-1.0, 1.0]:
		bx(L, isl + v(side * 1.05, 0.45, 0), v(0.1, 0.9, 0.9), cab)
	bx(L, isl + v(0, 0.06, 0), v(2.2, 0.12, 0.9), cab)
	gapr("Island Hop", 400, isl + v(0, 0.5, 0), v(1.8, 0.6, 0.6), v(0, 0, 0), true)
	# Hanglampen boven het eiland
	for k in 3:
		var hx := -0.4 + k * 0.9
		bx(L, v(hx + 0.5, RH - 0.4, -5.2), v(0.01, 0.8, 0.01), mat(BLACK), Vector3.ZERO, false)
		part(L, "cone", v(hx + 0.5, RH - 0.85, -5.2), v(0.3, 0.2, 0), mat(Color(0.15, 0.3, 0.25)), Vector3.ZERO, false)
		part(L, "sphere", v(hx + 0.5, RH - 0.95, -5.2), v(0.08, 0.08, 0), neon(Color(1.0, 0.85, 0.6), 4.0), Vector3.ZERO, false)
	# Fruitschaal en een kat
	part(L, "hemi", isl + v(0.5, 0.95, 0), v(0.3, 0.3, 0), mat(Color(0.9, 0.9, 0.9)), v(180, 0, 0), false)
	var cat := v(3.8, 0, -1.2)
	part(L, "sphere", cat + v(0, 0.15, 0), v(0.25, 0.22, 0), mat(Color(0.95, 0.55, 0.2)))
	part(L, "sphere", cat + v(0, 0.3, 0.13), v(0.14, 0.13, 0), mat(Color(0.95, 0.55, 0.2)))
	for ex: float in [-0.035, 0.035]:
		part(L, "sphere", cat + v(ex, 0.32, 0.19), v(0.025, 0.025, 0), neon(GREEN, 4.0), Vector3.ZERO, false)


func _lights() -> void:
	# Staande lamp (warm) en wat sfeerlicht
	var fl := v(X0 + 0.5, 0, 8.6)
	part(L, "cyl", fl + v(0, 0.8, 0), v(0.04, 1.6, 0), mat(STEEL))
	part(L, "cone", fl + v(0, 1.65, 0), v(0.45, 0.35, 0), mat(Color(0.95, 0.85, 0.6)), v(180, 0, 0), false)
	light(fl + v(0, 1.5, 0), Color(1.0, 0.75, 0.45), 3.0, 6.0)
	light(v(0.5, RH - 0.6, 4.4), Color(1.0, 0.85, 0.6), 2.5, 6.0)
	light(v(0.5, RH - 1.0, -5.2), Color(1.0, 0.85, 0.6), 2.5, 6.0)
	light(v(-3, 2.0, 8), Color(0.5, 0.4, 1.0), 0.8, 4.0)
	# Inbouwspotjes in het plafond
	for p: Vector3 in [v(-3, RH - 0.05, 7.5), v(3, RH - 0.05, 7.5), v(-3, RH - 0.05, 2.0), v(3, RH - 0.05, 2.0), v(-2.5, RH - 0.05, -7.0), v(2.5, RH - 0.05, -3.5)]:
		part(L, "cyl", p, v(0.14, 0.02, 0), neon(Color(1.0, 0.9, 0.75), 4.0), Vector3.ZERO, false)
		var sp := SpotLight3D.new()
		sp.position = (p - v(0, 0.05, 0)) * s
		sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.light_color = Color(1.0, 0.85, 0.65)
		sp.light_energy = 3.0
		sp.spot_range = 4.0 * s
		sp.spot_angle = 55.0
		L.add_child(sp)
	# Startplek: een muismat
	bx(L, v(0, 0.01, 8), v(0.5, 0.01, 0.4), neon(ORANGE, 1.0), Vector3.ZERO, false)


## Neon whoop-gates door de kamer (alleen in vrij vliegen).
func _whoop_gates() -> void:
	var gates := [
		[v(0.5, 1.3, 5.6), 0.0, BLUE], [v(-2.8, 1.5, 5.6), 0.0, ORANGE], [v(2.8, 1.2, 2.8), 30.0, YELLOW],
		[v(-1.2, 0.5, 2.0), 0.0, PINK], [v(0.5, 1.8, -4.0), 0.0, BLUE], [v(-3.6, 0.7, -6.5), 90.0, GREEN],
		[v(3.5, 1.6, 8.0), 0.0, ORANGE],
	]
	for gd in gates:
		var g := sub(L, gd[0], v(0, gd[1], 0))
		var c: Color = gd[2]
		for part_def in [[v(0, 0.3, 0), v(0.65, 0.03, 0.03)], [v(0, -0.3, 0), v(0.65, 0.03, 0.03)], [v(-0.31, 0, 0), v(0.03, 0.6, 0.03)], [v(0.31, 0, 0), v(0.03, 0.6, 0.03)]]:
			bx(g, part_def[0], part_def[1], neon(c, 2.5))
		gapr("Whoop Gate", 200, gd[0], v(0.55, 0.5, 0.2), v(0, gd[1], 0), true)
	# Een staande "ladder" van 3 whoop-gates boven elkaar
	for k in 3:
		var g := sub(L, v(-1.5, 0.45 + k * 0.75, -0.5))
		for part_def in [[v(0, 0.3, 0), v(0.65, 0.03, 0.03)], [v(-0.31, 0, 0), v(0.03, 0.6, 0.03)], [v(0.31, 0, 0), v(0.03, 0.6, 0.03)]]:
			bx(g, part_def[0], part_def[1], neon([BLUE, ORANGE, YELLOW][k], 2.5))


## Race: rondje woonkamer → keuken → terug door het luik.
func _race_course() -> void:
	var pts := [
		[v(0.5, 1.0, 6.0), 0.0], [v(-2.8, 1.4, 4.4), 20.0], [v(-3.2, 1.0, ZK), 0.0], [v(-2.0, 1.2, -6.5), 60.0],
		[v(0.5, 0.5, -5.2), 90.0], [v(3.5, 1.3, -6.0), 0.0], [v(0, 1.35, ZK), 180.0], [v(3.8, 1.2, 3.0), 180.0],
		[v(0.5, 1.6, 9.0), 270.0],
	]
	for p in pts:
		L.add_race_gate((p[0] as Vector3) * s, float(p[1]), Vector2(0.7, 0.6) * s)
