class_name SBProps
extends RefCounted
## Losse objecten voor de Starbreaker-missies:
## - het moederschip *Resolute*: hier start je, buiten het Sterrenfort, op een landingsdek
## - de stargate: een grote ring waar je doorheen vliegt om te ontsnappen
## Beide hebben botsing (StaticBody), zodat ook vijanden er omheen vliegen.


const MOVER := preload("res://scripts/level/mover.gd")


static func _mat(c: Color, metal := 0.6, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.45
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


static func _box(parent: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, m: Material, collide := true, rot_z := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.z = rot_z
	parent.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		cs.rotation.z = rot_z
		body.add_child(cs)
	return mi


## Moederschip met een landingsdek bovenop. Lokale Y = omhoog (weg van het fort), -Z = vooruit.
## Geeft de node terug; het startpunt op het dek staat in meta "deck" (lokale positie).
static func carrier(s: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Resolute"
	var body := StaticBody3D.new()
	root.add_child(body)
	var hullm := _mat(Color(0.34, 0.36, 0.4))
	var dark := _mat(Color(0.2, 0.21, 0.24))
	var deckm := _mat(Color(0.08, 0.085, 0.1), 0.6)
	# Romp: lange wig met een brug achterop
	_box(root, body, Vector3(9, 3, 30) * s, Vector3(0, -2.5, 0) * s, hullm)
	_box(root, body, Vector3(6, 2.4, 10) * s, Vector3(0, -2.2, -19) * s, hullm)
	_box(root, body, Vector3(3.5, 1.8, 6) * s, Vector3(0, -2.0, -26) * s, dark)
	_box(root, body, Vector3(12, 1.2, 8) * s, Vector3(0, -3.6, 9) * s, dark)
	_box(root, body, Vector3(4, 4, 5) * s, Vector3(3.2, 1.0, 11) * s, hullm)
	_box(root, body, Vector3(3, 1.2, 3.2) * s, Vector3(3.2, 3.6, 11) * s, dark)
	# Ramen van de brug
	_box(root, body, Vector3(3.1, 0.35, 0.1) * s, Vector3(3.2, 3.6, 9.35) * s, _mat(Color(0.5, 0.85, 1.0), 0.0, 3.0), false)
	# Dek (bovenkant van de romp) met landingsplek
	_box(root, body, Vector3(8.4, 0.1, 20) * s, Vector3(0, -0.95, -2) * s, deckm, false)
	var pad := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6 * s
	cm.bottom_radius = 1.6 * s
	cm.height = 0.06 * s
	pad.mesh = cm
	pad.material_override = _mat(Color(0.25, 0.6, 1.0), 0.2, 0.4)
	pad.position = Vector3(0, -0.88, 0) * s
	root.add_child(pad)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.9 * s
	tm.outer_radius = 2.05 * s
	ring.mesh = tm
	ring.material_override = _mat(Color(1.0, 0.75, 0.2), 0.0, 0.9)
	ring.position = Vector3(0, -0.87, 0) * s
	root.add_child(ring)
	# Startlichten langs het dek, richting de boeg
	for k in 8:
		for side: float in [-1.0, 1.0]:
			_box(root, body, Vector3(0.25, 0.08, 0.6) * s, Vector3(side * 3.6, -0.88, -3.5 - k * 1.8) * s,
				_mat(Color(0.3, 1.0, 0.5) if k % 2 == 0 else Color(0.3, 0.8, 1.0), 0.0, 1.2), false)
	# Motoren achterop
	for x: float in [-3.0, 0.0, 3.0]:
		var e := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 1.0 * s
		em.bottom_radius = 1.2 * s
		em.height = 1.0 * s
		e.mesh = em
		e.material_override = _mat(Color(0.45, 0.75, 1.0), 0.0, 4.0)
		e.rotation_degrees = Vector3(90, 0, 0)
		e.position = Vector3(x, -2.5, 15.3) * s
		root.add_child(e)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.6, 0.8, 1.0)
	lamp.light_energy = 0.6
	lamp.omni_range = 9.0 * s
	lamp.position = Vector3(0, 3.0, 0) * s
	root.add_child(lamp)
	# Lanceerrail: een smalle donkere balk die voor de boeg uitsteekt. Het startpunt staat op
	# het puntje, zodat je vrij uitkijkt over het Sterrenfort (geen fel dek in beeld).
	_box(root, body, Vector3(1.0, 0.25, 12) * s, Vector3(0, -1.05, -18) * s, dark)
	for k in 5:
		_box(root, body, Vector3(0.12, 0.06, 0.4) * s, Vector3(0, -0.9, -14 - k * 2.2) * s,
			_mat(Color(1.0, 0.6, 0.2), 0.0, 1.0), false)
	_box(root, body, Vector3(1.4, 0.08, 1.4) * s, Vector3(0, -0.89, -23) * s, deckm)
	root.set_meta("deck", Vector3(0, -0.6, -23) * s)
	return root


## Stargate: ring met chevrons en een draaiend gloeiend vlak. Lokale -Z/+Z = de doorvliegrichting.
static func stargate(s: float, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Stargate"
	var body := StaticBody3D.new()
	root.add_child(body)
	var dark := _mat(Color(0.2, 0.21, 0.25), 0.8)
	var plate := _mat(Color(0.42, 0.44, 0.5), 0.7)
	var cyan := _mat(Color(0.35, 0.85, 1.0), 0.0, 2.2)
	var amber := _mat(Color(1.0, 0.55, 0.15), 0.0, 2.2)
	# Hoofdring: 24 gepantserde segmenten met een lichtnaad ertussen
	var n := 24
	for k in n:
		var a := TAU * k / n
		var dir := Vector3(cos(a), sin(a), 0)
		var seg := 2.0 * (radius + 0.8 * s) * sin(PI / n) * 0.92
		_box(root, body, Vector3(1.7 * s, seg, 2.2 * s), dir * (radius + 0.85 * s), plate if k % 2 == 0 else dark, true, a)
		# Lichtnaad aan de binnenkant en een richel aan de voor- en achterkant
		_box(root, null, Vector3(0.12 * s, seg * 0.7, 2.3 * s), dir * (radius + 0.05 * s), cyan, false).rotation.z = a
		for fz: float in [-1.0, 1.0]:
			_box(root, null, Vector3(0.5 * s, seg * 0.8, 0.25 * s), dir * (radius + 1.3 * s) + Vector3(0, 0, fz * 1.15 * s), dark, false).rotation.z = a
	# Binnenring die langzaam draait, met amberkleurige chevrons
	var inner := Node3D.new()
	root.add_child(inner)
	var im := TorusMesh.new()
	im.inner_radius = radius - 0.15 * s
	im.outer_radius = radius + 0.25 * s
	im.rings = 72
	im.ring_segments = 8
	var imi := MeshInstance3D.new()
	imi.mesh = im
	imi.material_override = dark
	imi.rotation_degrees = Vector3(90, 0, 0)
	inner.add_child(imi)
	for k in 9:
		var a := TAU * k / 9.0
		var ch := _box(inner, null, Vector3(0.45 * s, 0.9 * s, 0.9 * s), Vector3(cos(a), sin(a), 0) * (radius + 0.05 * s), amber, false)
		ch.rotation.z = a
	inner.set_script(MOVER)
	inner.set("axis", Vector3.BACK)
	inner.set("speed", 0.45)
	# Vier grote steunarmen met een zendmast en een knipperlicht
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var dir := Vector3(cos(a), sin(a), 0)
		_box(root, body, Vector3(4.5 * s, 1.6 * s, 1.4 * s), dir * (radius + 3.6 * s), plate, true, a)
		_box(root, null, Vector3(1.2 * s, 2.6 * s, 2.6 * s), dir * (radius + 6.0 * s), dark, false).rotation.z = a
		_box(root, null, Vector3(3.5 * s, 0.15 * s, 0.15 * s), dir * (radius + 8.6 * s), plate, false).rotation.z = a
		var tip := _box(root, null, Vector3(0.5, 0.5, 0.5) * s, dir * (radius + 10.4 * s), _mat(Color(1.0, 0.25, 0.2), 0.0, 6.0), false)
		tip.set_script(MOVER)
		tip.set("mode", "pulse")
		tip.set("amount", 0.6)
		tip.set("speed", 5.0)
		tip.set("phase", k * 0.8)
	# Zachte gloed om de ring heen
	var halo := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = radius - 0.6 * s
	hm.outer_radius = radius + 0.6 * s
	hm.rings = 64
	halo.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.albedo_color = Color(0.2, 0.55, 1.0, 0.1)
	halo.material_override = hmat
	halo.rotation_degrees = Vector3(90, 0, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	# Waarnemingshorizon: een draaikolk met lichtstrepen die naar het midden toe zuigt
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.05 * s
	cm.radial_segments = 64
	disc.mesh = cm
	var sm := ShaderMaterial.new()
	var sh2 := Shader.new()
	sh2.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float tw = a + 2.2 / (r + 0.25) + TIME * 0.9;
	float swirl = 0.5 + 0.5 * sin(tw * 6.0);
	float sw2 = 0.5 + 0.5 * sin(tw * 13.0 - TIME * 2.0);
	// Lichtstrepen die naar binnen vallen
	float lane = floor((a / 6.2832 + 0.5) * 48.0);
	float fall = fract(h(vec2(lane, 1.0)) - TIME * (0.35 + h(vec2(lane, 2.0)) * 0.6) + r);
	float streak = smoothstep(0.92, 1.0, fall) * step(0.5, h(vec2(lane, 3.0)));
	float edge = smoothstep(1.0, 0.82, r);
	float rim = smoothstep(0.75, 0.98, r) * edge;
	float core = smoothstep(0.45, 0.0, r);
	vec3 deep = vec3(0.03, 0.12, 0.45);
	vec3 mid = vec3(0.15, 0.55, 1.0);
	vec3 hot = vec3(0.75, 0.97, 1.0);
	vec3 c = mix(deep, mid, swirl * 0.7 + sw2 * 0.3);
	c += hot * (streak * 0.6 + rim * 0.45 + core * 0.35);
	ALBEDO = c * edge * (0.35 + 0.3 * swirl);
	ALPHA = 1.0;
}"
	sm.shader = sh2
	disc.material_override = sm
	disc.rotation_degrees = Vector3(90, 0, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	root.set_meta("disc", disc)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 0.8, 1.0)
	light.light_energy = 2.0
	light.omni_range = radius * 3.0
	root.add_child(light)
	return root
