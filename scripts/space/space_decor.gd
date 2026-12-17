class_name SpaceDecor
extends Node3D
## Extra details op en rond het Sterrenfort. Alles wat beweegt, draait of knippert wordt hier
## elk frame bijgewerkt (_process).
##
##  1  satellieten in een baan om het station      15  vrachtshuttles die rondvliegen
##  2  liften: glazen schachten, cabines op en neer 16  hijskranen met draaiende giek
##  3  honderden lampjes die branden en knipperen  17  bruggen over de geul
##  4  schotelantennes die langzaam draaien         18  hologram-globes
##  5  looplichten-banen over de romp              19  asteroïdengordel
##  6  brandende stuwmotoren (vlammen)              20  reparatiedroids rond de torens
##  7  fakkels: gasvlammen met flikkerend licht     21  lichtsnoeren tussen masten
##  8  zoeklichten die heen en weer zwaaien         22  landingsbaan met lichtpijlen
##  9  radars die ronddraaien                       23  energiespoelen die flitsen
## 10  hangars met krachtveld (je kunt erin!)       24  observatiekoepels van glas
## 11  tractorstralen met opstijgende ringen        25  half gebouwde ring in de verte
## 12  energiepulsen in de krater                   26  geschutbatterijen die salvo's afvuren
## 13  zonnepanelenvelden                           27  navigatieboeien die een route markeren
## 14  stoomventielen en pijpleidingen              28  schildgenerators met een hex-schild

const LAMP_SH := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 col;
uniform float e = 3.0;
uniform float rate = 0.0;
uniform float duty = 0.5;
uniform float phase = 0.0;
void fragment() {
	float k = 1.0;
	if (rate > 0.0) {
		k = step(1.0 - duty, fract(TIME * rate + COLOR.r * 7.0 + phase)) * 0.93 + 0.07;
	}
	ALBEDO = col * e * k;
}
"
const CHASE_SH := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 col;
uniform float e = 4.0;
uniform float speed = 0.9;
void fragment() {
	float k = pow(fract(COLOR.r - TIME * speed), 7.0);
	ALBEDO = col * e * (0.06 + k);
}
"
const FLAME_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col_a = vec3(1.0, 0.9, 0.55);
uniform vec3 col_b = vec3(1.0, 0.3, 0.05);
uniform float e = 2.5;
uniform float h = 1.0;
uniform float seed = 0.0;
void vertex() {
	float f = 0.82 + 0.14 * sin(TIME * 23.0 + seed * 7.0) + 0.08 * sin(TIME * 47.0 + seed * 3.0);
	VERTEX.y = (VERTEX.y + h * 0.5) * f - h * 0.5;
	VERTEX.xz *= 1.0 + 0.1 * sin(TIME * 31.0 + VERTEX.y * 5.0 + seed);
}
void fragment() {
	float t = UV.y;
	float rim = abs(dot(NORMAL, VIEW));
	ALBEDO = mix(col_b, col_a, t * t) * e * (0.25 + 0.75 * t) * rim;
}
"
const BEAM_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col;
uniform float e = 1.0;
uniform float scroll = 0.0;
void fragment() {
	float along = UV.y;
	float rim = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float bands = 1.0;
	if (scroll > 0.0) {
		bands = 0.55 + 0.45 * sin(UV.y * 50.0 + TIME * scroll);
	}
	ALBEDO = col * e * along * along * rim * bands;
}
"
const FIELD_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col;
uniform float e = 1.0;
void fragment() {
	float lines = 0.55 + 0.45 * sin(UV.y * 70.0 - TIME * 5.0);
	float wob = 0.75 + 0.25 * sin(TIME * 2.3 + UV.x * 9.0);
	ALBEDO = col * e * lines * wob * 0.35;
}
"
const HOLO_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col;
uniform float e = 1.5;
void fragment() {
	vec2 g = abs(fract(UV * vec2(24.0, 12.0)) - 0.5);
	float l = smoothstep(0.42, 0.48, max(g.x, g.y));
	float scan = smoothstep(0.03, 0.0, abs(fract(UV.y * 2.0 - TIME * 0.35) - 0.5));
	float fl = 0.85 + 0.15 * sin(TIME * 13.0);
	ALBEDO = col * e * (l * 0.8 + scan * 0.9 + 0.04) * fl;
}
"
const HEX_SH := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col;
uniform float e = 1.0;
float hexd(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.732))), p.x);
}
void fragment() {
	vec2 uv = UV * vec2(40.0, 14.0);
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(uv, r) - r * 0.5;
	vec2 b = mod(uv - r * 0.5, r) - r * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	float edge = smoothstep(0.40, 0.48, hexd(g));
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float wave = 0.5 + 0.5 * sin(UV.y * 20.0 - TIME * 2.0 + UV.x * 6.0);
	ALBEDO = col * e * (edge * (0.25 + 0.5 * wave) + rim * rim * 0.6);
}
"
const PULSE_SH := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 col;
uniform float e = 1.0;
void fragment() {
	ALBEDO = col * e;
}
"
const TESLA_SH := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 col;
uniform float e = 3.0;
uniform float seed = 0.0;
void fragment() {
	float f = fract(sin(floor(TIME * 18.0) * 12.9898 + seed * 78.233) * 43758.5453);
	float flash = step(0.82, f);
	float n = 0.5 + 0.5 * sin(TIME * 9.0 + seed + VERTEX.y * 20.0);
	ALBEDO = mix(col, vec3(1.0), flash * 0.8) * e * (0.6 + 0.4 * n + flash * 2.0);
}
"

const LAMPS := {
	# naam: [kleur, sterkte, knipper-tempo (0 = brandt), aan-deel]
	"red": [Color(1.0, 0.12, 0.08), 5.0, 0.7, 0.4],
	"green": [Color(0.2, 1.0, 0.35), 4.0, 0.7, 0.4],
	"strobe": [Color(1.0, 1.0, 1.0), 9.0, 1.1, 0.07],
	"amber": [Color(1.0, 0.62, 0.2), 3.2, 0.0, 0.0],
	"amber_blink": [Color(1.0, 0.62, 0.2), 4.0, 0.9, 0.5],
	"warm": [Color(1.0, 0.86, 0.58), 2.2, 0.0, 0.0],
	"cyan": [Color(0.3, 0.9, 1.0), 3.0, 0.0, 0.0],
	"cyan_blink": [Color(0.3, 0.9, 1.0), 4.0, 0.45, 0.5],
	"blue": [Color(0.35, 0.5, 1.0), 3.5, 0.0, 0.0],
}

var m: SpaceMap
var s := 1.0
var C := Vector3.ZERO
var R := 140.0
var rng := RandomNumberGenerator.new()
var _used: Array[Vector3] = []
var _pools := {}  # naam -> {mesh, mat, xfs, cols}
var _shader_cache := {}
var _mat_cache := {}
var _t := 0.0
## Voor tests: per soort de eerste plek [naam, positie op de romp, omhoog].
var poi: Array = []
var _cur := ""
## Details op de romp verdwijnen op afstand (ze liggen dan toch achter de bolling).
var _range := 0.0

# Animatie
var _spin: Array = []    # [node, lokale as, snelheid]
var _orbit: Array = []   # [pivot, as, snelheid]
var _lifts: Array = []   # [cabine, onder, afstand, fase, tempo]
var _droids: Array = []  # [node, midden, x, z, up, fase]
var _flares: Array = []  # [OmniLight3D, energie, fase]
var _sweep: Array = []   # [node, basis-yaw, uitslag, tempo, fase]
var _pulses: Array = []  # [node, mat, fase, r0, r1, periode, basis]
var _rise: Array = []    # [node, mat, fase, y0, y1, periode]
var _salvo: Array = []   # [node, start, richting, t, wacht]
var _bob: Array = []     # [node, positie, up, fase]


func setup(map: SpaceMap) -> void:
	m = map
	s = m.s
	C = m.C
	R = m.R
	rng.seed = 777
	_init_pools()
	_satellites()          # 1
	_cur = "lift"
	_lifts_build()         # 2
	_hull_lamps()          # 3
	_cur = "schotel"
	_dishes()              # 4
	_chase_runs()          # 5
	_cur = "stuwmotor"
	_thrusters()           # 6
	_cur = "fakkel"
	_gas_flares()          # 7
	_cur = "zoeklicht"
	_searchlights()        # 8
	_cur = "radar"
	_radars()              # 9
	_cur = "hangar"
	_hangars()             # 10
	_cur = "tractorstraal"
	_tractor_beams()       # 11
	_crater_pulses()       # 12
	_cur = "zonnepanelen"
	_solar_fields()        # 13
	_cur = "stoom"
	_steam_vents()         # 14a
	_pipelines()           # 14b
	_shuttles()            # 15
	_cur = "kraan"
	_cranes()              # 16
	_bridges()             # 17
	_cur = "hologram"
	_holograms()           # 18
	_asteroids()           # 19
	_droids_build()        # 20
	_cur = "lichtsnoer"
	_light_strings()       # 21
	_landing_strip()       # 22
	_cur = "spoel"
	_tesla_coils()         # 23
	_cur = "koepel"
	_domes()               # 24
	_far_ring()            # 25
	_cur = "geschut"
	_batteries()           # 26
	_buoys()               # 27
	_cur = "schild"
	_shield_generators()   # 28
	_flush_pools()


# ================================================================== animatie

## Hoeveel van elk soort detail (0.5 = de helft): het station moet overzichtelijk blijven.
const DENSITY := 0.5


func _n(count: int) -> int:
	return maxi(1, int(round(count * DENSITY)))


func _process(dt: float) -> void:
	_t += dt
	for a: Array in _spin:
		(a[0] as Node3D).rotate_object_local(a[1] as Vector3, float(a[2]) * dt)
	for a: Array in _orbit:
		(a[0] as Node3D).rotate(a[1] as Vector3, float(a[2]) * dt)
	for a: Array in _lifts:
		var u := fmod(_t * float(a[4]) + float(a[3]), 4.0)
		var k := 0.0
		if u < 1.0:
			k = smoothstep(0.0, 1.0, u)
		elif u < 2.0:
			k = 1.0
		elif u < 3.0:
			k = 1.0 - smoothstep(0.0, 1.0, u - 2.0)
		(a[0] as Node3D).position.y = (float(a[1]) + float(a[2]) * k) * s
	for a: Array in _droids:
		var ph: float = a[5]
		var cpos: Vector3 = a[1]
		var x: Vector3 = a[2]
		var z: Vector3 = a[3]
		var up: Vector3 = a[4]
		var p := cpos + (x * cos(_t * 0.5 + ph) + z * sin(_t * 0.5 + ph)) * 2.2 * s + up * sin(_t * 1.3 + ph) * 0.8 * s
		(a[0] as Node3D).position = p
	for a: Array in _flares:
		var ph: float = a[2]
		(a[0] as OmniLight3D).light_energy = float(a[1]) * (0.75 + 0.18 * sin(_t * 17.0 + ph) + 0.1 * sin(_t * 29.0 + ph * 2.0))
	for a: Array in _sweep:
		(a[0] as Node3D).rotation.y = float(a[1]) + float(a[2]) * sin(_t * float(a[3]) + float(a[4]))
	for a: Array in _pulses:
		var k := fmod(_t / float(a[5]) + float(a[2]), 1.0)
		var r := lerpf(float(a[3]), float(a[4]), sqrt(k))
		var b: Basis = a[6]
		var lift := 0.7 * s - r * r / (2.0 * R)
		(a[0] as Node3D).transform = Transform3D(b.scaled(Vector3(r, r * 0.5, r)), C + m.crater_dir * (R + lift))
		(a[1] as ShaderMaterial).set_shader_parameter("e", 3.0 * (1.0 - k) * (1.0 - k))
	for a: Array in _rise:
		var k := fmod(_t / float(a[5]) + float(a[2]), 1.0)
		(a[0] as Node3D).position.y = lerpf(float(a[3]), float(a[4]), k) * s
		var sc := 1.0 + k * 2.5
		(a[0] as Node3D).scale = Vector3(sc, 1.0, sc)
		(a[1] as ShaderMaterial).set_shader_parameter("e", 2.5 * (1.0 - k))
	for a: Array in _salvo:
		var n: Node3D = a[0]
		if float(a[4]) > 0.0:
			a[4] = float(a[4]) - dt
			n.visible = false
			if float(a[4]) <= 0.0:
				a[3] = 0.0
			continue
		a[3] = float(a[3]) + dt
		n.visible = true
		var d: Vector3 = a[2]
		n.position = (a[1] as Vector3) + d * float(a[3]) * 110.0 * s
		if float(a[3]) > 1.6:
			a[4] = rng.randf_range(1.5, 5.0)
	for a: Array in _bob:
		(a[0] as Node3D).position = (a[1] as Vector3) + (a[2] as Vector3) * sin(_t * 1.1 + float(a[3])) * 0.5 * s


# ================================================================== hulpjes

func _shader(code: String) -> Shader:
	if not _shader_cache.has(code):
		var sh := Shader.new()
		sh.code = code
		_shader_cache[code] = sh
	return _shader_cache[code]


func _smat(code: String, params: Dictionary) -> ShaderMaterial:
	var mt := ShaderMaterial.new()
	mt.shader = _shader(code)
	for k: String in params:
		mt.set_shader_parameter(k, params[k])
	return mt


## Lamp-materiaal per soort (en voor losse, bewegende lampjes een eigen fase).
func _lamp_mat(kind: String, phase: float = 0.0) -> ShaderMaterial:
	var key := "%s/%.2f" % [kind, phase]
	if not _mat_cache.has(key):
		var l: Array = LAMPS[kind]
		_mat_cache[key] = _smat(LAMP_SH, {col = l[0], e = l[1], rate = l[2], duty = l[3], phase = phase})
	return _mat_cache[key]


func _metal(g: float, tint: Color = Color(1, 1, 1)) -> StandardMaterial3D:
	var key := "metal/%.2f/%s" % [g, tint]
	if not _mat_cache.has(key):
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(g * tint.r, g * tint.g, g * tint.b)
		mt.metallic = 0.6
		mt.roughness = 0.5
		_mat_cache[key] = mt
	return _mat_cache[key]


func _glass() -> StandardMaterial3D:
	if not _mat_cache.has("glass"):
		var mt := StandardMaterial3D.new()
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(0.5, 0.75, 0.95, 0.14)
		mt.metallic = 0.3
		mt.roughness = 0.05
		mt.emission_enabled = true
		mt.emission = Color(0.02, 0.05, 0.08)
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_cache["glass"] = mt
	return _mat_cache["glass"]


## Willekeurige plek op de romp, weg van de start, de geul, de krater, torens en andere dingen.
## near = kans dat het binnen ~90 eenheden van de start komt (zodat je het ook echt ziet).
func _pick(near: float = 0.5, clear: float = 4.0, min_pole: float = 14.0) -> Vector3:
	var d := Vector3.UP
	for i in 400:
		d = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if rng.randf() < near:
			var a := rng.randf_range(min_pole, 95.0) / SpaceMap.RADIUS
			var yaw := rng.randf() * TAU
			d = Vector3(sin(a) * cos(yaw), cos(a), sin(a) * sin(yaw))
		if d.angle_to(Vector3.UP) * SpaceMap.RADIUS < min_pole:
			continue
		if absf(d.dot(m.trench_n)) * SpaceMap.RADIUS < SpaceMap.TRENCH_HALF + 2.0 + clear:
			continue
		if d.angle_to(m.crater_dir) < m.crater_ang * 1.1 + clear / SpaceMap.RADIUS:
			continue
		var ok := true
		for u in _used:
			if u.angle_to(d) * SpaceMap.RADIUS < clear + 5.0:
				ok = false
				break
		if ok:
			for tw: Array in m.towers:
				if (tw[0] as Vector3).angle_to(d) * SpaceMap.RADIUS < clear + 3.0:
					ok = false
					break
		if ok:
			break
	_used.append(d)
	return d


func _clear_line(d: Vector3) -> bool:
	if absf(d.dot(m.trench_n)) * SpaceMap.RADIUS < SpaceMap.TRENCH_HALF + 2.0:
		return false
	return d.angle_to(m.crater_dir) > m.crater_ang * 1.08


## Een "bouwplaats" op de romp: lokale Y = omhoog. Kinderen krijgen lokale maten in eenheden.
func _site(d: Vector3, sink: float = 0.4) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(m.surface_basis(d, rng.randf() * TAU), C + d * (R - sink * s))
	add_child(n)
	_range = 170.0 * s
	if not _cur.is_empty():
		poi.append([_cur, C + d * R, d])
		_cur = ""
	return n


## Globale transform van een node die (nog) niet in de boom hangt.
func _gxf(p: Node3D) -> Transform3D:
	var xf := p.transform
	var q := p.get_parent()
	while q != null and q != self and q is Node3D:
		xf = (q as Node3D).transform * xf
		q = q.get_parent()
	return xf


func _mi(p: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos * s
	mi.rotation = rot
	if mat is ShaderMaterial:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _range > 0.0:
		mi.visibility_range_end = _range
		mi.visibility_range_end_margin = 10.0 * s
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	p.add_child(mi)
	return mi


func _box(p: Node3D, pos: Vector3, size: Vector3, mat: Material, solid: bool = false, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size * s
	var mi := _mi(p, bm, mat, pos, rot)
	if solid:
		m._collide(_gxf(p) * Transform3D(Basis.from_euler(rot), pos * s), size * s)
	return mi


func _cyl(p: Node3D, pos: Vector3, rt: float, rb: float, h: float, mat: Material, rot: Vector3 = Vector3.ZERO, seg: int = 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = rt * s
	cm.bottom_radius = rb * s
	cm.height = h * s
	cm.radial_segments = seg
	cm.rings = 1
	return _mi(p, cm, mat, pos, rot)


func _sph(p: Node3D, pos: Vector3, r: float, mat: Material, seg: int = 12, hemi: bool = false) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r * s
	sm.height = r * s * (1.0 if hemi else 2.0)
	sm.is_hemisphere = hemi
	sm.radial_segments = seg
	sm.rings = maxi(seg / 2, 3)
	return _mi(p, sm, mat, pos)


func _torus(p: Node3D, pos: Vector3, r: float, t: float, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = (r - t) * s
	tm.outer_radius = (r + t) * s
	tm.rings = 32
	tm.ring_segments = 6
	return _mi(p, tm, mat, pos, rot)


func _solid_sphere(p: Node3D, pos: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r * s
	cs.shape = sh
	cs.position = _gxf(p) * (pos * s)
	m._body.add_child(cs)


## Losse (bewegende) lamp: eigen node met lamp-materiaal.
func _glow(p: Node3D, pos: Vector3, kind: String, r: float = 0.3, phase: float = -1.0) -> MeshInstance3D:
	var ph := snappedf(rng.randf() if phase < 0.0 else phase, 0.25)
	return _sph(p, pos, r, _lamp_mat(kind, ph), 6)


# ------------------------------------------------------------------ lamp-pools (MultiMesh)

func _init_pools() -> void:
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 6
	sph.rings = 3
	var box := BoxMesh.new()
	for k: String in LAMPS:
		_pools[k] = {mesh = sph, mat = _lamp_mat(k), xfs = [], cols = []}
		_pools[k + "_box"] = {mesh = box, mat = _lamp_mat(k), xfs = [], cols = []}
	_pools["chase_amber"] = {mesh = sph, mat = _smat(CHASE_SH, {col = Color(1.0, 0.6, 0.2), e = 5.0, speed = 0.8}), xfs = [], cols = []}
	_pools["chase_cyan"] = {mesh = sph, mat = _smat(CHASE_SH, {col = Color(0.3, 0.85, 1.0), e = 5.0, speed = 1.1}), xfs = [], cols = []}
	_pools["chase_white"] = {mesh = box, mat = _smat(CHASE_SH, {col = Color(0.85, 0.9, 1.0), e = 6.0, speed = 1.4}), xfs = [], cols = []}
	var panel := StandardMaterial3D.new()
	panel.albedo_color = Color(0.05, 0.08, 0.2)
	panel.metallic = 0.9
	panel.roughness = 0.15
	panel.emission_enabled = true
	panel.emission = Color(0.02, 0.05, 0.14)
	_pools["panel"] = {mesh = box, mat = panel, xfs = [], cols = []}
	_pools["dark"] = {mesh = box, mat = _metal(0.16), xfs = [], cols = []}
	_pools["mid"] = {mesh = box, mat = _metal(0.32), xfs = [], cols = []}
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	_pools["pipe"] = {mesh = cyl, mat = _metal(0.38, Color(1.0, 0.95, 0.88)), xfs = [], cols = []}


func _pool_add(kind: String, xf: Transform3D, phase: float = -1.0) -> void:
	var pl: Dictionary = _pools[kind]
	(pl.xfs as Array).append(xf)
	(pl.cols as Array).append(Color(rng.randf() if phase < 0.0 else phase, 0, 0))


## Statisch lampje (of blokje) op een plek t.o.v. een bouwplaats.
func _lamp(p: Node3D, pos: Vector3, kind: String, size: Vector3 = Vector3.ONE * 0.35, phase: float = -1.0) -> void:
	_pool_add(kind, _gxf(p) * Transform3D(Basis.from_scale(size * s), pos * s), phase)


func _flush_pools() -> void:
	for k: String in _pools:
		var pl: Dictionary = _pools[k]
		var xfs: Array = pl.xfs
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pl.mesh
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, (pl.cols as Array)[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = pl.mat
		if pl.mat is ShaderMaterial:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# ================================================================== 1. satellieten

func _satellite() -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3.ZERO, Vector3(1.2, 1.2, 2.2), _metal(0.45))
	_box(n, Vector3(0, 0, 0.3), Vector3(1.28, 0.7, 1.0), _metal(0.7, Color(1.0, 0.75, 0.3)))
	for sx: float in [-1.0, 1.0]:
		_box(n, Vector3(sx * 1.6, 0, 0), Vector3(1.4, 0.1, 0.1), _metal(0.5))
		_box(n, Vector3(sx * 3.9, 0, 0), Vector3(3.4, 0.06, 1.6), _pools["panel"].mat)
		_glow(n, Vector3(sx * 5.7, 0, 0), "red" if sx < 0.0 else "green", 0.18)
	var dish := _cyl(n, Vector3(0, 0, -1.5), 0.9, 0.15, 0.45, _metal(0.6), Vector3(-PI * 0.5, 0, 0))
	dish.material_override = _metal(0.6)
	_cyl(n, Vector3(0, 1.4, 0), 0.03, 0.03, 1.6, _metal(0.6))
	_glow(n, Vector3(0, 2.25, 0), "strobe", 0.15)
	return n


func _satellites() -> void:
	_range = 0.0
	for i in _n(8):
		var axis := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var start := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var pivot := Node3D.new()
		pivot.position = C
		add_child(pivot)
		var alt := rng.randf_range(20.0, 30.0) if i < 4 else rng.randf_range(40.0, 85.0)
		var sat := _satellite()
		sat.position = start * (R + alt * s)
		sat.basis = Basis(axis, start, axis.cross(start)).orthonormalized()
		sat.scale = Vector3.ONE * (1.0 if i % 3 != 0 else 1.8)
		pivot.add_child(sat)
		var v := rng.randf_range(2.0, 4.5) * s
		_orbit.append([pivot, axis, v / (R + alt * s)])
		_spin.append([sat, Vector3.FORWARD, rng.randf_range(-0.15, 0.15)])
		# De eerste twee beginnen vlak boven de start, zodat je ze meteen ziet
		if i < 2:
			pivot.rotate(axis, start.signed_angle_to(Vector3.UP - axis * Vector3.UP.dot(axis), axis) + (0.15 if i == 0 else -0.25))


# ================================================================== 2. liften

func _lifts_build() -> void:
	for i in _n(7):
		var st := _site(_pick(0.7, 6.0))
		# Lobby met ramen
		_box(st, Vector3(0, 1.5, 0), Vector3(7, 3, 7), _metal(0.3), true)
		for sx: float in [-1.0, 1.0]:
			_lamp(st, Vector3(sx * 3.52, 1.8, 0), "warm_box", Vector3(0.05, 0.9, 5.5))
			_lamp(st, Vector3(0, 1.8, sx * 3.52), "warm_box", Vector3(5.5, 0.9, 0.05))
		var h := rng.randf_range(14.0, 24.0)
		# Schacht: vier stijlen en glas
		for cx: float in [-1.25, 1.25]:
			for cz: float in [-1.25, 1.25]:
				_box(st, Vector3(cx, 3.0 + h * 0.5, cz), Vector3(0.25, h, 0.25), _metal(0.45))
		_box(st, Vector3(0, 3.0 + h * 0.5, 0), Vector3(2.4, h, 2.4), _glass())
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 3.0 + h * 0.5, 0) * s), Vector3(2.6, h, 2.6) * s)
		_box(st, Vector3(0, 3.3 + h, 0), Vector3(3.2, 0.6, 3.2), _metal(0.25))
		_lamp(st, Vector3(0, 4.0 + h, 0), "red", Vector3.ONE * 0.45)
		for cx: float in [-1.5, 1.5]:
			_lamp(st, Vector3(cx, 3.6 + h, 1.5), "strobe", Vector3.ONE * 0.25)
		# Lichtjes langs een stijl
		var y := 4.0
		while y < 3.0 + h:
			_lamp(st, Vector3(1.4, y, 1.4), "amber", Vector3.ONE * 0.18)
			y += 2.0
		# Cabine
		var cab := Node3D.new()
		st.add_child(cab)
		_box(cab, Vector3(0, 1.1, 0), Vector3(2.0, 2.2, 2.0), _metal(0.22))
		_box(cab, Vector3(0, 1.2, 0), Vector3(2.08, 0.9, 2.08), _lamp_mat("warm"))
		_glow(cab, Vector3(0, 2.35, 0), "cyan_blink", 0.2)
		_lifts.append([cab, 3.05, h - 2.4, rng.randf() * 4.0, rng.randf_range(0.18, 0.3)])


# ================================================================== 3. lampjes op de romp

func _hull_lamps() -> void:
	var kinds := ["red", "red", "strobe", "amber", "amber", "green", "amber_blink", "cyan", "blue"]
	for i in _n(900):
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if i < 350:
			var a := rng.randf_range(10.0, 90.0) / SpaceMap.RADIUS
			var yaw := rng.randf() * TAU
			d = Vector3(sin(a) * cos(yaw), cos(a), sin(a) * sin(yaw))
		if not _clear_line(d):
			continue
		var k: String = kinds[rng.randi() % kinds.size()]
		var h := rng.randf_range(0.15, 1.8)
		_pool_add(k, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.18, 0.35) * s), C + d * (R + h * s)))
	# Raamrijen in de romp (lange lichtstroken)
	for i in _n(160):
		var d := _rand_near(0.5)
		if not _clear_line(d):
			continue
		var b := m.surface_basis(d, rng.randf() * TAU)
		_pool_add("warm_box", Transform3D(b.scaled(Vector3(rng.randf_range(3.0, 9.0), 0.12, 0.35) * s), C + d * (R + 0.08 * s)))


func _rand_near(near: float) -> Vector3:
	if rng.randf() < near:
		var a := rng.randf_range(10.0, 95.0) / SpaceMap.RADIUS
		var yaw := rng.randf() * TAU
		return Vector3(sin(a) * cos(yaw), cos(a), sin(a) * sin(yaw))
	return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()


# ================================================================== 4. schotelantennes

func _dishes() -> void:
	for i in _n(9):
		var st := _site(_pick(0.55, 5.0))
		_box(st, Vector3(0, 0.6, 0), Vector3(3.5, 1.2, 3.5), _metal(0.28), true)
		_cyl(st, Vector3(0, 2.6, 0), 0.45, 0.6, 3.0, _metal(0.4))
		var head := Node3D.new()
		head.position = Vector3(0, 4.1, 0) * s
		st.add_child(head)
		var tilt := Node3D.new()
		tilt.rotation.x = -rng.randf_range(0.4, 0.9)
		head.add_child(tilt)
		var big := rng.randf_range(2.6, 4.2)
		_cyl(tilt, Vector3(0, 0.6, 0), big, 0.3, 1.2, _metal(0.6), Vector3.ZERO, 20)
		_cyl(tilt, Vector3(0, 2.0, 0), 0.05, 0.05, 2.8, _metal(0.5))
		_glow(tilt, Vector3(0, 3.45, 0), "red", 0.2)
		_spin.append([head, Vector3.UP, rng.randf_range(0.08, 0.25) * (1.0 if rng.randf() < 0.5 else -1.0)])
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 2.6, 0) * s), Vector3(1.2, 3.0, 1.2) * s)


# ================================================================== 5. looplichten

func _chase_runs() -> void:
	for i in _n(12):
		var d0 := _rand_near(0.7)
		var t := Vector3(rng.randfn(), rng.randfn(), rng.randfn())
		t = (t - d0 * t.dot(d0)).normalized()
		var kind := "chase_amber" if i % 2 == 0 else "chase_cyan"
		var n := rng.randi_range(30, 60)
		for j in n:
			var th := j * 2.0 / SpaceMap.RADIUS
			var d := (d0 * cos(th) + t * sin(th)).normalized()
			if not _clear_line(d):
				continue
			for side: float in [-1.0, 1.0]:
				var dd := (d + t.cross(d) * side * 1.2 / SpaceMap.RADIUS).normalized()
				_pool_add(kind, Transform3D(Basis.from_scale(Vector3.ONE * 0.28 * s), C + dd * (R + 0.15 * s)), fposmod(-j / 12.0, 1.0))


# ================================================================== 6. stuwmotoren

func _thrusters() -> void:
	for i in _n(10):
		var st := _site(_pick(0.5, 5.0))
		var blue := i % 3 == 0
		_box(st, Vector3(0, 0.75, 0), Vector3(5, 1.5, 5), _metal(0.22), true)
		_cyl(st, Vector3(0, 2.3, 0), 1.5, 1.05, 2.0, _metal(0.35), Vector3.ZERO, 16)
		_cyl(st, Vector3(0, 3.25, 0), 1.35, 1.35, 0.1, _lamp_mat("cyan" if blue else "amber"), Vector3.ZERO, 16)
		var fh := rng.randf_range(5.0, 8.0)
		var fm := _smat(FLAME_SH, {h = fh * s, seed = rng.randf() * 10.0, e = 2.6,
			col_a = Color(0.85, 0.95, 1.0) if blue else Color(1.0, 0.9, 0.55),
			col_b = Color(0.2, 0.45, 1.0) if blue else Color(1.0, 0.3, 0.05)})
		_cyl(st, Vector3(0, 3.3 + fh * 0.5, 0), 0.0, 1.15, fh, fm, Vector3.ZERO, 14)
		_cyl(st, Vector3(0, 3.3 + fh * 0.3, 0), 0.0, 0.6, fh * 0.6, fm, Vector3.ZERO, 10)
		for k in 4:
			var a := TAU * k / 4.0
			_lamp(st, Vector3(cos(a) * 2.3, 1.6, sin(a) * 2.3), "amber_blink", Vector3.ONE * 0.3)


# ================================================================== 7. fakkels

func _gas_flares() -> void:
	for i in _n(8):
		var st := _site(_pick(0.6, 4.0))
		_cyl(st, Vector3(0, 1.0, 0), 1.5, 1.7, 2.0, _metal(0.3))
		_cyl(st, Vector3(0, 6.0, 0), 0.3, 0.38, 9.0, _metal(0.4))
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 5.0, 0) * s), Vector3(0.8, 10.0, 0.8) * s)
		_torus(st, Vector3(0, 10.4, 0), 0.5, 0.12, _metal(0.25))
		var fm := _smat(FLAME_SH, {h = 3.5 * s, seed = rng.randf() * 10.0, e = 3.0})
		_cyl(st, Vector3(0, 12.2, 0), 0.0, 0.7, 3.5, fm, Vector3.ZERO, 10)
		_lamp(st, Vector3(0.45, 5.0, 0), "red", Vector3.ONE * 0.25)
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.55, 0.2)
		ol.omni_range = 16.0 * s
		ol.light_energy = 2.2
		ol.position = Vector3(0, 12.0, 0) * s
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 120.0 * s
		ol.distance_fade_length = 30.0 * s
		st.add_child(ol)
		_flares.append([ol, 2.2, rng.randf() * 10.0])


# ================================================================== 8. zoeklichten

func _searchlights() -> void:
	for i in _n(7):
		var st := _site(_pick(0.65, 4.0))
		_box(st, Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 2.4), _metal(0.25), true)
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.6, 0) * s
		st.add_child(arm)
		var tilt := Node3D.new()
		tilt.rotation.x = -rng.randf_range(0.35, 0.7)
		arm.add_child(tilt)
		_cyl(tilt, Vector3(0, 0.2, 0), 0.75, 0.55, 1.4, _metal(0.4))
		_cyl(tilt, Vector3(0, 0.92, 0), 0.68, 0.68, 0.05, _lamp_mat("warm"))
		var bm := _smat(BEAM_SH, {col = Color(0.75, 0.85, 1.0), e = 0.55})
		_cyl(tilt, Vector3(0, 31.0, 0), 7.0, 0.6, 60.0, bm, Vector3.ZERO, 16)
		_sweep.append([arm, rng.randf() * TAU, rng.randf_range(0.6, 1.4), rng.randf_range(0.25, 0.55), rng.randf() * TAU])


# ================================================================== 9. radars

func _radars() -> void:
	for i in _n(8):
		var st := _site(_pick(0.5, 3.0))
		_cyl(st, Vector3(0, 3.5, 0), 0.22, 0.35, 7.0, _metal(0.4))
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0) * s), Vector3(0.7, 7.0, 0.7) * s)
		_cyl(st, Vector3(0, 7.1, 0), 0.9, 0.9, 0.25, _metal(0.3))
		_lamp(st, Vector3(0, 6.0, 0.4), "red", Vector3.ONE * 0.25)
		var head := Node3D.new()
		head.position = Vector3(0, 7.4, 0) * s
		st.add_child(head)
		_box(head, Vector3(0, 0.5, 0), Vector3(5.5, 0.8, 0.25), _metal(0.55), false, Vector3(-0.25, 0, 0))
		_box(head, Vector3(0, 0.2, 0.35), Vector3(0.3, 0.5, 0.6), _metal(0.3))
		_glow(head, Vector3(-2.85, 0.5, 0), "green", 0.16)
		_glow(head, Vector3(2.85, 0.5, 0), "red", 0.16)
		_spin.append([head, Vector3.UP, rng.randf_range(1.0, 2.2)])


# ================================================================== 10. hangars

func _shuttle(cargo: bool) -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3.ZERO, Vector3(1.8, 1.0, 4.2), _metal(0.55))
	_box(n, Vector3(0, 0.35, -1.9), Vector3(1.2, 0.45, 0.9), _lamp_mat("cyan"))
	_box(n, Vector3(0, 0, 0.5), Vector3(5.4, 0.15, 1.6), _metal(0.4))
	_box(n, Vector3(0, 0.8, 1.4), Vector3(0.15, 1.2, 1.2), _metal(0.4))
	if cargo:
		_box(n, Vector3(0, -0.75, 0.4), Vector3(1.5, 0.6, 2.4), _metal(0.6, Color(1.0, 0.55, 0.25)))
	for sx: float in [-1.0, 1.0]:
		_cyl(n, Vector3(sx * 0.9, 0, 2.2), 0.38, 0.38, 0.8, _metal(0.25), Vector3(PI * 0.5, 0, 0))
		var fm := _smat(FLAME_SH, {h = 1.8 * s, seed = rng.randf() * 10.0, e = 2.5, col_a = Color(0.85, 0.95, 1.0), col_b = Color(0.25, 0.45, 1.0)})
		_cyl(n, Vector3(sx * 0.9, 0, 3.5), 0.0, 0.32, 1.8, fm, Vector3(PI * 0.5, 0, 0), 8)
	_glow(n, Vector3(-2.75, 0, 0.5), "red", 0.14)
	_glow(n, Vector3(2.75, 0, 0.5), "green", 0.14)
	_glow(n, Vector3(0, 1.45, 1.4), "strobe", 0.12)
	return n


func _hangars() -> void:
	for i in _n(4):
		var st := _site(_pick(0.85, 10.0), 0.8)
		var w := 15.0
		var hh := 7.5
		var dd := 12.0
		_box(st, Vector3(0, hh, 0), Vector3(w + 1.0, 1.0, dd), _metal(0.3), true)
		_box(st, Vector3(0, hh * 0.5, -dd * 0.5), Vector3(w, hh, 0.8), _metal(0.24), true)
		for sx: float in [-1.0, 1.0]:
			_box(st, Vector3(sx * w * 0.5, hh * 0.5, 0), Vector3(0.8, hh, dd), _metal(0.26), true)
		_box(st, Vector3(0, 0.45, 0), Vector3(w, 0.3, dd), _metal(0.18))
		# Krachtveld in de opening
		_box(st, Vector3(0, hh * 0.5, dd * 0.5), Vector3(w - 0.8, hh - 0.4, 0.06), _smat(FIELD_SH, {col = Color(0.35, 0.6, 1.0), e = 1.2}))
		# Lichtjes: rand van de opening, plafond, vloerstrepen
		var x := -w * 0.5 + 0.4
		while x <= w * 0.5 - 0.3:
			_lamp(st, Vector3(x, hh - 0.25, dd * 0.5 + 0.45), "amber_blink", Vector3.ONE * 0.25, fposmod(x * 0.05, 1.0))
			x += 1.2
		for k in 4:
			_lamp(st, Vector3(-4.5 + k * 3.0, hh - 0.55, 0), "warm_box", Vector3(1.6, 0.1, dd - 2.0))
		for sx: float in [-3.0, 3.0]:
			_lamp(st, Vector3(sx, 0.62, 0), "cyan_box", Vector3(0.25, 0.04, dd - 1.5))
			for k in 10:
				_lamp(st, Vector3(sx, 0.62, dd * 0.5 + 1.0 + k * 1.6), "chase_amber", Vector3.ONE * 0.3, fposmod(k / 10.0, 1.0))
		var sh := _shuttle(i % 2 == 0)
		sh.position = Vector3(0, 1.4, -1.0) * s
		sh.rotation.y = PI
		st.add_child(sh)


# ================================================================== 11. tractorstralen

func _tractor_beams() -> void:
	for i in _n(2):
		var st := _site(_pick(0.8, 8.0), 0.6)
		_cyl(st, Vector3(0, 1.0, 0), 3.6, 4.2, 2.0, _metal(0.3), Vector3.ZERO, 20)
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0) * s), Vector3(7.0, 2.0, 7.0) * s)
		_cyl(st, Vector3(0, 3.0, 0), 5.0, 1.2, 2.0, _metal(0.5), Vector3.ZERO, 24)
		_sph(st, Vector3(0, 4.4, 0), 0.9, _lamp_mat("cyan"))
		var bm := _smat(BEAM_SH, {col = Color(0.3, 0.75, 1.0), e = 0.9, scroll = 6.0})
		_cyl(st, Vector3(0, 64.4, 0), 9.0, 1.4, 120.0, bm, Vector3.ZERO, 20)
		for k in 4:
			var a := TAU * k / 4.0
			_lamp(st, Vector3(cos(a) * 4.0, 2.2, sin(a) * 4.0), "cyan_blink", Vector3.ONE * 0.4, k * 0.25)
		for k in 4:
			var rm := _smat(PULSE_SH, {col = Color(0.4, 0.85, 1.0), e = 2.0})
			var ring := _torus(st, Vector3(0, 5.0, 0), 1.6, 0.12, rm)
			_rise.append([ring, rm, k * 0.25, 5.0, 70.0, 4.0])


# ================================================================== 12. energiepulsen in de krater

func _crater_pulses() -> void:
	var b := m.surface_basis(m.crater_dir)
	var rad := m.crater_ang * SpaceMap.RADIUS
	for k in 3:
		var rm := _smat(PULSE_SH, {col = Color(1.0, 0.3, 0.12), e = 2.0})
		var tm := TorusMesh.new()
		tm.inner_radius = 0.96
		tm.outer_radius = 1.0
		tm.rings = 64
		tm.ring_segments = 4
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = rm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_pulses.append([mi, rm, k / 3.0, 3.0 * s, rad * 0.78 * s, 3.2, b])


# ================================================================== 13. zonnepanelen

func _solar_fields() -> void:
	for i in _n(10):
		var st := _site(_pick(0.5, 9.0), 0.3)
		for gx in 6:
			for gz in 4:
				var p := Vector3((gx - 2.5) * 3.0, 1.1, (gz - 1.5) * 2.2)
				_lamp(st, p, "panel", Vector3(2.7, 0.08, 1.7))
				_lamp(st, p - Vector3(0, 0.55, 0), "dark", Vector3(0.15, 1.0, 0.15))
		for cx: float in [-1.0, 1.0]:
			for cz: float in [-1.0, 1.0]:
				_lamp(st, Vector3(cx * 9.2, 0.4, cz * 4.8), "amber", Vector3.ONE * 0.3)


# ================================================================== 14. stoom en pijpleidingen

func _steam_vents() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(1.4, 1.4) * s
	var pm_mat := StandardMaterial3D.new()
	pm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm_mat.vertex_color_use_as_albedo = true
	pm_mat.albedo_color = Color(0.85, 0.88, 0.95, 0.5)
	qm.material = pm_mat
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.5))
	var ct := CurveTexture.new()
	ct.curve = curve
	for i in _n(9):
		var st := _site(_pick(0.6, 3.0), 0.2)
		_box(st, Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 2.6), _metal(0.2))
		for k in 5:
			_box(st, Vector3(-1.0 + k * 0.5, 0.52, 0), Vector3(0.12, 0.05, 2.2), _metal(0.4))
		_lamp(st, Vector3(1.5, 0.6, 1.5), "amber_blink", Vector3.ONE * 0.25)
		var ps := GPUParticles3D.new()
		ps.amount = 18
		ps.lifetime = 2.6
		ps.preprocess = 3.0
		ps.local_coords = true
		ps.position = Vector3(0, 0.6, 0) * s
		ps.visibility_aabb = AABB(Vector3(-6, -1, -6) * s, Vector3(12, 14, 12) * s)
		var pr := ParticleProcessMaterial.new()
		pr.direction = Vector3.UP
		pr.spread = 14.0
		pr.initial_velocity_min = 2.0 * s
		pr.initial_velocity_max = 3.5 * s
		pr.gravity = Vector3.ZERO
		pr.damping_min = 0.4 * s
		pr.damping_max = 0.8 * s
		pr.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pr.emission_box_extents = Vector3(0.8, 0.1, 0.8) * s
		pr.color_ramp = ft
		pr.scale_curve = ct
		ps.process_material = pr
		ps.draw_pass_1 = qm
		ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ps.visibility_range_end = 120.0 * s
		st.add_child(ps)


func _pipelines() -> void:
	for i in _n(7):
		var d0 := _rand_near(0.6)
		var t := Vector3(rng.randfn(), rng.randfn(), rng.randfn())
		t = (t - d0 * t.dot(d0)).normalized()
		var n := rng.randi_range(18, 32)
		var seg := 3.0
		for j in n:
			var th0 := j * seg / SpaceMap.RADIUS
			var th1 := (j + 1) * seg / SpaceMap.RADIUS
			var da := (d0 * cos(th0) + t * sin(th0)).normalized()
			var db := (d0 * cos(th1) + t * sin(th1)).normalized()
			if not _clear_line(da) or not _clear_line(db):
				continue
			var side := t.cross(da).normalized()
			for k in 2:
				var off := side * (k * 1.4 - 0.7) * s
				var r := (0.5 if k == 0 else 0.35) * s
				var pa := C + da * (R + 1.3 * s) + off
				var pb := C + db * (R + 1.3 * s) + off
				var b := Basis(Quaternion(Vector3.UP, (pb - pa).normalized()))
				_pool_add("pipe", Transform3D(b * Basis.from_scale(Vector3(r * 2.0, (pb - pa).length() * 1.02, r * 2.0)), (pa + pb) * 0.5))
			if j % 3 == 0:
				var fwd := (db - da).normalized()
				var bb := Basis(side, da, -fwd).orthonormalized()
				_pool_add("dark", Transform3D(bb * Basis.from_scale(Vector3(3.0, 1.3, 0.4) * s), C + da * (R + 0.55 * s)))
			if j % 6 == 3:
				_pool_add("green", Transform3D(Basis.from_scale(Vector3.ONE * 0.25 * s), C + da * (R + 2.0 * s)))


# ================================================================== 15. vrachtshuttles

func _shuttles() -> void:
	_range = 0.0
	for i in _n(7):
		var axis := Vector3(rng.randfn(), rng.randfn() * 0.3, rng.randfn()).normalized()
		var start := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()
		var pivot := Node3D.new()
		pivot.position = C
		add_child(pivot)
		var alt := rng.randf_range(18.0, 26.0)
		var sh := _shuttle(i % 2 == 0)
		var fwd := axis.cross(start).normalized()
		sh.basis = Basis(start.cross(-fwd), start, -fwd).orthonormalized()
		sh.position = start * (R + alt * s)
		pivot.add_child(sh)
		pivot.rotate(axis, rng.randf() * TAU)
		_orbit.append([pivot, axis, rng.randf_range(5.0, 9.0) * s / (R + alt * s)])


# ================================================================== 16. hijskranen

func _cranes() -> void:
	for i in _n(5):
		var st := _site(_pick(0.6, 9.0))
		_box(st, Vector3(0, 0.6, 0), Vector3(3.2, 1.2, 3.2), _metal(0.25), true)
		_box(st, Vector3(0, 8.0, 0), Vector3(1.0, 14.0, 1.0), _metal(0.6, Color(1.0, 0.75, 0.3)), true)
		var y := 2.0
		while y < 14.0:
			_lamp(st, Vector3(0.55, y, 0.55), "amber", Vector3.ONE * 0.16)
			y += 3.0
		_lamp(st, Vector3(0, 15.9, 0), "red", Vector3.ONE * 0.4)
		var boom := Node3D.new()
		boom.position = Vector3(0, 15.3, 0) * s
		boom.rotation.y = rng.randf() * TAU
		st.add_child(boom)
		_box(boom, Vector3(4.5, 0, 0), Vector3(15.0, 0.7, 0.8), _metal(0.6, Color(1.0, 0.75, 0.3)))
		_box(boom, Vector3(-4.0, -0.3, 0), Vector3(2.5, 1.6, 1.6), _metal(0.25))
		_box(boom, Vector3(0.9, -0.9, 0), Vector3(1.4, 1.1, 1.4), _metal(0.3))
		_box(boom, Vector3(0.9, -0.9, 0.71), Vector3(1.1, 0.5, 0.02), _lamp_mat("warm"))
		_box(boom, Vector3(10.0, -3.2, 0), Vector3(0.06, 6.0, 0.06), _metal(0.2))
		_box(boom, Vector3(10.0, -7.0, 0), Vector3(2.8, 1.6, 1.6), _metal(0.5, [Color(1, 0.4, 0.2), Color(0.3, 0.6, 1), Color(0.4, 0.9, 0.5)][i % 3]))
		_glow(boom, Vector3(12.0, 0.5, 0), "red", 0.2)
		_spin.append([boom, Vector3.UP, rng.randf_range(0.06, 0.14) * (1.0 if i % 2 == 0 else -1.0)])


# ================================================================== 17. bruggen over de geul

func _bridges() -> void:
	var t1 := m.trench_n.cross(Vector3.UP).normalized()
	if t1.length() < 0.1:
		t1 = m.trench_n.cross(Vector3.FORWARD).normalized()
	var t2 := m.trench_n.cross(t1).normalized()
	var ang0 := atan2(Vector3.UP.dot(t2), Vector3.UP.dot(t1))
	var span := (SpaceMap.TRENCH_HALF + 1.6) * 2.0 + 1.0
	for off: float in [0.16, -0.2, 0.55, -0.7, 1.6, PI, PI + 1.2]:
		var ang := ang0 + off
		var dir := (t1 * cos(ang) + t2 * sin(ang)).normalized()
		var tang := (-t1 * sin(ang) + t2 * cos(ang)).normalized()
		var st := Node3D.new()
		st.transform = Transform3D(Basis(m.trench_n, dir, tang).orthonormalized(), C + dir * R)
		add_child(st)
		var y := SpaceMap.TRENCH_WALL + 0.6
		_box(st, Vector3(0, y, 0), Vector3(span, 0.9, 4.0), _metal(0.3), true)
		for sz: float in [-1.0, 1.0]:
			_box(st, Vector3(0, y + 0.9, sz * 1.85), Vector3(span, 0.9, 0.15), _metal(0.4))
			var x := -span * 0.5 + 0.5
			var k := 0
			while x < span * 0.5:
				_lamp(st, Vector3(x, y - 0.5, sz * 1.6), "chase_cyan", Vector3.ONE * 0.22, fposmod(k / 8.0, 1.0))
				x += 1.0
				k += 1
		_lamp(st, Vector3(0, y - 0.48, 0), "warm_box", Vector3(span - 1.0, 0.05, 0.4))
		for sx: float in [-1.0, 1.0]:
			_lamp(st, Vector3(sx * span * 0.5, y + 1.6, 0), "red", Vector3.ONE * 0.35)


# ================================================================== 18. hologrammen

func _holograms() -> void:
	for i in _n(3):
		var st := _site(_pick(0.8, 6.0))
		_cyl(st, Vector3(0, 0.6, 0), 1.6, 2.0, 1.2, _metal(0.3), Vector3.ZERO, 16)
		_torus(st, Vector3(0, 1.25, 0), 1.3, 0.1, _lamp_mat("cyan"), Vector3.ZERO)
		var hm := _smat(HOLO_SH, {col = Color(0.3, 0.85, 1.0), e = 1.6})
		_cyl(st, Vector3(0, 3.6, 0), 2.2, 0.8, 4.6, _smat(BEAM_SH, {col = Color(0.3, 0.8, 1.0), e = 0.4}), Vector3(PI, 0, 0), 16)
		var globe := Node3D.new()
		globe.position = Vector3(0, 8.0, 0) * s
		st.add_child(globe)
		_sph(globe, Vector3.ZERO, 3.0, hm, 24)
		_torus(globe, Vector3.ZERO, 4.2, 0.06, hm, Vector3(0.4, 0, 0.2))
		_sph(globe, Vector3(4.2, 0.6, 0), 0.4, hm, 10)
		_spin.append([globe, Vector3.UP, 0.4])
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0) * s), Vector3(3.6, 1.2, 3.6) * s)


# ================================================================== 19. asteroïdengordel

func _asteroids() -> void:
	var pivot := Node3D.new()
	pivot.position = C
	pivot.rotation = Vector3(0.35, 0.0, -0.5)
	add_child(pivot)
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 7
	rock.rings = 4
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.32, 0.29, 0.27)
	rm.roughness = 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rock
	mm.instance_count = 320
	for i in _n(320):
		var a := rng.randf() * TAU
		var r := R + rng.randf_range(75.0, 135.0) * s
		var p := Vector3(cos(a) * r, rng.randfn() * 6.0 * s, sin(a) * r)
		var sc := Vector3(rng.randf_range(1.0, 2.2), rng.randf_range(0.7, 1.6), rng.randf_range(1.0, 2.0)) * rng.randf_range(1.0, 5.5) * s
		if i % 23 == 0:
			sc *= 3.0
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)) * Basis.from_scale(sc), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = rm
	pivot.add_child(mi)
	_spin.append([pivot, Vector3.UP, 0.006])


# ================================================================== 20. reparatiedroids

func _droids_build() -> void:
	for i in _n(18):
		var tw: Array = m.towers[rng.randi() % m.towers.size()]
		var d: Vector3 = tw[0]
		var b := m.surface_basis(d, rng.randf() * TAU)
		var cpos := C + d * (R + rng.randf_range(4.0, 12.0) * s) + b.x * (float(tw[1]) * 0.5 + 2.0 * s)
		var n := Node3D.new()
		n.position = cpos
		n.basis = b
		add_child(n)
		_sph(n, Vector3.ZERO, 0.35, _metal(0.6), 10)
		_torus(n, Vector3.ZERO, 0.5, 0.05, _metal(0.3))
		_glow(n, Vector3(0, 0, -0.33), "cyan", 0.12)
		_glow(n, Vector3(0, 0.36, 0), "red", 0.08)
		_droids.append([n, cpos, b.x, b.z, b.y, rng.randf() * TAU])


# ================================================================== 21. lichtsnoeren

func _light_strings() -> void:
	for i in _n(6):
		var st := _site(_pick(0.75, 9.0))
		var half := rng.randf_range(7.0, 10.0)
		var h := rng.randf_range(7.0, 10.0)
		for sx: float in [-1.0, 1.0]:
			_box(st, Vector3(sx * half, h * 0.5, 0), Vector3(0.35, h, 0.35), _metal(0.45), true)
			_lamp(st, Vector3(sx * half, h + 0.35, 0), "red", Vector3.ONE * 0.35)
		var n := 18
		for k in n + 1:
			var t := float(k) / n
			var x := lerpf(-half, half, t)
			var y := h - 3.0 * 4.0 * t * (1.0 - t)
			_lamp(st, Vector3(x, y, 0), "amber_blink" if k % 2 == 0 else "cyan_blink", Vector3.ONE * 0.28, 0.0 if k % 2 == 0 else 0.5)
			if k < n:
				var x2 := lerpf(-half, half, t + 1.0 / n)
				var y2 := h - 3.0 * 4.0 * (t + 1.0 / n) * (1.0 - t - 1.0 / n)
				var mid := Vector3((x + x2) * 0.5, (y + y2) * 0.5, 0)
				var ln := Vector2(x2 - x, y2 - y).length()
				_box(st, mid, Vector3(ln, 0.04, 0.04), _metal(0.2), false, Vector3(0, 0, atan2(y2 - y, x2 - x)))


# ================================================================== 22. landingsbaan

func _landing_strip() -> void:
	var out := Vector3(-1, 0, 0)
	for j in 36:
		var th := (4.0 + j * 1.2) / SpaceMap.RADIUS
		var d := (Vector3.UP * cos(th) + out * sin(th)).normalized()
		var side := Vector3(0, 0, 1)
		for sx: float in [-1.0, 1.0]:
			var dd := (d + side * sx * 3.2 / SpaceMap.RADIUS).normalized()
			_pool_add("chase_white", Transform3D(m.surface_basis(dd).scaled(Vector3(0.5, 0.12, 0.5) * s), C + dd * (R + 0.12 * s)), fposmod(-j / 9.0, 1.0))
			if j % 4 == 0:
				_pool_add("blue", Transform3D(Basis.from_scale(Vector3.ONE * 0.3 * s), C + (d + side * sx * 4.4 / SpaceMap.RADIUS).normalized() * (R + 0.3 * s)))
		# Pijlen (chevrons) in het midden
		if j % 3 == 0:
			var b := m.surface_basis(d)
			for sx: float in [-1.0, 1.0]:
				var p := C + d * (R + 0.06 * s) + Vector3(0, 0, sx * 0.6 * s)
				var rb := b * Basis(Vector3.UP, sx * 0.6)
				_pool_add("amber_box", Transform3D(rb.scaled(Vector3(0.18, 0.05, 1.4) * s), p))


# ================================================================== 23. energiespoelen

func _tesla_coils() -> void:
	for i in _n(6):
		var st := _site(_pick(0.6, 4.0))
		_cyl(st, Vector3(0, 0.5, 0), 1.2, 1.5, 1.0, _metal(0.25))
		_cyl(st, Vector3(0, 4.5, 0), 0.35, 0.45, 7.0, _metal(0.45))
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 4.5, 0) * s), Vector3(1.0, 8.0, 1.0) * s)
		for k in 4:
			_torus(st, Vector3(0, 2.4 + k * 1.4, 0), 0.9 - k * 0.1, 0.16, _metal(0.6, Color(1.0, 0.7, 0.45)))
		var tm := _smat(TESLA_SH, {col = Color(0.65, 0.4, 1.0), e = 3.0, seed = rng.randf() * 10.0})
		_sph(st, Vector3(0, 8.6, 0), 1.1, tm, 14)
		_torus(st, Vector3(0, 8.6, 0), 1.7, 0.1, tm, Vector3(PI * 0.5, 0, 0))


# ================================================================== 24. observatiekoepels

func _domes() -> void:
	for i in _n(6):
		var st := _site(_pick(0.65, 8.0), 0.2)
		var r := rng.randf_range(4.0, 5.5)
		_cyl(st, Vector3(0, 0.4, 0), r + 0.5, r + 0.8, 0.8, _metal(0.28), Vector3.ZERO, 24)
		_cyl(st, Vector3(0, 0.85, 0), r - 0.2, r - 0.2, 0.08, _smat(LAMP_SH, {col = Color(1.0, 0.85, 0.6), e = 0.6}), Vector3.ZERO, 24)
		for k in 5:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(0.5, r - 1.5)
			_box(st, Vector3(cos(a) * rr, 1.3, sin(a) * rr), Vector3(1.0, 0.8, 0.6), _metal(0.4))
			_lamp(st, Vector3(cos(a) * rr, 1.8, sin(a) * rr), "warm", Vector3.ONE * 0.2)
		_sph(st, Vector3(0, 0.8, 0), r, _glass(), 28, true)
		_solid_sphere(st, Vector3(0, 0.8, 0), r)
		for k in 28:
			var a := TAU * k / 28.0
			_lamp(st, Vector3(cos(a) * (r + 0.65), 0.85, sin(a) * (r + 0.65)), "chase_cyan", Vector3.ONE * 0.22, fposmod(k / 7.0, 1.0))


# ================================================================== 25. ring in de verte

func _far_ring() -> void:
	_range = 0.0
	var dir := Vector3(0.2, sin(deg_to_rad(24.0)), -cos(deg_to_rad(24.0))).normalized()
	var n := Node3D.new()
	n.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), dir * 430.0 * s)
	add_child(n)
	n.rotate_object_local(Vector3.RIGHT, 1.15)
	var spinner := Node3D.new()
	n.add_child(spinner)
	var rr := 95.0
	var segs := 36
	var lights: Array = []
	for k in segs:
		if k >= 27 and k < 33:
			continue  # nog niet af: een gat
		var a := TAU * k / segs
		var p := Vector3(cos(a), 0, sin(a)) * rr
		var b := Basis(Vector3.UP, -a)
		var bl := _box(spinner, p, Vector3(5.0, 5.0, 17.0), _metal(0.3), false)
		bl.basis = b
		bl.position = p * s
		for j in 6:
			lights.append(Transform3D(b.scaled(Vector3.ONE * 1.1 * s), (p + b * Vector3(-2.6, rng.randf_range(-1.8, 1.8), (j - 2.5) * 2.6)) * s))
		if k == 26 or k == 33:
			# Steigers aan de open uiteinden
			for j in 6:
				var sp := _box(spinner, p + b * Vector3(0, 0, (8.5 + j * 2.0) * (1.0 if k == 26 else -1.0)), Vector3(4.0, 0.3, 0.3), _metal(0.5))
				sp.basis = b * Basis(Vector3.FORWARD, 0.8 * (1 if j % 2 == 0 else -1))
	for k in 3:
		var a := TAU * k / 3.0 + 0.3
		var sp := _box(spinner, Vector3(cos(a), 0, sin(a)) * rr * 0.5, Vector3(2.0, 2.0, rr), _metal(0.35))
		sp.basis = Basis(Vector3.UP, -a + PI * 0.5)
	_cyl(spinner, Vector3.ZERO, 12.0, 12.0, 10.0, _metal(0.35), Vector3.ZERO, 24)
	_cyl(spinner, Vector3(0, 6.0, 0), 5.0, 9.0, 2.0, _lamp_mat("cyan"), Vector3.ZERO, 24)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 6
	sph.rings = 3
	mm.mesh = sph
	mm.instance_count = lights.size()
	for i in lights.size():
		mm.set_instance_transform(i, lights[i])
		mm.set_instance_color(i, Color(rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _smat(LAMP_SH, {col = Color(1.0, 0.85, 0.6), e = 4.0, rate = 0.15, duty = 0.85})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spinner.add_child(mi)
	_spin.append([spinner, Vector3.UP, 0.03])


# ================================================================== 26. geschutbatterijen

func _batteries() -> void:
	var bolt_mat := _smat(PULSE_SH, {col = Color(1.0, 0.2, 0.12), e = 5.0})
	for i in _n(5):
		var st := _site(_pick(0.6, 6.0))
		_box(st, Vector3(0, 0.8, 0), Vector3(4.5, 1.6, 4.5), _metal(0.24), true)
		_cyl(st, Vector3(0, 2.0, 0), 1.6, 1.9, 0.8, _metal(0.35), Vector3.ZERO, 16)
		var yaw := rng.randf() * TAU
		var pitch := rng.randf_range(0.5, 0.9)
		var aim := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
		var dirv := aim * Vector3(0, 0, -1)
		for sx: float in [-0.5, 0.5]:
			var base := Vector3(0, 2.6, 0) + aim * Vector3(sx, 0, 0)
			var mid := base + dirv * 2.4
			var bar := _cyl(st, mid, 0.2, 0.25, 4.8, _metal(0.45))
			bar.basis = Basis(Quaternion(Vector3.UP, dirv))
			bar.position = mid * s
			var bm := CapsuleMesh.new()
			bm.radius = 0.18 * s
			bm.height = 3.0 * s
			var b := _mi(st, bm, bolt_mat, base + dirv * 5.0)
			b.basis = Basis(Quaternion(Vector3.UP, dirv))
			b.visible = false
			_salvo.append([b, (base + dirv * 5.0) * s, dirv, 0.0, rng.randf_range(0.5, 4.0) + (0.12 if sx > 0.0 else 0.0)])
		_lamp(st, Vector3(2.0, 1.7, 2.0), "red", Vector3.ONE * 0.3)


# ================================================================== 27. navigatieboeien

func _buoys() -> void:
	var t := Vector3(0, 0, -1)
	var side := Vector3(1, 0, 0)
	for j in 14:
		var th := (14.0 + j * 9.0) / SpaceMap.RADIUS
		var d := (Vector3.UP * cos(th) + t * sin(th)).normalized()
		if not _clear_line(d):
			continue
		for sx: float in [-1.0, 1.0]:
			var dd := (d + side * sx * 5.0 / SpaceMap.RADIUS).normalized()
			var p := C + dd * (R + 9.0 * s)
			var n := Node3D.new()
			n.basis = m.surface_basis(dd)
			n.position = p
			add_child(n)
			_sph(n, Vector3.ZERO, 0.6, _metal(0.5), 4)
			_cyl(n, Vector3(0, -0.9, 0), 0.05, 0.05, 1.2, _metal(0.4))
			_glow(n, Vector3(0, 0.75, 0), "green" if sx > 0.0 else "red", 0.25, fposmod(j * 0.12, 1.0))
			_bob.append([n, p, dd, j * 0.7 + sx])


# ================================================================== 28. schildgenerators

func _shield_generators() -> void:
	for i in _n(2):
		var st := _site(_pick(0.8, 14.0), 0.3)
		_cyl(st, Vector3(0, 0.6, 0), 3.0, 3.4, 1.2, _metal(0.3), Vector3.ZERO, 20)
		_cyl(st, Vector3(0, 3.5, 0), 0.8, 1.2, 5.0, _metal(0.45), Vector3.ZERO, 12)
		m._collide(_gxf(st) * Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0) * s), Vector3(2.2, 6.0, 2.2) * s)
		_sph(st, Vector3(0, 6.6, 0), 1.3, _smat(TESLA_SH, {col = Color(0.3, 0.8, 1.0), e = 2.5, seed = rng.randf() * 10.0}), 14)
		for k in 6:
			var a := TAU * k / 6.0
			_box(st, Vector3(cos(a) * 3.6, 1.8, sin(a) * 3.6), Vector3(0.5, 2.4, 0.5), _metal(0.35))
			_lamp(st, Vector3(cos(a) * 3.6, 3.15, sin(a) * 3.6), "cyan_blink", Vector3.ONE * 0.3, k / 6.0)
		_sph(st, Vector3(0, 0.3, 0), 11.0, _smat(HEX_SH, {col = Color(0.3, 0.75, 1.0), e = 0.9}), 40, true)
