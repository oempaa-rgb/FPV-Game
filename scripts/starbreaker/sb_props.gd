class_name SBProps
extends RefCounted
## Losse objecten voor de Starbreaker-missies:
## - het moederschip *Resolute*: hier start je, buiten het Sterrenfort, op een landingsdek
## - de stargate: een grote ring waar je doorheen vliegt om te ontsnappen
## Beide hebben botsing (StaticBody), zodat ook vijanden er omheen vliegen.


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


static func _box(parent: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, m: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		body.add_child(cs)
	return mi


## Moederschip met een landingsdek bovenop. Lokale Y = omhoog (weg van het fort), -Z = vooruit.
## Geeft de node terug; het startpunt op het dek staat in meta "deck" (lokale positie).
static func carrier(s: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Resolute"
	var body := StaticBody3D.new()
	root.add_child(body)
	var hullm := _mat(Color(0.62, 0.64, 0.68))
	var dark := _mat(Color(0.2, 0.21, 0.24))
	var deckm := _mat(Color(0.16, 0.17, 0.2), 0.3)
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
	pad.material_override = _mat(Color(0.25, 0.6, 1.0), 0.2, 1.4)
	pad.position = Vector3(0, -0.88, 0) * s
	root.add_child(pad)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.9 * s
	tm.outer_radius = 2.05 * s
	ring.mesh = tm
	ring.material_override = _mat(Color(1.0, 0.75, 0.2), 0.0, 2.5)
	ring.position = Vector3(0, -0.87, 0) * s
	root.add_child(ring)
	# Startlichten langs het dek, richting de boeg
	for k in 8:
		for side: float in [-1.0, 1.0]:
			_box(root, body, Vector3(0.25, 0.08, 0.6) * s, Vector3(side * 3.6, -0.88, -3.5 - k * 1.8) * s,
				_mat(Color(0.3, 1.0, 0.5) if k % 2 == 0 else Color(0.3, 0.8, 1.0), 0.0, 3.0), false)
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
	lamp.light_energy = 1.5
	lamp.omni_range = 9.0 * s
	lamp.position = Vector3(0, 3.0, 0) * s
	root.add_child(lamp)
	root.set_meta("deck", Vector3(0, -0.7, 0) * s)
	return root


## Stargate: ring met chevrons en een draaiend gloeiend vlak. Lokale -Z/+Z = de doorvliegrichting.
static func stargate(s: float, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Stargate"
	var body := StaticBody3D.new()
	root.add_child(body)
	var ringm := _mat(Color(0.35, 0.37, 0.42))
	var tor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 1.4 * s
	tm.rings = 64
	tm.ring_segments = 12
	tor.mesh = tm
	tor.material_override = ringm
	tor.rotation_degrees = Vector3(90, 0, 0)
	root.add_child(tor)
	var glow_ring := MeshInstance3D.new()
	var gm := TorusMesh.new()
	gm.inner_radius = radius - 0.1 * s
	gm.outer_radius = radius + 0.15 * s
	gm.rings = 64
	glow_ring.mesh = gm
	glow_ring.material_override = _mat(Color(0.3, 0.8, 1.0), 0.0, 4.0)
	glow_ring.rotation_degrees = Vector3(90, 0, 0)
	root.add_child(glow_ring)
	# Chevrons + botsing rond de ring (in stukjes, zodat je door het midden kan)
	for k in 12:
		var a := TAU * k / 12.0
		var p := Vector3(cos(a), sin(a), 0) * (radius + 0.7 * s)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.0, 1.5, 1.6) * s
		cs.shape = sh
		cs.position = p
		cs.rotation = Vector3(0, 0, a)
		body.add_child(cs)
		if k % 3 == 0:
			var ch := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 1.6, 1.9) * s
			ch.mesh = bm
			ch.material_override = _mat(Color(1.0, 0.55, 0.15), 0.0, 3.0)
			ch.position = Vector3(cos(a), sin(a), 0) * (radius + 1.3 * s)
			ch.rotation = Vector3(0, 0, a)
			root.add_child(ch)
	# Het "water" in de ring: een draaiende, doorzichtige draaikolk
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.05 * s
	cm.radial_segments = 48
	disc.mesh = cm
	var sm := ShaderMaterial.new()
	var sh2 := Shader.new()
	sh2.code = "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = 0.5 + 0.5 * sin(a * 5.0 + r * 14.0 - TIME * 4.0);
	float edge = smoothstep(1.0, 0.6, r);
	vec3 c = mix(vec3(0.1, 0.4, 1.0), vec3(0.6, 0.95, 1.0), swirl);
	ALBEDO = c * (0.35 + 0.65 * swirl) * edge;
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
	light.light_energy = 3.0
	light.omni_range = radius * 3.0
	root.add_child(light)
	return root
