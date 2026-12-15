class_name JungleObstacles
extends SickObstacles
## Obstakels voor de jungle-tunnel (tier 5). Zelfde systeem als SickObstacles:
## maten in whoop-meters, `_o_<naam>(z)` bouwt het obstakel rond z.
##
## Slangen: je vliegt de bek in, door het hele (holle) lijf en komt bij de staart weer uit.
## Apen: gooien stenen naar je (zie Monkey); ontwijken geeft punten, geraakt = crash.

const JUNGLE_KINDS: Array[String] = [
	"branches", "vine_curtain", "snake", "monkeys", "temple_gate", "hollow_log",
	"carnivore", "waterfall", "spider_web", "roots",
]

const LEAF := Color("3a9a32")
const LEAF_DARK := Color("1f6e2a")
const BARK := Color("3f2c1e")
const MOSS := Color("3f8a2a")
const STONE := Color("4a4232")
## Kleurverdeling jungle: 60% groen, 30% oranje/bruin, 10% blauw.
const LIME := Color(0.35, 1.0, 0.3)  # groen (60%)
const VIOLET := Color(1.0, 0.5, 0.12)  # oranje (30%) – oude naam, nu oranje
const CYAN := Color(0.25, 0.6, 1.0)  # blauw (10%)


func build(kind: String, z: float) -> void:
	s = L.s
	W = L.width / s
	H = L.height / s
	call("_o_" + kind, z / s)


# =================================================================== helpers

## Bladerbol (alleen beeld).
func leaves(parent: Node3D, pos: Vector3, size: float) -> void:
	part(parent, "sphere", pos, v(size, size * 0.55, 0), mat(pick([LEAF, LEAF_DARK, Color("5ab83a"), Color("2f8a2a")]), 0.9), v(0, rng.randf() * 180.0, 0), false)


## Holle buis langs lokale Z (midden = origin), gemaakt van latten met kiertjes ertussen.
## skip = kans dat een lat ontbreekt (gaten/knoesten).
func stave_tube(parent: Node3D, r: float, length: float, n: int, m: Material, m2: Material = null,
		skip: float = 0.0, th: float = 0.12) -> void:
	var arc := TAU * (r + th * 0.5) / n
	for k in n:
		if skip > 0.0 and rng.randf() < skip and k != n * 3 / 4:  # bodem (k = 3/4 n) blijft dicht
			continue
		var a := TAU * k / n
		var p := v(cos(a) * (r + th * 0.5), sin(a) * (r + th * 0.5), 0)
		var mm: Material = m2 if m2 != null and k % 2 == 1 else m
		part(parent, "box", p, v(arc * 0.94, th, length), mm, v(0, 0, rad_to_deg(a) + 90.0))


## Groep met rotatie uit een Basis (in plaats van euler-graden).
func grp_basis(pos: Vector3, b: Basis) -> Node3D:
	return grp(pos, b.get_euler() * (180.0 / PI))


## Bewegende groep binnen een andere groep (bijv. kaken op een plant).
func grp_in(parent: Node3D, pos: Vector3, anim: Dictionary) -> Node3D:
	var n := AnimatableBody3D.new()
	n.set_script(MOVER)
	for k in anim:
		n.set(k, anim[k])
	n.position = pos * s
	parent.add_child(n)
	return n


## Willekeurige gloeikleur volgens 60/30/10 (groen/oranje/blauw).
func jglow() -> Color:
	var r := rng.randf()
	return LIME if r < 0.6 else (VIOLET if r < 0.9 else CYAN)


func glow_shroom(pos: Vector3, size: float, c: Color) -> void:
	part(L, "cyl", pos + v(0, size * 0.4, 0), v(size * 0.25, size * 0.8, 0), mat(Color(0.85, 0.85, 0.75)), Vector3.ZERO, false)
	part(L, "hemi", pos + v(0, size * 0.8, 0), v(size, size, 0), neon(c, 3.0), Vector3.ZERO, false)


func spawn_monkey(pos: Vector3, facing_z: float = 1.0) -> Monkey:
	var m := Monkey.new()
	m.s = s
	m.level = L
	m.rng_seed = rng.randi()
	m.position = pos * s
	m.rotation.y = 0.0 if facing_z > 0 else PI
	L.add_child(m)
	return m


# =================================================================== obstakels

func _o_branches(z: float) -> void:
	# Dikke takken kris-kras door de tunnel, met bladeren en gloeiend mos.
	var n := rng.randi_range(4, 6)
	for i in n:
		var zz := z + 3.5 - i * 7.0 / maxf(n - 1, 1)
		var y := rng.randf_range(0.6, H - 0.6)
		var tilt := rng.randf_range(-28.0, 28.0)
		var len_ := W / cos(deg_to_rad(absf(tilt))) + 0.6
		var d := rng.randf_range(0.28, 0.45)
		var sway := rng.randf() < 0.35
		var anim := {"mode": "swing", "axis": Vector3.FORWARD, "amount": 0.08, "speed": 1.3, "phase": rng.randf() * 6.0} if sway else {}
		var g := grp(v(0, y, zz), v(0, rng.randf_range(-12.0, 12.0), 0), anim)
		part(g, "cyl", Vector3.ZERO, v(d, len_, 0), mat(BARK.darkened(rng.randf_range(0.0, 0.3)), 0.9), v(0, 0, 90.0 + tilt))
		# Zijtakjes en blad (geen botsing, alleen sfeer)
		for k in 3:
			var t := rng.randf_range(-0.4, 0.4) * len_
			var along := v(cos(deg_to_rad(tilt)) * t, sin(deg_to_rad(tilt)) * t, 0)
			leaves(g, along + v(0, d * 0.6, 0), rng.randf_range(0.5, 0.9))
		if rng.randf() < 0.6:
			part(g, "box", v(0, d * 0.5, 0), v(len_ * 0.5, 0.03, d * 0.6), neon(jglow(), 1.6), v(0, 0, tilt), false)
	light(v(0, H * 0.5, z), LIME, 1.2, 6.0)
	gap("Branch Threader", 350, v(0, H * 0.5, z), v(W * 0.95, H * 0.95, 7.5))


func _o_vine_curtain(z: float) -> void:
	# Drie gordijnen van lianen die heen en weer zwaaien.
	for row in 3:
		var zz := z + 2.5 - row * 2.5
		var count := int(W / 0.9)
		for k in count:
			var x := -W * 0.5 + (k + 0.5 + rng.randf_range(-0.2, 0.2)) * W / count
			var vl := rng.randf_range(0.45, 0.85) * H
			var g := grp(v(x, H, zz), Vector3.ZERO,
				{"mode": "swing", "axis": Vector3.FORWARD, "amount": rng.randf_range(0.15, 0.3), "speed": rng.randf_range(1.0, 1.8), "phase": rng.randf() * 6.0})
			part(g, "box", v(0, -vl * 0.5, 0), v(0.07, vl, 0.07), mat(MOSS, 0.9))
			for j in 3:
				part(g, "sphere", v(0.06, -vl * (0.25 + j * 0.25), 0), v(0.22, 0.12, 0), mat(LEAF), v(0, 0, 30.0), false)
			if rng.randf() < 0.4:
				part(g, "sphere", v(0, -vl, 0), v(0.14, 0.14, 0), neon(jglow(), 3.0), Vector3.ZERO, false)
	light(v(0, H * 0.6, z), LIME, 1.2, 6.0)
	gap("Vine Swinger", 350, v(0, H * 0.45, z), v(W * 0.95, H * 0.9, 6.5))


## Slang: kop met open bek steekt uit een mosrots, het lijf is een holle S-buis,
## achteraan kom je uit de staart. Rondom kan niet: de rots sluit de tunnel af.
func _o_snake(z: float) -> void:
	var r := clampf(minf(W, H) * 0.2, 0.6, 0.9)
	var length := 8.0
	var y0 := H * 0.5
	var A := minf(W * 0.5 - r - 0.4, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
	var B := minf(H * 0.5 - r - 0.2, 0.5)
	var z0 := z + length * 0.5
	var body_a := mat(pick([Color("2f7a3a"), Color("4a6a1a"), Color("6a4220")]), 0.5)
	var body_b := mat(Color("b8641e"), 0.5)
	var belly := neon(jglow(), 1.4)
	var path := func(t: float) -> Vector3:
		return v(A * sin(TAU * t) * sin(PI * t), y0 + B * (1.0 - cos(TAU * t)) * 0.5, z0 - length * t)
	var segs := 14
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var p0: Vector3 = path.call(t0)
		var p1: Vector3 = path.call(t1)
		var dir := (p1 - p0).normalized()
		var g := grp_basis((p0 + p1) * 0.5, Basis.looking_at(dir, Vector3.UP))
		stave_tube(g, r, p0.distance_to(p1) * 1.12, 10, body_a, body_b)
		# Ringen (schubbenbanden) en een gloeiende buikstreep
		if i % 2 == 0:
			part(g, "torus", Vector3.ZERO, v((r + 0.16) * 2.0, 0, 0.08), body_b, v(90, 0, 0), false)
		part(g, "box", v(0, -(r + 0.13), 0), v(0.12, 0.03, p0.distance_to(p1)), belly, Vector3.ZERO, false)
		if i % 4 == 1:
			var lp: Vector3 = (p0 + p1) * 0.5
			light(lp, belly.emission, 1.4, r * 3.0)
	# Mosrots rondom de bek: de enige weg is door de slang heen.
	wall_hole(z0, Vector2(0, y0), Vector2(r * 2.0, r * 2.0), mat(Color("24361f"), 0.95), 0.4)
	for k in 10:
		leaves(L, v(rng.randf_range(-W * 0.5, W * 0.5), rng.randf_range(0.2, H - 0.2), z0 + 0.25), rng.randf_range(0.6, 1.2))
	# Kop
	var hx := r * 1.35
	var head_m := body_a
	var up_jaw := grp(v(0, y0 + r, z0), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.08, "speed": 2.0})
	part(up_jaw, "box", v(0, 0.2, r * 1.0), v(hx * 2.0, 0.4, r * 2.2), head_m, v(-18, 0, 0))
	part(up_jaw, "box", v(0, 0.48, r * 0.6), v(hx * 1.6, 0.3, r * 1.4), head_m, v(-10, 0, 0), false)
	for ex in [-hx * 0.6, hx * 0.6]:
		part(up_jaw, "sphere", v(ex, 0.55, r * 0.5), v(0.36, 0.3, 0), neon(Color(1.0, 0.85, 0.1), 3.0), Vector3.ZERO, false)
		part(up_jaw, "box", v(ex, 0.58, r * 0.5 + 0.15), v(0.05, 0.22, 0.05), mat(BLACK), Vector3.ZERO, false)
		# Giftanden
		part(up_jaw, "cone", v(ex * 0.8, -0.25, r * 1.9), v(0.16, 0.5, 0), mat(WHITE, 0.2), v(180, 0, 0), false)
	var lo_jaw := grp(v(0, y0 - r, z0), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.08, "speed": 2.0, "phase": PI})
	part(lo_jaw, "box", v(0, -0.18, r * 0.95), v(hx * 1.9, 0.36, r * 2.0), head_m, v(16, 0, 0))
	part(lo_jaw, "box", v(0, 0.02, r * 0.9), v(hx * 1.5, 0.04, r * 1.8), mat(Color(0.63, 0.27, 0.12)), v(16, 0, 0), false)
	# Gespleten tong
	var tongue := grp(v(0, y0 - r * 0.7, z0 + r * 2.0), Vector3.ZERO, {"mode": "swing", "axis": Vector3.UP, "amount": 0.4, "speed": 5.0}, false)
	part(tongue, "box", v(0, 0, 0.4), v(0.06, 0.03, 0.8), neon(Color(1.0, 0.45, 0.1), 2.0), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		part(tongue, "box", v(sx * 0.08, 0, 0.9), v(0.04, 0.03, 0.3), neon(Color(1.0, 0.45, 0.1), 2.0), v(0, sx * 25.0, 0), false)
	light(v(0, y0, z0 + r * 2.5), Color(1.0, 0.85, 0.2), 1.6, 4.0)
	# Ratel op de staart (buitenkant, botst niet)
	var tail: Vector3 = path.call(1.0)
	for k in 3:
		part(L, "torus", tail + v(0, 0, -0.1 - k * 0.15), v((r + 0.25 - k * 0.04) * 2.0, 0, 0.12), body_b, v(90, 0, 0), false)
	gap("Snake Mouth", 300, v(0, y0, z0 + 0.2), v(r * 1.8, r * 1.8, 0.5))
	gap("Out The Tail", 900, tail + v(0, 0, -0.5), v(r * 1.8, r * 1.8, 0.6), true)


func _o_monkeys(z: float) -> void:
	# Twee of drie takken hoog in de tunnel met apen die stenen gooien.
	var n := rng.randi_range(2, 3)
	for i in n:
		var zz := z + 3.0 - i * 3.0
		var y := H * rng.randf_range(0.72, 0.85)
		var b := grp(v(0, y, zz), v(0, rng.randf_range(-8.0, 8.0), 0))
		part(b, "cyl", Vector3.ZERO, v(0.32, W + 0.4, 0), mat(BARK, 0.9), v(0, 0, 90))
		for k in 3:
			leaves(b, v(rng.randf_range(-W * 0.45, W * 0.45), 0.25, 0), rng.randf_range(0.6, 1.0))
		var mx := rng.randf_range(0.3, 0.45) * W * (-1.0 if i % 2 == 0 else 1.0)
		spawn_monkey(v(mx, y + 0.16, zz))
	# Een aap op een rots aan de zijkant
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	part(L, "sphere", v(side * (W * 0.5 - 0.5), 0.3, z - 2.0), v(1.2, 0.8, 0), mat(STONE, 0.9))
	spawn_monkey(v(side * (W * 0.5 - 0.5), 0.72, z - 2.0))
	light(v(0, H * 0.8, z), Color(1.0, 0.7, 0.3), 1.4, 7.0)
	gap("Monkey Business", 400, v(0, H * 0.45, z), v(W * 0.95, H * 0.9, 7.0))


func _o_temple_gate(z: float) -> void:
	# Stenen tempelpoort met drie doorgangen; de middelste heeft een slingerend blad.
	var st := mat(STONE, 0.95)
	var st2 := mat(STONE.darkened(0.25), 0.95)
	var t := 0.7
	var dw := minf(W * 0.28, 1.8)  # breedte middendeur
	var dh := minf(H * 0.62, 2.6)
	var sw := minf(W * 0.12, 0.7)  # breedte zijdeuren
	var sh := minf(H * 0.3, 1.0)
	var sx := W * 0.32  # midden zijdeuren
	# Bouw de muur uit blokken rond de drie gaten.
	var xs := [-W * 0.5, -sx - sw * 0.5, -sx + sw * 0.5, -dw * 0.5, dw * 0.5, sx - sw * 0.5, sx + sw * 0.5, W * 0.5]
	for k in xs.size() - 1:
		var x0: float = xs[k]
		var x1: float = xs[k + 1]
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		if w < 0.01:
			continue
		match k:
			1, 5:  # zijdeur: blok erboven + drempel
				part(L, "box", v(cx, (sh + 0.5 + H) * 0.5, z), v(w, H - sh - 0.5, t), st)
				part(L, "box", v(cx, 0.25, z), v(w, 0.5, t), st2)
			3:  # middendeur
				part(L, "box", v(cx, (dh + H) * 0.5, z), v(w, H - dh, t), st)
			_:
				part(L, "box", v(cx, H * 0.5, z), v(w, H, t), st if k % 2 == 0 else st2)
	# Pilaren en een stenen gezicht boven de middendeur
	for px in [-dw * 0.5 - 0.2, dw * 0.5 + 0.2]:
		part(L, "box", v(px, dh * 0.5, z + t * 0.5 + 0.15), v(0.4, dh, 0.3), st2)
	part(L, "box", v(0, dh + 0.5, z + t * 0.5 + 0.1), v(dw * 1.3, 0.9, 0.2), st2, Vector3.ZERO, false)
	for ex in [-0.3, 0.3]:
		part(L, "box", v(ex * dw, dh + 0.6, z + t * 0.5 + 0.22), v(0.25, 0.12, 0.05), neon(Color(1.0, 0.5, 0.1), 4.0), Vector3.ZERO, false)
	# Gloeiende glyphs
	for k in 8:
		var gx := rng.randf_range(-W * 0.45, W * 0.45)
		var gy := rng.randf_range(0.3, H - 0.3)
		if absf(gx) < dw * 0.7 and gy < dh + 0.2:
			continue
		part(L, "box", v(gx, gy, z + t * 0.5 + 0.01), v(0.2, 0.2, 0.02), neon(jglow(), 2.5), v(0, 0, 45), false)
	# Slingerend blad achter de middendeur
	var blade := grp(v(0, dh, z - t * 0.5 - 0.6), Vector3.ZERO, {"mode": "swing", "axis": Vector3.FORWARD, "amount": 0.9, "speed": 1.6})
	part(blade, "box", v(0, -dh * 0.35, 0), v(0.06, dh * 0.7, 0.06), mat(Color(0.3, 0.3, 0.32)))
	part(blade, "cyl", v(0, -dh * 0.72, 0), v(0.6, 0.06, 0), chrome(), v(90, 0, 0))
	# Mos en lianen
	for k in 6:
		part(L, "box", v(rng.randf_range(-W * 0.5, W * 0.5), H - rng.randf_range(0.2, 1.2), z + t * 0.5 + 0.05),
			v(0.06, rng.randf_range(0.4, 1.4), 0.06), mat(MOSS), Vector3.ZERO, false)
	# Apen op richels boven de zijdeuren
	for mx in [-sx, sx]:
		if rng.randf() < 0.7:
			var ly := minf(sh + 1.6, H - 0.8)
			part(L, "box", v(mx, ly, z + t * 0.5 + 0.35), v(1.1, 0.15, 0.7), st2)
			spawn_monkey(v(mx, ly + 0.08, z + t * 0.5 + 0.4))
	light(v(0, dh * 0.5, z + 1.5), Color(1.0, 0.6, 0.2), 2.0, 5.0)
	light(v(0, dh * 0.5, z - 1.5), CYAN, 1.5, 4.0)
	gap("Temple Run", 500, v(0, dh * 0.5, z), v(dw * 0.9, dh * 0.9, t + 0.4))
	gap("Secret Passage", 700, v(-sx, (sh + 0.5) * 0.5 + 0.25, z), v(sw * 0.9, sh * 0.8, t + 0.4), true)
	gap("Secret Passage", 700, v(sx, (sh + 0.5) * 0.5 + 0.25, z), v(sw * 0.9, sh * 0.8, t + 0.4), true)


func _o_hollow_log(z: float) -> void:
	# Omgevallen holle boomstam: vlieg erdoorheen (of eromheen).
	var r := clampf(minf(W, H) * 0.2, 0.65, 0.95)
	var x := rng.randf_range(-0.3, 0.3) * (W * 0.5 - r)
	var y := r + 0.15
	var g := grp(v(x, y, z), v(rng.randf_range(-3, 3), rng.randf_range(-6, 6), 0))
	stave_tube(g, r, 7.5, 12, mat(BARK, 0.95), mat(BARK.darkened(0.2), 0.95), 0.12, 0.16)
	for e in [-3.75, 3.75]:
		part(g, "torus", v(0, 0, e), v((r + 0.12) * 2.0, 0, 0.18), mat(Color("6a4a2a"), 0.9), v(90, 0, 0), false)
	# Gloeiende paddenstoelen binnenin en op de stam
	for k in 6:
		var a := rng.randf_range(-0.5, 0.5) + PI * 1.5
		part(g, "hemi", v(cos(a) * r * 0.95, sin(a) * r * 0.95, rng.randf_range(-3.0, 3.0)), v(0.2, 0.2, 0), neon(jglow(), 3.0), v(180, 0, 0), false)
	for k in 4:
		glow_shroom(v(x + rng.randf_range(-r, r) * 0.6, y + r + 0.1, z + rng.randf_range(-3.0, 3.0)), 0.25, jglow())
	light(v(x, y, z), VIOLET, 1.2, r * 4.0)
	gap("Log Ride", 450, v(x, y, z - 3.9), v(r * 1.6, r * 1.6, 0.5))


func _o_carnivore(z: float) -> void:
	# Vleesetende planten (venus-vliegenvangers) die dichtklappen.
	var spots := []
	for i in 4:
		var on_wall := i % 2 == 1
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var zz := z + 3.0 - i * 2.0
		if on_wall:
			spots.append([v(side * (W * 0.5 - 0.1), rng.randf_range(1.0, H - 1.0), zz), v(0, 0, -side * 90.0)])
		else:
			spots.append([v(rng.randf_range(-0.35, 0.35) * W, 0, zz), Vector3.ZERO])
	for sp in spots:
		var base := grp(sp[0], sp[1])
		var sz := rng.randf_range(1.0, 1.5)
		part(base, "cyl", v(0, sz * 0.4, 0), v(0.14, sz * 0.8, 0), mat(Color("2d6a22")))
		for lf in 3:
			part(base, "box", v(0, 0.05, 0), v(0.3, 0.04, 0.9), mat(LEAF), v(0, lf * 60.0, 0), false)
		for jaw_side in [-1.0, 1.0]:
			var jaw := grp_in(base, v(0, sz * 0.8, 0), {"mode": "swing", "axis": Vector3.FORWARD, "amount": 0.45, "speed": 2.2, "phase": 0.0 if jaw_side < 0 else PI})
			var jm := mat(Color(0.7, 0.33, 0.12), 0.5)
			part(jaw, "box", v(jaw_side * 0.3, 0.32, 0), v(0.08, 0.7, 0.8), jm, v(0, 0, -jaw_side * 30.0))
			for tth in 5:
				part(jaw, "cone", v(jaw_side * 0.47, 0.66, -0.32 + tth * 0.16), v(0.05, 0.22, 0), mat(Color(0.9, 1.0, 0.6)), v(0, 0, -jaw_side * 30.0), false)
		part(base, "sphere", v(0, sz * 0.8 + 0.2, 0), v(0.15, 0.15, 0), neon(VIOLET, 3.0), Vector3.ZERO, false)
	light(v(0, H * 0.4, z), VIOLET, 1.4, 6.0)
	gap("Fly Trap", 400, v(0, H * 0.5, z), v(W * 0.95, H * 0.9, 7.5))


func _o_waterfall(z: float) -> void:
	# Waterval over de hele breedte: je vliegt er gewoon doorheen (natte camera = trip).
	var wcol := Color(0.4, 0.85, 1.0)
	part(L, "box", v(0, H * 0.5, z), v(W * 0.9, H, 0.04), glass(wcol, 0.22), Vector3.ZERO, false)
	particles(v(0, H * 0.5, z), v(W * 0.45, H * 0.5, 0.05), 900, 1.2, v(0, -6.0, 0), Vector2(0.5, 1.5),
		[wcol, Color(0.8, 1.0, 1.0), CYAN], 0.05, 6.0, Vector3.DOWN)
	# Nevel bij de bodem
	particles(v(0, 0.3, z), v(W * 0.45, 0.2, 0.6), 200, 2.0, v(0, 0.3, 0), Vector2(0.1, 0.4), [Color(0.7, 0.9, 1.0), CYAN], 0.08, 80.0)
	# Poel en rotsen
	part(L, "box", v(0, 0.01, z - 1.2), v(W * 0.95, 0.02, 2.0), neon(Color(0.1, 0.5, 0.8), 1.0), Vector3.ZERO, false)
	for k in 6:
		var rx := rng.randf_range(-W * 0.48, W * 0.48)
		part(L, "sphere", v(rx, 0.2, z + rng.randf_range(-2.5, 0.5)), v(rng.randf_range(0.5, 1.0), 0.6, 0), mat(STONE.darkened(0.3), 0.6))
	# Rotsen boven de waterval: een richel met een gat erachter
	part(L, "box", v(0, H - 0.15, z + 0.4), v(W, 0.3, 0.8), mat(STONE, 0.9))
	light(v(0, H * 0.4, z + 1.0), CYAN, 2.2, 6.0)
	light(v(0, H * 0.4, z - 1.0), Color(0.3, 0.6, 1.0), 1.6, 5.0)
	gap("Through The Falls", 600, v(0, H * 0.45, z), v(W * 0.85, H * 0.8, 0.8), true)


func _o_spider_web(z: float) -> void:
	# Enorm spinnenweb met een gat in het midden; de spin zit op de muur.
	var c := v(rng.randf_range(-0.2, 0.2) * W, H * rng.randf_range(0.42, 0.58), z)
	var hole := minf(minf(W, H) * 0.16, 0.8)
	var silk := neon(Color(0.8, 1.0, 0.72), 1.2)
	var n := 12
	for k in n:
		var a := TAU * k / n + 0.2
		var dir := Vector3(cos(a), sin(a), 0)
		# Afstand tot de rand van de tunnel in deze richting
		var tx := ((W * 0.5 if dir.x > 0 else -W * 0.5) - c.x) / dir.x if absf(dir.x) > 0.001 else 1e9
		var ty := ((H if dir.y > 0 else 0.0) - c.y) / dir.y if absf(dir.y) > 0.001 else 1e9
		var reach := minf(tx, ty)
		var p0 := c + dir * hole
		var p1 := c + dir * reach
		var mid := (p0 + p1) * 0.5
		part(L, "box", mid, v(0.05, (p1 - p0).length(), 0.05), silk, v(0, 0, rad_to_deg(a) - 90.0))
	# Spiraal-draden tussen de spaken
	for ring in [1.6, 2.6, 3.8]:
		var rr: float = hole * ring
		for k in n:
			var a0 := TAU * k / n + 0.2
			var a1 := TAU * (k + 1) / n + 0.2
			var q0 := c + Vector3(cos(a0), sin(a0), 0) * rr
			var q1 := c + Vector3(cos(a1), sin(a1), 0) * rr
			if q0.y < 0.05 or q1.y < 0.05 or q0.y > H - 0.05 or q1.y > H - 0.05 or absf(q0.x) > W * 0.5 or absf(q1.x) > W * 0.5:
				continue
			var ang := rad_to_deg(atan2(q1.y - q0.y, q1.x - q0.x))
			part(L, "box", (q0 + q1) * 0.5, v((q1 - q0).length(), 0.035, 0.035), silk, v(0, 0, ang))
	# Spin
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var sp := grp(v(side * (W * 0.5 - 0.5), H * 0.75, z + 0.3), Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": 0.4, "speed": 0.9})
	part(sp, "sphere", Vector3.ZERO, v(0.8, 0.6, 0), mat(Color(0.12, 0.08, 0.1), 0.4))
	part(sp, "sphere", v(0, 0.05, 0.45), v(0.45, 0.4, 0), mat(Color(0.15, 0.1, 0.12), 0.4))
	for ex in [-0.1, 0.0, 0.1]:
		part(sp, "sphere", v(ex, 0.15, 0.66), v(0.08, 0.08, 0), neon(VIOLET, 4.0), Vector3.ZERO, false)
	for leg in 8:
		var lx := -1.0 if leg < 4 else 1.0
		var lz := -0.3 + (leg % 4) * 0.2
		part(sp, "box", v(lx * 0.5, 0.15, lz), v(0.7, 0.05, 0.05), mat(Color(0.12, 0.08, 0.1)), v(0, (leg % 4 - 1.5) * 15.0, lx * -35.0), false)
	light(c + v(0, 0, 0.8), LIME, 1.6, 5.0)
	gap("Web Slinger", 550, c, v(hole * 1.6, hole * 1.6, 0.5), true)


func _o_roots(z: float) -> void:
	# Bogen van dikke wortels waar je onderdoor slalomt.
	for k in 3:
		var zz := z + 3.0 - k * 3.0
		var R := minf(W * 0.38, H * 0.8)
		var x := (-1.0 if k % 2 == 0 else 1.0) * (W * 0.5 - R) * rng.randf_range(0.3, 0.9)
		part(L, "torus", v(x, 0, zz), v(R * 2.0, 0, 0.4), mat(BARK.darkened(0.1), 0.9), v(90, 0, rng.randf_range(-10, 10)))
		for j in 4:
			var a := rng.randf_range(0.3, PI - 0.3)
			part(L, "box", v(x + cos(a) * (R - 0.2), sin(a) * (R - 0.2), zz + 0.2), v(0.25, 0.03, 0.03), neon(jglow(), 2.0), v(0, 0, rad_to_deg(a)), false)
		glow_shroom(v(x + R * 0.9 * (1.0 if x < 0 else -1.0), 0, zz), 0.4, jglow())
	gap("Root Canal", 250, v(0, H * 0.35, z), v(W * 0.95, H * 0.7, 7.0))
