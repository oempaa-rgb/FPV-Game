class_name LivingMap
extends BandoMap
## Vrije map: het echte huis van de speler, nagebouwd van foto's (1 eenheid = 1 meter bij een whoop).
## Grote kamer met groene muur, grijze hoekbank, boomstam-salontafel en de grote booglamp met
## twee oranje hoepels · bureau met beeldscherm · raam met velours gordijn · plafondlamp met
## blauwe hoepel · open bar en deuropening naar de keuken · houten wandmeubel en lattenplafond ·
## gang met deur naar de slaapkamer · slaapkamer met plafondventilator en schuifdeur naar de kamer.
## Erbij voor de whoop-lijnen: eettafel met stoelen en barkrukken · open vakkenkast als
## roomdivider · tv met kabelzooi en een kabelbundel langs het plafond · lichtsnoeren ·
## radiatoren met cv-leidingen · washok met cv-ketel achter een kattenluik en een ventilatiegat ·
## open gootsteenkastje · krabpaal met holletje · gat in de muur en een muizengat.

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
const COPPER := Color(0.72, 0.4, 0.22)
const SISAL := Color(0.72, 0.6, 0.42)
const FLAP_X := 2.88  # kattenluik in de deur van het washok (einde van de gang)

var _tex_mats: Dictionary = {}


func build_map() -> void:
	s = L.s * SCALE
	var first := L.get_child_count()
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
	_lr_dining()
	_lr_cubby_shelf()
	_lr_media()
	_lr_ceiling_cables()
	_lr_string_lights()
	_lr_heating()
	_lr_utility()
	_lr_cat_tree()
	_lr_cozy()
	_robot_vacuum(v(0.25, 0, 3.8), 0.8)
	_lr_merge(first)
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
	# Schuifdeur + een muizengat onderin naar de slaapkamer
	wall(XA, XB, ZS, true, white, [Rect2(-1.05, 0.0, 0.26, 0.26), Rect2(0.0, 0.0, 1.8, 2.1)])
	# Muur kamer/gang: ventilatiegat naar het washok, deur naar de gang, kapot gat in de
	# slaapkamermuur en de slaapkamerdeur
	wall(ZW, ZB, XB + T * 0.5, false, white, [Rect2(1.2, 1.95, 0.4, 0.35), Rect2(3.4, 0.0, 0.85, 2.05), Rect2(11.0, 0.85, 0.45, 0.5), Rect2(11.6, 0.0, 0.85, 2.05)])
	# Slaapkamer
	wall(ZS, ZB, XA - T * 0.5, false, navy)
	wall(XA, XB, ZB + T * 0.5, true, white, [Rect2(-1.6, 0.95, 2.1, 1.25)])
	# Keuken
	wall(KZ, ZW, -T * 0.5, false, white, [Rect2(-1.75, 0.95, 1.4, 1.2)])
	wall(0.0, XB, KZ - T * 0.5, true, white)
	wall(KZ, ZW, XB + T * 0.5, false, white)
	# Gang
	wall(ZH, ZB, XH + T * 0.5, false, white)
	wall(XB, XH, ZH - T * 0.5, true, white, [Rect2(FLAP_X - 0.12, 0.03, 0.24, 0.24)])
	# Washok achter de gangdeur (x XB..XH, z ZW..ZH)
	var utility := mat(Color(0.45, 0.52, 0.56), 0.9)
	wall(ZW, ZH, XH + T * 0.5, false, utility)
	wall(XB, XH, ZW - T * 0.5, true, utility)
	bx(L, v((XB + XH) * 0.5, -0.05, ZH * 0.5), v(XH - XB, 0.1, ZH), mat(Color(0.35, 0.35, 0.37), 0.8))
	bx(L, v((XB + XH) * 0.5, RH + 0.05, ZH * 0.5), v(XH - XB, 0.1, ZH), mat(Color(0.6, 0.62, 0.62)))
	# Washokkant van de gangmuren ook grijsblauw (dun laagje)
	var ux := XB + T + 0.003
	for zr: Vector2 in [Vector2(ZW, 1.2), Vector2(1.6, ZH)]:
		bx(L, v(ux, RH * 0.5, (zr.x + zr.y) * 0.5), v(0.006, RH, zr.y - zr.x), utility, Vector3.ZERO, false)
	bx(L, v(ux, 0.975, 1.4), v(0.006, 1.95, 0.4), utility, Vector3.ZERO, false)
	bx(L, v(ux, (2.3 + RH) * 0.5, 1.4), v(0.006, RH - 2.3, 0.4), utility, Vector3.ZERO, false)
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
	_ficus(v(XA + 0.55, 0, 4.0))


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
	# Dicht deel (oven) en een open gootsteenkastje bij de achtermuur
	var zo := -1.6
	bx(L, v(kx, 0.44, (zo + kz1) * 0.5), v(0.6, 0.88, kz1 - zo), white)
	_lr_sink_cupboard(kx, kz0, zo)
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
	var dm := mat(Color(0.9, 0.9, 0.88), 0.45)
	for z: float in [ZH, ZB]:
		var zz := z + (0.008 if z == ZH else -0.008)
		if z == ZB:
			bx(L, v(xc, 1.02, zz), v(0.8, 2.04, 0.015), dm, Vector3.ZERO, false)
		else:
			# Deur naar het washok, met onderin een kattenluik (open gat in de muur)
			var d0 := xc - 0.4
			var d1 := xc + 0.4
			var f0 := FLAP_X - 0.12
			var f1 := FLAP_X + 0.12
			bx(L, v((d0 + f0) * 0.5, 1.02, zz), v(f0 - d0, 2.04, 0.015), dm, Vector3.ZERO, false)
			bx(L, v((f1 + d1) * 0.5, 1.02, zz), v(d1 - f1, 2.04, 0.015), dm, Vector3.ZERO, false)
			bx(L, v(FLAP_X, (0.27 + 2.04) * 0.5, zz), v(0.24, 2.04 - 0.27, 0.015), dm, Vector3.ZERO, false)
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
	_lr_radiator(v(-0.55, 0.47, zf - 0.11), 1.5, 0.52, false)
	for px: float in [-1.28, 0.18]:
		lr_pipe([v(px, 0.24, zf - 0.11), v(px, 0.06, zf - 0.11), v(px, 0.06, zf - 0.02)], 0.03, mat(Color(0.93, 0.93, 0.9), 0.35), false)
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


# =================================================================== hulpjes (huiskamer)

const BOOK_COLS := [Color(0.62, 0.16, 0.14), Color(0.13, 0.3, 0.5), Color(0.85, 0.66, 0.25), Color(0.2, 0.45, 0.32),
	Color(0.9, 0.88, 0.82), Color(0.35, 0.2, 0.42), Color(0.12, 0.12, 0.14), Color(0.86, 0.45, 0.3)]


## Staaf of buis (cilinder) van a naar b.
func lr_rod(parent: Node3D, a: Vector3, b: Vector3, d: float, m: Material, collide: bool = true) -> void:
	var dv := b - a
	var ln := dv.length()
	if ln < 0.001:
		return
	var dn := dv / ln
	if dn.y < 0.0:
		dn = -dn
	var e := Basis(Quaternion(Vector3.UP, dn)).get_euler() * (180.0 / PI)
	part(parent, "cyl", (a + b) * 0.5, v(d, ln + d * 0.3, 0), m, e, collide)


## Leiding langs een rij punten, met bolletjes als bochtstukken.
func lr_pipe(pts: Array, d: float, m: Material, collide: bool = true) -> void:
	for i in pts.size() - 1:
		lr_rod(L, pts[i], pts[i + 1], d, m, collide)
	for i in range(1, pts.size() - 1):
		part(L, "sphere", pts[i], v(d * 1.25, d * 1.25, 0), m, Vector3.ZERO, false)


## Doorhangende kabel (parabool) van a naar b. Geeft de punten terug.
func lr_cable(a: Vector3, b: Vector3, sag: float, d: float, m: Material, n: int = 8, collide: bool = false) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	for i in n:
		lr_rod(L, pts[i], pts[i + 1], d, m, collide)
	return pts


## Alleen een botsvorm (voor rijen kleine spulletjes die zelf niet botsen).
func lr_solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos * s
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size * s
	cs.shape = b
	body.add_child(cs)
	L.add_child(body)


## Radiator met losse leden. c = midden; along_z = lengte langs Z (anders langs X).
func _lr_radiator(c: Vector3, length: float, h: float, along_z: bool) -> void:
	var m := mat(Color(0.93, 0.93, 0.9), 0.35)
	bx(L, c, v(0.05, h - 0.06, length) if along_z else v(length, h - 0.06, 0.05), m)
	var n := int(length / 0.065)
	for k in n:
		var o := -length * 0.5 + (k + 0.5) * length / n
		bx(L, c + (v(0, 0, o) if along_z else v(o, 0, 0)), v(0.1, h, 0.04) if along_z else v(0.04, h, 0.1), m, Vector3.ZERO, false)
	# Thermostaatkraan aan het eind
	var e := c + (v(0, -h * 0.5 + 0.06, -length * 0.5 - 0.05) if along_z else v(-length * 0.5 - 0.05, -h * 0.5 + 0.06, 0))
	part(L, "cyl", e, v(0.05, 0.08, 0), m, Vector3.ZERO, false)
	part(L, "cyl", e + v(0, 0.07, 0), v(0.06, 0.06, 0), mat(Color(0.85, 0.85, 0.85), 0.4), Vector3.ZERO, false)


# =================================================================== eettafel

## Eettafel met vier verschillende stoelen en twee barkrukken bij de bar.
func _lr_dining() -> void:
	var oak := mat(Color(0.62, 0.42, 0.22), 0.45)
	var c := v(0.3, 0, 1.75)
	bx(L, c + v(0, 0.745, 0), v(1.3, 0.035, 0.8), oak)
	# Zarge onder het blad, voetlatten tussen de poten: onder de tafel door blijft ~0,55 vrij
	for sz: float in [-0.36, 0.36]:
		bx(L, c + v(0, 0.69, sz), v(1.16, 0.07, 0.02), oak, Vector3.ZERO, false)
		bx(L, c + v(0, 0.12, sz), v(1.16, 0.025, 0.025), oak)
	for sx: float in [-0.59, 0.59]:
		bx(L, c + v(sx, 0.69, 0), v(0.02, 0.07, 0.7), oak, Vector3.ZERO, false)
		for sz: float in [-0.36, 0.36]:
			bx(L, c + v(sx, 0.365, sz), v(0.045, 0.73, 0.045), oak)
	gapr("Dining Dash", 450, c + v(0, 0.36, 0), v(0.55, 0.38, 0.2), v(0, 90, 0), true)
	# Tafelloper, kaarsjes, fruitschaal, bordjes
	bx(L, c + v(0, 0.765, 0), v(1.1, 0.004, 0.26), mat(Color(0.7, 0.3, 0.2), 0.9), Vector3.ZERO, false)
	for k in 3:
		var cp := c + v(-0.25 + k * 0.1, 0.767, 0.02 * (k - 1))
		var ch := 0.08 + k * 0.03
		part(L, "cyl", cp + v(0, ch * 0.5, 0), v(0.04, ch, 0), mat(Color(0.95, 0.92, 0.82), 0.8), Vector3.ZERO, false)
		part(L, "sphere", cp + v(0, ch + 0.02, 0), v(0.018, 0.035, 0), neon(Color(1.0, 0.7, 0.3), 5.0), Vector3.ZERO, false)
	light(c + v(-0.15, 1.0, 0), Color(1.0, 0.68, 0.38), 0.6, 2.0)
	part(L, "cyl", c + v(0.3, 0.79, 0), v(0.24, 0.05, 0), mat(Color(0.2, 0.35, 0.45), 0.3), Vector3.ZERO, false)
	for k in 4:
		part(L, "sphere", c + v(0.26 + (k % 2) * 0.08, 0.83 + (k / 2) * 0.04, -0.03 + k * 0.02), v(0.07, 0.07, 0), mat([Color(1.0, 0.55, 0.1), Color(0.85, 0.15, 0.1), Color(0.95, 0.85, 0.2)][k % 3], 0.5), Vector3.ZERO, false)
	for pz: float in [-0.25, 0.25]:
		for px: float in [-0.3, 0.32]:
			part(L, "cyl", c + v(px, 0.768, pz), v(0.2, 0.008, 0), mat(Color(0.95, 0.95, 0.93), 0.3), Vector3.ZERO, false)
	# Vier verschillende stoelen; de blauwe staat iets naar achteren (eronderdoor = Chair Dive)
	_lr_chair(v(0.0, 0, 1.08), 0.0, Color(0.45, 0.62, 0.5))
	_lr_chair(v(0.62, 0, 1.08), 0.0, Color(0.88, 0.64, 0.2))
	_lr_chair(v(-0.02, 0, 2.44), 180.0, Color(0.2, 0.32, 0.6))
	_lr_chair(v(0.7, 0, 2.52), 163.0, Color(0.78, 0.36, 0.22))
	gapr("Chair Dive", 550, v(-0.02, 0.22, 2.44), v(0.28, 0.28, 0.2), v(0, 180, 0), true)
	# Barkrukken onder het blad van de bar
	for sx: float in [0.42, 1.02]:
		_lr_stool(v(sx, 0, 0.5))


## Houten stoel met spijlenrug. Kijkt (lokaal) naar +Z; de rug zit aan -Z.
func _lr_chair(pos: Vector3, yaw: float, col: Color) -> void:
	var g := grp(pos, v(0, yaw, 0))
	var paint := mat(col, 0.5)
	bx(g, v(0, 0.45, 0), v(0.42, 0.035, 0.42), paint)
	bx(g, v(0, 0.48, 0.02), v(0.36, 0.03, 0.34), mat(col.lightened(0.3), 0.95), Vector3.ZERO, false)
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.18, 0.18]:
			bx(g, v(lx, 0.215, lz), v(0.03, 0.43, 0.03), paint)
		bx(g, v(lx, 0.72, -0.19), v(0.03, 0.52, 0.03), paint)
		# Zijlatjes (lopen langs Z, dus onder de zitting door blijft open)
		bx(g, v(lx, 0.13, 0), v(0.02, 0.02, 0.34), paint, Vector3.ZERO, false)
	bx(g, v(0, 0.95, -0.19), v(0.42, 0.07, 0.03), paint)
	bx(g, v(0, 0.6, -0.19), v(0.36, 0.03, 0.025), paint)
	for k in 3:
		bx(g, v(-0.09 + k * 0.09, 0.775, -0.19), v(0.022, 0.32, 0.02), paint)


func _lr_stool(pos: Vector3) -> void:
	var blk := mat(Color(0.1, 0.1, 0.11), 0.4)
	part(L, "cyl", pos + v(0, 0.74, 0), v(0.34, 0.045, 0), mat(Color(0.55, 0.33, 0.16), 0.4))
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		lr_rod(L, pos + v(cos(a) * 0.1, 0.72, sin(a) * 0.1), pos + v(cos(a) * 0.17, 0.0, sin(a) * 0.17), 0.022, blk)
	part(L, "torus", pos + v(0, 0.27, 0), v(0.3, 0, 0.018), blk, Vector3.ZERO, false)


# =================================================================== vakkenkast

## Open vakkenkast (4×4) als roomdivider tussen bureau en bank: door de lege vakken vliegen.
func _lr_cubby_shelf() -> void:
	var white := mat(Color(0.95, 0.94, 0.9), 0.45)
	var x0 := XA + 0.08
	var zc := 3.0
	var d := 0.34
	var cell := 0.32
	var pnl := 0.025
	var step := cell + pnl
	var hh := 4 * step + pnl
	var y0 := 0.04
	bx(L, v(x0 + hh * 0.5, y0 * 0.5, zc), v(hh - 0.06, y0, d - 0.06), mat(Color(0.2, 0.2, 0.2)))
	for i in 5:
		bx(L, v(x0 + pnl * 0.5 + i * step, y0 + hh * 0.5, zc), v(pnl, hh, d), white)
		bx(L, v(x0 + hh * 0.5, y0 + pnl * 0.5 + i * step, zc), v(hh, pnl, d), white)
	var open := [Vector2i(1, 1), Vector2i(3, 0), Vector2i(0, 2), Vector2i(2, 3), Vector2i(3, 2)]
	var bins := [Color(0.85, 0.62, 0.22), Color(0.2, 0.5, 0.5), Color(0.6, 0.3, 0.2), Color(0.55, 0.55, 0.58)]
	for i in 4:
		for j in 4:
			if Vector2i(i, j) in open:
				continue
			var cc := v(x0 + pnl + cell * 0.5 + i * step, y0 + pnl + cell * 0.5 + j * step, zc)
			match (i * 3 + j * 5) % 4:
				0:
					_lr_books(cc, cell, d, 1.0)
				1:
					bx(L, cc + v(0, -0.025, 0), v(cell - 0.03, cell - 0.05, d - 0.04), mat(bins[(i + j) % 4], 0.95))
					bx(L, cc + v(0, 0.09, -d * 0.5 + 0.015), v(0.08, 0.025, 0.012), mat(Color(0.3, 0.2, 0.12)), Vector3.ZERO, false)
				2:
					# Half vol: boeken links, rechts een smal kiergat
					_lr_books(cc, cell, d, 0.55)
				3:
					# Langspeelplaten
					for k in 9:
						bx(L, cc + v(-cell * 0.5 + 0.02 + k * 0.03, -0.01, 0), v(0.012, cell - 0.04, d - 0.06), mat(BOOK_COLS[(k + i) % BOOK_COLS.size()].darkened(0.4), 0.6), v(0, 0, (k - 4) * 1.5), false)
					lr_solid(cc + v(0, -0.01, 0), v(cell - 0.02, cell - 0.04, d - 0.06))
	var nook := v(x0 + pnl + cell * 0.5 + step, y0 + pnl + cell * 0.5 + step, zc)
	gapr("Book Nook", 550, nook, v(0.25, 0.25, 0.2), Vector3.ZERO, true)
	# Bovenop: hangplant, lavalamp, speakertje
	var top := y0 + hh
	var pp := v(x0 + 0.2, top, zc)
	part(L, "cyl", pp + v(0, 0.07, 0), v(0.16, 0.14, 0), mat(Color(0.85, 0.45, 0.3), 0.7))
	var leaf := mat(Color(0.2, 0.5, 0.18), 0.6)
	for side: float in [-1.0, 1.0]:
		for vn in 2:
			for k in 7:
				var lp := pp + v(-0.05 + vn * 0.1 + sin(k * 1.3) * 0.02, 0.12 - k * 0.075, side * (d * 0.5 + 0.02))
				bx(L, lp, v(0.06, 0.012, 0.05), leaf, v(0, k * 40.0, 25.0 * side), false)
	part(L, "sphere", pp + v(0, 0.18, 0), v(0.22, 0.12, 0), leaf, Vector3.ZERO, false)
	var ll := v(x0 + 0.72, top, zc)
	part(L, "cone", ll + v(0, 0.05, 0), v(0.11, 0.1, 0), mat(Color(0.75, 0.75, 0.78), 0.2), v(180, 0, 0), false)
	part(L, "cyl", ll + v(0, 0.2, 0), v(0.08, 0.22, 0), glass(Color(1.0, 0.3, 0.6), 0.6), Vector3.ZERO, false)
	for k in 3:
		part(L, "sphere", ll + v(0.01 * (k - 1), 0.13 + k * 0.07, 0), v(0.04 - k * 0.005, 0.05, 0), neon(Color(1.0, 0.45, 0.2), 3.0), Vector3.ZERO, false)
	part(L, "cone", ll + v(0, 0.34, 0), v(0.08, 0.06, 0), mat(Color(0.75, 0.75, 0.78), 0.2), Vector3.ZERO, false)
	light(ll + v(0, 0.25, 0), Color(1.0, 0.35, 0.55), 0.5, 1.4)
	bx(L, v(x0 + 1.15, top + 0.09, zc), v(0.14, 0.18, 0.14), mat(Color(0.15, 0.15, 0.17), 0.6))
	part(L, "cyl", v(x0 + 1.15, top + 0.09, zc - 0.071), v(0.09, 0.005, 0), mat(Color(0.3, 0.3, 0.32), 0.9), v(90, 0, 0), false)


## Rij boeken in een vak. frac = welk deel van de breedte vol staat.
func _lr_books(c: Vector3, w: float, d: float, frac: float) -> void:
	var x := c.x - w * 0.5 + 0.01
	var x_end := c.x - w * 0.5 + w * frac
	while x < x_end - 0.04:
		var bw := rng.randf_range(0.025, 0.05)
		var bh := rng.randf_range(0.19, 0.28)
		var col: Color = BOOK_COLS[rng.randi_range(0, BOOK_COLS.size() - 1)]
		bx(L, v(x + bw * 0.5, c.y - w * 0.5 + bh * 0.5, c.z), v(bw, bh, d - rng.randf_range(0.06, 0.12)), mat(col, 0.8), Vector3.ZERO, false)
		x += bw + 0.004
	# Laatste boek leunt schuin (als er plek is)
	if x + 0.09 < c.x + w * 0.5:
		bx(L, v(x + 0.05, c.y - w * 0.5 + 0.11, c.z), v(0.035, 0.24, d - 0.1), mat(BOOK_COLS[2], 0.8), v(0, 0, -22), false)
	lr_solid(v((c.x - w * 0.5 + x + 0.08) * 0.5, c.y - 0.02, c.z), v(x + 0.08 - (c.x - w * 0.5), w - 0.04, d - 0.06))


# =================================================================== tv en kabels

## Tv in de nis van het wandmeubel, met een kabelzooi die naar de vloer hangt.
func _lr_media() -> void:
	var zc := 8.575
	var xs := XB - 0.34
	var blk := mat(Color(0.03, 0.03, 0.035), 0.3)
	bx(L, v(xs, 0.81, zc), v(0.16, 0.012, 0.3), blk)
	bx(L, v(xs + 0.01, 0.835, zc), v(0.03, 0.05, 0.05), blk, Vector3.ZERO, false)
	bx(L, v(xs, 1.05, zc), v(0.035, 0.42, 0.96), blk)
	# Beeld: een pauzescherm met een zonsondergang (strepen + zon + bergjes)
	var sx := xs - 0.019
	var bands := [Color(0.25, 0.12, 0.45), Color(0.55, 0.2, 0.5), Color(0.9, 0.35, 0.4), Color(1.0, 0.6, 0.3)]
	for k in 4:
		bx(L, v(sx, 1.23 - k * 0.075, zc), v(0.004, 0.076, 0.92), neon(bands[k], 1.4), Vector3.ZERO, false)
	part(L, "cyl", v(sx - 0.002, 1.04, zc + 0.12), v(0.14, 0.004, 0), neon(Color(1.0, 0.85, 0.4), 2.5), v(0, 0, 90), false)
	bx(L, v(sx - 0.003, 0.925, zc), v(0.004, 0.11, 0.92), neon(Color(0.1, 0.05, 0.2), 0.6), Vector3.ZERO, false)
	for k in 3:
		bx(L, v(sx - 0.004, 0.94, zc - 0.32 + k * 0.3), v(0.004, 0.16, 0.16), neon(Color(0.12, 0.06, 0.22), 0.6), v(45, 0, 0), false)
	light(v(xs - 0.4, 1.05, zc), Color(0.6, 0.4, 0.9), 0.6, 2.2)
	# Kabels: onder de tv door, over de rand van de nis en naar de stekkerdoos op de vloer
	var cols := [Color(0.05, 0.05, 0.05), Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.12), Color(0.15, 0.15, 0.4), Color(0.05, 0.05, 0.05)]
	var strip := v(1.5, 0.02, 9.05)
	for k in 5:
		var cz := zc - 0.3 + k * 0.15
		var cm := mat(cols[k], 0.5)
		lr_pipe([v(xs + 0.04, 0.93, cz), v(xs + 0.04, 0.815, cz), v(1.79, 0.815, cz)], 0.012, cm, false)
		var foot := v(1.66 - k * 0.025, 0.012, cz + 0.12)
		lr_cable(v(1.79, 0.815, cz), foot, 0.05 + k * 0.02, 0.012, cm, 6, false)
		lr_cable(foot, strip + v(0.0, 0.0, -0.12 + k * 0.05), -0.04 + 0.03 * (k % 2), 0.012, cm, 5, false)
	# Stekkerdoos, router met lampjes en een spelcomputer op de vloer
	bx(L, strip, v(0.08, 0.04, 0.34), mat(Color(0.92, 0.92, 0.9), 0.4))
	bx(L, strip + v(0, 0.022, 0.14), v(0.03, 0.006, 0.03), neon(Color(1.0, 0.3, 0.1), 3.0), Vector3.ZERO, false)
	var rt := v(1.45, 0.0, 8.15)
	bx(L, rt + v(0, 0.03, 0), v(0.2, 0.06, 0.14), mat(Color(0.95, 0.95, 0.95), 0.3))
	for k in 4:
		part(L, "sphere", rt + v(-0.101, 0.035, -0.045 + k * 0.03), v(0.012, 0.012, 0), neon(GREEN if k != 2 else Color(0.3, 0.6, 1.0), 4.0), Vector3.ZERO, false)
	for k in 2:
		bx(L, rt + v(0.06, 0.16, -0.05 + k * 0.1), v(0.012, 0.22, 0.012), mat(Color(0.15, 0.15, 0.15)), v(0, 0, -10 + k * 20), false)
	bx(L, v(1.5, 0.04, 8.65), v(0.3, 0.08, 0.26), mat(Color(0.08, 0.08, 0.09), 0.3))
	bx(L, v(1.349, 0.045, 8.65), v(0.004, 0.012, 0.22), neon(Color(0.3, 0.5, 1.0), 3.0), Vector3.ZERO, false)
	part(L, "torus", v(1.42, 0.01, 8.95), v(0.2, 0, 0.012), mat(Color(0.05, 0.05, 0.05), 0.5), Vector3.ZERO, false)
	# Opgerold oranje verlengsnoer aan een haak: een mini-hoepel voor tinywhoops
	var lp := v(1.62, 1.72, 7.6)
	lr_rod(L, v(x_front(), 1.88, 7.6), v(1.6, 1.88, 7.6), 0.012, chrome(), false)
	part(L, "torus", lp, v(0.3, 0, 0.026), mat(Color(1.0, 0.45, 0.1), 0.5), v(90, 0, 0))
	part(L, "torus", lp + v(0, -0.01, 0.02), v(0.28, 0, 0.012), mat(Color(1.0, 0.45, 0.1), 0.5), v(90, 0, 0), false)
	gapr("Cable Loop", 650, lp, v(0.18, 0.18, 0.1), Vector3.ZERO, true)


## Voorkant van het wandmeubel.
func x_front() -> float:
	return XB - 0.48


## Kabelbundel langs het plafond: van het wandmeubel, met klemmetjes, naar het bureau.
func _lr_ceiling_cables() -> void:
	var pts := [v(2.2, 2.44, 8.2), v(0.7, 2.44, 5.2), v(-0.9, 2.44, 3.4), v(-2.2, 2.44, 2.6)]
	var sags := [0.3, 0.28, 0.16]
	var cms := [mat(Color(0.04, 0.04, 0.04), 0.5), mat(Color(0.9, 0.9, 0.88), 0.5), mat(Color(0.35, 0.35, 0.38), 0.5)]
	for i in 3:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dir := (b - a).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		for k in 3:
			var o := side * (k - 1) * 0.035
			lr_cable(a + o, b + o, sags[i] + k * 0.03, 0.022 if k == 0 else 0.014, cms[k], 10, k == 0)
		bx(L, b + v(0, 0.04, 0), v(0.06, 0.03, 0.06), mat(Color(0.9, 0.9, 0.88)), Vector3.ZERO, false)
	# Omhoog uit het wandmeubel en omlaag naar het bureau
	for k in 3:
		lr_rod(L, v(2.2, 2.06, 8.2 + (k - 1) * 0.03), v(2.2, 2.45, 8.2 + (k - 1) * 0.03), 0.014, cms[k], false)
		lr_rod(L, v(-2.2, 2.45, 2.6 + (k - 1) * 0.03), v(-2.2, 0.76, 2.35 + (k - 1) * 0.03), 0.014, cms[k], false)
	# Tussen kabel en plafond door
	var a0: Vector3 = pts[0]
	var b0: Vector3 = pts[1]
	var dd := (b0 - a0).normalized()
	var mid := (a0 + b0) * 0.5
	gapr("Over The Wire", 600, v(mid.x, 2.33, mid.z), v(0.5, 0.22, 0.12), v(0, rad_to_deg(atan2(-dd.z, dd.x)), 0), true)


## Lichtsnoeren met warme lampjes: langs het raam, boven de bank en boven het bed.
func _lr_string_lights() -> void:
	var wire := mat(Color(0.15, 0.14, 0.1), 0.6)
	var cols := [neon(Color(1.0, 0.75, 0.4), 4.0), neon(Color(1.0, 0.5, 0.3), 4.0), neon(Color(1.0, 0.88, 0.6), 4.0)]
	var strands := [
		[v(-2.22, 2.42, 0.42), v(-0.25, 2.42, 0.42), 0.32],
		[v(-0.25, 2.42, 0.42), v(1.4, 2.42, 0.42), 0.26],
		[v(XA + 0.05, 2.38, 4.5), v(XA + 0.05, 2.38, 6.6), 0.2],
		[v(XA + 0.05, 2.38, 6.6), v(XA + 0.05, 2.38, 8.8), 0.2],
		[v(XA + 0.05, 2.42, 10.1), v(XA + 0.05, 2.42, 11.15), 0.18],
		[v(XA + 0.05, 2.42, 11.15), v(XA + 0.05, 2.42, 12.2), 0.18],
	]
	for st: Array in strands:
		var pts := lr_cable(st[0], st[1], st[2], 0.006, wire, 12, false)
		for i in range(1, pts.size() - 1):
			part(L, "sphere", pts[i] + v(0, -0.025, 0), v(0.035, 0.045, 0), cols[i % 3], Vector3.ZERO, false)
		light(pts[6] + v(0, -0.1, 0), Color(1.0, 0.72, 0.42), 0.45, 1.8)


# =================================================================== cv en washok

## Radiator in de kamer onder het ventilatiegat, met koperen leidingen naar het washok,
## en de cv-leidingen langs het gangplafond (met een beugel over de gang heen).
func _lr_heating() -> void:
	var white := mat(Color(0.93, 0.93, 0.9), 0.35)
	var cu := mat(COPPER, 0.3)
	var rx := XB - 0.08
	_lr_radiator(v(rx, 0.45, 1.5), 1.4, 0.55, true)
	lr_pipe([v(rx, 0.2, 0.78), v(rx, 0.06, 0.72), v(rx, 0.0, 0.72)], 0.03, white, false)
	# Stijgleidingen langs de muur, door de muur boven het ventilatiegat het washok in
	lr_pipe([v(rx, 0.62, 2.22), v(XB - 0.04, 0.62, 2.3), v(XB - 0.04, 2.38, 2.3), v(XB - 0.04, 2.38, 1.47), v(3.1, 2.38, 1.47)], 0.035, cu, true)
	lr_pipe([v(rx, 0.62, 0.78), v(XB - 0.1, 0.62, 0.7), v(XB - 0.1, 2.44, 0.7), v(XB - 0.1, 2.44, 1.36), v(3.1, 2.44, 1.36)], 0.03, cu, true)
	for bz: float in [0.7, 2.3]:
		for by: float in [1.2, 2.0]:
			bx(L, v(XB - 0.02, by, bz), v(0.04, 0.03, 0.05), mat(Color(0.6, 0.6, 0.62), 0.4), Vector3.ZERO, false)
	# Ventilatiegat: kozijntje en een rooster dat aan één schroef hangt
	var vf := mat(Color(0.92, 0.92, 0.9), 0.5)
	var vx := XB - 0.005
	for y: float in [1.95, 2.3]:
		bx(L, v(vx, y, 1.4), v(0.02, 0.03, 0.46), vf, Vector3.ZERO, false)
	for z: float in [1.2, 1.6]:
		bx(L, v(vx, 2.125, z), v(0.02, 0.38, 0.03), vf, Vector3.ZERO, false)
	var gr := grp(v(XB - 0.02, 1.92, 1.62), v(-28, 0, 0))
	for k in 6:
		bx(gr, v(0, -0.17, -0.02 - k * 0.065), v(0.01, 0.33, 0.015), vf, Vector3.ZERO, false)
	bx(gr, v(0, -0.005, -0.18), v(0.01, 0.02, 0.38), vf, Vector3.ZERO, false)
	bx(gr, v(0, -0.335, -0.18), v(0.01, 0.02, 0.38), vf, Vector3.ZERO, false)
	gapr("Boiler Vent", 650, v(XB + T * 0.5, 2.125, 1.4), v(0.32, 0.28, 0.3), v(0, 90, 0), true)
	# Gang: twee koperen leidingen langs het plafond
	var hall := mat(COPPER.darkened(0.1), 0.3)
	lr_pipe([v(3.22, 2.05, 1.95), v(3.22, 2.45, 1.95), v(3.22, 2.45, 12.9)], 0.03, hall, true)
	lr_pipe([v(3.36, 2.05, 2.05), v(3.36, 2.39, 2.05), v(3.36, 2.39, 6.0), v(3.36, 1.9, 6.0), v(2.46, 1.9, 6.0), v(2.46, 2.39, 6.0), v(2.46, 2.39, 9.0), v(2.47, 0.72, 9.0)], 0.035, hall, true)
	for z in range(3, 13, 2):
		bx(L, v(3.29, 2.47, float(z) + 0.5), v(0.2, 0.03, 0.03), mat(Color(0.5, 0.5, 0.52), 0.4), Vector3.ZERO, false)
	gapr("Pipe Window", 450, v(2.9, 2.17, 6.0), v(0.75, 0.36, 0.2), Vector3.ZERO, true)
	# Radiator in de gang
	_lr_radiator(v(XB + T + 0.08, 0.46, 9.6), 1.0, 0.5, true)


## Washok achter de gangdeur: cv-ketel, boiler, wasmachine, droogrek en een kale lamp.
## Erin via het kattenluik, eruit via het ventilatiegat boven de radiator in de kamer.
func _lr_utility() -> void:
	var white := mat(Color(0.93, 0.93, 0.9), 0.4)
	var cu := mat(COPPER, 0.3)
	# CV-ketel aan de buitenmuur, met display en blauwe waakvlam
	var bp := v(XH - 0.17, 1.75, 1.9)
	bx(L, bp, v(0.3, 0.6, 0.42), white)
	bx(L, bp + v(-0.151, 0.16, 0), v(0.004, 0.06, 0.15), neon(Color(0.3, 0.65, 1.0), 1.6), Vector3.ZERO, false)
	part(L, "sphere", bp + v(-0.152, -0.12, 0.1), v(0.03, 0.05, 0), neon(Color(0.3, 0.5, 1.0), 5.0), Vector3.ZERO, false)
	for k in 4:
		var pz := bp.z - 0.15 + k * 0.1
		var py := 1.05 - k * 0.09
		lr_pipe([v(bp.x - 0.06, 1.45, pz), v(bp.x - 0.06, py, pz), v(XH - 0.02, py, pz)], 0.025, cu, k == 0)
		if k % 2 == 0:
			bx(L, v(bp.x - 0.06, 1.25, pz), v(0.05, 0.02, 0.05), mat(RED if k == 0 else BLUE, 0.5), Vector3.ZERO, false)
	# Boiler (warmwatervat) met een leiding naar het plafond
	var wh := v(XH - 0.32, 0, 0.36)
	part(L, "cyl", wh + v(0, 0.75, 0), v(0.48, 1.5, 0), white)
	part(L, "hemi", wh + v(0, 1.5, 0), v(0.48, 0.16, 0), white, Vector3.ZERO, false)
	lr_pipe([wh + v(0, 1.55, 0), wh + v(0, 2.42, 0), v(wh.x, 2.42, 1.95), v(bp.x - 0.05, 2.42, 1.95), v(bp.x - 0.05, 2.05, 1.95)], 0.03, cu, true)
	# Wasmachine met glazen deur
	var wm := v(XH - 0.3, 0, 1.06)
	bx(L, wm + v(0, 0.43, 0), v(0.55, 0.86, 0.56), white)
	part(L, "torus", wm + v(-0.278, 0.38, 0), v(0.36, 0, 0.04), chrome(), v(0, 0, 90), false)
	part(L, "cyl", wm + v(-0.279, 0.38, 0), v(0.29, 0.008, 0), glass(Color(0.2, 0.35, 0.55), 0.8), v(0, 0, 90), false)
	bx(L, wm + v(-0.279, 0.78, 0.12), v(0.006, 0.04, 0.12), neon(Color(0.3, 1.0, 0.5), 2.0), Vector3.ZERO, false)
	# Plankje met wasmiddel boven de wasmachine
	bx(L, v(XH - 0.11, 1.25, 1.06), v(0.22, 0.025, 0.6), mat(Color(0.55, 0.35, 0.18)))
	for k in 4:
		part(L, "cyl", v(XH - 0.11, 1.33, 0.86 + k * 0.13), v(0.08, 0.15 - (k % 2) * 0.04, 0), mat([Color(0.2, 0.5, 0.9), Color(1.0, 0.5, 0.2), Color(0.3, 0.8, 0.4), Color(0.9, 0.2, 0.4)][k], 0.4), Vector3.ZERO, false)
	# Droogrek met wasgoed
	var rk := v(2.66, 0, 1.75)
	var rm := mat(Color(0.85, 0.85, 0.87), 0.3)
	for ez: float in [-0.4, 0.4]:
		lr_rod(L, rk + v(-0.2, 0, ez), rk + v(0, 0.85, ez), 0.015, rm)
		lr_rod(L, rk + v(0.2, 0, ez), rk + v(0, 0.85, ez), 0.015, rm)
	var wash := [Color(0.2, 0.6, 0.65), Color(0.9, 0.3, 0.3), Color(0.95, 0.85, 0.3), Color(0.92, 0.92, 0.95), Color(0.5, 0.3, 0.6)]
	for k in 5:
		var rx := -0.16 + k * 0.08
		var ry := 0.85 - absf(rx) * 4.25
		lr_rod(L, rk + v(rx, ry, -0.42), rk + v(rx, ry, 0.42), 0.01, rm, false)
		if k != 2:
			bx(L, rk + v(rx, ry - 0.12, -0.18 + (k % 2) * 0.3), v(0.008, 0.24, 0.24 - k * 0.02), mat(wash[k], 0.95), Vector3.ZERO, false)
	lr_solid(rk + v(0, 0.42, 0), v(0.36, 0.84, 0.8))
	# Bezem in de hoek en een kale lamp aan het snoer
	lr_rod(L, v(2.5, 0.05, 0.12), v(2.47, 1.3, 0.1), 0.025, mat(Color(0.6, 0.4, 0.2)), false)
	bx(L, v(2.5, 0.05, 0.12), v(0.3, 0.08, 0.06), mat(Color(0.8, 0.2, 0.2)), v(0, 30, 0), false)
	var bulb := v(2.72, RH, 0.5)
	lr_rod(L, bulb, bulb + v(0, -0.32, 0), 0.008, mat(BLACK), false)
	part(L, "sphere", bulb + v(0, -0.37, 0), v(0.07, 0.09, 0), neon(Color(1.0, 0.85, 0.55), 2.0), Vector3.ZERO, false)
	light(bulb + v(0, -0.5, 0), Color(1.0, 0.78, 0.5), 0.3, 2.0)
	# Kattenluik in de gangdeur: kozijntje aan de gangkant, klepje open naar binnen
	var fz := ZH + 0.012
	var fm := mat(Color(0.35, 0.35, 0.38), 0.4)
	for y: float in [0.03, 0.27]:
		bx(L, v(FLAP_X, y, fz), v(0.28, 0.025, 0.012), fm, Vector3.ZERO, false)
	for fx: float in [FLAP_X - 0.13, FLAP_X + 0.13]:
		bx(L, v(fx, 0.15, fz), v(0.025, 0.27, 0.012), fm, Vector3.ZERO, false)
	bx(L, v(FLAP_X, 0.27 - 0.11 * cos(deg_to_rad(75.0)), ZH - T - 0.11 * sin(deg_to_rad(75.0))), v(0.22, 0.22, 0.008), glass(Color(0.4, 0.3, 0.2), 0.6), v(75, 0, 0), false)
	gapr("Cat Flap", 750, v(FLAP_X, 0.15, ZH - T * 0.5), v(0.2, 0.2, 0.3), Vector3.ZERO, true)


## Open gootsteenkastje: deurtjes open, sifon en leidingen erin (z0 = achtermuur, z1 = ovenblok).
func _lr_sink_cupboard(kx: float, z0: float, z1: float) -> void:
	var white := mat(Color(0.94, 0.94, 0.92), 0.4)
	var inside := mat(Color(0.6, 0.55, 0.48), 0.8)
	var zc := (z0 + z1) * 0.5
	var ln := z1 - z0
	var fx := kx - 0.3
	bx(L, v(kx, 0.04, zc), v(0.6, 0.08, ln), inside)
	bx(L, v(kx + 0.28, 0.48, zc), v(0.04, 0.8, ln), inside)
	bx(L, v(kx, 0.48, z0 + 0.02), v(0.6, 0.8, 0.04), white)
	bx(L, v(kx, 0.48, z1 - 0.02), v(0.6, 0.8, 0.04), white)
	bx(L, v(kx, 0.865, zc), v(0.6, 0.03, ln), white)
	# Deurtjes staan open
	for dk in 2:
		var hz := z0 + 0.04 if dk == 0 else z1 - 0.04
		var yaw := -80.0 if dk == 0 else -100.0
		var dv := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
		bx(L, v(fx - 0.01, 0.47, hz) + dv * 0.23, v(0.02, 0.76, 0.46), white, v(0, yaw, 0))
		bx(L, v(fx - 0.01, 0.62, hz) + dv * 0.4 + Vector3(-dv.z, 0, dv.x) * 0.02 * (1 if dk == 0 else -1), v(0.015, 0.12, 0.015), chrome(), v(0, yaw, 0), false)
	# Gootsteenbak hangt in het kastje, met sifon en kraantjes
	var sz := z0 + 0.5
	bx(L, v(kx, 0.79, sz), v(0.34, 0.14, 0.44), chrome())
	var pvc := mat(Color(0.75, 0.75, 0.78), 0.5)
	lr_pipe([v(kx, 0.72, sz), v(kx, 0.42, sz), v(kx - 0.02, 0.38, sz + 0.07), v(kx, 0.42, sz + 0.14), v(kx, 0.52, sz + 0.14), v(kx + 0.28, 0.52, sz + 0.14)], 0.045, pvc, true)
	for k in 2:
		var pz := sz - 0.16 + k * 0.08
		lr_pipe([v(kx + 0.27, 0.32, pz), v(kx + 0.12, 0.32, pz), v(kx + 0.12, 0.72, pz)], 0.015, chrome(), false)
		part(L, "cyl", v(kx + 0.2, 0.35, pz), v(0.035, 0.04, 0), mat(RED if k == 0 else BLUE, 0.5), Vector3.ZERO, false)
	part(L, "cyl", v(kx + 0.08, 0.2, z0 + 0.15), v(0.1, 0.22, 0), mat(Color(0.2, 0.5, 0.9), 0.4), Vector3.ZERO, false)
	part(L, "cyl", v(kx - 0.05, 0.19, z1 - 0.17), v(0.2, 0.2, 0), mat(Color(0.85, 0.2, 0.15), 0.6))
	gapr("Sink Cupboard", 500, v(fx + 0.03, 0.46, zc), v(0.7, 0.55, 0.2), v(0, 90, 0), true)


# =================================================================== krabpaal

## Krabpaal in de slaapkamer: holletje met twee ronde gaten (erdoorheen), palen, plateaus
## en bovenin een slapende rode kat.
func _lr_cat_tree() -> void:
	var c := v(-1.4, 0, 9.93)
	var carpet := mat(Color(0.58, 0.55, 0.52), 1.0)
	var sis := mat(SISAL, 0.95)
	bx(L, c + v(0, 0.015, 0), v(0.56, 0.03, 0.56), carpet)
	var hb := c + v(0, 0.03, 0)
	var bs := 0.42
	var hole := 0.22
	var e := (bs - hole) * 0.5
	bx(L, hb + v(0, bs - 0.015, 0), v(bs, 0.03, bs), carpet)
	for sz: float in [-1.0, 1.0]:
		bx(L, hb + v(0, bs * 0.5, sz * (bs * 0.5 - 0.015)), v(bs, bs, 0.03), carpet)
	for sx: float in [-1.0, 1.0]:
		var fx := hb.x + sx * (bs * 0.5 - 0.015)
		bx(L, v(fx, hb.y + e * 0.5, c.z), v(0.03, e, bs), carpet)
		bx(L, v(fx, hb.y + bs - e * 0.5, c.z), v(0.03, e, bs), carpet)
		bx(L, v(fx, hb.y + bs * 0.5, c.z - bs * 0.5 + e * 0.5), v(0.03, hole, e), carpet)
		bx(L, v(fx, hb.y + bs * 0.5, c.z + bs * 0.5 - e * 0.5), v(0.03, hole, e), carpet)
		part(L, "torus", v(fx + sx * 0.012, hb.y + bs * 0.5, c.z), v(hole + 0.03, 0, 0.025), sis, v(0, 0, 90), false)
	gapr("Cat Condo", 700, hb + v(0, bs * 0.5, 0), v(0.18, 0.18, 0.2), v(0, 90, 0), true)
	# Palen en plateaus
	var top := hb.y + bs
	part(L, "cyl", v(c.x - 0.15, (top + 1.45) * 0.5, c.z - 0.13), v(0.09, 1.45 - top, 0), sis)
	part(L, "cyl", v(c.x + 0.15, (top + 0.95) * 0.5, c.z + 0.13), v(0.09, 0.95 - top, 0), sis)
	bx(L, v(c.x + 0.12, 0.965, c.z + 0.08), v(0.42, 0.03, 0.42), carpet)
	part(L, "cyl", v(c.x - 0.1, 1.465, c.z - 0.05), v(0.46, 0.03, 0), carpet)
	part(L, "torus", v(c.x - 0.1, 1.5, c.z - 0.05), v(0.46, 0, 0.06), carpet, Vector3.ZERO, false)
	# Speeltje aan een touwtje
	lr_rod(L, v(c.x + 0.3, 0.95, c.z + 0.2), v(c.x + 0.3, 0.72, c.z + 0.2), 0.006, mat(Color(0.9, 0.9, 0.85)), false)
	part(L, "sphere", v(c.x + 0.3, 0.7, c.z + 0.2), v(0.06, 0.06, 0), mat(Color(1.0, 0.35, 0.6), 0.9), Vector3.ZERO, false)
	# Rode kat, opgerold in het mandje
	var fur := mat(Color(0.85, 0.45, 0.18), 0.9)
	var cat := v(c.x - 0.1, 1.5, c.z - 0.05)
	part(L, "sphere", cat + v(0, 0.06, 0), v(0.3, 0.14, 0), fur, Vector3.ZERO, false)
	part(L, "sphere", cat + v(0.09, 0.1, 0.06), v(0.13, 0.11, 0), fur, Vector3.ZERO, false)
	for ex: float in [-0.03, 0.03]:
		part(L, "cone", cat + v(0.09 + ex, 0.17, 0.06 + ex), v(0.04, 0.05, 0), fur, Vector3.ZERO, false)
	part(L, "torus", cat + v(-0.02, 0.03, 0), v(0.3, 0, 0.04), fur, Vector3.ZERO, false)


# =================================================================== gezellige spulletjes

func _lr_cozy() -> void:
	# Bank: plaid over de leuning en kleurige kussens
	var knit := mat(Color(0.85, 0.6, 0.2), 1.0)
	bx(L, v(XA + 0.15, 0.83, 7.9), v(0.3, 0.03, 0.7), knit, Vector3.ZERO, false)
	bx(L, v(XA + 0.29, 0.62, 7.9), v(0.03, 0.4, 0.7), knit, v(0, 0, 8), false)
	bx(L, v(XA + 0.33, 0.6, 6.0), v(0.12, 0.34, 0.36), mat(Color(0.2, 0.5, 0.5), 1.0), v(0, 0, 14), false)
	bx(L, v(XA + 0.33, 0.6, 6.8), v(0.12, 0.3, 0.32), mat(Color(0.7, 0.3, 0.2), 1.0), v(0, 10, 10), false)
	# Salontafel: boekjes, mok, kaarsjes op een plateau, afstandsbediening
	var ty := 0.445
	for k in 3:
		bx(L, v(0.58, ty + 0.015 + k * 0.03, 6.72), v(0.22 - k * 0.02, 0.028, 0.3 - k * 0.03), mat(BOOK_COLS[k * 2], 0.8), v(0, k * 9.0, 0), false)
	part(L, "cyl", v(0.5, ty + 0.045, 7.3), v(0.08, 0.09, 0), mat(Color(0.9, 0.9, 0.85), 0.4), Vector3.ZERO, false)
	part(L, "torus", v(0.545, ty + 0.05, 7.3), v(0.05, 0, 0.01), mat(Color(0.9, 0.9, 0.85), 0.4), v(90, 0, 0), false)
	part(L, "cyl", v(0.7, ty + 0.01, 7.55), v(0.2, 0.012, 0), mat(Color(0.2, 0.2, 0.22), 0.4), Vector3.ZERO, false)
	for k in 3:
		var cp := v(0.66 + (k % 2) * 0.07, ty + 0.016, 7.5 + k * 0.05)
		part(L, "cyl", cp + v(0, 0.03 + k * 0.01, 0), v(0.045, 0.06 + k * 0.02, 0), mat(Color(0.95, 0.92, 0.85), 0.8), Vector3.ZERO, false)
		part(L, "sphere", cp + v(0, 0.075 + k * 0.02, 0), v(0.016, 0.03, 0), neon(Color(1.0, 0.7, 0.3), 5.0), Vector3.ZERO, false)
	light(v(0.7, 0.7, 7.55), Color(1.0, 0.65, 0.35), 0.45, 1.6)
	bx(L, v(0.62, ty + 0.01, 7.0), v(0.05, 0.015, 0.16), mat(Color(0.1, 0.1, 0.1), 0.4), v(0, 20, 0), false)
	# Zwevende plantenplank boven het bureau, met hangplantjes
	var wood := mat(Color(0.55, 0.35, 0.18), 0.5)
	bx(L, v(XA + 0.1, 1.88, 1.7), v(0.2, 0.025, 1.05), wood)
	var leaf := mat(Color(0.22, 0.52, 0.2), 0.6)
	for k in 3:
		var pz := 1.35 + k * 0.35
		part(L, "cyl", v(XA + 0.1, 1.95, pz), v(0.11, 0.11, 0), mat([Color(0.85, 0.45, 0.3), Color(0.95, 0.95, 0.92), Color(0.3, 0.35, 0.4)][k], 0.6), Vector3.ZERO, false)
		part(L, "sphere", v(XA + 0.1, 2.03, pz), v(0.16, 0.1, 0), leaf, Vector3.ZERO, false)
		for j in 6 + k * 2:
			bx(L, v(XA + 0.19 + sin(j * 1.7) * 0.015, 1.9 - j * 0.06, pz + sin(j * 0.9) * 0.04), v(0.04, 0.01, 0.05), leaf, v(0, j * 35.0, 30), false)
	# Keuken: pannenrek aan het plafond en voerbakjes van de kat
	lr_rod(L, v(0.75, 2.14, -2.25), v(1.55, 2.14, -2.25), 0.02, chrome(), false)
	for hx: float in [0.75, 1.55]:
		lr_rod(L, v(hx, 2.14, -2.25), v(hx, RH, -2.25), 0.012, chrome(), false)
	var pans := [Color(0.72, 0.4, 0.22), Color(0.08, 0.08, 0.09), Color(0.8, 0.2, 0.15)]
	for k in 3:
		var px := 0.92 + k * 0.23
		bx(L, v(px, 2.0, -2.25), v(0.022, 0.2, 0.012), mat(Color(0.12, 0.12, 0.12)), Vector3.ZERO, false)
		part(L, "cyl", v(px, 1.8 + k * 0.03, -2.25), v(0.24 - k * 0.03, 0.04, 0), mat(pans[k], 0.35), v(90, 0, 0))
	for k in 2:
		part(L, "cyl", v(0.62 + k * 0.14, 0.02, -0.55), v(0.12, 0.04, 0), mat(Color(0.3, 0.6, 0.9) if k == 0 else Color(0.95, 0.6, 0.7), 0.4), Vector3.ZERO, false)
	# Muizengat onderin de schuifdeurmuur: houten randje en donker binnenin
	var mh := mat(Color(0.3, 0.18, 0.1), 0.6)
	for side: float in [-1.0, 1.0]:
		var zf := ZS + side * (T * 0.5 + 0.004)
		bx(L, v(-0.92, 0.27, zf), v(0.32, 0.03, 0.008), mh, Vector3.ZERO, false)
		for hx: float in [-1.065, -0.775]:
			bx(L, v(hx, 0.135, zf), v(0.03, 0.27, 0.008), mh, Vector3.ZERO, false)
	gapr("Mouse Hole", 700, v(-0.92, 0.13, ZS), v(0.2, 0.2, 0.3), Vector3.ZERO, true)
	# Kapot gat in de slaapkamermuur (gang ↔ slaapkamer): baksteen in de rand, brokjes op de vloer
	var brick := mat(Color(0.6, 0.3, 0.2), 0.9)
	var plaster := mat(Color(0.88, 0.87, 0.82), 0.9)
	var hx0 := XB + T * 0.5
	bx(L, v(hx0, 0.86, 11.225), v(T - 0.01, 0.012, 0.45), brick, Vector3.ZERO, false)
	bx(L, v(hx0, 1.34, 11.225), v(T - 0.01, 0.012, 0.45), brick, Vector3.ZERO, false)
	for hz: float in [11.005, 11.445]:
		bx(L, v(hx0, 1.1, hz), v(T - 0.01, 0.5, 0.012), brick, Vector3.ZERO, false)
	for k in 14:
		var a := k * TAU / 14.0
		var side := -1.0 if k % 2 == 0 else 1.0
		var ep := v(hx0 + side * (T * 0.5 + 0.005), 1.1 + sin(a) * 0.27, 11.225 + cos(a) * 0.245)
		bx(L, ep, v(0.01, rng.randf_range(0.04, 0.09), rng.randf_range(0.04, 0.1)), plaster, v(rng.randf_range(-30, 30), 0, 0), false)
	for k in 8:
		var side := -1.0 if k % 2 == 0 else 1.0
		bx(L, v(hx0 + side * rng.randf_range(0.12, 0.4), 0.015, 11.225 + rng.randf_range(-0.3, 0.3)), v(0.05, 0.03, 0.04), plaster if k % 3 else brick, v(0, rng.randf_range(0, 90), 0), false)
	gapr("Plaster Hole", 500, v(hx0, 1.1, 11.225), v(0.36, 0.4, 0.3), v(0, 90, 0), true)
	# Slaapkamer: nachtkastje met lampje, verhuisdozen achter de deur
	bx(L, v(XA + 0.24, 0.25, 12.17), v(0.4, 0.5, 0.4), mat(Color(0.35, 0.22, 0.12), 0.5))
	part(L, "cyl", v(XA + 0.24, 0.6, 12.17), v(0.05, 0.2, 0), mat(Color(0.8, 0.7, 0.5), 0.4), Vector3.ZERO, false)
	part(L, "cone", v(XA + 0.24, 0.75, 12.17), v(0.24, 0.18, 0), neon(Color(1.0, 0.78, 0.5), 1.2), Vector3.ZERO, false)
	light(v(XA + 0.4, 0.8, 12.1), Color(1.0, 0.72, 0.42), 0.6, 2.2)
	var card := mat(Color(0.62, 0.45, 0.28), 0.9)
	var tape := mat(Color(0.75, 0.62, 0.42), 0.4)
	for b: Array in [[v(1.0, 0.18, 12.7), v(0.5, 0.36, 0.38), 0.0], [v(1.04, 0.5, 12.7), v(0.42, 0.28, 0.34), 8.0], [v(0.96, 0.72, 12.72), v(0.32, 0.16, 0.28), -12.0]]:
		bx(L, b[0], b[1], card, v(0, b[2], 0))
		var bs: Vector3 = b[1]
		bx(L, (b[0] as Vector3) + v(0, bs.y * 0.5 + 0.002, 0), v(0.06, 0.004, bs.z + 0.004), tape, v(0, b[2], 0), false)


# =================================================================== samenvoegen

## Voegt losse, niet-botsende onderdelen (direct onder het level) per materiaal samen tot één
## mesh: scheelt honderden draw calls. Bewegende groepen en botsende delen blijven los.
func _lr_merge(from_idx: int) -> void:
	var groups := {}
	var kids := L.get_children()
	for i in range(from_idx, kids.size()):
		var mi := kids[i] as MeshInstance3D
		if mi == null or not (mi.mesh is PrimitiveMesh):
			continue
		var m: Material = (mi.mesh as PrimitiveMesh).material
		if m == null:
			continue
		if not groups.has(m):
			groups[m] = []
		groups[m].append(mi)
	for m: Material in groups:
		var list: Array = groups[m]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var am := st.commit()
		am.surface_set_material(0, m)
		var merged := MeshInstance3D.new()
		merged.mesh = am
		merged.cast_shadow = (list[0] as MeshInstance3D).cast_shadow
		L.add_child(merged)
		for mi: MeshInstance3D in list:
			L.remove_child(mi)
			mi.free()
