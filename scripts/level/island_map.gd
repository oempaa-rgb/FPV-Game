class_name IslandMap
extends IslandPlaces
## Vrije map "Het Verloren Eiland": een groot, overwoekerd tropisch eiland waar tien jaar geleden
## een uitbraak was. Dr. Mara Vos (op het onderzoeksschip Kestrel) praat met je via de radio;
## op elke locatie komt er een stukje verhaal bij, en overal liggen bandrecorders met logboeken.
##
## Strand met steiger (start) · vrachtschipwrak · vliegtuigwrak · woonkamp met bungalows ·
## fabriek met tankpark en schoorsteen · ziekenhuis met quarantainetenten · lab met kassen ·
## reuzenwoud met boomhut-station · radiomast · vulkaan · waterval met geheime grot ·
## bunker diep onder de vulkaan, met een schacht naar een luik in de jungle.

const CX := 0.0
const CZ := -320.0
const RX := 330.0
const RZ := 360.0
const TX0 := -400.0
const TZ0 := -760.0
const TX1 := 400.0
const TZ1 := 120.0
const CELL := 3.0
const VOLCANO := Vector2(-10, -575)
const PLATEAU_H := 66.0
const POOL := Vector3(-151, 17.5, -458)

var n1: FastNoiseLite
var n2: FastNoiseLite
var n3: FastNoiseLite
## [x, z, r_in, r_out, h (of NAN = automatisch), kleur-type]
var pads: Array = []
## Rivier: [Vector3(x, waterhoogte, z), ...]
var river: Array = []
## Wegen: [[Vector2, Vector2, ...], ...]
var roads: Array = []
var bumps: Array = []
var places := {}
## Boomkruinen (x, y, z = midden, w = straal) in kaart-eenheden: voor bladeren en geritsel.
var canopies: Array[Vector4] = []
var start_pos := Vector3.ZERO


func build_map() -> void:
	s = L.s
	W = 400.0
	H = 120.0
	var t0 := Time.get_ticks_msec()
	_setup_layout()
	build_terrain(_height, _color, TX0, TZ0, TX1, TZ1, CELL, [
		Rect2(-157.0, -481.0, 12.0, 9.0),  # grot achter de waterval
		Rect2(-184.0, -559.0, 6.0, 6.0),   # luik / schacht van de bunker
	])
	var t1 := Time.get_ticks_msec()
	ocean(TX0, TZ0, TX1, TZ1)
	_bounds()
	_water()
	# Locaties
	var shore := _find_shore(0.0)
	start_pos = place_beach(shore)
	place_kestrel(v(-40.0, 0.6, shore.z + 120.0), 205.0)
	var ship_shore := _find_shore(150.0)
	place_ship(v(150.0, 0.0, ship_shore.z + 26.0), -62.0)
	place_plane(places.plane, -24.0)
	place_village(places.village)
	place_factory(places.factory)
	place_hospital(places.hospital)
	place_lab(places.lab)
	place_woods(places.woods)
	place_radio(places.radio)
	place_cave_and_bunker(_cave_top())
	place_volcano(v(VOLCANO.x, 0, VOLCANO.y), gy(VOLCANO.x + 20.0, VOLCANO.y))
	_skeletons(shore)
	_road_props()
	_bridges()
	var t2 := Time.get_ticks_msec()
	_vegetation()
	_clouds_and_horizon()
	_island_birds()
	if L.def.get("race", false):
		_race_course()
	flush()
	_prune(L)
	L.spawn_transform = Transform3D(Basis.IDENTITY, start_pos * s)
	print("Eiland: terrein %d ms, locaties %d ms, rest %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])


# =================================================================== indeling + hoogte

func _setup_layout() -> void:
	n1 = FastNoiseLite.new()
	n1.seed = 7
	n1.frequency = 0.006
	n1.fractal_octaves = 4
	n2 = FastNoiseLite.new()
	n2.seed = 19
	n2.frequency = 0.012
	n3 = FastNoiseLite.new()
	n3.seed = 31
	n3.frequency = 0.03
	places = {
		plane = v(-128, 0, -84), village = v(150, 0, -205), factory = v(165, 0, -410),
		hospital = v(-190, 0, -292), lab = v(14, 0, -352), woods = v(-52, 0, -190), radio = v(95, 0, -562),
	}
	bumps = [[14.0, -352.0, 60.0, 16.0], [150.0, -205.0, 50.0, 4.0], [-120.0, -360.0, 50.0, 10.0], [90.0, -300.0, 45.0, 14.0]]
	river = [v(-151, 20.0, -460), v(-140, 18.8, -420), v(-122, 17.0, -372), v(-104, 15.0, -322), v(-96, 12.8, -262),
		v(-92, 10.8, -212), v(-98, 8.6, -152), v(-86, 6.2, -96), v(-62, 3.6, -36), v(-46, 0.7, 18), v(-40, -2.0, 60)]
	# Pads: [x, z, r_in, r_out, h, type]
	pads = [
		[0.0, 18.0, 14.0, 30.0, NAN, "sand"],
		[places.plane.x, places.plane.z, 18.0, 36.0, NAN, "scorch"],
		[places.village.x, places.village.z, 44.0, 66.0, NAN, "lawn"],
		[places.factory.x, places.factory.z, 52.0, 78.0, NAN, "concrete"],
		[places.hospital.x, places.hospital.z, 36.0, 56.0, NAN, "gravel"],
		[places.lab.x, places.lab.z, 34.0, 52.0, NAN, "concrete"],
		[places.woods.x, places.woods.z, 40.0, 80.0, NAN, "forest"],
		[places.radio.x, places.radio.z, 18.0, 34.0, NAN, "gravel"],
		[POOL.x, POOL.z, 14.0, 30.0, POOL.y, "mud"],
	]
	for pd: Array in pads:
		if is_nan(float(pd[4])):
			pd[4] = _h_nat(pd[0], pd[1])
	roads = [
		[Vector2(0, 8), Vector2(10, -40), Vector2(40, -100), Vector2(95, -150), Vector2(150, -160)],
		[Vector2(150, -245), Vector2(172, -300), Vector2(168, -362)],
		[Vector2(10, -40), Vector2(5, -140), Vector2(-2, -240), Vector2(10, -318)],
		[Vector2(-10, -350), Vector2(-60, -330), Vector2(-100, -322), Vector2(-150, -305), Vector2(-170, -298)],
		[Vector2(30, -370), Vector2(60, -440), Vector2(82, -520), Vector2(92, -548)],
		[Vector2(40, -340), Vector2(110, -360), Vector2(125, -400)],
		[Vector2(-2, -240), Vector2(-30, -215)],
	]


func _h_nat(x: float, z: float) -> float:
	var dx := (x - CX) / RX
	var dz := (z - CZ) / RZ
	var r := sqrt(dx * dx + dz * dz) + n2.get_noise_2d(x, z) * 0.08
	var t := 1.0 - r
	var h := -24.0 + 26.5 * smoothstep(-0.06, 0.08, t)
	h += 30.0 * smoothstep(0.06, 0.45, t) * (0.35 + 0.9 * (n1.get_noise_2d(x, z) * 0.5 + 0.5))
	h += n3.get_noise_2d(x, z) * 1.2 * smoothstep(0.0, 0.1, t)
	var dm := Vector2(x, z).distance_to(VOLCANO)
	h += 175.0 * exp(-dm * dm / (2.0 * 80.0 * 80.0)) * smoothstep(-0.05, 0.1, t)
	if dm < 24.0:
		h -= (24.0 - dm) * 2.4
	for b: Array in bumps:
		var db := Vector2(x, z).distance_to(Vector2(b[0], b[1]))
		h += float(b[3]) * exp(-db * db / (2.0 * float(b[2]) * float(b[2])))
	return h


func _cliff_z(x: float) -> float:
	return -476.0 + 0.006 * (x + 151.0) * (x + 151.0)


func _plateau_mask(x: float, z: float) -> float:
	var xf := 1.0 - smoothstep(50.0, 80.0, absf(x + 151.0))
	var zf := smoothstep(-640.0, -615.0, z)
	var d := _cliff_z(x) - z
	return smoothstep(-1.0, 2.0, d) * xf * zf


func _height(x: float, z: float) -> float:
	var h := _h_nat(x, z)
	var mp := _plateau_mask(x, z)
	if mp > 0.0:
		h = lerpf(h, maxf(h, PLATEAU_H + n3.get_noise_2d(x * 0.5, z * 0.5) * 2.5), mp)
	for pd: Array in pads:
		var d := Vector2(x, z).distance_to(Vector2(pd[0], pd[1]))
		var r_out: float = pd[3]
		if d < r_out:
			var w := 1.0 - smoothstep(float(pd[2]), r_out, d)
			if pd[5] == "forest":
				w *= 0.6
			w *= 1.0 - mp
			h = lerpf(h, float(pd[4]), w)
	# Rivierdal
	var rd := _river_dist(x, z)
	if rd.x < 40.0:
		var target := rd.y - 2.2 + maxf(0.0, rd.x - 4.5) * 1.15
		if h > target:
			h = target
	return h


## Afstand tot de rivier (x) en de waterhoogte daar (y).
func _river_dist(x: float, z: float) -> Vector2:
	var best := 1e9
	var wh := 0.0
	var p := Vector2(x, z)
	for k in river.size() - 1:
		var a: Vector3 = river[k]
		var b: Vector3 = river[k + 1]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var ab := b2 - a2
		var t := clampf((p - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		if d < best:
			best = d
			wh = lerpf(a.y, b.y, t)
	return Vector2(best, wh)


func _road_dist(x: float, z: float) -> float:
	var best := 1e9
	var p := Vector2(x, z)
	for rd: Array in roads:
		for k in rd.size() - 1:
			var a: Vector2 = rd[k]
			var b: Vector2 = rd[k + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


func _pad_weight(x: float, z: float) -> Array:
	var best := 0.0
	var kind := ""
	for pd: Array in pads:
		var d := Vector2(x, z).distance_to(Vector2(pd[0], pd[1]))
		var w := 1.0 - smoothstep(float(pd[2]), float(pd[3]), d)
		if w > best:
			best = w
			kind = pd[5]
	return [best, kind]


func _color(x: float, z: float, h: float, slope: float) -> Color:
	var sand := Color(0.86, 0.78, 0.58)
	var wet := Color(0.6, 0.53, 0.38)
	var grass := Color(0.34, 0.5, 0.17)
	var jungle := Color(0.2, 0.3, 0.1)
	var nn := n1.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5
	var c := jungle.lerp(grass, smoothstep(0.35, 0.75, nn))
	c = c.lerp(Color(0.28, 0.36, 0.12), smoothstep(0.6, 0.9, n3.get_noise_2d(x, z) * 0.5 + 0.5) * 0.6)
	if h < 4.0:
		c = sand.lerp(c, smoothstep(2.6, 4.0, h))
	if h < 0.6:
		c = wet.lerp(sand, smoothstep(-1.5, 0.6, h))
	if h < -2.0:
		c = Color(0.7, 0.66, 0.5).lerp(Color(0.45, 0.48, 0.42), smoothstep(-2.0, -14.0, h))
	# Vulkaan: kale grijze as hoog op de berg
	c = c.lerp(Color(0.3, 0.27, 0.25), smoothstep(90.0, 140.0, h))
	var pw := _pad_weight(x, z)
	var w: float = pw[0]
	if w > 0.0:
		var pc := c
		match pw[1]:
			"lawn":
				pc = Color(0.42, 0.56, 0.2).lerp(Color(0.5, 0.52, 0.25), nn * 0.5)
			"concrete":
				pc = Color(0.42, 0.42, 0.4).lerp(Color(0.32, 0.4, 0.2), nn * 0.6)
			"gravel":
				pc = Color(0.5, 0.48, 0.42).lerp(Color(0.35, 0.42, 0.2), nn * 0.5)
			"scorch":
				pc = Color(0.18, 0.2, 0.1).lerp(Color(0.1, 0.09, 0.08), nn * 0.6)
			"sand":
				pc = sand
			"mud":
				pc = Color(0.3, 0.28, 0.18)
			"forest":
				pc = Color(0.16, 0.24, 0.08).lerp(Color(0.28, 0.24, 0.12), nn * 0.6)
		c = c.lerp(pc, w)
	var rd := _road_dist(x, z)
	if rd < 4.5 and h > 1.0:
		c = c.lerp(Color(0.42, 0.34, 0.22).lerp(Color(0.32, 0.36, 0.16), nn * 0.4), 1.0 - smoothstep(2.0, 4.5, rd))
	var rv := _river_dist(x, z)
	if rv.x < 9.0:
		c = c.lerp(Color(0.28, 0.24, 0.15), (1.0 - smoothstep(4.0, 9.0, rv.x)) * 0.8)
	return c


func _find_shore(x: float) -> Vector3:
	var z := 120.0
	while z > -200.0:
		if gy(x, z) > 0.4:
			return v(x, 0.4, z)
		z -= 0.5
	return v(x, 0.4, 20.0)


func _cave_top() -> float:
	var m := 0.0
	for dx: float in [-9.0, 0.0, 9.0]:
		m = maxf(m, gy(CAVE_X + dx, -486.0))
	return m


func _bounds() -> void:
	var zc := (TZ0 + TZ1) * 0.5
	var zl := TZ1 - TZ0 + 200.0
	for side: float in [-1.0, 1.0]:
		_wall_inv(v(side * 470.0, 150.0, zc), v(2, 400, zl))
	_wall_inv(v(0, 150, TZ1 + 100.0), v(940, 400, 2))
	_wall_inv(v(0, 150, TZ0 - 100.0), v(940, 400, 2))
	_wall_inv(v(0, 280, zc), v(940, 2, zl))


## Rivier, meertje onder de waterval.
func _water() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.5, 0.45, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color(0.05, 0.15, 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pts: Array = []
	for p: Vector3 in river:
		pts.append(p + v(0, -0.2, 0))
	river_mesh(pts, 10.0, m)
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 17.0 * s
	cm.bottom_radius = 17.0 * s
	cm.height = 0.05 * s
	cm.radial_segments = 32
	cm.material = m
	pool.mesh = cm
	pool.position = v(POOL.x, 20.0 - 0.2, POOL.z) * s
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.add_child(pool)
	# Stroomversnellingen: schuim op een paar plekken
	for k in range(1, river.size() - 2):
		var a: Vector3 = river[k]
		particles(a + v(0, 0.2, 0), v(3, 0.1, 3), 30, 1.5, v(0, 0.3, 0), Vector2(0.2, 0.6), [Color(0.95, 0.97, 1.0, 0.6)], 0.3, 60.0)


## Bruggen waar wegen de rivier kruisen.
func _bridges() -> void:
	for rd: Array in roads:
		for k in rd.size() - 1:
			var a: Vector2 = rd[k]
			var b: Vector2 = rd[k + 1]
			var steps := int(a.distance_to(b) / 2.0)
			for q in steps:
				var p := a.lerp(b, float(q) / steps)
				var rv := _river_dist(p.x, p.y)
				if rv.x < 1.5:
					_road_bridge(v(p.x, 0, p.y), rad_to_deg(atan2(b.x - a.x, b.y - a.y)), rv.y)
					break
	# Touwbrug bij het reuzenwoud
	var bp := v(-94.0, 0, -200.0)
	var y0 := gy(bp.x - 14.0, bp.z)
	var y1 := gy(bp.x + 14.0, bp.z)
	_rope_bridge(v(bp.x - 14.0, y0 + 1.5, bp.z), v(bp.x + 14.0, y1 + 1.5, bp.z), 2.0)


func _road_bridge(c: Vector3, yaw: float, water: float) -> void:
	var dir := Basis(Vector3.UP, deg_to_rad(yaw)) * v(0, 0, 1)
	var a := c - dir * 16.0
	var b := c + dir * 16.0
	var deck := maxf(gy(a.x, a.z), gy(b.x, b.z)) + 0.4
	var g := sub(L, v(c.x, deck, c.z), v(0, yaw, 0))
	var con := cn(Color(0.55, 0.55, 0.52), 0.5)
	bx(g, v(0, -0.3, 0), v(5.5, 0.6, 34.0), con)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 2.7, 0.5, 0), v(0.3, 1.0, 34.0), con)
		for k in 6:
			bx(g, v(sx * 2.7, 1.1, -15.0 + k * 6.0), v(0.4, 0.3, 0.4), con, Vector3.ZERO, false)
	for z: float in [-6.0, 6.0]:
		bx(g, v(0, (water - 3.0 - deck) * 0.5, z), v(4.5, deck - water + 3.0, 1.6), con)
	for k in 4:
		bx(g, v(rng.randf_range(-2, 2), 0.02, rng.randf_range(-14, 14)), v(rng.randf_range(1, 2), 0.02, rng.randf_range(1, 3)), pt(Color(0.18, 0.3, 0.1), 0.0), Vector3.ZERO, false)
	gapr("Under The Bridge", 400, v(c.x, (water + deck) * 0.5, c.z), v(4.0, maxf(deck - water - 1.0, 1.5), 6.0), v(0, yaw + 90.0, 0), true)


## Langs de wegen: elektriciteitsleidingen, wegwijzers en borden.
func _road_props() -> void:
	default_moss = 0.45
	for ri in [0, 2, 3, 4]:
		var rd: Array = roads[ri]
		var pts: Array = []
		var acc := 0.0
		for k in rd.size() - 1:
			var a: Vector2 = rd[k]
			var b: Vector2 = rd[k + 1]
			var ln := a.distance_to(b)
			var t := 0.0
			while t < ln:
				var p := a.lerp(b, t / ln)
				var side := (b - a).normalized().orthogonal() * 5.5
				var pp := p + side
				pts.append(v(pp.x, gy(pp.x, pp.y), pp.y))
				t += 24.0
			acc += ln
		power_line(pts)
	var posts := [
		[Vector2(10, -42), [["BEACH", 175.0], ["CAMP", 40.0], ["LAB", -90.0]]],
		[Vector2(-2, -244), [["LAB", -95.0], ["GIANT WOODS", 140.0], ["BEACH", 90.0]]],
		[Vector2(-62, -334), [["HOSPITAL", 175.0], ["LAB", 0.0]]],
		[Vector2(40, -336), [["FACTORY", -20.0], ["RADIO MAST", -110.0]]],
	]
	for pp: Array in posts:
		var p2: Vector2 = pp[0]
		signpost(v(p2.x + 4.0, gy(p2.x + 4.0, p2.y), p2.y), pp[1])
	var signs := [
		[Vector2(26, -78), "NO ENTRY\nAUTHORIZED PERSONNEL ONLY", "white", 10.0],
		[Vector2(-130, -310), "QUARANTINE ZONE\n500 m", "red", 100.0],
		[Vector2(70, -470), "EMERGENCY BEACON\nSTATION 3", "corp", 20.0],
		[Vector2(-20, -250), "GO NO FURTHER\nTHE TREES ARE GROWING", "wood", 140.0],
		[Vector2(160, -330), "VERDANT-7\nHAZARDOUS SUBSTANCES", "bio", 200.0],
	]
	for sg: Array in signs:
		var p3: Vector2 = sg[0]
		signboard(v(p3.x, gy(p3.x, p3.y), p3.y), sg[3], sg[1], sg[2], 3.0, 1.2, 1.3)
	for k in 5:
		var p4 := Vector2(rng.randf_range(-80, 140), rng.randf_range(-450, -60))
		if _road_dist(p4.x, p4.y) < 8.0 and gy(p4.x, p4.y) > 3.0:
			warn_triangle(v(p4.x, gy(p4.x, p4.y), p4.y), rng.randf_range(0, 360), "!", "BIOHAZARD")


# =================================================================== vegetatie

func _free_spot(x: float, z: float, h: float) -> bool:
	if h < 2.8:
		return false
	var pw := _pad_weight(x, z)
	if float(pw[0]) > 0.25 and pw[1] != "forest":
		return false
	if _road_dist(x, z) < 5.0:
		return false
	var rv := _river_dist(x, z)
	if rv.x < 7.0:
		return false
	if Vector2(x, z).distance_to(Vector2(POOL.x, POOL.z)) < 22.0:
		return false
	if absf(x - CAVE_X) < 12.0 and z > -490.0 and z < -440.0:
		return false
	if Vector2(x, z).distance_to(Vector2(HATCH.x, HATCH.z)) < 6.0:
		return false
	return true


## Tien skeletten van oude bewoners, elk op een plek die bij ze past.
func _skeletons(shore: Vector3) -> void:
	var gp := func(x: float, z: float) -> Vector3: return v(x, gy(x, z) + 0.02, z)
	skeleton("fisher", "The Fisherman", v(shore.x + 0.6, 1.72, shore.z + 31.5), 175.0, "fisher", [
		"Someone sat here fishing until the very end. The line is still in the water.",
		"Didn't even try to get on the plane. Maybe he thought the sea was safer than the trees."])
	# Op de kraterrand: het hoogste punt op een lijn vanaf het midden, net aan de buitenkant
	var best_r := 20.0
	var best_h := -1e9
	var dirv := Vector2(1, 0.3).normalized()
	for k in 60:
		var rr := 8.0 + k * 1.0
		var hh := gy(VOLCANO.x + dirv.x * rr, VOLCANO.y + dirv.y * rr)
		if hh > best_h:
			best_h = hh
			best_r = rr
	var vt := v(VOLCANO.x + dirv.x * (best_r + 2.5), 0, VOLCANO.y + dirv.y * (best_r + 2.5))
	skeleton("burnt", "The Climber", gp.call(vt.x, vt.z), 60.0, "burnt", [
		"Burnt to the bone, right on the rim of the crater. Careful, pilot: that lava will do the same to your drone.",
		"Why climb up here? From the top you can see the whole island... and every tree that moves."])
	skeleton("scientist", "The Scientist", gp.call(places.lab.x + 26.0, places.lab.z + 18.0), -30.0, "scientist", [
		"A lab coat. Clipboard still in reach. One of the VERDANT-7 team.",
		"The last line on that clipboard: 'growth no longer responds to the inhibitor.'"])
	skeleton("pilot", "The Pilot", gp.call(places.plane.x + 14.0, places.plane.z + 10.0), 110.0, "pilot", [
		"The pilot of flight MF-12. He got out of the wreck... and didn't get far.",
		"His parachute is still packed. They never even got high enough to use it."])
	skeleton("nurse", "The Nurse", gp.call(places.hospital.x + 22.0, places.hospital.z + 30.0), 200.0, "nurse", [
		"A nurse, with her medical bag. She was still treating people out here.",
		"The bag is full of empty antidote vials."])
	skeleton("worker", "The Foreman", gp.call(places.factory.x - 46.0, places.factory.z + 30.0), 15.0, "worker", [
		"Hard hat, wrench. He kept the VERDANT-7 lines running.",
		"Four hundred barrels. He must have known what was in them."])
	skeleton("radio", "The Radio Operator", gp.call(places.radio.x + 6.0, places.radio.z - 13.0), -60.0, "radio", [
		"The radio operator. That signal that plays every night? I think it's an automatic loop he set up.",
		"He stayed at his post until the end. Someone had to keep calling for help."])
	skeleton("explorer", "The Explorer", gp.call(places.woods.x + 18.0, places.woods.z - 22.0), 140.0, "explorer", [
		"A backpack, a machete. Someone tried to cut a path out through the jungle.",
		"The jungle won."])
	skeleton("gardener", "The Gardener", gp.call(places.village.x + 1.0, places.village.z + 13.0), 80.0, "gardener", [
		"A watering can. This must be who grew that giant tomato plant.",
		"A drop of VERDANT-7 in the water. Just to see what it would do."])
	skeleton("diver", "The Diver", _flat_spot(POOL.x, POOL.z, 22.0), -110.0, "diver", [
		"A diving mask, by the pool under the waterfall. Was he looking for the cave?",
		"He found it. He just never came back out."])


## Het vlakste punt op een cirkel rond (cx, cz).
func _flat_spot(cx: float, cz: float, r: float) -> Vector3:
	var best := Vector3.ZERO
	var bs := 1e9
	for k in 24:
		var a := TAU * k / 24.0
		var x := cx + cos(a) * r
		var z := cz + sin(a) * r
		var sl := gslope(x, z)
		if sl < bs:
			bs = sl
			best = v(x, gy(x, z) + 0.02, z)
	return best


func _vegetation() -> void:
	var bark := bark_mat()
	var leaves := foliage_mat(0.03, 0.3)
	var fern_m := foliage_mat(0.08, 0.4)
	var palm_m := foliage_mat(0.1, 0.35)
	var grass_m := foliage_mat(0.15, 0.4)
	var rock_m := rock_mat()
	var shrub_vis := 230.0
	var small_vis := 120.0
	var trunk_meshes := [trunk_mesh(0), trunk_mesh(1, 0.28), trunk_mesh(2, 0.36)]
	var palm_trunks := [trunk_mesh(3, 0.55, 0.35), trunk_mesh(4, 0.55, -0.25), trunk_mesh(5, 0.55, 0.15)]
	var tries := 0
	var trees := 0
	# Jungle-bomen (met stam-botsing)
	while trees < 900 and tries < 9000:
		tries += 1
		var x := rng.randf_range(TX0 + 40, TX1 - 40)
		var z := rng.randf_range(TZ0 + 40, TZ1 - 40)
		var h := gy(x, z)
		if not _free_spot(x, z, h) or h > 125.0 or gslope(x, z) > 0.45:
			continue
		if h < 7.0:
			continue
		var tall := rng.randf() < 0.18
		var th := rng.randf_range(24.0, 40.0) if tall else rng.randf_range(10.0, 22.0)
		var tr := th * rng.randf_range(0.03, 0.045)
		var yaw := rng.randf() * TAU
		var tb := Basis(Vector3.UP, yaw)
		var vi := rng.randi() % 3
		# Stam begint diep genoeg in de grond (laagste punt rond de voet), zodat hij op een
		# helling nergens los hangt
		var foot := minf(h, minf(minf(gy(x + tr * 2.0, z), gy(x - tr * 2.0, z)), minf(gy(x, z + tr * 2.0), gy(x, z - tr * 2.0)))) - 1.2
		var th2 := th + (h - foot)
		inst("trunk%d" % vi, trunk_meshes[vi], Transform3D(tb.scaled(v(tr * 2.0, th2, tr * 2.0)), v(x, foot, z)),
			Color(0.42 + rng.randf_range(-0.06, 0.06), 0.34, 0.25, 0.7), bark)
		var cs := CylinderShape3D.new()
		cs.radius = tr * s
		cs.height = th * 0.85 * s
		add_shape(cs, Transform3D(Basis.IDENTITY, v(x, h + th * 0.42, z) * s))
		var top := v(x, h + th, z)
		var cr := th * (0.32 if tall else 0.28)
		# Volle kruin: een grote kern plus een krans van blobs eromheen
		var nb := rng.randi_range(5, 7) if tall else rng.randi_range(4, 6)
		var col: Color = pick(_canopy_colors())
		canopies.append(Vector4(top.x, top.y, top.z, cr * 1.25))
		for q in nb:
			var off := v(0, 0, 0)
			if q > 0:
				var qa := TAU * q / float(nb - 1) + rng.randf_range(-0.3, 0.3)
				var qr := cr * rng.randf_range(0.45, 0.7)
				off = v(cos(qa) * qr, rng.randf_range(-cr * 0.3, cr * 0.15), sin(qa) * qr)
			var sc := cr * (rng.randf_range(0.85, 1.1) if q == 0 else rng.randf_range(0.6, 0.9))
			var flat := 0.45 if tall else 0.7
			inst("leaf%d" % (q % 4), blob_mesh(q % 4, 1, 0.45), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(v(sc * 1.6, sc * flat, sc * 1.6)), top + off),
				col.lerp(pick(_canopy_colors()), 0.3), leaves)
		trees += 1
	# Palmen langs de kust
	var palms := 0
	tries = 0
	while palms < 260 and tries < 8000:
		tries += 1
		var x := rng.randf_range(TX0 + 30, TX1 - 30)
		var z := rng.randf_range(TZ0 + 30, TZ1 - 30)
		var h := gy(x, z)
		if h < 1.6 or h > 14.0 or not _free_spot(x, z, maxf(h, 3.0)):
			continue
		if Vector2(x, z).distance_to(Vector2(start_pos.x, start_pos.z)) < 12.0 or absf(x - start_pos.x) < 4.0 and z > start_pos.z - 45.0:
			continue
		var ph := rng.randf_range(9.0, 16.0)
		var vi := rng.randi() % 3
		var bend: float = [0.35, -0.25, 0.15][vi]
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		var sc := v(0.75, ph, 0.75)
		inst("palmt%d" % vi, palm_trunks[vi], Transform3D(b.scaled(sc), v(x, h - 0.2, z)), Color(0.6, 0.52, 0.4, 0.2), bark)
		var top := v(x, h - 0.2, z) + b * v(bend * 0.75, ph, 0)
		var cs := rng.randf_range(4.0, 5.5)
		inst("palmc%d" % vi, palm_crown_mesh(vi), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(v(cs, cs, cs)), top),
			Color(0.75, 0.95, 0.65).lerp(Color(0.95, 0.95, 0.6), rng.randf() * 0.4), palm_m)
		for q in 3:
			inst("coco", blob_mesh(5, 0, 0.1), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.45), top + v(rng.randf_range(-0.4, 0.4), -0.3, rng.randf_range(-0.4, 0.4))),
				Color(0.4, 0.3, 0.15, 0.0), rock_m, true, small_vis)
		var csh := CylinderShape3D.new()
		csh.radius = 0.35 * s
		csh.height = ph * s
		add_shape(csh, Transform3D(Basis.IDENTITY, (v(x, h, z) + b * v(bend * 0.3, ph * 0.5, 0)) * s))
		palms += 1
	# Varens, grote bladeren, struiken, gras, bloemen, stenen (zonder botsing)
	for k in 5200:
		var x := rng.randf_range(TX0 + 40, TX1 - 40)
		var z := rng.randf_range(TZ0 + 40, TZ1 - 40)
		var h := gy(x, z)
		if h < 3.0 or h > 135.0:
			continue
		var pw := _pad_weight(x, z)
		if float(pw[0]) > 0.55 and pw[1] != "forest":
			continue
		if _road_dist(x, z) < 3.0 or _river_dist(x, z).x < 5.0 or not _free_spot(x, z, h) and float(pw[0]) < 0.25:
			continue
		var r := rng.randf()
		var yb := Basis(Vector3.UP, rng.randf() * TAU)
		# Op een helling dieper zetten, anders zweeft de onderkant
		var sink := tan(acos(clampf(1.0 - gslope(x, z), 0.3, 1.0))) * 0.5
		if r < 0.33:
			var sc := rng.randf_range(1.4, 3.2)
			inst("fern%d" % (k % 4), fern_mesh(k % 4), Transform3D(yb.scaled(Vector3.ONE * sc), v(x, h - 0.1 - sink * sc, z)),
				Color(0.55, 0.85, 0.4).lerp(Color(0.4, 0.7, 0.3), rng.randf()), fern_m, false, shrub_vis)
		elif r < 0.5:
			var sc := rng.randf_range(2.0, 4.0)
			inst("big%d" % (k % 3), bigleaf_mesh(k % 3), Transform3D(yb.scaled(Vector3.ONE * sc), v(x, h - 0.1 - sink * sc, z)),
				Color(0.5, 0.85, 0.4).lerp(Color(0.35, 0.6, 0.3), rng.randf()), fern_m, false, shrub_vis)
		elif r < 0.72:
			var sc := rng.randf_range(1.2, 3.0)
			inst("bush%d" % (k % 4), blob_mesh(k % 4, 1, 0.5), Transform3D(yb.scaled(v(sc * 1.3, sc * 0.8, sc * 1.3)), v(x, h + sc * 0.2 - sink * sc, z)),
				pick(_canopy_colors()), leaves, true, shrub_vis)
		elif r < 0.9:
			var sc := rng.randf_range(0.6, 1.3)
			for q in 3:
				inst("grass%d" % (q % 3), grass_mesh(q % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(v(sc, sc * rng.randf_range(0.8, 1.4), sc)),
					v(x + rng.randf_range(-1.5, 1.5), h - 0.05 - sink * sc, z + rng.randf_range(-1.5, 1.5))), Color(0.7, 0.9, 0.5).lerp(Color(0.85, 0.85, 0.5), rng.randf() * 0.5), grass_m, false, small_vis)
		elif r < 0.95:
			var fc: Color = pick([Color(1.0, 0.25, 0.3), Color(1.0, 0.75, 0.15), Color(0.95, 0.4, 0.85), Color(1.0, 0.98, 0.92), Color(1.0, 0.5, 0.15)])
			for q in 4:
				inst("flower", blob_mesh(6, 0, 0.25), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.25, 0.45)),
					v(x + rng.randf_range(-1.2, 1.2), h + 0.35, z + rng.randf_range(-1.2, 1.2))), fc, leaves, false, small_vis)
		else:
			var sc := rng.randf_range(1.0, 4.5)
			inst("rock%d" % (k % 3), blob_mesh(10 + k % 3, 1, 0.4, -0.3), Transform3D(yb.scaled(v(sc, sc * 0.7, sc)), v(x, h - sc * 0.1, z)),
				Color(0.45, 0.43, 0.4, 0.5), rock_m, true, shrub_vis)
			if sc > 2.5:
				var ss := SphereShape3D.new()
				ss.radius = sc * 0.38 * s
				add_shape(ss, Transform3D(Basis.IDENTITY, v(x, h, z) * s))
	# Riet en grote stenen langs de rivier
	for k in 500:
		var seg := rng.randi_range(0, river.size() - 2)
		var a: Vector3 = river[seg]
		var b: Vector3 = river[seg + 1]
		var p := a.lerp(b, rng.randf())
		var dir := Vector2(b.x - a.x, b.z - a.z).normalized().orthogonal()
		var off := rng.randf_range(4.0, 8.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var x := p.x + dir.x * off
		var z := p.z + dir.y * off
		var h := gy(x, z)
		if rng.randf() < 0.75:
			inst("reed", grass_mesh(3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(v(1.2, rng.randf_range(2.0, 3.0), 1.2)), v(x, h - 0.1, z)),
				Color(0.6, 0.75, 0.35), grass_m, false, small_vis)
		else:
			var sc := rng.randf_range(1.0, 3.0)
			inst("rrock%d" % (k % 3), blob_mesh(10 + k % 3, 1, 0.35, -0.3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(v(sc, sc * 0.6, sc)), v(x, h - 0.2, z)),
				Color(0.38, 0.37, 0.35, 0.6), rock_m, true, shrub_vis)
	# Losse reuzenbomen verspreid over het eiland
	for p2: Vector2 in [Vector2(80, -120), Vector2(-150, -180), Vector2(60, -300), Vector2(-60, -430), Vector2(210, -300), Vector2(-240, -380)]:
		var h := gy(p2.x, p2.y)
		if h > 3.0:
			giant_tree(v(p2.x, h, p2.y), rng.randf_range(48, 64), 0.9, 0.9)


func _clouds_and_horizon() -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(1, 1, 1)
	cm.roughness = 1.0
	cm.emission_enabled = true
	cm.emission = Color(0.55, 0.58, 0.62)
	cm.emission_energy_multiplier = 0.6
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(200.0, 700.0)
		var c := v(cos(a) * r, rng.randf_range(190, 250), CZ + sin(a) * r)
		var sc := rng.randf_range(25, 55)
		for q in rng.randi_range(4, 7):
			inst("cloud%d" % (q % 3), blob_mesh(20 + q % 3, 1, 0.3), Transform3D(Basis.IDENTITY.scaled(v(sc, sc * 0.45, sc * 0.8) * rng.randf_range(0.6, 1.1)),
				c + v(rng.randf_range(-sc, sc), rng.randf_range(-4, 6), rng.randf_range(-sc * 0.6, sc * 0.6))), Color(1, 1, 1), cm, false)
	# Verre eilanden aan de horizon
	for k in 6:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(1100.0, 1350.0)
		var p := v(cos(a) * r, -4.0, CZ + sin(a) * r)
		part(L, "cone", p + v(0, 30, 0), v(rng.randf_range(180, 320), rng.randf_range(50, 120), 0), mat(Color(0.25, 0.35, 0.3), 1.0), Vector3.ZERO, false)


func _island_birds() -> void:
	var specs := [
		{kind = "gull", center = v(40, 0, 20), radius = Vector2(90, 30), height = Vector2(10, 22), speed = 6.0, count = 12, size = 0.8},
		{kind = "gull", center = v(150, 0, 10), radius = Vector2(40, 30), height = Vector2(16, 26), speed = 5.5, count = 8, size = 0.8},
		{kind = "parrot", center = v(-52, 0, -190), radius = Vector2(50, 50), height = Vector2(30, 45), speed = 8.0, count = 16, size = 0.8},
		{kind = "parrot", center = v(60, 0, -280), radius = Vector2(60, 40), height = Vector2(30, 42), speed = 8.0, count = 12, size = 0.8},
		{kind = "swallow", center = v(150, 0, -205), radius = Vector2(30, 30), height = Vector2(4, 9), speed = 11.0, count = 12, size = 0.6},
		{kind = "eagle", center = v(-10, 0, -560), radius = Vector2(90, 80), height = Vector2(190, 215), speed = 6.0, count = 3, size = 1.2},
		{kind = "eagle", center = v(0, 0, -300), radius = Vector2(120, 140), height = Vector2(110, 130), speed = 6.5, count = 2, size = 1.2},
		{kind = "starling", center = v(-180, 0, -300), radius = Vector2(50, 50), height = Vector2(24, 34), speed = 8.0, count = 22, size = 0.6},
		{kind = "dove", center = v(14, 0, -352), radius = Vector2(25, 25), height = Vector2(16, 24), speed = 6.0, count = 10, size = 0.6},
		{kind = "flamingo", center = v(-60, 0, -10), radius = Vector2(30, 20), height = Vector2(8, 14), speed = 5.0, count = 9, size = 0.9},
	]
	for sp in specs:
		var f := BirdFlock.new()
		f.kind = sp.kind
		var c: Vector3 = sp.center
		var gh := maxf(gy(c.x, c.z), 0.0)
		f.center = v(c.x, gh, c.z) * s
		f.radius = sp.radius * s
		f.height = (sp.height as Vector2) * s
		f.speed = sp.speed * s
		f.count = sp.count
		f.bird_size = float(sp.size) * s
		L.add_child(f)
		flocks.append(f)


# =================================================================== race

func _race_course() -> void:
	# Rondje over het zuidelijke deel: strand → vliegtuigwrak → rivier → reuzenwoud → lab → woonkamp → strand
	var pts := [
		Vector2(0, -10), Vector2(-40, -40), Vector2(-100, -70), Vector2(-128, -84), Vector2(-110, -130),
		Vector2(-92, -175), Vector2(-60, -175), Vector2(-40, -205), Vector2(-10, -250), Vector2(14, -300),
		Vector2(40, -330), Vector2(90, -300), Vector2(130, -245), Vector2(150, -205), Vector2(120, -150),
		Vector2(70, -110), Vector2(30, -60), Vector2(5, -20),
	]
	var heights := [4.0, 6.0, 8.0, 5.0, 9.0, 12.0, 20.0, 14.0, 8.0, 7.0, 9.0, 10.0, 7.0, 6.0, 8.0, 10.0, 7.0, 4.0]
	for k in pts.size():
		var p: Vector2 = pts[k]
		var nx: Vector2 = pts[(k + 1) % pts.size()]
		var pv: Vector2 = pts[(k - 1 + pts.size()) % pts.size()]
		var d := (nx - pv).normalized()
		var yaw := rad_to_deg(atan2(-d.x, -d.y))
		var y := gy(p.x, p.y) + float(heights[k])
		L.add_race_gate(v(p.x, y, p.y) * s, yaw, Vector2(5.0, 4.0) * s)


# =================================================================== opruimen

## Lege hulp-nodes (alles is samengevoegd) weghalen.
func _prune(n: Node) -> void:
	for ch in n.get_children():
		_prune(ch)
		if ch.has_meta("static") and ch.get_child_count() == 0:
			ch.queue_free()
