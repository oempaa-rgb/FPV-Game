class_name BandoMap
extends SickObstacles
## Open "bando"-map: verlaten fabrieksterrein om vrij rond te vliegen.
##
## Fabriekshal met kapotte ramen en dakgaten · drie schoorstenen (één hol: vlieg erin en
## boven eruit) · omgevallen schoorsteen als buis · koeltoren · ingestorte snelweg-brug ·
## winkelcentrum met kapot glazen dak · neergestort vliegtuig · autokerkhof · containers ·
## watertoren · hoogspanningsmast met vonken · brandende olietank · zeppelin · zoeklichten ·
## en vogels om mee te vliegen.
##
## Coördinaten in whoop-meters (× levelschaal). Start bij z = 8, de map ligt richting -Z.

const CONCRETE := Color(0.24, 0.24, 0.27)
const CONCRETE_D := Color(0.17, 0.17, 0.2)
const BRICK := Color(0.33, 0.16, 0.13)
const ASPHALT := Color(0.12, 0.12, 0.14)
const STEEL := Color(0.3, 0.32, 0.36)
const SODIUM := Color(1.0, 0.62, 0.25)

var flocks: Array[BirdFlock] = []
var murmuration: Murmuration


func build_map() -> void:
	s = L.s
	W = 60.0
	H = 20.0
	_ground()
	_perimeter()
	_street_lights()
	_bridge()
	_factory()
	_chimneys()
	_cooling_tower()
	_mall()
	_plane()
	_car_yard()
	_containers()
	_water_tower()
	_pylon()
	_oil_tank()
	_blimp()
	_searchlights()
	_rings()
	_office_tower()
	_rail_yard()
	_parking_deck()
	_south_lights()
	_tower_crane(v(-12, 0, -212))
	_graffiti_park(v(-12, 0, -262))
	_billboard(v(2, 0, -308))
	_fire_barrels()
	_birds()
	_scatter()


# =================================================================== helpers

func sub(parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos * s)
	parent.add_child(n)
	return n


func bx(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, collide: bool = true) -> void:
	part(parent, "box", pos, size, m, rot, collide)


## Holle buis (as = lokale Y) uit losse duigen. skip: duig-indexen die ontbreken (gat).
func tube(parent: Node3D, pos: Vector3, rot: Vector3, r: float, h: float, n: int, t: float, m: Material, skip: Array = []) -> Node3D:
	var g := sub(parent, pos, rot)
	var w := TAU * r / n * 1.1
	for i in n:
		if i in skip:
			continue
		var a := TAU * i / n
		bx(g, v(cos(a) * r, 0, sin(a) * r), v(w, h, t), m, v(0, -rad_to_deg(a) - 90.0, 0))
	return g


## Gap met draaiing. both = telt in beide richtingen.
func gapr(gap_name: String, pts: int, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO, both: bool = false, trip: bool = false) -> void:
	for k in (2 if both else 1):
		var g := GapZone.new()
		var r := rot + (v(0, 180, 0) if k == 1 else Vector3.ZERO)
		if k == 1 and absf(rot.x) > 45.0:
			r = v(-rot.x, rot.y, rot.z)
		g.transform = Transform3D(Basis.from_euler(r * (PI / 180.0)), pos * s)
		L.add_child(g)
		g.setup(gap_name, pts, size * s, false)
		g.gap_cleared.connect(func(nm: String, p: int) -> void: L.gap_cleared.emit(nm, p))
	if trip:
		L.trip_gaps[gap_name] = true


const FONT := {
	"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
	"D": ["110", "101", "101", "101", "110"], "E": ["111", "100", "110", "100", "111"],
	"I": ["111", "010", "010", "010", "111"], "L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"], "N": ["101", "111", "111", "111", "101"],
	"O": ["111", "101", "101", "101", "111"], "P": ["111", "101", "111", "100", "100"],
	"R": ["110", "101", "110", "101", "101"], "S": ["111", "100", "111", "001", "111"],
	"T": ["111", "010", "010", "010", "010"], "X": ["101", "101", "010", "101", "101"],
	"C": ["111", "100", "100", "100", "111"], "H": ["101", "101", "111", "101", "101"],
	"U": ["101", "101", "101", "101", "111"], "G": ["111", "100", "101", "101", "111"],
	"K": ["101", "110", "100", "110", "101"], "Y": ["101", "101", "010", "010", "010"],
	"Z": ["111", "001", "010", "100", "111"], "1": ["010", "110", "010", "010", "111"],
	"3": ["111", "001", "011", "001", "111"],
	"F": ["111", "100", "110", "100", "100"], "V": ["101", "101", "101", "101", "010"],
	"W": ["101", "101", "111", "111", "101"], "J": ["001", "001", "001", "101", "111"],
	"Q": ["111", "101", "101", "111", "001"], "0": ["111", "101", "101", "101", "111"],
	"2": ["111", "001", "111", "100", "111"], "4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"], "6": ["111", "100", "111", "101", "111"],
	"7": ["111", "001", "010", "010", "010"], "8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "111"], "!": ["010", "010", "010", "000", "010"],
	" ": ["000", "000", "000", "000", "000"],
}


## Neon-letters (pixelfont). dead: indexen van letters die kapot/uit zijn.
func letters(parent: Node3D, pos: Vector3, word: String, px: float, c: Color, rot: Vector3 = Vector3.ZERO, dead: Array = []) -> void:
	var g := sub(parent, pos, rot)
	var total := word.length() * 4 * px - px
	for ci in word.length():
		var rows: Array = FONT.get(word[ci], FONT[" "])
		var m: Material = mat(Color(0.1, 0.08, 0.1)) if ci in dead else neon(c, 3.0)
		for r in 5:
			for col in 3:
				if String(rows[r])[col] == "1":
					bx(g, v(-total * 0.5 + (ci * 4 + col) * px, (4 - r) * px, 0), v(px * 0.85, px * 0.85, px * 0.35), m, Vector3.ZERO, false)


func lamp(pos: Vector3, c: Color = SODIUM, e: float = 3.0, rng_m: float = 18.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos * s
	l.light_color = c
	l.light_energy = e
	l.omni_range = rng_m * s
	l.omni_attenuation = 1.0
	L.add_child(l)


## Dakplaat met gaten. Ontbrekende tegels liggen schuin op de vloer eronder.
func holey_slab(x0: float, x1: float, z0: float, z1: float, y: float, tile: float, hole_p: float,
		m: Material, floor_y: float, forced: Array = [], skip: Rect2 = Rect2()) -> Array[Vector3]:
	var holes: Array[Vector3] = []
	var nx := int(round((x1 - x0) / tile))
	var nz := int(round((z0 - z1) / tile))
	for i in nx:
		for j in nz:
			var c := v(x0 + (i + 0.5) * tile, y, z0 - (j + 0.5) * tile)
			if skip.has_point(Vector2(c.x, c.z)):
				continue
			var hole := rng.randf() < hole_p
			for f: Vector2 in forced:
				if absf(f.x - c.x) < tile * 0.6 and absf(f.y - c.z) < tile * 0.6:
					hole = true
			if hole:
				holes.append(c)
				# Het stuk dak dat naar beneden kwam
				if rng.randf() < 0.7:
					bx(L, v(c.x + rng.randf_range(-1, 1), floor_y + 0.6, c.z + rng.randf_range(-1, 1)),
						v(tile * 0.9, 0.3, tile * 0.9), m, v(rng.randf_range(-25, 25), rng.randf_range(0, 90), rng.randf_range(-25, 25)))
				# Rafelige randjes
				for k in 2:
					bx(L, c + v(rng.randf_range(-0.4, 0.4) * tile, -0.2, (0.5 if k == 0 else -0.5) * tile),
						v(tile * 0.4, 0.15, 0.3), m, v(rng.randf_range(-30, 30), 0, 0), false)
			else:
				bx(L, c, v(tile, 0.4, tile), m)
	return holes


## Muur langs een lijn met een rij ramen (sommige kapot = open) en optioneel deuren.
## doors: [[u_midden, breedte, hoogte], ...]
func window_wall(p0: Vector3, p1: Vector3, h: float, win_y: float, win_h: float, cell: float,
		m: Material, broken_p: float, doors: Array = [], gap_name: String = "") -> void:
	var d := p1 - p0
	var length := d.length()
	var yaw := rad_to_deg(atan2(-d.z, d.x))
	var g := sub(L, p0, v(0, yaw, 0))
	var t := 0.5
	var n := int(round(length / cell))
	var cw := length / n
	var pane := glass(Color(0.4, 0.55, 0.6), 0.22)
	var frame := mat(Color(0.12, 0.13, 0.14))
	for i in n:
		var u := (i + 0.5) * cw
		var door: Array = []
		for dr: Array in doors:
			if absf(u - float(dr[0])) < float(dr[1]) * 0.5:
				door = dr
		if not door.is_empty():
			var dh: float = door[2]
			bx(g, v(u, (dh + h) * 0.5, 0), v(cw, h - dh, t), m)
			continue
		bx(g, v(u, win_y * 0.5, 0), v(cw, win_y, t), m)
		bx(g, v(u, (win_y + win_h + h) * 0.5, 0), v(cw, h - win_y - win_h, t), m)
		bx(g, v(i * cw + 0.2, win_y + win_h * 0.5, 0), v(0.4, win_h, t), m)
		# Raamstijlen + glas of kapot
		bx(g, v(u, win_y + win_h * 0.5, 0), v(0.08, win_h, 0.1), frame, Vector3.ZERO, false)
		if rng.randf() < broken_p:
			# Kapot: scherpe glasresten in de hoek
			bx(g, v(u - cw * 0.3, win_y + 0.3, 0), v(cw * 0.25, 0.6, 0.03), pane, v(0, 0, rng.randf_range(-30, 30)), false)
			if gap_name != "" and rng.randf() < 0.35:
				gapr(gap_name, 250, p0 + Basis.from_euler(v(0, deg_to_rad(yaw), 0)) * v(u, win_y + win_h * 0.5, 0),
					v(cw - 0.6, win_h - 0.4, 1.2), v(0, yaw + 90.0, 0), true)
		else:
			bx(g, v(u, win_y + win_h * 0.5, 0), v(cw - 0.5, win_h, 0.06), pane)


# =================================================================== terrein

func _ground() -> void:
	bx(L, v(0, -0.25, -155), v(200, 0.5, 350), mat(ASPHALT, 0.9))
	# Betonnen vlakken en gras/onkruid
	for i in 30:
		var c := v(rng.randf_range(-90, 90), 0.01, rng.randf_range(-180, 10))
		var sz := v(rng.randf_range(6, 20), 0.04, rng.randf_range(6, 20))
		var col := CONCRETE_D if rng.randf() < 0.5 else Color(0.1, 0.15, 0.09)
		bx(L, c, sz, mat(col, 0.95), v(0, rng.randf_range(0, 90), 0), false)
	# Plassen (spiegelen het neon)
	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.02, 0.02, 0.03)
	puddle.metallic = 1.0
	puddle.roughness = 0.03
	for i in 22:
		part(L, "cyl", v(rng.randf_range(-85, 85), 0.03, rng.randf_range(-175, 5)), v(rng.randf_range(2, 7), 0.02, 0), puddle, Vector3.ZERO, false)
	# Wegmarkering: hoofdweg van start naar achteren
	var z := 6.0
	while z > -320.0:
		bx(L, v(0, 0.02, z), v(0.25, 0.02, 2.5), neon(YELLOW, 0.5), Vector3.ZERO, false)
		z -= 6.0
	# Startplatform
	bx(L, v(0, 0.05, 8), v(2.4, 0.1, 2.4), mat(CONCRETE))
	for k in 4:
		var a := k * PI * 0.5
		bx(L, v(sin(a) * 1.2, 0.11, 8 + cos(a) * 1.2), v(2.4 if k % 2 == 0 else 0.08, 0.02, 0.08 if k % 2 == 0 else 2.4), neon(ORANGE, 2.0), Vector3.ZERO, false)


func _perimeter() -> void:
	# Hek rondom (doorzichtig gaas) + onzichtbare grens hoog op
	var fence := glass(Color(0.4, 0.45, 0.5), 0.12)
	var post := mat(STEEL)
	for side in [-1.0, 1.0]:
		bx(L, v(side * 95, 2, -155), v(0.1, 4, 340), fence)
		bx(L, v(0, 2, -155 + side * 170), v(190, 4, 0.1), fence)
		for k in 35:
			part(L, "cyl", v(side * 95, 2, 15 - k * 10), v(0.2, 4, 0), post)
		for k in 21:
			part(L, "cyl", v(-95 + k * 9.5, 2, -155 + side * 170), v(0.2, 4, 0), post)
		_wall_inv(v(side * 95, 60, -155), v(1, 120, 340))
		_wall_inv(v(0, 60, -155 + side * 170), v(190, 120, 1))
	_wall_inv(v(0, 110, -155), v(190, 1, 340))


func _wall_inv(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos * s
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size * s
	cs.shape = b
	body.add_child(cs)
	L.add_child(body)


func _street_lights() -> void:
	var spots := [v(-8, 0, 0), v(8, 0, -14), v(-8, 0, -48), v(-16, 0, -62), v(-8, 0, -105), v(8, 0, -120),
		v(-25, 0, -40), v(25, 0, -45), v(-88, 0, -40), v(88, 0, -60), v(-15, 0, -170), v(30, 0, -118),
		v(-88, 0, -130), v(88, 0, -170)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var broken := i % 5 == 3
		var g := sub(L, p, v(0, 0, rng.randf_range(15, 35) if broken else 0))
		part(g, "cyl", v(0, 4, 0), v(0.25, 8, 0), mat(STEEL))
		bx(g, v(0.8 * signf(-p.x + 0.01), 7.9, 0), v(1.8, 0.15, 0.3), mat(STEEL), Vector3.ZERO, false)
		if not broken:
			bx(g, v(1.5 * signf(-p.x + 0.01), 7.75, 0), v(0.6, 0.12, 0.35), neon(SODIUM, 3.0), Vector3.ZERO, false)
			lamp(p + v(1.5 * signf(-p.x + 0.01), 7.0, 0), SODIUM, 3.2, 20.0)


# =================================================================== brug

func _bridge() -> void:
	var deck := mat(CONCRETE, 0.85)
	var pier := mat(CONCRETE_D)
	var y := 9.0
	var zc := -30.0
	var seg := 15.0
	for i in 12:
		var x0 := -90.0 + i * seg
		var xm := x0 + seg * 0.5
		# Pijler aan het begin van elk stuk
		if i > 0:
			var stump := i == 5
			var ph := 3.5 if stump else y - 0.6
			bx(L, v(x0, ph * 0.5, zc), v(1.8, ph, 2.2), pier)
			if not stump:
				bx(L, v(x0, y - 0.9, zc), v(2.4, 0.6, 9.5), pier)
			else:
				for k in 6:
					part(L, "cyl", v(x0 + rng.randf_range(-0.7, 0.7), 3.5 + 0.6, zc + rng.randf_range(-0.9, 0.9)), v(0.06, 1.6, 0), mat(RUST), v(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), false)
		if i == 5:
			# Ingestort: één kant op de grond, schuine helling omhoog
			var ang := rad_to_deg(atan2(y - 0.6, seg))
			bx(L, v(xm, (y + 0.6) * 0.5, zc), v(sqrt(seg * seg + (y - 0.6) * (y - 0.6)), 1.0, 9.0), deck, v(0, 0, ang))
			for k in 8:
				bx(L, v(x0 + rng.randf_range(-2, 2), 0.5, zc + rng.randf_range(-6, 6)), v(rng.randf_range(0.6, 1.8), rng.randf_range(0.4, 1.2), rng.randf_range(0.6, 1.8)), pier, v(rng.randf_range(0, 40), rng.randf_range(0, 90), 0))
			gapr("Ramp It Up", 400, v(xm, y * 0.5 + 2.0, zc), v(9.0, 3.0, 1.0), v(0, 90, 0), true)
			# Auto vliegt van de helling af (bevroren in de tijd)
			car(v(x0 + seg + 4.0, y + 3.5, zc - 1.5), v(-15, 95, 20), Color("2a5db0"), true, false)
			fire(v(x0 + seg + 3.0, y + 3.0, zc - 1.5), 0.7)
			continue
		if i == 7:
			# Ontbrekend stuk: brokken hangen aan de wapening naar beneden
			bx(L, v(x0 + 2.0, y - 3.5, zc - 2.0), v(4.0, 0.9, 4.0), deck, v(0, 0, -70))
			bx(L, v(x0 + seg - 1.5, y - 2.5, zc + 2.0), v(3.0, 0.9, 5.0), deck, v(0, 0, 65))
			for k in 10:
				part(L, "cyl", v(x0 + 0.3 + rng.randf_range(0, 0.6), y - rng.randf_range(0.3, 2.5), zc + rng.randf_range(-4, 4)), v(0.06, rng.randf_range(1, 3), 0), mat(RUST), v(rng.randf_range(-40, 40), 0, rng.randf_range(-60, 20)), false)
			for k in 10:
				bx(L, v(xm + rng.randf_range(-6, 6), 0.6, zc + rng.randf_range(-5, 5)), v(rng.randf_range(1, 3), rng.randf_range(0.5, 1.4), rng.randf_range(1, 3)), deck, v(rng.randf_range(0, 30), rng.randf_range(0, 90), rng.randf_range(0, 30)))
			gapr("Mind The Gap", 500, v(xm, y + 1.5, zc), v(8.0, 5.0, 2.0), v(0, 90, 0), true)
			# Auto balanceert op de rand
			car(v(x0 - 0.5, y + 0.1, zc + 2.0), v(0, 90, -18), Color("d9a520"), true, false)
			continue
		bx(L, v(xm, y, zc), v(seg, 1.0, 9.0), deck)
		# Vangrails met gaten
		for side in [-1.0, 1.0]:
			if side > 0.0 or rng.randf() < 0.7:
				bx(L, v(xm, y + 0.8, zc + side * 4.3), v(seg * rng.randf_range(0.6, 1.0), 0.6, 0.3), pier)
		# Onderdoor vliegen
		gapr("Under The Overpass", 150, v(xm, 4.0, zc), v(seg - 3.0, 6.5, 2.0), Vector3.ZERO, true)
		if rng.randf() < 0.5:
			car(v(xm + rng.randf_range(-4, 4), y + 0.5, zc + rng.randf_range(-2.5, 2.5)), v(0, rng.randf_range(60, 120), 0), pick(CAR_COLORS), rng.randf() < 0.7, false)
	# Lantarens op de brug
	for k in 8:
		var lx := -80.0 + k * 22.0
		if absf(lx - (-7.5)) < 9 or absf(lx - 22.5) < 9:
			continue
		part(L, "cyl", v(lx, y + 2.5, zc - 4.2), v(0.18, 4, 0), mat(STEEL))
		bx(L, v(lx, y + 4.5, zc - 3.6), v(0.4, 0.1, 1.2), neon(SODIUM, 3.0), Vector3.ZERO, false)
		lamp(v(lx, y + 4.0, zc - 3.0), SODIUM, 2.5, 14.0)
	letters(L, v(-55, y + 1.0, zc + 4.7), "EXIT 13", 0.35, Color(0.3, 1.0, 0.4), v(0, 0, 0))


# =================================================================== fabriek

func _factory() -> void:
	var x0 := -80.0
	var x1 := -30.0
	var z0 := -55.0
	var z1 := -95.0
	var h := 14.0
	var brick := mat(BRICK, 0.9)
	# Voorgevel met twee grote roldeuren
	window_wall(v(x0, 0, z0), v(x1, 0, z0), h, 5.0, 5.0, 5.0, brick, 0.55,
		[[15.0, 8.0, 9.0], [35.0, 8.0, 9.0]], "Broken Window")
	window_wall(v(x1, 0, z1), v(x0, 0, z1), h, 5.0, 5.0, 5.0, brick, 0.45, [], "Broken Window")
	window_wall(v(x1, 0, z0), v(x1, 0, z1), h, 5.0, 5.0, 5.0, brick, 0.5, [[20.0, 7.0, 8.0]], "Broken Window")
	window_wall(v(x0, 0, z1), v(x0, 0, z0), h, 5.0, 5.0, 5.0, brick, 0.5, [], "Broken Window")
	# Half dichte roldeur
	bx(L, v(-45, 6.5, z0), v(8, 5, 0.2), mat(Color(0.35, 0.3, 0.22), 0.6))
	for k in 8:
		bx(L, v(-45, 4.2 + k * 0.6, z0 + 0.12), v(8, 0.05, 0.05), mat(RUST), Vector3.ZERO, false)
	gapr("Shutter Limbo", 350, v(-45, 2.0, z0), v(7.0, 3.6, 1.2), Vector3.ZERO, true)
	gapr("Factory Entrance", 150, v(-65, 4.5, z0), v(7.0, 8.0, 1.2), Vector3.ZERO, true)
	# Dak met gaten (één gat altijd boven het midden voor de ring-route)
	var holes := holey_slab(x0, x1, z0, z1, h, 5.0, 0.25, mat(CONCRETE_D), 0.0, [Vector2(-57.5, -82.5)])
	for c in holes:
		gapr("Roof Hole", 300, c + v(0, 0.2, 0), v(4.0, 4.0, 1.0), v(90, 0, 0), true)
	# Zaagtand-dakramen (decor)
	for k in 4:
		bx(L, v(-55, h + 1.0, z0 - 5 - k * 10), v(46, 0.15, 3.0), glass(Color(0.6, 0.7, 0.8), 0.15), v(35, 0, 0), false)
	# Binnen: kolommen, loopbrug, kraan, machines
	var steel := mat(STEEL, 0.5)
	for i in 4:
		for j in 3:
			bx(L, v(x0 + 10 + i * 10, h * 0.5, z0 - 10 - j * 10), v(0.6, h, 0.6), steel)
	bx(L, v(-55, 7.0, z1 + 2.0), v(48, 0.2, 2.5), steel)
	for k in 12:
		bx(L, v(x0 + 2 + k * 4, 7.6, z1 + 3.2), v(0.06, 1.2, 0.06), steel, Vector3.ZERO, false)
	bx(L, v(-55, 7.9, z1 + 3.2), v(48, 0.06, 0.06), neon(YELLOW, 1.2), Vector3.ZERO, false)
	# Rolbrugkraan met slingerende haak
	bx(L, v(-55, 11.5, -75), v(48, 0.8, 1.2), mat(Color(0.75, 0.55, 0.1), 0.5))
	var hook := grp(v(-50, 11.0, -75), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "speed": 1.1, "amount": 0.45})
	part(hook, "cyl", v(0, -2.5, 0), v(0.08, 5.0, 0), mat(STEEL), Vector3.ZERO, false)
	part(hook, "box", v(0, -5.3, 0), v(1.0, 0.8, 0.5), mat(Color(0.8, 0.6, 0.1)))
	part(hook, "torus", v(0, -6.0, 0), v(0.8, 0, 0.2), mat(STEEL), v(90, 0, 0))
	# Machines, vaten, buizen
	for k in 6:
		var mp := v(rng.randf_range(x0 + 4, x1 - 4), 0, rng.randf_range(z1 + 6, z0 - 8))
		if absf(mp.x + 57.5) < 4 and absf(mp.z + 82.5) < 4:
			continue
		bx(L, mp + v(0, 1.4, 0), v(rng.randf_range(2.5, 5), 2.8, rng.randf_range(2, 4)), mat(Color(0.2, 0.28, 0.26), 0.5))
		part(L, "cyl", mp + v(0, 3.6, 0), v(0.5, 1.6, 0), mat(RUST))
	for k in 3:
		part(L, "cyl", v(x0 + 1.5, 9.5 + k * 0.9, -75), v(0.5, 39, 0), mat(RUST), v(90, 0, 0), false)
	# Oven met vuur en vonken van een lasplek
	bx(L, v(-74, 2.0, -88), v(4, 4, 4), mat(Color(0.15, 0.12, 0.1)))
	bx(L, v(-74, 1.5, -85.95), v(2, 1.6, 0.1), neon(ORANGE, 4.0), Vector3.ZERO, false)
	fire(v(-74, 4.3, -88), 1.0)
	particles(v(-40, 6.5, -70), v(0.1, 0.1, 0.1), 50, 0.8, v(0, -6, 0), Vector2(1.5, 3.5), [YELLOW, WHITE, ORANGE], 0.05, 80.0)
	light(v(-40, 6.5, -70), Color(0.6, 0.8, 1.0), 3.0, 8.0)
	lamp(v(-55, 10, -70), Color(0.5, 0.75, 1.0), 2.5, 25.0)
	lamp(v(-55, 6, -90), ORANGE, 2.0, 18.0)
	# Graffiti (psychedelisch) op de achterwand en "BANDO" neon op het dak
	bx(L, v(-55, 4.0, z1 + 0.3), v(20, 4, 0.05), psy(2.0, 0.6), Vector3.ZERO, false)
	letters(L, v(-55, h + 2.2, z0 - 1.0), "BANDO", 1.1, PINK, Vector3.ZERO, [2])
	bx(L, v(-55, h + 1.2, z0 - 1.0), v(22, 0.3, 0.3), mat(STEEL), Vector3.ZERO, false)


# =================================================================== schoorstenen

func _chimneys() -> void:
	var band_r := neon(RED, 1.2)
	var white := mat(Color(0.75, 0.74, 0.72), 0.9)
	var brick := mat(BRICK.darkened(0.1), 0.9)
	# 1. Holle schoorsteen: onderin een gat, vlieg erin en boven eruit!
	var cx := -55.0
	var cz := -110.0
	var h := 50.0
	var rings := 10
	var holey := [0, 1, 2, 3]  # duig-indexen bij de onderste ring die ontbreken (deur aan de voorkant)
	for k in rings:
		var col: Material = white if k % 2 == 0 else brick
		if k >= rings - 3:
			col = white if k % 2 == 0 else mat(Color(0.6, 0.12, 0.1))
		var skip: Array = []
		if k == 0:
			skip = [3, 4, 5, 6]  # opening richting +Z (hoek 90°)
		elif k == 4:
			skip = [12, 13, 14]  # uitgebroken gat aan de achterkant (-Z)
		elif k == 7:
			skip = [0, 1]  # gat aan de zijkant (+X)
		tube(L, v(cx, h / rings * (k + 0.5), cz), Vector3.ZERO, 3.2 - k * 0.08, h / rings, 18, 0.5, col, skip)
	gapr("Chimney Entry", 250, v(cx, 2.4, cz + 3.0), v(3.5, 4.0, 1.5), Vector3.ZERO)
	gapr("Chimney Window", 600, v(cx, h / rings * 4.5, cz - 3.0), v(3.0, 4.0, 1.5), Vector3.ZERO, true)
	gapr("Chimney Escape", 600, v(cx + 3.0, h / rings * 7.5, cz), v(3.0, 4.0, 1.5), v(0, 90, 0), true)
	gapr("Chimney Sweep", 1500, v(cx, h + 0.5, cz), v(4.0, 4.0, 1.0), v(90, 0, 0), false, true)
	letters(L, v(cx, h - 6.0, cz + 2.9), "SMOKE", 0.45, ORANGE, Vector3.ZERO, [3])
	_chimney_top(v(cx, h, cz), 2.6)
	# 2 + 3. Dichte schoorstenen met rood-witte banden
	for data in [[-40.0, -116.0, 40.0, 2.3], [-70.0, -120.0, 34.0, 2.0]]:
		var x: float = data[0]
		var z: float = data[1]
		var hh: float = data[2]
		var r: float = data[3]
		# Hol, met uitgebroken gaten: onderin naar binnen, halverwege eruit, en bovenin weer een gat
		var nr := 8
		for k in nr:
			var skip: Array = []
			if k == 0:
				skip = [4, 5, 6]
			elif k == 3:
				skip = [11, 12, 13]
			elif k == 6:
				skip = [0, 1, 15]
			var cm: Material = white if k < nr - 3 or k % 2 == 0 else mat(Color(0.65, 0.1, 0.08))
			tube(L, v(x, hh / nr * (k + 0.5), z), Vector3.ZERO, r, hh / nr, 16, 0.4, cm, skip)
		gapr("Chimney Hole", 450, v(x, hh / nr * 3.5, z - r), v(2.4, 3.0, 1.2), Vector3.ZERO, true)
		gapr("Chimney Sweep", 900, v(x, hh + 0.5, z), v(r * 1.6, r * 1.6, 1.0), v(90, 0, 0), true, true)
		# Ladder
		for k in int(hh / 1.2):
			bx(L, v(x, 1 + k * 1.2, z + r + 0.15), v(0.6, 0.06, 0.06), mat(STEEL), Vector3.ZERO, false)
		_chimney_top(v(x, hh, z), r)
	# 4. Omgevallen schoorsteen-top: een lange holle buis op de grond om doorheen te vliegen
	tube(L, v(-14, 2.6, -112), v(0, 0, 90), 2.4, 18.0, 14, 0.45, white)
	for k in 3:
		part(L, "torus", v(-20 + k * 6, 2.6, -112), v(5.4, 0, 0.3), band_r, v(0, 0, 90), false)
	gapr("Pipe Dream", 700, v(-14, 2.6, -112), v(3.0, 3.0, 17.0), v(0, 90, 0), true)
	for k in 10:
		bx(L, v(-24 + rng.randf_range(-2, 1), 0.5, -112 + rng.randf_range(-3, 3)), v(1, 0.6, 0.8), brick, v(rng.randf_range(0, 40), rng.randf_range(0, 90), 0))


func _chimney_top(top: Vector3, r: float) -> void:
	# Rood knipperlicht, rook en een randje
	part(L, "torus", top, v(r * 2 + 0.5, 0, 0.35), mat(Color(0.1, 0.1, 0.1)), Vector3.ZERO, false)
	var blink := grp(top + v(r, 0.6, 0), Vector3.ZERO, {"mode": "pulse", "speed": 4.0, "amount": 0.6}, false)
	part(blink, "sphere", Vector3.ZERO, v(0.5, 0.5, 0), neon(RED, 5.0), Vector3.ZERO, false)
	light(top + v(0, 1.0, 0), RED, 2.0, 8.0)
	particles(top + v(0, 2.0, 0), v(r * 0.6, 0.3, r * 0.6), 60, 6.0, v(0.4, 0.5, 0), Vector2(0.5, 1.2),
		[Color(0.14, 0.13, 0.16), Color(0.1, 0.1, 0.12), Color(0.2, 0.14, 0.12)], 0.8, 20.0)


func _cooling_tower() -> void:
	var cx := -30.0
	var cz := -150.0
	var h := 36.0
	var bands := 10
	var m := mat(Color(0.5, 0.5, 0.52), 0.95)
	var m2 := mat(Color(0.42, 0.42, 0.45), 0.95)
	for k in bands:
		var y := 4.0 + (h - 4.0) / bands * (k + 0.5)
		var t := (y - h * 0.7) / (h * 0.55)
		var r := 9.0 * sqrt(1.0 + t * t)
		# Kapotte stukken: gaten in de wand waar je door naar binnen en naar buiten kan
		var skip: Array = {1: [5, 6, 7], 3: [18, 19, 20, 21], 5: [10, 11], 6: [0, 1, 2, 25], 8: [14, 15, 16], 9: [6, 7, 8, 9, 22, 23]}.get(k, [])
		tube(L, v(cx, y, cz), Vector3.ZERO, r, (h - 4.0) / bands + 0.1, 26, 0.6, m if k % 3 else m2, skip)
	# Poten onderin (open: je kunt eronder in)
	for k in 12:
		var a := TAU * k / 12.0
		var tb := (4.0 - h * 0.7) / (h * 0.55)
		var rb := 9.0 * sqrt(1.0 + tb * tb)
		bx(L, v(cx + cos(a) * rb, 2.0, cz + sin(a) * rb), v(0.6, 4.0, 0.6), mat(CONCRETE_D), v(0, 0, 0))
	gapr("Cooling Tower", 1200, v(cx, h + 0.5, cz), v(13.0, 13.0, 1.0), v(90, 0, 0), true, true)
	gapr("Tower Breach", 500, v(cx, 4.0 + (h - 4.0) / bands * 3.5, cz), v(5.0, 3.5, 5.0), Vector3.ZERO, true)
	# Brokstukken van de gaten op de grond
	for k in 14:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(10.0, 16.0)
		bx(L, v(cx + cos(a) * rr, 0.5, cz + sin(a) * rr), v(rng.randf_range(1.0, 2.6), rng.randf_range(0.4, 1.0), rng.randf_range(0.8, 2.0)),
			m2, v(rng.randf_range(0, 30), rng.randf_range(0, 360), rng.randf_range(0, 30)))
	particles(v(cx, h + 3, cz), v(7, 1, 7), 120, 7.0, v(0.3, 0.8, 0), Vector2(0.5, 1.5),
		[Color(0.2, 0.2, 0.25), Color(0.16, 0.16, 0.2)], 1.4, 20.0)
	letters(L, v(cx, 20, cz + 9.9), "NO ENTRY", 0.5, RED, Vector3.ZERO, [1, 5])
	lamp(v(cx, 10, cz), PURPLE, 3.0, 22.0)


# =================================================================== winkelcentrum

func _mall() -> void:
	var x0 := 25.0
	var x1 := 85.0
	var z0 := -55.0
	var z1 := -110.0
	var fl := 6.0
	var h := 12.0
	var wall := mat(Color(0.28, 0.26, 0.3), 0.8)
	var tile := mat(Color(0.3, 0.29, 0.33), 0.4)
	# Gevels: voorkant met grote ingang en etalages
	window_wall(v(x0, 0, z0), v(x1, 0, z0), h, 0.8, 4.5, 6.0, wall, 0.5, [[30.0, 10.0, 5.5]], "Storefront Smash")
	window_wall(v(x1, 0, z1), v(x0, 0, z1), h, 7.0, 3.5, 6.0, wall, 0.3, [[20.0, 6.0, 4.5]])
	window_wall(v(x1, 0, z0), v(x1, 0, z1), h, 7.0, 3.5, 5.5, wall, 0.4, [])
	window_wall(v(x0, 0, z1), v(x0, 0, z0), h, 7.0, 3.5, 5.5, wall, 0.4, [[25.0, 7.0, 5.0]])
	gapr("Mall Entrance", 200, v(55, 2.7, z0), v(9.0, 5.0, 1.2), Vector3.ZERO, true)
	# Vloer binnen (glimmende tegels)
	bx(L, v(55, 0.05, -82.5), v(59, 0.1, 54), tile, Vector3.ZERO, false)
	# Eerste verdieping met groot atrium-gat in het midden
	var atrium := Rect2(44, -95, 22, 25)  # x, z, breedte, diepte (z loopt naar -)
	var t := 5.0
	for i in 12:
		for j in 11:
			var c := v(x0 + (i + 0.5) * t, fl, z0 - (j + 0.5) * t)
			if c.x > atrium.position.x and c.x < atrium.position.x + atrium.size.x and c.z < atrium.position.y + atrium.size.y and c.z > atrium.position.y:
				continue
			if rng.randf() < 0.08:
				bx(L, v(c.x, 1.0, c.z), v(4.6, 0.35, 4.6), wall, v(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)))
				continue
			bx(L, c, v(t, 0.4, t), wall)
	# Balustrade rond het atrium
	for side in [-1.0, 1.0]:
		bx(L, v(55, fl + 0.6, -82.5 + side * 12.5), v(22, 0.8, 0.1), glass(Color(0.5, 0.8, 1.0), 0.25))
	# Roltrappen (schuin)
	for side in [-1.0, 1.0]:
		bx(L, v(55 + side * 6, fl * 0.5, -88), v(1.6, 0.4, 10.5), mat(Color(0.5, 0.5, 0.55), 0.3), v(-31 * side, 0, 0))
	# Dak: plat met gaten, en een kapot glazen koepeldak boven het atrium
	var roof_holes := holey_slab(x0, x1, z0, z1, h, 5.0, 0.12, wall, fl + 0.3, [], Rect2(45, -95, 20, 25))
	for c in roof_holes:
		if c.x > atrium.position.x and c.x < atrium.position.x + atrium.size.x and c.z < atrium.position.y + atrium.size.y and c.z > atrium.position.y:
			continue
		gapr("Roof Drop", 300, c + v(0, 0.2, 0), v(4.0, 4.0, 1.0), v(90, 0, 0), true)
	_skylight(Vector3(55, h, -82.5))
	# Winkels op de begane grond: rolluiken, neon-borden
	var names := ["PIZZA", "SHOES", "TECH", "MUSIC", "TOYS", "GAMES"]
	for k in names.size():
		var side := -1.0 if k % 2 == 0 else 1.0
		var sz := -64.0 - (k / 2) * 12.0
		var sx := 55 + side * 18.0
		bx(L, v(sx + side * 4.0, 2.6, sz), v(0.3, 5.2, 9.0), wall)
		var shutter_h := rng.randf_range(1.5, 3.5)
		bx(L, v(sx, 5.2 - shutter_h * 0.5, sz), v(0.15, shutter_h, 8.0), mat(Color(0.45, 0.45, 0.5), 0.5), Vector3.ZERO)
		letters(L, v(sx - side * 0.2, 5.6, sz), names[k], 0.22, pick([PINK, BLUE, GREEN, YELLOW, ORANGE]), v(0, -90 * side, 0), [rng.randi_range(0, 4)] if rng.randf() < 0.5 else [])
		light(v(sx - side * 1.5, 4.0, sz), pick([PINK, BLUE, PURPLE]), 1.5, 7.0)
	# Fontein met reuze neon-flamingo
	part(L, "cyl", v(55, 0.4, -82.5), v(8, 0.8, 0), mat(Color(0.4, 0.4, 0.45)))
	part(L, "cyl", v(55, 0.82, -82.5), v(7.2, 0.05, 0), glass(Color(0.2, 0.5, 1.0), 0.6), Vector3.ZERO, false)
	particles(v(55, 2.5, -82.5), v(0.3, 0.2, 0.3), 120, 1.4, v(0, -6, 0), Vector2(2.5, 4.0), [BLUE, WHITE], 0.08, 15.0)
	var fl_g := grp(v(55, 0.8, -82.5), Vector3.ZERO, {"mode": "spin", "speed": 0.3}, false)
	part(fl_g, "cyl", v(0.3, 1.8, 0), v(0.15, 3.6, 0), neon(PINK, 2.0), v(0, 0, 8), false)
	part(fl_g, "cyl", v(-0.3, 1.6, 0.1), v(0.15, 3.2, 0), neon(PINK, 2.0), v(0, 0, -6), false)
	part(fl_g, "sphere", v(0, 4.2, 0), v(2.4, 1.6, 0), neon(PINK, 2.0), Vector3.ZERO, false)
	part(fl_g, "cyl", v(0.9, 5.6, 0), v(0.25, 2.6, 0), neon(PINK, 2.0), v(0, 0, -25), false)
	part(fl_g, "sphere", v(1.4, 6.9, 0), v(0.7, 0.7, 0), neon(PINK, 2.0), Vector3.ZERO, false)
	part(fl_g, "cone", v(1.9, 6.8, 0), v(0.3, 0.7, 0), neon(BLACK, 1.0), v(0, 0, -100), false)
	# Winkelwagentjes, palmbakken, etalagepoppen
	for k in 14:
		var p := v(rng.randf_range(28, 82), 0, rng.randf_range(-38, -108))
		if p.z > -56 or (absf(p.x - 55) < 5 and absf(p.z + 82.5) < 5):
			var cg := sub(L, p, v(rng.randf_range(-20, 20) if rng.randf() < 0.3 else 0, rng.randf_range(0, 360), 0))
			bx(cg, v(0, 0.75, 0), v(0.6, 0.5, 0.9), chrome(), Vector3.ZERO, false)
			for wx in [-0.25, 0.25]:
				for wz in [-0.35, 0.35]:
					part(cg, "sphere", v(wx, 0.08, wz), v(0.14, 0.14, 0), mat(BLACK), Vector3.ZERO, false)
		else:
			part(L, "cyl", p + v(0, 0.5, 0), v(1.2, 1.0, 0), mat(Color(0.3, 0.2, 0.15)))
			part(L, "cyl", p + v(0, 2.5, 0), v(0.25, 3.0, 0), mat(Color(0.35, 0.25, 0.15)), Vector3.ZERO, false)
			for leaf in 5:
				var a := leaf * TAU / 5.0
				bx(L, p + v(cos(a) * 0.8, 3.9, sin(a) * 0.8), v(1.8, 0.05, 0.4), mat(Color(0.12, 0.3, 0.15)), v(0, -rad_to_deg(a), -25), false)
	# Groot MALL-bord, deels kapot
	letters(L, v(55, h + 1.0, z0 + 0.6), "MEGA MALL", 0.8, BLUE, Vector3.ZERO, [1, 7])
	bx(L, v(55, h + 0.6, z0 + 0.6), v(30, 0.2, 0.2), mat(STEEL), Vector3.ZERO, false)
	lamp(v(55, 9, -82.5), Color(0.6, 0.85, 1.0), 2.5, 30.0)
	lamp(v(40, 3, -70), PINK, 1.8, 14.0)
	lamp(v(70, 3, -95), PURPLE, 1.8, 14.0)
	# Parkeerplaats voor de deur met wrakken
	for k in 7:
		var px := 30.0 + k * 8.0 + rng.randf_range(-1, 1)
		car(v(px, 0, -44 + rng.randf_range(-2, 2)), v(0, rng.randf_range(-20, 20) + (180 if k % 2 else 0), 0), pick(CAR_COLORS), rng.randf() < 0.6)
		for lz in [-40.0, -48.0]:
			bx(L, v(px + 4.0, 0.02, lz), v(0.15, 0.02, 4.5), mat(WHITE, 0.6), Vector3.ZERO, false)


func _skylight(c: Vector3) -> void:
	# Glazen koepeldak: ribben + glasruiten, de helft kapot (= gaten om door te duiken)
	var ribs := mat(STEEL, 0.4)
	var pane := glass(Color(0.55, 0.8, 1.0), 0.28)
	var nx := 5
	var nz := 5
	var tw := 22.0 / nx
	var td := 25.0 / nz
	for i in nx:
		for j in nz:
			var p := c + v(-11.0 + (i + 0.5) * tw, 0.5 + sin((i + 0.5) / nx * PI) * 2.0, 12.5 - (j + 0.5) * td)
			if (i + j) % 2 == 0 or rng.randf() < 0.3 or (i == 2 and j == 2):
				gapr("Skylight Dive", 500, p, v(tw - 0.6, td - 0.6, 1.0), v(90, 0, 0), true)
				# Gevallen ruit ligt in stukken in het atrium
				bx(L, v(p.x + rng.randf_range(-2, 2), 0.2, p.z + rng.randf_range(-2, 2)), v(tw * 0.5, 0.05, td * 0.4), pane, v(0, rng.randf_range(0, 90), 0), false)
			else:
				bx(L, p, v(tw - 0.15, 0.06, td - 0.15), pane)
		bx(L, c + v(-11.0 + i * tw, 0.6 + sin(float(i) / nx * PI) * 2.0, 0), v(0.2, 0.25, 25), ribs, Vector3.ZERO, false)
	# Rand van het atrium-gat in het dak
	for side in [-1.0, 1.0]:
		bx(L, c + v(side * 11.4, 0, 0), v(0.8, 0.5, 25.8), ribs)
		bx(L, c + v(0, 0, side * 12.9), v(22.8, 0.5, 0.8), ribs)


# =================================================================== vliegtuigwrak

func _plane() -> void:
	var white := mat(Color(0.82, 0.82, 0.85), 0.5)
	var stripe := neon(BLUE, 1.0)
	# Voorste romp (open aan de breuk, neus ligt ernaast)
	tube(L, v(6, 3.0, -68), v(90, 0, 0), 2.6, 16.0, 16, 0.3, white)
	part(L, "torus", v(6, 3.0, -60.2), v(5.6, 0, 0.35), mat(Color(0.2, 0.2, 0.22)), v(90, 0, 0), false)
	for k in 10:
		bx(L, v(6 + 2.58, 3.8, -61.5 - k * 1.4), v(0.05, 0.5, 0.6), neon(YELLOW, 1.5), Vector3.ZERO, false)  # raampjes
	bx(L, v(6 + 2.6, 2.9, -68), v(0.05, 0.25, 16), stripe, Vector3.ZERO, false)
	gapr("Fuselage Run", 900, v(6, 3.0, -68), v(3.4, 3.4, 15.0), Vector3.ZERO, true)
	# Losse cockpit-neus: hol, open aan de breuk, met een kapot cockpitraam om uit te vliegen
	var nose := sub(L, v(-2, 2.4, -58), v(0, 40, 0))
	tube(nose, Vector3.ZERO, v(90, 0, 0), 2.3, 3.0, 14, 0.3, white)
	tube(nose, v(0, -0.2, -2.6), v(90, 0, 0), 1.7, 2.2, 12, 0.3, white, [3, 4])
	bx(nose, v(0, 1.4, -2.4), v(1.8, 0.5, 0.1), glass(Color(0.3, 0.5, 0.7), 0.6), v(-30, 0, 0), false)
	gapr("Cockpit", 500, v(-2, 2.4, -58), v(3.0, 3.0, 3.0), v(0, 40, 0), true)
	# Achterste romp, schuin gedraaid, met staart
	var rear := sub(L, v(9, 3.4, -91), v(0, 14, 4))
	tube(rear, Vector3.ZERO, v(90, 0, 0), 2.6, 14.0, 16, 0.3, white)
	# Staartkegel: smaller, maar open, zodat je er achterin ook weer uit kan
	tube(rear, v(0, 0.2, -8.5), v(90, 0, 0), 1.9, 3.0, 14, 0.3, white)
	tube(rear, v(0, 0.5, -11.0), v(90, 0, 0), 1.4, 2.2, 12, 0.3, white)
	part(rear, "box", v(0, 5.0, -9.0), v(0.4, 6.0, 4.0), white, v(-15, 0, 0))
	part(rear, "box", v(0, 6.2, -9.5), v(0.45, 2.0, 2.4), neon(RED, 1.5), v(-15, 0, 0), false)
	gapr("Tail Section", 600, v(9, 3.4, -91), v(3.4, 3.4, 12.0), v(0, 14, 0), true)
	gapr("Tail Cone", 700, rear.position / s + rear.basis * v(0, 0.5, -11.5), v(2.0, 2.0, 1.5), v(0, 14, 0), true)
	# Vleugels: één in de grond geboord, één afgebroken
	bx(L, v(14, 1.6, -70), v(16, 0.5, 4.5), white, v(0, 8, -12))
	bx(L, v(-6, 0.4, -78), v(13, 0.5, 4.0), white, v(4, -25, 6))
	# Motoren, één brandt
	# Motoren: holle mantels (de schoepen zijn eruit), dus je kan erdoor
	tube(L, v(16, 1.3, -66), v(90, 0, 0), 1.1, 3.5, 12, 0.2, mat(Color(0.4, 0.4, 0.44)))
	tube(L, v(-9, 1.2, -82), v(80, 30, 0), 1.1, 3.5, 12, 0.2, mat(Color(0.25, 0.25, 0.28)))
	gapr("Engine Thread", 800, v(16, 1.3, -66), v(1.4, 1.4, 3.0), Vector3.ZERO, true)
	fire(v(-9, 1.5, -82), 1.6)
	# Brokstukken en koffers
	for k in 20:
		bx(L, v(rng.randf_range(-8, 22), 0.3, rng.randf_range(-58, -100)), v(rng.randf_range(0.4, 1.4), rng.randf_range(0.2, 0.6), rng.randf_range(0.4, 1.0)),
			mat(pick([Color(0.8, 0.8, 0.82), Color(0.6, 0.15, 0.15), Color(0.15, 0.3, 0.6), Color(0.2, 0.2, 0.22)])), v(rng.randf_range(0, 50), rng.randf_range(0, 360), 0))


# =================================================================== autokerkhof & containers

func _car_yard() -> void:
	var cols := [Color("b0302a"), Color("2a5db0"), Color("d9a520"), Color("3a3a3a"), Color("d8d8d8"), Color("2f7a4a"), Color("7a2f6a")]
	# Stapels platgeperste auto's in rijen, met gangen ertussen
	for row in 3:
		for k in 5:
			var p := v(-8.0 + k * 7.0, 0, -128.0 - row * 13.0)
			var n := rng.randi_range(2, 7)
			for lvl in n:
				var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
				bx(L, p + v(rng.randf_range(-0.3, 0.3), 0.3 + lvl * 0.62, rng.randf_range(-0.3, 0.3)), v(4.0, 0.58, 1.9),
					mat(c.darkened(rng.randf_range(0.1, 0.5)), 0.8), v(rng.randf_range(-3, 3), 90 + rng.randf_range(-8, 8), rng.randf_range(-3, 3)))
				if rng.randf() < 0.4:
					bx(L, p + v(0, 0.35 + lvl * 0.62, 1.0), v(1.6, 0.25, 0.02), glass(Color(0.5, 0.7, 0.9), 0.3), v(0, 0, 0), false)
		gapr("Junkyard Lane", 200, v(5.5, 2.0, -134.5 - row * 13.0), v(30.0, 3.5, 1.0), v(0, -90, 0), true)
	# Omgevallen stapel en brandende banden
	for lvl in 6:
		bx(L, v(28 + lvl * 0.7, 0.3 + lvl * 0.2, -150 + lvl * 0.6), v(4.0, 0.58, 1.9), mat(pick(cols).darkened(0.4)), v(0, 30 + lvl * 9, 70))
	for k in 12:
		part(L, "torus", v(-14 + rng.randf_range(-1, 1), 0.3 + k * 0.32, -160 + rng.randf_range(-0.4, 0.4)), v(1.4, 0, 0.35), mat(BLACK), Vector3.ZERO)
	fire(v(-14, 4.0, -160), 1.3)
	# Kraan met magneet die een auto vasthoudt (slingert)
	part(L, "cyl", v(22, 6, -168), v(1.0, 12, 0), mat(Color(0.8, 0.65, 0.1)))
	bx(L, v(16, 12.2, -168), v(13, 0.8, 0.8), mat(Color(0.8, 0.65, 0.1)), v(0, 0, -8))
	var mag := grp(v(10, 12.0, -168), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "speed": 0.8, "amount": 0.25})
	part(mag, "cyl", v(0, -3, 0), v(0.08, 6, 0), mat(STEEL), Vector3.ZERO, false)
	part(mag, "cyl", v(0, -6.2, 0), v(1.8, 0.5, 0), mat(Color(0.2, 0.2, 0.22)))
	part(mag, "box", v(0, -6.9, 0), v(4.0, 1.0, 1.9), mat(Color("b0302a")))
	lamp(v(5, 8, -145), SODIUM, 3.0, 24.0)


func _containers() -> void:
	var cols := [Color(0.6, 0.15, 0.12), Color(0.12, 0.35, 0.55), Color(0.15, 0.45, 0.25), Color(0.65, 0.45, 0.1), Color(0.35, 0.35, 0.4)]
	var cw := 2.6
	var ch := 2.6
	var cl := 6.5
	for k in 9:
		var p := v(38.0 + (k % 3) * 13.0, 0, -128.0 - (k / 3) * 12.0)
		var n := rng.randi_range(1, 4)
		for lvl in n:
			var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
			var pos := p + v(rng.randf_range(-0.4, 0.4), ch * 0.5 + lvl * ch, 0)
			var yaw := rng.randf_range(-6, 6)
			if lvl == 0 and k % 2 == 0:
				# Open container: vlieg er dwars doorheen
				var g := sub(L, pos, v(0, yaw, 0))
				bx(g, v(0, ch * 0.5 - 0.05, 0), v(cw, 0.1, cl), mat(c))
				bx(g, v(0, -ch * 0.5 + 0.05, 0), v(cw, 0.1, cl), mat(c))
				bx(g, v(-cw * 0.5, 0, 0), v(0.1, ch, cl), mat(c))
				bx(g, v(cw * 0.5, 0, 0), v(0.1, ch, cl), mat(c))
				for r in 8:
					bx(g, v(cw * 0.5 + 0.06, 0, -cl * 0.5 + 0.4 + r * 0.8), v(0.04, ch * 0.9, 0.1), mat(c.darkened(0.3)), Vector3.ZERO, false)
				gapr("Container Run", 450, pos, v(cw - 0.4, ch - 0.4, cl - 0.5), v(0, yaw, 0), true)
			else:
				bx(L, pos, v(cw, ch, cl), mat(c, 0.7), v(0, yaw + (90 if lvl == n - 1 and rng.randf() < 0.3 else 0), 0))
	# Container die schuin tegen een stapel ligt
	bx(L, v(70, 2.4, -152), v(cw, ch, cl), mat(cols[0]), v(35, 10, 0))


# =================================================================== zuidelijk deel (uitbreiding)

## Uitgebrande kantoortoren: alleen de schil staat nog, binnen is hij hol.
## De voorgevel heeft 10 ramen boven elkaar: de ultieme Split-S ladder.
func _office_tower() -> void:
	var c := v(40, 0, -235)
	var tw := 16.0
	var td := 12.0
	var th := 30.0
	var wall := CONCRETE.lightened(0.05)
	var zf := c.z + td * 0.5
	L.window_ladder(v(c.x, 0, zf) * s, tw * s, th * s, 10, wall, c.x * s, 2.0)
	# Zijmuren en achterwand met rijen (dichte) ramen die gloeien
	for side in [-1.0, 1.0]:
		bx(L, c + v(side * tw * 0.5, th * 0.5, 0), v(0.4, th, td), mat(wall))
		for fl in 9:
			for k in 3:
				bx(L, c + v(side * (tw * 0.5 + 0.21), 2.5 + fl * 3.0, -td * 0.35 + k * td * 0.35), v(0.02, 1.2, 1.8),
					neon(pick([SODIUM, BLUE, Color(0.3, 0.3, 0.35)]), 0.8), Vector3.ZERO, false)
	bx(L, c + v(0, th * 0.5, -td * 0.5), v(tw, th, 0.4), mat(wall))
	# Losse vloerresten binnen (alleen langs de achterwand, zodat de schacht vrij blijft)
	for fl in 4:
		bx(L, c + v(rng.randf_range(-3, 3), 6.0 + fl * 6.0, -td * 0.5 + 1.2), v(tw * 0.6, 0.3, 2.0), mat(CONCRETE_D))
	# Dak half open + antenne
	bx(L, c + v(-tw * 0.25, th, 0), v(tw * 0.5, 0.4, td), mat(CONCRETE_D))
	part(L, "cyl", c + v(-tw * 0.3, th + 6.0, -2), v(0.3, 12, 0), mat(STEEL))
	bx(L, c + v(-tw * 0.3, th + 12.0, -2), v(0.4, 0.4, 0.4), neon(RED, 4.0), Vector3.ZERO, false)
	letters(L, c + v(-5.5, th - 3.0, td * 0.5 + 0.3), "OFFICE", 0.9, BLUE)
	lamp(c + v(0, 8, 0), Color(0.5, 0.7, 1.0), 2.5, 16.0)
	lamp(c + v(0, 22, 0), SODIUM, 2.5, 16.0)
	lamp(c + v(0, 6, td * 0.5 + 6), SODIUM, 3.0, 20.0)
	gapr("Tower Top Drop", 900, c + v(tw * 0.25, th, 0), v(tw * 0.45, 1.0, td * 0.8), v(-90, 0, 0), false, true)


## Spoorwegemplacement: sporen, open goederenwagons, locomotief, seinbrug en een treintunnel.
func _rail_yard() -> void:
	var rail := mat(STEEL, 0.4)
	var sleeper := mat(Color(0.22, 0.16, 0.1))
	for t in 4:
		var x := -70.0 + t * 9.0
		for side in [-0.75, 0.75]:
			bx(L, v(x + side, 0.12, -255), v(0.12, 0.15, 130), rail, Vector3.ZERO, false)
		var z := -192.0
		while z > -318.0:
			bx(L, v(x, 0.04, z), v(2.4, 0.08, 0.3), sleeper, Vector3.ZERO, false)
			z -= 1.2
	# Wagons: sommige open aan beide kanten (doorvliegen), sommige omgevallen
	var cols := [Color(0.45, 0.18, 0.1), Color(0.15, 0.25, 0.4), Color(0.3, 0.3, 0.3), Color(0.5, 0.35, 0.1)]
	for t in 4:
		var x := -70.0 + t * 9.0
		var z := -205.0 - t * 6.0
		for k in rng.randi_range(2, 4):
			var col: Color = cols[(t + k) % cols.size()]
			var wl := 12.0
			var g := sub(L, v(x, 2.6, z))
			if (t + k) % 2 == 0:
				# Open wagon (deuren aan de korte kanten weg): door de hele trein heen vliegen
				bx(g, v(0, 1.4, 0), v(3.0, 0.15, wl), mat(col))
				bx(g, v(0, -1.4, 0), v(3.0, 0.15, wl), mat(col))
				bx(g, v(-1.5, 0, 0), v(0.12, 2.8, wl), mat(col))
				bx(g, v(1.5, 0, 0), v(0.12, 2.8, wl), mat(col))
				bx(g, v(1.56, 0, 0), v(0.02, 2.0, 2.4), neon(pick([PINK, BLUE, YELLOW]), 1.2), Vector3.ZERO, false)  # graffiti
				gapr("Boxcar Run", 400, v(x, 2.6, z), v(2.6, 2.4, wl - 0.6), Vector3.ZERO, true)
			else:
				bx(g, Vector3.ZERO, v(3.0, 2.9, wl), mat(col))
			for wz in [-wl * 0.35, wl * 0.35]:
				for side in [-1.0, 1.0]:
					part(g, "cyl", v(side * 0.75, -1.9, wz), v(0.9, 0.25, 0), mat(Color(0.1, 0.1, 0.1)), v(0, 0, 90), false)
			z -= wl + 1.2
	# Omgevallen wagon
	bx(L, v(-35, 1.5, -290), v(3.0, 2.9, 12.0), mat(cols[0]), v(0, 25, 80))
	# Locomotief
	var loco := sub(L, v(-43, 2.8, -300))
	bx(loco, v(0, 0, 0), v(3.2, 3.2, 14), mat(Color(0.75, 0.6, 0.1), 0.5))
	bx(loco, v(0, 2.2, 4.5), v(3.0, 1.3, 4.0), mat(Color(0.2, 0.2, 0.22)))
	bx(loco, v(0, 0.5, 7.02), v(1.0, 0.6, 0.05), neon(Color(1.0, 0.95, 0.8), 4.0), Vector3.ZERO, false)
	# Seinbrug over de sporen (gap eronder door en ertussen)
	for x in [-76.0, -36.0]:
		part(L, "cyl", v(x, 4.5, -240), v(0.4, 9, 0), mat(STEEL))
	bx(L, v(-56, 9.0, -240), v(42, 0.6, 0.6), mat(STEEL))
	for k in 4:
		bx(L, v(-70 + k * 9.0, 8.2, -240), v(0.6, 1.0, 0.4), mat(Color(0.1, 0.1, 0.1)), Vector3.ZERO, false)
		bx(L, v(-70 + k * 9.0, 8.4, -239.78), v(0.25, 0.25, 0.05), neon(RED if k % 2 == 0 else GREEN, 4.0), Vector3.ZERO, false)
	gapr("Signal Bridge", 300, v(-56, 9.9, -240), v(40, 1.0, 1.0))
	# Treintunnel: halve buis, vlieg er helemaal doorheen
	tube(L, v(-61, 0, -300), v(90, 0, 0), 6.0, 24.0, 16, 0.5, mat(CONCRETE_D), [1, 2, 3, 4, 5, 6, 7])
	lamp(v(-61, 4, -300), SODIUM, 2.0, 12.0)
	for k in 6:
		bx(L, v(-61 + (k % 2 - 0.5) * 9.0, 4.5, -290 - k * 4.0), v(0.1, 0.3, 0.6), neon(SODIUM, 3.0), Vector3.ZERO, false)
	gapr("Train Tunnel", 600, v(-61, 3, -312.5), v(9, 5, 1.0))
	lamp(v(-55, 10, -215), SODIUM, 3.0, 22.0)
	lamp(v(-55, 10, -270), Color(0.5, 0.7, 1.0), 3.0, 22.0)


## Parkeergarage van 4 lagen: tussen de vloeren door, en de hellingen omhoog.
func _parking_deck() -> void:
	var c := v(60, 0, -285)
	var pw := 34.0
	var pd := 30.0
	var fl_h := 4.0
	for lvl in 4:
		var y := lvl * fl_h
		if lvl > 0:
			# Vloer met een groot gat (vide) voor verticale lijnen
			holey_slab(c.x - pw * 0.5, c.x + pw * 0.5, c.z + pd * 0.5, c.z - pd * 0.5, y, 4.0, 0.06 if lvl < 3 else 0.2,
				mat(CONCRETE), y - fl_h, [], Rect2(c.x - 4, c.z - 4, 8, 8))
		# Kolommen
		for ix in 4:
			for iz in 4:
				var px := c.x - pw * 0.5 + 2 + ix * (pw - 4) / 3.0
				var pz := c.z - pd * 0.5 + 2 + iz * (pd - 4) / 3.0
				if absf(px - c.x) < 5 and absf(pz - c.z) < 5:
					continue
				bx(L, v(px, y + fl_h * 0.5, pz), v(0.7, fl_h, 0.7), mat(CONCRETE_D))
		# Lage borstwering met neon
		bx(L, v(c.x, y + 0.5 + (0.2 if lvl > 0 else 0.0), c.z + pd * 0.5), v(pw, 0.9, 0.25), mat(CONCRETE_D))
		bx(L, v(c.x, y + 1.0, c.z + pd * 0.5 + 0.14), v(pw, 0.06, 0.02), neon(pick([BLUE, ORANGE, YELLOW]), 2.0), Vector3.ZERO, false)
		lamp(v(c.x, y + fl_h - 0.6, c.z), pick([Color(0.6, 0.8, 1.0), SODIUM]), 2.0, 14.0)
		gapr("Level %d Scrape" % (lvl + 1), 250 + lvl * 100, v(c.x, y + fl_h * 0.5 + 0.2, c.z + pd * 0.5), v(pw - 2, fl_h - 1.0, 1.0))
	# Dakvloer
	holey_slab(c.x - pw * 0.5, c.x + pw * 0.5, c.z + pd * 0.5, c.z - pd * 0.5, 4 * fl_h, 4.0, 0.25, mat(CONCRETE), 3 * fl_h,
		[], Rect2(c.x - 4, c.z - 4, 8, 8))
	gapr("Parking Drop", 700, v(c.x, 2 * fl_h, c.z), v(7, 1, 7), v(-90, 0, 0), true)
	# Paar wrakken in de garage
	car(v(c.x - 10, 0, c.z + 6), v(0, 90, 0), pick(CAR_COLORS), true, false)
	car(v(c.x + 8, fl_h + 0.2, c.z - 8), v(0, 15, 0), pick(CAR_COLORS), false, false)
	letters(L, v(c.x - 7, 4 * fl_h + 2.0, c.z + pd * 0.5), "PARK", 1.2, YELLOW)
	# Paal op het dak (Barber Pole / Orbit)
	L.add_pole(v(c.x + 12, 4 * fl_h + 0.2, c.z + 10) * s, 8.0 * s, 0.35 * s)


func _south_lights() -> void:
	for p in [v(-8, 0, -200), v(8, 0, -240), v(-8, 0, -280), v(8, 0, -315), v(-88, 0, -230), v(88, 0, -250)]:
		var g := sub(L, p)
		part(g, "cyl", v(0, 4, 0), v(0.25, 8, 0), mat(STEEL))
		bx(g, v(1.5 * signf(-p.x + 0.01), 7.75, 0), v(0.6, 0.12, 0.35), neon(SODIUM, 3.0), Vector3.ZERO, false)
		lamp(p + v(1.5 * signf(-p.x + 0.01), 7.0, 0), SODIUM, 3.2, 20.0)
	# Een paal bij de brug voor Barber Pole / Orbit
	L.add_pole(v(14, 0, -18) * s, 10.0 * s, 0.4 * s)


# =================================================================== torens

func _water_tower() -> void:
	var p := v(-75, 0, -10)
	var leg := mat(RUST, 0.8)
	for c in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
		bx(L, p + v(c.x, 8, c.y), v(0.5, 16, 0.5), leg)
	for k in 3:
		for side in [-1.0, 1.0]:
			bx(L, p + v(0, 3 + k * 5, side * 3), v(6.4, 0.25, 0.25), leg, v(0, 0, 35 if k % 2 else -35), false)
			bx(L, p + v(side * 3, 3 + k * 5, 0), v(0.25, 0.25, 6.4), leg, v(35 if k % 2 else -35, 0, 0), false)
	part(L, "cyl", p + v(0, 19.5, 0), v(9, 7, 0), mat(Color(0.5, 0.55, 0.6), 0.6))
	part(L, "cone", p + v(0, 24, 0), v(9.4, 2.2, 0), mat(Color(0.4, 0.42, 0.45)))
	letters(L, p + v(0, 19, 4.6), "SMASH", 0.4, GREEN, Vector3.ZERO, [])
	gapr("Water Tower Legs", 300, p + v(0, 6, 0), v(5.2, 8.0, 1.0), Vector3.ZERO, true)
	gapr("Water Tower Legs", 300, p + v(0, 6, 0), v(5.2, 8.0, 1.0), v(0, 90, 0), true)


func _pylon() -> void:
	var p := v(75, 0, -10)
	var steel := mat(STEEL, 0.4)
	var h := 32.0
	for k in 8:
		var y0 := k * h / 8.0
		var w := lerpf(7.0, 1.5, float(k) / 8.0)
		var w1 := lerpf(7.0, 1.5, float(k + 1) / 8.0)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var a := p + v(c.x * w * 0.5, y0, c.y * w * 0.5)
			var b := p + v(c.x * w1 * 0.5, y0 + h / 8.0, c.y * w1 * 0.5)
			_beam(a, b, 0.3, steel, true)
		_beam(p + v(-w * 0.5, y0, -w * 0.5), p + v(w1 * 0.5, y0 + h / 8.0, -w1 * 0.5), 0.15, steel, false)
		_beam(p + v(w * 0.5, y0, w * 0.5), p + v(-w1 * 0.5, y0 + h / 8.0, w * 0.5), 0.15, steel, false)
	# Dwarsarmen + kabels
	for k in 2:
		var ay := h * (0.7 + k * 0.18)
		bx(L, p + v(0, ay, 0), v(14 - k * 4, 0.5, 0.5), steel)
		for side in [-1.0, 1.0]:
			var tip := p + v(side * (7 - k * 2), ay - 1.0, 0)
			_beam(tip, tip + v(0, 0, -95), 0.08, mat(BLACK), false)
	# Geknapte kabel die vonken spuwt
	var snap := p + v(-5, h * 0.88 - 1.0, 0)
	_beam(snap, v(64, 0.3, -6), 0.08, mat(BLACK), false)
	particles(v(64, 0.6, -6), v(0.2, 0.2, 0.2), 80, 0.7, v(0, -8, 0), Vector2(3.0, 6.0), [Color(0.6, 0.8, 1.0), WHITE, YELLOW], 0.06, 70.0)
	var flick := grp(v(64, 1.0, -6), Vector3.ZERO, {"mode": "pulse", "speed": 23.0, "amount": 0.8}, false)
	part(flick, "sphere", Vector3.ZERO, v(0.8, 0.8, 0), neon(Color(0.6, 0.8, 1.0), 6.0), Vector3.ZERO, false)
	light(v(64, 1.5, -6), Color(0.5, 0.7, 1.0), 4.0, 14.0)
	gapr("Pylon Threader", 400, p + v(0, 5, 0), v(4.5, 6, 1.0), v(0, 90, 0), true)


func _beam(a: Vector3, b: Vector3, t: float, m: Material, collide: bool) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.01:
		return
	var mid := (a + b) * 0.5
	var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
	var n := Node3D.new()
	n.transform = Transform3D(basis, mid * s)
	L.add_child(n)
	part(n, "box", Vector3.ZERO, v(t, t, ln), m, Vector3.ZERO, collide)


func _oil_tank() -> void:
	var p := v(-75, 0, -165)
	part(L, "cyl", p + v(0, 5, 0), v(16, 10, 0), mat(Color(0.35, 0.33, 0.3), 0.8))
	part(L, "cyl", p + v(0, 10.1, 0), v(16.4, 0.3, 0), mat(Color(0.1, 0.08, 0.07)))
	for k in 5:
		fire(p + v(rng.randf_range(-5, 5), 10.5, rng.randf_range(-5, 5)), 2.2)
	particles(p + v(0, 16, 0), v(5, 1, 5), 160, 6.0, v(0.6, 1.0, 0), Vector2(1.0, 2.5),
		[Color(0.1, 0.08, 0.08), Color(0.14, 0.1, 0.08), Color(0.3, 0.12, 0.05)], 1.8, 25.0)
	light(p + v(0, 14, 0), ORANGE, 6.0, 45.0)
	part(L, "cyl", p + v(14, 3.5, 4), v(7, 7, 0), mat(Color(0.3, 0.3, 0.3), 0.8))
	gapr("Through The Fire", 600, p + v(0, 13.5, 0), v(10, 4, 1.0), v(90, 0, 0), true, true)


# =================================================================== lucht

func _blimp() -> void:
	# Zeppelin met neon-reclame die een groot rondje vliegt
	var pivot := grp(v(0, 0, -80), Vector3.ZERO, {"mode": "spin", "speed": 0.05}, false)
	var body := sub(pivot, v(70, 48, 0), v(0, 0, 0))
	part(body, "sphere", Vector3.ZERO, v(9, 26, 0), mat(Color(0.65, 0.66, 0.7), 0.5), v(90, 0, 0), false)
	part(body, "box", v(0, -5.0, 0), v(2.2, 1.6, 6.0), mat(Color(0.2, 0.2, 0.25)), Vector3.ZERO, false)
	for k in 4:
		part(body, "box", v(0, 0, 11), v(0.3, 5.0, 3.5), mat(Color(0.5, 0.15, 0.15)), v(0, 0, k * 45.0), false)
	letters(body, v(4.6, -0.6, 0), "BANDO", 0.55, YELLOW, v(0, 90, 0))
	letters(body, v(-4.6, -0.6, 0), "BANDO", 0.55, PINK, v(0, -90, 0))
	var l := OmniLight3D.new()
	l.position = v(0, -6.5, 0) * s
	l.light_color = YELLOW
	l.light_energy = 3.0
	l.omni_range = 18.0 * s
	body.add_child(l)


func _searchlights() -> void:
	for data in [[v(0, 0, -178), 0.25], [v(-88, 0, -60), -0.2], [v(88, 0, -130), 0.32]]:
		var p: Vector3 = data[0]
		part(L, "cyl", p + v(0, 0.8, 0), v(2.0, 1.6, 0), mat(STEEL))
		var spin := grp(p + v(0, 1.8, 0), Vector3.ZERO, {"mode": "spin", "speed": float(data[1])}, false)
		var tilt := sub(spin, Vector3.ZERO, v(-60, 0, 0))
		part(tilt, "cone", v(0, 40, 0), v(9, 80, 0), glass(Color(0.8, 0.85, 1.0), 0.06), v(180, 0, 0), false)
		part(tilt, "cyl", Vector3.ZERO, v(1.4, 0.8, 0), neon(WHITE, 4.0), Vector3.ZERO, false)


func _rings() -> void:
	# Gouden ringen als voorstel voor een vloeiende lijn door de map.
	var route := [
		[v(0, 3.5, -12), v(90, 0, 0)],
		[v(0, 4.5, -30), v(90, 0, 0)],
		[v(-45, 4.5, -48), v(90, 0, 0)],
		[v(-57.5, 6.0, -75), v(90, 0, 0)],
		[v(-57.5, 17.0, -82.5), v(0, 0, 0)],
		[v(-55, 53.0, -110), v(0, 0, 0)],
		[v(-30, 40.0, -150), v(0, 0, 0)],
		[v(5.5, 3.0, -147.5), v(90, 90, 0)],
		[v(42, 7.5, -140), v(90, 90, 0)],
		[v(55, 15.5, -82.5), v(0, 0, 0)],
		[v(55, 3.0, -50), v(90, 0, 0)],
		[v(22.5, 11.0, -30), v(90, 90, 0)],
	]
	var gold := neon(Color(1.0, 0.8, 0.2), 2.5)
	for r in route:
		var pos: Vector3 = r[0]
		var rot: Vector3 = r[1]
		part(L, "torus", pos, v(3.4, 0, 0.18), gold, rot, false)
		# Ring-as: torus ligt plat (as = Y); gap-as = lokale Z → zelfde draaiing, maar dan
		# vliegrichting langs de as van de ring.
		var b := Basis.from_euler(rot * (PI / 180.0))
		var axis := b * Vector3.UP
		var yaw := rad_to_deg(atan2(-axis.x, -axis.z))
		var pitch := rad_to_deg(asin(clampf(axis.y, -1, 1)))
		gapr("Gold Ring", 150, pos, v(2.6, 2.6, 0.8), v(pitch, yaw, 0), true)


func _birds() -> void:
	# De grote zwerm: honderden spreeuwen als één golvende wolk, hoog boven alles.
	murmuration = Murmuration.new()
	murmuration.count = 320
	murmuration.area_center = v(0, 0, -140) * s
	murmuration.area_size = Vector2(55, 120) * s
	murmuration.altitude = 64.0 * s
	murmuration.cloud_size = Vector3(18, 6, 13) * s
	murmuration.bird_size = 0.9 * s
	murmuration.speed = 9.0 * s
	L.add_child(murmuration)
	var specs := [
		{kind = "crow", center = v(-55, 0, -114), radius = Vector2(24, 22), height = Vector2(44, 56), speed = 6.0, count = 12},
		{kind = "gull", center = v(55, 0, -82), radius = Vector2(28, 24), height = Vector2(16, 24), speed = 5.0, count = 10},
		{kind = "starling", center = v(0, 0, -80), radius = Vector2(62, 70), height = Vector2(18, 24), speed = 7.5, count = 16},
		{kind = "gull", center = v(-30, 0, -150), radius = Vector2(18, 18), height = Vector2(40, 46), speed = 4.5, count = 6},
	]
	for sp in specs:
		var f := BirdFlock.new()
		f.kind = sp.kind
		f.center = sp.center * s
		f.radius = sp.radius * s
		f.height = sp.height * s
		f.speed = sp.speed * s
		f.count = sp.count
		f.bird_size = 0.7 * s
		L.add_child(f)
		flocks.append(f)
	# Duiven op de brugleuning: vliegen op als je langskomt
	var pig := BirdFlock.new()
	pig.kind = "pigeon"
	pig.center = v(0, 0, -30) * s
	pig.radius = Vector2(30, 18) * s
	pig.height = Vector2(14, 19) * s
	pig.speed = 5.5 * s
	pig.count = 18
	pig.bird_size = 0.6 * s
	pig.perched = true
	pig.startle_radius = 6.0 * s
	for k in 18:
		var x := -85.0 + k * 9.5
		if absf(x - (-7.5)) < 8 or absf(x - 22.5) < 8:
			x += 16.0
		pig.perch_points.append(v(x, 10.2, -25.9) * s)
	L.add_child(pig)
	flocks.append(pig)
	# Duiven op de fabrieksdakrand
	var pig2 := BirdFlock.new()
	pig2.kind = "pigeon"
	pig2.center = v(-55, 0, -75) * s
	pig2.radius = Vector2(20, 16) * s
	pig2.height = Vector2(18, 24) * s
	pig2.speed = 5.0 * s
	pig2.count = 12
	pig2.bird_size = 0.6 * s
	pig2.perched = true
	pig2.startle_radius = 6.0 * s
	for k in 12:
		pig2.perch_points.append(v(-78 + k * 4.0, 14.45, -55.2) * s)
	L.add_child(pig2)
	flocks.append(pig2)


func _scatter() -> void:
	# Vaten (sommige branden), pallets, betonblokken, graffiti-muurtjes
	for k in 24:
		var p := v(rng.randf_range(-88, 88), 0, rng.randf_range(-178, 0))
		if _busy(p):
			continue
		match k % 4:
			0:
				part(L, "cyl", p + v(0, 0.6, 0), v(0.9, 1.2, 0), mat(pick([RUST, Color(0.15, 0.3, 0.5), Color(0.5, 0.45, 0.1)])))
				if rng.randf() < 0.5:
					fire(p + v(0, 1.3, 0), 0.5)
			1:
				for lvl in rng.randi_range(1, 4):
					bx(L, p + v(0, 0.08 + lvl * 0.16, 0), v(1.2, 0.14, 1.0), mat(Color(0.4, 0.3, 0.18)), v(0, rng.randf_range(-15, 15), 0))
			2:
				bx(L, p + v(0, 0.5, 0), v(3.0, 1.0, 0.8), mat(CONCRETE), v(0, rng.randf_range(0, 180), 0))
			3:
				var wall := sub(L, p, v(0, rng.randf_range(0, 180), 0))
				bx(wall, v(0, 1.5, 0), v(6.0, 3.0, 0.4), mat(CONCRETE_D))
				bx(wall, v(0, 1.5, 0.21), v(5.6, 2.6, 0.02), psy(1.2, 0.4), Vector3.ZERO, false)
	# Een paar losse wrakken op het terrein
	for k in 6:
		var p := v(rng.randf_range(-85, 85), 0, rng.randf_range(-175, -5))
		if _busy(p):
			continue
		car(p, v(rng.randf_range(-10, 10), rng.randf_range(0, 360), 0 if rng.randf() < 0.7 else 180), pick(CAR_COLORS), true)


## Ligt dit punt in een gebouw of op een andere grote plek?
func _busy(p: Vector3) -> bool:
	var zones := [Rect2(-84, -99, 58, 48), Rect2(21, -114, 68, 78), Rect2(-12, -170, 40, 48), Rect2(33, -168, 45, 46),
		Rect2(-46, -166, 32, 32), Rect2(-84, -178, 20, 26), Rect2(-12, -102, 36, 46), Rect2(-95, -36, 190, 12),
		Rect2(-80, -126, 50, 24), Rect2(-6, 2, 12, 10), Rect2(-82, -18, 14, 16), Rect2(68, -18, 14, 16)]
	for r: Rect2 in zones:
		if p.x > r.position.x and p.x < r.position.x + r.size.x and p.z > r.position.y and p.z < r.position.y + r.size.y:
			return true
	return false


## Mee vliegen met vogels: 0..1 (hoe dichtbij in dezelfde richting).
func murmuration_factor(pos: Vector3, vel: Vector3) -> float:
	return murmuration.buddy_factor(pos, vel) if murmuration != null else 0.0


func bird_factor(pos: Vector3, vel: Vector3) -> float:
	var best := 0.0
	for f in flocks:
		best = maxf(best, f.buddy_factor(pos, vel, 3.0 * s))
	return best


# =================================================================== bouwkraan, graffiti, billboard

## Torenkraan: holle vakwerkmast (duik er van boven in), een draaiende giek met een
## slingerende container aan de kabel. Pas op: de giek draait echt rond en botst.
func _tower_crane(p: Vector3) -> void:
	var yel := mat(Color(1.0, 0.72, 0.1), 0.5)
	var mh := 44.0
	var mw := 2.4
	# Vakwerkmast: 4 hoekstijlen + kruisverbanden
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			bx(L, p + v(cx * mw * 0.5, mh * 0.5, cz * mw * 0.5), v(0.25, mh, 0.25), yel)
	var y := 1.0
	var k := 0
	while y < mh:
		for side in 4:
			var a := side * PI * 0.5
			var off := v(cos(a), 0, sin(a)) * mw * 0.5
			var along := v(-sin(a), 0, cos(a))
			_beam(p + off - along * mw * 0.5 + v(0, y, 0), p + off + along * mw * 0.5 + v(0, y + 2.4, 0), 0.12, yel, false)
		y += 2.4
		k += 1
	gapr("Crane Mast Dive", 1200, p + v(0, mh * 0.5, 0), v(mw - 0.6, 6, mw - 0.6), v(-90, 0, 0), false, true)
	# Cabine + draaiende giek
	var top := grp(p + v(0, mh, 0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 0.12})
	bx(top, v(0, 0.6, 0), v(3.2, 1.2, 3.2), yel)
	bx(top, v(1.8, 0.2, 1.0), v(1.6, 1.8, 1.6), mat(Color(0.25, 0.3, 0.35)))
	bx(top, v(2.62, 0.4, 1.0), v(0.04, 1.0, 1.2), neon(Color(1.0, 0.85, 0.5), 1.5), Vector3.ZERO, false)
	bx(top, v(0, 1.6, -16), v(1.4, 1.2, 34), yel)  # giek
	bx(top, v(0, 1.6, 8), v(1.4, 1.2, 12), yel)  # contragiek
	bx(top, v(0, 0.6, 12), v(2.6, 2.4, 3.0), mat(CONCRETE))  # contragewicht
	part(top, "cone", v(0, 5.5, 0), v(1.2, 7, 0), yel, Vector3.ZERO, false)
	for e: float in [-1.0, 1.0]:
		bx(top, v(0, 0.6 + 3.5, e * 9 - 4), v(0.05, 0.05, 20), mat(STEEL), v(e * 20, 0, 0), false)
	part(top, "sphere", v(0, 2.4, -32.5), v(0.6, 0.6, 0), neon(RED, 6.0), Vector3.ZERO, false)
	part(top, "sphere", v(0, 7.0, 0), v(0.5, 0.5, 0), neon(RED, 6.0), Vector3.ZERO, false)
	# Kabel + container hangen aan de giek (slingeren mee)
	var hook := AnimatableBody3D.new()
	hook.set_script(MOVER)
	hook.set("mode", "swing")
	hook.set("axis", Vector3.RIGHT)
	hook.set("amount", 0.18)
	hook.set("speed", 0.9)
	hook.position = v(0, 1.0, -24) * s
	top.add_child(hook)
	bx(hook, v(0, -9, 0), v(0.06, 18, 0.06), mat(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	bx(hook, v(0, -19.5, 0), v(2.5, 2.6, 6.0), mat(Color(0.15, 0.45, 0.6)))
	bx(hook, v(1.27, -19.5, 0), v(0.02, 1.4, 4.0), neon(PINK, 1.2), Vector3.ZERO, false)
	# Fundering en wat bouwmateriaal
	bx(L, p + v(0, 0.4, 0), v(6, 0.8, 6), mat(CONCRETE))
	for k2 in 6:
		bx(L, p + v(5 + (k2 % 3) * 0.7, 0.2 + (k2 / 3) * 0.4, 4), v(0.5, 0.4, 5), mat(RUST))
	lamp(p + v(0, mh + 2, 0), Color(1.0, 0.3, 0.2), 2.0, 20.0)
	L.add_pole(p * s + v(0, 1, 0) * s, 40.0 * s, 1.5 * s)


## Graffiti-park: losse muren vol neon-graffiti met gaten erin (slalom van gat naar gat).
func _graffiti_park(c: Vector3) -> void:
	var wall := mat(Color(0.45, 0.45, 0.48), 0.9)
	var cols := [PINK, BLUE, YELLOW, GREEN, PURPLE, ORANGE]
	for k in 5:
		var z := c.z + 10 - k * 6.5
		var x := c.x + (k % 2) * 8.0 - 4.0
		var hx := x + (5.0 if k % 2 == 0 else -5.0)
		var ww := 18.0
		var wh := 6.0
		# Muur met een gat van 3 x 2.4
		var hw := 3.0
		var hh := 2.4
		var hy := 2.6
		var left := (x - ww * 0.5)
		var right := (x + ww * 0.5)
		bx(L, v((left + hx - hw * 0.5) * 0.5, wh * 0.5, z), v(hx - hw * 0.5 - left, wh, 0.4), wall)
		bx(L, v((right + hx + hw * 0.5) * 0.5, wh * 0.5, z), v(right - hx - hw * 0.5, wh, 0.4), wall)
		bx(L, v(hx, (hy - hh * 0.5) * 0.5, z), v(hw, hy - hh * 0.5, 0.4), wall)
		bx(L, v(hx, (wh + hy + hh * 0.5) * 0.5, z), v(hw, wh - hy - hh * 0.5, 0.4), wall)
		# Graffiti op beide kanten
		for side: float in [-1.0, 1.0]:
			for g in 6:
				var gx := rng.randf_range(left + 1, right - 1)
				if absf(gx - hx) < hw:
					continue
				bx(L, v(gx, rng.randf_range(1.0, 4.5), z + side * 0.21), v(rng.randf_range(1.0, 3.0), rng.randf_range(0.6, 2.0), 0.02), neon(pick(cols), 1.1), v(0, 0, rng.randf_range(-12, 12)), false)
		_frame_hole(v(hx, hy, z), hw, hh, cols[k % cols.size()])
		gapr("Graffiti Hole", 250, v(hx, hy, z), v(hw - 0.3, hh - 0.3, 1.0), Vector3.ZERO, true)
	letters(L, c + v(0, 7.5, 12), "BANDO", 0.5, PINK)
	lamp(c + v(0, 6, 0), PURPLE, 2.0, 20.0)
	lamp(c + v(0, 6, -20), BLUE, 2.0, 20.0)


func _frame_hole(c: Vector3, w: float, h: float, col: Color) -> void:
	var m := neon(col, 2.5)
	bx(L, c + v(0, h * 0.5, 0.22), v(w, 0.08, 0.04), m, Vector3.ZERO, false)
	bx(L, c + v(0, -h * 0.5, 0.22), v(w, 0.08, 0.04), m, Vector3.ZERO, false)
	bx(L, c + v(-w * 0.5, 0, 0.22), v(0.08, h, 0.04), m, Vector3.ZERO, false)
	bx(L, c + v(w * 0.5, 0, 0.22), v(0.08, h, 0.04), m, Vector3.ZERO, false)


## Groot neon-reclamebord op poten: vlieg eronder door of tussen bord en steiger.
func _billboard(p: Vector3) -> void:
	var bw := 26.0
	var bh := 10.0
	var leg := 14.0
	for e: float in [-1.0, 1.0]:
		bx(L, p + v(e * bw * 0.35, leg * 0.5, 0), v(0.6, leg, 0.6), mat(STEEL))
		bx(L, p + v(e * bw * 0.35, leg * 0.5, -2.5), v(0.4, leg, 0.4), mat(STEEL))
		_beam(p + v(e * bw * 0.35, 1, 0), p + v(e * bw * 0.35, leg - 1, -2.5), 0.2, mat(STEEL), false)
	bx(L, p + v(0, leg + bh * 0.5, -0.3), v(bw, bh, 0.4), mat(Color(0.08, 0.08, 0.1)))
	# Reclame: neon-blokken + tekst
	bx(L, p + v(0, leg + bh * 0.5, -0.05), v(bw - 1, bh - 1, 0.05), neon(Color(0.15, 0.05, 0.25), 1.0), Vector3.ZERO, false)
	letters(L, p + v(0, leg + bh * 0.55, 0.1), "SEND IT", 0.7, YELLOW)
	letters(L, p + v(0, leg + 1.6, 0.1), "FPV", 0.45, BLUE)
	part(L, "torus", p + v(-9, leg + bh * 0.5, 0.15), v(5, 0, 0.4), neon(PINK, 2.5), v(90, 0, 0), false)
	# Loopbrug met lampen eronder (licht op het bord)
	bx(L, p + v(0, leg - 0.2, 1.2), v(bw, 0.15, 1.4), mat(STEEL))
	for k in 5:
		bx(L, p + v(-bw * 0.4 + k * bw * 0.2, leg + 0.2, 1.6), v(0.5, 0.3, 0.4), neon(Color(1.0, 0.95, 0.85), 3.0), Vector3.ZERO, false)
	lamp(p + v(0, leg + bh * 0.5, 5), Color(0.9, 0.6, 1.0), 3.0, 22.0)
	gapr("Under The Billboard", 300, p + v(0, leg * 0.5, -1.2), v(bw * 0.7 - 1.0, leg - 2.0, 3.0), Vector3.ZERO, true)
	gapr("Billboard Slot", 800, p + v(0, leg + bh * 0.5, -1.5), v(1.4, bh - 1, 1.0), v(0, 90, 0), true, true)


func _fire_barrels() -> void:
	for p: Vector3 in [v(-30, 0, -195), v(8, 0, -240), v(-28, 0, -290), v(15, 0, -280), v(-5, 0, -175), v(25, 0, -200)]:
		part(L, "cyl", p + v(0, 0.55, 0), v(0.8, 1.1, 0), mat(RUST))
		fire(p + v(0, 1.15, 0), 1.2)
		lamp(p + v(0, 2.0, 0), Color(1.0, 0.55, 0.2), 2.4, 10.0)
