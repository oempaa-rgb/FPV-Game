class_name SickObstacles
extends RefCounted
## Bibliotheek met gekke obstakels. Elk obstakel is een functie `_o_<naam>(z)`.
##
## Alle maten in deze file zijn in "whoop-meters": ze worden met de levelschaal (s)
## vermenigvuldigd, dus hetzelfde obstakel werkt in de woonkamer én in de groeve.
## Coördinaten: x = links/rechts (0 = midden), y = hoogte (0 = vloer), z = langs de route.
## W en H zijn breedte en hoogte van het huidige segment (ook in whoop-meters).
##
## Gaps met `trip = true` zetten na het doorvliegen het beeld op tilt (en geven 2× punten).

const PSY_SHADER := preload("res://shaders/psychedelic.gdshader")
const DOT_SHADER := preload("res://shaders/firefly.gdshader")
const MOVER := preload("res://scripts/level/mover.gd")
const SKIN_SHADER := preload("res://shaders/theme_skin.gdshader")

const KINDS: Array[String] = [
	"car_wreck", "car_pileup", "burning_car", "traffic_jam", "bus_lane", "giant_legs", "frog_mouth",
	"glitter_falls", "shroom_forest", "eye_ring", "disco_ball", "lava_lamps", "rainbow_road", "teeth_gate",
	"donut", "rubber_duck", "spin_cycle", "pinball", "crusher", "pendulums", "laser_grid", "ufo", "skull",
	"snake", "jellyfish", "tv_wall", "slot_machine", "tire_fire", "cart_pile", "palm_slalom", "vinyl",
	"peace_hand", "cactus", "pizza", "ferris_wheel", "hamster_wheel", "smiley_wall", "kaleidoscope",
	"bubbles", "sandworm", "keyhole", "hourglass", "pinata", "boombox", "chess", "dominoes", "guillotine",
	"spinning_tops", "bowling", "clockwork", "cone_zone", "graffiti_arches", "monster_tires", "wormhole",
	"black_hole", "cat_walk", "rave_forest", "stalactites", "kraken", "elevator_doors",
]

const BLUE := Color(0.25, 0.55, 1.0)
const ORANGE := Color(1.0, 0.45, 0.12)
const YELLOW := Color(1.0, 0.85, 0.2)
const PINK := Color(1.0, 0.3, 0.75)
const PURPLE := Color(0.6, 0.25, 1.0)
const GREEN := Color(0.3, 1.0, 0.4)
const RED := Color(1.0, 0.15, 0.15)
const WHITE := Color(0.92, 0.92, 0.95)
const BLACK := Color(0.05, 0.05, 0.06)
const SKIN := Color(0.86, 0.68, 0.58)
const FROG := Color(0.25, 0.7, 0.3)
const RUST := Color(0.42, 0.22, 0.12)
const CAR_COLORS := [Color("b0302a"), Color("2a5db0"), Color("d9a520"), Color("3a3a3a"), Color("d8d8d8"), Color("2f7a4a")]

var L: Level
var s: float = 1.0
var W: float = 5.0
var H: float = 3.2
var rng: RandomNumberGenerator
var _mats: Dictionary = {}
## Thema van de race (stijl van ThemeDress, bv. "warehouse"). Leeg = psychedelisch zoals altijd.
## Met een thema krijgen psychedelische oppervlakken en ballen een passend uiterlijk.
var skin := ""


func _init(level: Level) -> void:
	L = level
	rng = level.rng


## Bouw obstakel `kind` gecentreerd op level-z `z`.
func build(kind: String, z: float) -> void:
	s = L.s
	W = L.width / s
	H = L.height / s
	call("_o_" + kind, z / s)


# =================================================================== helpers

func mat(c: Color, rough: float = 0.7) -> StandardMaterial3D:
	var key := "m%s%.2f" % [c.to_html(), rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


func neon(c: Color, e: float = 1.5) -> StandardMaterial3D:
	var key := "n%s%.2f" % [c.to_html(), e]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = e * 0.55
		_mats[key] = m
	return _mats[key]


func glass(c: Color, a: float = 0.3) -> StandardMaterial3D:
	var key := "g%s%.2f" % [c.to_html(), a]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, a)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


func chrome() -> StandardMaterial3D:
	if not _mats.has("chrome"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.8, 0.85)
		m.metallic = 1.0
		m.roughness = 0.15
		_mats["chrome"] = m
	return _mats["chrome"]


func psy(scale: float = 1.0, speed: float = 1.0) -> ShaderMaterial:
	if skin != "":
		return skin_mat()
	var key := "p%.2f%.2f" % [scale, speed]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = PSY_SHADER
		m.set_shader_parameter("swirl_scale", scale / s)
		m.set_shader_parameter("speed", speed)
		_mats[key] = m
	return _mats[key]


## Thema-materiaal (zie shaders/theme_skin.gdshader). `which` kiest een variant; leeg = het
## standaard oppervlak van dit thema. Elk materiaal krijgt meta "ball" met wat een bal wordt.
func skin_mat(which: String = "") -> ShaderMaterial:
	var w := which
	if w == "":
		w = {"home": "toy", "garage": "hazard", "gym": "mat", "warehouse": "cardboard", "parking": "hazard",
			"skatepark": "graffiti", "bando": "rust", "quarry": "rock"}.get(skin, "toy")
	var key := ("skin_" if which != "" else "skindef_") + w + ("%d" % rng.randi_range(0, 3) if w == "toy" else "")
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SKIN_SHADER
		var spec: Array = {
			"football": [0, Color(0.95, 0.95, 0.93), BLACK],
			"basketball": [1, Color(0.95, 0.45, 0.12), Color(0.08, 0.05, 0.04)],
			"hazard": [2, Color(1.0, 0.78, 0.1), Color(0.06, 0.06, 0.07)],
			"rust": [3, Color(0.5, 0.24, 0.1), Color(0.3, 0.28, 0.27)],
			"rock": [4, Color(0.45, 0.4, 0.36), Color(0.62, 0.56, 0.48)],
			"cardboard": [5, Color(0.66, 0.5, 0.32), Color(0.5, 0.36, 0.2)],
			"mat": [6, Color(0.15, 0.35, 0.75), BLACK],
			"graffiti": [7, Color.WHITE, Color(0.45, 0.45, 0.47)],
			"toy": [6, [Color(0.9, 0.15, 0.15), Color(0.15, 0.4, 0.95), Color(1.0, 0.8, 0.1), Color(0.2, 0.75, 0.3)][int(key.right(1)) if w == "toy" else 0], BLACK],
		}.get(w, [6, WHITE, BLACK])
		m.set_shader_parameter("mode", int(spec[0]))
		m.set_shader_parameter("col_a", spec[1])
		m.set_shader_parameter("col_b", spec[2])
		m.set_shader_parameter("scale", s)
		var ball: String = {"home": "football", "gym": pick(["basketball", "football"]), "garage": "tire",
			"warehouse": "crate", "parking": "tire", "skatepark": "wheel", "bando": "barrel", "quarry": "boulder"}.get(skin, "")
		# Alleen het standaard-oppervlak maakt van bollen thema-ballen (anders eindeloze lus)
		m.set_meta("ball", ball if which == "" else "")
		_mats[key] = m
	return _mats[key]


func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


func pick(arr: Array) -> Variant:
	return arr[rng.randi_range(0, arr.size() - 1)]


## Groep (in whoop-coördinaten). Met `anim` beweegt hij; `physics` = botsbaar.
func grp(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, anim: Dictionary = {}, physics: bool = true) -> Node3D:
	var n: Node3D
	if anim.is_empty():
		n = Node3D.new()
	else:
		n = AnimatableBody3D.new() if physics else Node3D.new()
		n.set_script(MOVER)
		for k in anim:
			var val: Variant = anim[k]
			if k == "amount" and anim.get("mode", "") in ["bob", "slam"]:
				val = float(val) * s
			n.set(k, val)
	n.transform = Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos * s)
	L.add_child(n)
	return n


## Eén onderdeel. kind: box, cyl, sphere, hemi, cone, torus. Maten in whoop-meters.
## box: size = afmetingen. cyl/cone: x = diameter, y = hoogte. sphere/hemi: x = diameter, y = hoogte.
## torus: x = buitendiameter, z = dikte van de ring (ring ligt plat, as = Y).
func part(parent: Node3D, kind: String, pos: Vector3, size: Vector3, m: Material,
		rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, phys: PhysicsMaterial = null) -> MeshInstance3D:
	# Thema: een psychedelische bol wordt een voetbal, krat, ton, band, steen ...
	if kind == "sphere" and m.has_meta("ball") and String(m.get_meta("ball")) != "":
		return _skin_ball(parent, String(m.get_meta("ball")), pos, size, rot_deg, collide, phys)
	var mesh: Mesh
	var sz := size * s
	match kind:
		"box":
			var bm := BoxMesh.new()
			bm.size = sz
			mesh = bm
		"cyl", "cone":
			var cm := CylinderMesh.new()
			cm.bottom_radius = sz.x * 0.5
			cm.top_radius = 0.0 if kind == "cone" else sz.x * 0.5
			cm.height = sz.y
			cm.radial_segments = 14
			cm.rings = 1
			mesh = cm
		"sphere", "hemi":
			var sm := SphereMesh.new()
			sm.radius = sz.x * 0.5
			sm.height = sz.y if kind == "sphere" else sz.y * 0.5
			sm.is_hemisphere = kind == "hemi"
			sm.radial_segments = 16
			sm.rings = 8
			mesh = sm
		"torus":
			var tm := TorusMesh.new()
			tm.outer_radius = sz.x * 0.5
			tm.inner_radius = maxf(sz.x * 0.5 - sz.z, 0.001)
			tm.rings = 24
			tm.ring_segments = 8
			mesh = tm
	(mesh as PrimitiveMesh).material = m
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var xf := Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos * s)
	if m is ShaderMaterial or (m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mi.transform = xf
		parent.add_child(mi)
		return mi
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
			shape = mesh.create_trimesh_shape()
		_:
			shape = mesh.create_convex_shape()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	if parent is CollisionObject3D:
		cs.transform = xf
		mi.transform = xf
		parent.add_child(cs)
		parent.add_child(mi)
	else:
		var body := StaticBody3D.new()
		body.transform = xf
		if phys != null:
			body.physics_material_override = phys
		body.add_child(cs)
		body.add_child(mi)
		parent.add_child(body)
	return mi


## Een "bal" in de stijl van het thema, ongeveer even groot als de bol die hij vervangt.
func _skin_ball(parent: Node3D, ball: String, pos: Vector3, size: Vector3, rot_deg: Vector3, collide: bool, phys: PhysicsMaterial) -> MeshInstance3D:
	var d := size.x
	match ball:
		"football", "basketball":
			var mi := part(parent, "sphere", pos, v(d, d, 0), skin_mat(ball), rot_deg, collide, phys)
			return mi
		"crate":
			var c := d * 0.85
			var mi := part(parent, "box", pos, v(c, c, c), skin_mat("cardboard"), rot_deg + v(0, rng.randf_range(-15, 15), 0), collide, phys)
			return mi
		"barrel":
			var mi := part(parent, "cyl", pos, v(d * 0.75, d, 0), skin_mat("rust"), rot_deg, collide, phys)
			for k in 2:
				part(parent, "torus", pos + v(0, (k - 0.5) * d * 0.5, 0), v(d * 0.78, 0, d * 0.05), mat(Color(0.2, 0.12, 0.08), 0.6), rot_deg, false)
			return mi
		"tire":
			var mi := part(parent, "torus", pos, v(d, 0, d * 0.32), mat(Color(0.07, 0.07, 0.07), 0.9), rot_deg + v(90, 0, 0), collide, phys)
			part(parent, "cyl", pos, v(d * 0.42, d * 0.25, 0), chrome(), rot_deg + v(90, 0, 0), false)
			return mi
		"wheel":
			# Gigantisch skateboardwieltje: urethaan met een kogellager in het midden
			var mi := part(parent, "cyl", pos, v(d, d * 0.6, 0), mat(pick([Color(0.95, 0.9, 0.7), Color(1.0, 0.4, 0.5), Color(0.4, 0.85, 1.0)]), 0.4), rot_deg + v(0, 0, 90), collide, phys)
			part(parent, "cyl", pos, v(d * 0.35, d * 0.62, 0), chrome(), rot_deg + v(0, 0, 90), false)
			return mi
		"boulder":
			var sm := SphereMesh.new()
			sm.radius = d * 0.5 * s
			sm.height = d * 0.85 * s
			sm.radial_segments = 7
			sm.rings = 4
			sm.material = skin_mat("rock")
			var mi := MeshInstance3D.new()
			mi.mesh = sm
			var xf := Transform3D(Basis.from_euler(rot_deg * (PI / 180.0) + Vector3(rng.randf(), rng.randf(), rng.randf())), pos * s)
			mi.transform = xf
			if not collide:
				parent.add_child(mi)
				return mi
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = d * 0.45 * s
			cs.shape = sp
			cs.transform = xf
			if parent is CollisionObject3D:
				parent.add_child(cs)
				parent.add_child(mi)
			else:
				var body := StaticBody3D.new()
				body.add_child(cs)
				body.add_child(mi)
				parent.add_child(body)
			return mi
	var sk := skin
	skin = ""
	var r := part(parent, "sphere", pos, size, psy(), rot_deg, collide, phys)
	skin = sk
	return r


func gap(gap_name: String, pts: int, pos: Vector3, size: Vector3, trip: bool = false) -> void:
	L._gap(gap_name, pts, pos * s, size * s)
	if trip:
		L.trip_gaps[gap_name] = true


func light(pos: Vector3, c: Color, energy: float = 2.0, rng_m: float = 3.0) -> void:
	var l := OmniLight3D.new()
	l.position = pos * s
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_m * s
	L.add_child(l)


## Deeltjes (vuur, glitter, rook…) met gloeiende stipjes.
func particles(pos: Vector3, extents: Vector3, amount: int, lifetime: float, gravity: Vector3,
		vel: Vector2, colors: Array, dot_size: float = 0.03, spread: float = 30.0, dir: Vector3 = Vector3.UP) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.position = pos * s
	p.visibility_aabb = AABB(-extents * s * 3.0 - Vector3.ONE * s * 3.0, extents * s * 6.0 + Vector3.ONE * s * 6.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents * s
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = vel.x * s
	pm.initial_velocity_max = vel.y * s
	pm.gravity = gravity * s
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offs.append(float(i) / colors.size())
		cols.append(colors[i])
	g.offsets = offs
	g.colors = cols
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * dot_size * s
	var sm := ShaderMaterial.new()
	sm.shader = DOT_SHADER
	q.material = sm
	p.draw_pass_1 = q
	L.add_child(p)


func fire(pos: Vector3, size: float = 1.0) -> void:
	particles(pos, v(0.3, 0.05, 0.3) * size, 160, 1.0, v(0, 1.2, 0) * size, Vector2(0.4, 1.0) * size,
		[ORANGE, ORANGE, YELLOW, RED], 0.05 * size, 20.0)
	light(pos + v(0, 0.4 * size, 0), ORANGE, 2.5, 3.0 * size)


## Wand over de hele gang met een rechthoekig gat. Geeft het midden van het gat terug.
func wall_hole(z: float, hole_c: Vector2, hole_size: Vector2, m: Material, t: float = 0.15) -> void:
	var x0 := hole_c.x - hole_size.x * 0.5
	var x1 := hole_c.x + hole_size.x * 0.5
	var y0 := hole_c.y - hole_size.y * 0.5
	var y1 := hole_c.y + hole_size.y * 0.5
	var lw := x0 + W * 0.5
	var rw := W * 0.5 - x1
	if lw > 0.01:
		part(L, "box", v(-W * 0.5 + lw * 0.5, H * 0.5, z), v(lw, H, t), m)
	if rw > 0.01:
		part(L, "box", v(x1 + rw * 0.5, H * 0.5, z), v(rw, H, t), m)
	if y0 > 0.01:
		part(L, "box", v(hole_c.x, y0 * 0.5, z), v(hole_size.x, y0, t), m)
	if H - y1 > 0.01:
		part(L, "box", v(hole_c.x, (y1 + H) * 0.5, z), v(hole_size.x, H - y1, t), m)


## Auto met een holle cabine (je kunt door de ramen vliegen).
## Geeft het midden van de cabine terug (in whoop-coördinaten).
## Gedetailleerde (wrak)auto. Lengte langs lokale z (voorkant = -z), breedte x.
## De cabine is hol: je vliegt er dwars doorheen door de zijramen.
## Geeft het midden van de cabine terug (whoop-meters, wereld).
## debris = losse rommel op de grond (wiel, olie, glas); uit voor auto's die niet op de vloer staan.
func car(pos: Vector3, rot_deg: Vector3, col: Color, burnt: bool = false, debris: bool = true) -> Vector3:
	var g := grp(pos, rot_deg)
	var B := Basis.from_euler(rot_deg * (PI / 180.0))
	var to_w := func(lp: Vector3) -> Vector3: return pos + B * lp
	var paint := col.darkened(0.45) if burnt else col
	var body := mat(paint, 0.35 if not burnt else 0.8)
	var body2 := mat(paint.darkened(0.15), 0.5)
	var dark := mat(BLACK)
	var trim := mat(Color(0.1, 0.1, 0.12), 0.4)
	var rust := mat(RUST, 1.0)
	var soot := mat(Color(0.03, 0.03, 0.03), 1.0)
	var chr := chrome()
	var win := glass(Color(0.5, 0.7, 0.9), 0.25)
	var crack := neon(Color(0.75, 0.85, 1.0), 0.35)
	var head_on := neon(Color(1.0, 0.95, 0.75), 3.0)
	var tail_on := neon(RED, 2.5)
	var dead := mat(Color(0.15, 0.15, 0.17), 0.2)
	var crumple := func(amount: float) -> Vector3:
		if not burnt:
			return Vector3.ZERO
		return v(rng.randf_range(-amount, amount), rng.randf_range(-amount, amount), rng.randf_range(-amount, amount))

	# --- Onderkant / carrosserie ---
	part(g, "box", v(0, 0.3, 0.0), v(1.0, 0.26, 2.12), body)
	part(g, "box", v(0, 0.16, 0), v(0.9, 0.06, 1.9), dark, Vector3.ZERO, false)  # bodemplaat
	# Dorpels
	for sx in [-1, 1]:
		part(g, "box", v(sx * 0.49, 0.19, 0.05), v(0.04, 0.06, 1.2), trim, Vector3.ZERO, false)
	# Spatborden / wielkasten (uitstulpend)
	for wx in [-1, 1]:
		for wz in [-0.72, 0.72]:
			part(g, "box", v(wx * 0.5, 0.42, wz), v(0.06, 0.06, 0.56), body2, crumple.call(8.0), false)
			part(g, "box", v(wx * 0.5, 0.29, wz), v(0.07, 0.22, 0.48), dark, Vector3.ZERO, false)

	# --- Motorkap (bij wrak opgevouwen tot een knik) ---
	if burnt:
		part(g, "box", v(0, 0.5, -0.97), v(0.96, 0.05, 0.34), body, v(16 + rng.randf_range(-4, 6), 0, rng.randf_range(-5, 5)))
		part(g, "box", v(0, 0.52, -0.64), v(0.96, 0.05, 0.36), body, v(-12 + rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
		part(g, "box", v(0, 0.45, -0.8), v(0.7, 0.1, 0.5), soot, Vector3.ZERO, false)  # zwartgeblakerd motorblok
	else:
		part(g, "box", v(0, 0.46, -0.79), v(0.96, 0.05, 0.64), body, v(-3, 0, 0))
		part(g, "box", v(0, 0.49, -0.79), v(0.02, 0.01, 0.6), body2, v(-3, 0, 0), false)  # vouw in de kap
	# Kofferbak + spoilertje
	part(g, "box", v(0, 0.47, 0.84), v(0.96, 0.08, 0.5), body, crumple.call(5.0))
	part(g, "box", v(0, 0.53, 1.06), v(0.9, 0.03, 0.08), trim, v(10, 0, 0), false)
	# Taille van de cabine
	part(g, "box", v(0, 0.47, 0.05), v(1.0, 0.08, 1.12), body)

	# --- Stijlen, dak en ramen (cabine blijft hol) ---
	for sx in [-1, 1]:
		part(g, "box", v(sx * 0.45, 0.76, -0.5), v(0.06, 0.5, 0.06), body, v(28, 0, 0) + crumple.call(4.0))  # A-stijl
		part(g, "box", v(sx * 0.45, 0.76, 0.62), v(0.06, 0.5, 0.06), body, v(-26, 0, 0) + crumple.call(4.0))  # C-stijl
	var roof_rot := v(rng.randf_range(-3, 3), 0, rng.randf_range(-4, 4)) if burnt else Vector3.ZERO
	part(g, "box", v(0, 0.99, 0.06), v(0.92, 0.05, 0.86), body, roof_rot)
	part(g, "box", v(0, 1.0, 0.06), v(0.8, 0.02, 0.7), body2, roof_rot, false)
	if burnt:
		part(g, "sphere", v(rng.randf_range(-0.2, 0.2), 1.0, rng.randf_range(-0.1, 0.25)), v(0.4, 0.06, 0), soot, Vector3.ZERO, false)  # deuk
	for sx in [-1, 1]:
		part(g, "box", v(sx * 0.4, 1.03, 0.06), v(0.03, 0.03, 0.8), chr, roof_rot, false)  # dakrails
	# Voorruit (met barsten) en achterruit
	var ws := Node3D.new()
	ws.position = v(0, 0.76, -0.5) * s
	ws.rotation_degrees = Vector3(28, 0, 0)
	g.add_child(ws)
	part(ws, "box", Vector3.ZERO, v(0.84, 0.5, 0.012), win, Vector3.ZERO, false)
	if burnt:
		var cc := v(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.05, 0.12), -0.008)
		for i in 9:
			var ang := rng.randf_range(0, 180)
			var ln := rng.randf_range(0.12, 0.36)
			var off := Vector3(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)), 0) * ln * 0.5
			part(ws, "box", cc + off, v(ln, 0.006, 0.004), crack, v(0, 0, ang), false)
		part(ws, "torus", cc, v(0.12, 0, 0.008), crack, v(90, 0, 0), false)
	part(g, "box", v(0, 0.76, 0.62), v(0.84, 0.48, 0.012), win, v(-26, 0, 0), false)
	# Dashboard en stuur (geen botsing, zodat de doorgang vrij blijft)
	part(g, "box", v(0, 0.58, -0.5), v(0.86, 0.1, 0.18), trim, Vector3.ZERO, false)
	part(g, "torus", v(-0.22, 0.68, -0.4), v(0.18, 0, 0.025), dark, v(60, 0, 0), false)
	for sx in [-0.22, 0.22]:
		part(g, "box", v(sx, 0.55, -0.05), v(0.32, 0.06, 0.3), mat(Color(0.2, 0.08, 0.06)), Vector3.ZERO, false)
	part(g, "box", v(0, 0.55, 0.42), v(0.8, 0.06, 0.25), mat(Color(0.2, 0.08, 0.06)), Vector3.ZERO, false)

	# --- Deuren ---
	var open_side := 1 if rng.randf() < 0.5 else -1
	for sx in [-1, 1]:
		for dz in [-0.42, 0.1, 0.56]:
			if burnt and sx == open_side and dz == -0.42:
				continue
			part(g, "box", v(sx * 0.502, 0.32, dz), v(0.008, 0.26, 0.012), dark, Vector3.ZERO, false)
		for hz in [-0.25, 0.28]:
			part(g, "box", v(sx * 0.505, 0.4, hz), v(0.015, 0.025, 0.09), chr, Vector3.ZERO, false)
	if burnt:
		# Openhangende voordeur aan zijn scharnier
		var hinge := Node3D.new()
		hinge.position = v(open_side * 0.5, 0.0, -0.42) * s
		hinge.rotation_degrees = Vector3(0, -open_side * rng.randf_range(40, 70), rng.randf_range(-4, 4))
		g.add_child(hinge)
		part(hinge, "box", v(open_side * 0.03, 0.34, 0.26), v(0.05, 0.3, 0.5), body)
		part(hinge, "box", v(open_side * 0.01, 0.34, 0.26), v(0.02, 0.28, 0.46), trim, Vector3.ZERO, false)  # binnenpaneel
		part(hinge, "box", v(open_side * 0.03, 0.72, 0.5), v(0.03, 0.42, 0.03), body, v(-20, 0, 0), false)  # raamframe
		part(hinge, "box", v(open_side * 0.03, 0.88, 0.3), v(0.03, 0.03, 0.4), body, Vector3.ZERO, false)
	# Spiegels (eentje hangt eraf)
	for sx in [-1, 1]:
		var droop := v(0, 0, sx * 70) if burnt and sx != open_side else Vector3.ZERO
		part(g, "box", v(sx * 0.56, 0.6, -0.5), v(0.1, 0.07, 0.04), body2, droop, false)
		part(g, "box", v(sx * 0.56, 0.6, -0.475), v(0.08, 0.05, 0.01), chr, droop, false)

	# --- Voorkant: grille, lampen, bumper, kenteken ---
	part(g, "box", v(0, 0.33, -1.075), v(0.52, 0.14, 0.03), dark, Vector3.ZERO, false)
	for i in 4:
		part(g, "box", v(0, 0.28 + i * 0.033, -1.09), v(0.5, 0.008, 0.01), chr, Vector3.ZERO, false)
	for hx in [-1, 1]:
		var broken: bool = burnt and hx == open_side
		part(g, "box", v(hx * 0.36, 0.38, -1.075), v(0.2, 0.09, 0.03), dead if broken else head_on, crumple.call(10.0), false)
		part(g, "box", v(hx * 0.36, 0.3, -1.08), v(0.12, 0.03, 0.02), neon(ORANGE, 1.5) if not broken else dead, Vector3.ZERO, false)
	var fb_rot := v(0, rng.randf_range(-8, 8), open_side * rng.randf_range(12, 22)) if burnt else Vector3.ZERO
	var fb_pos := v(open_side * 0.04, 0.2 - (0.06 if burnt else 0.0), -1.13)
	part(g, "box", fb_pos, v(1.04, 0.11, 0.08), trim, fb_rot)
	part(g, "box", fb_pos + v(0, 0, -0.045), v(0.26, 0.07, 0.01), mat(WHITE, 0.4), fb_rot, false)
	part(g, "box", fb_pos + v(0, 0, -0.05), v(0.2, 0.025, 0.005), dark, fb_rot, false)
	# --- Achterkant ---
	for tx in [-1, 1]:
		var broken: bool = burnt and tx != open_side
		part(g, "box", v(tx * 0.36, 0.4, 1.075), v(0.22, 0.08, 0.03), dead if broken else tail_on, Vector3.ZERO, false)
	part(g, "box", v(0, 0.22, 1.12), v(1.04, 0.11, 0.08), trim, crumple.call(5.0))
	part(g, "box", v(0, 0.36, 1.08), v(0.26, 0.07, 0.01), mat(Color(1.0, 0.8, 0.15), 0.4), Vector3.ZERO, false)
	part(g, "box", v(0, 0.36, 1.087), v(0.2, 0.025, 0.005), dark, Vector3.ZERO, false)
	part(g, "cyl", v(0.3, 0.15, 1.14), v(0.06, 0.12, 0), chr, v(90, 0, 0), false)  # uitlaat

	# --- Wielen: band, chromen velg met spaken, naaf ---
	var wheel_spots := []
	for wx in [-1, 1]:
		for wz in [-0.72, 0.72]:
			wheel_spots.append(v(wx * 0.48, 0.19, wz))
	var lost := rng.randi_range(0, 3) if burnt and debris else -1
	for i in wheel_spots.size():
		var wp: Vector3 = wheel_spots[i]
		if i == lost:
			part(g, "cyl", wp + v(0, 0.05, 0), v(0.1, 0.06, 0), dark, v(0, 0, 90), false)  # kale as
			continue
		var tilt := v(rng.randf_range(-6, 6), 0, 90 + rng.randf_range(-8, 8)) if burnt else v(0, 0, 90)
		_wheel(g, wp, tilt, dark, chr, signf(wp.x))
	if lost >= 0:
		var lx: float = (-1.0 if lost < 2 else 1.0) * rng.randf_range(0.8, 1.05)
		_wheel(g, v(lx, 0.07, rng.randf_range(-0.9, 0.9)), v(rng.randf_range(-10, 10), rng.randf_range(0, 90), rng.randf_range(-8, 8)), dark, chr, 1.0)

	# --- Schade: roest, roet, rook, vonken, olie, glas ---
	if burnt:
		for i in 7:
			var sx: float = 1.0 if rng.randf() < 0.5 else -1.0
			part(g, "box", v(sx * 0.505, rng.randf_range(0.22, 0.44), rng.randf_range(-1.0, 1.0)),
				v(0.006, rng.randf_range(0.05, 0.14), rng.randf_range(0.08, 0.3)), rust if i % 2 == 0 else soot, Vector3.ZERO, false)
		for i in 4:
			part(g, "box", v(rng.randf_range(-0.4, 0.4), 0.527, rng.randf_range(0.65, 1.0)),
				v(rng.randf_range(0.1, 0.25), 0.005, rng.randf_range(0.08, 0.2)), rust, Vector3.ZERO, false)
		var engine: Vector3 = to_w.call(v(0, 0.6, -0.8))
		particles(engine, v(0.2, 0.05, 0.2), 40, 3.0, v(0, 0.25, 0), Vector2(0.15, 0.35),
			[Color(0.12, 0.12, 0.15), Color(0.09, 0.09, 0.12), Color(0.16, 0.13, 0.13)], 0.08, 25.0)
		var spark_side := open_side * 0.36
		particles(to_w.call(v(spark_side, 0.38, -1.1)), v(0.03, 0.03, 0.03), 30, 0.5, v(0, -3.0, 0), Vector2(0.6, 1.4),
			[YELLOW, ORANGE, WHITE], 0.02, 60.0, (B * Vector3(0, 0.5, -1)).normalized())
		light(engine, ORANGE, 0.8, 1.6)
	if burnt and debris:
		var oil := StandardMaterial3D.new()
		oil.albedo_color = Color(0.01, 0.01, 0.015)
		oil.metallic = 0.9
		oil.roughness = 0.05
		var ow: Vector3 = to_w.call(v(rng.randf_range(-0.2, 0.2), 0, -0.6))
		part(L, "cyl", v(ow.x, 0.004, ow.z), v(rng.randf_range(1.0, 1.5), 0.006, 0), oil, Vector3.ZERO, false)
		part(L, "cyl", v(ow.x + 0.5, 0.004, ow.z + 0.3), v(0.5, 0.006, 0), oil, Vector3.ZERO, false)
		for i in 14:
			var sp: Vector3 = to_w.call(v(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.4, 0.2)))
			part(L, "box", v(sp.x, 0.008, sp.z), v(rng.randf_range(0.03, 0.08), 0.008, rng.randf_range(0.02, 0.06)),
				win, v(0, rng.randf_range(0, 180), 0), false)
	return pos + B * v(0, 0.77, 0.05)


func _wheel(parent: Node3D, p: Vector3, rot: Vector3, tire_m: Material, rim_m: Material, side: float) -> void:
	var w := Node3D.new()
	w.position = p * s
	w.rotation_degrees = rot
	parent.add_child(w)
	# lokale y = as van het wiel
	part(w, "cyl", Vector3.ZERO, v(0.38, 0.14, 0), tire_m)
	part(w, "torus", v(0, 0.0, 0), v(0.39, 0, 0.05), tire_m, Vector3.ZERO, false)
	var face := -side * 0.072
	part(w, "cyl", v(0, face, 0), v(0.24, 0.01, 0), rim_m, Vector3.ZERO, false)
	part(w, "cyl", v(0, face * 1.08, 0), v(0.07, 0.015, 0), mat(Color(0.2, 0.2, 0.22), 0.3), Vector3.ZERO, false)
	for k in 5:
		part(w, "box", v(0, face * 1.04, 0), v(0.025, 0.008, 0.22), rim_m, v(0, k * 36.0, 0), false)


func free_x(margin: float) -> float:
	return rng.randf_range(-W * 0.5 + margin, W * 0.5 - margin)


# =================================================================== obstakels
# Elk obstakel staat rond z (whoop-coördinaten). Segmentlengte = 10.

func _o_car_wreck(z: float) -> void:
	var c := car(v(free_x(1.3), 0, z), v(0, 90 + rng.randf_range(-20, 20), rng.randf_range(-12, 12)), pick(CAR_COLORS), true)
	gap("Windshield Wiper", 550, c, v(0.7, 0.35, 0.7))
	fire(v(c.x, 0.6, z + 0.8), 0.6)


func _o_car_pileup(z: float) -> void:
	var a := car(v(-W * 0.25, 0, z), v(0, 80, 0), pick(CAR_COLORS), true)
	var b := car(v(W * 0.25, 0, z + 0.5), v(0, 100, 0), pick(CAR_COLORS), true)
	var c := car(v(0, 1.05, z - 0.2), v(0, 95, 180), pick(CAR_COLORS), true, false)
	gap("Pile-Up", 500, a, v(0.6, 0.35, 0.6))
	gap("Pile-Up", 500, b, v(0.6, 0.35, 0.6))
	gap("Upside Down Cabin", 700, c + v(0, -0.15, 0), v(0.6, 0.3, 0.6))


func _o_burning_car(z: float) -> void:
	var x := free_x(1.3)
	car(v(x, 0, z), v(0, rng.randf_range(-15, 15), 0), pick(CAR_COLORS), true)
	fire(v(x, 0.6, z), 1.4)
	gap("Hot Seat", 450, v(x, 2.0, z), v(1.2, 0.6, 2.2))


func _o_traffic_jam(z: float) -> void:
	var n := maxi(3, int(W / 1.5))
	for i in n:
		var x := -W * 0.5 + (i + 0.5) * W / n
		car(v(x, 0, z + rng.randf_range(-0.6, 0.6)), v(0, rng.randf_range(-6, 6), 0), pick(CAR_COLORS))
		if i < n - 1:
			gap("Lane Split", 350, v(x + W / n * 0.5, 0.6, z), v(0.25, 1.0, 2.0))
	# Stoplicht
	var tx := W * 0.5 - 0.3
	part(L, "cyl", v(tx, H * 0.4, z - 1.5), v(0.08, H * 0.8, 0), mat(BLACK))
	for i in 3:
		part(L, "sphere", v(tx - 0.1, H * 0.8 - i * 0.2, z - 1.5), v(0.14, 0.14, 0), neon([RED, YELLOW, GREEN][i], 3.0 if i == 0 else 0.6), Vector3.ZERO, false)


func _o_bus_lane(z: float) -> void:
	# Bus op z'n zij, holle binnenkant: je vliegt er doorheen.
	var x := free_x(1.0)
	var bw := 1.4
	var bh := 1.2
	var bl := 5.0
	var body := mat(Color("d9a520"), 0.6)
	part(L, "box", v(x, 0.05, z), v(bw, 0.1, bl), body)
	part(L, "box", v(x, bh, z), v(bw, 0.1, bl), body)
	for side in [-1.0, 1.0]:
		# Zijkant met ramen: stukken tussen de ramen.
		for i in 6:
			part(L, "box", v(x + side * bw * 0.5, bh * 0.5, z - bl * 0.5 + (i + 0.5) * bl / 6.0), v(0.08, bh, 0.25), body)
		part(L, "box", v(x + side * bw * 0.5, bh * 0.15, z), v(0.08, bh * 0.3, bl), body)
	part(L, "box", v(x, bh * 0.5, z), v(bw * 0.9, 0.04, bl * 0.95), neon(BLUE, 0.8), Vector3.ZERO, false)
	light(v(x, bh * 0.7, z), BLUE, 1.5, 3.0)
	gap("Bus Lane", 650, v(x, bh * 0.55, z), v(bw * 0.8, bh * 0.7, bl * 0.8))


func _o_giant_legs(z: float) -> void:
	# Reusachtige etalagepop-benen op hakken. Vlieg ertussendoor.
	var spread := minf(W * 0.32, 1.6)
	var skin := mat(SKIN, 0.4)
	var top := H + 0.2
	for side in [-1.0, 1.0]:
		var x: float = side * spread
		part(L, "cyl", v(x * 0.9, top - (top * 0.45) * 0.5, z), v(0.75, top * 0.45, 0), skin, v(0, 0, side * 4))
		part(L, "sphere", v(x, top * 0.55, z), v(0.5, 0.5, 0), skin)
		part(L, "cyl", v(x, top * 0.55 * 0.5 + 0.2, z), v(0.5, top * 0.55 - 0.2, 0), skin)
		# Hak
		part(L, "box", v(x, 0.12, z - 0.25), v(0.42, 0.12, 0.7), neon(PINK, 1.2))
		part(L, "cyl", v(x, 0.12, z + 0.2), v(0.08, 0.24, 0), neon(PINK, 1.2))
	# Neon rokje boven
	part(L, "box", v(0, top - 0.15, z), v(spread * 2.0 + 1.2, 0.3, 1.2), psy(1.5), Vector3.ZERO, false)
	gap("Leg Day", 650, v(0, H * 0.4, z), v(spread * 1.4, H * 0.7, 0.6))


func _o_frog_mouth(z: float) -> void:
	# Kikkerkop met klappende kaak; vlieg via de bek erin en achterin weer uit.
	var fw := minf(W * 0.8, 3.2)
	var fh := minf(H * 0.75, 2.4)
	var fl := 3.0
	var green := mat(FROG, 0.5)
	var t := 0.15
	part(L, "box", v(0, 0.05, z), v(fw, 0.1, fl), green)  # onderkaak
	part(L, "box", v(-fw * 0.5, fh * 0.5, z), v(t, fh, fl), green)
	part(L, "box", v(fw * 0.5, fh * 0.5, z), v(t, fh, fl), green)
	# Achterkant is open: daar vlieg je er weer uit. Bovenkaak scharniert aan de achterkant.
	var jaw := grp(v(0, fh, z - fl * 0.5), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.35, "speed": 1.6})
	part(jaw, "box", v(0, 0, fl * 0.5), v(fw, t, fl), green)
	part(jaw, "box", v(0, -0.05, fl - 0.05), v(fw * 0.9, 0.1, 0.08), mat(Color(0.95, 0.4, 0.5)))
	for ex in [-fw * 0.3, fw * 0.3]:
		part(jaw, "sphere", v(ex, 0.35, fl * 0.75), v(0.7, 0.7, 0), mat(Color(0.95, 0.9, 0.3), 0.3))
		part(jaw, "sphere", v(ex, 0.4, fl * 0.75 + 0.3), v(0.3, 0.3, 0), mat(BLACK, 0.2), Vector3.ZERO, false)
	# Tong
	part(L, "box", v(0, 0.12, z + 0.3), v(fw * 0.35, 0.06, fl * 0.6), mat(Color(0.95, 0.35, 0.45)), Vector3.ZERO, false)
	light(v(0, fh * 0.5, z), PINK, 1.5, fl)
	# Achterwand vervangen door een ring zodat je eruit kunt: haal het midden weg met een gat.
	gap("Toad Lick", 800, v(0, fh * 0.4, z), v(fw * 0.8, fh * 0.6, fl * 0.7), true)


func _o_glitter_falls(z: float) -> void:
	particles(v(0, H - 0.1, z), v(W * 0.48, 0.05, 0.25), 900, 2.2, v(0, -2.5, 0), Vector2(0.1, 0.5),
		[YELLOW, PINK, BLUE, WHITE, YELLOW], 0.035, 15.0, Vector3.DOWN)
	part(L, "box", v(0, H - 0.05, z), v(W, 0.1, 0.4), neon(PINK, 1.0), Vector3.ZERO, false)
	part(L, "box", v(0, 0.02, z), v(W, 0.04, 0.8), neon(YELLOW, 0.6), Vector3.ZERO, false)
	light(v(0, H * 0.5, z), PINK, 2.0, 4.0)
	gap("Glitter Shower", 400, v(0, H * 0.5, z), v(W * 0.95, H * 0.95, 0.4))


func _o_shroom_forest(z: float) -> void:
	var n := rng.randi_range(4, 6)
	var biggest := Vector3.ZERO
	var biggest_r := 0.0
	for i in n:
		var r := rng.randf_range(0.6, 1.4)
		var sh := rng.randf_range(0.8, minf(H - 0.6, 2.4))
		var x := free_x(r * 0.5)
		var zz := z + rng.randf_range(-3.0, 3.0)
		part(L, "cyl", v(x, sh * 0.5, zz), v(0.2 + r * 0.1, sh, 0), mat(Color(0.95, 0.9, 0.85)))
		part(L, "hemi", v(x, sh, zz), v(r * 1.4, r * 1.4, 0), psy(2.0, 1.5))
		if r > biggest_r:
			biggest_r = r
			biggest = v(x, sh, zz)
	gap("Shroom Trip", 600, v(biggest.x, biggest.y * 0.5, biggest.z), v(biggest_r * 1.2, biggest.y * 0.6, biggest_r * 0.8), true)


func _o_eye_ring(z: float) -> void:
	var r := minf(H * 0.42, 1.5)
	var cy := H * 0.5
	part(L, "torus", v(0, cy, z), v(r * 2.0, 0, 0.25), mat(Color(0.5, 0.1, 0.2), 0.4), v(90, 0, 0))
	for i in 10:
		var a := TAU * i / 10.0
		var p := v(cos(a) * r, cy + sin(a) * r, z + 0.15)
		var eye := grp(p, Vector3.ZERO, {"mode": "look"}, false)
		part(eye, "sphere", Vector3.ZERO, v(0.45, 0.45, 0), mat(WHITE, 0.2), Vector3.ZERO, false)
		part(eye, "sphere", v(0, 0, -0.2), v(0.18, 0.12, 0), neon(pick([BLUE, GREEN, ORANGE]), 2.0), Vector3.ZERO, false)
	gap("Eye Contact", 550, v(0, cy, z), v(r * 1.3, r * 1.3, 0.4))


func _o_disco_ball(z: float) -> void:
	var r := minf(H * 0.25, 0.9)
	var cy := H - r - 0.3
	var ball := grp(v(0, cy, z), Vector3.ZERO, {"mode": "spin", "speed": 0.8})
	part(ball, "sphere", Vector3.ZERO, v(r * 2, r * 2, 0), chrome())
	for i in 16:
		var a := TAU * i / 16.0
		part(ball, "box", v(cos(a) * r * 0.98, rng.randf_range(-r * 0.6, r * 0.6), sin(a) * r * 0.98), v(0.12, 0.12, 0.12),
			neon(pick([PINK, BLUE, YELLOW, WHITE]), 3.0), Vector3.ZERO, false)
	part(L, "cyl", v(0, (H + cy + r) * 0.5, z), v(0.04, H - cy - r, 0), mat(BLACK))
	for c in [PINK, BLUE, YELLOW]:
		light(v(rng.randf_range(-1, 1), cy - r, z + rng.randf_range(-1, 1)), c, 2.5, 4.0)
	gap("Disco Inferno", 450, v(0, cy - r - 0.5, z), v(W * 0.6, 0.8, 1.0))


func _o_lava_lamps(z: float) -> void:
	for i in 3:
		var x := -W * 0.33 + i * W * 0.33
		var zz := z + (i - 1) * 2.5
		var lh := minf(H * 0.85, 2.8)
		part(L, "cone", v(x, 0.25, zz), v(0.7, 0.5, 0), chrome())
		part(L, "cyl", v(x, 0.5 + lh * 0.5, zz), v(0.55, lh, 0), glass(PURPLE, 0.25))
		for b in 3:
			var blob := grp(v(x, 0.8 + b * lh * 0.28, zz), Vector3.ZERO,
				{"mode": "bob", "axis": Vector3.UP, "amount": lh * 0.25, "speed": rng.randf_range(0.4, 0.9), "phase": rng.randf() * 6.0}, false)
			part(blob, "sphere", Vector3.ZERO, v(0.3, 0.38, 0), psy(3.0, 2.0), Vector3.ZERO, false)
		if i < 2:
			gap("Lava Lamp", 400, v(x + W * 0.165, lh * 0.5, zz + 1.25), v(W * 0.2, lh * 0.8, 0.4), true)


func _o_rainbow_road(z: float) -> void:
	var r := minf(H * 0.4, 1.4)
	for i in 6:
		var ring := grp(v(0, H * 0.5, z + 3.0 - i * 1.2), v(90, 0, 0), {"mode": "spin", "axis": Vector3.UP, "speed": 0.6 * (1 if i % 2 == 0 else -1)})
		part(ring, "torus", Vector3.ZERO, v(r * 2.0, 0, 0.18), psy(1.0, 2.0))
	gap("Rainbow Road", 750, v(0, H * 0.5, z), v(r * 1.3, r * 1.3, 6.0), true)


func _o_teeth_gate(z: float) -> void:
	var hole := minf(H * 0.55, 1.8)
	var c := Vector2(free_x(hole * 0.5 + 0.3), H * 0.5)
	wall_hole(z, c, Vector2(hole, hole), mat(Color(0.45, 0.08, 0.12)))
	for i in 6:
		var tx := c.x - hole * 0.5 + (i + 0.5) * hole / 6.0
		part(L, "cone", v(tx, c.y + hole * 0.5 - 0.2, z), v(0.22, 0.4, 0), mat(WHITE, 0.2), v(180, 0, 0))
		part(L, "cone", v(tx, c.y - hole * 0.5 + 0.2, z), v(0.22, 0.4, 0), mat(WHITE, 0.2))
	gap("Jaws", 650, v(c.x, c.y, z), v(hole * 0.7, hole * 0.45, 0.5))


func _o_donut(z: float) -> void:
	var r := minf(H * 0.45, 1.6)
	var cx := free_x(r + 0.2)
	var d := grp(v(cx, r + 0.1, z), v(90, 0, 0), {"mode": "spin", "axis": Vector3.UP, "speed": 0.3})
	part(d, "torus", Vector3.ZERO, v(r * 2.0, 0, r * 0.75), mat(Color(0.85, 0.6, 0.3)))
	part(d, "torus", v(0, 0.08, 0), v(r * 2.0 - 0.05, 0, r * 0.7), mat(PINK, 0.3), Vector3.ZERO, false)
	for i in 24:
		var a := rng.randf() * TAU
		var rr := r - r * 0.375 + rng.randf_range(-0.2, 0.2) * r
		part(d, "box", v(cos(a) * rr, 0.22 * r, sin(a) * rr), v(0.12, 0.03, 0.03), neon(pick([YELLOW, BLUE, GREEN, WHITE]), 2.0),
			v(0, rng.randf() * 180, 0), false)
	gap("Donut Hole", 600, v(cx, r + 0.1, z), v(r * 0.45, r * 0.45, 0.6))


func _o_rubber_duck(z: float) -> void:
	var x := free_x(1.2)
	var yel := mat(Color(1.0, 0.85, 0.1), 0.3)
	var ph := minf(H * 0.4, 1.3)
	for px in [-0.7, 0.7]:
		part(L, "cyl", v(x + px, ph * 0.5, z), v(0.18, ph, 0), mat(Color(0.3, 0.3, 0.35)))
	part(L, "sphere", v(x, ph + 0.5, z), v(2.0, 1.1, 0), yel)
	part(L, "sphere", v(x, ph + 1.2, z - 0.6), v(0.9, 0.9, 0), yel)
	part(L, "box", v(x, ph + 1.1, z - 1.1), v(0.4, 0.12, 0.35), mat(ORANGE), Vector3.ZERO, false)
	for ex in [-0.22, 0.22]:
		part(L, "sphere", v(x + ex, ph + 1.35, z - 0.98), v(0.14, 0.14, 0), mat(BLACK), Vector3.ZERO, false)
	gap("Duck Dive", 450, v(x, ph * 0.45, z), v(1.2, ph * 0.8, 1.0))


func _o_spin_cycle(z: float) -> void:
	var hole := minf(H * 0.6, 2.0)
	var c := Vector2(0, H * 0.5)
	wall_hole(z, c, Vector2(hole, hole), mat(WHITE, 0.4))
	part(L, "torus", v(c.x, c.y, z - 0.1), v(hole * 1.1, 0, 0.12), chrome(), v(90, 0, 0), false)
	var drum := grp(v(c.x, c.y, z - 1.2), Vector3.ZERO, {"mode": "spin", "axis": Vector3.BACK, "speed": 2.5})
	for i in 3:
		part(drum, "box", Vector3.ZERO, v(hole * 0.95, 0.08, 0.08), mat(Color(0.7, 0.7, 0.75)), v(0, 0, i * 60))
	particles(v(c.x, c.y, z - 1.2), v(hole * 0.4, hole * 0.4, 0.3), 120, 1.5, v(0, -0.2, 0), Vector2(0.2, 0.6),
		[WHITE, BLUE], 0.05, 180.0)
	gap("Spin Cycle", 700, v(c.x, c.y, z - 1.2), v(hole * 0.7, hole * 0.7, 0.4))


func _o_pinball(z: float) -> void:
	var bouncy := PhysicsMaterial.new()
	bouncy.bounce = 1.4
	bouncy.friction = 0.0
	for i in 6:
		var x := free_x(0.5)
		var zz := z + rng.randf_range(-3.5, 3.5)
		var bh := rng.randf_range(0.6, H * 0.6)
		part(L, "cyl", v(x, bh * 0.5, zz), v(0.6, bh, 0), neon(pick([PINK, BLUE, YELLOW]), 1.5), Vector3.ZERO, true, bouncy)
		part(L, "torus", v(x, bh, zz), v(0.8, 0, 0.1), chrome(), Vector3.ZERO, false)
	gap("Pinball Wizard", 350, v(0, H * 0.3, z), v(W * 0.9, H * 0.5, 7.0))


func _o_crusher(z: float) -> void:
	for i in 3:
		var x := -W * 0.33 + i * W * 0.33
		var zz := z + (i - 1) * 2.0
		var ph := grp(v(x, H - 0.4, zz), Vector3.ZERO,
			{"mode": "slam", "axis": Vector3.DOWN, "amount": H - 1.0, "speed": 1.3, "phase": i * 1.4})
		part(ph, "box", Vector3.ZERO, v(1.1, 0.6, 1.1), mat(Color(0.35, 0.35, 0.4), 0.3))
		part(ph, "box", v(0, -0.32, 0), v(1.1, 0.05, 1.1), neon(RED, 2.0), Vector3.ZERO, false)
		gap("Crusher", 600, v(x, 0.6, zz), v(0.9, 0.9, 0.9))


func _o_pendulums(z: float) -> void:
	for i in 3:
		var zz := z + (i - 1) * 2.5
		var p := grp(v(0, H, zz), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 1.0, "speed": 1.8, "phase": i * 1.1})
		var len := H * 0.75
		part(p, "cyl", v(0, -len * 0.5, 0), v(0.05, len, 0), chrome())
		part(p, "cyl", v(0, -len, 0), v(0.9, 0.08, 0), neon(ORANGE, 1.8), v(90, 0, 0))
	gap("Pendulum", 550, v(0, H * 0.25, z), v(W * 0.9, H * 0.45, 6.0))


func _o_laser_grid(z: float) -> void:
	for i in 4:
		var zz := z + (i - 1.5) * 1.6
		var beam := grp(v(0, H * 0.5, zz), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.UP, "amount": H * 0.35, "speed": 1.2 + i * 0.25, "phase": i * 1.7})
		part(beam, "box", Vector3.ZERO, v(W, 0.05, 0.05), neon(RED, 4.0))
	for side in [-1.0, 1.0]:
		part(L, "box", v(side * (W * 0.5 - 0.05), H * 0.5, z), v(0.1, H, 6.5), neon(RED, 0.6), Vector3.ZERO, false)
	gap("Laser Limbo", 500, v(0, H * 0.5, z), v(W * 0.9, H * 0.9, 6.0))


func _o_ufo(z: float) -> void:
	var x := free_x(1.3)
	var hy := H - 0.7
	var u := grp(v(x, hy, z), Vector3.ZERO, {"mode": "spin", "speed": 1.5}, false)
	part(u, "sphere", Vector3.ZERO, v(2.4, 0.5, 0), chrome(), Vector3.ZERO, false)
	part(u, "hemi", v(0, 0.1, 0), v(1.0, 1.0, 0), glass(GREEN, 0.5), Vector3.ZERO, false)
	for i in 8:
		var a := TAU * i / 8.0
		part(u, "sphere", v(cos(a) * 1.1, -0.05, sin(a) * 1.1), v(0.12, 0.12, 0), neon(pick([GREEN, YELLOW, PINK]), 3.0), Vector3.ZERO, false)
	var beam := hy - 0.2
	part(L, "cone", v(x, beam * 0.5, z), v(2.0, beam, 0), glass(GREEN, 0.12), v(180, 0, 0), false)
	light(v(x, 0.3, z), GREEN, 2.5, 3.0)
	particles(v(x, beam * 0.5, z), v(0.6, beam * 0.45, 0.6), 120, 2.0, v(0, 0.6, 0), Vector2(0.0, 0.1), [GREEN, WHITE], 0.03)
	gap("Abducted", 600, v(x, beam * 0.5, z), v(1.0, beam * 0.8, 1.0), true)


func _o_skull(z: float) -> void:
	var bone := mat(Color(0.88, 0.86, 0.78), 0.6)
	var ey := minf(H * 0.62, 2.2)
	var eye := minf(H * 0.22, 0.75)
	var ex := eye * 0.9
	var t := 0.3
	# Wand met twee oogkassen
	var lw := W * 0.5 - ex - eye * 0.5
	part(L, "box", v(-W * 0.5 + lw * 0.5, H * 0.5, z), v(lw, H, t), bone)
	part(L, "box", v(W * 0.5 - lw * 0.5, H * 0.5, z), v(lw, H, t), bone)
	part(L, "box", v(0, H * 0.5, z), v(ex * 2.0 - eye, H, t), bone)
	for sx in [-ex, ex]:
		part(L, "box", v(sx, (ey - eye * 0.5) * 0.5, z), v(eye, ey - eye * 0.5, t), bone)
		part(L, "box", v(sx, (ey + eye * 0.5 + H) * 0.5, z), v(eye, H - ey - eye * 0.5, t), bone)
		light(v(sx, ey, z - 0.5), RED, 1.5, 2.0)
		gap("Eye Socket", 650, v(sx, ey, z), v(eye * 0.8, eye * 0.8, 0.8))
	part(L, "cone", v(0, ey - eye * 0.9, z + 0.16), v(0.35, 0.4, 0), mat(BLACK), v(180, 0, 0), false)
	for i in 8:
		part(L, "box", v(-0.8 + i * 0.23, ey - eye * 1.6, z + 0.16), v(0.18, 0.28, 0.05), mat(WHITE, 0.3), Vector3.ZERO, false)


func _o_snake(z: float) -> void:
	for i in 14:
		var seg := grp(v(0, H * 0.45, z + 3.5 - i * 0.5), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.32, "speed": 1.4, "phase": i * 0.45})
		var r := 0.55 if i == 0 else 0.45 - i * 0.015
		part(seg, "sphere", Vector3.ZERO, v(r, r, 0), psy(2.0, 1.0))
		if i == 0:
			for ex in [-0.12, 0.12]:
				part(seg, "sphere", v(ex, 0.12, -0.22), v(0.1, 0.1, 0), neon(YELLOW, 3.0), Vector3.ZERO, false)
	gap("Snake Charmer", 450, v(0, H * 0.45, z), v(W * 0.9, H * 0.8, 7.0))


func _o_jellyfish(z: float) -> void:
	for i in 4:
		var x := free_x(0.8)
		var zz := z + rng.randf_range(-3.0, 3.0)
		var jy := rng.randf_range(H * 0.45, H - 0.6)
		var c: Color = pick([PINK, BLUE, PURPLE])
		var j := grp(v(x, jy, zz), Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": 0.4, "speed": 1.0, "phase": rng.randf() * 6.0})
		part(j, "hemi", Vector3.ZERO, v(1.0, 1.0, 0), glass(c, 0.45))
		for k in 6:
			var a := TAU * k / 6.0
			part(j, "cyl", v(cos(a) * 0.3, -0.5, sin(a) * 0.3), v(0.03, 1.0, 0), neon(c, 1.5), Vector3.ZERO, false)
	gap("Jelly Jam", 400, v(0, H * 0.55, z), v(W * 0.9, H * 0.8, 6.0))


func _o_tv_wall(z: float) -> void:
	var cols := maxi(4, int(W / 0.9))
	var rows := maxi(3, int(H / 0.75))
	var cw := W / cols
	var rh := H / rows
	var holes := {}
	for i in 2:
		holes[Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(1, rows - 2))] = true
	for cx in cols:
		for cy in rows:
			var p := v(-W * 0.5 + (cx + 0.5) * cw, (cy + 0.5) * rh, z)
			if holes.has(Vector2i(cx, cy)):
				gap("Channel Surfer", 600, p, v(cw * 0.8, rh * 0.8, 0.6))
				continue
			part(L, "box", p, v(cw * 0.98, rh * 0.98, 0.6), mat(Color(0.15, 0.13, 0.12)))
			var scr: Color = pick([BLUE, WHITE, PURPLE, GREEN, Color(0.4, 0.4, 0.5)])
			part(L, "box", p + v(0, 0, 0.31), v(cw * 0.75, rh * 0.7, 0.02), neon(scr, rng.randf_range(0.8, 2.5)), Vector3.ZERO, false)


func _o_slot_machine(z: float) -> void:
	var rh := minf(H * 0.4, 1.4)
	var body := mat(Color(0.7, 0.1, 0.15), 0.3)
	part(L, "box", v(0, rh * 0.5, z), v(W, rh, 0.9), body)
	for i in 3:
		var reel := grp(v((i - 1) * W * 0.28, rh * 0.55, z - 0.46), v(0, 0, 90), {"mode": "spin", "axis": Vector3.UP, "speed": 3.0 + i})
		part(reel, "cyl", Vector3.ZERO, v(0.8, W * 0.22, 0), psy(4.0, 3.0), Vector3.ZERO, false)
	part(L, "box", v(0, rh + 0.1, z), v(W, 0.2, 1.0), neon(YELLOW, 2.0))
	part(L, "cyl", v(W * 0.5 - 0.2, rh + 0.6, z), v(0.08, 1.0, 0), chrome())
	part(L, "sphere", v(W * 0.5 - 0.2, rh + 1.15, z), v(0.3, 0.3, 0), neon(RED, 2.0))
	gap("Jackpot", 500, v(0, rh + 0.6, z), v(W * 0.8, 0.7, 1.0))


func _o_tire_fire(z: float) -> void:
	var r := minf(H * 0.4, 1.3)
	var x := free_x(r + 0.2)
	var tire := mat(Color(0.08, 0.08, 0.08), 0.9)
	part(L, "torus", v(x, r, z), v(r * 2.0, 0, r * 0.55), tire, v(90, 0, 0))
	for i in 4:
		part(L, "torus", v(x + (1.6 if x < 0 else -1.6), 0.15 + i * 0.3, z + 1.0), v(1.2, 0, 0.35), tire)
	fire(v(x + (1.6 if x < 0 else -1.6), 1.3, z + 1.0), 1.0)
	gap("Tire Fire", 550, v(x, r, z), v(r * 0.7, r * 0.7, 0.6))


func _o_cart_pile(z: float) -> void:
	for i in 7:
		var p := v(free_x(0.5), rng.randf_range(0.3, 1.2), z + rng.randf_range(-2.5, 2.5))
		var g := grp(p, v(rng.randf_range(-40, 40), rng.randf() * 360, rng.randf_range(-40, 40)))
		var wire := neon(pick([BLUE, WHITE]), 1.0)
		part(g, "box", v(0, 0, 0), v(0.6, 0.05, 0.9), wire)
		part(g, "box", v(-0.3, 0.25, 0), v(0.03, 0.5, 0.9), wire)
		part(g, "box", v(0.3, 0.25, 0), v(0.03, 0.5, 0.9), wire)
		part(g, "box", v(0, 0.25, 0.45), v(0.6, 0.5, 0.03), wire)
	gap("Cart Wheel", 300, v(0, H * 0.5, z), v(W * 0.9, H * 0.6, 5.0))


func _o_palm_slalom(z: float) -> void:
	for i in 4:
		var x: float = (W * 0.28) * (-1.0 if i % 2 == 0 else 1.0)
		var zz := z + 3.0 - i * 2.0
		var th := H - 0.3
		part(L, "cyl", v(x, th * 0.5, zz), v(0.22, th, 0), mat(Color(0.45, 0.3, 0.2)), v(0, 0, -x * 2.0))
		for k in 6:
			part(L, "box", v(x, th - 0.1, zz), v(1.4, 0.04, 0.25), neon(GREEN if k % 2 == 0 else PINK, 1.6),
				v(0, k * 60, -25), false)
		gap("Miami Vice", 350, v(-x * 0.6, H * 0.5, zz), v(W * 0.3, H * 0.6, 0.6))


func _o_vinyl(z: float) -> void:
	var r := minf(H * 0.47, 1.7)
	var rec := grp(v(0, r + 0.05, z), v(90, 0, 0), {"mode": "spin", "axis": Vector3.UP, "speed": 2.2})
	part(rec, "torus", Vector3.ZERO, v(r * 2.0, 0, r - 0.32), mat(Color(0.03, 0.03, 0.04), 0.2))
	part(rec, "torus", v(0, 0.01, 0), v(0.95, 0, 0.3), psy(4.0, 2.0), Vector3.ZERO, false)
	gap("Drop the Needle", 900, v(0, r + 0.05, z), v(0.35, 0.35, 0.5))
	# Naald
	part(L, "box", v(r * 0.8, r * 1.8, z - 0.3), v(0.08, 0.08, 1.8), chrome(), v(30, 0, 40), false)


func _o_peace_hand(z: float) -> void:
	var skin := mat(SKIN, 0.5)
	var ph := minf(H * 0.45, 1.5)
	part(L, "box", v(0, ph * 0.5, z), v(1.8, ph, 0.7), skin)
	var fh := H - ph - 0.2
	for side in [-1.0, 1.0]:
		part(L, "box", v(side * 0.55, ph + fh * 0.5, z), v(0.4, fh, 0.45), skin, v(0, 0, -side * 10))
		part(L, "box", v(side * (0.55 + fh * 0.17), ph + fh - 0.1, z - 0.2), v(0.32, 0.1, 0.05), neon(PINK, 1.5), v(0, 0, -side * 10), false)
	part(L, "box", v(0.95, ph - 0.1, z - 0.2), v(0.4, 0.4, 0.6), skin)  # duim
	for i in 2:
		part(L, "sphere", v(-0.2 + i * 0.4, ph + 0.1, z - 0.2), v(0.4, 0.4, 0), skin)
	gap("Peace Out", 650, v(0, ph + fh * 0.6, z), v(0.5, fh * 0.6, 0.6))


func _o_cactus(z: float) -> void:
	var g := mat(Color(0.2, 0.55, 0.3), 0.6)
	for i in 3:
		var x := -W * 0.3 + i * W * 0.3
		var zz := z + (i - 1) * 2.2
		var ch := H - 0.3
		part(L, "cyl", v(x, ch * 0.5, zz), v(0.45, ch, 0), g)
		for side in [-1.0, 1.0]:
			var ay := rng.randf_range(ch * 0.35, ch * 0.6)
			part(L, "cyl", v(x + side * 0.4, ay, zz), v(0.25, 0.6, 0), g, v(0, 0, 90))
			part(L, "cyl", v(x + side * 0.65, ay + 0.45, zz), v(0.25, 0.9, 0), g)
		part(L, "sphere", v(x, ch + 0.1, zz), v(0.25, 0.25, 0), neon(PINK, 2.0), Vector3.ZERO, false)
	gap("Prickly", 350, v(0, H * 0.5, z), v(W * 0.9, H * 0.7, 5.0))


func _o_pizza(z: float) -> void:
	var py := minf(H * 0.45, 1.5)
	part(L, "box", v(0, py, z), v(W * 0.85, 0.12, 2.5), mat(Color(0.95, 0.75, 0.3)), v(8, 0, 0))
	part(L, "box", v(0, py + 0.08, z + 1.2), v(W * 0.85, 0.2, 0.3), mat(Color(0.75, 0.45, 0.2)), v(8, 0, 0))
	for i in 7:
		part(L, "cyl", v(free_x(0.4), py + 0.09, z + rng.randf_range(-1.0, 1.0)), v(0.45, 0.04, 0),
			mat(Color(0.75, 0.15, 0.1)), Vector3.ZERO, false)
	for i in 5:
		part(L, "cyl", v(free_x(0.3), py * 0.5, z + rng.randf_range(-1.0, 1.0)), v(0.04, py, 0), mat(Color(1, 0.95, 0.6)), Vector3.ZERO, false)
	gap("Extra Cheese", 450, v(0, py * 0.45, z), v(W * 0.75, py * 0.8, 2.0))


func _o_ferris_wheel(z: float) -> void:
	var r := minf(H * 0.47, 1.7)
	var wheel := grp(v(0, r + 0.05, z), Vector3.ZERO, {"mode": "spin", "axis": Vector3.BACK, "speed": 0.5})
	part(wheel, "torus", Vector3.ZERO, v(r * 2.0, 0, 0.1), neon(YELLOW, 1.5), v(90, 0, 0))
	for i in 8:
		part(wheel, "box", Vector3.ZERO, v(r * 2.0, 0.05, 0.05), chrome(), v(0, 0, i * 22.5))
		var a := TAU * i / 8.0
		part(wheel, "box", v(cos(a) * r, sin(a) * r, 0), v(0.3, 0.3, 0.3), neon(pick([PINK, BLUE, ORANGE]), 2.0))
	gap("Ferris Bueller", 700, v(0, r + 0.05, z), v(r * 1.2, r * 1.2, 0.4))


func _o_hamster_wheel(z: float) -> void:
	var r := minf(H * 0.47, 1.6)
	var x := free_x(r * 0.5)
	var wheel := grp(v(x, r + 0.05, z), v(0, 0, 0), {"mode": "spin", "axis": Vector3.RIGHT, "speed": 2.0})
	for side in [-0.7, 0.7]:
		part(wheel, "torus", v(side, 0, 0), v(r * 2.0, 0, 0.08), chrome(), v(0, 0, 90))
	for i in 12:
		var a := TAU * i / 12.0
		part(wheel, "cyl", v(0, cos(a) * r, sin(a) * r), v(0.05, 1.4, 0), neon(ORANGE, 1.5), v(0, 0, 90))
	gap("Hamster Run", 600, v(x, r + 0.05, z), v(1.2, r * 1.2, r * 1.2))


func _o_smiley_wall(z: float) -> void:
	var mouth := Vector2(minf(W * 0.5, 2.2), 0.6)
	var c := Vector2(0, H * 0.35)
	wall_hole(z, c, mouth, mat(Color(1.0, 0.85, 0.15), 0.4))
	for ex in [-0.7, 0.7]:
		part(L, "cyl", v(ex, H * 0.68, z + 0.08), v(0.4, 0.04, 0), mat(BLACK), v(90, 0, 0), false)
	part(L, "box", v(0, c.y - mouth.y * 0.5 - 0.05, z + 0.08), v(mouth.x, 0.08, 0.04), neon(RED, 2.0), Vector3.ZERO, false)
	gap("Say Cheese", 550, v(c.x, c.y, z), v(mouth.x * 0.9, mouth.y * 0.8, 0.5))


func _o_kaleidoscope(z: float) -> void:
	var r := minf(H * 0.42, 1.5)
	var k := grp(v(0, H * 0.5, z), Vector3.ZERO, {"mode": "spin", "axis": Vector3.BACK, "speed": 1.2})
	for i in 6:
		var a := TAU * i / 6.0
		part(k, "box", v(cos(a) * r, sin(a) * r, 0), v(0.25, r * 1.1, 0.25), psy(3.0, 3.0), v(0, 0, rad_to_deg(a)))
	gap("Kaleidoscope", 650, v(0, H * 0.5, z), v(r * 1.1, r * 1.1, 0.5), true)


func _o_bubbles(z: float) -> void:
	for i in 9:
		var b := grp(v(free_x(0.5), rng.randf_range(0.6, H - 0.6), z + rng.randf_range(-3.5, 3.5)), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.UP, "amount": 0.4, "speed": rng.randf_range(0.5, 1.2), "phase": rng.randf() * 6.0})
		var d := rng.randf_range(0.5, 1.1)
		part(b, "sphere", Vector3.ZERO, v(d, d, 0), glass(pick([BLUE, PINK, WHITE]), 0.2))
	gap("Bubble Trouble", 350, v(0, H * 0.5, z), v(W * 0.9, H * 0.8, 7.0))


func _o_sandworm(z: float) -> void:
	var r := minf(H * 0.42, 1.5)
	var cy := r + 0.1
	var skin := mat(Color(0.6, 0.45, 0.35), 0.8)
	for i in 10:
		var a := TAU * i / 10.0
		part(L, "box", v(cos(a) * r, cy + sin(a) * r, z - 1.0), v(0.25, r * 0.7, 3.5), skin, v(0, 0, rad_to_deg(a)))
	for i in 12:
		var a := TAU * i / 12.0
		part(L, "cone", v(cos(a) * (r - 0.1), cy + sin(a) * (r - 0.1), z + 0.75), v(0.25, 0.5, 0), mat(WHITE, 0.3),
			v(0, 0, rad_to_deg(a) + 90), false)
	light(v(0, cy, z - 1.0), ORANGE, 1.5, 3.0)
	gap("Sandworm", 750, v(0, cy, z - 1.0), v(r * 1.1, r * 1.1, 3.0))


func _o_keyhole(z: float) -> void:
	var slot := Vector2(0.45, minf(H * 0.5, 1.6))
	var c := Vector2(free_x(0.8), H * 0.4)
	wall_hole(z, c, slot, mat(Color(0.55, 0.42, 0.15), 0.3))
	part(L, "torus", v(c.x, c.y + slot.y * 0.5 + 0.2, z + 0.09), v(0.8, 0, 0.08), neon(YELLOW, 2.0), v(90, 0, 0), false)
	gap("Keyhole", 800, v(c.x, c.y, z), v(slot.x * 0.8, slot.y * 0.8, 0.5))


func _o_hourglass(z: float) -> void:
	var x := free_x(1.0)
	var hh := (H - 0.2) * 0.5
	part(L, "cone", v(x, hh * 0.5, z), v(1.6, hh, 0), glass(YELLOW, 0.25), v(180, 0, 0))
	part(L, "cone", v(x, hh * 1.5, z), v(1.6, hh, 0), glass(YELLOW, 0.25))
	part(L, "box", v(x, 0.05, z), v(1.8, 0.1, 1.8), mat(Color(0.4, 0.25, 0.1)))
	part(L, "box", v(x, H - 0.15, z), v(1.8, 0.1, 1.8), mat(Color(0.4, 0.25, 0.1)))
	particles(v(x, hh, z), v(0.02, hh * 0.5, 0.02), 80, 1.0, v(0, -2.0, 0), Vector2(0, 0.1), [YELLOW, ORANGE], 0.03)
	gap("Time Out", 400, v(x + (1.6 if x < 0 else -1.6), H * 0.5, z), v(1.2, H * 0.6, 1.0))


func _o_pinata(z: float) -> void:
	var p := grp(v(0, H, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 0.6, "speed": 1.3})
	var drop := H * 0.45
	part(p, "cyl", v(0, -drop * 0.5, 0), v(0.03, drop, 0), mat(WHITE), Vector3.ZERO, false)
	var cols := [PINK, YELLOW, BLUE, GREEN, ORANGE]
	part(p, "box", v(0, -drop - 0.3, 0), v(0.6, 0.5, 1.1), mat(cols[0]))
	part(p, "box", v(0, -drop, -0.6), v(0.4, 0.6, 0.35), mat(cols[1]))
	for i in 4:
		part(p, "box", v(-0.2 + (i % 2) * 0.4, -drop - 0.75, -0.4 + (i / 2) * 0.8), v(0.15, 0.4, 0.15), mat(cols[2 + i % 3]))
	gap("Piñata Party", 450, v(0, (H - drop - 1.0) * 0.5, z), v(W * 0.6, maxf(H - drop - 1.2, 0.6), 1.0))


func _o_boombox(z: float) -> void:
	var c := Vector2(0, H * 0.45)
	var win := Vector2(minf(W * 0.25, 1.1), 0.6)
	wall_hole(z, c, win, mat(Color(0.12, 0.12, 0.14), 0.4), 0.8)
	for sx in [-W * 0.3, W * 0.3]:
		var cone := grp(v(sx, H * 0.45, z + 0.42), v(90, 0, 0), {"mode": "pulse", "amount": 0.12, "speed": 12.0}, false)
		part(cone, "cyl", Vector3.ZERO, v(minf(H * 0.5, W * 0.25), 0.1, 0), psy(3.0, 4.0), Vector3.ZERO, false)
		part(cone, "cyl", v(0, 0.08, 0), v(0.3, 0.1, 0), mat(BLACK), Vector3.ZERO, false)
	part(L, "box", v(0, H - 0.15, z), v(W * 0.9, 0.1, 0.1), chrome(), Vector3.ZERO, false)
	gap("Bass Drop", 650, v(c.x, c.y, z), v(win.x * 0.8, win.y * 0.8, 1.0))


func _o_chess(z: float) -> void:
	for i in 5:
		var x: float = (W * 0.3) * (-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(0.5, 1.0)
		var zz := z + 3.5 - i * 1.75
		var c := mat(WHITE if i % 2 == 0 else BLACK, 0.2)
		var ph := rng.randf_range(1.0, minf(H - 0.3, 2.6))
		part(L, "cyl", v(x, 0.1, zz), v(0.9, 0.2, 0), c)
		part(L, "cyl", v(x, ph * 0.5, zz), v(0.45, ph, 0), c)
		part(L, "sphere", v(x, ph, zz), v(0.6, 0.6, 0), c)
	gap("Checkmate", 350, v(0, H * 0.5, z), v(W * 0.9, H * 0.7, 7.0))


func _o_dominoes(z: float) -> void:
	for i in 7:
		var x := -W * 0.4 + i * W * 0.8 / 6.0
		var dh := minf(H * 0.75, 2.4)
		part(L, "box", v(x, dh * 0.5, z + rng.randf_range(-0.5, 0.5)), v(0.15, dh, 0.9), mat(WHITE, 0.3), v(0, 15, rng.randf_range(-12, 12)))
		for k in 3:
			part(L, "sphere", v(x + 0.08, dh * 0.3 + k * dh * 0.2, z), v(0.12, 0.12, 0), mat(BLACK), Vector3.ZERO, false)
	gap("Domino Effect", 400, v(0, H * 0.4, z), v(W * 0.85, H * 0.6, 1.4))


func _o_guillotine(z: float) -> void:
	var gw := minf(W * 0.4, 1.6)
	var x := free_x(gw * 0.5 + 0.3)
	var wood := mat(Color(0.35, 0.2, 0.1))
	wall_hole(z, Vector2(x, H * 0.5), Vector2(gw, H), wood, 0.3)
	var blade := grp(v(x, H - 0.3, z), Vector3.ZERO, {"mode": "slam", "axis": Vector3.DOWN, "amount": H - 0.6, "speed": 1.1})
	part(blade, "box", Vector3.ZERO, v(gw, 0.4, 0.06), chrome(), v(0, 0, 12))
	gap("Off With Their Head", 800, v(x, H * 0.5, z), v(gw * 0.8, H * 0.8, 0.6))


func _o_spinning_tops(z: float) -> void:
	for i in 5:
		var top := grp(v(free_x(0.6), 0.55, z + rng.randf_range(-3, 3)), Vector3.ZERO, {"mode": "spin", "speed": 8.0})
		part(top, "cone", v(0, -0.25, 0), v(1.0, 0.6, 0), psy(4.0, 3.0), v(180, 0, 0))
		part(top, "cyl", v(0, 0.2, 0), v(0.1, 0.4, 0), chrome())
	gap("Top Spin", 300, v(0, 1.4, z), v(W * 0.9, 1.0, 6.0))


func _o_bowling(z: float) -> void:
	for row in 4:
		for k in row + 1:
			var x := (k - row * 0.5) * 0.5
			part(L, "cyl", v(x, 0.45, z - row * 0.45), v(0.25, 0.9, 0), mat(WHITE, 0.2))
			part(L, "sphere", v(x, 0.95, z - row * 0.45), v(0.22, 0.22, 0), mat(WHITE, 0.2))
			part(L, "box", v(x, 0.7, z - row * 0.45), v(0.26, 0.05, 0.26), neon(RED, 1.5), Vector3.ZERO, false)
	var ball := grp(v(0, 0.55, z + 2.5), Vector3.ZERO, {"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.35, "speed": 1.0})
	part(ball, "sphere", Vector3.ZERO, v(1.1, 1.1, 0), psy(2.0, 1.0))
	gap("Strike", 450, v(0, 1.6, z), v(2.0, 0.8, 2.0))


func _o_clockwork(z: float) -> void:
	var r := minf(H * 0.3, 1.0)
	var brass := mat(Color(0.8, 0.6, 0.25), 0.3)
	var xs := [-r * 1.05, r * 1.05]
	for i in 2:
		var g := grp(v(xs[i], H * 0.5, z), Vector3.ZERO, {"mode": "spin", "axis": Vector3.BACK, "speed": 0.8 * (1 if i == 0 else -1)})
		part(g, "cyl", Vector3.ZERO, v(r * 1.6, 0.2, 0), brass, v(90, 0, 0))
		for k in 10:
			var a := TAU * k / 10.0
			part(g, "box", v(cos(a) * r * 0.9, sin(a) * r * 0.9, 0), v(0.2, 0.3, 0.18), brass, v(0, 0, rad_to_deg(a) + 90))
	gap("Clockwork", 600, v(0, H * 0.5 + r * 1.2, z), v(0.6, 0.6, 0.5))
	gap("Clockwork", 600, v(0, H * 0.5 - r * 1.2, z), v(0.6, 0.6, 0.5))


func _o_cone_zone(z: float) -> void:
	for i in 16:
		var p := v(free_x(0.3), 0.3, z + rng.randf_range(-3.5, 3.5))
		part(L, "cone", p, v(0.4, 0.6, 0), mat(ORANGE, 0.5))
		part(L, "torus", p + v(0, 0.05, 0), v(0.28, 0, 0.04), neon(WHITE, 1.5), Vector3.ZERO, false)
	gap("Cone Zone", 300, v(0, 0.4, z), v(W * 0.9, 0.6, 7.0))


func _o_graffiti_arches(z: float) -> void:
	for i in 3:
		var aw := rng.randf_range(1.2, 1.8)
		var ah := rng.randf_range(1.2, minf(H - 0.3, 2.4))
		var x := free_x(aw * 0.5 + 0.2)
		var zz := z + 3.0 - i * 3.0
		var m := psy(2.0, 1.5)
		part(L, "box", v(x - aw * 0.5, ah * 0.5, zz), v(0.2, ah, 0.3), m)
		part(L, "box", v(x + aw * 0.5, ah * 0.5, zz), v(0.2, ah, 0.3), m)
		part(L, "box", v(x, ah, zz), v(aw + 0.2, 0.2, 0.3), m)
		gap("Tagged", 400, v(x, ah * 0.5, zz), v(aw * 0.8, ah * 0.8, 0.5))


func _o_monster_tires(z: float) -> void:
	var r := minf(H * 0.4, 1.3)
	for i in 2:
		var t := grp(v(0, r, z + (i - 0.5) * 3.0), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.5 - r, "speed": 0.9, "phase": i * PI})
		part(t, "torus", Vector3.ZERO, v(r * 2.0, 0, r * 0.6), mat(Color(0.07, 0.07, 0.07), 0.9), v(90, 0, 0))
		part(t, "torus", Vector3.ZERO, v(r * 0.9, 0, 0.08), chrome(), v(90, 0, 0), false)
	gap("Monster Truck", 550, v(0, r, z), v(W * 0.9, r * 1.4, 4.0))


func _o_wormhole(z: float) -> void:
	var r := minf(H * 0.42, 1.5)
	var cx := free_x(r + 0.2)
	part(L, "torus", v(cx, H * 0.5, z), v(r * 2.0, 0, 0.3), neon(PURPLE, 2.0), v(90, 0, 0))
	var swirl := grp(v(cx, H * 0.5, z), v(90, 0, 0), {"mode": "spin", "axis": Vector3.UP, "speed": 3.0}, false)
	part(swirl, "cyl", Vector3.ZERO, v(r * 1.7, 0.02, 0), psy(5.0, 4.0), Vector3.ZERO, false)
	particles(v(cx, H * 0.5, z - 0.5), v(r * 0.6, r * 0.6, 0.3), 200, 1.0, Vector3.ZERO, Vector2(0.5, 1.5),
		[PURPLE, BLUE, PINK, WHITE], 0.03, 180.0)
	light(v(cx, H * 0.5, z), PURPLE, 3.0, 4.0)
	gap("Wormhole", 900, v(cx, H * 0.5, z), v(r * 1.3, r * 1.3, 0.5), true)


func _o_black_hole(z: float) -> void:
	var cy := H * 0.55
	var disk := grp(v(0, cy, z), v(8, 0, 0), {"mode": "spin", "speed": 1.5})
	part(disk, "torus", Vector3.ZERO, v(minf(W * 0.9, 4.0), 0, minf(W * 0.3, 1.2)), psy(2.0, 3.0))
	part(L, "sphere", v(0, cy, z), v(0.9, 0.9, 0), mat(Color(0, 0, 0), 1.0))
	particles(v(0, cy, z), v(W * 0.4, 0.1, 1.5), 300, 2.0, Vector3.ZERO, Vector2(0.2, 0.6), [ORANGE, YELLOW, WHITE], 0.03, 180.0)
	gap("Event Horizon", 700, v(0, (cy + H) * 0.5 + 0.2, z), v(W * 0.8, maxf(H - cy - 0.6, 0.5), 2.0), true)
	gap("Event Horizon", 700, v(0, (cy - 0.5) * 0.5, z), v(W * 0.8, maxf(cy - 0.7, 0.5), 2.0), true)


func _o_cat_walk(z: float) -> void:
	var fur := mat(Color(0.1, 0.1, 0.12), 0.9)
	var bh := minf(H * 0.65, 2.2)
	var bw := minf(W * 0.6, 3.0)
	for lx in [-bw * 0.4, bw * 0.4]:
		for lz in [-1.2, 1.2]:
			part(L, "cyl", v(lx, bh * 0.5, z + lz), v(0.3, bh, 0), fur)
	part(L, "box", v(0, bh + 0.35, z), v(bw, 0.7, 3.2), fur)
	part(L, "box", v(0, bh + 0.7, z - 1.9), v(1.0, 0.8, 0.8), fur)
	for ex in [-0.25, 0.25]:
		part(L, "sphere", v(ex, bh + 0.8, z - 2.31), v(0.2, 0.12, 0), neon(GREEN, 4.0), Vector3.ZERO, false)
	for ex in [-0.35, 0.35]:
		part(L, "cone", v(ex, bh + 1.2, z - 1.9), v(0.3, 0.35, 0), fur)
	part(L, "cyl", v(0, bh + 0.9, z + 1.9), v(0.12, 1.4, 0), fur, v(-40, 0, 0))
	gap("Cat Walk", 500, v(0, bh * 0.45, z), v(bw * 0.6, bh * 0.8, 2.6))


func _o_rave_forest(z: float) -> void:
	for i in 14:
		var stick := grp(v(free_x(0.3), H * 0.5, z + rng.randf_range(-3.5, 3.5)), v(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10)),
			{"mode": "pulse", "amount": 0.04, "speed": rng.randf_range(4, 9)}, false)
		part(stick, "cyl", Vector3.ZERO, v(0.1, H, 0), neon(pick([PINK, GREEN, BLUE, YELLOW, PURPLE]), 2.5), Vector3.ZERO, false)
		part(L, "cyl", v(stick.position.x / s, H * 0.5, stick.position.z / s), v(0.1, H, 0), mat(BLACK), Vector3.ZERO, true).visible = false
	gap("Rave Forest", 400, v(0, H * 0.5, z), v(W * 0.9, H * 0.8, 7.0))


func _o_stalactites(z: float) -> void:
	var rock := mat(Color(0.3, 0.27, 0.32), 0.9)
	for i in 12:
		var x := free_x(0.3)
		var zz := z + rng.randf_range(-3.5, 3.5)
		var l := rng.randf_range(0.6, H * 0.45)
		if i % 2 == 0:
			part(L, "cone", v(x, H - l * 0.5, zz), v(0.5, l, 0), rock, v(180, 0, 0))
			part(L, "sphere", v(x, H - l, zz), v(0.08, 0.08, 0), neon(BLUE, 3.0), Vector3.ZERO, false)
		else:
			part(L, "cone", v(x, l * 0.5, zz), v(0.5, l, 0), rock)
	gap("Stalactite", 450, v(0, H * 0.5, z), v(W * 0.9, H * 0.3, 7.0))


func _o_kraken(z: float) -> void:
	var skin := mat(Color(0.55, 0.15, 0.4), 0.5)
	for i in 5:
		var base := v(free_x(0.5), 0, z + rng.randf_range(-3, 3))
		var t := grp(base, Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 0.5, "speed": rng.randf_range(0.8, 1.6), "phase": rng.randf() * 6.0})
		var th := rng.randf_range(H * 0.5, H * 0.85)
		for k in 6:
			var d := 0.5 - k * 0.06
			part(t, "sphere", v(sin(k * 0.6) * 0.2, k * th / 6.0 + 0.25, 0), v(d, d, 0), skin)
			part(t, "sphere", v(sin(k * 0.6) * 0.2 - d * 0.4, k * th / 6.0 + 0.25, -d * 0.3), v(0.08, 0.08, 0), neon(PINK, 2.0), Vector3.ZERO, false)
	gap("Kraken", 600, v(0, H * 0.5, z), v(W * 0.9, H * 0.7, 6.0))


func _o_elevator_doors(z: float) -> void:
	var steel := mat(Color(0.55, 0.57, 0.62), 0.25)
	part(L, "box", v(0, H - 0.25, z), v(W, 0.5, 0.3), steel)
	for side in [-1.0, 1.0]:
		var door := grp(v(side * W * 0.25, (H - 0.5) * 0.5, z), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT * side, "amount": W * 0.22, "speed": 1.4})
		part(door, "box", Vector3.ZERO, v(W * 0.5, H - 0.5, 0.15), steel)
	part(L, "box", v(0, H - 0.25, z + 0.16), v(0.6, 0.25, 0.02), neon(ORANGE, 2.5), Vector3.ZERO, false)
	gap("Elevator Doors", 650, v(0, (H - 0.5) * 0.5, z), v(0.8, H * 0.6, 0.6))
