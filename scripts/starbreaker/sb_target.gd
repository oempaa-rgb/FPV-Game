class_name SBTarget
extends SpaceEnemy
## Missiedoelen van Starbreaker: vaste objecten op de romp en onderdelen van grote schepen.
## Ze gebruiken dezelfde schade/punten-route als de vijanden (SwarmGame), maar bewegen niet.
##
## De oorsprong van de node is het midden van het raakbare deel (zodat schoten goed raken);
## het model hangt daaronder tot op de romp. Een StaticBody zorgt dat je er niet doorheen vliegt.

const T := {
	# straal, hp, xp, punten, hoogte van het midden boven de voet
	"relay": [2.8, 110.0, 10, 1500, 6.2],
	"shieldgen": [2.6, 130.0, 12, 1800, 2.4],
	"pylon": [2.2, 150.0, 12, 2000, 6.0],
	"core": [3.8, 420.0, 30, 6000, 5.0],
	"vent": [2.4, 120.0, 12, 2000, 1.2],
	"reactor": [5.0, 650.0, 40, 10000, 6.5],
	"engine": [1.9, 80.0, 10, 1500, 0.0],
	"engine_big": [2.8, 160.0, 15, 2500, 0.0],
	"battery": [1.8, 110.0, 10, 1500, 0.0],
	"freezer": [1.7, 90.0, 10, 1500, 0.0],
	"bridge": [4.2, 520.0, 40, 8000, 0.0],
	"satellite": [3.6, 140.0, 10, 2000, 0.0],
	"truck": [2.4, 95.0, 10, 1800, 1.4],
	# Nightjar (eindbaas Blackout): lantaarns, zeisbladen en het hart
	"nj_pod": [1.7, 75.0, 8, 1200, 0.0],
	"nj_blade": [3.2, 150.0, 15, 2500, 0.0],
	"nj_heart": [2.8, 300.0, 40, 10000, 0.0],
}
const TNAMES := {"relay": "SENSOR RELAY", "shieldgen": "SHIELD GENERATOR", "pylon": "CAPACITOR PYLON",
	"core": "SUPERLASER CORE", "vent": "COOLING VENT", "reactor": "REACTOR", "engine": "ENGINE",
	"engine_big": "ENGINE", "battery": "GUN BATTERY", "freezer": "FREEZE TURRET", "bridge": "BRIDGE", "satellite": "SENSOR SATELLITE", "truck": "FUEL TRUCK"}

const SOLAR_SH := "shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 cell_col = vec3(0.08, 0.16, 0.42);
void fragment() {
	vec2 g = fract(UV * vec2(14.0, 5.0));
	float line = 1.0 - step(0.06, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
	ALBEDO = mix(cell_col, vec3(0.75), line);
	METALLIC = 0.7;
	ROUGHNESS = 0.25;
	EMISSION = cell_col * 0.6 * (1.0 - line);
}"

## Schild (var shielded staat in SwarmEnemy): zolang dat aan staat doen schoten niets.
## Schildgenerator: de bel valt weg als de drone binnen deze afstand komt.
var bubble_r := 0.0
var shield_mi: MeshInstance3D
var _shield_pow := 1.0
var _shield_hit := 0.0
var visual: Node3D
var meshes: Array[MeshInstance3D] = []
var spinners: Array = []  # [node, as, snelheid]
var blinkers: Array = []  # [StandardMaterial3D, kleur, tempo, fase]
var center_h := 0.0
var rise := 1.0  # 0..1: komt omhoog uit de romp (reactor)
var _base_xf := Transform3D()
var col_body: StaticBody3D
## Voor scheepsonderdelen: het schip waar hij op zit (beweegt mee).
var host: Node3D


func setup_target(k: String, scale_s: float, hp_mult: float) -> void:
	kind = k
	s = scale_s
	var st: Array = T[k]
	radius = float(st[0]) * s
	hp = float(st[1]) * hp_mult
	max_hp = hp
	xp = int(st[2])
	points = int(st[3])
	center_h = float(st[4]) * s
	size = 1.0
	speed = 0.0
	dmg = 7.0
	air = true
	anchored = true
	boss = true
	objective = true
	seed_f = randf() * 100.0
	_fire_cd = randf_range(1.0, 2.5)
	visual = Node3D.new()
	visual.position = Vector3(0, -center_h, 0)
	add_child(visual)
	match k:
		"relay": _build_relay()
		"shieldgen": _build_shieldgen()
		"pylon": _build_pylon()
		"core": _build_core(Color(1.0, 0.35, 0.12), 3.2)
		"reactor": _build_core(Color(1.0, 0.3, 0.9), 4.4)
		"vent": _build_vent()
		"engine": _build_engine(1.6)
		"engine_big": _build_engine(2.6)
		"battery": _build_battery()
		"freezer": _build_freezer()
		"bridge": _build_bridge()
		"satellite": _build_satellite()
		"truck": _build_truck()
		"nj_pod": _build_nj_pod()
		"nj_blade": _build_nj_blade()
		"nj_heart": _build_nj_heart()


func display_name() -> String:
	if title != "":
		return title
	return TNAMES.get(kind, kind.to_upper())


## Op de romp zetten: voet op punt `base`, lokale Y = `up`.
func place(base: Vector3, b: Basis) -> void:
	_base_xf = Transform3D(b, base)
	transform = Transform3D(b, base + b.y * center_h)


func update(dt: float, g: SwarmGame) -> void:
	anim += dt
	timer -= dt
	_fire_cd -= dt
	for sp: Array in spinners:
		(sp[0] as Node3D).rotate_object_local(sp[1], float(sp[2]) * dt)
	for bl: Array in blinkers:
		var m := bl[0] as StandardMaterial3D
		var on := 0.5 + 0.5 * sin(anim * float(bl[2]) + float(bl[3]))
		m.emission_energy_multiplier = 0.3 + 3.5 * pow(on, 4.0)
	if rise < 1.0:
		rise = minf(1.0, rise + dt / 2.5)
		var b := _base_xf.basis
		transform = Transform3D(b, _base_xf.origin + b.y * (center_h - (1.0 - ease(rise, 0.5)) * center_h * 1.6))
	# Schildgenerator: bel valt weg als je dichtbij komt
	if bubble_r > 0.0 and shield_mi != null:
		var inside := position.distance_to(g.dpos) < bubble_r * 1.05
		shielded = not inside
		_shield_pow = lerpf(_shield_pow, 0.12 if inside else 1.0, 1.0 - exp(-dt * 6.0))
		if inside:
			_shield_pow *= 0.6 + 0.4 * absf(sin(anim * 23.0))
	if shield_mi != null:
		_shield_hit = maxf(0.0, _shield_hit - dt * 3.0)
		var sm := shield_mi.material_override as ShaderMaterial
		sm.set_shader_parameter("power", _shield_pow if bubble_r > 0.0 else (1.0 if shielded else 0.0))
		sm.set_shader_parameter("hit", _shield_hit)
		shield_mi.visible = bubble_r > 0.0 or shielded
	if kind == "battery":
		_battery(dt, g)
	elif kind == "freezer":
		_freezer(dt, g)
	if flash > 0.0:
		flash -= dt
		var fm: Material = SwarmMeshes.flash_mat() if flash > 0.0 else null
		for mi in meshes:
			mi.material_overlay = fm


func shield_hit() -> void:
	_shield_hit = 1.0


func _battery(dt: float, g: SwarmGame) -> void:
	if head == null:
		return
	var to := g.dpos - position
	var dist := to.length()
	var b := global_basis.orthonormalized()
	var local := b.inverse() * to
	var yaw := atan2(-local.x, -local.z)
	var pitch := atan2(local.y, Vector2(local.x, local.z).length())
	head.rotation = Vector3(clampf(pitch, -0.2, 1.2), lerp_angle(head.rotation.y, yaw, 1.0 - exp(-dt * 3.0)), 0)
	if dist < 60.0 * s and local.y > -0.5 * s and _fire_cd <= 0.0:
		_fire_cd = randf_range(1.4, 2.2)
		var hb := head.global_basis
		var muzzle := head.global_position - hb.z.normalized() * 1.6 * s
		var sp := 32.0 * s
		var aim := g.dpos + g.dvel * (dist / sp) * 0.8
		var d := (aim - muzzle).normalized()
		var side := hb.x.normalized() * 0.35 * s
		g.enemy_laser(muzzle + side, d * sp, dmg, Color(1.0, 0.35, 0.2))
		g.enemy_laser(muzzle - side, d * sp, dmg, Color(1.0, 0.35, 0.2))
		g.play_at("zap", muzzle, 0.6, -4.0)


## Vries-turret op een vrachtschip: laadt zichtbaar op (blauwe gloed), schiet dan een trage
## ijsbol. Raakt die je drone, dan bevriest hij even (afgeremd, ijs op het scherm).
var _ice: Array = []  # [MeshInstance3D, snelheid, levensduur]
var _charge := 0.0
var _charge_mat: StandardMaterial3D


func _freezer(dt: float, g: SwarmGame) -> void:
	if head == null:
		return
	var to := g.dpos - position
	var dist := to.length()
	var b := global_basis.orthonormalized()
	var local := b.inverse() * to
	var yaw := atan2(-local.x, -local.z)
	var pitch := atan2(local.y, Vector2(local.x, local.z).length())
	head.rotation = Vector3(clampf(pitch, -0.3, 1.3), lerp_angle(head.rotation.y, yaw, 1.0 - exp(-dt * 2.5)), 0)
	if _charge > 0.0:
		_charge -= dt
		if _charge_mat != null:
			_charge_mat.emission_energy_multiplier = 1.0 + 7.0 * (1.0 - _charge / 0.8) * (0.7 + 0.3 * sin(anim * 40.0))
		if _charge <= 0.0:
			_fire_ice(dist, g)
	elif dist < 75.0 * s and local.y > -0.5 * s and _fire_cd <= 0.0:
		_charge = 0.8
		g.play_at("blip", position, 0.5, -4.0)
	elif _charge_mat != null:
		_charge_mat.emission_energy_multiplier = 1.0
	for o: Array in _ice.duplicate():
		var mi := o[0] as MeshInstance3D
		o[2] = float(o[2]) - dt
		# Licht zoekend: buigt een beetje naar de drone
		var v: Vector3 = o[1]
		var want := (g.dpos - mi.global_position).normalized() * v.length()
		v = v.lerp(want, 1.0 - exp(-dt * 0.6))
		o[1] = v
		var p0 := mi.global_position
		mi.global_position += v * dt
		mi.rotate_y(dt * 5.0)
		# Over het hele stukje van deze frame kijken (geen doorschieten bij lage fps)
		var hit_p := Geometry3D.get_closest_point_to_segment(g.dpos, p0, mi.global_position)
		if hit_p.distance_to(g.dpos) < 1.7 * s:
			g.freeze(2.4, mi.global_position)
			g.add_fx(mi.global_position, 0.4 * s, 3.0 * s, 0.35, Color(0.6, 0.95, 1.0, 0.9))
			mi.queue_free()
			_ice.erase(o)
		elif float(o[2]) <= 0.0:
			mi.queue_free()
			_ice.erase(o)


func _fire_ice(dist: float, g: SwarmGame) -> void:
	_fire_cd = randf_range(3.5, 5.0)
	var muzzle := head.global_position - head.global_basis.z.normalized() * 1.8 * s
	var sp := 19.0 * s
	var aim := g.dpos + g.dvel * (dist / sp) * 0.6
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55 * s
	sm.height = 1.1 * s
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = _glow(Color(0.55, 0.95, 1.0), 4.0)
	mi.top_level = true
	add_child(mi)
	mi.global_position = muzzle
	_ice.append([mi, (aim - muzzle).normalized() * sp, 4.5])
	g.play_at("zap", muzzle, 0.35, -2.0)


# ================================================================== modellen

func _metal(gray: float, tint: Color = Color(1, 1, 1)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(gray * tint.r, gray * tint.g, gray * tint.b)
	m.metallic = 0.65
	m.roughness = 0.4
	return m


func _glow(c: Color, e: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos * s
	mi.rotation_degrees = rot_deg
	(parent if parent != null else visual).add_child(mi)
	meshes.append(mi)
	return mi


func _cyl(rt: float, rb: float, h: float, seg: int = 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt * s
	c.bottom_radius = rb * s
	c.height = h * s
	c.radial_segments = seg
	return c


func _boxm(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z) * s
	return b


func _sphm(r: float, hemi: bool = false) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r * s
	m.height = (r if hemi else r * 2.0) * s
	m.is_hemisphere = hemi
	m.radial_segments = 24
	m.rings = 12
	return m


func _torm(r: float, t: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = (r - t) * s
	m.outer_radius = (r + t) * s
	m.rings = 48
	m.ring_segments = 8
	return m


func _blink(c: Color, rate: float, pos: Vector3, r: float = 0.25, parent: Node3D = null) -> void:
	var m := _glow(c, 2.0)
	_add(_sphm(r), m, pos, Vector3.ZERO, parent)
	blinkers.append([m, c, rate, randf() * TAU])


func _collider(shape: Shape3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	if col_body == null:
		col_body = StaticBody3D.new()
		col_body.set_meta("sb_target", self)
		visual.add_child(col_body)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos * s
	cs.rotation_degrees = rot_deg
	col_body.add_child(cs)


func _box_col(x: float, y: float, z: float, pos: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = Vector3(x, y, z) * s
	_collider(b, pos)


func _cyl_col(r: float, h: float, pos: Vector3) -> void:
	var c := CylinderShape3D.new()
	c.radius = r * s
	c.height = h * s
	_collider(c, pos)


func _sph_col(r: float, pos: Vector3) -> void:
	var c := SphereShape3D.new()
	c.radius = r * s
	_collider(c, pos)


func _shield(r: float, col: Color) -> void:
	shield_mi = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r * s
	sm.height = r * 2.0 * s
	sm.radial_segments = 48
	sm.rings = 24
	shield_mi.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sb_shield.gdshader")
	m.set_shader_parameter("col", col)
	shield_mi.material_override = m
	shield_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shield_mi)


## Sensorsatelliet (missie 1): zweeft los in de ruimte rond het fort. Romp met ringen, twee grote
## zonnepanelen, een draaiende schotel en knipperlichten.
func _build_satellite() -> void:
	var dark := _metal(0.25)
	var hullm := _metal(0.6, Color(0.95, 0.93, 0.85))
	_add(_cyl(1.3, 1.3, 3.6, 12), hullm, Vector3.ZERO)
	_add(_cyl(0.9, 1.3, 0.8, 12), dark, Vector3(0, -2.2, 0))
	_add(_torm(1.45, 0.12), _glow(Color(1.0, 0.35, 0.2), 2.5), Vector3(0, 1.0, 0))
	_add(_torm(1.45, 0.12), _glow(Color(1.0, 0.35, 0.2), 2.5), Vector3(0, -1.0, 0))
	_cyl_col(1.4, 4.4, Vector3(0, -0.3, 0))
	var solar := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SOLAR_SH
	solar.shader = sh
	for side: float in [-1.0, 1.0]:
		_add(_cyl(0.12, 0.12, 2.0), dark, Vector3(side * 2.2, 0, 0), Vector3(0, 0, 90))
		var w := _add(_boxm(6.5, 0.1, 2.6), solar, Vector3(side * 6.4, 0, 0))
		w.rotation_degrees = Vector3(18.0 * side, 0, 0)
		_box_col(6.5, 0.4, 2.6, Vector3(side * 6.4, 0, 0))
		_blink(Color(1.0, 0.15, 0.1) if side < 0 else Color(0.2, 1.0, 0.3), 2.5, Vector3(side * 9.8, 0, 0), 0.3)
	var head_n := Node3D.new()
	head_n.position = Vector3(0, 2.1, 0) * s
	visual.add_child(head_n)
	spinners.append([head_n, Vector3.UP, 0.5])
	_add(_cyl(0.15, 0.25, 1.2), dark, Vector3(0, 0.4, 0), Vector3.ZERO, head_n)
	var dish := _add(_sphm(1.9, true), _metal(0.75, Color(0.95, 0.97, 1.0)), Vector3(0, 1.2, 0.3), Vector3(-130, 0, 0), head_n)
	dish.scale = Vector3(1.0, 0.35, 1.0)
	_blink(Color(0.4, 1.0, 1.0), 1.6, Vector3(0, 1.9, -1.0), 0.3, head_n)
	_shield(10.5, Color(0.4, 0.8, 1.0))


## Sensorrelais: voet, mast, grote schotel die langzaam ronddraait, rode bakens.
func _build_relay() -> void:
	var dark := _metal(0.22)
	var mid := _metal(0.45, Color(0.9, 0.95, 1.0))
	_add(_cyl(1.6, 2.0, 1.2), dark, Vector3(0, 0.6, 0))
	_add(_cyl(0.35, 0.5, 5.5), mid, Vector3(0, 3.8, 0))
	_cyl_col(1.9, 1.2, Vector3(0, 0.6, 0))
	_cyl_col(0.5, 5.5, Vector3(0, 3.8, 0))
	var head_n := Node3D.new()
	head_n.position = Vector3(0, 6.4, 0) * s
	visual.add_child(head_n)
	spinners.append([head_n, Vector3.UP, 0.35])
	var dish := _add(_sphm(3.0, true), _metal(0.7, Color(0.95, 0.97, 1.0)), Vector3(0, 0.2, 0.4), Vector3(-115, 0, 0), head_n)
	dish.scale = Vector3(1.0, 0.35, 1.0)
	_add(_cyl(0.05, 0.18, 2.6), dark, Vector3(0, 0.9, -0.9), Vector3(-25, 0, 0), head_n)
	_blink(Color(0.4, 1.0, 1.0), 2.0, Vector3(0, 2.05, -1.5), 0.3, head_n)
	_sph_col(2.6, Vector3(0, 6.4, 0))
	for k in 3:
		var a := TAU * k / 3.0
		_add(_cyl(0.12, 0.12, 4.0), dark, Vector3(cos(a) * 1.3, 2.4, sin(a) * 1.3), Vector3(cos(a + PI * 0.5) * 14.0, 0, sin(a + PI * 0.5) * 14.0))
	_blink(Color(1.0, 0.15, 0.1), 3.0, Vector3(1.7, 1.3, 0))
	_blink(Color(1.0, 0.15, 0.1), 3.0, Vector3(-1.7, 1.3, 0))


## Schildgenerator: achthoekige voet, koepel, spits met gloeiende ringen en een eigen schildbel.
func _build_shieldgen() -> void:
	var dark := _metal(0.2)
	_add(_cyl(2.6, 3.0, 1.4, 8), dark, Vector3(0, 0.7, 0))
	_add(_sphm(2.1, true), _metal(0.55, Color(0.85, 0.9, 1.0)), Vector3(0, 1.4, 0))
	_add(_cyl(0.12, 0.3, 5.0), dark, Vector3(0, 4.6, 0))
	var glow := _glow(Color(0.35, 0.8, 1.0), 3.0)
	for k in 3:
		var t := _add(_torm(0.9 - k * 0.2, 0.08), glow, Vector3(0, 3.6 + k * 1.1, 0))
		spinners.append([t, Vector3.RIGHT if k % 2 == 0 else Vector3.FORWARD, 1.5 + k])
	_blink(Color(0.4, 0.9, 1.0), 4.0, Vector3(0, 7.2, 0), 0.35)
	_cyl_col(2.8, 1.4, Vector3(0, 0.7, 0))
	_sph_col(2.1, Vector3(0, 1.4, 0))
	bubble_r = 8.5 * s
	_shield(8.5, Color(0.3, 0.75, 1.0))
	shield_mi.position = Vector3(0, -center_h + 1.0 * s, 0)


## Condensatorpilaar op de kraterrand: zuil met gloeiende spoelen.
func _build_pylon() -> void:
	var dark := _metal(0.18)
	_add(_cyl(1.6, 2.2, 1.6, 8), dark, Vector3(0, 0.8, 0))
	_add(_cyl(0.8, 1.0, 10.0, 12), _metal(0.35), Vector3(0, 6.0, 0))
	var glow := _glow(Color(1.0, 0.45, 0.12), 3.5)
	for k in 6:
		var t := _add(_torm(1.15, 0.18), glow, Vector3(0, 2.8 + k * 1.45, 0))
		blinkers.append([glow, Color(1.0, 0.45, 0.12), 2.5, float(k)])
		t.rotation_degrees = Vector3(90, 0, 0)
	_add(_sphm(1.3), _glow(Color(1.0, 0.7, 0.3), 4.0), Vector3(0, 11.4, 0))
	_cyl_col(1.2, 11.0, Vector3(0, 5.8, 0))
	_sph_col(1.4, Vector3(0, 11.4, 0))


## Kern van de superlaser / de reactor: gloeiende bol met draaiende ringen.
func _build_core(c: Color, r: float) -> void:
	var hot := _glow(c, 5.0)
	_add(_sphm(r), hot, Vector3(0, center_h / s, 0))
	var ringm := _metal(0.35)
	for k in 3:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, center_h, 0)
		pivot.rotation_degrees = Vector3(60 * k, 30 * k, 0)
		visual.add_child(pivot)
		_add(_torm(r * (1.35 + k * 0.18), 0.22), ringm, Vector3.ZERO, Vector3.ZERO, pivot)
		_add(_torm(r * (1.35 + k * 0.18), 0.08), _glow(c, 2.5), Vector3(0, 0.0, 0), Vector3.ZERO, pivot).scale = Vector3(1.02, 1.6, 1.02)
		spinners.append([pivot, Vector3.UP if k != 1 else Vector3.RIGHT, 0.8 + k * 0.5])
	var light := OmniLight3D.new()
	light.light_color = c
	light.omni_range = r * 7.0 * s
	light.light_energy = 3.0
	light.position = Vector3(0, center_h, 0)
	visual.add_child(light)
	_sph_col(r * 0.95, Vector3(0, center_h / s, 0))
	_shield(r * 1.9, Color(c.r * 0.6 + 0.3, c.g * 0.6 + 0.3, 1.0))
	shield_mi.position = Vector3.ZERO


## Koelventiel in de geul: rooster met hete gloed en stoom.
func _build_vent() -> void:
	var dark := _metal(0.16)
	_add(_boxm(5.2, 1.0, 4.0), dark, Vector3(0, 0.5, 0))
	var hot := _glow(Color(1.0, 0.4, 0.1), 4.0)
	blinkers.append([hot, Color(1.0, 0.4, 0.1), 3.0, 0.0])
	_add(_boxm(4.4, 0.2, 3.2), hot, Vector3(0, 1.0, 0))
	for k in 7:
		_add(_boxm(0.18, 0.3, 3.3), dark, Vector3(-1.95 + k * 0.65, 1.15, 0))
	for sx: float in [-1.0, 1.0]:
		_add(_cyl(0.5, 0.6, 2.6), _metal(0.3), Vector3(sx * 2.0, 1.8, 1.4))
		_blink(Color(1.0, 0.6, 0.15), 5.0, Vector3(sx * 2.0, 3.2, 1.4), 0.3)
	_box_col(5.2, 1.3, 4.0, Vector3(0, 0.65, 0))
	var steam := GPUParticles3D.new()
	steam.amount = 40
	steam.lifetime = 2.5
	steam.local_coords = false
	steam.position = Vector3(0, 1.2, 0) * s
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.0, 0.1, 1.4) * s
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 2.0 * s
	pm.initial_velocity_max = 4.0 * s
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.8
	pm.scale_max = 2.0
	pm.color = Color(1.0, 0.6, 0.35, 0.35)
	steam.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(1.2, 1.2) * s
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(1.0, 0.55, 0.3, 0.5)
	qm.material = sm
	steam.draw_pass_1 = qm
	visual.add_child(steam)


## Motor van een schip: straalpijp met blauwe gloed (wijst naar achteren, lokale +Z).
func _build_engine(r: float) -> void:
	_add(_cyl(r * 0.8, r, r * 2.2), _metal(0.3), Vector3(0, 0, 0), Vector3(90, 0, 0))
	var g := _glow(Color(0.35, 0.7, 1.0), 6.0)
	_add(_cyl(r * 0.7, r * 0.7, 0.2), g, Vector3(0, 0, r * 1.12), Vector3(90, 0, 0))
	var flame := _add(_cyl(r * 0.6, 0.05, r * 3.0), _glow(Color(0.4, 0.75, 1.0), 4.0), Vector3(0, 0, r * 2.6), Vector3(-90, 0, 0))
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blinkers.append([g, Color(0.35, 0.7, 1.0), 9.0, 0.0])


## Geschutsbatterij op een schip: voet + draaiende kop met dubbele loop.
func _build_battery() -> void:
	_add(_cyl(1.3, 1.6, 0.8, 10), _metal(0.25), Vector3(0, -0.6, 0))
	head = MeshInstance3D.new()
	head.position = Vector3(0, 0.3, 0) * s
	visual.add_child(head)
	var hn := Node3D.new()
	head.add_child(hn)
	_add(_boxm(2.0, 1.0, 2.2), _metal(0.4), Vector3.ZERO, Vector3.ZERO, head)
	for sx: float in [-1.0, 1.0]:
		_add(_cyl(0.16, 0.2, 2.6), _metal(0.15), Vector3(sx * 0.35, 0.1, -2.0), Vector3(90, 0, 0), head)
	_blink(Color(1.0, 0.3, 0.2), 4.0, Vector3(0, 0.6, 0.6), 0.18, head)
	visual.position = Vector3.ZERO


func _build_freezer() -> void:
	_add(_cyl(1.2, 1.5, 0.7, 8), _metal(0.3, Color(0.8, 0.9, 1.0)), Vector3(0, -0.5, 0))
	head = MeshInstance3D.new()
	head.position = Vector3(0, 0.3, 0) * s
	visual.add_child(head)
	_add(_boxm(1.8, 1.0, 1.8), _metal(0.55, Color(0.8, 0.9, 1.0)), Vector3.ZERO, Vector3.ZERO, head)
	# IJskristal bovenop: gloeit op als hij laadt
	_charge_mat = _glow(Color(0.45, 0.9, 1.0), 1.0)
	_add(_sphm(0.75), _charge_mat, Vector3(0, 0.75, 0.2), Vector3.ZERO, head)
	_add(_cyl(0.32, 0.42, 2.4, 6), _metal(0.2), Vector3(0, 0.1, -1.6), Vector3(90, 0, 0), head)
	_add(_torm(0.45, 0.1), _glow(Color(0.45, 0.9, 1.0), 2.5), Vector3(0, 0.1, -2.8), Vector3(90, 0, 0), head)
	visual.position = Vector3.ZERO


## Brug van het vlaggenschip: toren met ramen; schild tot de rest kapot is.
func _build_bridge() -> void:
	_add(_boxm(7.0, 4.0, 6.0), _metal(0.3), Vector3(0, -1.0, 0))
	_add(_boxm(9.0, 1.6, 4.0), _metal(0.38), Vector3(0, 1.4, -0.5))
	var win := _glow(Color(1.0, 0.85, 0.5), 2.5)
	for k in 9:
		_add(_boxm(0.6, 0.35, 0.1), win, Vector3(-3.6 + k * 0.9, 1.5, -2.52))
	_blink(Color(1.0, 0.2, 0.1), 2.0, Vector3(0, 2.6, 0), 0.3)
	_shield(6.5, Color(1.0, 0.35, 0.3))
	shielded = true
	visual.position = Vector3.ZERO


## Tankwagen van het brandstofkonvooi (Canyon Run): cabine, tank en wielen. Rijdt over de grond.
func _build_truck() -> void:
	_add(_boxm(2.2, 0.5, 6.4), _metal(0.2), Vector3(0, -0.6, 0))
	_add(_boxm(2.1, 1.6, 1.7), _metal(0.35, Color(0.55, 0.12, 0.1)), Vector3(0, 0.2, -2.3))
	_add(_boxm(1.9, 0.6, 0.1), _glow(Color(0.5, 0.8, 1.0), 1.5), Vector3(0, 0.45, -3.16))
	_add(_cyl(1.0, 1.0, 4.2), _metal(0.5, Color(0.7, 0.68, 0.6)), Vector3(0, 0.45, 0.8), Vector3(90, 0, 0))
	_add(_cyl(1.02, 1.02, 0.3), _metal(0.3, Color(0.9, 0.6, 0.1)), Vector3(0, 0.45, 0.8), Vector3(90, 0, 0))
	for z: float in [-2.3, 0.0, 2.2]:
		for sx: float in [-1.0, 1.0]:
			_add(_cyl(0.5, 0.5, 0.4), _metal(0.1, Color(0.08, 0.08, 0.08)), Vector3(sx * 1.05, -0.85, z), Vector3(0, 0, 90))
	_blink(Color(1.0, 0.6, 0.1), 4.0, Vector3(0, 1.1, -2.3), 0.16)
	# Botsen: je vliegt er niet doorheen
	_box_col(2.3, 2.9, 6.6, Vector3(0, 0.0, 0))


## Nightjar-lantaarn: donkere bol met een rode lens aan de onderkant en vier vinnen.
func _build_nj_pod() -> void:
	_add(_sphm(1.5), _metal(0.16, Color(0.9, 0.85, 1.0)), Vector3.ZERO)
	_add(_sphm(1.05, true), _glow(Color(1.0, 0.18, 0.1), 4.0), Vector3(0, -0.6, 0), Vector3(180, 0, 0))
	for k in 4:
		var a := TAU * k / 4.0
		_add(_boxm(0.12, 1.2, 1.0), _metal(0.25), Vector3(cos(a) * 1.4, 0.3, sin(a) * 1.4), Vector3(0, -rad_to_deg(a), 0))
	_add(_cyl(0.25, 0.25, 1.6, 8), _metal(0.2), Vector3(0, 1.4, 0))
	_blink(Color(1.0, 0.3, 0.2), 6.0, Vector3(0, 1.0, 1.3), 0.18)
	_sph_col(1.6, Vector3.ZERO)


## Nightjar-zeisblad: een halve maan van platen met een gloeiende rode snijrand, draait snel.
func _build_nj_blade() -> void:
	var spin := Node3D.new()
	visual.add_child(spin)
	spinners.append([spin, Vector3.UP, 7.0])
	var plate := _metal(0.22, Color(0.95, 0.9, 1.0))
	var edge := _glow(Color(1.0, 0.15, 0.12), 3.5)
	for k in 6:
		var a := -1.2 + k * 0.48
		var p := Vector3(cos(a) * 3.8, 0, sin(a) * 3.8)
		_add(_boxm(2.2, 0.35, 1.4), plate, p, Vector3(0, -rad_to_deg(a) + 90.0, 0), spin)
		_add(_boxm(2.2, 0.2, 0.25), edge, p * 1.22, Vector3(0, -rad_to_deg(a) + 90.0, 0), spin)
	_add(_sphm(1.1), _glow(Color(0.8, 0.3, 1.0), 2.5), Vector3.ZERO, Vector3.ZERO, spin)
	_add(_torm(1.6, 0.2), plate, Vector3.ZERO, Vector3.ZERO, spin)
	_sph_col(3.0, Vector3.ZERO)


## Nightjar-hart: gloeiende kern met twee draaiende ringen en een schild.
func _build_nj_heart() -> void:
	_add(_sphm(2.2), _glow(Color(1.0, 0.3, 0.85), 4.5), Vector3.ZERO)
	var r1 := Node3D.new()
	visual.add_child(r1)
	spinners.append([r1, Vector3.UP, 2.5])
	_add(_torm(3.0, 0.22), _glow(Color(0.8, 0.4, 1.0), 2.0), Vector3.ZERO, Vector3(90, 0, 0), r1)
	var r2 := Node3D.new()
	visual.add_child(r2)
	spinners.append([r2, Vector3.RIGHT, -1.8])
	_add(_torm(3.4, 0.18), _metal(0.3), Vector3.ZERO, Vector3.ZERO, r2)
	_shield(4.4, Color(1.0, 0.35, 0.85))
	_sph_col(2.6, Vector3.ZERO)
