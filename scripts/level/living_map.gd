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
	_christmas_tree(v(X1 - 0.75, 0, 8.6))
	_fireplace(v(-2.4, 0, Z0))
	_toy_train(v(0.5, 0, 4.6), 1.45)
	_aquarium(v(X0 + 0.35, 0, -5.6))
	_robot_vacuum(v(-1.6, 0, -3.7), 1.0)
	_lego(v(3.4, 0, 1.6))
	_snow_window()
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
	bx(L, v(X0 + 0.04, 1.5, 4), v(0.02, 1.2, 2.2), neon(Color(0.08, 0.12, 0.3), 1.0), Vector3.ZERO, false)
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
	for p: Vector3 in [v(X0 + 0.4, 0, 9.4), v(X0 + 0.4, 0, -1.4)]:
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
		[v(2.3, 1.6, 8.7), 0.0, ORANGE],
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


# =================================================================== kerst & speelgoed

func _christmas_tree(p: Vector3) -> void:
	var green := mat(Color(0.12, 0.42, 0.2), 0.8)
	part(L, "cyl", p + v(0, 0.15, 0), v(0.45, 0.3, 0), mat(Color(0.7, 0.15, 0.15)))
	for k in 5:
		var rr := 1.25 - k * 0.22
		part(L, "cone", p + v(0, 0.55 + k * 0.38, 0), v(rr, 0.7, 0), green)
	# Piek
	part(L, "sphere", p + v(0, 2.55, 0), v(0.22, 0.22, 0), neon(Color(1.0, 0.85, 0.3), 6.0), Vector3.ZERO, false)
	light(p + v(0, 2.5, 0), Color(1.0, 0.85, 0.4), 1.2, 2.5)
	# Lichtjes in een spiraal + ballen
	for i in 70:
		var t := i / 70.0
		var y := 0.35 + t * 2.0
		var rad := (1.25 - (y - 0.35) / 2.0 * 1.0) * 0.5 + 0.03
		var a := t * TAU * 6.0
		part(L, "sphere", p + v(cos(a) * rad, y, sin(a) * rad), v(0.05, 0.05, 0), neon(pick([RED, YELLOW, BLUE, GREEN, PINK]), 5.0), Vector3.ZERO, false)
	for i in 18:
		var y := rng.randf_range(0.5, 2.1)
		var rad := (1.25 - (y - 0.35) / 2.0 * 1.0) * 0.5
		var a := rng.randf() * TAU
		part(L, "sphere", p + v(cos(a) * rad, y, sin(a) * rad), v(0.11, 0.11, 0), chrome() if i % 3 == 0 else mat(pick([RED, Color(0.9, 0.75, 0.2), Color(0.3, 0.5, 0.9)]), 0.2), Vector3.ZERO, false)
	light(p + v(0, 1.2, -0.6), Color(1.0, 0.6, 0.4), 1.0, 2.5)
	# Cadeautjes
	for k in 6:
		var a := k * 1.1 + 0.4
		var bs := rng.randf_range(0.22, 0.4)
		var bp := p + v(cos(a) * 0.75, bs * 0.5, sin(a) * 0.75)
		bx(L, bp, v(bs, bs, bs * 1.2), mat(pick([RED, BLUE, GREEN, Color(0.95, 0.95, 0.95), PURPLE])), v(0, rng.randf_range(0, 90), 0))
		bx(L, bp + v(0, bs * 0.5 + 0.01, 0), v(bs * 1.02, 0.02, 0.05), neon(YELLOW, 1.5), v(0, 0, 0), false)
	# Orbit / Barber Pole rond de kerstboom
	L.add_pole(p * s + v(0, 0.3, 0) * s, 2.2 * s, 0.06 * s)


func _fireplace(p: Vector3) -> void:
	var brick := mat(Color(0.55, 0.25, 0.18), 0.9)
	var stone := mat(Color(0.85, 0.82, 0.78), 0.6)
	var fz := p.z - 0.3
	bx(L, v(p.x, RH * 0.5, p.z - 0.15), v(1.8, RH, 0.3), brick)  # schoorsteenmantel tot plafond
	bx(L, v(p.x, 0.5, fz - 0.15), v(1.6, 1.0, 0.3), brick)
	bx(L, v(p.x, 0.48, fz - 0.29), v(0.9, 0.7, 0.04), mat(Color(0.05, 0.04, 0.04)), Vector3.ZERO, false)  # haard-opening
	bx(L, v(p.x, 1.05, fz - 0.2), v(1.9, 0.08, 0.5), stone)  # schouw
	bx(L, v(p.x, 0.03, fz - 0.55), v(1.8, 0.06, 0.6), stone)
	# Vuur
	var fire := grp(v(p.x, 0.2, fz - 0.4), Vector3.ZERO, {"mode": "pulse", "amount": 0.12, "speed": 9.0}, false)
	for k in 5:
		part(fire, "cone", v(-0.25 + k * 0.12, 0.12, 0), v(0.16, rng.randf_range(0.25, 0.45), 0), neon(pick([Color(1.0, 0.45, 0.1), Color(1.0, 0.75, 0.2), Color(1.0, 0.3, 0.05)]), 5.0), Vector3.ZERO, false)
	for k in 3:
		bx(L, v(p.x - 0.2 + k * 0.2, 0.08, fz - 0.4), v(0.1, 0.08, 0.35), mat(Color(0.3, 0.18, 0.1)), v(0, 20 - k * 20, 0), false)
	particles(v(p.x, 0.5, fz - 0.4), v(0.25, 0.1, 0.1), 40, 1.2, v(0, 0.8, 0), Vector2(0.2, 0.6), [Color(1.0, 0.6, 0.1), Color(1.0, 0.9, 0.4)], 0.03, 25.0)
	var fl := grp(v(p.x, 0.7, fz - 0.9), Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": 0.04, "speed": 13.0}, false)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.55, 0.2)
	ol.light_energy = 2.8
	ol.omni_range = 5.0 * s
	fl.add_child(ol)
	# Kerstsokken aan de schouw
	for k in 3:
		var sp := v(p.x - 0.55 + k * 0.55, 0.85, fz - 0.47)
		bx(L, sp, v(0.14, 0.3, 0.04), mat(pick([RED, GREEN, Color(0.95, 0.95, 0.95)])), Vector3.ZERO, false)
		bx(L, sp + v(0.05, -0.15, 0), v(0.2, 0.1, 0.04), mat(RED), Vector3.ZERO, false)
		bx(L, sp + v(0, 0.16, 0), v(0.16, 0.06, 0.05), mat(WHITE), Vector3.ZERO, false)
	# Kaarsen en een klok op de schouw
	for k in 3:
		part(L, "cyl", v(p.x - 0.7 + k * 0.12, 1.17, fz - 0.15), v(0.05, 0.15, 0), mat(WHITE), Vector3.ZERO, false)
		part(L, "sphere", v(p.x - 0.7 + k * 0.12, 1.28, fz - 0.15), v(0.03, 0.05, 0), neon(Color(1.0, 0.8, 0.3), 6.0), Vector3.ZERO, false)
	part(L, "cyl", v(p.x + 0.55, 1.25, fz - 0.15), v(0.28, 0.06, 0), mat(Color(0.8, 0.7, 0.4)), v(90, 0, 0), false)
	# Slinger boven de schouw
	for k in 14:
		part(L, "sphere", v(p.x - 0.85 + k * 0.13, 1.2 - absf(sin(k * 0.45)) * 0.08, fz - 0.32), v(0.09, 0.07, 0), mat(Color(0.15, 0.45, 0.2)), Vector3.ZERO, false)


func _toy_train(c: Vector3, rad: float) -> void:
	# Rails
	var rail := mat(Color(0.6, 0.6, 0.65), 0.3)
	for e: float in [-0.05, 0.05]:
		part(L, "torus", c + v(0, 0.012, 0), v((rad + e) * 2, 0, 0.012), rail, Vector3.ZERO, false)
	for k in 48:
		var a := k * TAU / 48.0
		bx(L, c + v(cos(a) * rad, 0.005, sin(a) * rad), v(0.03, 0.01, 0.16), mat(WOOD_D), v(0, -rad_to_deg(a), 0), false)
	# Trein draait rond (de wagons botsen mee!)
	var train := grp(c, Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 0.55})
	var cols := [RED, BLUE, YELLOW, GREEN]
	for k in 5:
		var a := -k * 0.17
		var p := v(cos(a) * rad, 0.07, sin(a) * rad)
		var yaw := -rad_to_deg(a)
		if k == 0:
			bx(train, p, v(0.11, 0.1, 0.2), mat(Color(0.15, 0.15, 0.18)), v(0, yaw, 0))
			part(train, "cyl", p + v(0, 0.08, 0), v(0.05, 0.08, 0), mat(Color(0.15, 0.15, 0.18)), Vector3.ZERO, false)
			part(train, "sphere", p + v(cos(a + 0.12) * 0.0, 0.02, 0) + v(-sin(a), 0, cos(a)) * 0.1, v(0.04, 0.04, 0), neon(Color(1.0, 0.95, 0.7), 6.0), Vector3.ZERO, false)
		else:
			bx(train, p, v(0.1, 0.08, 0.18), mat(cols[k % cols.size()]), v(0, yaw, 0))
			bx(train, p + v(0, 0.06, 0), v(0.08, 0.04, 0.14), mat(pick([Color(0.9, 0.7, 0.3), WHITE, PINK])), v(0, yaw, 0), false)
	# Stoomwolkjes boven de locomotief zijn te klein; een fluitje via de tunnel:
	var tun := v(c.x + rad, 0, c.z)
	for k in 7:
		var a := PI * k / 6.0
		bx(L, tun + v(0, sin(a) * 0.16, cos(a) * 0.16), v(0.24, 0.05, 0.06), mat(Color(0.4, 0.55, 0.3)), v(rad_to_deg(a), 0, 0), false)
	gapr("Choo Choo Tunnel", 900, tun + v(0, 0.08, 0), v(0.2, 0.14, 0.22), v(0, 90, 0), true, true)


func _aquarium(p: Vector3) -> void:
	bx(L, p + v(0, 0.4, 0), v(0.45, 0.8, 1.5), mat(Color(0.18, 0.18, 0.22)))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.2, 0.6, 0.9, 0.35)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.emission_enabled = true
	water.emission = Color(0.1, 0.4, 0.7)
	water.emission_energy_multiplier = 0.8
	water.roughness = 0.05
	bx(L, p + v(0, 1.15, 0), v(0.42, 0.7, 1.45), water)
	bx(L, p + v(0, 0.82, 0), v(0.4, 0.05, 1.4), mat(Color(0.85, 0.75, 0.5)), Vector3.ZERO, false)
	for k in 5:
		bx(L, p + v(0, 0.95, -0.6 + k * 0.3), v(0.04, rng.randf_range(0.15, 0.45), 0.04), neon(Color(0.2, 0.8, 0.4), 0.8), v(rng.randf_range(-15, 15), 0, 0), false)
	var fish := grp(p + v(0, 1.15, 0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.RIGHT, "speed": 0.4}, false)
	for k in 6:
		bx(fish, v(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.55, 0.55)), v(0.03, 0.06, 0.1), neon(pick([ORANGE, YELLOW, BLUE, PINK]), 2.5), Vector3.ZERO, false)
	particles(p + v(0, 1.1, 0.4), v(0.05, 0.25, 0.05), 20, 1.5, v(0, 0.3, 0), Vector2(0.05, 0.15), [Color(0.8, 0.95, 1.0)], 0.025, 10.0)
	light(p + v(0.4, 1.4, 0), Color(0.3, 0.7, 1.0), 1.2, 2.5)


func _robot_vacuum(c: Vector3, rad: float) -> void:
	var rv := grp(c, Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": -0.35})
	var p := v(rad, 0.05, 0)
	part(rv, "cyl", p, v(0.35, 0.09, 0), mat(Color(0.12, 0.12, 0.14), 0.3))
	part(rv, "torus", p + v(0, 0.05, 0), v(0.3, 0, 0.02), neon(Color(0.2, 0.7, 1.0), 3.0), Vector3.ZERO, false)
	# De kat rijdt mee
	var cat := p + v(0, 0.1, 0)
	part(rv, "sphere", cat + v(0, 0.08, 0), v(0.22, 0.16, 0), mat(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)
	part(rv, "sphere", cat + v(0, 0.17, 0.09), v(0.12, 0.11, 0), mat(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)
	for ex: float in [-0.03, 0.03]:
		part(rv, "sphere", cat + v(ex, 0.19, 0.145), v(0.02, 0.02, 0), neon(YELLOW, 4.0), Vector3.ZERO, false)
		part(rv, "cone", cat + v(ex * 1.4, 0.24, 0.08), v(0.04, 0.06, 0), mat(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)


func _lego(p: Vector3) -> void:
	# Toren van LEGO-blokjes met een boog om doorheen te vliegen
	var cols := [RED, BLUE, YELLOW, GREEN, WHITE]
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var bp := p + v(side * 0.25, 0.05 + k * 0.1, 0)
			bx(L, bp, v(0.16, 0.096, 0.32), mat(cols[(k + int(side > 0)) % cols.size()], 0.25))
			for sx: float in [-0.04, 0.04]:
				for sz: float in [-0.12, -0.04, 0.04, 0.12]:
					part(L, "cyl", bp + v(sx, 0.055, sz), v(0.045, 0.02, 0), mat(cols[(k + int(side > 0)) % cols.size()], 0.25), Vector3.ZERO, false)
	for k in 3:
		bx(L, p + v(0, 0.85 + k * 0.1, 0), v(0.66, 0.096, 0.32), mat(cols[(k + 2) % cols.size()], 0.25))
	part(L, "sphere", p + v(0, 1.2, 0), v(0.14, 0.14, 0), neon(YELLOW, 3.0), Vector3.ZERO, false)
	gapr("Lego Arch", 500, p + v(0, 0.4, 0), v(0.32, 0.75, 0.3), Vector3.ZERO, true)
	# Losse blokjes op de grond
	for k in 10:
		bx(L, p + v(rng.randf_range(-0.9, 0.9), 0.05, rng.randf_range(-0.6, 0.9)), v(0.16, 0.096, 0.08 * rng.randi_range(2, 4)), mat(pick(cols), 0.25), v(0, rng.randf_range(0, 180), 0), false)


func _snow_window() -> void:
	# Buiten het raam sneeuwt het
	particles(v(X0 + 0.09, 1.6, 4), v(0.01, 0.55, 1.0), 60, 3.0, v(0, -0.25, 0), Vector2(0.02, 0.08), [Color(1, 1, 1)], 0.03, 40.0)
