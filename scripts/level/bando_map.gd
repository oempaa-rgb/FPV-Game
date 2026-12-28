class_name BandoMap
extends SickObstacles
## Open "bando"-map: een verlaten fabrieksterrein om vrij rond te vliegen (FPV-freestyle).
##
## Het hart is een echte oude fabriek: de machinehal (hoog middenschip met glazen zadeldak,
## zijbeuken met sheddaken, rijen stalen ramen, kapotte muren, twee rolbrugkranen, tussenvloer
## en trappenhuis), een dichte bandbrug over de weg naar de zandfabriek (betonskelet van vier
## lagen met ingestorte hoek, liftschacht en zandbunkers op het dak), drie silo's op poten
## (één opengescheurd), een jakobsladder (emmerlift) met open bandbrug, zandbergen met een
## stortband, een pijpenbrug, een portaalkraan boven het spoor en een torenkraan.
## Daaromheen: schoorstenen, koeltoren, ingestorte brug, containers, spoor, kantoortoren,
## parkeergarage, graffitipark en vogels om mee te vliegen.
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
	_containers()
	_water_tower()
	_pylon()
	_oil_tank()
	_searchlights()
	_rings()
	_office_tower()
	_rail_yard()
	_parking_deck()
	_south_lights()
	_tower_crane(v(-12, 0, -212))
	_goliath_crane(v(-56, 0, -196))
	_graffiti_park(v(-12, 0, -262))
	_billboard(v(2, 0, -308))
	_fire_barrels()
	_birds()
	_scatter()
	flush_decor()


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
	var spots := [v(-8, 0, 0), v(8, 0, -14), v(-8, 0, -48), v(-16, 0, -62), v(-8, 0, -105), v(8, 0, -125),
		v(-25, 0, -40), v(25, 0, -45), v(-90, 0, -40), v(90, 0, -60), v(-15, 0, -170), v(30, 0, -125),
		v(-90, 0, -130), v(88, 0, -170), v(-16, 0, -90), v(14, 0, -100)]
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


# =================================================================== oude fabriek: bouwhulpjes
#
# Statische fabrieksdelen gaan via fsolid()/fdec(): de botsvormen komen samen in een paar
# StaticBody's en alle decor met hetzelfde materiaal wordt één mesh. Zo blijven duizenden
# stenen, roeden, kettingschakels en puinbrokken goedkoop (weinig draw calls / bodies).

const BRICKS := [Color(0.34, 0.16, 0.12), Color(0.29, 0.14, 0.11), Color(0.38, 0.2, 0.15), Color(0.31, 0.19, 0.16)]
const CONCRETES := [Color(0.31, 0.31, 0.32), Color(0.26, 0.26, 0.27), Color(0.35, 0.34, 0.32)]
const SAND := Color(0.62, 0.5, 0.32)
const PAINT_G := Color(0.2, 0.33, 0.29)
const CRANE_Y := Color(0.86, 0.62, 0.12)
const SHEET := Color(0.27, 0.29, 0.29)
const SPRAY := [Color(1.0, 0.3, 0.6), Color(0.2, 0.85, 0.8), Color(1.0, 0.8, 0.15), Color(0.5, 0.3, 1.0),
	Color(0.3, 0.9, 0.35), Color(1.0, 0.45, 0.1), Color(0.95, 0.95, 0.95)]

var _fab_batches: Dictionary = {}
var _fab_bodies: Array[StaticBody3D] = []
var _fab_body: StaticBody3D


## Transform van g ten opzichte van het level (g moet ergens onder L hangen).
func _fab_xf(g: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = g
	while n != null and n != L:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _fab_mesh(kind: String, size: Vector3) -> PrimitiveMesh:
	var sz := size * s
	match kind:
		"cyl", "cone":
			var cm := CylinderMesh.new()
			cm.bottom_radius = sz.x * 0.5
			cm.top_radius = 0.0 if kind == "cone" else sz.x * 0.5
			cm.height = sz.y
			cm.radial_segments = 10
			cm.rings = 1
			return cm
		"sphere":
			var sm := SphereMesh.new()
			sm.radius = sz.x * 0.5
			sm.height = sz.y
			sm.radial_segments = 10
			sm.rings = 5
			return sm
		"torus":
			var tm := TorusMesh.new()
			tm.outer_radius = sz.x * 0.5
			tm.inner_radius = maxf(sz.x * 0.5 - sz.z, 0.001)
			tm.rings = 14
			tm.ring_segments = 5
			return tm
	var bm := BoxMesh.new()
	bm.size = sz
	return bm


## Nieuwe gezamenlijke body voor een gebouw (wordt pas bij flush_decor() in de boom gehangen).
func _fab_new_body() -> void:
	_fab_body = StaticBody3D.new()
	_fab_bodies.append(_fab_body)


## Decor zonder botsing. Maten zoals part(): box = afmetingen, cyl/cone/sphere: x = diameter,
## y = hoogte, torus: x = buitendiameter, z = dikte.
func fdec(g: Node3D, kind: String, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var st: SurfaceTool = _fab_batches.get(m)
	if st == null:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_fab_batches[m] = st
	st.append_from(_fab_mesh(kind, size), 0, _fab_xf(g) * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos * s))


## Vast onderdeel: botsvorm in de gezamenlijke body + samengevoegde mesh.
func fsolid(g: Node3D, kind: String, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> void:
	fdec(g, kind, pos, size, m, rot)
	if _fab_body == null:
		_fab_new_body()
	var sz := size * s
	var shape: Shape3D
	match kind:
		"box":
			var b := BoxShape3D.new()
			b.size = sz
			shape = b
		"cyl":
			var c := CylinderShape3D.new()
			c.radius = sz.x * 0.5
			c.height = sz.y
			shape = c
		"sphere":
			var sp := SphereShape3D.new()
			sp.radius = sz.x * 0.5
			shape = sp
		"torus":
			shape = _fab_mesh(kind, size).create_trimesh_shape()
		_:
			shape = _fab_mesh(kind, size).create_convex_shape()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = _fab_xf(g) * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos * s)
	_fab_body.add_child(cs)


## Alle opgespaarde decor-meshes en bodies in het level hangen. Aan het eind van build_map().
func flush_decor() -> void:
	for m: Material in _fab_batches:
		var st: SurfaceTool = _fab_batches[m]
		var mesh := st.commit()
		mesh.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if m is ShaderMaterial or (m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.add_child(mi)
	_fab_batches.clear()
	for b in _fab_bodies:
		L.add_child(b)
	_fab_bodies.clear()
	_fab_body = null


## Euler-hoeken (graden) die lokale +Z langs de richting a → b leggen.
func _fab_along(a: Vector3, b: Vector3) -> Vector3:
	var d := (b - a).normalized()
	return v(-rad_to_deg(asin(clampf(d.y, -1.0, 1.0))), rad_to_deg(atan2(d.x, d.z)), 0)


## Balk (vierkant profiel t) van a naar b, in level-coördinaten.
func _fab_beam(a: Vector3, b: Vector3, t: float, m: Material, collide: bool, kind: String = "box") -> void:
	var ln := (b - a).length()
	if ln < 0.01:
		return
	var e := _fab_along(a, b)
	var size := v(t, t, ln)
	var rot := e
	if kind == "cyl":
		# Cilinder-as = lokale Y: eerst 90° kantelen zodat hij langs Z ligt
		size = v(t, ln, 0)
		var bs := Basis.from_euler(e * (PI / 180.0)) * Basis.from_euler(v(PI * 0.5, 0, 0))
		rot = bs.get_euler() * (180.0 / PI)
	if collide:
		fsolid(L, kind, (a + b) * 0.5, size, m, rot)
	else:
		fdec(L, kind, (a + b) * 0.5, size, m, rot)


## Haal de stukken `cuts` ([[y0, y1], ...]) uit het interval [a, b].
func _fab_cut(a: float, b: float, cuts: Array) -> Array:
	var segs: Array = [[a, b]]
	for c: Array in cuts:
		var out: Array = []
		for sg: Array in segs:
			var s0: float = sg[0]
			var s1: float = sg[1]
			if float(c[1]) <= s0 or float(c[0]) >= s1:
				out.append(sg)
				continue
			if float(c[0]) > s0 + 0.05:
				out.append([s0, float(c[0])])
			if float(c[1]) < s1 - 0.05:
				out.append([float(c[1]), s1])
		segs = out
	return segs


## Graffiti-vlek zonder tekst: donkere ondergrond met een paar schuine kleurvlakken.
func _fab_graffiti(g: Node3D, c: Vector3, w: float, h: float) -> void:
	if w < 0.8 or h < 0.5:
		return
	var zs := 1.0 if c.z >= 0.0 else -1.0
	fdec(g, "box", c, v(w, h, 0.02), mat(Color(0.07, 0.06, 0.08), 0.9), v(0, 0, rng.randf_range(-4, 4)))
	for k in rng.randi_range(2, 4):
		fdec(g, "box", c + v(rng.randf_range(-0.28, 0.28) * w, rng.randf_range(-0.22, 0.22) * h, zs * 0.012 * (k + 1)),
			v(w * rng.randf_range(0.25, 0.55), h * rng.randf_range(0.3, 0.7), 0.02), mat(pick(SPRAY), 0.75),
			v(0, 0, rng.randf_range(-28, 28)))
	if rng.randf() < 0.5:
		# Een paar druppels / tags
		for k in 3:
			fdec(g, "box", c + v(rng.randf_range(-0.45, 0.45) * w, -h * 0.5 - 0.15, zs * 0.03), v(0.05, rng.randf_range(0.2, 0.5), 0.02), mat(pick(SPRAY), 0.75))


## Stalen fabrieksraam (lokaal in g, midden c). state: 0 heel, 1 half kapot (alleen het kruis
## staat nog → vier kleine gaatjes), 2 helemaal weg (open), 3 dichtgetimmerd.
func _fab_window(g: Node3D, c: Vector3, w: float, h: float, state: int) -> void:
	var frame := mat(Color(0.1, 0.11, 0.11), 0.6)
	var pane := glass(Color(0.38, 0.5, 0.46), 0.3)
	fdec(g, "box", c + v(0, h * 0.5, 0), v(w, 0.12, 0.16), frame)
	fdec(g, "box", c - v(0, h * 0.5, 0), v(w, 0.16, 0.22), frame)
	fdec(g, "box", c + v(w * 0.5, 0, 0), v(0.12, h, 0.16), frame)
	fdec(g, "box", c - v(w * 0.5, 0, 0), v(0.12, h, 0.16), frame)
	match state:
		0:
			fsolid(g, "box", c, v(w, h, 0.05), pane)
			for k in 3:
				fdec(g, "box", c + v(-w * 0.5 + (k + 1) * w * 0.25, 0, 0), v(0.06, h, 0.09), frame)
				fdec(g, "box", c + v(0, -h * 0.5 + (k + 1) * h * 0.25, 0), v(w, 0.06, 0.09), frame)
			# Eén ruitje eruit gegooid
			if rng.randf() < 0.5:
				fdec(g, "box", c + v(rng.randi_range(-2, 1) * w * 0.25 + w * 0.125, rng.randi_range(-2, 1) * h * 0.25 + h * 0.125, 0.05),
					v(w * 0.24, h * 0.24, 0.02), mat(Color(0.03, 0.03, 0.04)))
		1:
			fsolid(g, "box", c, v(0.14, h, 0.14), frame)
			fsolid(g, "box", c, v(w, 0.14, 0.14), frame)
			var q := v((rng.randi_range(0, 1) - 0.5) * w * 0.5, (rng.randi_range(0, 1) - 0.5) * h * 0.5, 0)
			fsolid(g, "box", c + q, v(w * 0.5, h * 0.5, 0.05), pane)
			fdec(g, "box", c - q + v(0, -h * 0.15, 0), v(w * 0.22, h * 0.12, 0.03), pane, v(0, 0, rng.randf_range(-40, 40)))
		2:
			fdec(g, "box", c + v(-w * 0.32, -h * 0.4, 0), v(w * 0.3, 0.45, 0.03), pane, v(0, 0, rng.randf_range(-35, 35)))
			fdec(g, "box", c + v(w * 0.35, h * 0.38, 0), v(w * 0.22, 0.35, 0.03), pane, v(0, 0, rng.randf_range(-35, 35)))
			if rng.randf() < 0.5:
				fdec(g, "box", c + v(rng.randf_range(-0.3, 0.3) * w, h * 0.1, 0.05), v(0.08, h * 0.75, 0.08), frame, v(0, 0, rng.randf_range(-35, 35)))
		3:
			var wood := mat(Color(0.33, 0.25, 0.16), 0.9)
			fsolid(g, "box", c, v(w, h, 0.08), mat(Color(0.25, 0.19, 0.12), 0.9))
			for k in 4:
				fdec(g, "box", c + v(0, -h * 0.38 + k * h * 0.25, 0.06), v(w * 1.05, h * 0.2, 0.06), wood, v(0, 0, rng.randf_range(-6, 6)))


## Fabrieksmuur van p0 naar p1 (p0.y = voet), dikte t. rows: [[y, hoogte], ...] raamrijen.
## holes: [[cel0, cel1, y0, y1, gap_naam, strak], ...]: uitgebroken gaten (of strakke deuren als
## strak = true) over cellen cel0..cel1; de pijlers ertussen verdwijnen mee. Open ramen
## tellen soms als gap `gap_name`.
func fab_wall(p0: Vector3, p1: Vector3, h: float, rows: Array, cell: float, win_w: float, cols: Array,
		broken_p: float, holes: Array = [], gap_name: String = "Broken Window", t: float = 0.6) -> Node3D:
	var d := p1 - p0
	var length := Vector2(d.x, d.z).length()
	var yaw := rad_to_deg(atan2(-d.z, d.x))
	var g := sub(L, p0, v(0, yaw, 0))
	var wb := Basis.from_euler(v(0, deg_to_rad(yaw), 0))
	var n := maxi(1, int(round(length / cell)))
	var cw := length / n
	var pw := clampf(cw - win_w, 0.4, cw)
	var cuts: Array = []
	for hl: Array in holes:
		cuts.append([int(hl[0]) * cw + pw * 0.5, (int(hl[1]) + 1) * cw - pw * 0.5, float(hl[2]), float(hl[3])])
	# Pijlers op de celgrenzen (de buitenste lopen een halve muurdikte door: dichte hoeken)
	for i in n + 1:
		var ua := i * cw - pw * 0.5
		var ub := i * cw + pw * 0.5
		if i == 0:
			ua = -t * 0.5
		if i == n:
			ub = length + t * 0.5
		_fab_strip(g, ua, ub, 0.0, h, cuts, cols, t)
	# Borstweringen en ramen
	var stain := mat(Color(0.1, 0.09, 0.08), 0.95)
	for i in n:
		var ua := i * cw + pw * 0.5
		var ub := (i + 1) * cw - pw * 0.5
		var y := 0.0
		for r: Array in rows:
			_fab_strip(g, ua, ub, y, float(r[0]), cuts, cols, t)
			y = float(r[0]) + float(r[1])
		_fab_strip(g, ua, ub, y, h, cuts, cols, t)
		for r: Array in rows:
			var ry: float = r[0]
			var rh: float = r[1]
			var u := (i + 0.5) * cw
			var inhole := false
			for c: Array in cuts:
				if u > float(c[0]) and u < float(c[1]) and ry + rh > float(c[2]) and ry < float(c[3]):
					inhole = true
			if inhole:
				continue
			var st := 0
			var roll := rng.randf()
			if roll < broken_p * 0.5:
				st = 2
			elif roll < broken_p:
				st = 1
			elif roll < broken_p + 0.07:
				st = 3
			_fab_window(g, v(u, ry + rh * 0.5, 0), ub - ua, rh, st)
			if st == 2 and gap_name != "" and rng.randf() < 0.5:
				gapr(gap_name, 250, p0 + wb * v(u, ry + rh * 0.5, 0), v(ub - ua - 0.5, rh - 0.5, 1.2), v(0, yaw, 0), true)
			# Roest-/waterstrepen onder het raam
			if rng.randf() < 0.45 and ry > 1.0:
				var zs: float = t * 0.5 + 0.02 if rng.randf() < 0.5 else -t * 0.5 - 0.02
				fdec(g, "box", v(u + rng.randf_range(-0.3, 0.3) * (ub - ua), ry - 0.9, zs), v(rng.randf_range(0.3, 0.9), 1.8, 0.02), stain)
	# Gaten: rafelige randen, wapening, puin, gap
	for k in holes.size():
		var hl: Array = holes[k]
		var c: Array = cuts[k]
		var u0 := maxf(float(c[0]), 0.0)
		var u1 := minf(float(c[1]), length)
		var y0 := maxf(float(c[2]), 0.0)
		var y1 := minf(float(c[3]), h)
		var nm: String = hl[4] if hl.size() > 4 else ""
		var clean: bool = hl.size() > 5 and bool(hl[5])
		if nm != "":
			gapr(nm, 400, p0 + wb * v((u0 + u1) * 0.5, (y0 + y1) * 0.5, 0), v(u1 - u0 - 0.8, y1 - y0 - 0.8, 1.6), v(0, yaw, 0), true)
		if clean:
			if y1 < h - 0.3:
				fsolid(g, "box", v((u0 + u1) * 0.5, y1 + 0.2, 0), v(u1 - u0 + 0.4, 0.4, t + 0.08), mat(STEEL.darkened(0.3), 0.5))
			continue
		var m := mat(pick(cols), 0.95)
		for j in int((u1 - u0) * 1.4):
			var u := rng.randf_range(u0, u1)
			if y1 < h - 0.3:
				fdec(g, "box", v(u, y1 - rng.randf_range(0.0, 0.5), 0), v(rng.randf_range(0.4, 1.1), rng.randf_range(0.3, 0.9), t * 0.9), m, v(0, 0, rng.randf_range(-35, 35)))
			if y0 > 0.3:
				fdec(g, "box", v(u, y0 + rng.randf_range(0.0, 0.4), 0), v(rng.randf_range(0.4, 1.1), rng.randf_range(0.3, 0.8), t * 0.9), m, v(0, 0, rng.randf_range(-35, 35)))
		for j in int((y1 - y0) * 1.0):
			var y := rng.randf_range(y0, y1)
			if u0 > 0.5:
				fdec(g, "box", v(u0 + rng.randf_range(0.0, 0.4), y, 0), v(rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.7), t * 0.9), m, v(0, 0, rng.randf_range(-30, 30)))
			if u1 < length - 0.5:
				fdec(g, "box", v(u1 - rng.randf_range(0.0, 0.4), y, 0), v(rng.randf_range(0.4, 0.9), rng.randf_range(0.3, 0.7), t * 0.9), m, v(0, 0, rng.randf_range(-30, 30)))
		if y1 < h - 0.3:
			for j in 4:
				fdec(g, "cyl", v(rng.randf_range(u0, u1), y1 - 0.5, 0), v(0.06, rng.randf_range(0.8, 1.8), 0), mat(RUST), v(rng.randf_range(-30, 30), 0, rng.randf_range(-35, 35)))
		if p0.y < 0.5:
			for j in int((u1 - u0) * 1.6):
				var side := -1.0 if rng.randf() < 0.5 else 1.0
				var sz := v(rng.randf_range(0.5, 1.4), rng.randf_range(0.3, 0.8), rng.randf_range(0.4, 1.0))
				var pp := v(rng.randf_range(u0 - 0.5, u1 + 0.5), sz.y * 0.35 + (0.3 if j % 4 == 0 else 0.0), side * rng.randf_range(0.6, 3.2))
				var rr := v(rng.randf_range(-20, 20), rng.randf_range(0, 90), rng.randf_range(-20, 20))
				if j % 3 == 0:
					fsolid(g, "box", pp, sz, m, rr)
				else:
					fdec(g, "box", pp, sz, m, rr)
	return g


func _fab_strip(g: Node3D, ua: float, ub: float, y0: float, y1: float, cuts: Array, cols: Array, t: float) -> void:
	if ub - ua < 0.02 or y1 - y0 < 0.02:
		return
	var yc: Array = []
	for c: Array in cuts:
		if float(c[0]) < ub - 0.05 and float(c[1]) > ua + 0.05:
			yc.append([float(c[2]), float(c[3])])
	for sg: Array in _fab_cut(y0, y1, yc):
		var a: float = sg[0]
		var b: float = sg[1]
		if b - a < 0.05:
			continue
		fsolid(g, "box", v((ua + ub) * 0.5, (a + b) * 0.5, 0), v(ub - ua, b - a, t), mat(pick(cols), 0.95))
		if a < 0.5 and b > 2.0 and ub - ua > 1.2 and rng.randf() < 0.35:
			var zs: float = t * 0.5 + 0.02 if rng.randf() < 0.5 else -t * 0.5 - 0.02
			_fab_graffiti(g, v((ua + ub) * 0.5, minf(b - 1.0, 1.4), zs), minf(ub - ua - 0.2, 4.0), minf(b - a - 0.4, 2.0))


## Vloer/dak uit tegels met gaten (botsing via fsolid). Gat = gap + afgebroken stuk eronder.
## forced: tegels die altijd open zijn (schachten: geen puin, geen gap). skips: Rect2's (x, z)
## waar geen vloer komt.
func _fab_slab(x0: float, x1: float, z0: float, z1: float, y: float, tile: float, hole_p: float, cols: Array,
		floor_y: float, forced: Array = [], skips: Array = [], gap_name: String = "Between Floors", pts: int = 300) -> Array:
	var holes: Array = []
	var nx := int(round((x1 - x0) / tile))
	var nz := int(round((z0 - z1) / tile))
	for i in nx:
		for j in nz:
			var c := v(x0 + (i + 0.5) * tile, y, z0 - (j + 0.5) * tile)
			var skip := false
			for r: Rect2 in skips:
				if r.has_point(Vector2(c.x, c.z)):
					skip = true
			if skip:
				continue
			var shaft := false
			for f: Vector2 in forced:
				if absf(f.x - c.x) < tile * 0.6 and absf(f.y - c.z) < tile * 0.6:
					shaft = true
			if shaft:
				continue
			var m := mat(pick(cols), 0.9)
			if rng.randf() < hole_p:
				holes.append(c)
				if gap_name != "":
					gapr(gap_name, pts, c, v(tile - 1.2, tile - 1.2, 1.0), v(90, 0, 0), true)
				if rng.randf() < 0.65:
					fsolid(L, "box", v(c.x + rng.randf_range(-1, 1), floor_y + 0.45, c.z + rng.randf_range(-1, 1)), v(tile * 0.75, 0.3, tile * 0.6),
						m, v(rng.randf_range(-22, 22), rng.randf_range(0, 90), rng.randf_range(-22, 22)))
				for k in 3:
					fdec(L, "box", c + v(rng.randf_range(-0.4, 0.4) * tile, -0.1, (0.46 if k % 2 == 0 else -0.46) * tile), v(tile * rng.randf_range(0.2, 0.45), 0.25, 0.5), m, v(rng.randf_range(-25, 25), 0, 0))
					fdec(L, "cyl", c + v(rng.randf_range(-0.45, 0.45) * tile, -0.5, (0.45 if k % 2 == 1 else -0.45) * tile), v(0.05, rng.randf_range(0.6, 1.4), 0), mat(RUST), v(rng.randf_range(-35, 35), 0, rng.randf_range(-35, 35)))
			else:
				fsolid(L, "box", c, v(tile, 0.4, tile), m)
				if rng.randf() < 0.12:
					fdec(L, "box", c + v(rng.randf_range(-2, 2), 0.21, rng.randf_range(-2, 2)), v(rng.randf_range(1, 3), 0.02, rng.randf_range(0.6, 2)), mat(Color(0.14, 0.13, 0.12)), v(0, rng.randf_range(0, 90), 0))
	return holes


## Vakwerkspant van (xa, y) naar (xb, y) op diepte z, met zadeldak-vorm (nok = y + rise).
func _fab_truss(xa: float, xb: float, y: float, rise: float, z: float, m: Material) -> void:
	var xm := (xa + xb) * 0.5
	_fab_beam(v(xa, y, z), v(xb, y, z), 0.35, m, true)
	_fab_beam(v(xa, y, z), v(xm, y + rise, z), 0.35, m, true)
	_fab_beam(v(xm, y + rise, z), v(xb, y, z), 0.35, m, true)
	var n := 8
	for k in range(1, n):
		var x := lerpf(xa, xb, float(k) / n)
		var top := y + rise * (1.0 - absf(x - xm) / (xm - xa))
		_fab_beam(v(x, y, z), v(x, top - 0.15, z), 0.14, m, false)
		var x2 := lerpf(xa, xb, float(k + (1 if k < n / 2 else -1)) / n)
		var top2 := y + rise * (1.0 - absf(x2 - xm) / (xm - xa))
		_fab_beam(v(x, y, z), v(x2, top2 - 0.15, z), 0.12, m, false)


## Hangende ketting met haak (ketting zelf is een dunne botsbare staaf).
func _fab_chain(top: Vector3, length: float) -> void:
	var steel := mat(Color(0.22, 0.2, 0.19), 0.5)
	var link := 0.3
	var n := int(length / link)
	for k in n:
		fdec(L, "torus", top - v(0, k * link + link * 0.5, 0), v(0.4, 0, 0.08), steel, v(90, 90 if k % 2 else 0, 0))
	fsolid(L, "cyl", top - v(0, length * 0.5, 0), v(0.16, length, 0), steel)
	fdec(L, "torus", top - v(0, length + 0.35, 0), v(0.8, 0, 0.16), mat(CRANE_Y.darkened(0.3), 0.6), v(90, 0, 0))
	fdec(L, "box", top - v(0, length + 0.05, 0), v(0.3, 0.35, 0.2), mat(CRANE_Y.darkened(0.3), 0.6))


## Puinhoop (deels botsbaar).
func _fab_rubble(c: Vector3, r: float, n: int, cols: Array) -> void:
	for k in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var hgt := (1.0 - d / r) * r * 0.45
		var sz := v(rng.randf_range(0.4, 1.4), rng.randf_range(0.3, 0.9), rng.randf_range(0.4, 1.2))
		var p := c + v(cos(a) * d, hgt * rng.randf_range(0.3, 1.0) + sz.y * 0.3, sin(a) * d)
		var rr := v(rng.randf_range(-30, 30), rng.randf_range(0, 180), rng.randf_range(-30, 30))
		if k % 4 == 0:
			fsolid(L, "box", p, sz, mat(pick(cols), 0.95), rr)
		else:
			fdec(L, "box", p, sz, mat(pick(cols), 0.95), rr)
	if r > 1.5:
		fsolid(L, "cone", c + v(0, r * 0.2, 0), v(r * 1.7, r * 0.4, 0), mat(cols[0], 0.95))


func _fab_puddle(p: Vector3, d: float) -> void:
	var key := "fab_puddle"
	if not _mats.has(key):
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.02, 0.02, 0.03)
		pm.metallic = 1.0
		pm.roughness = 0.04
		_mats[key] = pm
	fdec(L, "cyl", p + v(0, 0.03, 0), v(d, 0.02, 0), _mats[key])


## Onkruid / kleine struikjes.
func _fab_weeds(c: Vector3, r: float, n: int) -> void:
	for k in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var sz := rng.randf_range(0.4, 1.2)
		fdec(L, "sphere", c + v(cos(a) * d, sz * 0.25, sin(a) * d), v(sz, sz * 0.6, 0), mat(pick([Color(0.13, 0.24, 0.1), Color(0.18, 0.28, 0.1), Color(0.1, 0.19, 0.09)]), 0.95))


## Trappenhuis (kern van 12 × 12, hoek o = (xmin, 0, zmax), loopt naar +x en -z).
## Bordessen aan de korte kanten, steektrappen links en rechts, open trapgat in het midden
## (duik van boven tot de grond). Noord- en oostmuur over de volle hoogte; west/zuid pas
## vanaf outer_h (daaronder staan de gevels van de hal).
func _fab_stair_core(o: Vector3, fl_h: float, n: int, top: float, outer_h: float, holes_n: Array, holes_e: Array) -> void:
	var g := sub(L, o)
	var conc := mat(CONCRETES[1], 0.9)
	var step_m := mat(CONCRETES[2], 0.9)
	var rail := mat(Color(0.5, 0.15, 0.1), 0.6)
	var hf := fl_h * 0.5
	var ang := rad_to_deg(atan2(hf, 6.0))
	var fl := sqrt(36.0 + hf * hf)
	for k in n + 1:
		if k > 0:
			fsolid(g, "box", v(6, k * fl_h, -1.5), v(12, 0.3, 3), conc)
		if k < n:
			fsolid(g, "box", v(6, k * fl_h + hf, -10.5), v(12, 0.3, 3), conc)
			# West: noord-bordes omhoog naar zuid-bordes; oost: weer terug
			fsolid(g, "box", v(2, k * fl_h + hf * 0.5, -6), v(4, 0.3, fl), conc, v(ang, 0, 0))
			fsolid(g, "box", v(10, k * fl_h + hf * 1.5, -6), v(4, 0.3, fl), conc, v(-ang, 0, 0))
			for st in 12:
				var f := (st + 0.5) / 12.0
				fdec(g, "box", v(2, k * fl_h + hf * f + 0.16, -3.0 - 6.0 * f), v(3.9, 0.12, 0.25), step_m)
				fdec(g, "box", v(10, k * fl_h + hf * (1.0 + f) + 0.16, -9.0 + 6.0 * f), v(3.9, 0.12, 0.25), step_m)
			# Leuningen langs het trapgat (soms weg)
			if rng.randf() < 0.75:
				_fab_beam(v(o.x + 4, k * fl_h + 1.0, o.z - 3), v(o.x + 4, k * fl_h + hf + 1.0, o.z - 9), 0.07, rail, false)
			if rng.randf() < 0.75:
				_fab_beam(v(o.x + 8, k * fl_h + hf + 1.0, o.z - 9), v(o.x + 8, k * fl_h + fl_h + 1.0, o.z - 3), 0.07, rail, false)
	fab_wall(o, o + v(12, 0, 0), top, [], 6.0, 4.0, CONCRETES, 0.0, holes_n, "")
	fab_wall(o + v(12, 0, 0), o + v(12, 0, -12), top, [], 6.0, 4.0, CONCRETES, 0.0, holes_e, "")
	var rows := [[1.5, 2.2]] if top - outer_h > 4.5 else []
	fab_wall(o + v(0, outer_h, -12), o + v(0, outer_h, 0), top - outer_h, rows, 6.0, 4.0, CONCRETES, 0.6)
	fab_wall(o + v(12, outer_h, -12), o + v(0, outer_h, -12), top - outer_h, rows, 6.0, 4.0, CONCRETES, 0.6)
	gapr("Stair Core Drop", 900, o + v(6, top - 0.6, -6), v(3.2, 5.0, 1.0), v(90, 0, 0), false, true)
	for k in 3:
		_fab_graffiti(g, v(6 + (k - 1) * 3.5, 1.5 + k * fl_h, -0.33), 2.6, 1.6)
	lamp(o + v(6, top * 0.5, -6), Color(0.6, 0.75, 1.0), 1.6, top * 0.6)


## Transportbandbrug van a naar b (vloer bij a/b). enclosed: dichte galerij met ramen
## (sommige zijvlakken weg = zijdelings in/uit), anders open vakwerk met half dak.
func _fab_gallery(a: Vector3, b: Vector3, w: float, hgt: float, enclosed: bool, gap_name: String, pts: int = 600) -> void:
	var e := _fab_along(a, b)
	var g := sub(L, a, e)
	var ln := (b - a).length()
	var steel := mat(Color(0.33, 0.29, 0.25), 0.7)
	var sheet := [mat(SHEET, 0.8), mat(SHEET.darkened(0.2), 0.8), mat(RUST, 0.85)]
	var pane := glass(Color(0.4, 0.5, 0.48), 0.3)
	fsolid(g, "box", v(0, 0, ln * 0.5), v(w, 0.25, ln), steel)
	# Band met rollen
	fdec(g, "box", v(-w * 0.18, 0.45, ln * 0.5), v(w * 0.45, 0.08, ln), mat(Color(0.07, 0.07, 0.07), 0.9))
	var seg := 3.0
	var nseg := maxi(1, int(ln / seg))
	var sl := ln / nseg
	for k in nseg:
		var zc := (k + 0.5) * sl
		fdec(g, "cyl", v(-w * 0.18, 0.35, zc), v(0.18, w * 0.5, 0), steel, v(0, 0, 90))
		for side in [-1.0, 1.0]:
			fsolid(g, "box", v(side * w * 0.5, hgt * 0.5, k * sl), v(0.16, hgt, 0.16), steel)
			if enclosed:
				var r := rng.randf()
				if r < 0.22:
					continue  # zijvlak weg
				fsolid(g, "box", v(side * w * 0.5, 0.6, zc), v(0.08, 1.0, sl), pick(sheet))
				fsolid(g, "box", v(side * w * 0.5, hgt - 0.35, zc), v(0.08, 0.7, sl), pick(sheet))
				if r < 0.55:
					fsolid(g, "box", v(side * w * 0.5, (1.1 + hgt - 0.7) * 0.5, zc), v(0.04, hgt - 1.8, sl - 0.2), pane)
				else:
					fdec(g, "box", v(side * w * 0.5, 1.4, zc - sl * 0.3), v(0.04, 0.5, sl * 0.3), pane, v(0, 0, rng.randf_range(-20, 20)))
			else:
				fdec(g, "box", v(side * w * 0.5, hgt * 0.5, zc), v(0.1, 0.1, sqrt(sl * sl + hgt * hgt)), steel, v(rad_to_deg(atan2(hgt, sl)) * (1 if k % 2 else -1), 0, 0))
				fdec(g, "box", v(side * w * 0.5, 1.0, zc), v(0.06, 0.06, sl), steel)
		# Dak: dicht, of een gat
		if rng.randf() < (0.85 if enclosed else 0.5):
			fsolid(g, "box", v(0, hgt, zc), v(w + 0.3, 0.12, sl), pick(sheet))
		else:
			fdec(g, "box", v(rng.randf_range(-0.3, 0.3) * w, hgt, zc - sl * 0.3), v(w * 0.4, 0.06, sl * 0.3), pick(sheet), v(0, 0, rng.randf_range(-25, 25)))
	for side in [-1.0, 1.0]:
		fsolid(g, "box", v(side * w * 0.5, hgt, ln * 0.5), v(0.2, 0.2, ln), steel)
		fsolid(g, "box", v(side * w * 0.5, hgt * 0.5, ln), v(0.16, hgt, 0.16), steel)
	if gap_name != "":
		var mid := a + Basis.from_euler(e * (PI / 180.0)) * v(0, hgt * 0.5, ln * 0.5)
		gapr(gap_name, pts, mid, v(w - 0.8, hgt - 0.8, ln - 2.0), e, true)


## Vakwerk-bok onder een bandbrug: vier staanders, regels en kruizen.
func _fab_trestle(p: Vector3, top: float, w: float, d: float) -> void:
	var m := mat(Color(0.33, 0.29, 0.25), 0.7)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			fsolid(L, "box", p + v(cx * w * 0.5, top * 0.5, cz * d * 0.5), v(0.32, top, 0.32), m)
	var y := 3.5
	var prev := 0.0
	while y < top - 0.3:
		for side in 4:
			var a := v(-w * 0.5, 0, -d * 0.5)
			var b := v(w * 0.5, 0, -d * 0.5)
			match side:
				1:
					a = v(w * 0.5, 0, -d * 0.5)
					b = v(w * 0.5, 0, d * 0.5)
				2:
					a = v(w * 0.5, 0, d * 0.5)
					b = v(-w * 0.5, 0, d * 0.5)
				3:
					a = v(-w * 0.5, 0, d * 0.5)
					b = v(-w * 0.5, 0, -d * 0.5)
			_fab_beam(p + a + v(0, y, 0), p + b + v(0, y, 0), 0.16, m, true)
			_fab_beam(p + a + v(0, prev, 0), p + b + v(0, y, 0), 0.1, m, false)
		prev = y
		y += 3.5
	fsolid(L, "box", p + v(0, top - 0.2, 0), v(w + 0.5, 0.4, d + 0.5), m)


# =================================================================== oude fabriek: machinehal

## Het hele fabrieksterrein: machinehal, bandbrug, zandfabriek, silo's, jakobsladder,
## stortbelt met zandbergen, pijpenbrug.
func _factory() -> void:
	_fab_new_body()
	_machine_hall()
	_fab_new_body()
	_hall_crossing()
	_fab_new_body()
	_sand_plant()
	_fab_new_body()
	_silos()
	_bucket_elevator(v(84, 0, -150), 46.0)
	_fab_new_body()
	_sand_yard()
	_pipe_rack()


## Machinehal: hoog middenschip (glazen zadeldak, twee rolbrugkranen) met lage zijbeuken
## (sheddaken). West: tussenvloer + trappenhuis, oost: ovens en de bandbrug naar buiten.
## Gevels vol stalen raamroeden: heel, half kapot (kleine gaatjes) of helemaal weg.
func _machine_hall() -> void:
	var x0 := -86.0
	var x1 := -24.0
	var xa := -68.0
	var xb := -42.0
	var xm := -55.0
	var z0 := -48.0
	var z1 := -102.0
	var ha := 11.0
	var hn := 21.0
	var rise := 4.5
	var rows := [[1.4, 3.6], [6.0, 3.8]]
	var steel := mat(STEEL.darkened(0.15), 0.55)
	# --- gevels
	fab_wall(v(x0, 0, z0), v(x0, 0, z1), ha, rows, 6.0, 4.2, BRICKS, 0.55, [[3, 4, 0.0, 8.2, "Blown Wall", false]])
	fab_wall(v(x1, 0, z1), v(x1, 0, z0), ha, rows, 6.0, 4.2, BRICKS, 0.5,
		[[4, 4, 7.0, 10.9, "", true], [7, 7, -1.0, 6.4, "Side Door", true], [8, 9, 4.2, 12.0, "", false]])
	fab_wall(v(x0, 0, z0), v(xa, 0, z0), ha, rows, 6.0, 4.2, BRICKS, 0.5, [[1, 1, -1.0, 8.0, "Factory Entrance", true]])
	fab_wall(v(xb, 0, z0), v(x1, 0, z0), ha, rows, 6.0, 4.2, BRICKS, 0.5, [[1, 3, 4.2, 12.0, "Blown Wall", false]])
	fab_wall(v(x1, 0, z1), v(xb, 0, z1), ha, rows, 6.0, 4.2, BRICKS, 0.5)
	fab_wall(v(xa, 0, z1), v(x0, 0, z1), ha, rows, 6.0, 4.2, BRICKS, 0.45)
	# Middenschip voor- en achtergevel (hoog), met grote bovenramen
	var nrows := [[1.4, 3.6], [6.0, 3.8], [12.0, 7.0]]
	fab_wall(v(xa, 0, z0), v(xb, 0, z0), hn, nrows, 5.2, 3.8, BRICKS, 0.6, [[2, 2, -1.0, 8.6, "", true]])
	fab_wall(v(xb, 0, z1), v(xa, 0, z1), hn, [[12.0, 7.0]], 5.2, 3.8, BRICKS, 0.6)
	for zz: float in [z0, z1]:
		_fab_gable(xa, xb, hn, rise, zz, zz == z0)
	# Half dichte roldeur in de voorgevel (limbo eronder door)
	var shutter := mat(Color(0.36, 0.31, 0.22), 0.6)
	fsolid(L, "box", v(xm, 6.0, z0), v(3.8, 5.2, 0.18), shutter)
	for k in 8:
		fdec(L, "box", v(xm, 3.6 + k * 0.65, z0 + 0.12), v(3.8, 0.06, 0.05), mat(RUST))
	gapr("Shutter Limbo", 350, v(xm, 1.6, z0), v(3.0, 2.6, 1.2), Vector3.ZERO, true)
	# Lichtstraat-muren (bovenlichten) boven de zijbeuken: vanaf het sheddak het schip in
	fab_wall(v(xa, ha, z0), v(xa, ha, z1), hn - ha, [[3.0, 5.2]], 6.0, 4.4, BRICKS, 0.7, [[6, 6, 0.0, 10.0, "", false]], "Clerestory")
	fab_wall(v(xb, ha, z1), v(xb, ha, z0), hn - ha, [[3.0, 5.2]], 6.0, 4.4, BRICKS, 0.7, [[2, 2, 2.0, 10.0, "", false]], "Clerestory")
	# --- kolommen, kraanbaan, dakbalken
	for k in range(1, 9):
		var z := z0 - k * 6.0
		for x: float in [xa, xb]:
			fsolid(L, "box", v(x, ha * 0.5, z), v(0.8, ha, 0.8), steel)
			fdec(L, "box", v(x, ha * 0.5, z), v(1.1, ha, 0.12), steel)
			fsolid(L, "box", v(x + (0.8 if x == xa else -0.8), 9.6, z), v(1.0, 0.6, 0.8), steel)
	for x: float in [xa + 0.8, xb - 0.8]:
		fsolid(L, "box", v(x, 10.1, (z0 + z1) * 0.5), v(0.6, 0.6, z0 - z1), mat(RUST.darkened(0.2), 0.6))
	for x: float in [xa, xb]:
		fsolid(L, "box", v(x, ha - 0.25, (z0 + z1) * 0.5), v(0.8, 0.5, z0 - z1), mat(CONCRETES[1], 0.9))
	# --- daken
	var core := Rect2(-86, -102, 12, 12)
	_fab_sawtooth(x0, xa, z0, z1, ha, 2.6, 0.18, 0.5, [core])
	_fab_sawtooth(xb, x1, z0, z1, ha, 2.6, 0.2, 0.55, [])
	_fab_nave_roof(xa, xb, z0, z1, hn, rise, [6])
	# --- hal-vloer (oud beton met vlekken)
	fdec(L, "box", v((x0 + x1) * 0.5, 0.015, (z0 + z1) * 0.5), v(x1 - x0, 0.03, z0 - z1), mat(Color(0.2, 0.2, 0.21), 0.95))
	for k in 30:
		fdec(L, "box", v(rng.randf_range(x0 + 2, x1 - 2), 0.035, rng.randf_range(z1 + 2, z0 - 2)), v(rng.randf_range(1, 5), 0.01, rng.randf_range(0.5, 4)),
			mat(pick([Color(0.13, 0.12, 0.12), Color(0.24, 0.22, 0.2), Color(0.16, 0.12, 0.09)]), 0.95), v(0, rng.randf_range(0, 180), 0))
	# --- west: tussenvloer met gaten (tussen de verdiepingen door) + trappenhuis
	_fab_slab(x0, xa, z0, z1, 5.5, 6.0, 0.22, CONCRETES, 0.0, [], [core], "Between Floors")
	for x: float in [-80.0, -74.0]:
		for k in range(1, 7):
			fsolid(L, "box", v(x, 2.65, z0 - k * 6.0), v(0.5, 5.3, 0.5), mat(CONCRETES[0], 0.9))
	for k in 9:
		if rng.randf() < 0.7:
			_fab_beam(v(xa + 0.3, 6.5, z0 - k * 6.0 - 0.3), v(xa + 0.3, 6.5, z0 - k * 6.0 - 5.7), 0.06, mat(Color(0.75, 0.6, 0.1), 0.6), false)
	_fab_stair_core(v(-86, 0, -90), 5.5, 3, 20.0, ha,
		[[1, 1, -1.0, 3.2, "Stair Door", true], [0, 0, 5.5, 8.4, "", true], [1, 1, 9.5, 15.5, "", false]],
		[[0, 0, -1.0, 3.0, "", true], [1, 1, 2.75, 5.7, "", true], [0, 0, 8.5, 14.5, "Stair Breach", false], [1, 1, 13.75, 16.6, "", true]])
	# Draaibanken onder de tussenvloer (een paar weggehaald of omgevallen)
	var green := mat(PAINT_G, 0.6)
	for x: float in [-83.0, -77.0]:
		for k in 6:
			var z := -54.0 - k * 6.0
			var r := rng.randf()
			if r < 0.2:
				fdec(L, "box", v(x, 0.05, z), v(3.6, 0.08, 1.3), mat(Color(0.12, 0.12, 0.12)))
				continue
			var tilt := v(0, rng.randf_range(-6, 6), 0) if r > 0.35 else v(0, 20, 80)
			var g := sub(L, v(x, 0, z), tilt)
			fsolid(g, "box", v(0, 0.55, 0), v(1.2, 1.1, 3.6), green)
			fsolid(g, "box", v(0, 1.35, 1.3), v(1.0, 0.7, 0.9), green)
			fdec(g, "cyl", v(0, 1.3, -0.2), v(0.25, 2.4, 0), steel, v(90, 0, 0))
			fdec(g, "box", v(0.62, 0.9, 1.3), v(0.04, 0.3, 0.5), mat(Color(0.75, 0.7, 0.5)))
	# --- schip: rolbrugkranen
	_hall_cranes(xa, xb, z0)
	# Vliegwiel (door de kwadranten tussen de spaken)
	var fw := v(-62, 5.0, -76)
	fsolid(L, "torus", fw, v(9.0, 0, 0.6), steel, v(90, 0, 0))
	for k in 2:
		fsolid(L, "box", fw, v(7.9, 0.4, 0.4), steel, v(0, 0, 45 + k * 90))
	fsolid(L, "cyl", fw, v(1.2, 1.6, 0), steel, v(90, 0, 0))
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", v(fw.x, 2.4, fw.z + e * 1.2), v(1.6, 4.8, 0.7), green)
	fsolid(L, "box", v(fw.x, 0.35, fw.z), v(9.5, 0.7, 4.0), mat(CONCRETES[1]))
	gapr("Flywheel", 650, fw + v(0, 2.2, 0), v(1.7, 1.7, 1.0), Vector3.ZERO, true)
	gapr("Flywheel", 650, fw + v(0, -2.2, 0), v(1.7, 1.7, 1.0), Vector3.ZERO, true)
	# Hydraulische pers: tussen stempel en tafel door
	var pr := v(-48, 0, -96)
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", pr + v(e * 2.5, 5.0, 0), v(1.1, 10.0, 1.4), green)
	fsolid(L, "box", pr + v(0, 10.0, 0), v(6.6, 2.0, 2.0), green)
	fsolid(L, "box", pr + v(0, 6.0, 0), v(3.9, 1.8, 1.8), mat(PAINT_G.darkened(0.2), 0.6))
	fsolid(L, "box", pr + v(0, 0.8, 0), v(6.0, 1.6, 2.6), mat(PAINT_G.darkened(0.3), 0.6))
	for k in 6:
		fdec(L, "box", pr + v(-2.4 + k * 0.96, 2.0, 1.32), v(0.45, 0.8, 0.02), mat(YELLOW if k % 2 == 0 else BLACK, 0.6))
	gapr("Press Gap", 600, pr + v(0, 3.3, 0), v(3.0, 2.4, 1.4), Vector3.ZERO, true)
	# --- oost: ovens, gietlijn, buizen
	var furn := mat(Color(0.17, 0.15, 0.14), 0.8)
	for k in 2:
		var fp := v(-32, 0, -57 - k * 9.0)
		fsolid(L, "cyl", fp + v(0, 3.2, 0), v(4.4, 6.4, 0), furn)
		fsolid(L, "cone", fp + v(0, 7.4, 0), v(5.0, 2.0, 0), furn)
		fsolid(L, "cyl", fp + v(0, 11.5, 0), v(1.2, 7.0, 0), mat(RUST), Vector3.ZERO)
		fdec(L, "box", fp + v(-2.2, 1.4, 0), v(0.1, 1.6, 1.6), neon(ORANGE, 3.5))
		for r in 3:
			fdec(L, "torus", fp + v(0, 1.0 + r * 2.2, 0), v(4.7, 0, 0.18), mat(RUST.darkened(0.2)))
		fire(fp + v(-2.6, 0.6, 0), 0.8)
	lamp(v(-34, 3.0, -62), ORANGE, 2.6, 16.0)
	# Gietlijn: rollenbaan met vormkasten
	fsolid(L, "box", v(-33, 0.5, -90), v(1.8, 1.0, 20), mat(Color(0.25, 0.22, 0.2)))
	for k in 30:
		fdec(L, "cyl", v(-33, 1.02, -80.5 - k * 0.65), v(0.2, 1.7, 0), steel, v(0, 0, 90))
	for k in 6:
		if rng.randf() < 0.7:
			fsolid(L, "box", v(-33 + rng.randf_range(-0.2, 0.2), 1.5, -82 - k * 3.2), v(1.5, 1.0, 1.8), mat(RUST.darkened(rng.randf_range(0, 0.3))), v(0, rng.randf_range(-8, 8), 0))
	# Buizen langs de oostgevel, één afgebroken die naar beneden hangt (druppelt)
	var pipe := mat(Color(0.3, 0.27, 0.24), 0.6)
	_fab_beam(v(-25, 6.2, -49), v(-25, 6.2, -101), 0.45, pipe, true, "cyl")
	_fab_beam(v(-25, 6.8, -101), v(-25, 6.8, -61), 0.4, pipe, true, "cyl")
	_fab_beam(v(-25, 6.8, -59.5), v(-25, 6.8, -49), 0.4, pipe, true, "cyl")
	_fab_beam(v(-25, 6.8, -61), v(-26.8, 1.2, -63.5), 0.4, pipe, true, "cyl")
	particles(v(-26.8, 1.1, -63.5), v(0.1, 0.05, 0.1), 20, 0.6, v(0, -9, 0), Vector2(0.0, 0.2), [Color(0.5, 0.6, 0.7)], 0.05, 5.0, Vector3.DOWN)
	_fab_puddle(v(-26.6, 0, -63.8), 2.2)
	for k in 8:
		fdec(L, "box", v(-24.6, 8.8, -52 - k * 6.2), v(0.3, 0.25, 0.3), steel)
	# Schakelkasten langs de achtergevel
	for k in 5:
		var cp := v(-40 + k * 1.6, 1.1, -101.4)
		fsolid(L, "box", cp, v(1.4, 2.2, 0.7), mat(Color(0.34, 0.36, 0.33), 0.6))
		fdec(L, "box", cp + v(0, 0.4, 0.36), v(0.9, 0.5, 0.02), mat(Color(0.1, 0.1, 0.1)))
	# --- puin, plassen, onkruid, een boompje onder het ingestorte dak
	for p: Vector3 in [v(-55, 0, -87), v(-49, 0, -84.5), v(-62, 0, -89)]:
		_fab_rubble(p, rng.randf_range(1.8, 3.2), 22, [Color(0.27, 0.28, 0.28), Color(0.33, 0.17, 0.13), Color(0.3, 0.3, 0.3)])
	_fab_weeds(v(-53, 0, -86), 5.0, 30)
	_fab_weeds(v(-80, 0, -70), 3.0, 10)
	_fab_weeds(v(-30, 0, -50), 3.0, 12)
	fsolid(L, "cyl", v(-51.5, 2.4, -88.5), v(0.4, 4.8, 0), mat(Color(0.25, 0.18, 0.12)), v(0, 0, 6))
	for k in 4:
		fdec(L, "sphere", v(-51.2 + rng.randf_range(-1.2, 1.2), 5.0 + rng.randf_range(-0.5, 0.8), -88.5 + rng.randf_range(-1.2, 1.2)), v(2.6, 2.0, 0), mat(Color(0.14, 0.3, 0.12), 0.9))
	for p: Vector3 in [v(-58, 0, -70), v(-50, 0, -66), v(-77, 0, -76), v(-36, 0, -84), v(-56, 0, -90)]:
		_fab_puddle(p, rng.randf_range(1.5, 3.5))
	# Vaten met vuur (het licht van de bando)
	for p: Vector3 in [v(-58, 0, -82), v(-75, 0, -62), v(-46, 0, -54)]:
		fsolid(L, "cyl", p + v(0, 0.55, 0), v(0.8, 1.1, 0), mat(RUST))
		fire(p + v(0, 1.15, 0), 1.0)
		lamp(p + v(0, 2.0, 0), Color(1.0, 0.55, 0.2), 2.2, 11.0)
	# Groot muurschilderij (psychedelisch) op de dichte achterwand van het schip
	fdec(L, "box", v(xm, 5.5, z1 + 0.33), v(20, 8, 0.04), psy(2.0, 0.5))
	for k in 6:
		_fab_graffiti(L, v(rng.randf_range(x0 + 4, x1 - 4), rng.randf_range(1.2, 1.8), z1 + 0.36), rng.randf_range(2, 4), rng.randf_range(1.2, 2))
	lamp(v(xm, 14, -62), Color(0.55, 0.72, 1.0), 2.4, 26.0)
	lamp(v(xm, 6, -94), Color(0.7, 0.8, 1.0), 1.6, 16.0)
	lamp(v(-77, 3.5, -60), SODIUM, 1.6, 12.0)
	lamp(v(-77, 8.5, -75), Color(0.6, 0.75, 1.0), 1.4, 12.0)
	# "BANDO" neon op het dak (één letter kapot)
	letters(L, v(-77, ha + 4.2, z0 + 0.2), "BANDO", 0.6, PINK, Vector3.ZERO, [2])
	fdec(L, "box", v(-77, ha + 3.4, z0 + 0.2), v(12, 0.2, 0.2), mat(STEEL))
	for e: float in [-1.0, 1.0]:
		fdec(L, "box", v(-77 + e * 5.0, ha + 1.6, z0 + 0.2), v(0.15, 3.4, 0.15), mat(STEEL))


## Topgevel boven het schip: verticale stroken tot onder het zadeldak, een paar eruit.
func _fab_gable(xa: float, xb: float, y: float, rise: float, z: float, broken: bool) -> void:
	var n := 13
	var w := (xb - xa) / n
	var xm := (xa + xb) * 0.5
	for k in n:
		var x := xa + (k + 0.5) * w
		var hh := rise * (1.0 - absf(x - xm) / (xm - xa)) - 0.2
		if hh < 0.2:
			continue
		if broken and k in [7, 8]:
			fdec(L, "box", v(x, y + 0.3, z), v(w, 0.6, 0.6), mat(pick(BRICKS), 0.95), v(0, 0, rng.randf_range(-20, 20)))
			continue
		fsolid(L, "box", v(x, y + hh * 0.5, z), v(w + 0.02, hh, 0.6), mat(pick(BRICKS), 0.95))
	if broken:
		gapr("Gable Gap", 450, v(xa + 8 * w, y + 1.8, z), v(w * 2.0 - 0.6, 2.2, 1.2), Vector3.ZERO, true)


## Sheddak (zaagtand) over x0..x1, z0 → z1 (z0 > z1), voet op hoogte y. Elke travee: een
## schuine dichte plaat en een steil glasvlak. Gaten = induiken, hangende platen = obstakels.
func _fab_sawtooth(x0: float, x1: float, z0: float, z1: float, y: float, rise: float, hole_p: float, glass_p: float, skips: Array) -> void:
	var bay := 6.0
	var gl := 1.4
	var nx := maxi(1, int(round((x1 - x0) / 6.0)))
	var tw := (x1 - x0) / nx
	var nz := int(round((z0 - z1) / bay))
	var run := bay - gl
	var sl := sqrt(run * run + rise * rise)
	var a_s := rad_to_deg(atan2(rise, run))
	var gsl := sqrt(gl * gl + rise * rise)
	var a_g := -rad_to_deg(atan2(rise, gl))
	var steel := mat(STEEL.darkened(0.2), 0.5)
	var sheet := [mat(SHEET, 0.8), mat(SHEET.darkened(0.18), 0.8), mat(RUST.darkened(0.1), 0.85)]
	var pane := glass(Color(0.45, 0.55, 0.55), 0.28)
	for j in nz:
		var zf := z0 - j * bay
		for i in nx:
			var xc := x0 + (i + 0.5) * tw
			var skip := false
			for r: Rect2 in skips:
				if r.has_point(Vector2(xc, zf - bay * 0.5)):
					skip = true
			if skip:
				continue
			# Goot (dal), nokbalk en spant
			fsolid(L, "box", v(xc, y, zf), v(tw, 0.4, 0.5), steel)
			fsolid(L, "box", v(xc, y + rise, zf - run), v(tw, 0.3, 0.3), steel)
			fdec(L, "box", v(xc, y - 0.1, zf - bay * 0.5), v(tw, 0.22, 0.22), steel)
			fdec(L, "box", v(xc, y + rise * 0.5 - 0.1, zf - run), v(0.15, rise, 0.15), steel)
			var sc := v(xc, y + rise * 0.5, zf - run * 0.5)
			var r := rng.randf()
			if r < hole_p:
				gapr("Roof Hole", 300, sc - v(0, 0.4, 0), v(tw - 1.2, run - 1.2, 1.0), v(90, 0, 0), true)
				fdec(L, "box", sc + v(rng.randf_range(-0.3, 0.3) * tw, 0.0, run * 0.38), v(tw * 0.4, 0.06, 0.9), sheet[2], v(a_s + rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10)))
				fsolid(L, "box", v(xc + rng.randf_range(-1.5, 1.5), 0.3, sc.z + rng.randf_range(-1.5, 1.5)), v(tw * 0.8, 0.1, sl * 0.7), pick(sheet),
					v(rng.randf_range(-10, 10), rng.randf_range(0, 60), rng.randf_range(-10, 10)))
			elif r < hole_p * 1.45:
				# Plaat hangt nog aan de nok en bungelt de hal in
				var hinge := v(xc, y + rise, zf - run)
				var ang := rng.randf_range(58, 76)
				fsolid(L, "box", hinge + v(0, -sin(deg_to_rad(ang)) * sl * 0.5, cos(deg_to_rad(ang)) * sl * 0.5), v(tw - 0.4, 0.1, sl), pick(sheet), v(ang, 0, rng.randf_range(-6, 6)))
			else:
				fsolid(L, "box", sc, v(tw - 0.05, 0.12, sl), pick(sheet), v(a_s, 0, 0))
				for k in 3:
					fdec(L, "box", sc + v(-tw * 0.3 + k * tw * 0.3, 0.08, 0), v(0.08, 0.06, sl), sheet[1], v(a_s, 0, 0))
			# Glasvlak
			var gc := v(xc, y + rise * 0.5, zf - run - gl * 0.5)
			if rng.randf() < glass_p:
				for k in 2:
					fdec(L, "box", gc + v((k - 0.5) * tw * 0.5, 0, 0), v(0.08, 0.08, gsl), steel, v(a_g, 0, 0))
				fdec(L, "box", gc + v(-tw * 0.35, -rise * 0.3, 0.2), v(tw * 0.2, 0.03, 0.6), pane, v(a_g + 15, 0, 20))
				if rng.randf() < 0.5:
					gapr("Shed Window", 250, gc, v(tw - 1.2, rise - 0.8, 1.0), Vector3.ZERO, true)
			else:
				fsolid(L, "box", gc, v(tw - 0.05, 0.05, gsl), pane, v(a_g, 0, 0))
				for k in 3:
					fdec(L, "box", gc + v(-tw * 0.5 + (k + 1) * tw * 0.25, 0, 0), v(0.06, 0.08, gsl), steel, v(a_g, 0, 0))
	# Achterste goot
	for i in nx:
		fsolid(L, "box", v(x0 + (i + 0.5) * tw, y, z1), v(tw, 0.4, 0.5), steel)


## Zadeldak boven het schip: buitenste platen golfplaat, binnenste glas (kapot = Skylight
## Dive). collapsed: traveeën waar het hele dak naar beneden is gekomen.
func _fab_nave_roof(xa: float, xb: float, z0: float, z1: float, y: float, rise: float, collapsed: Array) -> void:
	var bay := 6.0
	var nz := int(round((z0 - z1) / bay))
	var half := (xb - xa) * 0.5
	var xm := (xa + xb) * 0.5
	var sl := sqrt(half * half + rise * rise)
	var ang := rad_to_deg(atan2(rise, half))
	var tl := sl * 0.5
	var steel := mat(STEEL.darkened(0.2), 0.5)
	var sheet := [mat(SHEET, 0.8), mat(SHEET.darkened(0.18), 0.8), mat(RUST.darkened(0.1), 0.85)]
	var pane := glass(Color(0.5, 0.62, 0.62), 0.25)
	for j in nz:
		var zc := z0 - (j + 0.5) * bay
		if j in collapsed:
			# Ingestort: de hele travee ligt in de hal, grote gap om in/uit te duiken
			gapr("Collapsed Roof", 700, v(xm, y + 0.5, zc), v(xb - xa - 3.0, bay - 1.5, 1.0), v(90, 0, 0), true)
			for k in 4:
				fsolid(L, "box", v(xm + rng.randf_range(-9, 9), 0.6 + k * 0.25, zc + rng.randf_range(-2.5, 2.5)), v(tl * 0.8, 0.12, bay * 0.8), pick(sheet),
					v(rng.randf_range(-18, 18), rng.randf_range(0, 50), rng.randf_range(-18, 18)))
			for k in 8:
				fdec(L, "box", v(xm + rng.randf_range(-10, 10), 0.08, zc + rng.randf_range(-4, 4)), v(rng.randf_range(0.5, 1.5), 0.03, rng.randf_range(0.4, 1.2)), pane, v(0, rng.randf_range(0, 180), 0))
			continue
		for side: float in [-1.0, 1.0]:
			for t in 2:
				var f := (t + 0.5) * 0.5
				var c := v(xm + side * half * (1.0 - f), y + rise * f, zc)
				var rot := v(0, 0, -side * ang)
				if t == 1:
					if rng.randf() < 0.5 or j == 2:
						gapr("Skylight Dive", 500, c - v(0, 0.7, 0), v(tl * 0.75, bay - 1.6, 1.0), v(90, 0, 0), true)
						fdec(L, "box", c, v(0.08, 0.08, bay), steel, rot)
						fdec(L, "box", v(c.x + rng.randf_range(-2, 2), 0.06, c.z + rng.randf_range(-2, 2)), v(tl * 0.4, 0.03, bay * 0.3), pane, v(0, rng.randf_range(0, 90), 0))
						fdec(L, "box", c + v(side * tl * 0.3, -0.05, bay * 0.3), v(tl * 0.3, 0.03, bay * 0.25), pane, rot + v(10, 0, 0))
					else:
						fsolid(L, "box", c, v(tl - 0.05, 0.06, bay - 0.05), pane, rot)
						for k in 3:
							fdec(L, "box", c + v(0, 0.05, -bay * 0.5 + (k + 1) * bay * 0.25), v(tl, 0.07, 0.07), steel, rot)
				else:
					if rng.randf() < 0.15:
						gapr("Roof Hole", 300, c - v(0, 0.6, 0), v(tl * 0.75, bay - 1.6, 1.0), v(90, 0, 0), true)
						fsolid(L, "box", v(c.x + rng.randf_range(-2, 2), 0.3, c.z + rng.randf_range(-2, 2)), v(tl * 0.7, 0.1, bay * 0.7), pick(sheet), v(rng.randf_range(-10, 10), rng.randf_range(0, 40), rng.randf_range(-10, 10)))
					else:
						fsolid(L, "box", c, v(tl - 0.05, 0.12, bay - 0.05), pick(sheet), rot)
						for k in 4:
							fdec(L, "box", c + v(0, 0.08, -bay * 0.4 + k * bay * 0.27), v(tl, 0.06, 0.08), sheet[1], rot)
	# Spanten op de traveegrenzen; die tussen de ingestorte traveeën hangt geknakt omlaag
	for j in range(1, nz):
		var z := z0 - j * bay
		if (j - 1) in collapsed and j in collapsed:
			continue
		if j in collapsed:
			_fab_beam(v(xa, y, z), v(xm - 1.0, y - 6.5, z + 0.8), 0.35, steel, true)
			_fab_beam(v(xb, y, z), v(xm + 2.5, y - 8.0, z - 0.6), 0.35, steel, true)
			_fab_beam(v(xa, y, z), v(xm - 2.0, y + 2.0, z), 0.3, steel, true)
			continue
		_fab_truss(xa, xb, y, rise - 0.15, z, steel)
	# Gording langs de nok
	for j in nz:
		if not (j in collapsed):
			fdec(L, "box", v(xm, y + rise - 0.2, z0 - (j + 0.5) * bay), v(0.3, 0.3, bay), steel)
	# Kettingen aan de spanten
	for c: Vector3 in [v(-60, 0, -54), v(-50, 0, -60), v(-63, 0, -72), v(-47, 0, -72), v(-58, 0, -96), v(-52, 0, -78)]:
		_fab_chain(v(c.x, y - 0.2, round((c.z - z0) / bay) * bay + z0), rng.randf_range(5.0, 11.0))


## Twee rolbrugkranen in het schip: één rijdt nog (slingerende haak), één is ontspoord.
func _hall_cranes(xa: float, xb: float, z0: float) -> void:
	var cy := mat(CRANE_Y, 0.6)
	var black := mat(BLACK, 0.6)
	var steel := mat(STEEL, 0.5)
	var y := 10.4
	var xm := (xa + xb) * 0.5
	var span := xb - xa - 1.6
	# Kraan 1
	var z := -62.0
	for f: float in [-1.0, 1.0]:
		fsolid(L, "box", v(xm, y + 0.8, z + f * 0.9), v(span, 1.6, 0.7), cy)
		for k in 6:
			fdec(L, "box", v(xm - span * 0.5 + 0.5 + k * 0.7, y + 0.8, z + f * 1.27), v(0.35, 1.6, 0.04), black, v(0, 0, 35))
			fdec(L, "box", v(xm + span * 0.5 - 0.5 - k * 0.7, y + 0.8, z + f * 1.27), v(0.35, 1.6, 0.04), black, v(0, 0, -35))
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", v(xm + e * span * 0.5, y + 0.5, z), v(1.4, 1.0, 3.8), cy)
	fsolid(L, "box", v(xm - 3.0, y + 2.1, z), v(2.6, 1.0, 2.8), cy)
	fsolid(L, "box", v(xa + 3.0, y - 0.8, z + 1.6), v(1.8, 1.8, 1.6), mat(Color(0.3, 0.32, 0.33)))
	fdec(L, "box", v(xa + 3.0, y - 0.7, z + 2.41), v(1.4, 0.8, 0.02), glass(Color(0.4, 0.5, 0.5), 0.4))
	var hook := grp(v(xm - 3.0, y + 1.6, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "speed": 1.0, "amount": 0.3})
	for e: float in [-0.25, 0.25]:
		part(hook, "cyl", v(e, -2.9, 0), v(0.08, 5.8, 0), steel, Vector3.ZERO, false)
	part(hook, "box", v(0, -6.2, 0), v(1.2, 1.0, 0.6), cy)
	part(hook, "torus", v(0, -7.1, 0), v(1.0, 0, 0.22), steel, v(90, 0, 0))
	# Kraan 2: ontspoord onder het ingestorte dak, één kant op de puinhoop
	z = -88.0
	for f: float in [-1.0, 1.0]:
		_fab_beam(v(xa + 0.8, y + 0.8, z + f * 0.9), v(xb - 3.5, 2.6, z + f * 0.9 + 1.2), 0.9, cy, true)
	fsolid(L, "box", v(xa + 0.8, y + 0.5, z), v(1.4, 1.0, 3.8), cy)
	fsolid(L, "box", v(xb - 3.0, 1.0, z + 1.8), v(1.4, 1.0, 3.8), cy, v(15, 30, 70))
	var tp := v(lerpf(xa + 0.8, xb - 3.5, 0.35), lerpf(y + 0.8, 2.6, 0.35) + 1.1, z + 0.4)
	fsolid(L, "box", tp, v(2.6, 1.0, 2.8), cy, v(0, 0, -19))
	_fab_beam(tp, v(tp.x + 0.6, 0.5, tp.z - 0.4), 0.14, mat(Color(0.2, 0.2, 0.2)), true, "cyl")
	fdec(L, "torus", v(tp.x + 0.9, 0.2, tp.z - 0.2), v(1.6, 0, 0.3), mat(Color(0.2, 0.2, 0.2)))
	_fab_rubble(v(xb - 4.0, 0, z + 1.0), 3.0, 18, [Color(0.3, 0.3, 0.3), Color(0.33, 0.17, 0.13)])


## Dichte bandbrug van de machinehal (oost) over de weg naar de zandfabriek.
func _hall_crossing() -> void:
	var a := v(-31, 7.4, -75)
	var b := v(28, 10.2, -75)
	_fab_gallery(a, b, 3.6, 3.0, true, "Gallery Run", 700)
	for x: float in [-10.0, 10.0]:
		var top := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)) - 0.15
		_fab_trestle(v(x, 0, -75), top, 3.0, 3.0)
		gapr("Trestle Thread", 300, v(x, 1.8, -75), v(2.2, 2.6, 2.0), v(0, 90, 0), true)
	# Steun binnen in de hal + stortkoker
	fsolid(L, "box", v(-31, 3.6, -75), v(1.0, 7.2, 1.0), mat(STEEL.darkened(0.2)))
	fsolid(L, "cone", v(-33, 5.6, -75), v(3.0, 2.4, 0), mat(RUST), v(180, 0, 0))
	lamp(v(0, 9.5, -75), SODIUM, 1.8, 12.0)


# =================================================================== oude fabriek: zandfabriek

## Zandfabriek: betonskelet van vier lagen met bakstenen invulling. De hoek voor-oost is
## ingestort (vloeren liggen als pannenkoeken schuin op elkaar), open liftschacht met een
## vastgelopen kooi, trappenhuis, en op het dak zandbunkers op poten.
func _sand_plant() -> void:
	var x0 := 22.0
	var x1 := 82.0
	var z0 := -50.0
	var z1 := -110.0
	var top := 20.0
	var rows := [[1.2, 3.0], [6.2, 3.0], [11.2, 3.0], [16.2, 3.0]]
	var mix := BRICKS + [CONCRETES[0]]
	var collapse := Rect2(70, -62, 12, 12)
	var core := Rect2(22, -110, 12, 12)
	var shaft := [Vector2(49, -77), Vector2(55, -77), Vector2(49, -83), Vector2(55, -83)]
	var conc := mat(CONCRETES[0], 0.9)
	# --- gevels
	fab_wall(v(x0, 0, z0), v(x1, 0, z0), top, rows, 6.0, 4.4, mix, 0.55,
		[[8, 10, -1.0, 21.0, "", false], [2, 2, -1.0, 4.6, "Loading Dock", true], [5, 5, -1.0, 4.6, "Loading Dock", true], [4, 4, 10.5, 14.5, "Blown Wall", false]])
	fab_wall(v(x1, 0, z0), v(x1, 0, z1), top, rows, 6.0, 4.4, mix, 0.5, [[-1, 1, -1.0, 21.0, "", false], [5, 6, 5.5, 10.0, "Blown Wall", false]])
	fab_wall(v(x1, 0, z1), v(x0, 0, z1), top, rows, 6.0, 4.4, mix, 0.5, [[3, 3, -1.0, 4.6, "Back Door", true], [6, 7, 13.0, 21.0, "", false]])
	fab_wall(v(x0, 0, z1), v(x0, 0, z0), top, rows, 6.0, 4.4, mix, 0.5, [[5, 6, 9.0, 14.0, "", true], [3, 3, 4.8, 14.0, "Blown Wall", false]])
	# --- kolommen (binnen) + stompjes in de ingestorte hoek
	for i in range(1, 5):
		for j in range(1, 5):
			fsolid(L, "box", v(x0 + i * 12.0, top * 0.5, z0 - j * 12.0), v(0.9, top, 0.9), conc)
	for d: Array in [[v(82, 0, -50), 3.5], [v(82, 0, -62), 6.5], [v(70, 0, -50), 9.0]]:
		var p: Vector3 = d[0]
		var hh: float = d[1]
		fsolid(L, "box", p + v(0, hh * 0.5, 0), v(0.9, hh, 0.9), conc)
		for k in 4:
			fdec(L, "cyl", p + v((k % 2 - 0.5) * 0.6, hh + 0.6, (0.3 if k < 2 else -0.3)), v(0.06, 1.4, 0), mat(RUST), v(rng.randf_range(-35, 35), 0, rng.randf_range(-35, 35)))
	# --- vloeren met gaten + balken eronder
	for f in 3:
		var y := 5.0 * (f + 1)
		_fab_slab(x0, x1, z0, z1, y, 6.0, 0.1 + f * 0.05, CONCRETES, y - 5.0, shaft, [core, collapse], "Between Floors", 300)
	_fab_slab(x0, x1, z0, z1, top, 6.0, 0.2, CONCRETES, 15.0, shaft, [core, collapse], "Roof Drop", 350)
	for f in 4:
		var y := 5.0 * (f + 1) - 0.5
		for j in range(1, 5):
			for i in 5:
				var a := v(x0 + i * 12.0, y, z0 - j * 12.0)
				var mid := a + v(6, 0, 0)
				if not collapse.grow(0.5).has_point(Vector2(mid.x, mid.z)) and not core.grow(0.5).has_point(Vector2(mid.x, mid.z)):
					fsolid(L, "box", mid, v(12, 0.6, 0.5), conc)
				var b := v(x0 + j * 12.0, y, z0 - i * 12.0 - 6.0)
				if not collapse.grow(0.5).has_point(Vector2(b.x, b.z)) and not core.grow(0.5).has_point(Vector2(b.x, b.z)):
					fsolid(L, "box", b, v(0.5, 0.6, 12), conc)
	# --- ingestorte hoek: vloeren als pannenkoeken schuin op elkaar (vlieg ertussen)
	var lows := [1.0, 4.2, 7.6, 11.4]
	var mids: Array[float] = []
	var angs: Array[float] = []
	for f in 4:
		var yh := 5.0 * (f + 1)
		var yl: float = lows[f]
		var ang := rad_to_deg(atan2(yl - yh, 12.0))
		var ln := sqrt(144.0 + (yh - yl) * (yh - yl))
		fsolid(L, "box", v(76, (yh + yl) * 0.5, -56), v(ln + 0.4, 0.45, 11.6), mat(pick(CONCRETES), 0.9), v(0, rng.randf_range(-3, 3), ang))
		mids.append((yh + yl) * 0.5)
		angs.append(ang)
		for k in 6:
			fdec(L, "cyl", v(81.5, yl + 0.3, -50.5 - k * 2.0), v(0.06, rng.randf_range(1.0, 2.2), 0), mat(RUST), v(rng.randf_range(-40, 40), 0, rng.randf_range(20, 70)))
	for f in 3:
		gapr("Pancake Gap", 500, v(76, (mids[f] + mids[f + 1]) * 0.5, -56), v(7.5, 2.2, 1.5), v(0, 0, (angs[f] + angs[f + 1]) * 0.5), true)
	_fab_rubble(v(83, 0, -55), 4.5, 40, mix)
	_fab_rubble(v(76, 0, -47), 3.0, 20, mix)
	# --- liftschacht: vastgelopen kooi, geleiders, kabels, contragewicht, machinekamer
	var steel := mat(STEEL.darkened(0.15), 0.5)
	var cab := v(55.5, 11.6, -76.5)
	var cabm := mat(Color(0.42, 0.4, 0.36), 0.5)
	fsolid(L, "box", cab + v(0, -1.3, 0), v(3.4, 0.15, 3.4), cabm)
	fsolid(L, "box", cab + v(0, 1.3, 0), v(3.4, 0.15, 3.4), cabm)
	fsolid(L, "box", cab + v(1.65, 0, 0), v(0.08, 2.6, 3.4), cabm)
	fsolid(L, "box", cab + v(0, 0, 1.65), v(3.4, 2.6, 0.08), cabm)
	fsolid(L, "box", cab + v(-0.9, 0, -1.65), v(1.6, 2.6, 0.08), cabm)
	fdec(L, "box", cab + v(0, -1.1, 0), v(2.0, 0.3, 1.0), mat(Color(0.2, 0.2, 0.2)), v(0, 30, 12))
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", v(57.6, 12.2, -76.5 + e * 1.9), v(0.15, 24.4, 0.15), steel)
		fdec(L, "cyl", v(55.5 + e * 0.4, 18.5, -76.5), v(0.05, 12.0, 0), mat(Color(0.1, 0.1, 0.1)))
	fsolid(L, "box", v(47.4, 4.0, -84.0), v(1.0, 3.0, 1.8), mat(Color(0.25, 0.25, 0.27)))
	fdec(L, "cyl", v(47.4, 14.0, -84.0), v(0.05, 17.0, 0), mat(Color(0.1, 0.1, 0.1)))
	for c: Vector2 in [Vector2(46, -74), Vector2(58, -74), Vector2(46, -86), Vector2(58, -86)]:
		fsolid(L, "box", v(c.x, top + 2.4, c.y), v(0.5, 4.8, 0.5), steel)
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", v(52, top + 4.8, -80 + e * 6.0), v(12.5, 0.4, 0.4), steel)
		fsolid(L, "box", v(52 + e * 6.0, top + 4.8, -80), v(0.4, 0.4, 12.5), steel)
	fsolid(L, "box", v(55.5, top + 4.8, -80), v(0.5, 0.5, 12.0), steel)
	fdec(L, "torus", v(55.5, top + 4.0, -77), v(1.6, 0, 0.25), mat(RUST), v(0, 0, 90))
	gapr("Lift Shaft", 900, v(51.5, top - 0.6, -80.5), v(8.0, 8.0, 1.0), v(90, 0, 0), true, true)
	# --- zandbunkers op het dak (vlieg tussen de poten door)
	var rust := mat(RUST.darkened(0.1), 0.8)
	var bin := mat(Color(0.33, 0.33, 0.3), 0.7)
	for hz: float in [-65.0, -77.0]:
		var hp := v(31, top + 0.2, hz)
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				fsolid(L, "box", hp + v(cx * 2.6, 3.6, cz * 2.6), v(0.45, 7.2, 0.45), steel)
			_fab_beam(hp + v(cx * 2.6, 0.3, -2.6), hp + v(cx * 2.6, 4.0, 2.6), 0.12, steel, false)
		fsolid(L, "cone", hp + v(0, 5.5, 0), v(7.4, 3.0, 0), rust, v(180, 0, 0))
		fsolid(L, "cyl", hp + v(0, 9.5, 0), v(7.4, 5.0, 0), bin)
		fdec(L, "cyl", hp + v(0, 3.7, 0), v(0.9, 0.8, 0), rust)
		for r in 3:
			fdec(L, "torus", hp + v(0, 7.4 + r * 1.8, 0), v(7.7, 0, 0.18), rust)
		gapr("Hopper Legs", 400, hp + v(0, 1.7, 0), v(4.0, 2.4, 1.0), Vector3.ZERO, true)
		gapr("Hopper Legs", 400, hp + v(0, 1.7, 0), v(4.0, 2.4, 1.0), v(0, 90, 0), true)
	letters(L, v(31, top + 9.8, -61.25), "SAND", 0.5, YELLOW, Vector3.ZERO, [1])
	# --- dakrand (borstwering met gaten) en dakrommel: ventilatoren, kokers, kasten, onkruid
	var par := mat(CONCRETES[2], 0.9)
	for k in 10:
		var u := 3.0 + k * 6.0
		var segs := [[v(x0 + u, top + 0.6, z0), v(6.0, 1.0, 0.4)], [v(x0 + u, top + 0.6, z1), v(6.0, 1.0, 0.4)],
			[v(x0, top + 0.6, z0 - u), v(0.4, 1.0, 6.0)], [v(x1, top + 0.6, z0 - u), v(0.4, 1.0, 6.0)]]
		for sg: Array in segs:
			var sp: Vector3 = sg[0]
			if rng.randf() < 0.15 or collapse.grow(0.5).has_point(Vector2(sp.x, sp.z)) or core.grow(0.5).has_point(Vector2(sp.x, sp.z)):
				continue
			fsolid(L, "box", sp, sg[1], par)
	for p: Vector3 in [v(44, 0, -60), v(66, 0, -72), v(40, 0, -96), v(70, 0, -100), v(62, 0, -90)]:
		fsolid(L, "cyl", p + v(0, top + 1.0, 0), v(1.0, 1.6, 0), mat(SHEET, 0.7))
		fdec(L, "cone", p + v(0, top + 2.1, 0), v(1.5, 0.6, 0), mat(RUST))
	for p: Vector3 in [v(48, 0, -100), v(60, 0, -66), v(74, 0, -96)]:
		fsolid(L, "box", p + v(0, top + 0.9, 0), v(2.4, 1.4, 1.6), mat(Color(0.4, 0.4, 0.38), 0.6), v(0, rng.randf_range(0, 90), 0))
		fdec(L, "cyl", p + v(0, top + 1.62, 0), v(1.2, 0.05, 0), mat(BLACK))
	_fab_beam(v(40, top + 0.5, -96), v(40, top + 0.5, -82), 0.4, mat(RUST), true, "cyl")
	_fab_weeds(v(70, top + 0.2, -70), 3.5, 12)
	_fab_puddle(v(64, top + 0.2, -96), 3.0)
	_fab_puddle(v(42, top + 0.2, -70), 2.0)
	# Kabelgoten en leidingen onder de plafonds
	for f in range(1, 4):
		var yc := 5.0 * f - 1.0
		for zl: float in [-68.0, -92.0]:
			fdec(L, "box", v(46, yc, zl), v(46, 0.12, 0.6), mat(STEEL.darkened(0.3), 0.5))
			for k in 6:
				fdec(L, "box", v(26 + k * 8.0, yc + 0.4, zl), v(0.06, 0.8, 0.06), mat(STEEL.darkened(0.3), 0.5))
		fsolid(L, "cyl", v(46, yc + 0.2, -95), v(0.35, 46, 0), mat(Color(0.3, 0.27, 0.24), 0.6), v(0, 0, 90))
	# --- trappenhuis in de hoek achter-west
	_fab_stair_core(v(22, 0, -98), 5.0, 4, 24.0, top,
		[[1, 1, -1.0, 3.2, "", true], [0, 0, 5.0, 8.0, "", true], [1, 1, 10.0, 13.0, "", true], [0, 0, 15.0, 18.0, "", true], [1, 1, 20.0, 23.0, "", true]],
		[[0, 0, -1.0, 3.0, "", true], [1, 1, 7.5, 10.5, "", true], [0, 0, 11.0, 17.0, "Stair Breach", false]])
	# --- inrichting: zandmenger, zakken, pallets, vormkasten, kabels
	var mp := v(40, 0, -68)
	fsolid(L, "cyl", mp + v(0, 0.7, 0), v(5.0, 1.4, 0), mat(PAINT_G, 0.6))
	fsolid(L, "cyl", mp + v(0, 2.2, 0), v(0.6, 3.0, 0), steel)
	fdec(L, "cyl", mp + v(0, 1.0, 0), v(1.6, 4.0, 0), steel, v(0, 0, 90))
	fdec(L, "cyl", mp + v(0, 1.45, 0), v(4.9, 0.1, 0), mat(SAND, 1.0))
	for k in 14:
		var p := v(rng.randf_range(x0 + 3, x1 - 14), 0, rng.randf_range(z1 + 4, z0 - 4))
		var fl := float(rng.randi_range(0, 3)) * 5.0 + 0.2
		if collapse.grow(2).has_point(Vector2(p.x, p.z)) or Rect2(44, -88, 16, 16).has_point(Vector2(p.x, p.z)) or core.grow(1).has_point(Vector2(p.x, p.z)):
			continue
		match k % 3:
			0:
				for lvl in rng.randi_range(1, 4):
					fsolid(L, "box", p + v(0, fl + 0.1 + lvl * 0.16, 0), v(1.2, 0.14, 1.0), mat(Color(0.4, 0.3, 0.18)), v(0, rng.randf_range(-15, 15), 0))
			1:
				for lvl in rng.randi_range(2, 5):
					fdec(L, "box", p + v(rng.randf_range(-0.2, 0.2), fl + 0.2 + lvl * 0.34, rng.randf_range(-0.2, 0.2)), v(1.0, 0.32, 0.6), mat(SAND.darkened(0.15), 1.0), v(0, rng.randf_range(0, 180), 0))
				fsolid(L, "box", p + v(0, fl + 0.9, 0), v(1.1, 1.6, 0.8), mat(SAND.darkened(0.15), 1.0))
			2:
				fsolid(L, "box", p + v(0, fl + 0.6, 0), v(1.8, 1.2, 1.4), mat(RUST.darkened(0.2)), v(0, rng.randf_range(0, 90), 0))
	for k in 12:
		var a := v(rng.randf_range(x0 + 2, x1 - 2), float(rng.randi_range(1, 4)) * 5.0 - 0.3, rng.randf_range(z1 + 2, z0 - 2))
		if collapse.grow(1).has_point(Vector2(a.x, a.z)):
			continue
		_fab_beam(a, a + v(rng.randf_range(-1.5, 1.5), -rng.randf_range(1.0, 3.0), rng.randf_range(-1.5, 1.5)), 0.05, mat(BLACK), false)
	_fab_weeds(v(76, 0, -60), 4.0, 16)
	_fab_weeds(v(60, top + 0.2, -100), 3.0, 8)
	for p: Vector3 in [v(34, 0, -60), v(64, 0, -94), v(40, 5.2, -90), v(70, 10.2, -80)]:
		_fab_puddle(p, rng.randf_range(1.5, 3.0))
	for p: Vector3 in [v(40, 2.5, -64), v(66, 2.5, -96), v(42, 7.5, -92), v(66, 7.5, -70), v(66, 12.5, -78), v(36, 12.5, -66), v(38, 17.5, -70), v(66, 17.5, -96)]:
		lamp(p, pick([SODIUM, Color(0.6, 0.75, 1.0)]), 2.6, 16.0)
	fsolid(L, "cyl", v(60, 0.55, -60), v(0.8, 1.1, 0), mat(RUST))
	fire(v(60, 1.15, -60), 1.0)


# =================================================================== silo's & jakobsladder

## Drie betonsilo's op poten (onderdoor vliegen). De middelste is opengescheurd: vlieg door
## de bres naar binnen en boven eruit. Op de daken een loopbrug waar de bandbrug op uitkomt,
## en aan de westkant een schuine liftbaan met een kiepbak die op en neer rijdt.
func _silos() -> void:
	var z := -134.0
	var cm := [mat(Color(0.5, 0.49, 0.46), 0.95), mat(Color(0.44, 0.43, 0.41), 0.95)]
	var leg := mat(CONCRETES[0], 0.9)
	var steel := mat(STEEL.darkened(0.15), 0.5)
	var stain := mat(Color(0.3, 0.27, 0.22), 0.95)
	for k in 3:
		var x := 4.0 + k * 11.5
		var c := v(x, 0, z)
		for lx: float in [-1.0, 1.0]:
			for lz: float in [-1.0, 1.0]:
				fsolid(L, "box", c + v(lx * 3.0, 4.0, lz * 3.0), v(0.8, 8.0, 0.8), leg)
			fsolid(L, "box", c + v(lx * 3.0, 8.0, 0), v(0.8, 0.8, 6.8), leg)
			fsolid(L, "box", c + v(0, 8.0, lx * 3.0), v(6.8, 0.8, 0.8), leg)
		fsolid(L, "cone", c + v(0, 6.75, 0), v(9.0, 2.5, 0), cm[1], v(180, 0, 0))
		fdec(L, "cyl", c + v(0, 5.3, 0), v(1.0, 0.8, 0), mat(RUST))
		if k == 1:
			# Opengescheurd: losse duigen met een bres aan de voorkant en een open top
			for ring in 6:
				var skip: Array = []
				match ring:
					2:
						skip = [4, 5, 6]
					3:
						skip = [4, 5, 6, 7]
					5:
						skip = [12, 13]
				for i in 20:
					if i in skip:
						continue
					var a := TAU * i / 20.0
					var rh := 4.0 if ring < 5 else rng.randf_range(1.5, 4.0)
					fsolid(L, "box", c + v(cos(a) * 4.3, 8.0 + ring * 4.0 + rh * 0.5, sin(a) * 4.3), v(1.5, rh, 0.4), cm[ring % 2], v(0, -rad_to_deg(a) - 90.0, 0))
			gapr("Silo Breach", 600, c + v(0, 19.0, 4.3), v(3.0, 5.5, 1.4), Vector3.ZERO, true)
			gapr("Silo Top", 900, c + v(0, 31.0, 0), v(6.0, 6.0, 1.0), v(90, 0, 0), true, true)
			_fab_rubble(c + v(0, 0, 7.5), 3.0, 20, [Color(0.5, 0.49, 0.46), Color(0.44, 0.43, 0.41)])
			fsolid(L, "cone", c + v(0, 8.6, 0), v(8.0, 1.2, 0), mat(SAND, 1.0))
		else:
			fsolid(L, "cyl", c + v(0, 20.0, 0), v(9.0, 24.0, 0), cm[k % 2])
			fsolid(L, "cone", c + v(0, 32.75, 0), v(9.4, 1.5, 0), cm[1])
			for r in 3:
				fdec(L, "torus", c + v(0, 12.0 + r * 8.0, 0), v(9.25, 0, 0.12), stain)
			for st in 4:
				fdec(L, "box", c + v(rng.randf_range(-3, 3), rng.randf_range(12, 28), 4.52), v(0.5, rng.randf_range(3, 8), 0.02), stain)
			if k == 2:
				# Kleinere scheur bovenin
				fdec(L, "box", c + v(-1.0, 27.0, 4.53), v(1.2, 2.4, 0.02), mat(BLACK), v(0, 0, 25))
		# Ladder met kooi
		for r in 22:
			fdec(L, "box", c + v(-4.75, 9.0 + r * 1.1, 0), v(0.06, 0.06, 0.6), steel)
		for r in 6:
			fdec(L, "torus", c + v(-5.0, 14.0 + r * 3.0, 0), v(1.1, 0, 0.06), steel)
	gapr("Under The Silos", 500, v(15.5, 2.6, z), v(4.6, 3.6, 28.0), v(0, 90, 0), true)
	# Loopbrug over de daken (boven de kapotte silo afgebroken, één deel hangt erin)
	var walk := mat(Color(0.3, 0.27, 0.24), 0.7)
	fsolid(L, "box", v(5.0, 34.0, z), v(12.0, 0.25, 2.4), walk)
	fsolid(L, "box", v(29.0, 34.0, z), v(14.0, 0.25, 2.4), walk)
	_fab_beam(v(11.0, 34.0, z), v(14.0, 29.5, z + 0.4), 0.25, walk, true)
	for x: float in [-1.0, 4.0, 9.0, 23.0, 28.0, 33.0]:
		for e: float in [-1.0, 1.0]:
			fdec(L, "box", v(x, 34.6, z + e * 1.15), v(0.06, 1.0, 0.06), steel)
	for e: float in [-1.0, 1.0]:
		fdec(L, "box", v(5.0, 35.1, z + e * 1.15), v(12.0, 0.06, 0.06), steel)
		fdec(L, "box", v(29.0, 35.1, z + e * 1.15), v(14.0, 0.06, 0.06), steel)
	fsolid(L, "box", v(34.5, 35.4, z), v(3.0, 2.6, 3.0), mat(SHEET, 0.8))
	lamp(v(15.5, 20.0, z), Color(0.7, 0.8, 1.0), 1.6, 12.0)
	lamp(v(15.5, 4.0, z), SODIUM, 2.0, 14.0)
	# Schuine kiepbak-lift (skip hoist) aan de westkant: de bak rijdt op en neer
	var a := v(-13.0, 0.6, z)
	var b := v(-1.2, 33.5, z)
	var rail := mat(RUST.darkened(0.15), 0.6)
	for e: float in [-1.0, 1.0]:
		_fab_beam(a + v(0, 0, e * 1.0), b + v(0, 0, e * 1.0), 0.25, rail, true)
	for k in 6:
		var p := a.lerp(b, (k + 0.5) / 6.0)
		fsolid(L, "box", v(p.x, p.y * 0.5, z), v(0.5, p.y, 0.5), rail)
		_fab_beam(v(p.x, p.y, z - 1.0), v(p.x, p.y, z + 1.0), 0.15, rail, false)
	var dir := (b - a).normalized()
	var mid := (a + b) * 0.5
	var skipb := grp(mid + v(0, 0.3, 0), _fab_along(a, b), {"mode": "bob", "axis": dir, "speed": 0.35, "amount": (b - a).length() * 0.42})
	part(skipb, "box", v(0, 0.6, 0), v(1.8, 1.2, 2.0), mat(Color(0.5, 0.38, 0.12), 0.6))
	part(skipb, "box", v(0, 1.3, 0.6), v(1.8, 0.4, 0.8), mat(SAND, 1.0), Vector3.ZERO, false)


## Jakobsladder (emmerlift voor zand): open vakwerktoren (duik er van boven doorheen),
## met de emmerkokers aan de oostkant en een open bandbrug naar de silo-loopbrug.
func _bucket_elevator(p: Vector3, h: float) -> void:
	var steel := mat(Color(0.36, 0.3, 0.24), 0.7)
	var w := 4.4
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			fsolid(L, "box", p + v(cx * w * 0.5, h * 0.5, cz * w * 0.5), v(0.35, h, 0.35), steel)
	var y := 3.0
	var k := 0
	while y < h - 0.5:
		for side in 4:
			var a := v(-w * 0.5, 0, -w * 0.5)
			var b := v(w * 0.5, 0, -w * 0.5)
			match side:
				1:
					a = v(w * 0.5, 0, -w * 0.5)
					b = v(w * 0.5, 0, w * 0.5)
				2:
					a = v(w * 0.5, 0, w * 0.5)
					b = v(-w * 0.5, 0, w * 0.5)
				3:
					a = v(-w * 0.5, 0, w * 0.5)
					b = v(-w * 0.5, 0, -w * 0.5)
			_fab_beam(p + a + v(0, y, 0), p + b + v(0, y, 0), 0.16, steel, true)
			if k % 2 == 0:
				_fab_beam(p + a + v(0, y, 0), p + b + v(0, y + 3.0, 0), 0.1, steel, false)
			else:
				_fab_beam(p + b + v(0, y, 0), p + a + v(0, y + 3.0, 0), 0.1, steel, false)
		y += 3.0
		k += 1
	# Rand bovenop (midden open)
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", p + v(0, h, e * (w * 0.5 + 0.3)), v(w + 1.2, 0.2, 0.6), steel)
		fsolid(L, "box", p + v(e * (w * 0.5 + 0.3), h, 0), v(0.6, 0.2, w), steel)
	gapr("Elevator Drop", 1000, p + v(0, h - 1.5, 0), v(3.0, 3.0, 1.0), v(90, 0, 0), false, true)
	# Emmerkokers + kop + voet
	var casing := mat(Color(0.42, 0.33, 0.14), 0.7)
	for e: float in [-1.0, 1.0]:
		fsolid(L, "box", p + v(w * 0.5 + 0.7, (h + 2.0) * 0.5, e * 0.8), v(0.9, h + 2.0, 0.9), casing)
	fsolid(L, "box", p + v(w * 0.5 + 0.9, h + 2.6, 0), v(2.6, 2.2, 3.2), casing)
	fdec(L, "torus", p + v(w * 0.5 + 0.9, h + 2.6, 1.62), v(2.0, 0, 0.3), mat(RUST), v(90, 0, 0))
	fsolid(L, "box", p + v(w * 0.5 + 0.9, 1.0, 0), v(2.4, 2.0, 3.0), casing)
	for r in 10:
		fdec(L, "box", p + v(w * 0.5 + 1.16, 4.0 + r * 4.2, -0.8), v(0.02, 0.5, 0.7), mat(BLACK))
	part(L, "sphere", p + v(w * 0.5 + 0.9, h + 4.0, 0), v(0.5, 0.5, 0), neon(RED, 5.0), Vector3.ZERO, false)
	light(p + v(0, h + 3.0, 0), RED, 2.0, 10.0)
	lamp(p + v(0, 6, 0), SODIUM, 1.8, 12.0)
	# Open bandbrug naar de silo's, met een hoge bok halverwege
	var a := p + v(-w * 0.5 - 0.2, h - 2.4, 0)
	var b := v(36.0, 34.2, -134.0)
	_fab_gallery(a, b, 2.8, 2.6, false, "Conveyor Run", 800)
	var m := a.lerp(b, 0.5)
	_fab_trestle(v(m.x, 0, m.z), m.y - 0.15, 4.0, 3.0)
	gapr("Trestle Thread", 350, v(m.x, 12.2, m.z), v(3.0, 2.6, 2.0), v(0, 90, 0), true)


# =================================================================== zandopslag & pijpenbrug

## Zandbergen met een stortband die er nog steeds zand op laat vallen, een wiellader, en
## overal gemorst zand.
func _sand_yard() -> void:
	var sand := mat(SAND, 1.0)
	var sand_d := mat(SAND.darkened(0.12), 1.0)
	fsolid(L, "cone", v(50, 3.0, -118), v(16, 6.0, 0), sand)
	fsolid(L, "cone", v(68, 2.2, -121), v(11, 4.4, 0), sand_d)
	fsolid(L, "cone", v(-6, 1.4, -150), v(7, 2.8, 0), sand_d)
	for k in 14:
		fdec(L, "box", v(rng.randf_range(30, 78), 0.02, rng.randf_range(-126, -110)), v(rng.randf_range(2, 6), 0.03, rng.randf_range(1, 4)), sand, v(0, rng.randf_range(0, 180), 0))
	# Stortband (open vakwerk) op een A-bok, met een zandstraal op de top van de berg
	var a := v(63, 0.8, -111.5)
	var b := v(51.5, 8.6, -117.4)
	_fab_gallery(a, b, 1.6, 1.2, false, "")
	var m := a.lerp(b, 0.55)
	var leg := mat(Color(0.33, 0.29, 0.25), 0.7)
	for e: float in [-1.0, 1.0]:
		_fab_beam(v(m.x + 1.5, 0, m.z + e * 1.5), m + v(0, -0.1, e * 0.7), 0.25, leg, true)
		_fab_beam(v(m.x - 1.5, 0, m.z + e * 1.5), m + v(0, -0.1, e * 0.7), 0.25, leg, true)
	particles(b + v(-0.4, -0.2, 0), v(0.25, 0.05, 0.25), 70, 0.8, v(0, -9, 0), Vector2(0.1, 0.5), [SAND, SAND.darkened(0.2), SAND.lightened(0.1)], 0.1, 12.0, Vector3.DOWN)
	# Wiellader die al jaren met zijn bak in de berg staat
	var g := sub(L, v(37, 0, -114.5), v(0, 90, 0))
	var yel := mat(CRANE_Y.darkened(0.1), 0.6)
	fsolid(g, "box", v(0, 1.4, 0.6), v(2.2, 1.4, 3.6), yel)
	fsolid(g, "box", v(0, 2.9, -0.2), v(1.8, 1.6, 1.8), mat(Color(0.2, 0.22, 0.22)))
	fdec(g, "box", v(0, 3.0, 0.72), v(1.6, 1.0, 0.04), glass(Color(0.4, 0.5, 0.5), 0.5))
	fsolid(g, "box", v(0, 0.9, 3.4), v(2.8, 1.2, 1.2), mat(RUST), v(-20, 0, 0))
	for wx: float in [-1.15, 1.15]:
		for wz: float in [-0.6, 1.9]:
			fsolid(g, "cyl", v(wx, 0.75, wz), v(1.5, 0.6, 0), mat(BLACK), v(0, 0, 90))
	lamp(v(55, 7, -112), SODIUM, 2.4, 20.0)


## Pijpenbrug over de weg: twee lagen leidingen op portalen. Tussen de lagen door is een
## smalle sleuf; één leiding is gebroken en hangt omlaag.
func _pipe_rack() -> void:
	var z := -120.0
	var steel := mat(Color(0.33, 0.29, 0.25), 0.7)
	var x0 := -18.0
	var x1 := 38.0
	var x := x0
	while x <= x1 + 0.1:
		for e: float in [-1.0, 1.0]:
			fsolid(L, "box", v(x, 4.75, z + e * 1.4), v(0.4, 9.5, 0.4), steel)
		for y: float in [5.5, 9.0]:
			fsolid(L, "box", v(x, y, z), v(0.45, 0.45, 3.4), steel)
		x += 8.0
	var pipes := [[5.5, -0.9, 0.7, Color(0.34, 0.33, 0.3)], [5.5, 0.1, 0.9, Color(0.3, 0.2, 0.14)], [5.5, 1.0, 0.5, Color(0.25, 0.35, 0.3)],
		[9.0, -0.8, 0.6, Color(0.4, 0.38, 0.32)], [9.0, 0.5, 1.1, Color(0.34, 0.3, 0.27)]]
	for pp: Array in pipes:
		var y: float = float(pp[0]) + 0.22 + float(pp[2]) * 0.5
		var dz: float = pp[1]
		var d: float = pp[2]
		var pm := mat(pp[3], 0.6)
		if d > 1.0:
			# Gebroken leiding: een stuk hangt naar beneden
			_fab_beam(v(x0 - 1, y, z + dz), v(16.0, y, z + dz), d, pm, true, "cyl")
			_fab_beam(v(18.5, y, z + dz), v(x1 + 1, y, z + dz), d, pm, true, "cyl")
			_fab_beam(v(16.0, y, z + dz), v(18.0, y - 6.5, z + dz + 1.2), d, pm, true, "cyl")
			particles(v(18.0, y - 6.6, z + dz + 1.2), v(0.2, 0.05, 0.2), 30, 1.2, v(0, -5, 0), Vector2(0.2, 0.6), [Color(0.5, 0.6, 0.7), Color(0.7, 0.75, 0.8)], 0.06, 20.0, Vector3.DOWN)
		else:
			_fab_beam(v(x0 - 1, y, z + dz), v(x1 + 1, y, z + dz), d, pm, true, "cyl")
		for k in 6:
			fdec(L, "torus", v(x0 + 4 + k * 9.0, y, z + dz), v(d + 0.15, 0, 0.08), steel, v(0, 0, 90))
	gapr("Pipe Rack Slot", 450, v(-14, 7.7, z), v(6.0, 1.3, 2.4), Vector3.ZERO, true)
	gapr("Pipe Rack Slot", 450, v(26, 7.7, z), v(6.0, 1.3, 2.4), Vector3.ZERO, true)
	gapr("Under The Pipes", 150, v(2, 2.6, z), v(6.0, 4.4, 2.4), Vector3.ZERO, true)


# =================================================================== portaalkraan

## Portaalkraan (goliath) over het spoor: twee A-poten, dubbele ligger, loopkat met een
## container die aan de kabel slingert. Onder het portaal door, of tussen de liggers door.
func _goliath_crane(p: Vector3) -> void:
	var yel := mat(CRANE_Y, 0.6)
	var black := mat(BLACK, 0.6)
	var hgt := 17.0
	var span := 48.0
	_fab_new_body()
	for e: float in [-1.0, 1.0]:
		var lx := p.x + e * span * 0.5
		for f: float in [-1.0, 1.0]:
			_fab_beam(v(lx, 0.8, p.z + f * 5.0), v(lx, hgt, p.z + f * 1.6), 0.9, yel, true)
		_fab_beam(v(lx, 6.0, p.z - 3.9), v(lx, 6.0, p.z + 3.9), 0.5, yel, true)
		_fab_beam(v(lx, 12.0, p.z - 2.8), v(lx, 12.0, p.z + 2.8), 0.5, yel, true)
		fsolid(L, "box", v(lx, 0.6, p.z), v(1.6, 1.2, 12.0), mat(STEEL.darkened(0.2)))
		fdec(L, "box", v(lx, 0.06, p.z), v(0.3, 0.12, 30.0), mat(STEEL))
		for f: float in [-1.0, 1.0]:
			for e2: float in [-0.9, 0.9]:
				fdec(L, "cyl", v(lx + e2, 0.5, p.z + f * 5.0), v(1.0, 0.3, 0), black, v(0, 0, 90))
	for f: float in [-1.0, 1.0]:
		fsolid(L, "box", v(p.x, hgt + 0.9, p.z + f * 1.6), v(span + 12.0, 1.8, 1.1), yel)
		for k in 6:
			fdec(L, "box", v(p.x - span * 0.5 - 5.5 + k * 0.8, hgt + 0.9, p.z + f * 2.17), v(0.4, 1.8, 0.04), black, v(0, 0, 35))
	var tx := p.x + 6.0
	fsolid(L, "box", v(tx, hgt + 2.4, p.z), v(4.0, 1.2, 4.6), yel)
	fsolid(L, "box", v(p.x - span * 0.5 + 3.0, hgt - 1.3, p.z + 2.6), v(2.4, 2.2, 2.0), mat(Color(0.3, 0.32, 0.33)))
	fdec(L, "box", v(p.x - span * 0.5 + 3.0, hgt - 1.2, p.z + 3.61), v(2.0, 1.0, 0.02), glass(Color(0.5, 0.6, 0.6), 0.5))
	part(L, "sphere", v(p.x + span * 0.5 + 5.5, hgt + 2.2, p.z), v(0.5, 0.5, 0), neon(RED, 5.0), Vector3.ZERO, false)
	part(L, "sphere", v(p.x - span * 0.5 - 5.5, hgt + 2.2, p.z), v(0.5, 0.5, 0), neon(RED, 5.0), Vector3.ZERO, false)
	var hook := grp(v(tx, hgt + 1.8, p.z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "speed": 0.7, "amount": 0.12})
	for e: float in [-0.6, 0.6]:
		part(hook, "cyl", v(e, -5.4, 0), v(0.08, 10.8, 0), mat(Color(0.12, 0.12, 0.12)), Vector3.ZERO, false)
	part(hook, "box", v(0, -11.0, 0), v(1.4, 0.9, 0.8), yel)
	part(hook, "box", v(0, -11.7, 0), v(6.2, 0.35, 2.4), yel)
	part(hook, "box", v(0, -13.2, 0), v(6.0, 2.6, 2.5), mat(Color(0.15, 0.42, 0.55), 0.7))
	part(hook, "box", v(0, -13.2, 1.27), v(3.0, 1.4, 0.02), mat(pick(SPRAY), 0.75), Vector3.ZERO, false)
	gapr("Gantry Gate", 300, v(p.x - 12.0, 7.5, p.z), v(18.0, 13.0, 2.0), Vector3.ZERO, true)
	gapr("Girder Slot", 750, v(p.x - 12.0, hgt + 0.9, p.z), v(20.0, 1.4, 1.0), v(90, 0, 0), true, true)
	lamp(v(p.x, hgt - 2.0, p.z), SODIUM, 2.6, 24.0)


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


# =================================================================== containers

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
		[v(-77, 4.0, -44), v(90, 0, 0)],
		[v(-55, 5.5, -68), v(90, 0, 0)],
		[v(-55, 24.0, -87), v(0, 0, 0)],
		[v(-55, 53.0, -110), v(0, 0, 0)],
		[v(-30, 40.0, -150), v(0, 0, 0)],
		[v(15.5, 36.5, -134), v(0, 0, 0)],
		[v(84, 49.0, -150), v(0, 0, 0)],
		[v(52, 22.5, -80), v(0, 0, 0)],
		[v(76, 9.0, -44), v(90, 0, 0)],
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
	# Duiven op de dakrand van de machinehal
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
		pig2.perch_points.append(v((-84.0 + k * 3.0) if k < 6 else (-40.0 + (k - 6) * 3.0), 11.35, -48.0) * s)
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
	var zones := [Rect2(-90, -106, 70, 62), Rect2(18, -114, 70, 68), Rect2(-20, -79, 40, 8), Rect2(-16, -142, 52, 16),
		Rect2(-20, -128, 82, 16), Rect2(33, -168, 45, 46), Rect2(74, -160, 21, 20), Rect2(54, -147, 10, 10),
		Rect2(-46, -166, 32, 32), Rect2(-84, -178, 20, 26), Rect2(-26, -116, 24, 8), Rect2(-95, -36, 190, 12),
		Rect2(-80, -126, 50, 24), Rect2(-6, 2, 12, 10), Rect2(-82, -18, 14, 16), Rect2(68, -18, 14, 16), Rect2(-10, -155, 8, 10)]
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
