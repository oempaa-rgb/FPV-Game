class_name LivingMap
extends BandoMap
## Vrije map: het echte huis van de speler, nagebouwd van foto's (1 eenheid = 1 meter bij een whoop).
## Grote kamer met groene muur, grijze hoekbank, boomstam-salontafel en de grote booglamp met
## twee oranje hoepels · bureau met beeldscherm · raam met velours gordijn · plafondlamp met
## blauwe hoepel · open bar en deuropening naar de keuken · houten wandmeubel en lattenplafond ·
## gang met deur naar de slaapkamer · slaapkamer met plafondventilator en schuifdeur naar de kamer.
## Rommel en spullen zijn bewust weggelaten: alleen muren, meubels, keuken, lampen en hoepels.

## Het huis is 1,4× zo groot als echt, zodat er met een tinywhoop lekker rondgevlogen kan worden.
## (De startplek van vrije maps ligt vast op z = 8 × levelschaal; hier is dat z = 8 / SCALE.)
const SCALE := 1.4
const RH := 2.5  # plafondhoogte
const T := 0.12  # muurdikte

# Grote kamer (woonkamer + bureau), lange zijde langs Z
const XA := -2.3  # groene muur
const XB := 2.3  # muur met wandmeubel (gang erachter)
const ZW := 0.0  # raammuur met bar en keukendeur
const ZS := 9.4  # muur met schuifdeur naar de slaapkamer
const ZB := 13.0  # achtermuur slaapkamer
const XH := 3.45  # buitenmuur gang
const ZH := 2.6  # einde van de gang
const KZ := -2.6  # achtermuur keuken (keuken: x 0..XB)

const GREEN_WALL := Color(0.42, 0.62, 0.1)
const WHITE_WALL := Color(0.86, 0.85, 0.8)
const NAVY := Color(0.07, 0.1, 0.22)
const MAHOGANY := Color(0.3, 0.14, 0.07)
const SOFA := Color(0.32, 0.32, 0.33)
const VELVET := Color(0.36, 0.11, 0.1)
const HOOP_ORANGE := Color(0.85, 0.42, 0.14)
const HOOP_BLUE := Color(0.45, 0.62, 1.0)
const WARM := Color(1.0, 0.8, 0.55)

var _tex_mats: Dictionary = {}


func build_map() -> void:
	s = L.s * SCALE
	W = XB - XA
	H = RH
	_shell()
	_living()
	_arc_lamp()
	_desk_corner()
	_window_wall()
	_bar_and_kitchen()
	_hallway()
	_bedroom()
	_lights()
	_robot_vacuum(v(0.2, 0, 3.6), 0.85)
	if L.def.get("race", false):
		_race_course()


# =================================================================== textures

## Materiaal met een getekende textuur, wereld-triplanar (tile = herhaalmaat in whoop-meters).
func tmat(key: String, img: Image, tile: Vector2, rough: float = 0.7, offset: Vector2 = Vector2.ZERO, emis: float = 0.0) -> StandardMaterial3D:
	if _tex_mats.has(key):
		return _tex_mats[key]
	var m := StandardMaterial3D.new()
	var tex := ImageTexture.create_from_image(img)
	m.albedo_texture = tex
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.0 / (tile.x * s), 1.0 / (tile.y * s), 1.0 / (tile.x * s))
	m.uv1_offset = Vector3(offset.x, offset.y, offset.x)
	if emis > 0.0:
		m.emission_enabled = true
		m.emission_texture = tex
		m.emission_energy_multiplier = emis
	_tex_mats[key] = m
	return m


## Visgraat-parket (plankjes 1×2, periode 4×4 eenheden = 64 px).
func _herringbone() -> Image:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.42, 0.3, 0.15))
	var u := 16
	var tones := [Color(0.8, 0.62, 0.36), Color(0.74, 0.55, 0.3), Color(0.84, 0.68, 0.42), Color(0.7, 0.52, 0.29)]
	for a in range(-8, 9):
		for b in range(-5, 6):
			var x0 := (a + 2 * b) * u
			var y0 := (a - 2 * b) * u
			var c: Color = tones[posmod(a + 2 * b, 4)]
			img.fill_rect(Rect2i(x0 + 1, y0 + 1, 2 * u - 1, u - 1), c)
			img.fill_rect(Rect2i(x0 + 1, y0 + u + 1, u - 1, 2 * u - 1), c.darkened(0.06))
	return img


## Strepen (latten). vertical = strepen lopen omhoog (variatie langs de breedte).
func _slats(base: Color, n: int, vertical: bool) -> Image:
	var w := 8 * n
	var img := Image.create(w if vertical else 4, 4 if vertical else w, false, Image.FORMAT_RGB8)
	for k in n:
		var c := base.lightened(rng.randf_range(-0.08, 0.1))
		for i in 8:
			var cc := c.darkened(0.55) if i == 0 else c.darkened(0.04 * absf(i - 4) / 4.0)
			for j in 4:
				if vertical:
					img.set_pixel(k * 8 + i, j, cc)
				else:
					img.set_pixel(j, k * 8 + i, cc)
	return img


func _tiles() -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	img.fill(Color(0.93, 0.94, 0.95))
	img.fill_rect(Rect2i(0, 0, 16, 1), Color(0.7, 0.72, 0.74))
	img.fill_rect(Rect2i(0, 0, 1, 16), Color(0.7, 0.72, 0.74))
	return img


## Perzisch tapijt: randen + ruiten-patroon.
func _persian() -> Image:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var red := Color(0.5, 0.12, 0.12)
	var navy := Color(0.12, 0.13, 0.28)
	var cream := Color(0.85, 0.75, 0.55)
	var gold := Color(0.75, 0.5, 0.2)
	for y in n:
		for x in n:
			var e := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var c := red
			if e < 3:
				c = navy
			elif e < 5:
				c = cream
			elif e < 11:
				c = navy if (x + y) % 6 < 3 else gold
			elif e < 13:
				c = cream
			else:
				var dx := absi(x - n / 2)
				var dy := absi(y - n / 2)
				var d := dx + dy
				if d < 10:
					c = cream if d % 4 < 2 else navy
				elif d < 30 and (d % 8 < 2):
					c = gold
				elif (dx % 12 < 2 and dy % 12 < 2):
					c = cream
			img.set_pixel(x, y, c)
	return img


## Schilderij met waterlelies (blauwgroen water, groene bladen, witte bloemetjes).
func _lilies() -> Image:
	var img := Image.create(48, 48, false, Image.FORMAT_RGB8)
	for y in 48:
		for x in 48:
			img.set_pixel(x, y, Color(0.22, 0.42, 0.5).lerp(Color(0.35, 0.6, 0.62), rng.randf() * 0.5 + 0.25 * sin(x * 0.4 + y * 0.2)))
	for k in 26:
		var cx := rng.randi_range(4, 44)
		var cy := rng.randi_range(14, 46)
		var r := rng.randi_range(2, 4)
		for y in range(-r, r + 1):
			for x in range(-r * 2, r * 2 + 1):
				if x * x / 4.0 + y * y <= r * r and cx + x >= 0 and cx + x < 48 and cy + y < 48:
					img.set_pixel(cx + x, cy + y, Color(0.2, 0.45, 0.2).lerp(Color(0.4, 0.6, 0.25), rng.randf()))
		if k % 4 == 0:
			img.set_pixel(cx, cy, Color(1, 1, 0.95))
	return img


## Grijs abstract werk (de lijsten aan de muur).
func _abstract(seed_v: int) -> Image:
	var img := Image.create(24, 24, false, Image.FORMAT_RGB8)
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_v
	for y in 24:
		for x in 24:
			var g := 0.55 + r2.randf_range(-0.2, 0.2) + 0.15 * sin(x * 0.5 + seed_v) * cos(y * 0.4)
			img.set_pixel(x, y, Color(g, g * 0.98, g * 0.92))
	return img


# =================================================================== muren

## Muur van a tot b op vaste coördinaat c. along_x: muur loopt langs X (c = z), anders langs Z (c = x).
## Gaten: Rect2(positie langs de muur, y, breedte, hoogte).
func wall(a: float, b: float, c: float, along_x: bool, m: Material, holes: Array = [], t: float = T) -> void:
	var cuts := [a, b]
	for hr: Rect2 in holes:
		cuts.append(hr.position.x)
		cuts.append(hr.end.x)
	cuts.sort()
	for i in cuts.size() - 1:
		var p0: float = cuts[i]
		var p1: float = cuts[i + 1]
		if p1 - p0 < 0.005 or p0 < a - 0.001 or p1 > b + 0.001:
			continue
		var mid := (p0 + p1) * 0.5
		var hole := Rect2()
		for hr: Rect2 in holes:
			if mid > hr.position.x and mid < hr.end.x:
				hole = hr
		var spans: Array = [[0.0, RH]]
		if hole.size != Vector2.ZERO:
			spans = [[0.0, hole.position.y], [hole.end.y, RH]]
		for sp in spans:
			var y0: float = sp[0]
			var y1: float = sp[1]
			if y1 - y0 < 0.005:
				continue
			if along_x:
				bx(L, v(mid, (y0 + y1) * 0.5, c), v(p1 - p0, y1 - y0, t), m)
			else:
				bx(L, v(c, (y0 + y1) * 0.5, mid), v(t, y1 - y0, p1 - p0), m)


## Deurkozijn (wit) rond een opening.
func frame(along_x: bool, c: float, a: float, b: float, h: float, col: Color = Color(0.92, 0.92, 0.9)) -> void:
	var m := mat(col, 0.5)
	var d := T + 0.04
	for p: float in [a - 0.03, b + 0.03]:
		if along_x:
			bx(L, v(p, h * 0.5, c), v(0.06, h, d), m, Vector3.ZERO, false)
		else:
			bx(L, v(c, h * 0.5, p), v(d, h, 0.06), m, Vector3.ZERO, false)
	if along_x:
		bx(L, v((a + b) * 0.5, h + 0.03, c), v(b - a + 0.12, 0.06, d), m, Vector3.ZERO, false)
	else:
		bx(L, v(c, h + 0.03, (a + b) * 0.5), v(d, 0.06, b - a + 0.12), m, Vector3.ZERO, false)


func _shell() -> void:
	var white := mat(WHITE_WALL, 0.9)
	var green := mat(GREEN_WALL, 0.9)
	var navy := mat(NAVY, 0.9)
	# Vloeren: visgraat in de kamer, grijs in keuken en gang, donker hout in de slaapkamer
	bx(L, v(0, -0.05, (ZW + ZS) * 0.5), v(XB - XA, 0.1, ZS - ZW), tmat("herring", _herringbone(), Vector2(0.28, 0.28), 0.55))
	bx(L, v(XB * 0.5, -0.05, KZ * 0.5), v(XB, 0.1, -KZ), mat(Color(0.45, 0.45, 0.46), 0.6))
	bx(L, v((XB + XH) * 0.5, -0.05, (ZH + ZB) * 0.5), v(XH - XB, 0.1, ZB - ZH), mat(Color(0.3, 0.29, 0.28), 0.95))
	bx(L, v(0, -0.05, (ZS + ZB) * 0.5), v(XB - XA, 0.1, ZB - ZS), mat(Color(0.33, 0.2, 0.12), 0.6))
	# Plafonds: grenen latten in kamer en slaapkamer, wit in keuken en gang
	var slats := tmat("ceil", _slats(Color(0.62, 0.38, 0.2), 4, true), Vector2(0.4, 0.4), 0.6)
	bx(L, v(0, RH + 0.05, (ZW + ZB) * 0.5), v(XB - XA, 0.1, ZB - ZW), slats)
	bx(L, v(XB * 0.5, RH + 0.05, KZ * 0.5), v(XB, 0.1, -KZ), mat(Color(0.9, 0.9, 0.88)))
	bx(L, v((XB + XH) * 0.5, RH + 0.05, (ZH + ZB) * 0.5), v(XH - XB, 0.1, ZB - ZH), mat(Color(0.9, 0.9, 0.88)))
	# Grote kamer
	wall(ZW, ZS, XA - T * 0.5, false, green)
	wall(XA, XB, ZW - T * 0.5, true, white, [Rect2(-2.05, 0.9, 1.8, 1.35), Rect2(0.15, 1.0, 1.15, 1.05), Rect2(1.42, 0.0, 0.8, 2.08)])
	wall(XA, XB, ZS, true, white, [Rect2(0.0, 0.0, 1.8, 2.1)])
	# Muur kamer/gang: deur naar de gang en (verderop) de slaapkamerdeur
	wall(ZW, ZB, XB + T * 0.5, false, white, [Rect2(3.4, 0.0, 0.85, 2.05), Rect2(11.6, 0.0, 0.85, 2.05)])
	# Slaapkamer
	wall(ZS, ZB, XA - T * 0.5, false, navy)
	wall(XA, XB, ZB + T * 0.5, true, white, [Rect2(-1.6, 0.95, 2.1, 1.25)])
	# Keuken
	wall(KZ, ZW, -T * 0.5, false, white, [Rect2(-1.75, 0.95, 1.4, 1.2)])
	wall(0.0, XB, KZ - T * 0.5, true, white)
	wall(KZ, ZW, XB + T * 0.5, false, white)
	# Gang
	wall(ZH, ZB, XH + T * 0.5, false, white)
	wall(XB, XH, ZH - T * 0.5, true, white)
	wall(XB, XH, ZB + T * 0.5, true, white)
	# Plinten in de kamer
	bx(L, v(XA + 0.01, 0.04, (ZW + ZS) * 0.5), v(0.02, 0.08, ZS - ZW), mat(Color(0.9, 0.9, 0.88)), Vector3.ZERO, false)
	# Kozijnen
	frame(true, ZW - T * 0.5, 1.42, 2.22, 2.08)
	frame(false, XB + T * 0.5, 3.4, 4.25, 2.05, Color(0.55, 0.3, 0.15))
	frame(false, XB + T * 0.5, 11.6, 12.45, 2.05)


# =================================================================== woonkamer

func _living() -> void:
	var fab := mat(SOFA, 0.95)
	var fab_d := mat(SOFA.darkened(0.15), 0.95)
	# Grijze hoekbank langs de groene muur, op pootjes (onderdoor = Couch Dive)
	var leg := 0.17
	bx(L, v(XA + 0.13, leg + 0.32, 6.55), v(0.24, 0.64, 4.3), fab)  # rugleuning
	bx(L, v(XA + 0.55, leg + 0.13, 7.2), v(0.62, 0.26, 3.0), fab)  # zitting lang deel
	bx(L, v(XA + 0.8, leg + 0.13, 5.1), v(1.12, 0.26, 1.2), fab)  # chaise longue
	bx(L, v(XA + 0.55, leg + 0.37, 8.62), v(0.62, 0.22, 0.16), fab_d)  # armleuning
	for k in 3:
		bx(L, v(XA + 0.5, leg + 0.38, 6.2 + k * 0.8), v(0.5, 0.22, 0.72), fab_d, Vector3.ZERO, false)
	bx(L, v(XA + 0.33, leg + 0.48, 8.0), v(0.12, 0.32, 0.38), mat(Color(0.9, 0.88, 0.8)), v(0, 0, 12), false)
	for p: Vector2 in [Vector2(XA + 0.3, 8.65), Vector2(XA + 0.8, 8.65), Vector2(XA + 0.3, 4.6), Vector2(XA + 1.3, 4.6), Vector2(XA + 1.3, 5.65), Vector2(XA + 0.8, 5.8)]:
		part(L, "cyl", v(p.x, leg * 0.5, p.y), v(0.04, leg, 0), mat(Color(0.12, 0.1, 0.08)))
	gapr("Couch Dive", 600, v(XA + 0.6, 0.085, 7.2), v(0.5, 0.13, 0.4), Vector3.ZERO, true)
	# Plank boven de bank met lijstjes
	bx(L, v(XA + 0.1, 1.55, 6.8), v(0.2, 0.03, 2.8), mat(Color(0.55, 0.35, 0.18)))
	for k in 3:
		bx(L, v(XA + 0.1, 1.78, 5.8 + k * 0.9), v(0.03, 0.4 + k * 0.05, 0.32), tmat("abs%d" % k, _abstract(k + 3), Vector2(0.4, 0.4)), v(0, 0, -6), false)
	# Boomstam-salontafel met zwarte poten op een grijs kleedje
	bx(L, v(0.55, 0.004, 7.1), v(1.3, 0.008, 1.8), mat(Color(0.45, 0.45, 0.47), 1.0), Vector3.ZERO, false)
	var slab := mat(Color(0.5, 0.28, 0.12), 0.35)
	bx(L, v(0.6, 0.42, 7.1), v(0.5, 0.05, 1.35), slab)
	bx(L, v(0.42, 0.42, 6.85), v(0.18, 0.049, 0.7), slab, v(0, 8, 0))
	bx(L, v(0.78, 0.42, 7.4), v(0.14, 0.049, 0.6), slab, v(0, -10, 0))
	for p: Vector2 in [Vector2(0.45, 6.55), Vector2(0.75, 6.55), Vector2(0.45, 7.65), Vector2(0.75, 7.65)]:
		bx(L, v(p.x, 0.2, p.y), v(0.025, 0.4, 0.025), mat(Color(0.08, 0.08, 0.08)))
	gapr("Under The Table", 350, v(0.6, 0.2, 7.1), v(1.1, 0.3, 0.35), v(0, 90, 0), true)
	# Wit schilderij-rijtje op de schuifdeurmuur
	for f: Array in [[-1.55, 1.75, 0.42, 0.5], [-0.95, 1.95, 0.46, 0.46], [-0.95, 1.3, 0.42, 0.42], [-1.5, 1.1, 0.32, 0.4]]:
		bx(L, v(f[0], f[1], ZS - T * 0.5 - 0.015), v(f[2] + 0.04, f[3] + 0.04, 0.025), mat(Color(0.8, 0.65, 0.45)), Vector3.ZERO, false)
		bx(L, v(f[0], f[1], ZS - T * 0.5 - 0.03), v(f[2], f[3], 0.01), tmat("absf%d" % int(f[1] * 10), _abstract(int(f[1] * 10)), Vector2(0.45, 0.45)), Vector3.ZERO, false)
	# Staande ventilator (draait)
	var fp := v(-0.7, 0, ZS - 0.4)
	part(L, "cyl", fp + v(0, 0.02, 0), v(0.34, 0.04, 0), chrome())
	part(L, "cyl", fp + v(0, 0.55, 0), v(0.03, 1.05, 0), mat(Color(0.12, 0.12, 0.12)))
	var head := fp + v(0, 1.15, -0.05)
	part(L, "torus", head, v(0.44, 0, 0.012), chrome(), v(90, 0, 0), false)
	part(L, "cyl", head + v(0, 0, 0.1), v(0.14, 0.14, 0), chrome(), v(90, 0, 0))
	var blades := grp(head + v(0, 0, -0.02), Vector3.ZERO, {"mode": "spin", "axis": Vector3.FORWARD, "speed": 9.0}, false)
	for k in 3:
		bx(blades, v(0, 0, 0), v(0.36, 0.08, 0.01), mat(Color(0.75, 0.75, 0.78), 0.3), v(0, 0, k * 60.0), false)
	# Houten wandmeubel langs de gangmuur, met lambrisering tot het plafond
	var wood := mat(MAHOGANY, 0.45)
	var x0 := XB - 0.48
	var xc := (x0 + XB) * 0.5
	bx(L, v(xc, 0.4, 7.15), v(0.48, 0.8, 4.3), wood)
	bx(L, v(xc, 1.68, 7.15), v(0.48, 0.76, 4.3), wood)
	bx(L, v(XB - 0.03, 1.05, 7.15), v(0.06, 0.5, 4.3), mat(MAHOGANY.darkened(0.3)))
	for k in 4:
		bx(L, v(xc, 1.05, 5.0 + k * 1.43), v(0.48, 0.5, 0.04), wood)
	for k in 3:
		bx(L, v(x0 - 0.005, 0.4, 5.72 + k * 1.43), v(0.01, 0.7, 1.35), mat(MAHOGANY.lightened(0.08), 0.4), Vector3.ZERO, false)
		bx(L, v(x0 - 0.02, 0.62, 5.2 + k * 1.43), v(0.02, 0.1, 0.03), mat(Color(0.7, 0.6, 0.4), 0.3), Vector3.ZERO, false)
	gapr("Cabinet Cubby", 450, v(xc - 0.04, 1.05, 6.43), v(1.3, 0.4, 0.38), v(0, 90, 0), false)
	var panel := tmat("panel", _slats(Color(0.45, 0.24, 0.12), 4, true), Vector2(0.4, 0.4), 0.45)
	# Latten-paneel in twee stukken, zodat het gat van de gangdeur vrij blijft
	bx(L, v(XB - 0.004, RH * 0.5, 3.15), v(0.008, RH, 0.5), panel, Vector3.ZERO, false)
	bx(L, v(XB - 0.004, RH * 0.5, 6.825), v(0.008, RH, 5.15), panel, Vector3.ZERO, false)
	bx(L, v(XB - 0.004, 2.05 + (RH - 2.05) * 0.5, 3.825), v(0.008, RH - 2.05, 0.85), panel, Vector3.ZERO, false)
	# Glazen gangdeur staat open de kamer in
	var hinge := 4.25
	bx(L, v(XB - 0.43, 1.02, hinge + 0.03), v(0.85, 2.04, 0.04), mat(Color(0.45, 0.24, 0.12), 0.4))
	bx(L, v(XB - 0.43, 1.2, hinge + 0.006), v(0.62, 1.45, 0.012), glass(Color(0.85, 0.85, 0.7), 0.6), Vector3.ZERO, false)
	gapr("Hallway Door", 200, v(XB + T * 0.5, 1.0, 3.825), v(0.7, 1.9, 0.3), v(0, 90, 0), true)


## De grote booglamp met twee oranje hoepels: hét herkenningspunt van de kamer.
func _arc_lamp() -> void:
	var white := mat(Color(0.9, 0.88, 0.82), 0.35)
	var base := v(-1.85, 0, ZS - 0.35)
	part(L, "cyl", base + v(0, 0.03, 0), v(0.36, 0.06, 0), chrome())
	part(L, "cyl", base + v(0, 0.65, 0), v(0.06, 1.3, 0), white)
	var p0 := base + v(0, 1.3, 0)
	var p1 := v(-1.0, 3.05, 8.6)
	var p2 := v(0.35, 1.98, 7.25)
	var n := 26
	var prev := p0
	var pts: Array[Vector3] = [p0]
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := p0 * (1 - t) * (1 - t) + p1 * 2.0 * t * (1 - t) + p2 * t * t
		pts.append(p)
		var d := p - prev
		var q := Quaternion(Vector3.UP, d.normalized())
		var e := Basis(q).get_euler() * (180.0 / PI)
		part(L, "cyl", (p + prev) * 0.5, v(0.05, d.length() + 0.01, 0), white, e)
		prev = p
	# Kap (melkglas, gloeit warm)
	part(L, "cyl", p2 + v(0, -0.05, 0), v(0.04, 0.1, 0), chrome(), Vector3.ZERO, false)
	part(L, "sphere", p2 + v(0, -0.2, 0), v(0.58, 0.3, 0), neon(Color(1.0, 0.9, 0.72), 1.1))
	light(p2 + v(0, -0.45, 0), WARM, 1.8, 4.5)
	# Hoepel 1 hangt aan de top van de boog, hoepel 2 is aan de zijkant vastgeknoopt
	var hoop := neon(HOOP_ORANGE, 0.9)
	var top: Vector3 = pts[n / 2]
	var c1 := top + v(0, -0.29, 0)
	part(L, "torus", c1, v(0.52, 0, 0.024), hoop, v(90, 0, 0))
	bx(L, top + v(0, -0.02, 0), v(0.01, 0.05, 0.01), mat(Color(0.6, 0.5, 0.35)), Vector3.ZERO, false)
	gapr("Orange Hoop", 800, c1, v(0.4, 0.4, 0.12), Vector3.ZERO, true)
	var tie: Vector3 = pts[int(n * 0.82)]
	var c2 := tie + v(0.0, -0.29, 0.0)
	part(L, "torus", c2, v(0.52, 0, 0.024), hoop, v(90, 0, 0))
	bx(L, tie, v(0.07, 0.07, 0.07), mat(Color(0.6, 0.5, 0.35)), Vector3.ZERO, false)
	gapr("Lamp Hoop", 800, c2, v(0.4, 0.4, 0.12), Vector3.ZERO, true)
	L.add_pole(base * s, 1.3 * s, 0.04 * s)


func _desk_corner() -> void:
	var wood := mat(Color(0.55, 0.3, 0.15), 0.45)
	# Bureau tegen de groene muur, met beeldscherm
	bx(L, v(XA + 0.35, 0.74, 1.75), v(0.68, 0.03, 1.6), wood)
	for p: Vector2 in [Vector2(XA + 0.06, 1.0), Vector2(XA + 0.64, 1.0), Vector2(XA + 0.06, 2.5), Vector2(XA + 0.64, 2.5)]:
		bx(L, v(p.x, 0.37, p.y), v(0.03, 0.74, 0.03), chrome())
	bx(L, v(XA + 0.12, 1.06, 1.6), v(0.03, 0.4, 0.66), mat(Color(0.05, 0.05, 0.06)))
	bx(L, v(XA + 0.14, 1.07, 1.6), v(0.008, 0.35, 0.6), neon(Color(0.25, 0.5, 0.95), 1.6), Vector3.ZERO, false)
	bx(L, v(XA + 0.12, 0.8, 1.6), v(0.12, 0.1, 0.03), mat(Color(0.05, 0.05, 0.06)), Vector3.ZERO, false)
	bx(L, v(XA + 0.4, 0.765, 1.6), v(0.16, 0.015, 0.45), mat(Color(0.1, 0.1, 0.12)), Vector3.ZERO, false)
	light(v(XA + 0.5, 1.05, 1.6), Color(0.35, 0.55, 1.0), 0.8, 1.8)
	gapr("Desk Dive", 400, v(XA + 0.35, 0.35, 1.75), v(0.5, 0.55, 0.3), Vector3.ZERO, true)
	# Zwarte leren bureaustoel met schapenvachtje
	var ch := v(XA + 1.0, 0, 1.75)
	var black := mat(Color(0.06, 0.06, 0.07), 0.35)
	for k in 5:
		bx(L, ch + v(0, 0.06, 0), v(0.05, 0.03, 0.55), chrome(), v(0, k * 72.0, 0), false)
	part(L, "cyl", ch + v(0, 0.25, 0), v(0.05, 0.4, 0), chrome())
	bx(L, ch + v(0, 0.47, 0), v(0.5, 0.08, 0.5), black)
	bx(L, ch + v(0.24, 0.85, 0), v(0.07, 0.75, 0.48), black, v(0, 0, -8))
	bx(L, ch + v(0.25, 0.85, 0), v(0.05, 0.8, 0.52), mat(Color(0.45, 0.28, 0.14), 0.4), v(0, 0, -8), false)
	part(L, "sphere", ch + v(-0.03, 0.53, 0), v(0.46, 0.08, 0), mat(Color(0.95, 0.93, 0.88), 1.0), Vector3.ZERO, false)
	# Grote planten: zo groot dat je tussen de takken door kunt vliegen
	_monstera(v(XA + 0.42, 0, 0.45))
	_ficus(v(XA + 0.5, 0, 3.45))


## Monstera: lange stelen die schuin naar buiten lopen met grote gespleten bladen.
func _monstera(pp: Vector3) -> void:
	part(L, "cyl", pp + v(0, 0.2, 0), v(0.42, 0.4, 0), mat(Color(0.75, 0.72, 0.68)))
	var stem := mat(Color(0.25, 0.42, 0.15))
	var leaf := mat(Color(0.1, 0.34, 0.13), 0.6)
	for k in 8:
		var a := k * TAU / 8.0 + 0.3
		var hgt := 0.85 + (k % 4) * 0.28
		var reach := 0.5 + (k % 3) * 0.14
		var base := pp + v(0, 0.38, 0)
		var tip := pp + v(cos(a) * reach, hgt, sin(a) * reach)
		var d := tip - base
		var e := Basis(Quaternion(Vector3.UP, d.normalized())).get_euler() * (180.0 / PI)
		part(L, "cyl", (base + tip) * 0.5, v(0.025, d.length(), 0), stem, e)
		# Blad in twee helften met een spleet, licht hangend
		for side: float in [-1.0, 1.0]:
			var off := Vector3(-sin(a), 0, cos(a)) * side * 0.11
			bx(L, tip + off + v(cos(a) * 0.12, -0.03, sin(a) * 0.12), v(0.34, 0.015, 0.2), leaf, v(0, -rad_to_deg(a), -14.0 + side * 6.0))


## Ficus-boompje: stam met vertakkingen en bladtrossen, met ruimte ertussen.
func _ficus(pp: Vector3) -> void:
	part(L, "cyl", pp + v(0, 0.17, 0), v(0.4, 0.34, 0), mat(Color(0.55, 0.32, 0.2)))
	var bark := mat(Color(0.4, 0.3, 0.2), 0.9)
	var leaves := [mat(Color(0.12, 0.38, 0.14), 0.7), mat(Color(0.18, 0.45, 0.16), 0.7)]
	var top := pp + v(0, 1.25, 0)
	part(L, "cyl", pp + v(0, 0.8, 0), v(0.06, 0.95, 0), bark)
	for k in 5:
		var a := k * TAU / 5.0 + 0.4
		var from := pp + v(0, 0.75 + k * 0.12, 0)
		var to := from + v(cos(a) * 0.55, 0.45 + (k % 2) * 0.25, sin(a) * 0.55)
		var d := to - from
		var e := Basis(Quaternion(Vector3.UP, d.normalized())).get_euler() * (180.0 / PI)
		part(L, "cyl", (from + to) * 0.5, v(0.03, d.length(), 0), bark, e)
		part(L, "sphere", to + v(0, 0.08, 0), v(0.42, 0.3, 0), leaves[k % 2])
	part(L, "sphere", top + v(0, 0.35, 0), v(0.5, 0.36, 0), leaves[0])


func _window_wall() -> void:
	var zf := ZW - T * 0.5
	# Raam: glas, wit kozijn met bovenlicht
	bx(L, v(-1.15, 1.575, zf), v(1.8, 1.35, 0.02), glass(Color(0.05, 0.07, 0.15), 0.5))
	var wf := mat(Color(0.92, 0.92, 0.9), 0.5)
	for x: float in [-2.05, -1.15, -0.25]:
		bx(L, v(x, 1.575, zf + 0.04), v(0.05, 1.35, 0.06), wf, Vector3.ZERO, false)
	for y: float in [0.9, 1.95, 2.25]:
		bx(L, v(-1.15, y, zf + 0.04), v(1.85, 0.05, 0.06), wf, Vector3.ZERO, false)
	# Buiten: donkere tuin met een lantaarn
	bx(L, v(-1.2, -0.3, -4.0), v(6.0, 0.1, 7.0), mat(Color(0.05, 0.07, 0.05)), Vector3.ZERO, false)
	for k in 4:
		part(L, "sphere", v(-2.8 + k * 0.9, 0.6, -2.5 - (k % 2) * 0.6), v(1.1, 1.3, 0), mat(Color(0.04, 0.09, 0.05)), Vector3.ZERO, false)
	part(L, "sphere", v(-0.6, 1.9, -5.0), v(0.2, 0.2, 0), neon(Color(1.0, 0.75, 0.4), 3.0), Vector3.ZERO, false)
	light(v(-0.6, 1.8, -4.8), Color(1.0, 0.7, 0.4), 1.2, 4.0)
	# Velours gordijn (bordeaux) met plooien
	var vel := mat(VELVET, 0.95)
	bx(L, v(-1.15, RH - 0.06, zf + 0.12), v(2.2, 0.03, 0.03), mat(Color(0.8, 0.8, 0.8)), Vector3.ZERO, false)
	for k in 8:
		bx(L, v(-1.72 + k * 0.08, (RH - 0.08) * 0.5, zf + 0.12 + (k % 2) * 0.03), v(0.09, RH - 0.08, 0.04), vel, Vector3.ZERO, k % 2 == 0)
	# Laag kastje onder het raam en twee oranje retro-stoeltjes
	bx(L, v(-1.0, 0.42, ZW + 0.22), v(1.4, 0.84, 0.44), mat(Color(0.38, 0.2, 0.1), 0.5))
	bx(L, v(-1.0, 0.85, ZW + 0.23), v(1.46, 0.03, 0.48), mat(Color(0.92, 0.92, 0.9), 0.4))
	for cp: Vector3 in [v(-1.4, 0, 0.85), v(-0.55, 0, 0.9)]:
		var om := mat(Color(0.85, 0.35, 0.15), 0.4)
		bx(L, cp + v(0, 0.46, 0), v(0.4, 0.03, 0.38), om)
		bx(L, cp + v(0, 0.78, -0.2), v(0.38, 0.2, 0.03), om, v(-8, 0, 0))
		for lp: Vector2 in [Vector2(-0.17, -0.16), Vector2(0.17, -0.16), Vector2(-0.17, 0.16), Vector2(0.17, 0.16)]:
			bx(L, cp + v(lp.x, 0.23, lp.y), v(0.02, 0.46, 0.02), chrome())
		bx(L, cp + v(0, 0.62, -0.19), v(0.02, 0.32, 0.02), chrome(), Vector3.ZERO, false)
	# Plafondlamp (platte witte schaal) met de blauwe hoepel eronder
	var lp := v(-0.95, RH, 1.6)
	part(L, "cyl", lp + v(0, -0.03, 0), v(0.12, 0.06, 0), mat(Color(0.75, 0.6, 0.4)), Vector3.ZERO, false)
	part(L, "sphere", lp + v(0, -0.12, 0), v(0.72, 0.14, 0), neon(Color(1.0, 0.97, 0.9), 1.1))
	var hb := lp + v(0, -0.43, 0)
	part(L, "torus", hb, v(0.42, 0, 0.026), glass(HOOP_BLUE, 0.85), v(90, 0, 0))
	part(L, "torus", hb, v(0.4, 0, 0.012), neon(HOOP_BLUE, 0.8), v(90, 0, 0), false)
	bx(L, lp + v(0, -0.2, 0), v(0.005, 0.04, 0.005), mat(Color(0.6, 0.5, 0.35)), Vector3.ZERO, false)
	gapr("Blue Hoop", 800, hb, v(0.3, 0.3, 0.12), Vector3.ZERO, true)
	light(lp + v(0, -0.3, 0), Color(1.0, 0.92, 0.8), 1.5, 5.0)


func _bar_and_kitchen() -> void:
	var zf := ZW - T * 0.5
	var counter := mat(Color(0.88, 0.88, 0.86), 0.35)
	var white := mat(Color(0.94, 0.94, 0.92), 0.4)
	# Open bar: werkblad door het gat, steunen eronder
	bx(L, v(0.72, 1.0, zf + 0.12), v(1.25, 0.04, 0.62), counter)
	bx(L, v(0.72, 0.5, zf + 0.06), v(1.15, 1.0, 0.04), mat(Color(0.42, 0.42, 0.46)), Vector3.ZERO, false)
	gapr("Bar Hatch", 400, v(0.72, 1.55, zf), v(1.0, 0.9, 0.4), Vector3.ZERO, true)
	gapr("Kitchen Door", 150, v(1.82, 1.0, zf), v(0.7, 1.9, 0.4), Vector3.ZERO, true)
	# Twee keramieken hanglampjes boven de bar (gaatjes laten licht door)
	for hx: float in [0.45, 1.0]:
		var hp := v(hx, 1.82, zf + 0.3)
		bx(L, hp + v(0, 0.35, 0), v(0.006, 0.7, 0.006), mat(BLACK), Vector3.ZERO, false)
		part(L, "cyl", hp, v(0.2, 0.14, 0), mat(Color(0.5, 0.25, 0.12), 0.6))
		part(L, "cyl", hp + v(0, 0.09, 0), v(0.1, 0.06, 0), mat(Color(0.5, 0.25, 0.12), 0.6), Vector3.ZERO, false)
		for k in 6:
			var a := k * TAU / 6.0
			part(L, "sphere", hp + v(cos(a) * 0.1, 0, sin(a) * 0.1), v(0.03, 0.03, 0), neon(Color(1.0, 0.8, 0.45), 4.0), Vector3.ZERO, false)
		light(hp + v(0, -0.12, 0), Color(1.0, 0.75, 0.45), 1.0, 2.5)
	# Keuken: aanrecht langs de rechtermuur (gootsteen, kookplaat, oven, bovenkastjes, tegeltjes)
	var kx := XB - 0.3
	var kz0 := KZ
	var kz1 := -0.75
	var kzc := (kz0 + kz1) * 0.5
	var kl := kz1 - kz0
	bx(L, v(kx, 0.44, kzc), v(0.6, 0.88, kl), white)
	bx(L, v(kx - 0.01, 0.9, kzc), v(0.62, 0.04, kl + 0.02), mat(Color(0.32, 0.3, 0.28), 0.4))
	bx(L, v(XB - 0.005, RH * 0.5, (KZ + ZW) * 0.5), v(0.01, RH, -KZ), tmat("tiles", _tiles(), Vector2(0.15, 0.15), 0.25), Vector3.ZERO, false)
	# Gootsteen met kraan
	var sz := KZ + 0.5
	bx(L, v(kx, 0.89, sz), v(0.38, 0.04, 0.5), chrome(), Vector3.ZERO, false)
	part(L, "torus", v(kx + 0.17, 1.15, sz), v(0.16, 0, 0.015), chrome(), v(0, 0, 90), false)
	bx(L, v(kx + 0.24, 1.0, sz), v(0.02, 0.22, 0.02), chrome(), Vector3.ZERO, false)
	# Kookplaat en oven
	var hz := KZ + 1.35
	bx(L, v(kx, 0.925, hz), v(0.5, 0.012, 0.58), mat(Color(0.08, 0.08, 0.08), 0.3), Vector3.ZERO, false)
	for b: Vector2 in [Vector2(-0.12, -0.14), Vector2(0.12, -0.14), Vector2(-0.12, 0.14), Vector2(0.12, 0.14)]:
		part(L, "torus", v(kx + b.x, 0.935, hz + b.y), v(0.1, 0, 0.012), mat(Color(0.25, 0.25, 0.27)), Vector3.ZERO, false)
	bx(L, v(kx - 0.301, 0.45, hz), v(0.01, 0.58, 0.58), chrome(), Vector3.ZERO, false)
	bx(L, v(kx - 0.307, 0.42, hz), v(0.01, 0.36, 0.48), mat(Color(0.05, 0.05, 0.05), 0.1), Vector3.ZERO, false)
	part(L, "sphere", v(kx - 0.3, 0.42, hz), v(0.05, 0.05, 0), neon(Color(1.0, 0.55, 0.2), 2.5), Vector3.ZERO, false)
	# Bovenkastjes met warme ledstrip eronder
	bx(L, v(XB - 0.18, 1.95, kzc), v(0.36, 0.6, kl), white)
	bx(L, v(XB - 0.3, 1.64, kzc), v(0.03, 0.015, kl - 0.1), neon(Color(1.0, 0.8, 0.55), 3.0), Vector3.ZERO, false)
	light(v(XB - 0.4, 1.5, kzc), Color(1.0, 0.78, 0.5), 0.7, 2.2)
	# Achtermuur: koelkast in de hoek, buitendeur (dicht, met glas)
	bx(L, v(0.33, 1.15, KZ + 0.35), v(0.64, 2.3, 0.7), white)
	for y: float in [0.6, 1.5]:
		bx(L, v(0.62, y, KZ + 0.71), v(0.02, 0.18, 0.02), mat(Color(0.45, 0.3, 0.2)), Vector3.ZERO, false)
	var dz := KZ + 0.005
	bx(L, v(1.15, 1.03, dz), v(0.85, 2.06, 0.02), mat(Color(0.88, 0.88, 0.86), 0.4), Vector3.ZERO, false)
	bx(L, v(1.15, 1.5, dz + 0.006), v(0.55, 0.8, 0.01), glass(Color(0.08, 0.1, 0.2), 0.8), Vector3.ZERO, false)
	bx(L, v(1.47, 1.0, dz + 0.03), v(0.12, 0.03, 0.04), chrome(), Vector3.ZERO, false)
	# Linkermuur: raam naar de tuin met een vensterbank-kastje en het koffiezetapparaat
	var wx := -T * 0.5
	bx(L, v(wx, 1.55, -1.05), v(0.02, 1.2, 1.4), glass(Color(0.05, 0.07, 0.15), 0.5))
	var wf := mat(Color(0.92, 0.92, 0.9), 0.5)
	for z: float in [-1.75, -1.05, -0.35]:
		bx(L, v(wx + 0.04, 1.55, z), v(0.06, 1.2, 0.05), wf, Vector3.ZERO, false)
	for y: float in [0.95, 2.15]:
		bx(L, v(wx + 0.04, y, -1.05), v(0.06, 0.05, 1.45), wf, Vector3.ZERO, false)
	bx(L, v(0.22, 0.44, -1.05), v(0.44, 0.88, 1.3), white)
	bx(L, v(0.22, 0.9, -1.05), v(0.46, 0.04, 1.34), mat(Color(0.32, 0.3, 0.28), 0.4))
	var cm := v(0.2, 0.92, -1.25)
	var blk := mat(Color(0.1, 0.1, 0.11), 0.35)
	bx(L, cm + v(0, 0.02, 0), v(0.26, 0.04, 0.22), blk)
	bx(L, cm + v(-0.06, 0.2, 0), v(0.14, 0.36, 0.22), blk)
	bx(L, cm + v(0.03, 0.34, 0), v(0.22, 0.08, 0.22), blk)
	part(L, "cyl", cm + v(0.06, 0.09, 0), v(0.1, 0.1, 0), glass(Color(0.3, 0.15, 0.08), 0.6), Vector3.ZERO, false)
	part(L, "cyl", cm + v(0.06, 0.07, 0), v(0.085, 0.05, 0), mat(Color(0.2, 0.1, 0.05), 0.2), Vector3.ZERO, false)
	part(L, "sphere", cm + v(0.012, 0.3, 0.0), v(0.02, 0.02, 0), neon(Color(1.0, 0.4, 0.15), 4.0), Vector3.ZERO, false)
	for k in 2:
		var mp := v(0.24, 0.92, -0.75 + k * 0.12)
		part(L, "cyl", mp + v(0, 0.045, 0), v(0.07, 0.09, 0), mat(Color(0.85, 0.4, 0.2) if k == 0 else Color(0.92, 0.92, 0.88), 0.4), Vector3.ZERO, false)
	part(L, "cyl", v(1.15, RH - 0.02, -1.3), v(0.3, 0.03, 0), neon(Color(1.0, 0.85, 0.6), 1.5), Vector3.ZERO, false)
	light(v(1.15, RH - 0.3, -1.3), Color(1.0, 0.8, 0.55), 0.6, 2.6)


func _hallway() -> void:
	var xc := (XB + XH) * 0.5
	# Deuren aan de uiteinden (dicht)
	for z: float in [ZH, ZB]:
		var zz := z + (0.008 if z == ZH else -0.008)
		bx(L, v(xc, 1.02, zz), v(0.8, 2.04, 0.015), mat(Color(0.9, 0.9, 0.88), 0.45), Vector3.ZERO, false)
		bx(L, v(xc + 0.3, 1.0, zz + (0.02 if z == ZH else -0.02)), v(0.1, 0.03, 0.04), chrome(), Vector3.ZERO, false)
	# Kapstok en een prentje
	bx(L, v(XH - 0.02, 1.7, 6.5), v(0.04, 0.06, 1.0), mat(Color(0.55, 0.35, 0.18)), Vector3.ZERO, false)
	for k in 4:
		bx(L, v(XH - 0.06, 1.65, 6.1 + k * 0.27), v(0.06, 0.015, 0.015), chrome(), Vector3.ZERO, false)
	bx(L, v(XB + T + 0.01, 1.5, 10.6), v(0.01, 0.4, 0.32), mat(Color(0.7, 0.6, 0.45)), Vector3.ZERO, false)
	for z: float in [5.0, 10.0]:
		part(L, "sphere", v(xc, RH - 0.08, z), v(0.25, 0.12, 0), neon(Color(1.0, 0.92, 0.8), 1.2), Vector3.ZERO, false)
		light(v(xc, RH - 0.4, z), Color(1.0, 0.9, 0.75), 0.5, 3.0)


func _bedroom() -> void:
	# Perzisch tapijt
	var rmin := Vector2(-1.7, 9.8)
	var rsz := Vector2(3.2, 2.9)
	var rug := tmat("persian", _persian(), rsz, 0.95, Vector2(-rmin.x / rsz.x, -rmin.y / rsz.y))
	bx(L, v(rmin.x + rsz.x * 0.5, 0.004, rmin.y + rsz.y * 0.5), v(rsz.x, 0.008, rsz.y), rug, Vector3.ZERO, false)
	# Bed tegen de donkerblauwe muur met het waterlelie-schilderij
	var dark := mat(Color(0.12, 0.08, 0.06), 0.5)
	bx(L, v(XA + 1.0, 0.18, 11.15), v(2.0, 0.36, 1.5), dark)
	bx(L, v(XA + 1.05, 0.44, 11.15), v(1.9, 0.18, 1.4), mat(Color(0.14, 0.13, 0.16), 0.95))
	bx(L, v(XA + 0.04, 0.55, 11.15), v(0.06, 1.0, 1.55), dark)
	part(L, "sphere", v(XA + 0.32, 0.6, 11.15), v(0.4, 0.16, 0), mat(Color(0.92, 0.9, 0.86), 1.0), Vector3.ZERO, false)
	bx(L, v(XA + 0.012, 1.55, 11.15), v(0.024, 1.0, 0.9), mat(Color(0.8, 0.65, 0.45)), Vector3.ZERO, false)
	bx(L, v(XA + 0.027, 1.55, 11.15), v(0.006, 0.94, 0.84), tmat("lilies", _lilies(), Vector2(0.84, 0.94), 0.8, Vector2(-10.73 / 0.84, -1.08 / 0.94)), Vector3.ZERO, false)
	# Raam met bordeaux gordijnen in de achtermuur
	var zf := ZB + T * 0.5
	bx(L, v(-0.55, 1.575, zf), v(2.1, 1.25, 0.02), glass(Color(0.05, 0.07, 0.15), 0.5))
	for side: float in [-1.0, 1.0]:
		for k in 5:
			bx(L, v(-0.55 + side * (0.85 + k * 0.08), (RH - 0.08) * 0.5, zf - 0.12 - (k % 2) * 0.03), v(0.09, RH - 0.08, 0.04), mat(VELVET, 0.95), Vector3.ZERO, k % 2 == 0)
	bx(L, v(-0.55, 0.88, zf - 0.12), v(2.2, 0.04, 0.22), mat(Color(0.92, 0.92, 0.9)), Vector3.ZERO, true)
	bx(L, v(-0.55, 0.5, zf - 0.08), v(1.6, 0.5, 0.06), mat(Color(0.92, 0.92, 0.9)), Vector3.ZERO, false)
	# Kledingkast (wit met houten deur)
	bx(L, v(XB - 0.32, 1.05, 10.2), v(0.62, 2.1, 1.2), mat(Color(0.92, 0.9, 0.86), 0.5))
	bx(L, v(XB - 0.64, 1.05, 10.5), v(0.01, 2.0, 0.55), mat(MAHOGANY, 0.4), Vector3.ZERO, false)
	# Slaapkamerdeur staat open
	bx(L, v(XB - 0.43, 1.02, 12.45 + 0.03), v(0.85, 2.04, 0.04), mat(Color(0.9, 0.9, 0.88), 0.45))
	gapr("Bedroom Door", 200, v(XB + T * 0.5, 1.0, 12.025), v(0.7, 1.9, 0.3), v(0, 90, 0), true)
	# Plafondventilator met bollamp (draait)
	var fc := v(-0.2, RH, 11.2)
	part(L, "cyl", fc + v(0, -0.1, 0), v(0.05, 0.2, 0), mat(Color(0.9, 0.9, 0.88)), Vector3.ZERO, false)
	part(L, "cyl", fc + v(0, -0.26, 0), v(0.2, 0.12, 0), mat(Color(0.92, 0.92, 0.9)))
	var fan := grp(fc + v(0, -0.27, 0), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 2.2})
	for k in 4:
		bx(fan, v(0, 0, 0), v(1.15, 0.015, 0.15), mat(Color(0.92, 0.9, 0.85), 0.5), v(0, k * 45.0, 0))
	part(L, "sphere", fc + v(0, -0.44, 0), v(0.24, 0.24, 0), neon(Color(1.0, 0.92, 0.75), 1.6), Vector3.ZERO, false)
	for k in 2:
		bx(L, v(fc.x - 0.05 + k * 0.1, RH - 0.62, fc.z), v(0.004, 0.36, 0.004), mat(Color(0.8, 0.75, 0.6)), Vector3.ZERO, false)
	L.add_pole((fc + v(0, -0.6, 0)) * s, 0.55 * s, 0.03 * s)
	light(fc + v(0, -0.6, 0), Color(1.0, 0.85, 0.6), 1.6, 5.0)
	# Schuifdeur: vaste helft met plissé, open helft erachter geschoven
	var alu := mat(Color(0.7, 0.72, 0.74), 0.3)
	bx(L, v(1.32, 1.05, ZS + 0.02), v(0.9, 2.1, 0.012), glass(Color(0.75, 0.8, 0.85), 0.25))
	bx(L, v(1.32, 1.5, ZS - 0.01), v(0.86, 1.05, 0.02), mat(Color(0.92, 0.88, 0.78), 0.9), Vector3.ZERO, false)
	bx(L, v(1.32, 1.05, ZS + 0.05), v(0.9, 2.1, 0.012), glass(Color(0.75, 0.8, 0.85), 0.25), Vector3.ZERO, false)
	for x: float in [0.0, 0.87, 1.8]:
		bx(L, v(x, 1.05, ZS), v(0.05, 2.1, 0.1), alu, Vector3.ZERO, x != 0.87)
	bx(L, v(0.9, 2.12, ZS), v(1.85, 0.05, 0.1), alu, Vector3.ZERO, false)
	gapr("Sliding Door", 300, v(0.43, 1.0, ZS), v(0.7, 1.9, 0.3), Vector3.ZERO, true)


func _lights() -> void:
	# Zacht vullicht zodat de hoeken niet zwart worden
	light(v(0, 1.8, 4.5), Color(1.0, 0.82, 0.6), 0.8, 7.0)
	light(v(0, 1.8, 11.2), Color(1.0, 0.75, 0.5), 0.5, 4.0)
	# Startplek: een muismat
	bx(L, v(0, 0.005, 8.0 / SCALE), v(0.36, 0.01, 0.28), neon(ORANGE, 1.0), Vector3.ZERO, false)


## Race: rondje door het hele huis.
func _race_course() -> void:
	var pts := [
		[v(0.0, 1.1, 5.6), 0.0, Vector2(0.7, 0.6)],
		[v(0.72, 1.5, -0.2), 0.0, Vector2(0.9, 0.75)],
		[v(1.2, 1.3, -1.3), 90.0, Vector2(0.7, 0.6)],
		[v(1.82, 1.0, -0.2), 180.0, Vector2(0.65, 1.0)],
		[v(XB + 0.06, 1.0, 3.825), 90.0, Vector2(0.65, 1.0)],
		[v(2.9, 1.2, 8.0), 0.0, Vector2(0.8, 0.8)],
		[v(XB + 0.06, 1.0, 12.025), 90.0, Vector2(0.65, 1.0)],
		[v(-0.2, 1.1, 11.2), 90.0, Vector2(0.8, 0.7)],
		[v(0.43, 1.0, ZS), 180.0, Vector2(0.65, 1.0)],
		[v(0.6, 1.0, 6.6), 0.0, Vector2(0.7, 0.6)],
	]
	for p in pts:
		L.add_race_gate((p[0] as Vector3) * s, float(p[1]), (p[2] as Vector2) * s)


# =================================================================== robotstofzuiger + kat

func _robot_vacuum(c: Vector3, rad: float) -> void:
	var rv := grp(c, Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": -0.35})
	var p := v(rad, 0.05, 0)
	part(rv, "cyl", p, v(0.35, 0.09, 0), mat(Color(0.12, 0.12, 0.14), 0.3))
	part(rv, "torus", p + v(0, 0.05, 0), v(0.3, 0, 0.02), neon(Color(0.2, 0.7, 1.0), 3.0), Vector3.ZERO, false)
	# De kat rijdt mee, als een broodje ("loaf"): pootjes ín het lijf, alleen de witte voetjes
	# piepen eronder uit. Witte snoet met roze neus hoog op de kop.
	var fur := mat(Color(0.2, 0.2, 0.22))
	var white := mat(Color(0.92, 0.92, 0.9))
	var cat := p + v(0, 0.07, 0)
	# Platte vachtbodem: de kat zit echt óp de stofzuiger
	part(rv, "cyl", cat + v(0, 0.035, -0.025), v(0.2, 0.02, 0), fur, Vector3.ZERO, false)
	part(rv, "sphere", cat + v(0, 0.062, -0.005), v(0.21, 0.13, 0), fur, Vector3.ZERO, false)
	part(rv, "sphere", cat + v(0, 0.055, -0.06), v(0.19, 0.115, 0), fur, Vector3.ZERO, false)
	for px: float in [-0.035, 0.035]:
		part(rv, "sphere", cat + v(px, 0.038, 0.088), v(0.045, 0.024, 0), white, Vector3.ZERO, false)
	part(rv, "cyl", cat + v(0.08, 0.04, -0.02), v(0.028, 0.17, 0), fur, Vector3(90, 0, 0), false)
	var hd := cat + v(0, 0.15, 0.065)
	part(rv, "sphere", hd, v(0.12, 0.11, 0), fur, Vector3.ZERO, false)
	part(rv, "sphere", hd + v(0, 0.0, 0.05), v(0.06, 0.042, 0), white, Vector3.ZERO, false)
	part(rv, "sphere", hd + v(0, 0.014, 0.078), v(0.022, 0.016, 0), mat(Color(1.0, 0.55, 0.68)), Vector3.ZERO, false)
	for ex: float in [-0.028, 0.028]:
		part(rv, "sphere", hd + v(ex, 0.03, 0.048), v(0.02, 0.02, 0), neon(YELLOW, 4.0), Vector3.ZERO, false)
		part(rv, "cone", hd + v(ex * 1.45, 0.065, -0.005), v(0.04, 0.05, 0), fur, Vector3.ZERO, false)
