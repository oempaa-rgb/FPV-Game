class_name IslandPlaces
extends IslandProps
## De locaties van het Verloren Eiland (gebouwd met IslandProps) + hun verhaal (lore en logboeken).
## Alle posities in whoop-eenheden. Hoogtes komen uit het terrein (gy).

const WATERFALL_SH := preload("res://shaders/waterfall.gdshader")

## Verhaal-punten: {id, name, pos, radius, lines, y_min, y_max}
var lore_points: Array = []
## Logboeken (bandrecorders): {id, node, pos, who, lines}
var logs: Array = []
## Skeletten van oude bewoners om te verzamelen: {id, name, pos, lines}
var skeletons: Array = []
## Lavameren: Vector4(x, y, z, straal) in kaart-eenheden
var lava_pools: Array[Vector4] = []

# Grot + bunker (vaste maten, zie IslandMap voor het terrein eromheen)
const CAVE_X := -151.0
const CAVE_Z := -476.0
const CAVE_FLOOR := 20.5
const HUB := Vector3(-151, -6, -554)
const HATCH := Vector3(-181, 0, -556)
const CORE := Vector3(-151, -14, -585)


func add_lore(id: String, nm: String, pos: Vector3, radius: float, lines: Array, y_min: float = -1000.0, y_max: float = 1000.0) -> void:
	lore_points.append({id = id, name = nm, pos = pos, radius = radius, lines = lines, y_min = y_min, y_max = y_max})


func add_log(id: String, pos: Vector3, yaw: float, who: String, lines: Array) -> void:
	var n := recorder(pos, yaw)
	logs.append({id = id, node = n, pos = pos + v(0, 0.2, 0), who = who, lines = lines})


## Gap met een volledige lokale transform binnen groep g.
func gapl(g: Node3D, gap_name: String, pts: int, local: Vector3, size: Vector3, local_rot: Vector3 = Vector3.ZERO, both: bool = true, trip: bool = false) -> void:
	var xf := _rel_xf(g) * Transform3D(Basis.from_euler(local_rot * (PI / 180.0)), local * s)
	for k in (2 if both else 1):
		var gz := GapZone.new()
		gz.transform = xf if k == 0 else Transform3D(xf.basis * Basis(Vector3.UP, PI), xf.origin)
		L.add_child(gz)
		gz.setup(gap_name, pts, size * s, false)
		gz.gap_cleared.connect(func(nm: String, p: int) -> void: L.gap_cleared.emit(nm, p))
	if trip:
		L.trip_gaps[gap_name] = true


## Stenen in de vorm van letters op de grond (bijv. SOS op het strand).
func stone_letters(p: Vector3, word: String, px: float, yaw: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var total := word.length() * 4 * px - px
	for ci in word.length():
		var rows: Array = FONT.get(word[ci], FONT[" "])
		for r in 5:
			for col in 3:
				if String(rows[r])[col] == "1":
					var lp := v(-total * 0.5 + (ci * 4 + col) * px, 0, (r - 2) * px)
					for q in 2:
						var sp := p + b * (lp + v(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) * px)
						sp.y = gy(sp.x, sp.z) + 0.1
						var sc := px * rng.randf_range(0.45, 0.65)
						inst("rock%d" % (q % 3), blob_mesh(10 + q % 3, 1, 0.4, -0.3), Transform3D(
							Basis.from_euler(v(0, rng.randf() * TAU, 0)).scaled(v(sc, sc * 0.6, sc)), sp),
							Color(0.92, 0.9, 0.85, 0.0), rock_mat())


# =================================================================== strand + start

## Steiger vanaf het strand de zee in. shore = punt op de waterlijn. Geeft de startplek terug.
func place_beach(shore: Vector3) -> Vector3:
	default_moss = 0.1
	var deck_y := 1.7
	var z0 := shore.z - 6.0
	var z1 := shore.z + 34.0
	var x := shore.x
	var jm := wd(Color(0.55, 0.44, 0.32), 0.15)
	# Botsvloer valt samen met de bovenkant van de planken (anders zak je bij de start in de planken)
	bx(L, v(x, deck_y - 0.02, (z0 + z1) * 0.5), v(3.2, 0.12, z1 - z0), jm)
	var z := z0
	var k := 0
	while z < z1:
		if rng.randf() > 0.06:
			bx(L, v(x + rng.randf_range(-0.04, 0.04), deck_y, z), v(3.3, 0.08, 0.32), wd(Color(0.6, 0.48, 0.34).darkened(rng.randf_range(0, 0.25)), 0.1), v(0, rng.randf_range(-1.5, 1.5), 0), false)
		if k % 10 == 0:
			for sx: float in [-1.0, 1.0]:
				var gh := gy(x + sx * 1.5, z)
				part(L, "cyl", v(x + sx * 1.5, (deck_y + gh - 3.0) * 0.5 + 0.4, z), v(0.3, deck_y - gh + 3.8, 0), wd(Color(0.4, 0.32, 0.24), 0.4))
			for sx: float in [-1.0, 1.0]:
				bx(L, v(x + sx * 1.55, deck_y + 0.55, z), v(0.12, 1.1, 0.12), wd(Color(0.45, 0.35, 0.25)), Vector3.ZERO, false)
		z += 0.36
		k += 1
	for sx: float in [-1.0, 1.0]:
		bx(L, v(x + sx * 1.55, deck_y + 1.1, (z0 + z1) * 0.5), v(0.1, 0.1, z1 - z0), wd(Color(0.5, 0.4, 0.3)), Vector3.ZERO, false)
	# Bolders, touw, lamp aan het eind
	for zz: float in [z1 - 1.0, z1 - 12.0]:
		for sx: float in [-1.0, 1.0]:
			part(L, "cyl", v(x + sx * 1.2, deck_y + 0.25, zz), v(0.35, 0.5, 0), mt(Color(0.15, 0.15, 0.16), 0.0), Vector3.ZERO, false)
	part(L, "torus", v(x + 1.0, deck_y + 0.08, z1 - 3.0), v(0.8, 0, 0.12), fb(Color(0.8, 0.7, 0.5), 0.0), Vector3.ZERO, false)
	lamp_post(v(x - 1.4, deck_y, z1 - 0.5), -90.0, true, Color(1.0, 0.85, 0.6), 4.0)
	# Onze rubberboot (fel oranje, schoon) aan de steiger
	var boat := sub(L, v(x + 4.0, 0.25, z1 - 6.0), v(0, 4, 0))
	for sx: float in [-1.0, 1.0]:
		part(boat, "cyl", v(sx * 1.0, 0.3, 0), v(0.75, 4.6, 0), pl(Color(1.0, 0.45, 0.1)), v(90, 0, 0))
	part(boat, "sphere", v(0, 0.3, 2.3), v(2.75, 0.75, 1.0), pl(Color(1.0, 0.45, 0.1)), Vector3.ZERO, false)
	bx(boat, v(0, 0.05, -0.2), v(1.6, 0.1, 4.4), pl(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)
	bx(boat, v(0, 0.5, -2.35), v(1.8, 0.7, 0.15), pl(Color(0.2, 0.2, 0.22)), Vector3.ZERO, false)
	bx(boat, v(0, 0.9, -2.6), v(0.45, 0.8, 0.45), pl(Color(0.12, 0.12, 0.13)), Vector3.ZERO, false)
	rod(boat, v(0, 0.6, -2.6), v(0, -0.5, -2.8), 0.1, pl(Color(0.12, 0.12, 0.13)), false)
	lab(boat, v(1.42, 0.35, 0), "KESTREL", Color(0.1, 0.1, 0.12), 0.006, v(0, 90, 0), 48)
	# Ons kampje op het strand: koepeltent, klaptafel met laptop, antenne, drone-koffer
	var cp := v(x + 9.0, 0, shore.z - 10.0)
	cp.y = gy(cp.x, cp.z)
	var tent := sub(L, cp, v(0, -30, 0))
	part(tent, "hemi", v(0, 0, 0), v(3.4, 2.6, 0), fb(Color(1.0, 0.55, 0.15), 0.0))
	for a: float in [45.0, -45.0]:
		part(tent, "torus", v(0, 0, 0), v(3.42, 0, 0.04), pl(Color(0.2, 0.2, 0.2)), v(90, a, 0), false)
	bx(tent, v(0, 0.6, 1.65), v(1.0, 1.2, 0.05), fb(Color(0.25, 0.25, 0.28), 0.0), Vector3.ZERO, false)
	var tb := v(x + 6.0, cp.y, shore.z - 6.5)
	table(L, tb, 20.0, 1.6, 0.8, Color(0.75, 0.75, 0.72))
	bx(L, tb + v(0, 0.8, 0), v(0.5, 0.03, 0.35), pl(Color(0.15, 0.15, 0.17)), v(0, 20, 0), false)
	bx(L, tb + v(0, 0.95, -0.15), v(0.5, 0.32, 0.02), glo(Color(0.4, 0.7, 1.0), 1.0), v(-15, 20, 0), false)
	part(L, "cyl", tb + v(1.2, 2.0, 0.4), v(0.05, 4.0, 0), stl(), Vector3.ZERO, false)
	part(L, "cone", tb + v(1.2, 3.9, 0.4), v(0.5, 0.3, 0), stl(), v(180, 0, 0), false)
	bx(L, tb + v(-1.4, 0.25, 0.6), v(0.9, 0.5, 0.6), pl(Color(0.15, 0.15, 0.16)), v(0, 35, 0))
	for k2 in 3:
		crate(v(x + 5.0 + k2 * 1.1, gy(x + 5.0 + k2 * 1.1, shore.z - 3.5), shore.z - 3.5), 0.9, rng.randf_range(-20, 20), "KESTREL", Color(0.75, 0.68, 0.5))
	# Oude station-spullen: verweerd welkomstbord, omgeslagen roeiboot, aangespoelde kisten, SOS
	default_moss = 0.45
	var sg := v(x - 7.0, 0, shore.z - 22.0)
	sg.y = gy(sg.x, sg.z)
	var sgn := signboard(sg, 8.0, "VIREO RESEARCH STATION\nMERIDIAN FOUNDATION\nwelcome", "corp", 4.6, 2.0, 1.6)
	wall_vines(sgn, v(0, 0, 0.05), 4.0, 3.4, 0.8)
	add_log("log01", sg + v(1.6, 0.0, 1.2), 30.0, "Captain R. Doran · day 1", [
		"Log of Captain Doran, Meridian Star. Day one.",
		"Cargo unloaded: four hundred barrels of VERDANT-7. The director wants it all in the factory before storm season starts.",
		"Beautiful island. Quiet. Too quiet, the lads say. I say: enjoy it."])
	var rb_ := sub(L, v(x - 16.0, gy(x - 16.0, shore.z - 4.0) + 0.5, shore.z - 4.0), v(180, 40, 8))
	part(rb_, "sphere", v(0, 0, 0), v(1.6, 1.0, 4.2), wd(Color(0.3, 0.45, 0.55), 0.3), v(0, 0, 0))
	bx(rb_, v(0, -0.1, 0), v(1.5, 0.1, 3.6), wd(Color(0.45, 0.35, 0.25)), Vector3.ZERO, false)
	for k3 in 6:
		var cx := x + rng.randf_range(-40, -14)
		var cz := shore.z + rng.randf_range(-12, -2)
		if rng.randf() < 0.5:
			crate(v(cx, gy(cx, cz) - 0.1, cz), rng.randf_range(0.7, 1.2), rng.randf_range(0, 90), "MERIDIAN", Color(0.5, 0.42, 0.3))
		else:
			barrel(v(cx, gy(cx, cz) + 0.3, cz), Color(0.2, 0.35, 0.55), true)
	stone_letters(v(x - 34.0, 0, shore.z - 12.0), "SOS", 2.2, 10.0)
	# Oud kampvuur met stenen kring
	var fp := v(x - 24.0, 0, shore.z - 16.0)
	fp.y = gy(fp.x, fp.z)
	for k4 in 9:
		var a := TAU * k4 / 9.0
		part(L, "sphere", fp + v(cos(a) * 1.0, 0.1, sin(a) * 1.0), v(0.45, 0.3, 0), rk(Color(0.4, 0.38, 0.36), 0.0), Vector3.ZERO, false)
	for k5 in 4:
		rod(L, fp + v(rng.randf_range(-0.5, 0.5), 0.1, rng.randf_range(-0.5, 0.5)), fp + v(rng.randf_range(-0.5, 0.5), 0.15, rng.randf_range(-0.5, 0.5)), 0.12, wd(Color(0.1, 0.08, 0.07), 0.0), false)
	var start := v(x, deck_y + 0.6, z1 - 4.5)
	return start


## Ons onderzoeksschip voor de kust (vanaf hier praat Dr. Vos met je).
func place_kestrel(p: Vector3, yaw: float) -> void:
	default_moss = 0.0
	var g := sub(L, p, v(0, yaw, 0))
	var white := pt(Color(0.93, 0.93, 0.9), 0.0)
	var blue := pt(Color(0.12, 0.3, 0.6), 0.0)
	bx(g, v(0, 1.0, 0), v(10.0, 6.0, 44.0), white)
	part(g, "prism", v(0, 1.0, 26.0), v(10.0, 6.0, 8.0), white, v(0, -90, 0))
	bx(g, v(0, -1.2, 0), v(10.1, 1.0, 44.1), blue, Vector3.ZERO, false)
	bx(g, v(0, 4.05, 0), v(9.6, 0.1, 43.0), wd(Color(0.55, 0.45, 0.35), 0.0), Vector3.ZERO, false)
	# Brug
	bx(g, v(0, 6.5, 9.0), v(8.0, 5.0, 8.0), white)
	bx(g, v(0, 9.6, 9.5), v(9.0, 1.4, 6.0), white)
	for k in 7:
		bx(g, v(-3.6 + k * 1.2, 9.6, 12.52), v(1.0, 0.8, 0.05), glo(Color(1.0, 0.9, 0.7), 0.8), Vector3.ZERO, false)
	part(g, "cyl", v(0, 12.5, 8.0), v(0.25, 5.0, 0), white, Vector3.ZERO, false)
	bx(g, v(0, 13.5, 8.0), v(3.0, 0.15, 0.4), stl(), Vector3.ZERO, false)
	part(g, "sphere", v(0, 15.1, 8.0), v(0.35, 0.35, 0), glo(Color(1.0, 0.2, 0.2), 4.0), Vector3.ZERO, false)
	lab(g, v(5.06, 2.0, 0.0), "KESTREL", Color(0.12, 0.3, 0.6), 0.05, v(0, 90, 0), 64)
	lab(g, v(-5.06, 2.0, 0.0), "KESTREL", Color(0.12, 0.3, 0.6), 0.05, v(0, -90, 0), 64)
	# A-frame kraan achterop + helidek
	for sx: float in [-1.0, 1.0]:
		rod(g, v(sx * 4.0, 4.0, -19.0), v(sx * 3.0, 11.0, -21.0), 0.4, pt(Color(1.0, 0.55, 0.1), 0.0), false)
	rod(g, v(-3.0, 11.0, -21.0), v(3.0, 11.0, -21.0), 0.4, pt(Color(1.0, 0.55, 0.1), 0.0), false)
	part(g, "cyl", v(0, 4.15, -10.0), v(9.0, 0.08, 0), pt(Color(0.2, 0.5, 0.3), 0.0), Vector3.ZERO, false)
	lab(g, v(0, 4.22, -10.0), "H", Color(1, 1, 1), 0.06, v(-90, 0, 0), 64)
	light(p + v(0, 8, 0), Color(1.0, 0.9, 0.7), 2.0, 30.0)


# =================================================================== scheepswrak

## Het bevoorradingsschip Meridian Star, gekapseisd en roestig. Vlieg door het gat in de romp
## het ondergelopen ruim in en via het luik in het dek weer naar buiten.
func place_ship(p: Vector3, yaw: float) -> void:
	default_moss = 0.15
	var g := sub(L, p, v(3.0, yaw, 9.0))
	var hull := ru(Color(0.28, 0.1, 0.09))
	var hull_top := ru(Color(0.12, 0.13, 0.15))
	var deck_m := ru(Color(0.35, 0.28, 0.22))
	var sup := pt(Color(0.85, 0.83, 0.78), 0.1)
	var L2 := 72.0
	var xc := -6.0
	# Zijkanten (stuurboord met het grote gat)
	wall_x(g, v(xc, -5.0, 7.5), L2, 8.0, 0.45, hull, [[-6.0, 4.0, 4.6, 8.0]])
	wall_x(g, v(xc, 3.0, 7.5), L2, 5.0, 0.45, hull_top, [[-6.0, 4.0, 0.0, 4.2]])
	wall_x(g, v(xc, -5.0, -7.5), L2, 13.0, 0.45, hull)
	bx(g, v(xc, -5.0, 0), v(L2, 0.4, 15.0), hull)
	bx(g, v(-42.0, 1.5, 0), v(0.45, 13.0, 15.0), hull)
	# Gerafelde randen van het gat
	for k in 10:
		bx(g, v(xc - 6.0 + rng.randf_range(0, 10.0), rng.randf_range(-0.5, 7.5), 7.6), v(rng.randf_range(0.6, 1.6), rng.randf_range(0.3, 1.2), 0.35), hull, v(rng.randf_range(-20, 20), rng.randf_range(-30, 30), rng.randf_range(-40, 40)), false)
	# Boeg
	for sz: float in [-1.0, 1.0]:
		bx(g, v(37.0, 1.5, sz * 3.75), v(15.9, 13.0, 0.45), hull, v(0, sz * 28.2, 0))
	part(g, "prism", v(37.0, 8.0, 0), v(0.4, 14.0, 15.0), deck_m, v(0, 0, -90))
	bx(g, v(36.0, 9.5, 0), v(10.0, 3.0, 10.0), hull_top)
	lab(g, v(28.0, 6.0, 7.75), "MERIDIAN STAR", Color(0.9, 0.88, 0.82), 0.03, v(0, 0, 0), 64)
	lab(g, v(28.0, 6.0, -7.75), "MERIDIAN STAR", Color(0.9, 0.88, 0.82), 0.03, v(0, 180, 0), 64)
	lab(g, v(-42.3, 6.0, 0), "MERIDIAN STAR\nPORT VIREO", Color(0.9, 0.88, 0.82), 0.022, v(0, -90, 0), 64)
	# Dek met luik (x 0..8, z -3..3)
	var dy := 8.0
	bx(g, v(-21.0, dy, 0), v(42.0, 0.3, 15.0), deck_m)
	bx(g, v(19.0, dy, 0), v(22.0, 0.3, 15.0), deck_m)
	for sz: float in [-1.0, 1.0]:
		bx(g, v(4.0, dy, sz * 5.25), v(8.0, 0.3, 4.5), deck_m)
		bx(g, v(4.0, dy + 0.5, sz * 3.1), v(8.4, 1.0, 0.25), hull_top, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(4.0 + sx * 4.1, dy + 0.5, 0), v(0.25, 1.0, 6.0), hull_top, Vector3.ZERO, false)
	bx(g, v(4.0, dy + 1.4, -9.5), v(8.0, 0.25, 6.5), ru(Color(0.2, 0.3, 0.2)), v(18, 0, 30))  # luikdeksel scheef
	# Binnenschotten en containers in het ruim
	for xx: float in [-14.0, 20.0]:
		bx(g, v(xx, 1.5, 0), v(0.4, 13.0, 15.0), hull)
	var cc := [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.6), Color(0.85, 0.6, 0.1)]
	_container(g, v(-6.0, -1.5, -3.5), v(0, 12, 0), cc[0])
	_container(g, v(12.0, -0.5, 2.0), v(0, -8, 25), cc[1])
	add_log("log02", wp(g, v(-6.0, 1.3, -3.5)), yaw, "Captain R. Doran · day 3", [
		"Doran, day three.",
		"There's moss growing on the deck. Yesterday the deck was bare, I swear.",
		"The men won't sleep aboard anymore. They say they hear the ship creak at night. As if something is growing against the hull."])
	# Containers op het dek, een paar in zee
	for k in 6:
		var cx := 12.0 + (k % 3) * 6.5
		_container(g, v(cx, dy + 0.15 + (k / 3) * 2.6, rng.randf_range(-1.5, 1.5)), v(0, rng.randf_range(-6, 6), 0), cc[k % 3])
	for k in 3:
		var wpnt := wp(g, v(rng.randf_range(-10, 25), 0, 16.0 + k * 4.0))
		_container(L, wpnt + v(0, -1.2, 0), v(rng.randf_range(-20, 20), rng.randf_range(0, 180), rng.randf_range(-35, 35)), cc[k % 3])
	# Opbouw achterop: drie dekken, brug met ramen, schoorsteen, radarmast
	var sx0 := -34.0
	for lv in 3:
		var wdt := 12.0 - lv * 1.0
		var ly := dy + 1.5 + lv * 3.0
		bx(g, v(sx0, ly, 0), v(12.0 - lv * 0.5, 3.0, wdt), sup)
		for k in 6:
			bx(g, v(sx0 + 6.0 - lv * 0.25 + 0.03, ly + 0.3, -wdt * 0.5 + 1.0 + k * (wdt - 2.0) / 5.0), v(0.05, 0.9, 0.9), glass(Color(0.2, 0.25, 0.25), 0.6), Vector3.ZERO, false)
	bx(g, v(sx0, dy + 10.5, 0), v(10.0, 3.0, 16.0), sup)
	for k in 9:
		bx(g, v(sx0 + 5.03, dy + 10.8, -6.4 + k * 1.6), v(0.06, 1.6, 1.3), glass(Color(0.15, 0.2, 0.22), 0.55), Vector3.ZERO, false)
	bx(g, v(sx0, dy + 12.1, 0), v(10.6, 0.2, 16.6), sup, Vector3.ZERO, false)
	var funnel := sub(g, v(sx0 - 5.0, dy + 13.0, 0), v(0, 0, -8))
	part(funnel, "cyl", v(0, 0, 0), v(4.0, 8.0, 0), pt(Color(0.85, 0.83, 0.78), 0.1))
	part(funnel, "cyl", v(0, 2.2, 0), v(4.05, 1.4, 0), pt(Color(0.12, 0.3, 0.55), 0.0), Vector3.ZERO, false)
	part(funnel, "cyl", v(0, 4.0, 0), v(3.6, 0.4, 0), mt(Color(0.1, 0.1, 0.1), 0.0), Vector3.ZERO, false)
	rod(g, v(sx0 + 2.0, dy + 12.2, 0), v(sx0 + 2.0, dy + 19.0, 0), 0.3, sup, false)
	bx(g, v(sx0 + 2.0, dy + 17.5, 0), v(0.3, 0.3, 4.0), stl(), Vector3.ZERO, false)
	# Kranen op het dek
	for cx: float in [-8.0, 24.0]:
		part(g, "cyl", v(cx, dy + 2.0, -5.0), v(1.4, 4.0, 0), mt(Color(0.85, 0.6, 0.1)))
		bx(g, v(cx, dy + 4.6, -5.0), v(2.4, 1.6, 2.0), mt(Color(0.85, 0.6, 0.1)))
		var jib := sub(g, v(cx, dy + 4.6, -5.0), v(0, rng.randf_range(-40, 40), 38))
		bx(jib, v(7.0, 0, 0), v(14.0, 0.6, 0.6), mt(Color(0.85, 0.6, 0.1)))
		var tip := wp(jib, v(13.5, 0, 0))
		rod(L, tip, tip - v(0, 7.0, 0), 0.06, mt(Color(0.1, 0.1, 0.1), 0.0), false)
		part(L, "box", tip - v(0, 7.3, 0), v(0.6, 0.6, 0.4), mt(Color(0.8, 0.55, 0.1)), Vector3.ZERO, false)
	# Reling langs het dek
	for sz: float in [-1.0, 1.0]:
		var xx := -40.0
		while xx < 30.0:
			bx(g, v(xx, dy + 0.65, sz * 7.3), v(0.06, 1.1, 0.06), mt(Color(0.85, 0.83, 0.78), 0.0), Vector3.ZERO, false)
			xx += 1.6
		bx(g, v(-5.0, dy + 1.2, sz * 7.3), v(70.0, 0.08, 0.08), mt(Color(0.85, 0.83, 0.78), 0.0), Vector3.ZERO, false)
	# Ankerketting naar de bodem en een sloep aan een davit
	var a0 := wp(g, v(40.0, 6.0, 2.5))
	for k in 10:
		part(L, "torus", a0 + v(k * 0.25, -k * 0.85, k * 0.3), v(0.5, 0, 0.1), mt(Color(0.25, 0.15, 0.1), 0.0), v(0, 0, 90 * (k % 2)), false)
	var lb := sub(g, v(-30.0, dy + 3.0, 8.4), Vector3.ZERO)
	for sx: float in [-1.0, 1.0]:
		rod(lb, v(sx * 2.5, -3.0, -1.0), v(sx * 2.5, 1.5, 0.6), 0.2, sup, false)
	part(lb, "sphere", v(0, -0.5, 0.9), v(1.8, 1.4, 1.0), pt(Color(1.0, 0.45, 0.1), 0.2), v(0, 0, 90), false)
	# Gaps
	gapl(g, "Hull Breach", 700, v(-7.0, 2.8, 7.5), v(9.0, 4.0, 1.2), v(0, 90, 0), true)
	gapl(g, "Cargo Hatch", 900, v(4.0, dy - 0.5, 0), v(7.0, 5.5, 1.5), v(90, 0, 0), true, true)
	add_lore("ship", "The cargo ship", p, 55.0, [
		"That's the Meridian Star, the station's supply ship.",
		"Look at those containers. They were unloading when it happened, and nobody ever came to collect them.",
		"There's a hole in the hull. You can get into the hold through it, but it's flooded. Mind your props."])


func _container(parent: Node3D, p: Vector3, rot: Vector3, c: Color) -> void:
	var g := sub(parent, p, rot)
	var m := ru(c)
	bx(g, v(0, 1.3, 0), v(6.0, 2.6, 2.45), m)
	for k in 20:
		bx(g, v(-2.85 + k * 0.3, 1.3, 0), v(0.08, 2.5, 2.5), ru(c.darkened(0.2)), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		for k in 2:
			bx(g, v(3.02, 1.3, -0.6 + k * 1.2), v(0.04, 2.4, 1.15), ru(c.darkened(0.1)), Vector3.ZERO, false)


# =================================================================== vliegtuigwrak

## Evacuatievlucht MF-12: in drie stukken in de jungle. Vlieg door de romp.
func place_plane(c: Vector3, yaw: float) -> void:
	default_moss = 0.45
	var y := gy(c.x, c.z)
	var white := pt(Color(0.86, 0.86, 0.83), 0.4)
	var stripe := pt(Color(0.15, 0.35, 0.6), 0.3)
	var g := sub(L, v(c.x, y, c.z), v(0, yaw, 0))
	# Middenstuk: hol, half open (vlieg erdoorheen)
	var mid := tube(g, v(0, 2.3, 0), v(90, 0, 6), 2.6, 16.0, 18, 0.18, white, [2, 3, 4])
	for k in 18:
		if k in [2, 3, 4]:
			continue
		var a := TAU * k / 18.0
		if absf(sin(a)) < 0.3:
			bx(mid, v(cos(a) * 2.62, 0, sin(a) * 2.62), v(0.5, 16.0, 0.02), stripe, v(0, -rad_to_deg(a) - 90.0, 0), false)
	bx(g, v(0, 0.25, 0), v(4.4, 0.3, 15.5), mt(Color(0.3, 0.3, 0.32)))  # laadvloer
	for k in 6:
		bx(g, v(rng.randf_range(-1.2, 1.2), 0.9, -6.0 + k * 2.2), v(1.1, 0.9, 1.1), wd(Color(0.5, 0.42, 0.3)), v(0, rng.randf_range(-30, 30), 0), false)
	for sx: float in [-1.0, 1.0]:
		for k in 5:
			bx(g, v(sx * 2.1, 1.3, -5.0 + k * 2.2), v(0.45, 0.08, 0.5), fb(Color(0.25, 0.35, 0.25)), Vector3.ZERO, false)
			bx(g, v(sx * 2.35, 1.8, -5.0 + k * 2.2), v(0.05, 0.9, 0.5), fb(Color(0.25, 0.35, 0.25)), Vector3.ZERO, false)
	gapl(g, "Fuselage Run", 700, v(0, 2.3, 0), v(3.4, 3.2, 1.0), Vector3.ZERO, true)
	# Voorstuk met cockpit, scheef op zijn kant
	var fr := sub(g, v(1.5, 2.4, 14.0), v(-4, 18, 14))
	tube(fr, v(0, 0, 0), v(90, 0, 0), 2.6, 8.0, 18, 0.18, white)
	part(fr, "sphere", v(0, 0, 4.0), v(5.2, 5.2, 0), white, v(0, 0, 0))
	for k in 4:
		bx(fr, v(-1.2 + k * 0.8, 1.2, 5.6), v(0.7, 0.6, 0.06), glass(Color(0.15, 0.2, 0.22), 0.7), v(-35, 0, 0), false)
	bx(fr, v(0, -0.4, 1.0), v(3.0, 0.15, 6.0), mt(Color(0.25, 0.25, 0.27)), Vector3.ZERO, false)
	for sx: float in [-0.6, 0.6]:
		bx(fr, v(sx, 0.1, 3.2), v(0.6, 0.8, 0.6), fb(Color(0.3, 0.25, 0.2)), Vector3.ZERO, false)
	bx(fr, v(0, 0.4, 4.4), v(2.4, 0.6, 0.6), mt(Color(0.18, 0.18, 0.2)), Vector3.ZERO, false)
	for k in 6:
		bx(fr, v(-0.9 + k * 0.35, 0.72, 4.3), v(0.18, 0.12, 0.02), glo(pick([Color(1, 0.3, 0.2), Color(0.3, 1, 0.4), Color(1, 0.8, 0.2)]), 0.6), Vector3.ZERO, false)
	lab(fr, v(2.62, 0.4, -1.0), "MF-12", Color(0.15, 0.3, 0.55), 0.02, v(0, 90, 0), 64)
	add_log("log06", wp(fr, v(0.6, -0.2, 2.2)), yaw, "Pilot J. Varga · day 58", [
		"Varga here. Day fifty-eight. The runway grew over in two weeks.",
		"We tried anyway. On takeoff the engines sucked up a cloud of seeds and roots.",
		"If you find this: everyone's still alive. We're walking back to the camp. Save us a spot by the fire."])
	# Staartstuk verderop, schuin in de bomen
	var tl := sub(g, v(-3.0, 4.5, -26.0), v(18, -25, -10))
	tube(tl, v(0, 0, 0), v(90, 0, 0), 2.2, 9.0, 16, 0.16, white)
	bx(tl, v(0, 4.0, -3.0), v(0.35, 6.0, 4.0), white, v(-15, 0, 0))
	bx(tl, v(0, 4.5, -3.3), v(0.4, 2.0, 3.0), stripe, v(-15, 0, 0), false)
	lab(tl, v(0.22, 4.5, -3.3), "MF", Color(0.95, 0.95, 0.95), 0.03, v(0, 90, 0), 64)
	bx(tl, v(0, 0.5, -3.6), v(9.0, 0.25, 2.4), white)
	# Vleugels met motoren (wortels groeien uit de luchtinlaat)
	var wing := sub(g, v(-11.0, 0.6, 2.0), v(0, 70, -4))
	bx(wing, v(0, 0, 0), v(20.0, 0.45, 4.2), white)
	for ex: float in [-4.0, 4.0]:
		part(wing, "cyl", v(ex, -0.4, 1.2), v(1.6, 4.0, 0), white, v(90, 0, 0))
		part(wing, "cyl", v(ex, -0.4, 3.25), v(1.1, 0.1, 0), mt(Color(0.15, 0.15, 0.15)), v(90, 0, 0), false)
		for b in 4:
			bx(wing, v(ex, -0.4, 3.4), v(0.25, 3.2, 0.06), mt(Color(0.2, 0.2, 0.2)), v(0, 0, b * 45.0 + 10.0 + (30.0 if b == 1 else 0.0)), false)
		for q in 5:
			rod(wing, v(ex + rng.randf_range(-0.3, 0.3), -0.4 + rng.randf_range(-0.3, 0.3), 3.3), v(ex + rng.randf_range(-1.5, 1.5), -1.0, 4.5 + rng.randf_range(0, 1.5)), 0.12, surf(Color(0.4, 0.3, 0.2), "bark", 0.4), false)
	var wing2 := sub(g, v(9.0, 3.5, -4.0), v(-30, -20, 50))
	bx(wing2, v(0, 0, 0), v(12.0, 0.4, 4.0), white)
	# Spoor van vernieling: geschroeide grond, omgeknakte stammen, bagage
	for k in 14:
		var t := float(k) / 14.0
		var sp := v(rng.randf_range(-3, 3), 0.03, 18.0 + t * 40.0)
		bx(g, sp, v(rng.randf_range(2, 5), 0.02, rng.randf_range(2, 5)), pt(Color(0.08, 0.07, 0.06), 0.2), v(0, rng.randf_range(0, 90), 0), false)
	for k in 8:
		var sp := v(rng.randf_range(-8, 8), 0, 20.0 + k * 5.0)
		part(g, "cyl", sp + v(0, 0.6, 0), v(0.8, 1.2, 0), surf(Color(0.4, 0.3, 0.2), "bark", 0.5))
		rod(g, sp + v(0, 1.0, 0), sp + v(rng.randf_range(-6, 6), 0.5, rng.randf_range(2, 8)), 0.7, surf(Color(0.4, 0.3, 0.2), "bark", 0.6))
	for k in 16:
		var sp := v(rng.randf_range(-10, 10), 0.25, rng.randf_range(-20, 24))
		var bc: Color = pick([Color(0.5, 0.2, 0.15), Color(0.2, 0.25, 0.4), Color(0.3, 0.3, 0.3), Color(0.55, 0.45, 0.3), Color(1.0, 0.5, 0.1)])
		bx(g, sp, v(0.7, 0.5, 0.25), fb(bc, 0.3), v(rng.randf_range(-80, 80), rng.randf_range(0, 180), 0), false)
	var sos := sub(g, v(6.0, 0, -6.0), v(0, 40, 0))
	bx(sos, v(0, 1.3, 0), v(3.0, 2.0, 0.1), white, v(-10, 0, 0))
	lab(sos, v(0, 1.3, 0.08), "HELP\n58 SURVIVORS\n→ CAMP", Color(0.7, 0.1, 0.08), 0.008, v(-10, 0, 0), 64)
	add_lore("plane", "The plane wreck", v(c.x, y, c.z), 40.0, [
		"A Meridian evacuation flight. They were trying to get away.",
		"Look at the engines... they're full of roots. Roots! In a jet engine!",
		"There's a sign: fifty-eight survivors. They walked to the camp."])


# =================================================================== woonkamp

func place_village(c: Vector3) -> void:
	default_moss = 0.4
	var y := gy(c.x, c.z)
	var walls := [Color(0.62, 0.8, 0.7), Color(0.95, 0.85, 0.5), Color(0.95, 0.65, 0.55), Color(0.6, 0.75, 0.9), Color(0.9, 0.9, 0.82)]
	var roofs := [Color(0.65, 0.3, 0.22), Color(0.3, 0.45, 0.35), Color(0.35, 0.35, 0.4)]
	var n := 9
	var b03: Node3D
	for k in n:
		var a := deg_to_rad(-150.0 + k * (300.0 / (n - 1)))
		var r := 30.0
		var hp := v(c.x + sin(a) * r, y, c.z + cos(a) * r)
		hp.y = gy(hp.x, hp.z)
		var yaw := rad_to_deg(a) + 180.0
		var state := ""
		if k == 2:
			state = "tree"
		elif k == 6:
			state = "collapsed"
		var bg := bungalow(hp, yaw, walls[k % walls.size()], roofs[k % roofs.size()], Color(0.95, 0.95, 0.9), "B-%02d" % (k + 1), state)
		if k == 3:
			b03 = bg
	# Graffiti en verhaal-details
	var gw := v(c.x + sin(deg_to_rad(-150.0 + 4 * 37.5)) * 30.0, y, c.z + cos(deg_to_rad(-150.0 + 4 * 37.5)) * 30.0)
	label(gw + v(0, 2.6, 0) + (v(c.x, 0, c.z) - v(gw.x, 0, gw.z)).normalized() * 3.25, "THEY ARE IN THE TREES", Color(0.75, 0.08, 0.06), 0.0075,
		rad_to_deg(atan2(c.x - gw.x, c.z - gw.z)), 0.0, false, 64)
	add_log("log03", wp(b03, v(2.4, 1.6, -1.4)), 0.0, "Lotte's diary (age 11)", [
		"Dear diary. Dad says the trees creak at night because they're growing. It scares me.",
		"My tomato plant is taller than me now. Even taller than Dad!",
		"Maybe we're leaving on the plane tomorrow. I'm taking Bear. Bear isn't scared."])
	# Reuze-tomatenplant en reuzenpompoenen (het groeimiddel!)
	var tp := wp(b03, v(-6.0, 0, 2.0))
	tp.y = gy(tp.x, tp.z)
	for k in 6:
		var st := tp + v(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var top := st + v(rng.randf_range(-1.5, 1.5), rng.randf_range(4.5, 7.0), rng.randf_range(-1.5, 1.5))
		rod(L, st, top, 0.22, lf(Color(0.3, 0.5, 0.2)), true)
		for q in 3:
			part(L, "sphere", st.lerp(top, rng.randf_range(0.4, 1.0)) + v(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)),
				v(1.2, 1.1, 0), pl(Color(0.85, 0.12, 0.08)), Vector3.ZERO, false)
		for q in 4:
			part(L, "sphere", st.lerp(top, rng.randf_range(0.2, 1.0)), v(1.4, 0.4, 0), lf(Color(0.25, 0.5, 0.18)), v(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), false)
	for k in 4:
		var pp := tp + v(rng.randf_range(2.0, 7.0), 0, rng.randf_range(-3, 3))
		pp.y = gy(pp.x, pp.z)
		var ps := rng.randf_range(1.6, 2.8)
		part(L, "sphere", pp + v(0, ps * 0.35, 0), v(ps, ps * 0.75, 0), pt(Color(1.0, 0.55, 0.1), 0.3))
		part(L, "cyl", pp + v(0, ps * 0.75, 0), v(0.2, 0.5, 0), lf(Color(0.3, 0.45, 0.15)), Vector3.ZERO, false)
	# Teddybeer op de veranda van B-04
	var teddy := wp(b03, v(1.0, 0.75, 4.2))
	part(L, "sphere", teddy + v(0, 0.2, 0), v(0.35, 0.4, 0), fb(Color(0.55, 0.38, 0.22), 0.2), Vector3.ZERO, false)
	part(L, "sphere", teddy + v(0, 0.52, 0), v(0.28, 0.28, 0), fb(Color(0.55, 0.38, 0.22), 0.2), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(L, "sphere", teddy + v(sx * 0.1, 0.65, 0), v(0.1, 0.1, 0), fb(Color(0.5, 0.33, 0.2), 0.2), Vector3.ZERO, false)
	# Plein: schommel, picknicktafels, vlaggenmast, waslijnen, lantaarns, watertoren
	swing_set(v(c.x - 6.0, y, c.z + 4.0), 20.0)
	picnic_table(v(c.x + 5.0, y, c.z + 6.0), 15.0)
	picnic_table(v(c.x + 8.0, y, c.z - 3.0), -30.0)
	var fp := v(c.x, y, c.z - 6.0)
	part(L, "cyl", fp + v(0, 6.0, 0), v(0.22, 12.0, 0), stl())
	part(L, "sphere", fp + v(0, 12.1, 0), v(0.35, 0.35, 0), stl(Color(0.8, 0.7, 0.3)), Vector3.ZERO, false)
	bx(L, fp + v(1.0, 10.8, 0), v(2.0, 1.2, 0.03), fb(Color(0.15, 0.3, 0.55), 0.2), v(0, 0, -8), false)
	lab(L, fp + v(1.0, 10.8, 0.03), "MERIDIAN", Color(0.95, 0.95, 0.95), 0.004, v(0, 0, -8), 48)
	pole_zone(fp, 12.0, 0.2)
	laundry_line(wp(b03, v(-5.0, 0, -4.0)) * v(1, 0, 1) + v(0, y, 0), wp(b03, v(5.0, 0, -6.5)) * v(1, 0, 1) + v(0, y, 0))
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var lp := v(c.x + sin(a) * 19.0, 0, c.z + cos(a) * 19.0)
		lp.y = gy(lp.x, lp.z)
		lamp_post(lp, rad_to_deg(a) + 90.0, k % 3 == 0, Color(1.0, 0.78, 0.45), 4.2)
	var wt := v(c.x + 20.0, 0, c.z - 34.0)
	wt.y = gy(wt.x, wt.z)
	water_tower(wt, 13.0, "Water Tower Legs")
	jeep(v(c.x - 14.0, gy(c.x - 14.0, c.z + 12.0), c.z + 12.0), 70.0, Color(0.78, 0.76, 0.66), 3.0)
	jeep(v(c.x + 26.0, gy(c.x + 26.0, c.z + 30.0), c.z + 30.0), -20.0, Color(0.55, 0.6, 0.45), -6.0)
	# Poort met wachthuisje aan de zuidkant
	var gp := v(c.x, 0, c.z + 46.0)
	gp.y = gy(gp.x, gp.z)
	for sx: float in [-1.0, 1.0]:
		bx(L, gp + v(sx * 4.5, 2.2, 0), v(0.6, 4.4, 0.6), cn())
		fence(gp + v(sx * 4.8, 0, 0), gp + v(sx * 36.0, gy(gp.x + sx * 36.0, gp.z - 10.0) - gp.y, -10.0), 2.4, 0.2)
	bx(L, gp + v(0, 4.6, 0), v(9.6, 0.5, 0.4), pt(Color(0.12, 0.3, 0.5), 0.3))
	lab(L, gp + v(0, 4.6, 0.22), "LIVING QUARTERS  ·  MERIDIAN FOUNDATION", Color(0.95, 0.95, 0.95), 0.0042, Vector3.ZERO, 48)
	var gate := sub(L, gp + v(-4.1, 0, 0.2), v(0, -70, 0))
	bx(gate, v(2.0, 1.2, 0), v(4.0, 2.2, 0.05), glass(Color(0.25, 0.27, 0.27), 0.45))
	plank(gate, v(0, 2.3, 0), v(4.0, 2.3, 0), 0.08, 0.08, mt(Color(0.5, 0.5, 0.5)), false)
	var booth := sub(L, gp + v(7.5, 0, 3.0), v(0, 0, 0))
	wall_x(booth, v(0, 0, 1.5), 3.0, 2.6, 0.15, wd(Color(0.9, 0.9, 0.85), 0.4), [[-0.9, 0.9, 1.0, 2.0]])
	wall_x(booth, v(0, 0, -1.5), 3.0, 2.6, 0.15, wd(Color(0.9, 0.9, 0.85), 0.4))
	wall_x(booth, v(1.5, 0, 0), 3.0, 2.6, 0.15, wd(Color(0.9, 0.9, 0.85), 0.4), [[-0.5, 0.5, 0, 2.1]], 90.0)
	wall_x(booth, v(-1.5, 0, 0), 3.0, 2.6, 0.15, wd(Color(0.9, 0.9, 0.85), 0.4), [[-0.9, 0.9, 1.0, 2.0]], 90.0)
	bx(booth, v(0, 2.7, 0), v(3.6, 0.15, 3.6), pt(Color(0.3, 0.45, 0.35), 0.6))
	desk(booth, v(0, 0, -0.8), 0.0, Color(0, 0, 0))
	signboard(gp + v(-8.0, 0, 2.0), 10.0, "KEEP THE GATE CLOSED\nAFTER SUNSET", "white", 2.6, 1.0, 1.2)
	add_lore("village", "The camp", v(c.x, y, c.z), 42.0, [
		"The researchers lived here, with their families. Look, there's still laundry on the line.",
		"They left in a hurry. The plates are still on the table.",
		"And what's that... a six-metre tomato plant? What were they growing here?"])


# =================================================================== fabriek

func place_factory(c: Vector3) -> void:
	default_moss = 0.3
	var y := gy(c.x, c.z)
	var g := sub(L, v(c.x, y, c.z), Vector3.ZERO)
	var wallm := mt(Color(0.55, 0.57, 0.55))
	var rib := mt(Color(0.45, 0.47, 0.45))
	var LX := 56.0
	var DZ := 26.0
	var WH := 12.0
	# Betonvloer en plint
	bx(g, v(0, 0.1, 0), v(LX + 2, 0.2, DZ + 2), cn(Color(0.5, 0.5, 0.48)))
	# Wanden met roldeuren (zuid: twee, waarvan één open; noord: open deur tegenover)
	wall_x(g, v(0, 0.2, DZ * 0.5), LX, WH, 0.3, wallm, [[-20.0, -12.0, 0, 7.0], [4.0, 12.0, 0, 7.0], [-26.0, 26.0, 9.0, 11.0]])
	wall_x(g, v(0, 0.2, -DZ * 0.5), LX, WH, 0.3, wallm, [[4.0, 12.0, 0, 7.0], [-26.0, -2.0, 9.0, 11.0]])
	wall_x(g, v(LX * 0.5, 0.2, 0), DZ, WH, 0.3, wallm, [[-4.0, 4.0, 0, 5.0]], 90.0)
	wall_x(g, v(-LX * 0.5, 0.2, 0), DZ, WH, 0.3, wallm)
	for sz: float in [-1.0, 1.0]:
		var x := -LX * 0.5 + 0.5
		while x < LX * 0.5:
			if not ((x > -20 and x < -12) or (x > 4 and x < 12)) or sz < 0 and not (x > 4 and x < 12):
				bx(g, v(x, WH * 0.5 + 0.2, sz * (DZ * 0.5 + 0.18)), v(0.12, WH, 0.08), rib, Vector3.ZERO, false)
			x += 1.0
	# Lichtstraat-ruiten (veel kapot)
	for sz: float in [-1.0, 1.0]:
		var x := -25.0
		while x < 25.0:
			if rng.randf() < 0.55:
				bx(g, v(x, 10.2, sz * DZ * 0.5), v(1.8, 1.8, 0.04), pane(), Vector3.ZERO, false)
			x += 2.0
	# Dichte roldeur, halve roldeur
	for k in 16:
		bx(g, v(-16.0, 0.4 + k * 0.44, DZ * 0.5 + 0.05), v(8.0, 0.4, 0.08), mt(Color(0.7, 0.55, 0.15)), Vector3.ZERO, true)
	for k in 6:
		bx(g, v(8.0, 4.6 + k * 0.42, -DZ * 0.5 - 0.05), v(8.0, 0.38, 0.08), mt(Color(0.7, 0.55, 0.15)), Vector3.ZERO, false)
	# Zaagtanddak: 7 sheds, 2 ingestort (daar groeit een reuzenboom doorheen)
	var bays := 7
	for k in bays:
		var x0 := -LX * 0.5 + k * LX / bays
		var bw := LX / bays
		if k == 3 or k == 4:
			# ingestort: alleen een paar spanten en neergestorte platen binnen
			for q in 3:
				rod(g, v(x0 + rng.randf_range(0, bw), WH + 0.2, -DZ * 0.5), v(x0 + rng.randf_range(0, bw), rng.randf_range(0.5, WH), rng.randf_range(-DZ * 0.4, DZ * 0.4)), 0.3, ru(), true)
			bx(g, v(x0 + bw * 0.5, 1.5, rng.randf_range(-6, 6)), v(bw, 0.2, 7.0), ru(Color(0.45, 0.4, 0.35)), v(rng.randf_range(-30, 30), rng.randf_range(-20, 20), rng.randf_range(-25, 25)))
			continue
		var slope := sub(g, v(x0 + bw * 0.5 - 0.2, WH + 1.6, 0), v(0, 0, -28))
		bx(slope, v(0, 0, 0), v(bw * 1.12, 0.2, DZ + 1.0), mt(Color(0.45, 0.45, 0.43), 0.5))
		bx(g, v(x0 + bw - 0.1, WH + 1.6, 0), v(0.15, 3.2, DZ + 1.0), glass(Color(0.5, 0.6, 0.6), 0.35), Vector3.ZERO, false)
	# Spanten
	for k in bays + 1:
		bx(g, v(-LX * 0.5 + k * LX / bays, WH - 0.3, 0), v(0.4, 0.6, DZ), ru(Color(0.55, 0.3, 0.15)), Vector3.ZERO, false)
	# Rolbrug met haak
	for sz: float in [-1.0, 1.0]:
		bx(g, v(0, WH - 1.5, sz * (DZ * 0.5 - 1.0)), v(LX - 2, 0.5, 0.5), mt(Color(0.85, 0.65, 0.1)), Vector3.ZERO, false)
	bx(g, v(-8.0, WH - 1.0, 0), v(1.2, 0.9, DZ - 2.0), mt(Color(0.85, 0.65, 0.1)))
	rod(g, v(-8.0, WH - 1.5, 2.0), v(-8.0, 4.5, 2.0), 0.08, mt(Color(0.1, 0.1, 0.1), 0.0), false)
	part(g, "torus", v(-8.0, 4.0, 2.0), v(0.8, 0, 0.15), mt(Color(0.3, 0.3, 0.3)), v(90, 0, 0), false)
	# Binnen: lopende banden, mengketels met gloeiend groen, pallets met vaten, controlehok
	conveyor(wp(g, v(-24.0, 0.2, -6.0)), wp(g, v(0.0, 0.2, -6.0)), 1.1, 1.2)
	conveyor(wp(g, v(-24.0, 0.2, 6.0)), wp(g, v(-4.0, 0.2, 6.0)), 1.1, 1.2)
	for k in 3:
		var mp := wp(g, v(6.0 + k * 6.5, 0.2, -4.0))
		part(L, "cyl", mp + v(0, 2.5, 0), v(4.0, 5.0, 0), stl(Color(0.75, 0.77, 0.78)))
		part(L, "hemi", mp + v(0, 5.0, 0), v(4.0, 1.8, 0), stl(Color(0.75, 0.77, 0.78)))
		part(L, "cyl", mp + v(0, 5.6, 0), v(3.2, 0.1, 0), glo(Color(0.35, 1.0, 0.25), 2.2), Vector3.ZERO, false)
		bx(L, mp + v(0, 2.6, 2.02), v(0.4, 3.8, 0.04), glo(Color(0.35, 1.0, 0.25), 1.6), Vector3.ZERO, false)
		lab(L, mp + v(0, 4.4, 2.05), "MIXER %d" % (k + 1), Color(0.1, 0.1, 0.1), 0.006, Vector3.ZERO, 48)
	# Loopbrug langs de mengers
	var cw := wp(g, v(12.5, 6.2, -0.8))
	bx(L, cw, v(20.0, 0.12, 1.4), mt(Color(0.4, 0.4, 0.42)))
	for k in 11:
		rod(L, cw + v(-10.0 + k * 2.0, 0, 0.7), cw + v(-10.0 + k * 2.0, 1.1, 0.7), 0.05, mt(Color(0.85, 0.65, 0.1)), false)
	rod(L, cw + v(-10.0, 1.1, 0.7), cw + v(10.0, 1.1, 0.7), 0.06, mt(Color(0.85, 0.65, 0.1)), false)
	for k in 10:
		rod(L, cw + v(-10.0, 0, 0) + v(-k * 0.6, -k * 0.6, 0), cw + v(-10.0, 0, 0) + v(-k * 0.6 - 0.6, -k * 0.6, 0), 0.25, mt(Color(0.4, 0.4, 0.42)), false)
	for k in 4:
		var pp := wp(g, v(-22.0 + k * 3.0, 0.2, 11.0))
		bx(L, pp + v(0, 0.08, 0), v(2.2, 0.16, 2.2), wd(Color(0.6, 0.5, 0.35)), Vector3.ZERO, false)
		for q in 4:
			barrel(pp + v(-0.5 + (q % 2) * 1.0, 0.16, -0.5 + (q / 2) * 1.0), Color(0.15, 0.5, 0.25), false, k == 2 and q == 0, "VERDANT-7")
	forklift(wp(g, v(-6.0, 0.2, 9.0)), 200.0)
	var booth := sub(g, v(22.0, 0.2, 8.0), Vector3.ZERO)
	wall_x(booth, v(0, 0, 3.0), 8.0, 3.2, 0.15, ps(Color(0.85, 0.85, 0.8)), [[-3.0, 3.0, 1.0, 2.6]])
	wall_x(booth, v(-4.0, 0, 0), 6.0, 3.2, 0.15, ps(Color(0.85, 0.85, 0.8)), [[-1.5, -0.5, 0, 2.2]], 90.0)
	bx(booth, v(0, 3.3, 0), v(8.2, 0.2, 6.2), cn())
	desk(booth, v(0, 0, 1.6), 180.0, Color(0.3, 1.0, 0.4), "TANK 3\nPRESSURE: CRITICAL\n> _")
	desk(booth, v(2.6, 0, -1.6), 0.0, Color(1.0, 0.25, 0.15), "ALARM\nLEAK DETECTED")
	add_log("log04", wp(booth, v(-1.0, 0.85, 1.5)), 180.0, "Eng. Sami Okafor · day 40", [
		"Okafor, process engineering. Day forty.",
		"Leak in tank three. The stuff ran down the gutter into the river. Thousands of litres.",
		"The director says it's harmless, that it only affects plants. I don't believe him. I can already see the ants growing twice as big."])
	# Reuzenboom door het ingestorte dak
	giant_tree(wp(g, v(4.0, 0.2, 2.0)) - v(0, 0.2, 0), 46.0, 0.8, 0.9, false)
	# Grote letters op de gevel
	label(wp(g, v(0, 7.8, DZ * 0.5 + 0.25)), "MERIDIAN  ·  VERDANT-7 PROCESSING", Color(0.95, 0.95, 0.92), 0.022, 0.0, 0.0, false, 64)
	# Buiten: tankpark, pijpenbrug, schoorsteen, laadperron, vrachtwagens, hek
	var tx := c.x + 46.0
	for k in 4:
		var tpp := v(tx + (k % 2) * 12.0, 0, c.z - 14.0 + (k / 2) * 14.0)
		tpp.y = gy(tpp.x, tpp.z)
		vat(tpp, 4.2, 12.0, Color(0.75, 0.75, 0.72), Color(0.35, 1.0, 0.25), "TANK %d" % (k + 1))
		if k == 2:
			part(L, "cyl", tpp + v(-6.0, 0.05, 4.0), v(16.0, 0.03, 0), glo(Color(0.35, 1.0, 0.2), 1.6), Vector3.ZERO, false)
			particles(tpp + v(-4.0, 0.5, 3.0), v(5, 0.3, 4), 50, 3.0, v(0, 0.3, 0), Vector2(0.1, 0.4), [Color(0.5, 1.0, 0.3)], 0.15, 90.0)
			warn_triangle(tpp + v(-8.0, 0, 7.0), 30.0, "!", "LEAK TANK 3")
	var pr_y := y + 9.0
	for k in 5:
		var px := c.x + 28.0 + k * 4.0
		for sz: float in [-1.0, 1.0]:
			part(L, "box", v(px, (pr_y + y) * 0.5, c.z - 6.0 + sz * 1.5), v(0.35, pr_y - y, 0.35), ru())
		bx(L, v(px, pr_y, c.z - 6.0), v(0.4, 0.4, 3.6), ru(), Vector3.ZERO, false)
	for k in 3:
		pipe(v(c.x + 26.0, pr_y + 0.5 + k * 0.7, c.z - 6.0 - 1.0 + k), v(c.x + 46.0, pr_y + 0.5 + k * 0.7, c.z - 6.0 - 1.0 + k), 0.45,
			pick([mt(Color(0.75, 0.75, 0.72)), ru(), mt(Color(0.2, 0.45, 0.3))]))
	gapr("Pipe Bridge", 400, v(c.x + 36.0, y + 4.5, c.z - 6.0), v(3.0, 8.0, 2.6), v(0, 90, 0), true)
	var cp := v(c.x - 36.0, 0, c.z - 10.0)
	cp.y = gy(cp.x, cp.z)
	var ch := tube(L, cp + v(0, 17.0, 0), Vector3.ZERO, 2.6, 34.0, 16, 0.5, surf(Color(0.5, 0.25, 0.2), "plaster", 0.5), [] as Array)
	ch.position.y += 0.0
	# Opening onderaan de schoorsteen (een gat in de duigen): bouwen we als een poortje
	_chimney_opening(cp)
	for k in 6:
		part(L, "torus", cp + v(0, 4.0 + k * 5.5, 0), v(5.9, 0, 0.18), mt(Color(0.3, 0.3, 0.3)), Vector3.ZERO, false)
	particles(cp + v(0, 35.0, 0), v(1.5, 0.5, 1.5), 60, 6.0, v(0.4, 1.2, 0), Vector2(0.5, 1.5), [Color(0.6, 0.65, 0.6, 0.35)], 1.6, 20.0)
	gapr("Verdant Stack", 1500, cp + v(0, 28.0, 0), v(4.0, 4.0, 4.0), v(-90, 0, 0), false, true)
	truck(v(c.x - 14.0, gy(c.x - 14.0, c.z + 24.0), c.z + 24.0), 95.0, Color(0.85, 0.85, 0.8), true)
	truck(v(c.x + 12.0, gy(c.x + 12.0, c.z + 28.0), c.z + 28.0), 160.0, Color(0.2, 0.4, 0.3), false)
	for k in 3:
		_container(L, v(c.x - 30.0 + k * 3.0, gy(c.x - 30.0, c.z + 20.0), c.z + 22.0 + k * 0.3), v(0, 90 + rng.randf_range(-5, 5), 0), [Color(0.7, 0.2, 0.15), Color(0.15, 0.35, 0.6), Color(0.2, 0.45, 0.3)][k])
	for k in 4:
		var fa := v(c.x - 42.0 + k * 28.0, 0, c.z + 40.0)
		var fb_ := v(c.x - 42.0 + (k + 1) * 28.0, 0, c.z + 40.0)
		fa.y = gy(fa.x, fa.z)
		fb_.y = gy(fb_.x, fb_.z)
		if k != 1:
			fence(fa, fb_, 2.6, 0.25)
	signboard(v(c.x - 2.0, gy(c.x - 2.0, c.z + 43.0), c.z + 43.0), 0.0, "VERDANT-7 PROCESSING\nAUTHORIZED PERSONNEL ONLY", "corp", 4.0, 1.4, 1.2)
	warn_triangle(v(c.x + 6.0, gy(c.x + 6.0, c.z + 43.0), c.z + 43.0), 0.0, "!", "BIOHAZARD")
	particles(v(c.x, y + 4.0, c.z), v(40, 4, 25), 260, 8.0, v(0, 0.05, 0), Vector2(0.05, 0.25), [Color(0.6, 1.0, 0.4), Color(0.9, 1.0, 0.5)], 0.08, 180.0)
	gapr("Factory Run", 600, v(c.x + 8.0, y + 3.5, c.z), v(7.0, 6.0, 1.0), Vector3.ZERO, true)
	light(v(c.x + 12.0, y + 6.0, c.z - 3.0), Color(0.4, 1.0, 0.3), 3.0, 22.0)
	add_lore("factory", "The factory", v(c.x, y, c.z), 48.0, [
		"VERDANT-7. It's written on everything here.",
		"A growth accelerator. They wanted to end famine with it: crops in a week instead of a season.",
		"That green glow in the tanks... the stuff is still active after ten years."])


func _chimney_opening(cp: Vector3) -> void:
	# Lage poort in de schoorsteenvoet: hier vlieg je naar binnen
	bx(L, cp + v(0, 2.0, 2.9), v(3.4, 0.4, 1.0), cn(), Vector3.ZERO, false)


# =================================================================== ziekenhuis

func place_hospital(c: Vector3) -> void:
	default_moss = 0.35
	var y := gy(c.x, c.z)
	var g := sub(L, v(c.x, y, c.z), v(0, 15, 0))
	var wm := ps(Color(0.9, 0.92, 0.9))
	var teal := ps(Color(0.55, 0.75, 0.75))
	var LX := 40.0
	var DZ := 14.0
	var FH := 4.2
	bx(g, v(0, 0.1, 0), v(LX + 1, 0.2, DZ + 1), cn(Color(0.6, 0.6, 0.58)))
	# Begane grond: gang door het hele gebouw (open aan beide kopse kanten)
	wall_x(g, v(0, 0.2, DZ * 0.5), LX, FH, 0.25, wm, [[-2.5, 2.5, 0, 3.0], [-16.0, -12.0, 1.0, 3.0], [-8.0, -4.0, 1.0, 3.0], [6.0, 10.0, 1.0, 3.0], [13.0, 17.0, 1.0, 3.0]])
	wall_x(g, v(0, 0.2, -DZ * 0.5), LX, FH, 0.25, wm, [[-16.0, -12.0, 1.0, 3.0], [-6.0, -2.0, 1.0, 3.0], [6.0, 10.0, 1.0, 3.0], [13.0, 17.0, 1.0, 3.0]])
	for sx: float in [-1.0, 1.0]:
		wall_x(g, v(sx * LX * 0.5, 0.2, 0), DZ, FH, 0.25, wm, [[-1.5, 1.5, 0, 3.0]], 90.0)
	# Gangwanden met deuropeningen naar de kamers
	for sz: float in [-1.0, 1.0]:
		var ops: Array = []
		for k in 6:
			var dx := -17.0 + k * 6.6
			ops.append([dx, dx + 1.4, 0, 2.4])
		wall_x(g, v(0, 0.2, sz * 1.6), LX - 0.5, FH, 0.15, teal, ops)
		for k in 7:
			bx(g, v(-LX * 0.5 + k * (LX / 6.0), FH * 0.5 + 0.2, sz * (DZ * 0.25 + 0.8)), v(0.15, FH, DZ * 0.5 - 1.6), wm, Vector3.ZERO, true)
	# Kamers: bedden, gordijnen, infuuspalen, medicijnkast
	for sz: float in [-1.0, 1.0]:
		for k in 6:
			var rx := -LX * 0.5 + 3.3 + k * (LX / 6.0)
			var rz := sz * 4.6
			bed(g, v(rx - 0.8, 0.2, rz), 90.0 * sz, true, Color(0.6, 0.75, 0.8))
			if rng.randf() < 0.6:
				rod(g, v(rx - 2.2, 2.6, rz - 1.4), v(rx - 2.2, 2.6, rz + 1.4), 0.04, stl(), false)
				for q in 4:
					bx(g, v(rx - 2.2, 1.5, rz - 1.2 + q * 0.75), v(0.03, 2.0, 0.7), fb(Color(0.75, 0.85, 0.8), 0.3), v(0, rng.randf_range(-20, 20), 0), false)
			if rng.randf() < 0.5:
				shelf(g, v(rx + 1.6, 0.2, rz + sz * 1.6), 180.0 if sz > 0 else 0.0, true, 1.2, 1.6)
	# Lampen in de gang (één flikkert nog)
	for k in 8:
		bx(g, v(-LX * 0.5 + 2.5 + k * 5.0, FH + 0.05, 0), v(1.2, 0.08, 0.3), surf(Color(0.85, 0.95, 1.0, 1.0), "glowflicker" if k == 5 else "paint", 0.0), Vector3.ZERO, false)
	var fl := OmniLight3D.new()
	fl.light_color = Color(0.8, 0.95, 1.0)
	fl.light_energy = 1.5
	fl.omni_range = 7.0 * s
	fl.position = wp(g, v(-LX * 0.5 + 27.5, FH - 0.5, 0)) * s
	L.add_child(fl)
	add_log("log05", wp(g, v(-LX * 0.5 + 3.3 + 2 * (LX / 6.0) - 0.8, 1.0, 4.6)), 0.0, "Dr. Ines Marquez · day 52", [
		"Marquez, medical service. Day fifty-two.",
		"Nineteen patients. Fever, and green spots on the skin. Growth fever, the nurses call it.",
		"The spores are in the air now. I've asked for evacuation. The director says: wait a little longer."])
	# Verdieping
	bx(g, v(0, FH + 0.2, 0), v(LX, 0.3, DZ), cn(Color(0.7, 0.7, 0.68)))
	wall_x(g, v(0, FH + 0.35, DZ * 0.5), LX, FH, 0.25, wm, [[-17.0, -14.0, 1.0, 3.0], [-11.0, -8.0, 1.0, 3.0], [-5.0, -2.0, 1.0, 3.0], [2.0, 5.0, 1.0, 3.0], [8.0, 11.0, 1.0, 3.0], [14.0, 17.0, 1.0, 3.0]])
	wall_x(g, v(0, FH + 0.35, -DZ * 0.5), LX, FH, 0.25, wm, [[-17.0, -14.0, 1.0, 3.0], [-11.0, -8.0, 1.0, 3.0], [-5.0, -2.0, 1.0, 3.0], [2.0, 5.0, 1.0, 3.0], [8.0, 11.0, 1.0, 3.0], [14.0, 17.0, 1.0, 3.0]])
	for sx: float in [-1.0, 1.0]:
		wall_x(g, v(sx * LX * 0.5, FH + 0.35, 0), DZ, FH, 0.25, wm, [], 90.0)
	for sz: float in [-1.0, 1.0]:
		for k in 6:
			var wx := -15.5 + k * 6.25 + (0.0 if k < 3 else 0.5)
			window_frame(g, v(wx, FH + 0.35 + 2.0, sz * DZ * 0.5), 3.0, 2.0, pt(Color(0.85, 0.85, 0.82), 0.2), 0.5, false, 0.0 if sz > 0 else 180.0)
	# Dak met helikopterplatform en neergestorte helikopter
	bx(g, v(0, FH * 2 + 0.45, 0), v(LX + 0.6, 0.3, DZ + 0.6), cn(Color(0.6, 0.6, 0.58)))
	part(g, "cyl", v(8.0, FH * 2 + 0.62, 0), v(11.0, 0.04, 0), pt(Color(0.25, 0.28, 0.3), 0.3), Vector3.ZERO, false)
	part(g, "torus", v(8.0, FH * 2 + 0.66, 0), v(10.0, 0, 0.3), pt(Color(0.95, 0.85, 0.2), 0.2), Vector3.ZERO, false)
	lab(g, v(8.0, FH * 2 + 0.68, 0), "H", Color(0.95, 0.95, 0.95), 0.09, v(-90, 0, 0), 64)
	helicopter(wp(g, v(-11.0, FH * 2 + 0.6, 2.0)), gyaw(g) + 120.0, true)
	# Entree met luifel en rood kruis
	bx(g, v(0, 3.4, DZ * 0.5 + 2.0), v(8.0, 0.25, 4.0), cn(Color(0.75, 0.75, 0.72)))
	for sx: float in [-1.0, 1.0]:
		part(g, "cyl", v(sx * 3.6, 1.8, DZ * 0.5 + 3.7), v(0.3, 3.2, 0), stl())
	bx(g, v(0, FH + 2.5, DZ * 0.5 + 0.2), v(10.0, 1.1, 0.15), pt(Color(0.95, 0.95, 0.95), 0.2), Vector3.ZERO, false)
	lab(g, v(0, FH + 2.5, DZ * 0.5 + 0.3), "VIREO MEDICAL CENTER", Color(0.75, 0.1, 0.08), 0.0075, Vector3.ZERO, 64)
	for sz: float in [-1.0, 1.0]:
		var cz := sz * (DZ * 0.5 + 0.2)
		var crs := sub(g, v(-LX * 0.5 + 4.0, FH * 2 - 1.0, cz), v(0, 0.0 if sz > 0 else 180.0, 0))
		bx(crs, v(0, 0, 0), v(0.8, 2.6, 0.08), pt(Color(0.8, 0.1, 0.08), 0.1), Vector3.ZERO, false)
		bx(crs, v(0, 0, 0), v(2.6, 0.8, 0.08), pt(Color(0.8, 0.1, 0.08), 0.1), Vector3.ZERO, false)
	wall_vines(g, v(0, 0.2, DZ * 0.5 + 0.15), LX, FH * 2, 0.9)
	wall_vines(g, v(0, 0.2, -DZ * 0.5 - 0.15), LX, FH * 1.5, 0.7, 180.0)
	gapl(g, "Hospital Corridor", 800, v(0, 1.6, 0), v(1.0, 2.4, 2.8), v(0, 90, 0), true)
	# Quarantaine-tenten met plastic tunnel, hek, ambulance, borden
	var tents: Array = []
	for k in 6:
		var tp := wp(g, v(-16.0 + (k % 3) * 9.0, 0, DZ * 0.5 + 14.0 + (k / 3) * 9.0))
		tp.y = gy(tp.x, tp.z)
		_tent(tp, gyaw(g) + rng.randf_range(-6, 6), k)
		tents.append(tp)
	for k in 2:
		var a: Vector3 = tents[k]
		var b: Vector3 = tents[k + 1]
		rod(L, a + v(0, 1.2, 0), b + v(0, 1.2, 0), 2.0, glass(Color(0.85, 0.9, 0.9), 0.25), false)
	for k in 8:
		var bp := wp(g, v(rng.randf_range(-20, 20), 0, DZ * 0.5 + rng.randf_range(6, 30)))
		barrel(v(bp.x, gy(bp.x, bp.z), bp.z), Color(0.95, 0.75, 0.05), rng.randf() < 0.3, false, "BIOHAZARD")
	var fa := wp(g, v(-26.0, 0, DZ * 0.5 + 36.0))
	var fbp := wp(g, v(26.0, 0, DZ * 0.5 + 36.0))
	fa.y = gy(fa.x, fa.z)
	fbp.y = gy(fbp.x, fbp.z)
	fence(fa, fa.lerp(fbp, 0.42), 2.6, 0.2)
	fence(fa.lerp(fbp, 0.58), fbp, 2.6, 0.2)
	var qs := wp(g, v(0, 0, DZ * 0.5 + 37.0))
	signboard(v(qs.x, gy(qs.x, qs.z), qs.z), gyaw(g), "QUARANTINE\nDO NOT ENTER", "red", 3.2, 1.3, 1.2)
	var amb := wp(g, v(14.0, 0, DZ * 0.5 + 8.0))
	_ambulance(v(amb.x, gy(amb.x, amb.z), amb.z), gyaw(g) + 70.0)
	var wb := sub(L, wp(g, v(-6.0, 0.2, DZ * 0.5 + 5.0)), v(0, gyaw(g) + 10.0, 0))
	for sx: float in [-1.0, 1.0]:
		rod(wb, v(sx * 1.0, 0, 0), v(sx * 1.0, 2.2, 0), 0.06, stl(), false)
	bx(wb, v(0, 1.6, 0), v(2.2, 1.2, 0.05), pt(Color(0.95, 0.95, 0.95), 0.1), Vector3.ZERO, false)
	lab(wb, v(0, 1.6, 0.04), "PATIENTS: 19\nNEW TODAY: 4\nEVACUATION: ???", Color(0.1, 0.2, 0.6), 0.0045, Vector3.ZERO, 48)
	add_lore("hospital", "The hospital", v(c.x, y, c.z), 40.0, [
		"Quarantine. So they got sick.",
		"Growth fever, they call it in their reports. Spores in the lungs.",
		"I'm very glad you're a drone and not a person."])


func _tent(p: Vector3, yaw: float, k: int) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var canvas := fb(Color(0.9, 0.9, 0.86), 0.3)
	part(g, "prism", v(0, 1.4, 0), v(6.0, 2.8, 4.2), canvas, v(0, 90, 0))
	for sz: float in [-1.0, 1.0]:
		part(g, "prism", v(0, 1.4, sz * 3.0), v(0.05, 2.8, 4.2), canvas if sz < 0 else glass(Color(0.85, 0.9, 0.9), 0.3), v(0, 90, 0), false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 1.06, 1.5, 0), v(0.05, 0.6, 1.8), pt(Color(0.8, 0.1, 0.08), 0.0), v(0, 0, sx * 33.0), false)
		bx(g, v(sx * 1.06, 1.5, 0), v(0.05, 1.8, 0.6), pt(Color(0.8, 0.1, 0.08), 0.0), v(0, 0, sx * 33.0), false)
		for sz: float in [-1.0, 1.0]:
			rod(g, v(sx * 2.1, 0.05, sz * 2.4), v(sx * 3.2, 0, sz * 3.4), 0.03, fb(Color(0.8, 0.8, 0.75)), false)
	bed(g, v(-0.6, 0, -0.6), 0.0, true, Color(0.6, 0.75, 0.8))


func _ambulance(p: Vector3, yaw: float) -> void:
	var g := sub(L, p, v(0, yaw, rng.randf_range(-3, 3)))
	var w := pt(Color(0.92, 0.92, 0.9), 0.35)
	bx(g, v(0, 1.6, -0.6), v(2.3, 2.4, 4.6), w)
	bx(g, v(0, 1.2, 2.3), v(2.2, 1.6, 1.6), w)
	bx(g, v(0, 2.1, 2.9), v(2.0, 0.7, 0.05), glass(Color(0.3, 0.35, 0.35), 0.4), v(-20, 0, 0), false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 1.16, 1.4, -0.6), v(0.03, 0.3, 4.6), pt(Color(0.85, 0.12, 0.1), 0.1), Vector3.ZERO, false)
		bx(g, v(sx * 0.6, 2.86, 1.4), v(0.4, 0.15, 0.3), glass(Color(0.3, 0.5, 1.0), 0.7), Vector3.ZERO, false)
		var door := sub(g, v(sx * 1.1, 0.5, -2.9), v(0, sx * 100.0, 0))
		bx(door, v(-sx * 0.55, 1.2, 0), v(1.1, 2.2, 0.06), w)
	for z: float in [1.8, -2.0]:
		for sx: float in [-1.0, 1.0]:
			part(g, "cyl", v(sx * 1.05, 0.42, z), v(0.8, 0.3, 0), rb(), v(0, 0, 90))
	bx(g, v(0, 0.9, -1.0), v(0.6, 0.1, 1.9), fb(Color(0.3, 0.4, 0.5)), v(0, 0, 0), false)


# =================================================================== lab + kassen

func place_lab(c: Vector3) -> void:
	default_moss = 0.3
	var y := gy(c.x, c.z)
	var g := sub(L, v(c.x, y, c.z), v(0, -10, 0))
	var con := cn(Color(0.62, 0.63, 0.6))
	var LX := 30.0
	var DZ := 18.0
	var WH := 5.0
	bx(g, v(0, 0.1, 0), v(LX + 1, 0.2, DZ + 1), cn(Color(0.5, 0.5, 0.48)))
	wall_x(g, v(0, 0.2, DZ * 0.5), LX, WH, 0.35, con, [[-2.5, 2.5, 0, 3.4], [-12.0, -6.0, 1.2, 3.6], [6.0, 12.0, 1.2, 3.6]])
	wall_x(g, v(0, 0.2, -DZ * 0.5), LX, WH, 0.35, con, [[-12.0, -6.0, 1.2, 3.6], [-1.5, 1.5, 0, 3.0], [6.0, 12.0, 1.2, 3.6]])
	for sx: float in [-1.0, 1.0]:
		wall_x(g, v(sx * LX * 0.5, 0.2, 0), DZ, WH, 0.35, con, [[-4.0, 4.0, 1.2, 3.6]], 90.0)
	bx(g, v(0, WH + 0.35, 0), v(LX + 1.2, 0.35, DZ + 1.2), con)
	bx(g, v(0, WH + 0.6, 0), v(LX + 1.2, 0.2, 0.4), con, Vector3.ZERO, false)
	# Kapotte glazen schuifdeuren bij de ingang
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 2.0, 1.7, DZ * 0.5 + 0.05), v(1.0, 3.3, 0.05), glass(Color(0.6, 0.75, 0.8), 0.25), v(0, 0, sx * 4), false)
	lab(g, v(0, 4.2, DZ * 0.5 + 0.2), "MAIN LABORATORY  ·  PROJECT VERDANT", Color(0.92, 0.95, 1.0), 0.0085, Vector3.ZERO, 64)
	# Binnen: rij specimen-tanks, bureaus met computers, stellingen, whiteboard, bord "dagen zonder incident"
	var tank_cols := [Color(0.35, 1.0, 0.35), Color(0.3, 0.85, 1.0), Color(1.0, 0.4, 0.85)]
	for k in 6:
		specimen_tank(g, v(-12.0 + k * 4.8, 0.2, -5.5), tank_cols[k % 3], 2.4, k == 2 or k == 4)
	desk(g, v(-10.0, 0.2, 3.5), 180.0, Color(0.3, 1.0, 0.45), "GROWTH: x40\nSTABLE? NO")
	desk(g, v(-5.5, 0.2, 3.5), 180.0, Color(0.3, 1.0, 0.45), "SAMPLE 7\nGERMINATION 100%")
	desk(g, v(6.0, 0.2, 4.0), 160.0, Color(0, 0, 0))
	desk(g, v(10.5, 0.2, 2.5), 200.0, Color(0.3, 0.8, 1.0), "GREENHOUSE 2\nTEMP 41 C")
	shelf(g, v(-14.5, 0.2, 2.0), 90.0, true, 2.0, 2.2)
	shelf(g, v(14.5, 0.2, -1.0), -90.0, true, 2.0, 2.2)
	var wb := sub(g, v(0, 1.0, -DZ * 0.5 + 0.25), Vector3.ZERO)
	bx(wb, v(-7.0, 1.6, 0), v(5.0, 2.0, 0.06), pt(Color(0.95, 0.95, 0.95), 0.05), Vector3.ZERO, false)
	lab(wb, v(-7.0, 1.6, 0.05), "VERDANT-7\nseed + V7 = harvest in 6 days\nside effects: ???\n(don't show Halden)", Color(0.1, 0.25, 0.6), 0.0045, Vector3.ZERO, 48)
	bx(wb, v(7.0, 1.8, 0), v(4.0, 1.4, 0.06), pt(Color(0.15, 0.25, 0.2), 0.0), Vector3.ZERO, false)
	lab(wb, v(7.0, 1.8, 0.05), "DAYS WITHOUT\nINCIDENT:  0", Color(0.95, 0.95, 0.9), 0.0065, Vector3.ZERO, 64)
	add_log("log07", wp(g, v(-5.5, 1.1, 3.0)), 0.0, "Director A. Halden · day 1", [
		"Director Halden. Day one of the field trial.",
		"Project VERDANT is a success. Wheat in six days, rice in eight.",
		"In a year, hunger will be something from the history books. And this island... this island will be the garden of the world."])
	light(wp(g, v(0, 3.5, -2.0)), Color(0.5, 1.0, 0.6), 2.0, 14.0)
	# Schotelantenne en mast op het dak
	var dish := sub(g, v(9.0, WH + 0.7, -4.0), v(-35, 30, 0))
	part(dish, "hemi", v(0, 1.4, 0), v(5.0, 1.2, 0), mt(Color(0.85, 0.85, 0.82), 0.4), v(180, 0, 0), false)
	rod(dish, v(0, 0, 0), v(0, 1.0, 0), 0.4, mt(Color(0.5, 0.5, 0.5)), true)
	rod(dish, v(0, 1.0, 0), v(0, 2.6, 0), 0.06, mt(Color(0.5, 0.5, 0.5)), false)
	rod(g, v(-11.0, WH + 0.7, -6.0), v(-11.0, WH + 12.0, -6.0), 0.2, stl(), true)
	part(g, "sphere", v(-11.0, WH + 12.2, -6.0), v(0.35, 0.35, 0), glo(Color(1, 0.15, 0.1), 3.0), Vector3.ZERO, false)
	solar_panel(wp(g, v(-4.0, WH + 0.7, 2.0)), gyaw(g), 25.0)
	solar_panel(wp(g, v(-1.0, WH + 0.7, 2.0)), gyaw(g), 25.0)
	generator(wp(g, v(LX * 0.5 + 3.0, 0.2, 4.0)), gyaw(g) + 90.0)
	# Drie kassen (koepels) achter het lab; de grootste is opengebarsten door reuzenbloemen
	for k in 3:
		var kp := wp(g, v(-13.0 + k * 13.0, 0, -DZ * 0.5 - 13.0))
		kp.y = gy(kp.x, kp.z)
		_greenhouse(kp, 8.0 if k != 1 else 10.0, k == 1, k)
	add_lore("lab", "The lab", v(c.x, y, c.z), 40.0, [
		"The main lab. This is where it started.",
		"Look at those greenhouses... the plants grew right through the glass.",
		"Days without incident: zero. Someone had a sense of humour."])


func _greenhouse(p: Vector3, r: float, burst: bool, k: int) -> void:
	var g := sub(L, p, Vector3.ZERO)
	var frame := mt(Color(0.85, 0.87, 0.85), 0.3)
	part(g, "cyl", v(0, 0.3, 0), v(r * 2.1, 0.6, 0), cn())
	# Ribben (meridianen) en ringen
	for q in 12:
		var a := TAU * q / 12.0
		var prev := v(cos(a) * r, 0.6, sin(a) * r)
		for t in range(1, 7):
			var ph := t / 6.0 * PI * 0.5
			var pnt := v(cos(a) * r * cos(ph), 0.6 + r * sin(ph), sin(a) * r * cos(ph))
			rod(g, prev, pnt, 0.12, frame, false)
			prev = pnt
	for t in range(1, 5):
		var ph := t / 6.0 * PI * 0.5
		part(g, "torus", v(0, 0.6 + r * sin(ph), 0), v(r * 2.0 * cos(ph), 0, 0.08), frame, Vector3.ZERO, false)
	# Glas (koepel), met gaten als hij kapot is
	if not burst:
		part(g, "hemi", v(0, 0.6, 0), v(r * 2.0, r * 2.0, 0), glass(Color(0.7, 0.85, 0.8), 0.18), Vector3.ZERO, false)
	else:
		for q in 18:
			var a := rng.randf() * TAU
			var ph := rng.randf_range(0.1, 0.9) * PI * 0.5
			var pnt := v(cos(a) * r * cos(ph), 0.6 + r * sin(ph), sin(a) * r * cos(ph))
			bx(g, pnt, v(1.6, 1.6, 0.03), glass(Color(0.7, 0.85, 0.8), 0.2), Basis.looking_at(pnt.normalized()).get_euler() * (180.0 / PI), false)
	# Planten binnen: bedden met gloeiende kiemplanten
	for q in 3:
		bx(g, v(-r * 0.5 + q * r * 0.5, 0.5, 0), v(1.2, 0.5, r * 1.2), wd(Color(0.45, 0.35, 0.25)), Vector3.ZERO, false)
		for e in 5:
			part(g, "sphere", v(-r * 0.5 + q * r * 0.5, 0.9, -r * 0.5 + e * r * 0.25), v(0.4, 0.5, 0), glo(Color(0.5, 1.0, 0.4), 0.8), Vector3.ZERO, false)
	if burst:
		# Reuzenbloemen: dikke stelen die door de koepel breken, magenta bloemen met gloeiend hart
		for q in 5:
			var base := v(rng.randf_range(-r * 0.4, r * 0.4), 0.6, rng.randf_range(-r * 0.4, r * 0.4))
			var top := base + v(rng.randf_range(-4, 4), rng.randf_range(r + 3.0, r + 9.0), rng.randf_range(-4, 4))
			var mid := base.lerp(top, 0.5) + v(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
			rod(g, base, mid, 0.8, lf(Color(0.3, 0.55, 0.22)), true)
			rod(g, mid, top, 0.6, lf(Color(0.3, 0.55, 0.22)), true)
			for e in 3:
				part(g, "sphere", base.lerp(top, 0.3 + e * 0.2) + v(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), v(3.0, 0.5, 1.6), lf(Color(0.25, 0.5, 0.18)), v(rng.randf_range(-30, 30), rng.randf_range(0, 180), 0), false)
			var fc: Color = pick([Color(0.95, 0.3, 0.75), Color(0.75, 0.35, 1.0), Color(1.0, 0.45, 0.5)])
			for e in 7:
				var a := TAU * e / 7.0
				part(g, "sphere", top + v(cos(a) * 1.6, 0.2, sin(a) * 1.6), v(2.4, 0.4, 1.4), pt(fc, 0.0), v(0, -rad_to_deg(a), 15), false)
			part(g, "sphere", top + v(0, 0.4, 0), v(1.4, 1.0, 0), glo(Color(1.0, 0.9, 0.4), 2.5), Vector3.ZERO, false)
		particles(v(p.x, p.y + r + 6.0, p.z), v(r, 3, r), 120, 6.0, v(0, -0.05, 0), Vector2(0.1, 0.3), [Color(1.0, 0.8, 0.4), Color(1.0, 0.5, 0.9)], 0.1, 180.0)
		gapr("Greenhouse Burst", 500, p + v(0, r * 0.55, 0), v(r * 0.8, r * 0.5, r * 0.8), v(90, 0, 0), true)
	light(p + v(0, 3.0, 0), Color(0.6, 1.0, 0.5), 1.5, r * 1.5)


# =================================================================== reuzenwoud + boomhut

func place_woods(c: Vector3) -> void:
	default_moss = 0.6
	var trees: Array = []
	var spots := [v(-18, 0, 8), v(16, 0, -6), v(-4, 0, -26), v(30, 0, 22), v(-36, 0, -14), v(6, 0, 34), v(-30, 0, 30), v(34, 0, -30), v(-12, 0, -50)]
	for k in spots.size():
		var tp: Vector3 = c + spots[k]
		tp.y = gy(tp.x, tp.z)
		var ht := rng.randf_range(58, 82)
		var pts := giant_tree(tp, ht, rng.randf_range(0.9, 1.15), 1.0)
		trees.append({p = tp, pts = pts, h = ht})
	# Boomhut-station tussen de eerste drie bomen, op ~32 hoog
	var deck_h := 32.0
	var decks: Array = []
	for k in 3:
		var t: Dictionary = trees[k]
		var ctr := _trunk_at(t.pts, t.p.y + deck_h)
		decks.append(ctr)
		var r := 5.5 if k == 0 else 4.0
		var dg := sub(L, ctr, v(0, rng.randf_range(0, 360), 0))
		for q in 8:
			var a := TAU * q / 8.0
			bx(dg, v(cos(a) * r * 0.62, 0, sin(a) * r * 0.62), v(r * 0.78, 0.18, r * 0.62), wd(Color(0.5, 0.38, 0.25), 0.4), v(0, -rad_to_deg(a), 0))
			rod(dg, v(cos(a) * r, 0, sin(a) * r), v(cos(a) * r, 1.1, sin(a) * r), 0.1, wd(Color(0.4, 0.3, 0.2)), false)
			var a2 := TAU * (q + 1) / 8.0
			rod(dg, v(cos(a) * r, 1.1, sin(a) * r), v(cos(a2) * r, 1.1, sin(a2) * r), 0.08, wd(Color(0.4, 0.3, 0.2)), false)
			rod(dg, v(cos(a) * r * 0.9, -0.1, sin(a) * r * 0.9), v(cos(a) * r * 0.3, -3.0, sin(a) * r * 0.3), 0.18, wd(Color(0.38, 0.28, 0.18)), false)
		# Lantaarns
		for q in 3:
			var a := TAU * q / 3.0 + 0.4
			part(dg, "sphere", v(cos(a) * r, 1.6, sin(a) * r), v(0.35, 0.45, 0), glo(Color(1.0, 0.6, 0.25), 2.5), Vector3.ZERO, false)
		lamp(ctr + v(0, 2.0, 0), Color(1.0, 0.65, 0.3), 1.8, 10.0)
		if k == 0:
			_tree_hut(dg, r)
	# Touwbruggen tussen de platformen
	for k in 3:
		var a: Vector3 = decks[k]
		var b: Vector3 = decks[(k + 1) % 3]
		_rope_bridge(a, b, 4.5)
	add_log("log08", decks[0] + v(1.5, 0.3, 1.5), 0.0, "Eng. Sami Okafor · day 210", [
		"Okafor. Day two hundred and ten.",
		"There are no spores up here. We live in the trees now, twenty-eight of us.",
		"Every morning the ground is a little further away. The trees just carry us up with them."])
	add_lore("woods", "The giant woods", c, 60.0, [
		"These... these trees are ten years old at most. That's impossible.",
		"A normal tree takes a thousand years to grow this big.",
		"Try flying between the branches. Carefully."])
	add_lore("treehouse", "The treehouse", decks[0], 14.0, [
		"Someone lived up here. For a long time.",
		"Tally marks on the planks... hundreds of days.",
		"Wait. That fire is still burning. That fire is still burning!"], decks[0].y - 6.0, decks[0].y + 12.0)
	gapr("Rope Bridge", 400, (decks[0] + decks[1]) * 0.5 - v(0, 2.5, 0), v(2.0, 3.0, 6.0), v(0, rad_to_deg(atan2(decks[1].x - decks[0].x, decks[1].z - decks[0].z)), 0), true)
	# Gloeiende paddenstoelen en sporen op de bosbodem
	for k in 40:
		var mp := c + v(rng.randf_range(-55, 55), 0, rng.randf_range(-60, 50))
		mp.y = gy(mp.x, mp.z)
		var ms := rng.randf_range(0.4, 1.4)
		part(L, "cyl", mp + v(0, ms * 0.4, 0), v(ms * 0.25, ms * 0.8, 0), pt(Color(0.9, 0.88, 0.8), 0.0), Vector3.ZERO, false)
		part(L, "hemi", mp + v(0, ms * 0.75, 0), v(ms, ms * 0.7, 0), glo(pick([Color(0.3, 0.8, 1.0), Color(0.4, 1.0, 0.8), Color(0.7, 0.5, 1.0)]), 1.4), Vector3.ZERO, false)
	particles(c + v(0, gy(c.x, c.z) + 10.0, 0), v(55, 10, 55), 400, 10.0, v(0, 0.03, 0), Vector2(0.05, 0.2), [Color(0.7, 1.0, 0.6), Color(1.0, 0.95, 0.6)], 0.09, 180.0)


func _trunk_at(pts: Array, y: float) -> Vector3:
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		if y >= a.y and y <= b.y:
			return a.lerp(b, (y - a.y) / maxf(b.y - a.y, 0.01))
	return pts[pts.size() - 1]


func _tree_hut(dg: Node3D, r: float) -> void:
	var hut := sub(dg, v(0, 0.1, 0), Vector3.ZERO)
	var pl_ := wd(Color(0.55, 0.42, 0.28), 0.5)
	wall_x(hut, v(0, 0, r * 0.55), r * 1.1, 2.4, 0.12, pl_, [[-0.4, 0.4, 0, 2.0]])
	wall_x(hut, v(0, 0, -r * 0.55), r * 1.1, 2.4, 0.12, pl_, [[-1.2, 0.0, 0.9, 1.8]])
	bx(hut, v(0, 2.9, 0), v(r * 1.4, 0.15, r * 1.4), wd(Color(0.6, 0.5, 0.3), 0.7), v(10, 0, 0))
	for q in 12:
		bx(hut, v(rng.randf_range(-r * 0.6, r * 0.6), 3.05, rng.randf_range(-r * 0.6, r * 0.6)), v(r * 0.6, 0.12, 0.4), lf(Color(0.55, 0.5, 0.25)), v(10, rng.randf_range(0, 180), 0), false)
	# Turflijsten
	lab(hut, v(0, 1.5, r * 0.55 + 0.08), "IIII IIII IIII IIII IIII IIII\nIIII IIII IIII IIII IIII IIII\nIIII IIII IIII IIII III", Color(0.15, 0.1, 0.05), 0.0035, Vector3.ZERO, 48)
	# Hangmat, kampvuurtje in een ton, voorraad
	rod(hut, v(-r * 0.4, 1.5, -r * 0.3), v(r * 0.4, 1.3, -r * 0.2), 0.5, fb(Color(0.7, 0.4, 0.25), 0.2), false)
	part(hut, "cyl", v(r * 0.75, 0.4, r * 0.75), v(0.6, 0.8, 0), ru())
	fire(wp(hut, v(r * 0.75, 0.9, r * 0.75)), 0.6)
	for q in 3:
		bx(hut, v(-r * 0.5 + q * 0.5, 0.3, r * 0.3), v(0.4, 0.5, 0.4), wd(Color(0.5, 0.4, 0.28)), v(0, rng.randf_range(0, 40), 0), false)


func _rope_bridge(a: Vector3, b: Vector3, sag: float) -> void:
	var n := int(a.distance_to(b) / 0.6)
	var yaw := rad_to_deg(atan2(b.x - a.x, b.z - a.z))
	var side := Vector3(b.z - a.z, 0, -(b.x - a.x)).normalized()
	var prev_l := a + side * 0.7 + v(0, 1.1, 0)
	var prev_r := a - side * 0.7 + v(0, 1.1, 0)
	for k in range(1, n):
		var t := float(k) / n
		var pnt := a.lerp(b, t) - v(0, sag * 4.0 * t * (1.0 - t), 0)
		bx(L, pnt, v(1.3, 0.08, 0.35), wd(Color(0.5, 0.4, 0.28), 0.3), v(0, yaw + 90.0 + rng.randf_range(-4, 4), 0), k % 3 == 0)
		var l := pnt + side * 0.7 + v(0, 1.1, 0)
		var r := pnt - side * 0.7 + v(0, 1.1, 0)
		rod(L, prev_l, l, 0.05, fb(Color(0.65, 0.55, 0.4), 0.2), false)
		rod(L, prev_r, r, 0.05, fb(Color(0.65, 0.55, 0.4), 0.2), false)
		if k % 2 == 0:
			rod(L, pnt + side * 0.65, l, 0.03, fb(Color(0.65, 0.55, 0.4), 0.2), false)
			rod(L, pnt - side * 0.65, r, 0.03, fb(Color(0.65, 0.55, 0.4), 0.2), false)
		prev_l = l
		prev_r = r


# =================================================================== radiomast

func place_radio(c: Vector3) -> void:
	default_moss = 0.15
	var y := gy(c.x, c.z)
	var g := sub(L, v(c.x, y, c.z), Vector3.ZERO)
	var H := 52.0
	var red := pt(Color(0.85, 0.15, 0.1), 0.0)
	var white := pt(Color(0.92, 0.92, 0.9), 0.0)
	# Vakwerkmast (driehoek), rood-wit per sectie
	var secs := 13
	for k in secs:
		var y0 := k * H / secs
		var y1 := (k + 1) * H / secs
		var r0 := lerpf(2.2, 0.8, float(k) / secs)
		var r1 := lerpf(2.2, 0.8, float(k + 1) / secs)
		var m := red if k % 2 == 0 else white
		for q in 3:
			var a := TAU * q / 3.0
			var a2 := TAU * (q + 1) / 3.0
			rod(g, v(cos(a) * r0, y0, sin(a) * r0), v(cos(a) * r1, y1, sin(a) * r1), 0.16, m, true)
			rod(g, v(cos(a) * r0, y0, sin(a) * r0), v(cos(a2) * r1, y1, sin(a2) * r1), 0.07, m, false)
			rod(g, v(cos(a) * r1, y1, sin(a) * r1), v(cos(a2) * r1, y1, sin(a2) * r1), 0.07, m, false)
	# Platform, schotels, knipperlichten
	part(g, "cyl", v(0, H * 0.6, 0), v(3.2, 0.1, 0), mt(Color(0.4, 0.4, 0.4)), Vector3.ZERO, false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var ds := sub(g, v(cos(a) * 1.6, H * 0.6 + 1.2, sin(a) * 1.6), v(0, -rad_to_deg(a) + 90.0, 0))
		part(ds, "hemi", v(0, 0, 0.3), v(1.6, 0.5, 0), mt(Color(0.85, 0.85, 0.82)), v(-90, 0, 0), false)
	for hh: float in [H * 0.33, H * 0.66, H]:
		part(g, "sphere", v(0, hh + 0.3, 0), v(0.5, 0.5, 0), surf(Color(1.0, 0.12, 0.08, 1.0), "glowflicker", 0.0), Vector3.ZERO, false)
	var blink := OmniLight3D.new()
	blink.light_color = Color(1.0, 0.15, 0.1)
	blink.light_energy = 3.0
	blink.omni_range = 12.0 * s
	blink.position = v(c.x, y + H + 0.5, c.z) * s
	L.add_child(blink)
	part(g, "cyl", v(0, H + 3.0, 0), v(0.12, 6.0, 0), stl(), Vector3.ZERO, false)
	# Tuidraden naar ankers
	for k in 3:
		var a := TAU * k / 3.0 + PI / 3.0
		var anc := v(cos(a) * 26.0, 0, sin(a) * 26.0)
		anc.y = gy(c.x + anc.x, c.z + anc.z) - y
		bx(g, anc + v(0, 0.3, 0), v(1.2, 0.6, 1.2), cn())
		for hh: float in [H * 0.4, H * 0.8]:
			rod(g, anc + v(0, 0.6, 0), v(cos(a) * 1.4, hh, sin(a) * 1.4), 0.05, mt(Color(0.2, 0.2, 0.2), 0.0), false)
	pole_zone(v(c.x, y, c.z), H, 2.0)
	# Zenderhuisje: deur open, radio-apparatuur gloeit nog, zonnepanelen
	var hut := sub(L, v(c.x + 9.0, gy(c.x + 9.0, c.z + 6.0), c.z + 6.0), v(0, -20, 0))
	var hm := cn(Color(0.7, 0.7, 0.66))
	wall_x(hut, v(0, 0, 2.5), 6.0, 3.0, 0.3, hm, [[-0.6, 0.6, 0, 2.2], [1.4, 2.6, 1.2, 2.2]])
	wall_x(hut, v(0, 0, -2.5), 6.0, 3.0, 0.3, hm)
	wall_x(hut, v(3.0, 0, 0), 5.0, 3.0, 0.3, hm, [[-0.6, 0.6, 1.2, 2.2]], 90.0)
	wall_x(hut, v(-3.0, 0, 0), 5.0, 3.0, 0.3, hm, [], 90.0)
	bx(hut, v(0, 3.15, 0), v(6.6, 0.3, 5.6), cn(Color(0.55, 0.55, 0.52)))
	var rack := sub(hut, v(-1.5, 0, -1.9), Vector3.ZERO)
	bx(rack, v(0, 0.9, 0), v(2.2, 1.8, 0.6), mt(Color(0.25, 0.27, 0.25)))
	for k in 12:
		bx(rack, v(-0.9 + (k % 6) * 0.36, 1.0 + (k / 6) * 0.5, 0.31), v(0.1, 0.1, 0.02), glo(pick([Color(1, 0.3, 0.2), Color(0.3, 1, 0.4), Color(1, 0.8, 0.2)]), 1.2), Vector3.ZERO, false)
	bx(rack, v(0.4, 1.4, 0.31), v(0.8, 0.4, 0.02), glo(Color(0.3, 1.0, 0.5), 1.0), Vector3.ZERO, false)
	lab(rack, v(0.4, 1.4, 0.33), "TX 118.4\nLOOP 1/1", Color(0.6, 1.0, 0.7), 0.0018, Vector3.ZERO, 40)
	desk(hut, v(1.0, 0, -1.7), 0.0, Color(0.3, 1.0, 0.5), "DO NOT LAND\nDO NOT LAND")
	light(wp(hut, v(0, 2.0, 0)), Color(0.5, 1.0, 0.6), 1.2, 6.0)
	for k in 3:
		solar_panel(v(c.x - 8.0 + k * 2.4, gy(c.x - 8.0 + k * 2.4, c.z + 10.0), c.z + 10.0), 180.0, 35.0)
	generator(v(c.x + 14.0, gy(c.x + 14.0, c.z - 2.0), c.z - 2.0), 60.0)
	signboard(v(c.x + 5.0, gy(c.x + 5.0, c.z + 14.0), c.z + 14.0), 160.0, "EMERGENCY BEACON\nDO NOT SWITCH OFF", "warn", 2.8, 1.2, 1.0)
	add_log("log09", wp(hut, v(1.0, 0.85, -1.6)), 0.0, "Director A. Halden · day 70", [
		"Halden. Day seventy.",
		"I've switched on the emergency signal. On all frequencies: do not land. Do not land.",
		"No one may come onto or leave this island until we have an antidote. I'm sorry. I'm truly sorry."])
	add_lore("radio", "The radio mast", v(c.x, y, c.z), 32.0, [
		"There it is: the source of the signal. It's still transmitting, on solar panels.",
		"'Do not land. Do not land.' For ten years, every night.",
		"Fly a lap around that mast. The view must be amazing."])


# =================================================================== waterval, grot en bunker

func place_cave_and_bunker(top_y: float) -> void:
	default_moss = 0.5
	var rock := rk(Color(0.42, 0.4, 0.37), 0.4)
	var rock_d := rk(Color(0.3, 0.29, 0.27), 0.3)
	var X := CAVE_X
	var F := CAVE_FLOOR
	var CH := 8.0
	# Rotsblok dat het gat in het terrein boven de grot dicht maakt
	bx(L, v(X, (F + CH + top_y) * 0.5 + 0.3, -478.0), v(12.4, top_y - F - CH + 0.6, 6.2), rock)
	for k in 10:
		part(L, "sphere", v(X + rng.randf_range(-6, 6), top_y + rng.randf_range(-0.5, 0.8), -478.0 + rng.randf_range(-3, 3)), v(rng.randf_range(2.5, 4.5), rng.randf_range(1.2, 2.2), 0), rock, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		bx(L, v(X + sx * 5.6, F + CH * 0.5, -478.0), v(1.2, CH + 0.4, 6.2), rock)
	bx(L, v(X, F - 2.0, -473.5), v(12.4, 4.0, 3.2), rock_d)
	# Tunnel de berg in (ruwe rotswanden)
	var tz0 := -475.0
	var tz1 := -505.0
	bx(L, v(X, F - 0.3, (tz0 + tz1) * 0.5), v(9.0, 0.6, tz0 - tz1), rock_d)
	bx(L, v(X, F + CH + 0.5, (tz0 + tz1) * 0.5), v(12.0, 1.0, tz0 - tz1), rock)
	for sx: float in [-1.0, 1.0]:
		bx(L, v(X + sx * 5.5, F + CH * 0.5, (tz0 + tz1) * 0.5), v(2.0, CH + 1.0, tz0 - tz1), rock)
	for k in 26:
		var z := rng.randf_range(tz1 + 2, tz0 - 2)
		var sx: float = pick([-1.0, 1.0])
		part(L, "sphere", v(X + sx * 4.4, F + rng.randf_range(0.5, CH - 1.0), z), v(rng.randf_range(1.2, 2.6), rng.randf_range(1.0, 2.2), 0), pick([rock, rock_d]), Vector3.ZERO, false)
	# Lichtgevende kristallen en zwammen in de grot
	for k in 22:
		var z := rng.randf_range(tz1 + 1, tz0 - 1)
		var sx: float = pick([-1.0, 1.0])
		part(L, "cone", v(X + sx * rng.randf_range(3.0, 4.2), F + rng.randf_range(0.2, CH - 0.5), z), v(0.4, rng.randf_range(0.8, 1.8), 0),
			glo(pick([Color(0.3, 0.85, 1.0), Color(0.5, 1.0, 0.85), Color(0.7, 0.5, 1.0)]), 2.2), v(rng.randf_range(-40, 40), 0, sx * rng.randf_range(20, 70)), false)
	light(v(X, F + 4.0, -485.0), Color(0.4, 0.85, 1.0), 2.0, 14.0)
	light(v(X, F + 4.0, -498.0), Color(0.5, 0.9, 1.0), 1.6, 12.0)
	gapr("Secret Cave", 1200, v(X, F + 3.8, -477.5), v(8.0, 6.5, 1.5), Vector3.ZERO, false, true)
	add_log("log10", v(X + 3.0, F + 0.05, -499.0), -90.0, "Dr. Ines Marquez · day 75", [
		"Marquez. Day seventy-five.",
		"The director has a bunker that isn't on any blueprint. Behind the waterfall!",
		"We're going down with whoever is left. The air is clean down there. Or so he says."])
	add_lore("cave", "The secret cave", v(X, F + 4.0, -488.0), 14.0, [
		"Wait... there's something behind the waterfall. A cave!",
		"And that tunnel goes on. Concrete. This isn't on any map."])
	# De waterval zelf (voor de grot), meer en nevel
	var wf := ShaderMaterial.new()
	wf.shader = WATERFALL_SH
	wf.set_shader_parameter("inv_scale", 1.0 / s)
	for k in 5:
		var wx := X - 6.0 + k * 3.0
		var sheet := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = v(3.2, top_y - F + 1.5, 0.3) * s
		bm.material = wf
		sheet.mesh = bm
		sheet.position = v(wx, (top_y + F) * 0.5 - 0.5, -474.0 + sin(k * 1.7) * 0.25) * s
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		L.add_child(sheet)
	particles(v(X, F + 1.0, -470.0), v(8, 1.0, 3), 200, 2.5, v(0, 0.4, 0), Vector2(0.5, 2.5), [Color(0.9, 0.95, 1.0, 0.55)], 0.7, 70.0)
	particles(v(X, (top_y + F) * 0.5, -473.6), v(7, (top_y - F) * 0.5, 0.3), 160, 1.6, v(0, -12.0, 0), Vector2(0.5, 1.5), [Color(0.85, 0.95, 1.0, 0.7)], 0.3, 15.0, Vector3.DOWN)
	add_lore("falls", "The waterfall", v(X, F + 8.0, -462.0), 30.0, [
		"What a waterfall. Up there is a plateau, right up against the volcano.",
		"Take a good look at the bottom of the water. See that blue light?"])
	_bunker()


func _bunker() -> void:
	default_moss = 0.12
	var con := cn(Color(0.5, 0.52, 0.48))
	var con_d := cn(Color(0.38, 0.4, 0.37))
	var X := CAVE_X
	var F := CAVE_FLOOR
	# Explosiedeur (rond, half open) aan het eind van de grot
	var dz := -506.0
	wall_x(L, v(X, F - 0.5, dz), 12.0, 9.0, 1.2, con, [[-3.5, 3.5, 0.5, 7.5]])
	part(L, "torus", v(X, F + 4.0, dz + 0.65), v(7.6, 0, 0.5), mt(Color(0.55, 0.45, 0.2)), v(90, 0, 0), false)
	var door := sub(L, v(X + 3.6, F + 4.0, dz - 0.3), v(0, -70, 0))
	part(door, "cyl", v(-3.4, 0, 0), v(6.8, 1.2, 0), mt(Color(0.6, 0.5, 0.25)), v(90, 0, 0))
	for k in 6:
		part(door, "cyl", v(-3.4 + cos(k * 1.05) * 2.6, sin(k * 1.05) * 2.6, 0.65), v(0.5, 0.2, 0), stl(), v(90, 0, 0), false)
	part(door, "torus", v(-3.4, 0, 0.75), v(2.0, 0, 0.12), mt(Color(0.8, 0.15, 0.1)), v(90, 0, 0), false)
	label(v(X, F + 8.3, dz + 0.65), "STATION 6  ·  SHELTER", Color(0.95, 0.85, 0.2), 0.008, 0.0, 0.0, false, 64)
	gapr("Blast Door", 500, v(X, F + 4.0, dz), v(6.0, 6.0, 1.5), Vector3.ZERO, false)
	# Hellende gang naar beneden (z -507 .. -545, y F .. -6)
	var za := -507.0
	var zb := -545.0
	var ya := F
	var yb := HUB.y
	var ang := rad_to_deg(atan2(ya - yb, za - zb))
	var ln := Vector2(za - zb, ya - yb).length()
	var mid := v(X, (ya + yb) * 0.5, (za + zb) * 0.5)
	var ramp := sub(L, mid, v(-ang, 0, 0))
	bx(ramp, v(0, -0.3, 0), v(8.0, 0.6, ln + 1.0), con_d)
	bx(ramp, v(0, 7.3, 0), v(9.0, 0.6, ln + 1.0), con)
	for sx: float in [-1.0, 1.0]:
		bx(ramp, v(sx * 4.3, 3.5, 0), v(0.6, 8.0, ln + 1.0), con)
	var steps := int(ln / 0.6)
	for k in steps:
		bx(ramp, v(-2.5, 0.05, -ln * 0.5 + k * 0.6), v(2.4, 0.1, 0.1), stl(Color(0.75, 0.65, 0.2)), v(0, 0, 0), false)
	for k in 6:
		var lz := -ln * 0.5 + 3.0 + k * (ln - 6.0) / 5.0
		bx(ramp, v(0, 6.9, lz), v(1.6, 0.1, 0.4), surf(Color(1.0, 0.7, 0.35, 1.0), "glowflicker" if k % 2 == 0 else "glow", 0.0), Vector3.ZERO, false)
		rod(ramp, v(4.0, 6.0, lz - 2.0), v(4.0, 6.0, lz + 2.0), 0.25, mt(Color(0.2, 0.35, 0.25)), false)
	for k in 3:
		lamp(wp(ramp, v(0, 5.5, -ln * 0.5 + 5.0 + k * (ln - 10.0) / 2.0)), Color(1.0, 0.65, 0.3), 1.6, 12.0)
	label(wp(ramp, v(3.95, 4.0, ln * 0.4)), "↓  STATION 6", Color(0.95, 0.85, 0.2), 0.008, -90.0, 0.0, false, 64)
	# Controlekamer (hub)
	var hx := HUB.x
	var hy := HUB.y
	var hz := HUB.z
	_room(v(hx, hy, hz), 28.0, 18.0, 8.0, con, con_d, {"s": [-4.5, 4.5], "n": [-3.0, 3.0], "w": [-3.0, 3.0], "e": [-3.0, 3.0]})
	for k in 4:
		desk(L, v(hx - 9.0 + k * 6.0, hy, hz + 2.0), 180.0, Color(0.3, 1.0, 0.45), ["STATION 6\nAIR: CLEAN", "GROWTH OUTSIDE\n+3%/DAY", "ANTIDOTE\nTRIAL 14: OK", "DOOR 3\nLOCKED"][k])
	# Grote kaart van het eiland op de muur + statusbord
	var mp := v(hx, hy + 4.5, hz - 8.8)
	bx(L, mp, v(10.0, 5.0, 0.1), pt(Color(0.12, 0.2, 0.25), 0.0), Vector3.ZERO, false)
	part(L, "cyl", mp + v(0, 0, 0.08), v(7.0, 0.02, 0), pt(Color(0.35, 0.55, 0.3), 0.0), v(90, 0, 0), false)
	for q: Array in [[v(0.3, 1.2, 0), "VOLCANO"], [v(-2.4, 0.6, 0), "STATION 6"], [v(2.2, -0.3, 0), "FACTORY"], [v(-2.0, -0.6, 0), "HOSPITAL"],
			[v(0.2, -0.2, 0), "LAB"], [v(2.0, -1.4, 0), "CAMP"], [v(-0.5, -2.0, 0), "BEACH"]]:
		part(L, "sphere", mp + q[0] + v(0, 0, 0.12), v(0.25, 0.25, 0), glo(Color(1, 0.3, 0.2), 2.0), Vector3.ZERO, false)
		label(mp + q[0] + v(0, 0.35, 0.12), q[1], Color(0.95, 0.95, 0.9), 0.0035, 0.0, 0.0, false, 40)
	bx(L, v(hx + 11.0, hy + 4.5, hz - 8.8), v(5.0, 3.0, 0.1), glo(Color(0.2, 0.35, 0.25), 0.6), Vector3.ZERO, false)
	label(v(hx + 11.0, hy + 4.5, hz - 8.7), "DAY 3612\nRESIDENTS: 31\nNEWS FROM OUTSIDE: NONE", Color(0.6, 1.0, 0.7), 0.0055, 0.0, 0.0, false, 48)
	for k in 3:
		lamp(v(hx - 9.0 + k * 9.0, hy + 6.5, hz), Color(1.0, 0.8, 0.55), 1.5, 12.0)
	# Rode alarmlampen die nog draaien
	for k in 2:
		var al := grp(v(hx - 13.0 + k * 26.0, hy + 7.0, hz + 8.0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 4.0}, false)
		part(al, "sphere", v(0, 0, 0), v(0.5, 0.5, 0), neon(Color(1, 0.1, 0.05), 4.0), Vector3.ZERO, false)
		var sl := SpotLight3D.new()
		sl.light_color = Color(1, 0.15, 0.1)
		sl.light_energy = 4.0
		sl.spot_range = 14.0 * s
		sl.spot_angle = 30.0
		sl.rotation_degrees = v(-20, 90, 0)
		al.add_child(sl)
	add_log("log11", v(hx + 3.0, hy + 0.8, hz + 2.0), 180.0, "Director A. Halden · day 300", [
		"Halden. Day three hundred.",
		"The antidote works. Trial fourteen: no one is sick anymore. We could leave.",
		"But the island doesn't want to go back. And honestly... neither do I. Who wants to go back to a world that doesn't grow?"])
	add_lore("bunker", "Station 6", v(hx, hy + 4.0, hz), 15.0, [
		"A bunker. Deep under the volcano. This is where they went, in the end.",
		"Your signal gets weak down here. Stay close to the tunnel.",
		"Day three thousand six hundred and twelve... the counter is still running. They were here until last month, or even longer."], hy - 2.0, hy + 10.0)
	# Slaapzaal (west) met het luik-schacht naar boven
	var dx := hx - 26.0
	_corridor(v(hx - 14.0, hy, hz), v(dx + 9.0, hy, hz), 6.0, 6.0, con, con_d)
	_room(v(dx, hy, hz), 18.0, 14.0, 8.0, con, con_d, {"e": [-3.0, 3.0]}, true)
	for k in 4:
		for q in 2:
			var bp := v(dx - 6.0 + k * 3.6, hy + q * 2.0, hz - 5.0 + (0 if k % 2 == 0 else 10.0) * 0.0)
			bed(L, bp + v(0, 0, -0.5 if k < 2 else 0.0), 90.0, false, Color(0.35, 0.4, 0.3))
			if q == 1:
				bx(L, bp + v(0, 1.95, 0), v(0.95, 0.06, 2.0), mt(Color(0.4, 0.42, 0.4)), Vector3.ZERO, false)
	for k in 5:
		bx(L, v(dx + 7.5, hy + 0.9, hz + 4.5 - k * 1.0), v(0.8, 1.8, 0.8), mt(pick([Color(0.3, 0.4, 0.35), Color(0.4, 0.4, 0.42)])), Vector3.ZERO, false)
	lamp(v(dx, hy + 6.0, hz), Color(1.0, 0.75, 0.45), 1.4, 12.0)
	# Schacht omhoog (vlieg naar de jungle!)
	var sx_ := HATCH.x
	var sz_ := HATCH.z
	var top := gy(sx_, sz_)
	var sh_h := top - (hy + 8.0)
	for q: Array in [[v(0, 0, 2.75), v(6.0, sh_h, 0.5)], [v(0, 0, -2.75), v(6.0, sh_h, 0.5)], [v(2.75, 0, 0), v(0.5, sh_h, 6.0)], [v(-2.75, 0, 0), v(0.5, sh_h, 6.0)]]:
		bx(L, v(sx_, hy + 8.0 + sh_h * 0.5, sz_) + q[0], q[1], con)
	for k in int(sh_h / 0.5):
		rod(L, v(sx_ - 2.4, hy + 8.5 + k * 0.5, sz_ - 0.6), v(sx_ - 2.4, hy + 8.5 + k * 0.5, sz_ + 0.6), 0.06, ru(), false)
	for k in int(sh_h / 8.0):
		bx(L, v(sx_ + 2.4, hy + 10.0 + k * 8.0, sz_), v(0.1, 0.4, 1.2), surf(Color(1.0, 0.7, 0.35, 1.0), "glow", 0.0), Vector3.ZERO, false)
	lamp(v(sx_, hy + 8.0 + sh_h * 0.5, sz_), Color(1.0, 0.7, 0.4), 1.6, sh_h * 0.6)
	gapr("Hatch Climb", 1500, v(sx_, hy + 8.0 + sh_h * 0.5, sz_), v(4.5, 4.5, 4.5), v(-90, 0, 0), true, true)
	# Het luik bovenop (betonnen kraag, open deksel)
	var hc := v(sx_, top, sz_)
	for q: Array in [[v(0, 0, 3.0), v(7.2, 1.2, 1.2)], [v(0, 0, -3.0), v(7.2, 1.2, 1.2)], [v(3.0, 0, 0), v(1.2, 1.2, 4.8)], [v(-3.0, 0, 0), v(1.2, 1.2, 4.8)]]:
		bx(L, hc + q[0] + v(0, 0.1, 0), q[1], cn(Color(0.45, 0.47, 0.44), 0.7))
	var lid := sub(L, hc + v(0, 0.75, -2.6), v(-105, 0, 0))
	part(lid, "cyl", v(0, 0, 2.6), v(5.2, 0.35, 0), mt(Color(0.4, 0.42, 0.4), 0.5), Vector3.ZERO, false)
	part(lid, "torus", v(0, 0.2, 2.6), v(1.6, 0, 0.1), ru(), Vector3.ZERO, false)
	label(hc + v(0, 0.72, 3.62), "QUARANTINE  ·  STATION 6", Color(0.95, 0.85, 0.2), 0.005, 0.0, 0.0, false, 48)
	light(hc + v(0, 2.0, 0), Color(1.0, 0.75, 0.45), 1.5, 8.0)
	add_lore("hatch", "The hatch", hc + v(0, 2.0, 0), 12.0, [
		"A hatch! In the middle of the jungle.",
		"So this is where they came out. To look for food, or to look at the stars."])
	# Generatorhal (oost)
	var gx := hx + 26.0
	_corridor(v(hx + 14.0, hy, hz), v(gx - 13.0, hy, hz), 6.0, 6.0, con, con_d)
	_room(v(gx, hy - 2.0, hz), 26.0, 22.0, 16.0, con, con_d, {"w": [-3.0, 3.0]}, false, 2.0)
	var tur := v(gx + 2.0, hy - 2.0, hz - 3.0)
	part(L, "cyl", tur + v(0, 3.0, 0), v(5.0, 12.0, 0), mt(Color(0.25, 0.4, 0.35), 0.0), v(0, 0, 90))
	for k in 5:
		part(L, "torus", tur + v(-5.0 + k * 2.5, 3.0, 0), v(5.4, 0, 0.2), stl(Color(0.6, 0.6, 0.55)), v(0, 0, 90), false)
	part(L, "cyl", tur + v(-7.5, 3.0, 0), v(3.0, 3.0, 0), mt(Color(0.8, 0.6, 0.1), 0.0), v(0, 0, 90))
	var fan := grp(tur + v(7.0, 3.0, 0), v(0, 0, 90), {"mode": "spin", "axis": Vector3.UP, "speed": 0.6}, false)
	for k in 6:
		bx(fan, v(0, 0, 0), v(0.2, 0.15, 4.4), stl(), v(0, k * 30.0, 0), false)
	for k in 4:
		pipe(tur + v(-4.0 + k * 2.5, 5.5, 0), tur + v(-4.0 + k * 2.5, 13.5, -8.0), 0.6, pick([mt(Color(0.2, 0.35, 0.3)), ru(), mt(Color(0.6, 0.6, 0.58))]))
	# Loopbrug rondom op 4 hoog
	for sz: float in [-1.0, 1.0]:
		bx(L, v(gx, hy + 3.0, hz + sz * 9.5), v(24.0, 0.15, 2.0), mt(Color(0.35, 0.36, 0.36)))
		rod(L, v(gx - 12.0, hy + 4.1, hz + sz * 8.6), v(gx + 12.0, hy + 4.1, hz + sz * 8.6), 0.07, mt(Color(0.9, 0.7, 0.1)), false)
	for k in 4:
		lamp(v(gx - 9.0 + k * 6.0, hy + 12.0, hz), Color(1.0, 0.75, 0.45), 1.6, 14.0)
	label(v(gx - 12.7, hy + 8.0, hz - 6.0), "GENERATOR  ·  DO NOT TOUCH", Color(0.95, 0.85, 0.2), 0.009, 90.0, 0.0, false, 64)
	# Kern (noord): cilindervormige kamer met het oer-monster
	_corridor(v(hx, hy, hz - 9.0), v(hx, hy, CORE.z + 11.0), 6.0, 6.0, con, con_d, true)
	_core()


## Rechthoekige kamer: vloer, plafond, 4 muren met openingen per kant {"n": [x0, x1], ...}.
func _room(c: Vector3, w: float, d: float, h: float, con: Material, con_d: Material, doors: Dictionary, roof_hole: bool = false, door_y: float = 0.0) -> void:
	bx(L, c + v(0, -0.3, 0), v(w + 1.0, 0.6, d + 1.0), con_d)
	if not roof_hole:
		bx(L, c + v(0, h + 0.3, 0), v(w + 1.0, 0.6, d + 1.0), con)
	else:
		# Gat in het plafond voor de schacht (rond HATCH)
		var hx := HATCH.x - c.x
		var hz := HATCH.z - c.z
		var x0 := -w * 0.5 - 0.5
		var x1 := w * 0.5 + 0.5
		var z0 := -d * 0.5 - 0.5
		var z1 := d * 0.5 + 0.5
		bx(L, c + v((x0 + hx - 3.0) * 0.5, h + 0.3, 0), v(hx - 3.0 - x0, 0.6, z1 - z0), con)
		bx(L, c + v((hx + 3.0 + x1) * 0.5, h + 0.3, 0), v(x1 - hx - 3.0, 0.6, z1 - z0), con)
		bx(L, c + v(hx, h + 0.3, (z0 + hz - 3.0) * 0.5), v(6.0, 0.6, hz - 3.0 - z0), con)
		bx(L, c + v(hx, h + 0.3, (hz + 3.0 + z1) * 0.5), v(6.0, 0.6, z1 - hz - 3.0), con)
	var dh := 6.0 + door_y
	for side: String in ["n", "s", "e", "w"]:
		var ops: Array = []
		if doors.has(side):
			var dd: Array = doors[side]
			ops = [[dd[0], dd[1], door_y, minf(dh, h)]]
		match side:
			"s":
				wall_x(L, c + v(0, 0, d * 0.5), w + 1.0, h, 0.5, con, ops)
			"n":
				wall_x(L, c + v(0, 0, -d * 0.5), w + 1.0, h, 0.5, con, ops)
			"e":
				wall_x(L, c + v(w * 0.5, 0, 0), d, h, 0.5, con, ops, 90.0)
			"w":
				wall_x(L, c + v(-w * 0.5, 0, 0), d, h, 0.5, con, ops, 90.0)
	# Leidingen langs het plafond en kabelgoten
	for k in 3:
		rod(L, c + v(-w * 0.5 + 0.6, h - 0.5 - k * 0.4, -d * 0.5 + 0.7), c + v(w * 0.5 - 0.6, h - 0.5 - k * 0.4, -d * 0.5 + 0.7), 0.25,
			pick([mt(Color(0.2, 0.35, 0.3)), ru(), mt(Color(0.6, 0.6, 0.58))]), false)
	# Strepen op de vloer
	bx(L, c + v(0, 0.01, 0), v(w * 0.8, 0.02, 0.3), pt(Color(0.95, 0.8, 0.15), 0.0), Vector3.ZERO, false)


## Gang tussen twee punten (langs x of z), breedte w, hoogte h.
func _corridor(a: Vector3, b: Vector3, w: float, h: float, con: Material, con_d: Material, along_z: bool = false) -> void:
	var c := (a + b) * 0.5
	var ln := absf(b.z - a.z) if along_z else absf(b.x - a.x)
	var yaw := 0.0 if along_z else 90.0
	var g := sub(L, c, v(0, yaw, 0))
	bx(g, v(0, -0.3, 0), v(w + 1.0, 0.6, ln + 0.6), con_d)
	bx(g, v(0, h + 0.3, 0), v(w + 1.0, 0.6, ln + 0.6), con)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * (w * 0.5 + 0.25), h * 0.5, 0), v(0.5, h, ln + 0.6), con)
	for k in int(ln / 5.0) + 1:
		bx(g, v(0, h - 0.1, -ln * 0.5 + 2.5 + k * 5.0), v(1.2, 0.1, 0.3), surf(Color(1.0, 0.75, 0.4, 1.0), "glowflicker" if k % 3 == 1 else "glow", 0.0), Vector3.ZERO, false)
	rod(g, v(w * 0.5 - 0.4, h - 0.6, -ln * 0.5), v(w * 0.5 - 0.4, h - 0.6, ln * 0.5), 0.3, mt(Color(0.2, 0.35, 0.3)), false)
	lamp(c + v(0, h - 1.0, 0), Color(1.0, 0.75, 0.45), 1.2, ln * 0.8 + 4.0)


func _core() -> void:
	var c := CORE
	var R := 11.0
	var H := 26.0
	var con := cn(Color(0.42, 0.45, 0.42), 0.3)
	# Cilinderwand met opening aan de zuidkant (gang)
	var n := 28
	for k in n:
		var a := TAU * k / n
		var p := v(cos(a) * R, 0, sin(a) * R)
		if sin(a) > 0.93:
			# opening voor de gang (z+)
			bx(L, c + p + v(0, (8.0 + 6.0 + H) * 0.5, 0), v(TAU * R / n * 1.1, H - 14.0, 0.8), con, v(0, -rad_to_deg(a) - 90.0, 0))
			bx(L, c + p + v(0, 4.0, 0), v(TAU * R / n * 1.1, 8.0, 0.8), con, v(0, -rad_to_deg(a) - 90.0, 0))
			continue
		bx(L, c + p + v(0, H * 0.5, 0), v(TAU * R / n * 1.1, H, 0.8), con, v(0, -rad_to_deg(a) - 90.0, 0))
		if k % 4 == 0:
			bx(L, c + p * 0.95 + v(0, H * 0.5, 0), v(0.4, H, 0.4), mt(Color(0.55, 0.45, 0.2)), v(0, -rad_to_deg(a), 0), false)
	part(L, "cyl", c + v(0, -0.3, 0), v(R * 2.0 + 1.0, 0.6, 0), cn(Color(0.3, 0.32, 0.3)))
	part(L, "cyl", c + v(0, H + 0.3, 0), v(R * 2.0 + 1.0, 0.6, 0), con)
	# Ringvormige loopbrug op gangniveau + brug naar het midden
	var ry := HUB.y - c.y
	part(L, "torus", c + v(0, ry, 0), v(R * 2.0 - 0.2, 0, 2.4), mt(Color(0.35, 0.36, 0.36)), Vector3.ZERO, true)
	part(L, "torus", c + v(0, ry + 1.1, 0), v(R * 2.0 - 4.6, 0, 0.08), mt(Color(0.9, 0.7, 0.1)), Vector3.ZERO, false)
	bx(L, c + v(0, ry, R * 0.5), v(2.5, 0.2, R - 3.0), mt(Color(0.35, 0.36, 0.36)))
	# Het oermonster: gloeiende bol in een glazen zuil, met wortels die vanuit de muren ernaartoe groeien
	part(L, "cyl", c + v(0, 3.0, 0), v(5.0, 6.0, 0), mt(Color(0.25, 0.27, 0.26)))
	part(L, "cyl", c + v(0, ry + 1.5, 0), v(5.5, 0.5, 0), mt(Color(0.25, 0.27, 0.26)))
	part(L, "cyl", c + v(0, ry + 6.0, 0), v(3.6, 8.5, 0), glass(Color(0.5, 1.0, 0.5), 0.2), Vector3.ZERO, false)
	part(L, "cyl", c + v(0, ry + 10.5, 0), v(4.4, 0.6, 0), mt(Color(0.25, 0.27, 0.26)), Vector3.ZERO, true)
	var core := grp(c + v(0, ry + 6.0, 0), Vector3.ZERO, {"mode": "pulse", "speed": 1.2, "amount": 0.12}, false)
	part(core, "sphere", v(0, 0, 0), v(2.4, 2.4, 0), neon(Color(0.45, 1.0, 0.35), 6.0), Vector3.ZERO, false)
	for k in 8:
		part(core, "sphere", v(cos(k * 0.8) * 1.1, sin(k * 1.3) * 1.0, sin(k * 0.8) * 1.1), v(0.6, 0.6, 0), neon(Color(0.8, 1.0, 0.5), 4.0), Vector3.ZERO, false)
	light(c + v(0, ry + 6.0, 0), Color(0.45, 1.0, 0.35), 6.0, 30.0)
	for k in 14:
		var a := TAU * k / 14.0 + rng.randf_range(-0.1, 0.1)
		var start := c + v(cos(a) * (R - 0.5), rng.randf_range(2.0, H - 4.0), sin(a) * (R - 0.5))
		var end := c + v(cos(a) * 2.2, ry + 6.0 + rng.randf_range(-3, 3), sin(a) * 2.2)
		var midp := start.lerp(end, 0.5) + v(0, rng.randf_range(-3, 3), 0)
		rod(L, start, midp, 0.6, surf(Color(0.35, 0.3, 0.2), "bark", 0.7), false)
		rod(L, midp, end, 0.4, surf(Color(0.35, 0.3, 0.2), "bark", 0.7), false)
		part(L, "sphere", end, v(0.5, 0.5, 0), glo(Color(0.6, 1.0, 0.4), 3.0), Vector3.ZERO, false)
	particles(c + v(0, H * 0.5, 0), v(R * 0.8, H * 0.4, R * 0.8), 300, 8.0, v(0, 0.15, 0), Vector2(0.1, 0.4), [Color(0.6, 1.0, 0.4), Color(0.9, 1.0, 0.6)], 0.1, 180.0)
	pole_zone(c + v(0, ry, 0), 12.0, 2.4)
	add_log("log12", c + v(0, ry + 0.15, R * 0.5 - 2.0), 0.0, "Dr. Ines Marquez · final log", [
		"Marquez. I don't know what day it is anymore.",
		"Whoever finds this: the sample in the core must never leave the island. Never.",
		"We're staying here. It's beautiful here, actually. Tell my sister I'm doing fine."])
	add_lore("core", "The core", c + v(0, ry + 4.0, 0), 11.0, [
		"That light... that's the original sample. Where it all began.",
		"It's still growing. Look at those roots, they're creeping toward it out of the rock.",
		"Don't touch anything. I think... I think we know enough."], c.y - 2.0, c.y + H)


# =================================================================== vulkaan

func place_volcano(c: Vector3, top: float) -> void:
	particles(c + v(0, top + 6.0, 0), v(10, 2, 10), 160, 12.0, v(0.6, 1.4, 0.2), Vector2(1.0, 3.0), [Color(0.55, 0.55, 0.55, 0.45), Color(0.75, 0.72, 0.7, 0.35)], 5.0, 25.0)
	part(L, "cyl", c + v(0, top - 12.0, 0), v(26.0, 0.4, 0), glo(Color(1.0, 0.35, 0.08), 2.5), Vector3.ZERO, false)
	lava_pools.append(Vector4(c.x, top - 12.0, c.z, 13.0))
	light(c + v(0, top - 6.0, 0), Color(1.0, 0.4, 0.1), 4.0, 40.0)
	gapr("Crater Dive", 1000, c + v(0, top + 2.0, 0), v(22.0, 3.0, 22.0), v(90, 0, 0), false, true)
	add_lore("volcano", "The volcano", c + v(0, top, 0), 40.0, [
		"You're up high now. That's the volcano, and it's still smoking a little.",
		"From here you can see the whole island. Down there, by the waterfall, is the plateau."])


# =================================================================== skeletten

## Een skelet op zijn rug (lokale Z = lengte, hoofd aan de -Z kant), met een paar spullen
## die laten zien wie het was. Wordt verzameld door hem een tijdje in je vizier te houden.
func skeleton(id: String, nm: String, p: Vector3, yaw: float, kind: String, lines: Array) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var burnt := kind == "burnt"
	var bone := mt(Color(0.05, 0.045, 0.04), 0.0) if burnt else pt(Color(0.9, 0.87, 0.76), 0.25)
	var dark := pt(Color(0.05, 0.04, 0.04), 0.0)
	# Schedel met oogkassen en kaak
	part(g, "sphere", v(0, 0.13, -0.86), v(0.26, 0.24, 0), bone, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(g, "sphere", v(sx * 0.055, 0.22, -0.92), v(0.07, 0.05, 0), dark, Vector3.ZERO, false)
	bx(g, v(0, 0.06, -0.75), v(0.15, 0.05, 0.09), bone, Vector3.ZERO, false)
	# Wervelkolom, ribben, bekken
	rod(g, v(0, 0.06, -0.7), v(0, 0.06, 0.06), 0.05, bone, false)
	for k in 5:
		var z := -0.6 + k * 0.085
		var w := 0.17 - absf(k - 1.5) * 0.015
		for sx: float in [-1.0, 1.0]:
			rod(g, v(0, 0.08, z), v(sx * w * 0.8, 0.15, z + 0.02), 0.028, bone, false)
			rod(g, v(sx * w * 0.8, 0.15, z + 0.02), v(sx * w, 0.06, z + 0.05), 0.028, bone, false)
	bx(g, v(0, 0.07, 0.1), v(0.3, 0.08, 0.14), bone, Vector3.ZERO, false)
	# Armen en benen (een beetje scheef, zoals ze gevallen zijn)
	for sx: float in [-1.0, 1.0]:
		var spread := 0.08 if sx > 0 else 0.0
		rod(g, v(sx * 0.2, 0.08, -0.58), v(sx * (0.28 + spread), 0.05, -0.28), 0.04, bone, false)
		rod(g, v(sx * (0.28 + spread), 0.05, -0.28), v(sx * (0.3 + spread * 2.0), 0.05, 0.0), 0.035, bone, false)
		rod(g, v(sx * 0.1, 0.05, 0.15), v(sx * 0.13, 0.05, 0.56), 0.05, bone, false)
		rod(g, v(sx * 0.13, 0.05, 0.56), v(sx * (0.14 + spread), 0.05, 0.96), 0.04, bone, false)
		bx(g, v(sx * (0.14 + spread), 0.05, 1.03), v(0.08, 0.04, 0.14), bone, Vector3.ZERO, false)
	match kind:
		"fisher":
			# Strohoed en een hengel die over de rand hangt
			part(g, "cyl", v(0, 0.14, -1.08), v(0.55, 0.04, 0), wd(Color(0.85, 0.72, 0.4), 0.0), v(70, 0, 0), false)
			rod(g, v(0.33, 0.06, 0.0), v(0.9, 0.5, 2.4), 0.03, wd(Color(0.45, 0.32, 0.18), 0.0), false)
			bx(g, v(-0.55, 0.12, 0.3), v(0.4, 0.22, 0.28), pt(Color(0.25, 0.45, 0.6), 0.2), v(0, 20, 0), false)
		"burnt":
			# Gloeiende sintels tussen de botten
			for k in 6:
				part(g, "sphere", v(rng.randf_range(-0.3, 0.3), 0.05, rng.randf_range(-0.8, 0.9)), v(0.07, 0.05, 0), glo(Color(1.0, 0.35, 0.05), 3.0), Vector3.ZERO, false)
		"scientist":
			# Gescheurde labjas, bril en klembord
			bx(g, v(0, 0.04, -0.3), v(0.5, 0.03, 0.7), fb(Color(0.92, 0.92, 0.88), 0.3), v(0, 8, 0), false)
			for sx: float in [-1.0, 1.0]:
				part(g, "torus", v(sx * 0.06, 0.25, -0.93), v(0.06, 0, 0.012), stl(Color(0.2, 0.2, 0.2)), Vector3.ZERO, false)
			bx(g, v(0.55, 0.03, -0.1), v(0.26, 0.02, 0.34), wd(Color(0.6, 0.45, 0.3), 0.0), v(0, -25, 0), false)
			bx(g, v(0.55, 0.045, -0.1), v(0.2, 0.01, 0.26), pt(Color(0.95, 0.95, 0.92), 0.0), v(0, -25, 0), false)
		"pilot":
			part(g, "sphere", v(0, 0.14, -0.86), v(0.34, 0.3, 0), pt(Color(0.85, 0.85, 0.8), 0.2), Vector3.ZERO, false)
			bx(g, v(0, 0.24, -0.95), v(0.22, 0.06, 0.08), glass(Color(0.2, 0.3, 0.35), 0.5), Vector3.ZERO, false)
			bx(g, v(-0.7, 0.03, 0.4), v(1.0, 0.04, 1.4), fb(Color(0.9, 0.5, 0.15), 0.3), v(0, 30, 0), false)
		"nurse":
			bx(g, v(0, 0.24, -0.98), v(0.22, 0.05, 0.12), fb(Color(0.95, 0.95, 0.95), 0.1), Vector3.ZERO, false)
			bx(g, v(0, 0.27, -0.98), v(0.08, 0.01, 0.03), pt(Color(0.85, 0.1, 0.1), 0.0), Vector3.ZERO, false)
			bx(g, v(0.5, 0.08, 0.2), v(0.34, 0.16, 0.22), pt(Color(0.85, 0.85, 0.85), 0.2), v(0, 15, 0), false)
		"worker":
			part(g, "hemi", v(0, 0.2, -0.88), v(0.32, 0.32, 0), pt(Color(1.0, 0.8, 0.1), 0.1), v(-80, 0, 0), false)
			rod(g, v(-0.45, 0.04, -0.1), v(-0.6, 0.04, 0.35), 0.05, stl(), false)
		"radio":
			part(g, "torus", v(0, 0.14, -0.86), v(0.15, 0, 0.025), pt(Color(0.15, 0.15, 0.15), 0.1), v(0, 0, 90), false)
			bx(g, v(0.55, 0.15, -0.45), v(0.4, 0.3, 0.25), mt(Color(0.35, 0.38, 0.3), 0.3), v(0, -10, 0), false)
			rod(g, v(0.65, 0.3, -0.45), v(0.7, 1.1, -0.5), 0.02, stl(), false)
		"explorer":
			bx(g, v(-0.45, 0.18, -0.35), v(0.38, 0.36, 0.5), fb(Color(0.45, 0.4, 0.25), 0.4), v(0, 15, 10), false)
			rod(g, v(0.35, 0.03, -0.2), v(0.45, 0.03, 0.4), 0.04, stl(Color(0.6, 0.6, 0.6)), false)
			part(g, "cyl", v(0, 0.16, -1.05), v(0.5, 0.05, 0), fb(Color(0.55, 0.48, 0.3), 0.2), v(65, 0, 0), false)
		"gardener":
			part(g, "cyl", v(0, 0.14, -1.08), v(0.55, 0.04, 0), wd(Color(0.85, 0.72, 0.4), 0.0), v(70, 0, 0), false)
			part(g, "cyl", v(0.6, 0.15, 0.3), v(0.3, 0.3, 0), mt(Color(0.3, 0.55, 0.35), 0.2), Vector3.ZERO, false)
			rod(g, v(0.7, 0.2, 0.3), v(0.95, 0.35, 0.3), 0.05, mt(Color(0.3, 0.55, 0.35), 0.2), false)
		"diver":
			bx(g, v(0, 0.22, -0.92), v(0.22, 0.1, 0.06), glass(Color(0.3, 0.7, 0.8), 0.5), Vector3.ZERO, false)
			for sx: float in [-1.0, 1.0]:
				bx(g, v(sx * 0.16, 0.04, 1.2), v(0.14, 0.02, 0.35), pt(Color(0.95, 0.85, 0.1), 0.1), Vector3.ZERO, false)
	skeletons.append({id = id, name = nm, pos = p + Basis(Vector3.UP, deg_to_rad(yaw)) * v(0, 0.2, -0.2), lines = lines})
