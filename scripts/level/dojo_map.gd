class_name DojoMap
extends BandoMap
## De Dojo: een groot vierkant trainingsveld (zoals een voetbalveld) met tatami-vloer, lijnen,
## een lage houten rand, rode palen, lantaarns en een torii-poort.
## De oefeningen zelf (ontwijken, trick-gates, laser-parkour) maakt DojoTraining.
##
## Coördinaten in whoop-meters (× levelschaal). Het midden van het veld is (0, 0, 0);
## je start op het platform aan de zuidkant (z = +HALF - 3).

const HALF := 22.0
const WOOD_A := Color(0.42, 0.27, 0.15)
const WOOD_B := Color(0.24, 0.14, 0.08)
const MAT_A := Color(0.47, 0.5, 0.33)
const MAT_B := Color(0.4, 0.43, 0.28)
## Hoge houten muren rond het veld (donker hout, met ornamenten)
const WALL_WOOD := Color(0.3, 0.18, 0.1)
const WALL_DARK := Color(0.16, 0.09, 0.05)
const GOLD := Color(0.85, 0.62, 0.25)
const WALL_H := 18.0
const TORII_RED := Color(0.72, 0.1, 0.08)
const LINE_C := Color(0.95, 0.93, 0.85)


func build_map() -> void:
	s = L.s
	W = HALF * 2.0
	H = 26.0
	var root := Node3D.new()
	L.add_child(root)
	_floor(root)
	_lines(root)
	_rim(root)
	_pillars(root)
	_walls(root)
	_torii(root, v(0, 0, -HALF - 5.0))
	_outer(root)
	# Startplatform
	bx(root, v(0, 0.1, HALF - 3.0), Vector3(2.4, 0.2, 2.4), mat(WOOD_B))
	for k in 4:
		var e := Vector3(0, 0.21, 0)
		var sz := Vector3(2.45, 0.03, 0.08) if k < 2 else Vector3(0.08, 0.03, 2.45)
		e += Vector3(0, 0, -1.2 if k == 0 else 1.2) if k < 2 else Vector3(-1.2 if k == 2 else 1.2, 0, 0)
		bx(root, v(0, 0, HALF - 3.0) + e, sz, neon(Color(1.0, 0.75, 0.3), 2.0), Vector3.ZERO, false)
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.26, HALF - 3.0) * s)


## Vloer: tatami-matten in twee tinten, met een botsbare plaat eronder.
func _floor(root: Node3D) -> void:
	bx(root, v(0, -0.5, 0), Vector3(W + 6.0, 1.0, W + 6.0), mat(WOOD_B, 0.9))
	var n := 11
	var tile := W / float(n)
	for i in n:
		for j in n:
			var c := MAT_A if (i + j) % 2 == 0 else MAT_B
			var rot := Vector3(0, 90 if (i * 3 + j) % 2 == 0 else 0, 0)
			bx(root, v(-HALF + tile * (i + 0.5), 0.01, -HALF + tile * (j + 0.5)), Vector3(tile - 0.08, 0.02, tile - 0.08), mat(c, 0.95), rot, false)


## Witte lijnen zoals op een voetbalveld: rand, middenlijn, middencirkel en twee "doelgebieden".
func _lines(root: Node3D) -> void:
	var m := neon(LINE_C, 0.6)
	var y := 0.035
	var t := 0.12
	var e := HALF - 1.0
	bx(root, v(0, y, -e), Vector3(e * 2.0, 0.01, t), m, Vector3.ZERO, false)
	bx(root, v(0, y, e), Vector3(e * 2.0, 0.01, t), m, Vector3.ZERO, false)
	bx(root, v(-e, y, 0), Vector3(t, 0.01, e * 2.0), m, Vector3.ZERO, false)
	bx(root, v(e, y, 0), Vector3(t, 0.01, e * 2.0), m, Vector3.ZERO, false)
	bx(root, v(0, y, 0), Vector3(e * 2.0, 0.01, t), m, Vector3.ZERO, false)
	# Middencirkel uit korte stukjes
	var r := 5.0
	var segs := 40
	for k in segs:
		var a := TAU * k / segs
		bx(root, v(cos(a) * r, y, sin(a) * r), Vector3(r * TAU / segs + 0.05, 0.01, t), m, Vector3(0, -rad_to_deg(a) + 90.0, 0), false)
	# Doelgebieden aan beide kanten
	for sz: float in [-1.0, 1.0]:
		var bz := sz * (e - 4.0)
		bx(root, v(0, y, bz), Vector3(16.0, 0.01, t), m, Vector3.ZERO, false)
		bx(root, v(-8.0, y, sz * (e - 2.0)), Vector3(t, 0.01, 4.0), m, Vector3.ZERO, false)
		bx(root, v(8.0, y, sz * (e - 2.0)), Vector3(t, 0.01, 4.0), m, Vector3.ZERO, false)
	# Rode dojo-cirkel in het midden
	var dot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4 * s
	cm.bottom_radius = 1.4 * s
	cm.height = 0.01 * s
	dot.mesh = cm
	dot.material_override = mat(TORII_RED, 0.8)
	dot.position = v(0, 0.03, 0) * s
	root.add_child(dot)


## Lage houten rand rond het veld, met een rode band erop.
func _rim(root: Node3D) -> void:
	var h := 1.0
	var e := HALF + 0.3
	for k in 4:
		var horiz := k < 2
		var sgn := -1.0 if k % 2 == 0 else 1.0
		var pos := v(0, h * 0.5, sgn * e) if horiz else v(sgn * e, h * 0.5, 0)
		var size := Vector3(e * 2.0 + 0.6, h, 0.6) if horiz else Vector3(0.6, h, e * 2.0 + 0.6)
		bx(root, pos, size, mat(WOOD_A, 0.8))
		bx(root, pos + v(0, h * 0.5 + 0.06, 0), size * Vector3(1.0, 0.0, 1.0) + Vector3(0, 0.12, 0), mat(TORII_RED, 0.6), Vector3.ZERO, false)


## Rode palen langs de rand, met papieren lantaarns erop.
func _pillars(root: Node3D) -> void:
	var e := HALF + 1.2
	var pts: Array = []
	for k in 5:
		var f := -HALF + k * HALF * 0.5
		pts.append(Vector2(f, -e))
		pts.append(Vector2(f, e))
		if k > 0 and k < 4:
			pts.append(Vector2(-e, f))
			pts.append(Vector2(e, f))
	for p: Vector2 in pts:
		bx(root, v(p.x, 4.0, p.y), Vector3(0.6, 8.0, 0.6), mat(TORII_RED, 0.5))
		bx(root, v(p.x, 8.2, p.y), Vector3(0.9, 0.4, 0.9), mat(WOOD_B, 0.6))
		# Lantaarn
		var lm := neon(Color(1.0, 0.7, 0.35), 2.2)
		bx(root, v(p.x, 7.2, p.y) + v(0, 0, 0), Vector3(0.7, 0.9, 0.7), lm, Vector3.ZERO, false)
	# Hoge torens op de hoeken: de dojo gaat ook de hoogte in (tot 24 m)
	for c: Vector2 in [Vector2(-e, -e), Vector2(e, -e), Vector2(-e, e), Vector2(e, e)]:
		bx(root, v(c.x, 12.0, c.y), Vector3(1.2, 24.0, 1.2), mat(TORII_RED, 0.5))
		bx(root, v(c.x, 24.3, c.y), Vector3(2.4, 0.6, 2.4), mat(WOOD_B, 0.6))
		for hgt: float in [12.0, 18.0, 23.0]:
			bx(root, v(c.x, hgt, c.y), Vector3(1.5, 1.1, 1.5), neon(Color(1.0, 0.7, 0.35), 2.2), Vector3.ZERO, false)
		lamp(v(c.x * 0.9, 18.0, c.y * 0.9), Color(1.0, 0.68, 0.35), 2.5, 40.0)
	# Vlaggen tussen de torens, hoog boven het veld: zo zie je hoe hoog je bent
	for k in 4:
		var horiz := k < 2
		var sgn := -1.0 if k % 2 == 0 else 1.0
		var n := 9
		for i in n:
			var f := -e + (i + 0.5) * e * 2.0 / n
			var pos := v(f, 22.5, sgn * e) if horiz else v(sgn * e, 22.5, f)
			var col := TORII_RED if i % 2 == 0 else Color(0.95, 0.9, 0.8)
			bx(root, pos, Vector3(1.4, 2.0, 0.06) if horiz else Vector3(0.06, 2.0, 1.4), mat(col, 0.8), Vector3.ZERO, false)
		var rope := v(0, 23.6, sgn * e) if horiz else v(sgn * e, 23.6, 0)
		bx(root, rope, Vector3(e * 2.0, 0.05, 0.05) if horiz else Vector3(0.05, 0.05, e * 2.0), mat(WOOD_B), Vector3.ZERO, false)
	for c: Vector2 in [Vector2(0, -e), Vector2(0, e)]:
		lamp(v(c.x, 7.2, c.y), Color(1.0, 0.68, 0.35), 3.0, 34.0)


## Hoge bruine houten muren rondom, met staanders, balken, rode wapens (mon) met gouden rand,
## gouden ruit-ornamenten en een latwerkband bovenin. Ze geven schaduw, zodat het veld minder fel
## is. Aan de noordkant zit een grote poortopening waardoor je de torii ziet.
func _walls(root: Node3D) -> void:
	var e := HALF + 2.2
	var t := 0.6
	var wood := mat(WALL_WOOD, 0.85)
	var dark := mat(WALL_DARK, 0.8)
	var red := mat(TORII_RED, 0.6)
	var gold := mat(GOLD, 0.35)
	var gap := 7.5  # halve breedte van de poortopening in het noorden
	var gate_h := 14.0
	for k in 4:
		var horiz := k < 2
		var sgn := -1.0 if k % 2 == 0 else 1.0
		var north := k == 0
		# Wandpanelen (botsbaar). In het noorden: twee stukken naast de poort + een stuk erboven.
		var spans: Array = [[-e, e, 0.0, WALL_H]]
		if north:
			spans = [[-e, -gap, 0.0, WALL_H], [gap, e, 0.0, WALL_H], [-gap, gap, gate_h, WALL_H]]
		for sp: Array in spans:
			var a: float = sp[0]
			var b: float = sp[1]
			var y0: float = sp[2]
			var y1: float = sp[3]
			var mid := (a + b) * 0.5
			var len := b - a
			var pos := v(mid, (y0 + y1) * 0.5, sgn * e) if horiz else v(sgn * e, (y0 + y1) * 0.5, mid)
			var size := Vector3(len, y1 - y0, t) if horiz else Vector3(t, y1 - y0, len)
			bx(root, pos, size, wood)
		# Staanders, balken en ornamenten aan de binnenkant
		var inner := sgn * (e - t * 0.5 - 0.06)
		var n := 12
		for i in n + 1:
			var f := -e + i * e * 2.0 / n
			if north and absf(f) < gap - 0.3:
				continue
			bx(root, v(f, WALL_H * 0.5, inner) if horiz else v(inner, WALL_H * 0.5, f), Vector3(0.5, WALL_H, 0.14) if horiz else Vector3(0.14, WALL_H, 0.5), dark, Vector3.ZERO, false)
		for hy: float in [1.4, 6.0, 12.0, WALL_H - 0.4]:
			if north and hy < gate_h:
				for side: float in [-1.0, 1.0]:
					var mid := side * (e + gap) * 0.5
					var ln := e - gap
					bx(root, v(mid, hy, inner) if horiz else v(inner, hy, mid), Vector3(ln, 0.35, 0.16) if horiz else Vector3(0.16, 0.35, ln), dark, Vector3.ZERO, false)
			else:
				bx(root, v(0, hy, inner) if horiz else v(inner, hy, 0), Vector3(e * 2.0, 0.35, 0.16) if horiz else Vector3(0.16, 0.35, e * 2.0), dark, Vector3.ZERO, false)
		# Latwerkband bovenin (kleine gouden vierkantjes)
		var m := 48
		for i in m:
			var f := -e + (i + 0.5) * e * 2.0 / m
			bx(root, v(f, WALL_H - 1.6, inner) if horiz else v(inner, WALL_H - 1.6, f), Vector3(0.32, 0.32, 0.18) if horiz else Vector3(0.18, 0.32, 0.32), gold, Vector3(0, 0, 45) if horiz else Vector3(45, 0, 0), false)
		# Tussen de staanders: rode mon met gouden rand (hoog), en gouden ruiten (laag)
		for i in n:
			var f := -e + (i + 0.5) * e * 2.0 / n
			if north and absf(f) < gap + 0.5:
				continue
			var mon := v(f, 9.0, inner) if horiz else v(inner, 9.0, f)
			var flat := Vector3(1.0, 1.0, 0.1) if horiz else Vector3(0.1, 1.0, 1.0)
			var tilt := Vector3(0, 0, 45) if horiz else Vector3(45, 0, 0)
			bx(root, mon, flat * Vector3(2.0, 2.0, 1.0) if horiz else flat * Vector3(1.0, 2.0, 2.0), gold, tilt, false)
			bx(root, mon + (v(0, 0, -sgn * 0.04) if horiz else v(-sgn * 0.04, 0, 0)), flat * Vector3(1.6, 1.6, 1.4) if horiz else flat * Vector3(1.4, 1.6, 1.6), red, tilt, false)
			bx(root, v(f, 3.7, inner) if horiz else v(inner, 3.7, f), flat * Vector3(0.8, 0.8, 1.0) if horiz else flat * Vector3(1.0, 0.8, 0.8), gold, tilt, false)
	# Poortbalk boven de opening in het noorden
	bx(root, v(0, gate_h + 0.4, -e + 0.1), Vector3(gap * 2.0 + 1.6, 0.8, 1.2), red, Vector3.ZERO, false)
	bx(root, v(0, gate_h + 1.1, -e + 0.1), Vector3(gap * 2.0 + 2.6, 0.5, 1.4), dark, Vector3.ZERO, false)


## Torii-poort achter de noordkant.
func _torii(root: Node3D, at: Vector3) -> void:
	var m := mat(TORII_RED, 0.5)
	var b := mat(Color(0.08, 0.06, 0.06), 0.5)
	bx(root, at + Vector3(-5.0, 6.0, 0), Vector3(0.9, 12.0, 0.9), m)
	bx(root, at + Vector3(5.0, 6.0, 0), Vector3(0.9, 12.0, 0.9), m)
	bx(root, at + Vector3(0, 10.0, 0), Vector3(12.5, 0.7, 0.7), m, Vector3.ZERO, false)
	bx(root, at + Vector3(0, 12.2, 0), Vector3(15.0, 0.6, 1.1), b, Vector3.ZERO, false)
	bx(root, at + Vector3(0, 11.1, 0), Vector3(0.6, 1.6, 0.5), m, Vector3.ZERO, false)
	letters(root, at + Vector3(0, 13.4, 0.6), "DOJO", 0.35, Color(1.0, 0.85, 0.4))


## Daken van een dojo-gebouw rond het veld, zodat het voelt als een binnenplaats.
func _outer(root: Node3D) -> void:
	var e := HALF + 9.0
	for k in 4:
		var horiz := k < 2
		var sgn := -1.0 if k % 2 == 0 else 1.0
		if k == 0:
			# Noordkant: open, daar staat de torii
			continue
		var pos := v(0, 3.0, sgn * e) if horiz else v(sgn * e, 3.0, 0)
		var size := Vector3(e * 2.0, 6.0, 8.0) if horiz else Vector3(8.0, 6.0, e * 2.0)
		bx(root, pos, size, mat(Color(0.86, 0.82, 0.7), 0.9), Vector3.ZERO, false)
		var roof := size * Vector3(1.0, 0.0, 1.0) + Vector3(0, 0.6, 0) + (Vector3(0, 0, 3.0) if horiz else Vector3(3.0, 0, 0))
		bx(root, pos + v(0, 3.3, 0), roof, mat(Color(0.15, 0.12, 0.12), 0.6), Vector3.ZERO, false)
		# Houten latten op de papieren wanden
		var n := 14
		for i in n:
			var f := -e + (i + 0.5) * e * 2.0 / n
			var lp := v(f, 3.0, sgn * (e - 4.05)) if horiz else v(sgn * (e - 4.05), 3.0, f)
			bx(root, lp, Vector3(0.25, 6.0, 0.1) if horiz else Vector3(0.1, 6.0, 0.25), mat(WOOD_B), Vector3.ZERO, false)
