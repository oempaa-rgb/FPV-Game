class_name SpaceMeshes
extends RefCounted
## Modellen voor het ruimtestation: jagers, bommenwerpers, de schaduw-ace, de kruiser en de
## geschutskoepels. Eigen ontwerpen in een "keizerrijk-stijl": donkergrijs, hoekig, rode gloed.
## Kijkrichting -Z, omhoog +Y, oorsprong in het midden van het schip.

const B := SwarmMeshes.Builder

static var _cache: Dictionary = {}


static func T(pos: Vector3, scl: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return SwarmMeshes.T(pos, scl, rot_deg)


static func get_parts(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var d: Dictionary
	SwarmMeshes.Builder.glow_override = SwarmMeshes.ENEMY_GLOW
	match kind:
		"fighter":
			d = {body = _fighter(Color(0.42, 0.44, 0.48), Color(0.16, 0.17, 0.2), Color(1.0, 0.25, 0.15), false)}
		"ace":
			d = {body = _fighter(Color(0.1, 0.1, 0.12), Color(0.04, 0.04, 0.05), Color(1.0, 0.05, 0.08), true)}
		"bomber", "gunship":
			d = {body = _bomber()}
		"cruiser":
			d = {body = _cruiser()}
		"carrier":
			# Eigen kleuren: amber dekverlichting in plaats van het rode Dominion-licht
			SwarmMeshes.Builder.glow_override = Color(0, 0, 0, 0)
			d = {body = _carrier()}
		"turret":
			d = _turret()
		"interceptor":
			d = {body = _interceptor(false)}
		"talon":
			d = {body = _interceptor(true)}
	SwarmMeshes.Builder.glow_override = Color(0, 0, 0, 0)
	_cache[kind] = d
	return d


## Jager: hoekige cockpitkapsel met rood vizier, twee armen naar zware vleugels die als een
## vleermuis naar beneden knikken, rode motorgloed achter.
static func _fighter(c1: Color, c2: Color, g: Color, ace: bool) -> ArrayMesh:
	var b := B.new()
	# Cockpit: achtkantig kapsel (lage bol + band)
	b.add("lowsphere", T(Vector3(0, 0, 0), Vector3(0.62, 0.55, 0.85)), c1)
	b.add("cyl", T(Vector3(0, 0, 0), Vector3(0.66, 0.16, 0.66), Vector3(0, 22.5, 0)), c2)
	# Vizier: een gloeiende spleet en twee kleinere ramen
	b.add("box", T(Vector3(0, 0.06, -0.4), Vector3(0.34, 0.08, 0.06)), g, true, 4.0)
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 0.17, -0.06, -0.37), Vector3(0.12, 0.06, 0.05), Vector3(0, 0, sx * 20)), g, true, 2.5)
	# Kanonnen onder de neus
	for sx: float in [-1.0, 1.0]:
		b.add("cyl", T(Vector3(sx * 0.14, -0.22, -0.45), Vector3(0.05, 0.35, 0.05), Vector3(-90, 0, 0)), c2)
		b.add("lowsphere", T(Vector3(sx * 0.14, -0.22, -0.63), Vector3.ONE * 0.06), g, true, 3.0)
	# Motoren achter
	for sx: float in [-1.0, 1.0]:
		b.add("cyl", T(Vector3(sx * 0.16, 0, 0.42), Vector3(0.16, 0.12, 0.16), Vector3(90, 0, 0)), c2)
		b.add("cyl", T(Vector3(sx * 0.16, 0, 0.49), Vector3(0.12, 0.02, 0.12), Vector3(90, 0, 0)), Color(1.0, 0.45, 0.2), true, 5.0)
	# Armen naar de vleugels
	for sx: float in [-1.0, 1.0]:
		b.seg(Vector3(sx * 0.3, 0, 0), Vector3(sx * 0.95, 0.05, 0.05), 0.12, c2)
	# Vleugels: bovendeel schuin omhoog-buiten, onderdeel knikt naar beneden (vleermuis)
	var span := 1.15 if ace else 1.0
	for sx: float in [-1.0, 1.0]:
		var root := Vector3(sx * 1.0, 0.05, 0.05)
		b.add("box", T(root + Vector3(sx * 0.08, 0.38, 0.0), Vector3(0.07, 0.9 * span, 1.25 * span), Vector3(0, 0, sx * -14)), c1)
		b.add("box", T(root + Vector3(sx * 0.2, -0.45, 0.05), Vector3(0.07, 0.85 * span, 1.05 * span), Vector3(0, 0, sx * 28)), c1)
		# Ribben en randen
		for k in 4:
			var z := -0.45 + k * 0.3
			b.add("box", T(root + Vector3(sx * 0.12, 0.38, z * span), Vector3(0.1, 0.85 * span, 0.03), Vector3(0, 0, sx * -14)), c2)
		b.add("box", T(root + Vector3(sx * 0.2, 0.84 * span, 0.0), Vector3(0.09, 0.05, 1.28 * span), Vector3(0, 0, sx * -14)), g, true, 2.0 if not ace else 4.0)
		b.add("box", T(root + Vector3(sx * 0.42, -0.86 * span, 0.05), Vector3(0.09, 0.05, 1.08 * span), Vector3(0, 0, sx * 28)), g, true, 2.0 if not ace else 4.0)
		if ace:
			# Gebogen punten naar voren en een rode streep over de vleugel
			b.add("cone", T(root + Vector3(sx * 0.3, 0.9, -0.7), Vector3(0.08, 0.5, 0.08), Vector3(-70, 0, sx * -14)), c2)
			b.add("cone", T(root + Vector3(sx * 0.5, -0.9, -0.6), Vector3(0.08, 0.45, 0.08), Vector3(-75, 0, sx * 28)), c2)
			b.add("box", T(root + Vector3(sx * 0.12, 0.1, 0.0), Vector3(0.09, 0.08, 1.2), Vector3(0, 0, sx * -14)), g, true, 3.0)
	if ace:
		# Hoge rugvin en extra rode lijnen op de kap
		b.add("box", T(Vector3(0, 0.45, 0.2), Vector3(0.05, 0.4, 0.5), Vector3(20, 0, 0)), c2)
		b.add("box", T(Vector3(0, 0.3, -0.05), Vector3(0.03, 0.03, 0.6)), g, true, 3.0)
	return b.mesh()


## Interceptor (planeet, campagne 2): slanke deltavleugel met een spitse neus, twee schuine
## staartvinnen en een oranje motorgloed. De leider (Talon Lead) heeft rode vinnen en strepen.
static func _interceptor(lead: bool) -> ArrayMesh:
	var b := B.new()
	var c1 := Color(0.46, 0.48, 0.5) if not lead else Color(0.2, 0.2, 0.23)
	var c2 := Color(0.2, 0.21, 0.24)
	var g := Color(1.0, 0.35, 0.12)
	var red := Color(0.85, 0.1, 0.08)
	# Romp en neus
	b.add("lowsphere", T(Vector3(0, 0, 0.1), Vector3(0.32, 0.26, 1.25)), c1)
	b.add("cone", T(Vector3(0, 0, -0.95), Vector3(0.2, 0.7, 0.17), Vector3(-90, 0, 0)), c1)
	# Kap
	b.add("lowsphere", T(Vector3(0, 0.17, -0.35), Vector3(0.17, 0.12, 0.42)), Color(1.0, 0.45, 0.2), true, 2.5)
	# Deltavleugels
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 0.62, -0.03, 0.35), Vector3(1.0, 0.05, 0.7), Vector3(0, sx * 28, 0)), c1)
		b.add("box", T(Vector3(sx * 1.08, -0.03, 0.62), Vector3(0.12, 0.07, 0.4)), red if lead else c2)
		b.add("box", T(Vector3(sx * 1.12, 0.02, 0.62), Vector3(0.05, 0.04, 0.3)), g, true, 3.0)
		# Schuine staartvinnen
		b.add("box", T(Vector3(sx * 0.2, 0.28, 0.85), Vector3(0.05, 0.45, 0.42), Vector3(-25, 0, sx * -22)), red if lead else c1)
		# Kanonnen
		b.add("cyl", T(Vector3(sx * 0.26, -0.1, -0.2), Vector3(0.04, 0.4, 0.04), Vector3(-90, 0, 0)), c2)
	# Motor
	b.add("cyl", T(Vector3(0, 0, 1.3), Vector3(0.2, 0.15, 0.2), Vector3(90, 0, 0)), c2)
	b.add("cyl", T(Vector3(0, 0, 1.38), Vector3(0.15, 0.03, 0.15), Vector3(90, 0, 0)), g, true, 6.0)
	if lead:
		b.add("box", T(Vector3(0, 0.27, 0.0), Vector3(0.05, 0.04, 1.4)), red, true, 3.0)
	return b.mesh()


## Bommenwerper: twee lange rompen naast elkaar met een vleugel ertussen en een gloeiende bommenbak.
static func _bomber() -> ArrayMesh:
	var b := B.new()
	var c1 := Color(0.36, 0.38, 0.42)
	var c2 := Color(0.14, 0.15, 0.18)
	var g := Color(1.0, 0.45, 0.15)
	for sx: float in [-1.0, 1.0]:
		b.add("lowsphere", T(Vector3(sx * 0.45, 0, 0.05), Vector3(0.4, 0.4, 1.7)), c1)
		b.add("cyl", T(Vector3(sx * 0.45, 0, 0.82), Vector3(0.3, 0.12, 0.3), Vector3(90, 0, 0)), Color(1.0, 0.5, 0.2), true, 5.0)
		b.add("box", T(Vector3(sx * 0.45, 0.0, -0.75), Vector3(0.18, 0.06, 0.06)), Color(1.0, 0.2, 0.15), true, 3.0)
	b.add("box", T(Vector3(0, 0.02, 0.1), Vector3(0.95, 0.12, 0.9)), c2)
	b.add("lowsphere", T(Vector3(0, -0.1, 0.1), Vector3(0.4, 0.25, 0.6)), g, true, 3.0)
	# Vleugelpanelen naar buiten
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 1.15, 0.0, 0.2), Vector3(1.0, 0.06, 0.8), Vector3(0, sx * -15, sx * 8)), c1)
		b.add("box", T(Vector3(sx * 1.62, 0.04, 0.2), Vector3(0.06, 0.4, 0.75)), c2)
		b.add("box", T(Vector3(sx * 1.66, 0.24, 0.2), Vector3(0.05, 0.04, 0.7)), Color(1.0, 0.25, 0.15), true, 2.5)
	return b.mesh()


## Kruiser: lange rug met hamerkop voorop, brugtoren achter, motorblok met drie gloeiende
## motoren, rijen raampjes en geschutskoepels. Echte maat (± 30 lang).
static func _cruiser() -> ArrayMesh:
	var b := B.new()
	var c1 := Color(0.5, 0.52, 0.56)
	var c2 := Color(0.25, 0.26, 0.29)
	var g := Color(1.0, 0.5, 0.25)
	b.add("box", T(Vector3(0, 0, 0), Vector3(5.0, 3.0, 22.0)), c1)
	b.add("box", T(Vector3(0, -1.4, 1.0), Vector3(3.6, 1.2, 18.0)), c2)
	# Hamerkop
	b.add("box", T(Vector3(0, 0.2, -12.5), Vector3(10.0, 2.2, 3.5)), c1)
	b.add("box", T(Vector3(0, 0.2, -14.3), Vector3(8.0, 1.6, 0.4)), c2)
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 4.6, 0.2, -12.5), Vector3(0.8, 3.0, 3.8)), c2)
		b.add("box", T(Vector3(sx * 5.05, 0.2, -12.5), Vector3(0.05, 0.2, 3.0)), Color(1.0, 0.2, 0.15), true, 3.0)
	# Zijbakken met hangars
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 3.4, -0.4, 2.0), Vector3(2.0, 2.0, 10.0)), c2)
		b.add("box", T(Vector3(sx * 4.41, -0.5, 2.0), Vector3(0.05, 1.0, 6.0)), Color(0.9, 0.7, 0.4), true, 2.0)
		# Raamrijen langs de romp
		for k in 9:
			b.add("box", T(Vector3(sx * 2.52, 0.6, -8.0 + k * 1.8), Vector3(0.04, 0.15, 1.0)), Color(1.0, 0.9, 0.65), true, 2.5)
	# Brugtoren
	b.add("box", T(Vector3(0, 2.6, 6.0), Vector3(3.4, 2.4, 4.0)), c1)
	b.add("box", T(Vector3(0, 4.1, 5.6), Vector3(5.5, 0.9, 1.6)), c2)
	b.add("box", T(Vector3(0, 4.15, 4.78), Vector3(4.8, 0.2, 0.04)), Color(0.9, 0.95, 1.0), true, 3.0)
	for sx: float in [-1.0, 1.0]:
		b.add("lowsphere", T(Vector3(sx * 2.4, 4.8, 5.6), Vector3(0.9, 0.9, 0.9)), c1)
	# Antennes
	b.add("cyl", T(Vector3(0, 5.5, 6.5), Vector3(0.1, 2.0, 0.1)), c2)
	# Motorblok
	b.add("box", T(Vector3(0, 0, 12.2), Vector3(7.0, 4.0, 3.0)), c2)
	for k in 3:
		var x := (k - 1) * 2.2
		b.add("cyl", T(Vector3(x, 0, 13.6), Vector3(1.6, 0.6, 1.6), Vector3(90, 0, 0)), c1)
		b.add("cyl", T(Vector3(x, 0, 13.95), Vector3(1.3, 0.1, 1.3), Vector3(90, 0, 0)), g, true, 6.0)
	# Geschutskoepels op de rug
	for k in 5:
		var z := -8.0 + k * 3.0
		for sx: float in [-1.0, 1.0]:
			b.add("lowsphere", T(Vector3(sx * 1.5, 1.6, z), Vector3(0.9, 0.6, 0.9)), c1)
			b.add("cyl", T(Vector3(sx * 1.5, 1.75, z - 0.6), Vector3(0.12, 1.0, 0.12), Vector3(-90, 0, 0)), c2)
	# Ribben op de rug
	for k in 10:
		b.add("box", T(Vector3(0, 1.55, -9.5 + k * 2.0), Vector3(1.0, 0.2, 0.3)), c2)
	return b.mesh()


## Escort-carrier (missie 3): breed, plat vliegdekschip met twee drijvers (catamaran), een
## schuin startdek met amber landingslichten, een open hangarmond voorop waar jagers uit komen,
## een scheve commandotoren aan stuurboord en vier grote motoren achter.
static func _carrier() -> ArrayMesh:
	var b := B.new()
	var c1 := Color(0.36, 0.34, 0.3)
	var c2 := Color(0.17, 0.16, 0.15)
	var c3 := Color(0.55, 0.42, 0.2)
	var amber := Color(1.0, 0.7, 0.2)
	var red := Color(1.0, 0.2, 0.12)
	# Twee drijvers
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 6.0, -1.2, 1.0), Vector3(3.2, 3.2, 24.0)), c1)
		b.add("box", T(Vector3(sx * 6.0, -1.2, -11.8), Vector3(2.4, 2.4, 1.8), Vector3(0, 0, 45)), c2)
		b.add("box", T(Vector3(sx * 7.62, -1.0, 1.0), Vector3(0.05, 0.4, 18.0)), amber, true, 2.5)
	# Breed plat dek dat de drijvers verbindt
	b.add("box", T(Vector3(0, 0.9, 0.0), Vector3(15.0, 0.8, 26.0)), c1)
	b.add("box", T(Vector3(0, 1.32, 0.0), Vector3(13.5, 0.05, 24.0)), c2)
	# Schuine startbaan met lichtjes
	for k in 12:
		var z := -11.0 + k * 2.0
		var x := -2.5 + k * 0.35
		b.add("box", T(Vector3(x - 1.6, 1.38, z), Vector3(0.25, 0.05, 0.7)), amber, true, 3.0)
		b.add("box", T(Vector3(x + 1.6, 1.38, z), Vector3(0.25, 0.05, 0.7)), amber, true, 3.0)
	b.add("box", T(Vector3(0.0, 1.36, 0.0), Vector3(0.15, 0.04, 22.0), Vector3(0, -10, 0)), Color(0.9, 0.85, 0.7))
	# Hangarmond voorop: gloeiend gat waar de jagers uit komen
	b.add("box", T(Vector3(0, -0.4, -13.2), Vector3(8.0, 3.4, 0.6)), c2)
	b.add("box", T(Vector3(0, -0.4, -13.5), Vector3(6.4, 2.2, 0.1)), amber, true, 5.0)
	for sx: float in [-1.0, 1.0]:
		b.add("box", T(Vector3(sx * 3.6, -0.4, -13.6), Vector3(0.4, 3.0, 0.3)), c3)
	# Commandotoren aan stuurboord, schuin
	b.add("box", T(Vector3(5.6, 3.6, 3.0), Vector3(2.4, 5.0, 5.0), Vector3(0, 0, -8)), c1)
	b.add("box", T(Vector3(5.2, 6.4, 2.2), Vector3(3.6, 1.2, 3.2), Vector3(0, 0, -8)), c2)
	b.add("box", T(Vector3(5.0, 6.45, 0.58), Vector3(3.2, 0.3, 0.05), Vector3(0, 0, -8)), Color(0.7, 0.95, 1.0), true, 3.0)
	b.add("cyl", T(Vector3(5.0, 8.4, 2.6), Vector3(0.12, 3.0, 0.12)), c2)
	b.add("lowsphere", T(Vector3(5.0, 9.9, 2.6), Vector3.ONE * 0.4), red, true, 5.0)
	# Radarschotel
	b.add("cyl", T(Vector3(6.2, 7.4, 4.4), Vector3(1.8, 0.15, 1.8), Vector3(30, 0, 0)), c3)
	# Geschutskoepels aan de randen van het dek
	for k in 4:
		for sx: float in [-1.0, 1.0]:
			var z := -8.0 + k * 5.0
			b.add("lowsphere", T(Vector3(sx * 7.0, 1.6, z), Vector3(1.0, 0.7, 1.0)), c3)
			b.add("cyl", T(Vector3(sx * 7.0, 1.8, z - 0.7), Vector3(0.14, 1.2, 0.14), Vector3(-90, 0, 0)), c2)
	# Vier motoren achter
	b.add("box", T(Vector3(0, -0.3, 13.6), Vector3(14.0, 3.4, 2.4)), c2)
	for k in 4:
		var x := -5.25 + k * 3.5
		b.add("cyl", T(Vector3(x, -0.3, 15.0), Vector3(2.2, 0.8, 2.2), Vector3(90, 0, 0)), c1)
		b.add("cyl", T(Vector3(x, -0.3, 15.45), Vector3(1.8, 0.1, 1.8), Vector3(90, 0, 0)), Color(1.0, 0.55, 0.2), true, 6.0)
	return b.mesh()


## Geschutskoepel: voet die uit de romp omhoog komt, draaibare kop met twee lopen.
static func _turret() -> Dictionary:
	var base := B.new()
	var c1 := Color(0.4, 0.42, 0.46)
	var c2 := Color(0.17, 0.18, 0.21)
	var g := Color(0.3, 1.0, 0.4)
	base.add("cyl", T(Vector3(0, 0.15, 0), Vector3(1.6, 0.3, 1.6)), c2)
	base.add("cyl", T(Vector3(0, 0.4, 0), Vector3(1.1, 0.5, 1.1)), c1)
	for k in 6:
		var a := TAU * k / 6.0
		base.add("box", T(Vector3(cos(a) * 0.72, 0.2, sin(a) * 0.72), Vector3(0.2, 0.35, 0.2), Vector3(0, -rad_to_deg(a), 0)), c2)
	base.add("cyl", T(Vector3(0, 0.31, 0), Vector3(1.62, 0.03, 1.62)), Color(1.0, 0.5, 0.2), true, 2.0)
	var head := B.new()
	head.add("lowsphere", T(Vector3(0, 0, 0), Vector3(0.95, 0.6, 1.0)), c1)
	head.add("box", T(Vector3(0, 0.05, -0.1), Vector3(0.7, 0.35, 0.8)), c2)
	head.add("box", T(Vector3(0, 0.12, -0.5), Vector3(0.32, 0.08, 0.04)), Color(1.0, 0.25, 0.15), true, 3.0)
	for sx: float in [-1.0, 1.0]:
		head.add("cyl", T(Vector3(sx * 0.22, 0.0, -0.75), Vector3(0.1, 0.9, 0.1), Vector3(-90, 0, 0)), c2)
		head.add("cyl", T(Vector3(sx * 0.22, 0.0, -1.2), Vector3(0.14, 0.12, 0.14), Vector3(-90, 0, 0)), c1)
		head.add("lowsphere", T(Vector3(sx * 0.22, 0.0, -1.27), Vector3.ONE * 0.08), g, true, 4.0)
	return {body = base.mesh(), head = head.mesh(), head_y = 0.75}
