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
	if L.def.get("race", false):
		_race_course()


func _school_ground() -> void:
	bx(L, v(0, -0.25, -30), v(150, 0.5, 120), mat(Color(0.12, 0.2, 0.1), 0.95))  # gras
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
