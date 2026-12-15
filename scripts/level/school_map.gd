class_name SchoolMap
extends BandoMap
## Vrije map: een school 's avonds (of overdag).
## Schoolplein met vlaggenmast, fietsenstalling, klimrek, schommels en goals ·
## hoofdgebouw van 3 verdiepingen met klaslokalen, lange gangen en een trappenhuis ·
## gymzaal met basketbalringen, touwen en wandrekken · klokkentoren met een ramen-ladder.
##
## Start bij z = 8, het gebouw ligt richting -Z.

const BRICK_S := Color(0.45, 0.22, 0.16)
const PLASTER := Color(0.62, 0.6, 0.55)
const FLOOR_S := Color(0.35, 0.3, 0.26)
const BOARD := Color(0.08, 0.2, 0.12)

const BX0 := -30.0  # hoofdgebouw x
const BX1 := 30.0
const BZ0 := -20.0  # voorgevel
const BZ1 := -36.0  # achtergevel
const FL := 4.0  # verdiepingshoogte


func build_map() -> void:
	s = L.s
	W = 60.0
	H = 14.0
	_school_ground()
	_school_perimeter()
	_main_building()
	_gym()
	_bell_tower()
	_playground()
	_yard_lights()
	_school_birds()
	_school_bus(v(-52, 0, -4))
	_car_park()
	_roof()
	_xmas_tree(v(31, 0, 13), 10.0)
	_snowman(v(-30, 0, -6))
	_string_lights()
	_trees()
	if L.def.get("race", false):
		_race_course()


func _school_ground() -> void:
	bx(L, v(0, -0.25, -30), v(150, 0.5, 120), mat(Color(0.82, 0.86, 0.92), 0.9))  # sneeuw
	# Sneeuwhoopjes en sneeuwval
	for k in 40:
		var hp := v(rng.randf_range(-68, 68), -0.2, rng.randf_range(-84, 24))
		if absf(hp.x) < 36 and hp.z > -20 and hp.z < 16:
			continue
		part(L, "hemi", hp, v(rng.randf_range(2, 6), rng.randf_range(0.8, 1.6), 0), mat(Color(0.9, 0.93, 0.98), 0.9), Vector3.ZERO, false)
	particles(v(0, 18, -25), v(65, 10, 50), 5000, 9.0, v(0, -1.2, 0), Vector2(0.2, 0.6), [Color(1, 1, 1), Color(0.85, 0.9, 1.0)], 0.12, 60.0, Vector3.DOWN)
	bx(L, v(0, 0.01, -2), v(70, 0.04, 34), mat(ASPHALT, 0.85), Vector3.ZERO, false)  # schoolplein
	# Belijning van een speelveld
	var line := neon(Color(0.9, 0.9, 0.95), 0.6)
	for x in [-18.0, 18.0]:
		bx(L, v(x, 0.04, -2), v(0.15, 0.02, 24), line, Vector3.ZERO, false)
	for z in [10.0, -14.0]:
		bx(L, v(0, 0.04, z), v(36, 0.02, 0.15), line, Vector3.ZERO, false)
	part(L, "torus", v(0, 0.04, -2), v(8, 0, 0.15), line, Vector3.ZERO, false)
	# Hinkelbaan in kleur
	for k in 6:
		bx(L, v(-24, 0.04, 6 - k * 1.2), v(1.0, 0.02, 1.0), neon(pick([PINK, BLUE, YELLOW, GREEN]), 0.8), Vector3.ZERO, false)
	# Startplek
	bx(L, v(0, 0.05, 8), v(2.4, 0.1, 2.4), mat(CONCRETE))
	part(L, "torus", v(0, 0.11, 8), v(2.4, 0, 0.1), neon(ORANGE, 2.0), Vector3.ZERO, false)


func _school_perimeter() -> void:
	var fence := glass(Color(0.4, 0.5, 0.45), 0.12)
	for side: float in [-1.0, 1.0]:
		bx(L, v(side * 70, 1.5, -30), v(0.1, 3, 110), fence)
		bx(L, v(0, 1.5, -30 + side * 55), v(140, 3, 0.1), fence)
		_wall_inv(v(side * 70, 40, -30), v(1, 80, 110))
		_wall_inv(v(0, 40, -30 + side * 55), v(140, 80, 1))
	_wall_inv(v(0, 60, -30), v(140, 1, 110))


# =================================================================== hoofdgebouw

func _main_building() -> void:
	var brick := mat(BRICK_S, 0.9)
	var plaster := mat(PLASTER, 0.85)
	# Vloeren (begane grond, 1e, 2e) + dak. Trappenhuis = gat aan de rechterkant.
	var stair := Rect2(24.5, BZ1 + 4.5, 5.0, 6.0)
	for lvl in 4:
		var y := lvl * FL
		if lvl == 0:
			bx(L, v(0, 0.05, (BZ0 + BZ1) * 0.5), v(BX1 - BX0, 0.1, BZ0 - BZ1), mat(FLOOR_S))
			continue
		holey_slab(BX0, BX1, BZ0, BZ1, y, 4.0, 0.0 if lvl < 3 else 0.12, mat(PLASTER.darkened(0.3)), y - FL, [], stair if lvl < 3 else Rect2())
	gapr("Stairwell Drop", 600, v(27, FL * 1.5, BZ1 + 7.5), v(4.0, 1.0, 5.0), v(-90, 0, 0), true)
	# Trappen in het trappenhuis (schuine platen)
	for lvl in 2:
		bx(L, v(27, lvl * FL + FL * 0.5, BZ1 + 7.5), v(2.0, 0.25, 6.5), mat(CONCRETE), v(33 if lvl % 2 == 0 else -33, 0, 0))
	# Voorgevel: per verdieping een raamrij; veel ramen zijn kapot (vlieg naar binnen).
	for lvl in 3:
		var y := lvl * FL
		var doors := [[30.0, 4.0, 3.2]] if lvl == 0 else []
		window_wall(v(BX0, y, BZ0), v(BX1, y, BZ0), FL, 1.0, 2.2, 4.0, brick, 0.45, doors, "Classroom Window")
	# Achtergevel en zijgevels
	for lvl in 3:
		window_wall(v(BX1, lvl * FL, BZ1), v(BX0, lvl * FL, BZ1), FL, 1.2, 1.8, 5.0, brick, 0.25)
	for side: float in [-1.0, 1.0]:
		var x: float = BX0 if side < 0 else BX1
		# Gangdeuren aan beide kopse kanten: open, zodat je de hele gang door kan
		for lvl in 3:
			var y := lvl * FL
			bx(L, v(x, y + FL * 0.5, BZ0 - 5.0), v(0.5, FL, 10.0), brick)
			bx(L, v(x, y + FL * 0.5, BZ1 + 1.0), v(0.5, FL, 2.0), brick)
			bx(L, v(x, y + FL - 0.4, BZ1 + 3.5), v(0.5, 0.8, 3.0), brick)
	# Gang: 3 m breed langs de achterkant (z -31..-34). Muur tussen klas en gang met deuren.
	var corridor_z := BZ1 + 5.0
	for lvl in 3:
		var y := lvl * FL
		var x := BX0
		while x < BX1 - 0.1:
			var seg := 12.0
			# Muur met een deuropening (1.6 breed) in elk lokaal
			bx(L, v(x + 2.0, y + FL * 0.5, corridor_z), v(4.0, FL, 0.25), plaster)
			bx(L, v(x + 4.8, y + FL - 0.6, corridor_z), v(1.6, 1.2, 0.25), plaster)
			bx(L, v(x + 8.8, y + FL * 0.5, corridor_z), v(6.4, FL, 0.25), plaster)
			# Scheidingsmuur tussen lokalen
			if x > BX0:
				bx(L, v(x, y + FL * 0.5, (BZ0 + corridor_z) * 0.5), v(0.25, FL, BZ0 - corridor_z), plaster)
			_classroom(v(x + seg * 0.5, y, (BZ0 + corridor_z) * 0.5), lvl)
			x += seg
		# Kluisjes in de gang + tl-licht
		for k in 10:
			bx(L, v(BX0 + 3 + k * 5.5, y + 1.0, BZ1 + 0.6), v(4.5, 2.0, 0.7), mat(pick([Color(0.2, 0.35, 0.6), Color(0.6, 0.25, 0.2), Color(0.25, 0.45, 0.3)]), 0.4))
		for k in 6:
			bx(L, v(BX0 + 5 + k * 10.0, y + FL - 0.08, BZ1 + 2.5), v(2.0, 0.06, 0.3), neon(Color(0.85, 0.92, 1.0), 3.0), Vector3.ZERO, false)
		lamp(v(-10, y + FL - 0.6, BZ1 + 2.5), Color(0.8, 0.88, 1.0), 1.6, 14.0)
		lamp(v(12, y + FL - 0.6, BZ1 + 2.5), Color(0.8, 0.88, 1.0), 1.6, 14.0)
	gapr("Hallway Rush", 800, v(BX0 - 0.5, 2.0, BZ1 + 2.5), v(2.6, 3.0, 1.0), v(0, -90, 0), true)
	# Naam op de gevel
	letters(L, v(0, 3 * FL + 1.0, BZ0 + 0.4), "SCHOOL", 0.55, YELLOW)
	# Afdakje boven de ingang
	bx(L, v(0, 3.4, BZ0 + 2.0), v(6, 0.2, 4), mat(STEEL))
	for x in [-2.8, 2.8]:
		part(L, "cyl", v(x, 1.7, BZ0 + 3.8), v(0.2, 3.4, 0), mat(STEEL))


func _classroom(c: Vector3, lvl: int) -> void:
	# Bankjes in rijen (laag, je kunt eroverheen), schoolbord, lamp
	for r in 3:
		for k in 4:
			bx(L, c + v(-4.0 + k * 2.6, 0.75, 2.5 - r * 2.0), v(1.6, 0.08, 0.8), mat(Color(0.55, 0.42, 0.28)))
			for lx in [-0.7, 0.7]:
				bx(L, c + v(-4.0 + k * 2.6 + lx, 0.37, 2.5 - r * 2.0), v(0.06, 0.74, 0.6), mat(STEEL), Vector3.ZERO, false)
	bx(L, c + v(0, 2.0, -4.7), v(5.0, 1.6, 0.08), mat(BOARD, 0.6), Vector3.ZERO, false)
	if rng.randf() < 0.3:
		# Scheikundelokaal: gloeiende kolven op de tafels
		for k in 10:
			var fp := c + v(-4.0 + (k % 4) * 2.6 + rng.randf_range(-0.5, 0.5), 0.92, 2.5 - (k / 4) * 2.0)
			part(L, "sphere", fp, v(0.22, 0.22, 0), neon(pick([GREEN, PINK, BLUE, YELLOW]), 3.0), Vector3.ZERO, false)
			part(L, "cyl", fp + v(0, 0.17, 0), v(0.07, 0.18, 0), glass(Color(0.8, 0.9, 1.0), 0.3), Vector3.ZERO, false)
		lamp(c + v(0, 1.5, 1), GREEN, 1.4, 8.0)
		# Skelet in de hoek
		var sk := c + v(5.0, 0, -3.8)
		part(L, "sphere", sk + v(0, 1.65, 0), v(0.25, 0.28, 0), mat(Color(0.92, 0.9, 0.82)), Vector3.ZERO, false)
		bx(L, sk + v(0, 1.2, 0), v(0.06, 0.7, 0.06), mat(Color(0.92, 0.9, 0.82)), Vector3.ZERO, false)
		for k in 5:
			bx(L, sk + v(0, 1.4 - k * 0.1, 0), v(0.35, 0.03, 0.12), mat(Color(0.92, 0.9, 0.82)), Vector3.ZERO, false)
		for e: float in [-0.12, 0.12]:
			bx(L, sk + v(e, 0.45, 0), v(0.05, 0.85, 0.05), mat(Color(0.92, 0.9, 0.82)), v(0, 0, e * 30), false)
	bx(L, c + v(rng.randf_range(-1.5, 1.5), 2.2, -4.64), v(1.6, 0.05, 0.02), neon(Color(0.9, 0.95, 0.9), 1.0), v(0, 0, rng.randf_range(-10, 10)), false)
	if rng.randf() < 0.55:
		lamp(c + v(0, FL - 0.5, 0), pick([Color(1.0, 0.9, 0.7), Color(0.7, 0.85, 1.0)]), 1.4, 9.0)
		bx(L, c + v(0, FL - 0.06, 0), v(2.0, 0.05, 0.5), neon(Color(1.0, 0.95, 0.85), 2.5), Vector3.ZERO, false)


# =================================================================== gymzaal

func _gym() -> void:
	var c := v(46, 0, -26)
	var gw := 22.0
	var gd := 30.0
	var gh := 9.0
	var wall := mat(Color(0.3, 0.32, 0.38), 0.8)
	# Muren, met grote open deuren aan de voorkant (naar het schoolplein)
	bx(L, c + v(-gw * 0.5, gh * 0.5, 0), v(0.4, gh, gd), wall)
	bx(L, c + v(gw * 0.5, gh * 0.5, 0), v(0.4, gh, gd), wall)
	bx(L, c + v(0, gh * 0.5, -gd * 0.5), v(gw, gh, 0.4), wall)
	bx(L, c + v(-7, gh * 0.5, gd * 0.5), v(8, gh, 0.4), wall)
	bx(L, c + v(7, gh * 0.5, gd * 0.5), v(8, gh, 0.4), wall)
	bx(L, c + v(0, gh - 1.5, gd * 0.5), v(6, 3, 0.4), wall)
	# Dak met lichtstraten (gaten)
	holey_slab(c.x - gw * 0.5, c.x + gw * 0.5, c.z + gd * 0.5, c.z - gd * 0.5, gh, 5.0, 0.0, wall, 0.0,
		[], Rect2(c.x - 2.5, c.z - 7.5, 5, 15))
	gapr("Skylight", 500, c + v(0, gh, 0), v(4, 1, 13), v(-90, 0, 0), true)
	# Sportvloer met lijnen
	bx(L, c + v(0, 0.03, 0), v(gw - 0.5, 0.04, gd - 0.5), mat(Color(0.55, 0.38, 0.2), 0.3), Vector3.ZERO, false)
	part(L, "torus", c + v(0, 0.06, 0), v(6, 0, 0.12), neon(Color(1, 1, 1), 0.6), Vector3.ZERO, false)
	bx(L, c + v(0, 0.06, 0), v(gw - 1.0, 0.02, 0.12), neon(Color(1, 1, 1), 0.6), Vector3.ZERO, false)
	# Basketbalringen aan beide uiteinden: duik door de ring!
	for side: float in [-1.0, 1.0]:
		var bz := c.z + side * (gd * 0.5 - 1.2)
		bx(L, v(c.x, 4.4, bz + side * 0.3), v(2.4, 1.6, 0.1), glass(Color(0.8, 0.9, 1.0), 0.3))
		bx(L, v(c.x, 3.2, bz + side * 0.5), v(0.15, 0.15, 1.0), mat(STEEL))
		part(L, "torus", v(c.x, 3.6, bz - side * 0.35), v(1.3, 0, 0.06), neon(ORANGE, 2.5), Vector3.ZERO, true)
		gapr("Nothing But Net", 700, v(c.x, 3.6, bz - side * 0.35), v(0.9, 0.6, 0.9), v(-90, 0, 0), false)
	# Klimtouwen (bewegen een beetje, botsen wel)
	for k in 4:
		var rope := grp(c + v(-6 + k * 1.6, gh, 4), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.08, "speed": 1.0 + k * 0.1})
		bx(rope, v(0, -3.5, 0), v(0.08, 7.0, 0.08), mat(Color(0.7, 0.6, 0.4)))
	# Wandrek
	for k in 10:
		bx(L, c + v(gw * 0.5 - 0.4, 0.4 + k * 0.6, -6), v(0.1, 0.06, 6), mat(Color(0.7, 0.55, 0.35)))
	# Matten en een kast (bok)
	bx(L, c + v(-6, 0.15, -8), v(3, 0.3, 2), mat(Color(0.2, 0.3, 0.7)))
	bx(L, c + v(5, 0.6, -2), v(1.6, 1.2, 0.8), mat(Color(0.55, 0.35, 0.2)))
	lamp(c + v(0, gh - 1.0, -6), Color(0.85, 0.9, 1.0), 2.5, 18.0)
	lamp(c + v(0, gh - 1.0, 6), Color(0.85, 0.9, 1.0), 2.5, 18.0)
	letters(L, c + v(0, gh + 0.8, gd * 0.5 + 0.3), "GYM", 0.6, BLUE)
	gapr("Gym Doors", 300, c + v(0, 3.0, gd * 0.5), v(5.5, 5.5, 1.0), Vector3.ZERO, true)


# =================================================================== toren, plein

## Klokkentoren aan de voorkant: hol, met 5 ramen boven elkaar = Split-S ladder.
func _bell_tower() -> void:
	var c := v(-36, 0, -16)
	var tw := 7.0
	var td := 7.0
	var th := 13.0
	var brick := BRICK_S.darkened(0.1)
	L.window_ladder(v(c.x, 0, c.z + td * 0.5) * s, tw * s, th * s, 5, brick, c.x * s, 1.4)
	for side: float in [-1.0, 1.0]:
		bx(L, c + v(side * tw * 0.5, th * 0.5, 0), v(0.4, th, td), mat(brick))
	bx(L, c + v(0, th * 0.5, -td * 0.5), v(tw, th, 0.4), mat(brick))
	# Spits met klok
	part(L, "cone", c + v(0, th + 2.5, 0), v(tw * 1.1, 5, 0), mat(Color(0.25, 0.3, 0.35)), Vector3.ZERO, true)
	part(L, "cyl", c + v(0, th - 1.0, td * 0.5 + 0.3), v(2.2, 0.15, 0), neon(Color(1.0, 0.95, 0.8), 2.0), v(90, 0, 0), false)
	lamp(c + v(0, th * 0.5, 0), SODIUM, 2.0, 12.0)


func _playground() -> void:
	# Vlaggenmast (Barber Pole / Orbit)
	L.add_pole(v(-6, 0, -4) * s, 12.0 * s, 0.15 * s)
	var flag := grp(v(-5.0, 11.2, -4), Vector3.ZERO, {"mode": "swing", "axis": Vector3.UP, "amount": 0.25, "speed": 1.5}, false)
	bx(flag, v(1.0, 0, 0), v(2.0, 1.2, 0.03), neon(pick([ORANGE, BLUE]), 1.2), Vector3.ZERO, false)
	# Fietsenstalling: lang dak op palen, vlieg eronder door
	var bs := v(-26, 0, 14)
	bx(L, bs + v(0, 2.4, 0), v(14, 0.15, 3.0), mat(STEEL), v(6, 0, 0))
	for k in 5:
		part(L, "cyl", bs + v(-6.5 + k * 3.25, 1.2, -1.2), v(0.12, 2.4, 0), mat(STEEL))
	for k in 9:
		part(L, "torus", bs + v(-6 + k * 1.5, 0.45, 0), v(0.9, 0, 0.05), mat(Color(0.2, 0.2, 0.22)), v(0, 0, 90), false)
	gapr("Bike Shed", 300, bs + v(0, 1.2, 0), v(1.2, 2.0, 2.5), v(0, 90, 0), true)
	# Klimrek (jungle gym): raster van buizen
	var jg := v(22, 0, 6)
	for ix in 4:
		for iz in 3:
			part(L, "cyl", jg + v(ix * 1.6, 1.25, iz * 1.6), v(0.08, 2.5, 0), mat(pick([RED, BLUE, YELLOW])))
	for ix in 4:
		bx(L, jg + v(ix * 1.6, 2.5, 1.6), v(0.08, 0.08, 3.3), mat(YELLOW))
	for iz in 3:
		bx(L, jg + v(2.4, 2.5, iz * 1.6), v(5.0, 0.08, 0.08), mat(BLUE))
	gapr("Monkey Bars", 350, jg + v(2.4, 1.2, 1.6), v(1.2, 1.8, 1.2), v(0, 90, 0), true)
	# Schommels
	var sw := v(28, 0, -8)
	bx(L, sw + v(0, 2.6, 0), v(5, 0.12, 0.12), mat(STEEL))
	for x in [-2.4, 2.4]:
		bx(L, sw + v(x, 1.3, 0), v(0.12, 2.6, 0.12), mat(STEEL), v(0, 0, 0))
	for k in 2:
		var seat := grp(sw + v(-1.0 + k * 2.0, 2.6, 0), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.6, "speed": 2.0, "phase": k * 1.5})
		bx(seat, v(0, -1.0, 0), v(0.03, 2.0, 0.03), mat(STEEL), Vector3.ZERO, false)
		bx(seat, v(0, -2.0, 0), v(0.6, 0.06, 0.3), mat(RED))
	# Voetbaldoelen
	for side: float in [-1.0, 1.0]:
		var gz := -2.0 + side * 13.0
		for x in [-2.5, 2.5]:
			part(L, "cyl", v(x, 1.0, gz), v(0.1, 2.0, 0), mat(Color(0.95, 0.95, 0.95)))
		bx(L, v(0, 2.0, gz), v(5.1, 0.1, 0.1), mat(Color(0.95, 0.95, 0.95)))
		bx(L, v(0, 1.0, gz + side * 0.8), v(5.0, 2.0, 0.02), glass(Color(0.9, 0.9, 0.9), 0.15), Vector3.ZERO, false)
		gapr("GOAL!", 400, v(0, 1.0, gz), v(4.6, 1.8, 0.6), Vector3.ZERO, true)


func _yard_lights() -> void:
	for p: Vector3 in [v(-15, 0, 12), v(15, 0, 12), v(-15, 0, -14), v(15, 0, -14), v(35, 0, 0), v(-40, 0, 5)]:
		part(L, "cyl", p + v(0, 3.5, 0), v(0.18, 7, 0), mat(STEEL))
		bx(L, p + v(0, 7.0, 0), v(0.8, 0.15, 0.4), neon(SODIUM, 3.0), Vector3.ZERO, false)
		lamp(p + v(0, 6.5, 0), SODIUM, 2.8, 16.0)


func _school_birds() -> void:
	for sp in [
		{kind = "pigeon", center = v(0, 0, -28), radius = Vector2(22, 12), height = Vector2(15, 19), speed = 5.0, count = 10},
		{kind = "crow", center = v(-36, 0, -16), radius = Vector2(8, 8), height = Vector2(20, 24), speed = 5.5, count = 6},
	]:
		var f := BirdFlock.new()
		f.kind = sp.kind
		f.center = sp.center * s
		f.radius = sp.radius * s
		f.height = sp.height * s
		f.speed = sp.speed * s
		f.count = sp.count
		f.bird_size = 0.6 * s
		L.add_child(f)
		flocks.append(f)


## Race: over het plein, door de gymzaal, de gang door en terug over het dak.
func _race_course() -> void:
	var pts := [
		[v(0, 2.5, -2), 0.0], [v(22, 2.5, -8), -40.0], [v(46, 3.0, -11.5), 0.0], [v(46, 3.0, -30), 0.0],
		[v(46, 10.5, -42), 180.0], [v(31, 2.0, BZ1 + 2.5), 90.0], [v(0, 2.0, BZ1 + 2.5), 90.0], [v(-31, 2.0, BZ1 + 2.5), 90.0],
		[v(-36, 6.0, -11), 180.0], [v(-6, 8.0, -4), 90.0], [v(0, 2.5, 6), 180.0],
	]
	for p in pts:
		L.add_race_gate((p[0] as Vector3) * s, float(p[1]), Vector2(3.0, 2.4) * s)


# =================================================================== bus, auto's, dak, kerst

## Gele schoolbus: hol, voorin en achterin open. Vlieg er dwars doorheen!
func _school_bus(p: Vector3) -> void:
	var yel := mat(Color(1.0, 0.75, 0.1), 0.4)
	var dark := mat(Color(0.1, 0.1, 0.12))
	var bl := 11.0
	var bw := 2.6
	var bh := 3.0
	bx(L, p + v(0, 0.55, 0), v(bw, 0.3, bl), dark)  # bodem/chassis
	bx(L, p + v(0, 0.75, 0), v(bw - 0.1, 0.1, bl - 0.1), mat(Color(0.3, 0.3, 0.32)))  # vloer
	bx(L, p + v(0, bh + 0.05, 0), v(bw, 0.12, bl), yel)  # dak
	for side: float in [-1.0, 1.0]:
		var x := side * bw * 0.5
		bx(L, p + v(x, 1.25, 0), v(0.08, 1.0, bl), yel)  # onderkant zijwand
		bx(L, p + v(x, 2.85, 0), v(0.08, 0.35, bl), yel)  # boven de ramen
		for k in 9:
			bx(L, p + v(x, 2.2, -bl * 0.5 + 0.6 + k * 1.22), v(0.08, 1.0, 0.15), yel)  # raamstijlen
		bx(L, p + v(x * 1.01, 1.45, 0), v(0.02, 0.12, bl - 0.2), dark, Vector3.ZERO, false)  # zwarte streep
		for e: float in [-1.0, 1.0]:
			part(L, "cyl", p + v(x, 0.5, e * 3.6), v(1.0, 0.4, 0), dark, v(0, 0, 90))
	# Neus/motorkap voorin (+Z), met open deur ernaast
	bx(L, p + v(0, 1.0, bl * 0.5 + 0.9), v(bw - 0.2, 1.1, 1.8), yel)
	bx(L, p + v(0, 1.0, bl * 0.5 + 1.82), v(bw - 0.4, 0.6, 0.06), mat(STEEL))
	for e: float in [-0.8, 0.8]:
		part(L, "sphere", p + v(e, 1.2, bl * 0.5 + 1.82), v(0.3, 0.3, 0), neon(Color(1.0, 0.95, 0.75), 4.0), Vector3.ZERO, false)
	# Voorkant: bovenkant dicht, onderkant open (instap)
	for e: float in [-1.0, 1.0]:
		bx(L, p + v(e * bw * 0.48, 2.3, bl * 0.5), v(0.12, 1.5, 0.1), yel)  # voorruit is eruit
	bx(L, p + v(0, bh - 0.05, bl * 0.5), v(bw, 0.2, 0.1), yel)
	# Achterkant: noodsdeur open
	bx(L, p + v(0, 2.85, -bl * 0.5), v(bw, 0.35, 0.08), yel)
	for e: float in [-1.0, 1.0]:
		bx(L, p + v(e * 1.05, 1.7, -bl * 0.5), v(0.5, 2.3, 0.08), yel)
		part(L, "sphere", p + v(e * 1.05, 2.85, -bl * 0.5 - 0.06), v(0.22, 0.22, 0), neon(RED, 4.0), Vector3.ZERO, false)
	# Stoelen binnen (laag, je vliegt erboven)
	for k in 6:
		for e: float in [-1.0, 1.0]:
			bx(L, p + v(e * 0.75, 1.15, -4.0 + k * 1.5), v(0.9, 0.7, 0.2), mat(Color(0.2, 0.3, 0.5)), Vector3.ZERO, false)
	# Stopbord-arm
	bx(L, p + v(-bw * 0.5 - 0.35, 2.0, bl * 0.5 - 1.5), v(0.6, 0.6, 0.04), neon(RED, 2.0), Vector3.ZERO, false)
	letters(L, p + v(bw * 0.5 + 0.06, 2.85, 0), "SCHOOL BUS", 0.13, Color(0.1, 0.1, 0.1), v(0, 90, 0))
	light(p + v(0, 2.4, 0), Color(1.0, 0.9, 0.7), 1.5, 8.0)
	gapr("School Bus Run", 900, p + v(0, 2.0, -bl * 0.5 + 0.3), v(1.8, 1.4, 0.6), v(0, 180, 0), true, true)


func _car_park() -> void:
	bx(L, v(-52, 0.02, -26), v(12, 0.04, 22), mat(ASPHALT, 0.9), Vector3.ZERO, false)
	for k in 6:
		bx(L, v(-52, 0.05, -36 + k * 4), v(10, 0.02, 0.12), neon(Color(0.9, 0.9, 0.9), 0.5), Vector3.ZERO, false)
		if rng.randf() < 0.75:
			car(v(-52 + rng.randf_range(-2, 2), 0, -34 + k * 4), v(0, 90 + rng.randf_range(-6, 6), 0), pick(CAR_COLORS), false, false)


func _roof() -> void:
	var y := 3 * FL
	# Airco-units met draaiende ventilatoren
	for k in 4:
		var p := v(-22 + k * 8, y, -32)
		bx(L, p + v(0, 0.6, 0), v(2.0, 1.2, 1.6), mat(Color(0.7, 0.72, 0.75)))
		var fan := grp(p + v(0, 1.22, 0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 6.0}, false)
		for j in 3:
			bx(fan, Vector3.ZERO, v(1.1, 0.03, 0.18), mat(Color(0.2, 0.2, 0.22)), v(0, j * 60.0, 0), false)
	# Zonnepanelen (schuin)
	for k in 5:
		var p := v(-24 + k * 5.5, y + 0.6, -24)
		bx(L, p, v(4.5, 0.08, 2.2), mat(Color(0.1, 0.15, 0.35), 0.2), v(-25, 0, 0))
		for j in 4:
			bx(L, p + v(-1.7 + j * 1.13, 0.05, 0), v(0.03, 0.02, 2.0), neon(Color(0.3, 0.5, 1.0), 0.6), v(-25, 0, 0), false)
		part(L, "cyl", p + v(0, -0.35, 0.6), v(0.1, 0.7, 0), mat(STEEL))
	# Zendmast met knipperlicht
	var mp := v(20, y, -30)
	for k in 3:
		part(L, "cyl", mp + v(0, 3 + k * 0.01, 0), v(0.12, 6, 0), mat(STEEL))
	for k in 6:
		bx(L, mp + v(0, 1 + k, 0), v(0.9 - k * 0.1, 0.05, 0.05), mat(STEEL), v(0, k * 30.0, 0), false)
	var blink := grp(mp + v(0, 6.2, 0), Vector3.ZERO, {"mode": "pulse", "amount": 0.6, "speed": 4.0}, false)
	part(blink, "sphere", Vector3.ZERO, v(0.35, 0.35, 0), neon(RED, 6.0), Vector3.ZERO, false)
	L.add_pole(mp * s, 6.0 * s, 0.12 * s)
	# Watertank op poten
	var wt := v(-12, y, -33)
	part(L, "cyl", wt + v(0, 2.6, 0), v(2.4, 2.0, 0), mat(Color(0.45, 0.3, 0.22)))
	part(L, "cone", wt + v(0, 3.9, 0), v(2.6, 0.6, 0), mat(Color(0.35, 0.25, 0.2)))
	for e: Vector2 in [Vector2(-0.9, -0.9), Vector2(0.9, -0.9), Vector2(-0.9, 0.9), Vector2(0.9, 0.9)]:
		part(L, "cyl", wt + v(e.x, 0.8, e.y), v(0.12, 1.6, 0), mat(STEEL))
	gapr("Under The Tank", 300, wt + v(0, 0.8, 0), v(1.6, 1.4, 1.6), Vector3.ZERO, true)


func _xmas_tree(p: Vector3, hh: float) -> void:
	part(L, "cyl", p + v(0, hh * 0.08, 0), v(hh * 0.06, hh * 0.16, 0), mat(Color(0.35, 0.22, 0.12)))
	for k in 5:
		var rr := hh * (0.6 - k * 0.1)
		part(L, "cone", p + v(0, hh * (0.25 + k * 0.15), 0), v(rr, hh * 0.32, 0), mat(Color(0.1, 0.38, 0.18), 0.8))
	part(L, "sphere", p + v(0, hh * 1.0, 0), v(hh * 0.08, hh * 0.08, 0), neon(Color(1.0, 0.85, 0.3), 6.0), Vector3.ZERO, false)
	for i in 120:
		var t := i / 120.0
		var y := hh * (0.12 + t * 0.82)
		var rad := hh * 0.3 * (1.0 - t * 0.95) + 0.1
		var a := t * TAU * 7.0
		part(L, "sphere", p + v(cos(a) * rad, y, sin(a) * rad), v(0.18, 0.18, 0), neon(pick([RED, YELLOW, BLUE, GREEN, PINK, WHITE]), 5.0), Vector3.ZERO, false)
	lamp(p + v(0, hh * 0.5, 2.5), Color(1.0, 0.7, 0.45), 2.2, 14.0)
	L.add_pole(p * s + v(0, 0.5, 0) * s, hh * 0.9 * s, 0.3 * s)
	# Cadeaus
	for k in 7:
		var a := k * 0.9
		var bs := rng.randf_range(0.6, 1.1)
		bx(L, p + v(cos(a) * hh * 0.33, bs * 0.5, sin(a) * hh * 0.33), v(bs, bs, bs), mat(pick([RED, BLUE, GREEN, PURPLE, YELLOW])), v(0, rng.randf_range(0, 90), 0))


func _snowman(p: Vector3) -> void:
	var snow := mat(Color(0.95, 0.97, 1.0), 0.6)
	part(L, "sphere", p + v(0, 1.2, 0), v(2.6, 2.4, 0), snow)
	part(L, "sphere", p + v(0, 3.0, 0), v(1.9, 1.8, 0), snow)
	part(L, "sphere", p + v(0, 4.4, 0), v(1.3, 1.3, 0), snow)
	part(L, "cone", p + v(0, 4.45, 0.75), v(0.22, 0.6, 0), mat(ORANGE), v(90, 0, 0), false)
	for e: float in [-0.25, 0.25]:
		part(L, "sphere", p + v(e, 4.65, 0.55), v(0.14, 0.14, 0), mat(BLACK), Vector3.ZERO, false)
	part(L, "cyl", p + v(0, 5.15, 0), v(1.0, 0.1, 0), mat(BLACK))
	part(L, "cyl", p + v(0, 5.5, 0), v(0.7, 0.7, 0), mat(BLACK))
	bx(L, p + v(0, 3.75, 0), v(1.5, 0.25, 1.5), mat(RED), Vector3.ZERO, false)  # sjaal
	for e: float in [-1.0, 1.0]:
		bx(L, p + v(e * 1.4, 3.3, 0), v(1.4, 0.1, 0.1), mat(Color(0.35, 0.22, 0.12)), v(0, 0, e * 25), false)


## Lichtslingers boven het plein tussen de lantaarnpalen
func _string_lights() -> void:
	var pairs := [[v(-15, 7, 12), v(15, 7, 12)], [v(-15, 7, -14), v(15, 7, -14)], [v(-15, 7, 12), v(-15, 7, -14)], [v(15, 7, 12), v(15, 7, -14)], [v(-15, 7, 12), v(15, 7, -14)]]
	var i := 0
	for pr in pairs:
		var a: Vector3 = pr[0]
		var b: Vector3 = pr[1]
		var n := int(a.distance_to(b) / 0.9)
		for k in n:
			var t := (k + 0.5) / n
			var p := a.lerp(b, t) + v(0, -sin(t * PI) * 1.6, 0)
			part(L, "sphere", p, v(0.16, 0.2, 0), neon([RED, YELLOW, GREEN, BLUE, PINK][i % 5], 4.0), Vector3.ZERO, false)
			i += 1


func _trees() -> void:
	for k in 30:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := v(side * rng.randf_range(55, 66), 0, rng.randf_range(-80, 20))
		if k >= 20:
			p = v(rng.randf_range(-60, 60), 0, rng.randf_range(18, 23))
		var hh := rng.randf_range(5, 9)
		part(L, "cyl", p + v(0, hh * 0.3, 0), v(0.5, hh * 0.6, 0), mat(Color(0.35, 0.22, 0.12)))
		for j in 3:
			part(L, "cone", p + v(0, hh * (0.45 + j * 0.18), 0), v(hh * (0.55 - j * 0.12), hh * 0.35, 0), mat(Color(0.1, 0.32, 0.16)))
		part(L, "cone", p + v(0, hh * 0.93, 0), v(hh * 0.18, hh * 0.15, 0), mat(Color(0.95, 0.97, 1.0)), Vector3.ZERO, false)  # sneeuw
