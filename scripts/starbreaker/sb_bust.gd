class_name SBBust
extends Control
## 3D-portret van een Starbreaker-personage: een halve figuur (hoofd, schouders, jas en armen)
## opgebouwd uit simpele vormen, net zoals de drone in de garage. Alles is "low-poly" met
## platte vlakjes (flat shading), zoals de 3D-games van eind jaren '90.
##
## De vormen zijn losjes gebaseerd op de inktschetsen: blokhoofden, grote ronde ogen met een
## stip, lange haren met een scheiding, een snavel, hoorntjes en oorbellen.
##
## Het geheel wordt in een eigen kleine 3D-wereld (SubViewport) gerenderd. Praten = de kaak gaat
## open en dicht, ze gebaren met een arm, knipperen af en toe en wiebelen een beetje mee.
##
##   var b := SBBust.new(); b.who = "reyes"; b.talk = true

var who := "reyes":
	set(v):
		if v != who:
			who = v
			_rebuild = true
var talk := false
## Stemming (vooral voor de Dojo-sensei): "" (gewoon), "cry" (snikken + tranen), "laugh"
## (ogen dichtgeknepen, hoofd naar achteren, schudden van het lachen), "angry" (fronsen,
## wenkbrauwen omlaag, schudden) of "thumb" (duim omhoog).
var mood := ""
var cry := false:
	get: return mood == "cry"
	set(v): mood = "cry" if v else ""
var _brows: Array[Node3D] = []
var _thumb: Node3D
var _tears: Array = []  # [MeshInstance3D, snelheid]
var _tear_t := 0.0
var _tear_mat: ShaderMaterial
## Springt even op als er iemand anders gaat praten (0..1).
var pop := 0.0
## Achtergrond en lijst in de kleur van het personage.
var frame := true
## Pixel-art: de 3D-kop wordt op zo veel pixels breed getekend en daarna scherp vergroot,
## met minder helderheidsstappen (levels) en een donkere pixelrand. 0 = gewone, gladde 3D.
var pixel_res := 72
var pixel_levels := 5.0
var pixel_dither := false

var _pix_box: SubViewportContainer

var _vp: SubViewport
var _holder: Node3D
var _body: Node3D
var _head: Node3D
## Het hoofd bestaat uit twee delen: de bovenkant (_top, scharniert achteraan) gaat op en neer
## tijdens het praten. _up hangt in _top en gebruikt gewone hoofd-coördinaten.
var _top: Node3D
var _up: Node3D
var _pivot := Vector3.ZERO
var _arm: Node3D
var _elbow: Node3D
var _eyes: Array[Node3D] = []
var _t := 0.0
var _talk_amt := 0.0
var _gesture := 0.0
var _gesture_target := 0.0
var _gesture_timer := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _rebuild := true
var _head_rest := Vector3.ZERO

const SKIN := Color(0.93, 0.76, 0.62)

## Low-poly look: de normaal per vlakje uit de afgeleiden van de positie.
const FLAT_SH := """
shader_type spatial;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform vec4 glow : source_color = vec4(0.0);
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) { n = -n; }
	NORMAL = n;
	ALBEDO = albedo.rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow.rgb;
}
"""

## Pixel-look over de kleine render: kleuren afronden (eventueel met dither) en een rand van
## 1 pixel om het silhouet.
const PIXEL_SH := """
shader_type canvas_item;
uniform float levels = 5.0;
uniform bool dither = false;
uniform vec4 outline : source_color = vec4(0.03, 0.025, 0.05, 1.0);
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		float a = max(max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
		COLOR = a > 0.5 ? outline : vec4(0.0);
	} else {
		float d = 0.0;
		if (dither) {
			ivec2 p = ivec2(floor(UV / px));
			d = (float((p.x + p.y) % 2) - 0.5) * 0.6;
		}
		// Alleen de helderheid in stappen (zoals toon-shading), de kleur zelf blijft gelijk
		float mx = max(c.r, max(c.g, c.b));
		float v = clamp(floor(mx * levels + 0.5 + d) / levels, 0.12, 1.0);
		vec3 col = c.rgb / max(mx, 0.001) * v;
		// Iets voller van kleur, zoals oude spelpaletten
		float g = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(vec3(g), col, 1.2);
		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
"""

## Dunne zwarte inktrand om elke vorm (omgekeerde schil), als knipoog naar de pentekeningen.
const LINE_SH := """
shader_type spatial;
render_mode unshaded, cull_front;
void vertex() { VERTEX += NORMAL * 0.014; }
void fragment() { ALBEDO = vec3(0.04, 0.035, 0.05); }
"""
const INK := Color(0.05, 0.045, 0.06)

static var _shader: Shader
static var _line_mat: ShaderMaterial
## Pixel-koppen: dikkere inktlijnen, anders verdwijnen ogen en mond in de grove pixels.
static var _line_thick: ShaderMaterial
static var _pix_mats: Dictionary = {}
static var _mats: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t = randf() * 10.0
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 3
	box.offset_top = 3
	box.offset_right = -3
	box.offset_bottom = -3
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X if pixel_res <= 0 else Viewport.MSAA_DISABLED
	box.add_child(_vp)
	_pix_box = box
	if pixel_res > 0:
		box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = PIXEL_SH
		sm.shader = sh
		sm.set_shader_parameter("levels", pixel_levels)
		sm.set_shader_parameter("dither", pixel_dither)
		box.material = sm
		resized.connect(_pixel_fit)
		_pixel_fit()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, -0.22, 5.0)
	_vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.2
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 200, 0)
	rim.light_energy = 1.0
	_vp.add_child(rim)
	_holder = Node3D.new()
	_vp.add_child(_holder)


## Zo veel krimpen dat de render ongeveer pixel_res pixels breed is.
func _pixel_fit() -> void:
	if _pix_box and pixel_res > 0 and size.x > 0.0:
		_pix_box.stretch_shrink = maxi(1, int(round((size.x - 6.0) / float(pixel_res))))


func _process(d: float) -> void:
	if _rebuild:
		_build()
	_t += d
	pop = maxf(0.0, pop - d * 3.0)
	_talk_amt = move_toward(_talk_amt, 1.0 if talk else 0.0, d * 8.0)
	# Knipperen
	_next_blink -= d
	if _next_blink <= 0.0:
		_blink = 1.0
		_next_blink = 2.0 + randf() * 3.5
	_blink = maxf(0.0, _blink - d * 7.0)
	var lid := 1.0 - 0.9 * sin(_blink * PI)
	match mood:
		"cry": lid = 0.18  # dichtgeknepen
		"laugh": lid = 0.28
		"angry": lid = 0.55
	for i in _brows.size():
		var br := _brows[i]
		if is_instance_valid(br):
			var side := -1.0 if i == 0 else 1.0
			var base_rot: float = br.get_meta("rot", 0.0)
			var want := base_rot
			var dy := 0.0
			match mood:
				"angry": want = base_rot + side * 28.0; dy = -0.05
				"cry": want = base_rot - side * 22.0; dy = 0.02
				"laugh": dy = 0.05
			br.rotation_degrees.z = lerpf(br.rotation_degrees.z, want, 1.0 - exp(-d * 12.0))
			br.position.y = lerpf(br.position.y, float(br.get_meta("y", br.position.y)) + dy, 1.0 - exp(-d * 12.0))
	if _thumb:
		_thumb.visible = mood == "thumb"
	for e in _eyes:
		if is_instance_valid(e):
			e.scale.y = lid
	_update_tears(d)
	# Praten: de bovenkant van het hoofd klapt getrapt (8-bit) omhoog en weer dicht
	if _top:
		var steps := floorf(_t * 10.0)
		var open := absf(sin(steps * 1.7)) * _talk_amt
		match mood:
			"cry":  # snikken: de bovenkant schokt in korte stootjes open
				open = maxf(open, 0.55 * absf(sin(floorf(_t * 6.0) * 2.3)))
			"laugh":  # bulderen: snel en ver open
				open = maxf(open, 0.4 + 0.6 * absf(sin(floorf(_t * 12.0) * 1.9)))
			"angry":  # korte, harde happen
				open = maxf(open, 0.7 * absf(sin(floorf(_t * 8.0) * 2.7)))
		_top.position = _pivot + Vector3(0, 0.12 * open, 0)
		_top.rotation.x = -0.32 * open
	# Gebaren: tijdens praten af en toe de hand omhoog
	_gesture_timer -= d
	if _gesture_timer <= 0.0:
		_gesture_timer = 0.8 + randf() * 1.6
		_gesture_target = randf_range(0.5, 1.0) if talk and randf() < 0.7 else 0.0
	if not talk:
		_gesture_target = 0.0
	if mood == "thumb":
		_gesture_target = 1.0
	elif mood == "angry":
		_gesture_target = 0.6 + 0.4 * absf(sin(_t * 5.0))
	_gesture = move_toward(_gesture, _gesture_target, d * 2.5)
	var g := smoothstep(0.0, 1.0, _gesture)
	if _arm:
		_arm.rotation = Vector3(-0.35 - 1.0 * g + sin(_t * 6.0) * 0.06 * g, 0.0, _arm.get_meta("side", 1.0) * (0.12 + 0.18 * g))
	if _elbow:
		_elbow.rotation.x = -0.5 - 1.2 * g
	# Lijf en hoofd wiebelen: rustig ademen, meer beweging tijdens praten
	if _body:
		var k := 1.0 + 0.08 * sin(pop * PI)
		_body.scale = Vector3.ONE * k
		_body.rotation.y = sin(_t * 0.5) * 0.15
		_body.position.y = sin(_t * 2.0) * 0.02
	if _head:
		_head.rotation = Vector3(
			sin(_t * 1.3) * 0.04 + _talk_amt * sin(_t * 7.0) * 0.05,
			sin(_t * 0.7) * 0.18,
			sin(_t * 0.9) * 0.05)
		_head.position = _head_rest + Vector3(0, _talk_amt * absf(sin(_t * 9.0)) * 0.025, 0)
		match mood:
			"cry":
				_head.rotation.x = 0.22 + sin(_t * 12.0) * 0.04  # hoofd hangt, schokt
				_head.rotation.y = sin(_t * 1.8) * 0.25  # schudt "nee"
				_head.position.y += absf(sin(_t * 6.0)) * 0.04
			"laugh":
				_head.rotation.x = -0.25 + sin(_t * 14.0) * 0.05  # hoofd achterover
				_head.rotation.z = sin(_t * 3.0) * 0.12
				_head.position.y += absf(sin(_t * 12.0)) * 0.05
			"angry":
				_head.rotation.x = 0.12  # vooroverbuigen
				_head.rotation.z = sin(_t * 22.0) * 0.06  # trillen van woede
			"thumb":
				_head.rotation.z = 0.15  # tevreden scheef
				_head.rotation.y = 0.2
	queue_redraw()


func _draw() -> void:
	if not frame:
		return
	var c: Dictionary = SBStory.CAST.get(who, SBStory.CAST.reyes)
	var col: Color = c.col
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.03, 0.04, 0.08, 0.95))
	var ctr := size * Vector2(0.5, 0.4)
	if pixel_res > 0:
		_draw_pixel_bg(col, ctr)
		return
	for i in 6:
		draw_circle(ctr, size.x * (0.5 - i * 0.07), Color(col, 0.05 + i * 0.015))
	# Een paar horizontale lijnen (gang van het schip) achter het personage
	for i in 4:
		var y := size.y * (0.12 + i * 0.09)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(col, 0.06), 2.0)
	draw_rect(r, col, false, 3.0)


## Pixel-versie van de achtergrond: blokjes in ringen rond het hoofd, gestreepte gang en een
## lijst van hele pixels.
func _draw_pixel_bg(col: Color, ctr: Vector2) -> void:
	var cell := maxf(2.0, round((size.x - 6.0) / float(pixel_res)))
	var n := int(ceil(size.x / cell))
	var m := int(ceil(size.y / cell))
	for yi in m:
		for xi in n:
			var p := Vector2(xi + 0.5, yi + 0.5) * cell
			var ring := floorf(p.distance_to(ctr) / (size.x * 0.07))
			var a := 0.0
			if ring < 7.0:
				a = 0.16 - ring * 0.02
			if yi % 9 == 3:
				a += 0.05
			if a > 0.005:
				draw_rect(Rect2(Vector2(xi, yi) * cell, Vector2(cell, cell)), Color(col, a))
	var w := cell
	draw_rect(Rect2(0, 0, size.x, w), col)
	draw_rect(Rect2(0, size.y - w, size.x, w), col)
	draw_rect(Rect2(0, 0, w, size.y), col)
	draw_rect(Rect2(size.x - w, 0, w, size.y), col)
	# Hoekjes een pixel ingesprongen, zoals bij oude spelkaders
	for c: Vector2 in [Vector2.ZERO, Vector2(size.x - w, 0), Vector2(0, size.y - w), Vector2(size.x - w, size.y - w)]:
		draw_rect(Rect2(c, Vector2(w, w)), Color(0.03, 0.04, 0.08))


# ------------------------------------------------------------------ bouwstenen (low-poly)

static func _m(c: Color, rough := 0.6, metal := 0.0, emit := 0.0, line := true) -> ShaderMaterial:
	var key := "%s_%.2f_%.2f_%.2f_%s" % [c.to_html(), rough, metal, emit, line]
	if not _mats.has(key):
		if not _shader:
			_shader = Shader.new()
			_shader.code = FLAT_SH
			_line_mat = ShaderMaterial.new()
			var ls := Shader.new()
			ls.code = LINE_SH
			_line_mat.shader = ls
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("albedo", c)
		m.set_shader_parameter("rough", rough)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("glow", c * emit)
		if line:
			m.next_pass = _line_mat
		_mats[key] = m
	return _mats[key]


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _box(p: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	return _add(p, bm, pos, rot)


static func _ball(p: Node3D, pos: Vector3, r: float, m: Material, scl := Vector3.ONE, seg := 10, rings := 6) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = seg
	sm.rings = rings
	sm.material = m
	return _add(p, sm, pos, Vector3.ZERO, scl)


static func _dome(p: Node3D, pos: Vector3, r: float, m: Material, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r
	sm.is_hemisphere = true
	sm.radial_segments = 10
	sm.rings = 4
	sm.material = m
	return _add(p, sm, pos, rot, scl)


static func _tube(p: Node3D, pos: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO, top := -1.0, seg := 8) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if top < 0.0 else top
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	cm.material = m
	return _add(p, cm, pos, rot)


static func _wedge(p: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO, skew := 0.5) -> MeshInstance3D:
	var pm := PrismMesh.new()
	pm.size = size
	pm.left_to_right = skew
	pm.material = m
	return _add(p, pm, pos, rot)


static func _ring(p: Node3D, pos: Vector3, outer: float, thick: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.outer_radius = outer
	tm.inner_radius = outer - thick
	tm.rings = 10
	tm.ring_segments = 5
	tm.material = m
	return _add(p, tm, pos, rot)


## Rond inkt-oog zoals in de schetsen: wit bolletje, zwarte rand en een stip als pupil.
## look = waar de pupil heen kijkt (-1..1).
func _eye(parent: Node3D, pos: Vector3, r: float, look := Vector2.ZERO, lid := 0.0) -> Node3D:
	var e := Node3D.new()
	e.position = pos
	parent.add_child(e)
	_ball(e, Vector3.ZERO, r, _m(Color(0.98, 0.97, 0.93), 0.35, 0.0, 0.0, false), Vector3(1, 1, 0.45), 12, 6)
	_ring(e, Vector3(0, 0, r * 0.05), r * 1.05, r * 0.2, _m(INK, 0.6, 0.0, 0.0, false), Vector3(90, 0, 0))
	_ball(e, Vector3(look.x * r * 0.4, look.y * r * 0.4, r * 0.42), r * 0.36, _m(INK, 0.2, 0.0, 0.0, false), Vector3(1, 1, 0.35), 8, 4)
	_ball(e, Vector3(look.x * r * 0.4 + r * 0.12, look.y * r * 0.4 + r * 0.12, r * 0.5), r * 0.1, _m(Color.WHITE, 0.2, 0.0, 1.2, false), Vector3.ONE, 5, 3)
	if lid > 0.0:
		# zwaar ooglid dat het bovenste deel afdekt
		_box(e, Vector3(0, r * (1.0 - lid), r * 0.25), Vector3(r * 2.3, r * 1.1, r * 0.5), _m(INK, 0.6, 0.0, 0.0, false), Vector3(0, 0, 0))
	_eyes.append(e)
	return e


## Zwarte wenkbrauw-vlek zoals de ingekleurde blokjes in de schetsen.
func _brow(p: Node3D, pos: Vector3, w: float, ang: float, h := 0.35) -> void:
	_ball(p, pos, w * 0.5, _m(INK, 0.6, 0.0, 0.0, false), Vector3(1, h, 0.35), 8, 4).rotation_degrees.z = ang


## Lange driehoeksneus: een driezijdige punt van voorhoofd tot neuspunt, een knobbel en neusgaten.
func _nose(p: Node3D, top: float, tip: float, z: float, w: float, m: Material, bulb := 0.0, dark_tip := false) -> void:
	var L := top - tip
	_tube(p, Vector3(0, (top + tip) * 0.5, z), w, L, m, Vector3.ZERO, w * 0.3, 3).scale = Vector3(1.1, 1, 2.0)
	if bulb > 0.0:
		_ball(p, Vector3(0, tip + bulb * 0.4, z + w * 1.25), bulb, m, Vector3(1.15, 0.9, 0.9), 8, 5)
	var ink := _m(INK, 0.6, 0.0, 0.0, false)
	if dark_tip:
		_wedge(p, Vector3(0, tip - 0.01, z + w * 1.45), Vector3(w * 0.9, w * 0.55, 0.05), ink, Vector3(0, 0, 180))
	for s in [-1.0, 1.0]:
		_ball(p, Vector3(s * w * 0.42, tip + 0.0, z + w * 1.3), w * 0.16, ink, Vector3(1, 0.6, 0.5), 6, 3)


## Hoofd in twee delen, gesneden op mondhoogte ys: de onderkant blijft staan, de bovenkant
## (in _up) gaat op en neer. Op het snijvlak zit een donkere binnenkant.
## rb/rt = straal onder/boven, seg 4 + blok = blokhoofd (afgeknotte piramide).
func _split(rb: float, rt: float, y0: float, y1: float, ys: float, depth: float, m: Material, seg := 4, block := true) -> void:
	var rs: float = lerpf(rb, rt, (ys - y0) / (y1 - y0))
	var rot := Vector3(0, 45, 0) if block else Vector3.ZERO
	var dark := _m(Color(0.2, 0.03, 0.04), 0.9, 0.0, 0.0, false)
	for part in 2:
		var hold := Node3D.new()
		hold.scale = Vector3(1, 1, depth)
		(_head if part == 0 else _up).add_child(hold)
		var cm := CylinderMesh.new()
		cm.radial_segments = seg
		cm.rings = 1
		cm.material = m
		if part == 0:
			cm.bottom_radius = rb
			cm.top_radius = rs
			cm.height = ys - y0
			cm.cap_top = false
			_add(hold, cm, Vector3(0, (y0 + ys) * 0.5, 0), rot)
		else:
			cm.bottom_radius = rs
			cm.top_radius = rt
			cm.height = y1 - ys
			cm.cap_bottom = false
			_add(hold, cm, Vector3(0, (ys + y1) * 0.5, 0), rot)
		_tube(hold, Vector3(0, ys + (-0.012 if part == 0 else 0.012), 0), rs * 0.97, 0.02, dark, rot, -1.0, seg)
	var back := rs * depth * (0.7071 if block else 1.0)
	_pivot = Vector3(0, ys, -back)


## Puntig elfenoor dat schuin omhoog en opzij steekt, met een donkerdere binnenkant.
func _elf_ear(p: Node3D, pos: Vector3, side: float, size: float, m: Material, inner: Color) -> void:
	var e := Node3D.new()
	e.position = pos
	e.rotation_degrees = Vector3(0, side * 25, side * -55)
	p.add_child(e)
	_tube(e, Vector3(0, size * 0.5, 0), size * 0.32, size, m, Vector3.ZERO, 0.0, 4).scale = Vector3(1, 1, 0.35)
	_tube(e, Vector3(0, size * 0.45, size * 0.06), size * 0.18, size * 0.75, _m(inner, 0.7), Vector3.ZERO, 0.0, 4).scale = Vector3(1, 1, 0.3)


## Grote ovale oorbel met ringen in ringen (zoals bij de duivel in de schets).
func _hoop(p: Node3D, pos: Vector3, r: float) -> void:
	var gold := _m(Color(1.0, 0.78, 0.3), 0.25, 0.9, 0.15)
	var n := Node3D.new()
	n.position = pos
	n.scale = Vector3(0.75, 1.2, 1)
	p.add_child(n)
	_ring(n, Vector3.ZERO, r, r * 0.28, gold, Vector3(90, 0, 0))
	_ring(n, Vector3.ZERO, r * 0.6, r * 0.18, _m(INK, 0.5, 0.0, 0.0, false), Vector3(90, 0, 0))
	_ball(n, Vector3.ZERO, r * 0.28, gold, Vector3(1, 1, 0.5), 6, 3)


## Puntjes (sproeten / stoppels).
func _dots(p: Node3D, pts: Array, z: float, r := 0.02) -> void:
	for v: Vector2 in pts:
		_ball(p, Vector3(v.x, v.y, z), r, _m(INK, 0.6, 0.0, 0.0, false), Vector3(1, 1, 0.5), 5, 3)


## Hoofd als afgeknotte piramide: breder onder dan boven, zoals de blokhoofden in de schetsen.
func _block_head(p: Node3D, pos: Vector3, bottom: float, top: float, h: float, depth: float, m: Material) -> MeshInstance3D:
	var hold := Node3D.new()
	hold.position = pos
	hold.scale = Vector3(1, 1, depth)
	p.add_child(hold)
	return _tube(hold, Vector3.ZERO, bottom / 0.7071, h, m, Vector3(0, 45, 0), top / 0.7071, 4)


## Bovenlijf in een jas: romp, schouders, hals, kraag, revers en twee armen; één arm gebaart.
## o: jacket, trim, shirt, glove, w (schouderbreedte), collar (hoog/laag), skin
func _torso(o: Dictionary) -> void:
	var b := _body
	var jacket := _m(o.jacket, 0.65)
	var trim := _m(o.trim, 0.5)
	var w: float = o.get("w", 0.8)
	# romp: taps toelopende achthoek
	_tube(b, Vector3(0, -1.55, 0), w * 0.82, 1.3, jacket, Vector3.ZERO, w * 1.0, 8)
	# schouders
	for s in [-1.0, 1.0]:
		_ball(b, Vector3(s * w * 0.92, -0.95, -0.02), 0.32, jacket, Vector3(1.05, 0.85, 1.0), 8, 5)
	# hals
	_tube(b, Vector3(0, -0.62, 0), 0.2, 0.4, _m(o.get("skin", SKIN)))
	# shirt in de V van de revers
	_wedge(b, Vector3(0, -1.08, 0.48), Vector3(0.42, 0.5, 0.06), _m(o.shirt, 0.6), Vector3(0, 0, 180))
	# revers / kraagflappen
	for s in [-1.0, 1.0]:
		_wedge(b, Vector3(s * 0.25, -1.05, 0.5), Vector3(0.3, 0.55, 0.08), trim, Vector3(-8, 0, s * 18 + 180), 0.5)
		if o.get("collar", true):
			_wedge(b, Vector3(s * 0.3, -0.72, 0.12), Vector3(0.36, 0.32, 0.5), trim, Vector3(-10, s * 25, s * -30))
	# armen: de rechterarm gebaart, de linker hangt
	for s in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(s * w * 0.98, -1.0, 0)
		sh.set_meta("side", s)
		b.add_child(sh)
		_tube(sh, Vector3(0, -0.38, 0), 0.17, 0.76, jacket, Vector3.ZERO, 0.19)
		var el := Node3D.new()
		el.position = Vector3(0, -0.76, 0)
		sh.add_child(el)
		_tube(el, Vector3(0, -0.32, 0), 0.14, 0.64, jacket, Vector3.ZERO, 0.16)
		_tube(el, Vector3(0, -0.62, 0), 0.155, 0.1, trim)
		var glove := _m(o.glove, 0.55)
		_ball(el, Vector3(0, -0.78, 0.02), 0.15, glove, Vector3(0.9, 1.1, 0.75), 8, 5)
		_ball(el, Vector3(-s * 0.12, -0.72, 0.08), 0.06, glove, Vector3(1, 1.6, 1), 6, 4)
		if s > 0.0:
			_arm = sh
			_elbow = el
			# Duim omhoog (alleen zichtbaar bij mood "thumb")
			_thumb = Node3D.new()
			el.add_child(_thumb)
			_box(_thumb, Vector3(-0.02, -0.66, 0.16), Vector3(0.07, 0.2, 0.07), glove, Vector3(90, 0, 0))
			_ball(_thumb, Vector3(-0.02, -0.66, 0.27), 0.05, glove)
			_thumb.visible = false
		else:
			sh.rotation = Vector3(-0.15, 0, -0.12)
			el.rotation.x = -0.2


func _headset(parent: Node3D, half_w: float, y: float, z := 0.0, col := Color(0.15, 0.16, 0.2)) -> void:
	var m := _m(col, 0.4, 0.4)
	_box(parent, Vector3(0, y + half_w + 0.02, z), Vector3(0.5, 0.07, 0.14), m)
	for s in [-1.0, 1.0]:
		_box(parent, Vector3(s * (half_w - 0.05), y + half_w * 0.72, z), Vector3(0.07, 0.4, 0.14), m, Vector3(0, 0, s * 40))
		_tube(parent, Vector3(s * (half_w + 0.04), y, z), 0.17, 0.1, m, Vector3(0, 0, 90))
		_tube(parent, Vector3(s * (half_w + 0.1), y, z), 0.08, 0.04, _m(Color(0.3, 0.9, 1.0), 0.3, 0.0, 1.2), Vector3(0, 0, 90))
	_box(parent, Vector3(half_w * 0.72, y - 0.24, z + 0.3), Vector3(0.035, 0.035, 0.55), m, Vector3(25, 25, 0))
	_ball(parent, Vector3(half_w * 0.55, y - 0.36, z + 0.55), 0.05, _m(Color(0.1, 0.1, 0.1), 0.8))



func _build() -> void:
	_rebuild = false
	if not _holder:
		return
	_build_parts()
	if pixel_res > 0:
		_thicken(_holder)


## Elke vorm met een inktrand krijgt in de pixel-versie een dikkere rand.
func _thicken(n: Node) -> void:
	if not _line_thick:
		_line_thick = ShaderMaterial.new()
		var ls := Shader.new()
		ls.code = LINE_SH.replace("0.014", "0.034")
		_line_thick.shader = ls
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var m := mi.material_override as ShaderMaterial
			if m != null and m.next_pass == _line_mat:
				if not _pix_mats.has(m):
					var dm := m.duplicate() as ShaderMaterial
					dm.next_pass = _line_thick
					_pix_mats[m] = dm
				mi.material_override = _pix_mats[m]
		_thicken(c)


func _build_parts() -> void:
	for ch in _holder.get_children():
		ch.queue_free()
	_eyes.clear()
	_brows.clear()
	_thumb = null
	_arm = null
	_elbow = null
	_body = Node3D.new()
	_holder.add_child(_body)
	_head = Node3D.new()
	_body.add_child(_head)
	_top = Node3D.new()
	_head.add_child(_top)
	_up = Node3D.new()
	_top.add_child(_up)
	_pivot = Vector3.ZERO
	match who:
		"thomas": _thomas()
		"brannock": _brannock()
		"kit": _kit()
		"vorn": _vorn()
		"spark": _spark()
		"bolt": _bolt()
		"dom", "hask", "vey", "krull", "draven", "ash", "rook", "kade": _dom()
		"sensei": _sensei()
		"mika": _mika()
		_: _reyes()
	_top.position = _pivot
	_up.position = -_pivot
	_head_rest = _head.position


## Tranen: blauwe druppels die uit de ooghoeken vallen (alleen als cry aan staat).
func _update_tears(d: float) -> void:
	if not _holder:
		return
	if cry and not _eyes.is_empty():
		_tear_t -= d
		if _tear_t <= 0.0:
			_tear_t = randf_range(0.12, 0.28)
			if _tear_mat == null:
				_tear_mat = _m(Color(0.45, 0.75, 1.0), 0.1, 0.0, 0.8, false)
			var e: Node3D = _eyes[randi() % _eyes.size()]
			if is_instance_valid(e):
				var mi := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.045
				sm.height = 0.12
				sm.radial_segments = 6
				sm.rings = 3
				mi.mesh = sm
				mi.material_override = _tear_mat
				_holder.add_child(mi)
				mi.global_position = e.global_position + Vector3(randf_range(-0.06, 0.06), -0.06, 0.12)
				_tears.append([mi, Vector3(randf_range(-0.35, 0.35), 0.4, 0.25)])
	for i in range(_tears.size() - 1, -1, -1):
		var tr: Array = _tears[i]
		var mi: MeshInstance3D = tr[0]
		var v: Vector3 = tr[1]
		v.y -= 4.0 * d
		tr[1] = v
		mi.position += v * d
		if mi.position.y < -2.6:
			mi.queue_free()
			_tears.remove_at(i)


# ------------------------------------------------------------------ personages

# Sensei Kaito (Dojo): oude meester met kaal hoofd, rode hoofdband, grote witte wenkbrauwen
# en een lange witte baard. Donkerblauwe gi met witte rand. Hoofd in twee delen (baard onder).
func _sensei() -> void:
	_torso({jacket = Color(0.16, 0.2, 0.36), trim = Color(0.92, 0.9, 0.84), shirt = Color(0.92, 0.9, 0.84),
		glove = SKIN, w = 0.8, collar = false})
	_head.position = Vector3(0, 0.0, 0)
	var u := _up
	var skin := _m(SKIN)
	var white := _m(Color(0.96, 0.95, 0.92), 0.8)
	_split(0.5, 0.46, -0.55, 0.5, -0.18, 0.9, skin, 8, false)
	_dome(u, Vector3(0, 0.5, 0), 0.46, skin, Vector3(1, 0.7, 0.9))
	# rode hoofdband met loshangende linten
	var red := _m(Color(0.85, 0.12, 0.1), 0.6)
	_tube(u, Vector3(0, 0.42, 0), 0.475, 0.12, red, Vector3.ZERO, -1.0, 12).scale = Vector3(1, 1, 0.92)
	for s in [-1.0, 1.0]:
		_box(u, Vector3(s * 0.12, 0.3, -0.48), Vector3(0.08, 0.32, 0.03), red, Vector3(0, 0, s * 20))
	var fz := 0.44
	_eye(u, Vector3(-0.16, 0.14, fz), 0.1)
	_eye(u, Vector3(0.16, 0.14, fz), 0.1)
	# dikke witte wenkbrauwen die naar beneden hangen (bewegen mee met de stemming)
	for s in [-1.0, 1.0]:
		var bw := _ball(u, Vector3(s * 0.2, 0.3, fz + 0.03), 0.13, white, Vector3(1.4, 0.55, 0.5), 8, 4)
		bw.rotation_degrees.z = s * -18
		bw.set_meta("rot", s * -18.0)
		bw.set_meta("y", 0.3)
		_brows.append(bw)
	_nose(u, 0.2, -0.08, fz, 0.07, skin, 0.07)
	# snor aan de bovenkant, de lange baard aan de onderkant (gaat dus niet mee op en neer)
	for s in [-1.0, 1.0]:
		_ball(u, Vector3(s * 0.15, -0.14, fz + 0.04), 0.13, white, Vector3(1.5, 0.5, 0.6), 8, 4).rotation_degrees.z = s * 22
	_wedge(_head, Vector3(0, -0.6, 0.3), Vector3(0.62, 0.75, 0.35), white, Vector3(0, 0, 180), 0.5)
	_ball(_head, Vector3(0, -0.35, 0.36), 0.3, white, Vector3(1.3, 0.8, 0.6), 8, 5)
	for s in [-1.0, 1.0]:
		_ball(u, Vector3(s * 0.47, 0.06, 0.0), 0.1, skin, Vector3(0.6, 1.2, 1.0), 6, 4)

# Coach Mika (Trick School): rond gezicht, turquoise pet met klep en een zonnebril erop,
# korte bruine haren eronder, sproeten en een fluitje aan een koord op het blauwe trainingsjack.
func _mika() -> void:
	var teal := Color(0.2, 0.78, 0.6)
	_torso({jacket = Color(0.18, 0.3, 0.6), trim = teal, shirt = Color(0.95, 0.95, 0.95),
		glove = SKIN, w = 0.78})
	var b := _body
	var white := _m(Color(0.92, 0.92, 0.95), 0.5)
	_box(b, Vector3(-0.18, -1.25, 0.66), Vector3(0.04, 0.6, 0.03), white, Vector3(0, 0, 18))
	_box(b, Vector3(0.18, -1.25, 0.66), Vector3(0.04, 0.6, 0.03), white, Vector3(0, 0, -18))
	var gold := _m(Color(1.0, 0.82, 0.2), 0.3, 0.8, 0.2)
	_tube(b, Vector3(0, -1.55, 0.7), 0.07, 0.16, gold, Vector3(90, 0, 0), -1.0, 8)
	_ball(b, Vector3(0, -1.55, 0.8), 0.08, gold, Vector3.ONE, 8, 4)
	_head.position = Vector3(0, 0.0, 0)
	var u := _up
	var skin := _m(SKIN)
	var fz := 0.44
	_split(0.5, 0.46, -0.55, 0.5, -0.2, 0.9, skin, 8, false)
	_dome(u, Vector3(0, 0.5, 0), 0.46, skin, Vector3(1, 0.7, 0.9))
	# korte haren onder de pet uit
	var hair := _m(Color(0.42, 0.25, 0.12), 0.8)
	for sd in [-1.0, 1.0]:
		_box(u, Vector3(sd * 0.44, 0.3, 0.0), Vector3(0.1, 0.28, 0.6), hair)
	_box(u, Vector3(0, 0.3, -0.42), Vector3(0.8, 0.3, 0.1), hair)
	# pet: kap, klep naar voren en de zonnebril op de pet
	var cap := _m(teal, 0.55)
	_dome(u, Vector3(0, 0.46, 0), 0.5, cap, Vector3(1, 0.62, 0.95))
	_box(u, Vector3(0, 0.45, fz + 0.18), Vector3(0.78, 0.05, 0.36), _m(teal.darkened(0.35), 0.5), Vector3(-8, 0, 0))
	_ball(u, Vector3(0, 0.78, 0), 0.05, _m(teal.darkened(0.35)), Vector3.ONE, 6, 3)
	var shade := _m(Color(0.06, 0.06, 0.08), 0.15, 0.6)
	for sd in [-1.0, 1.0]:
		_box(u, Vector3(sd * 0.15, 0.6, fz + 0.02), Vector3(0.22, 0.12, 0.04), shade, Vector3(-20, 0, 0))
	_box(u, Vector3(0, 0.62, fz + 0.03), Vector3(0.1, 0.03, 0.03), shade)
	# ogen, wenkbrauwen, neus, sproeten, oren
	for sd in [-1.0, 1.0]:
		_eye(u, Vector3(sd * 0.16, 0.12, fz), 0.1, Vector2(0.0, 0.05))
		_brow(u, Vector3(sd * 0.16, 0.27, fz + 0.03), 0.14, sd * -6, 0.28)
		_ball(u, Vector3(sd * 0.47, 0.06, 0.0), 0.1, skin, Vector3(0.6, 1.2, 1.0), 6, 4)
	_nose(u, 0.18, -0.06, fz, 0.07, skin, 0.06)
	_dots(u, [Vector2(-0.28, -0.04), Vector2(-0.22, -0.09), Vector2(0.28, -0.04), Vector2(0.22, -0.09)], fz - 0.02)

# Geen monden: het hoofd is in twee delen gesneden en de bovenkant gaat op en neer als ze praten.

# Thomas (schets 1, linksboven): blokhoofd met blond krullend haar, vier ronde ogen (twee groot,
# twee klein ernaast), boze zwarte wenkbrauwen, een lange neus, elfenoren en sproeten.
# Blauw vliegpak met oranje kraag en harnasriemen.
func _thomas() -> void:
	_torso({jacket = Color(0.22, 0.42, 0.62), trim = Color(1.0, 0.56, 0.16), shirt = Color(0.9, 0.9, 0.88),
		glove = Color(0.2, 0.2, 0.22), w = 0.78})
	var b := _body
	var strap := _m(Color(0.15, 0.15, 0.18), 0.5)
	for s in [-1.0, 1.0]:
		_box(b, Vector3(s * 0.4, -1.45, 0.62), Vector3(0.1, 0.9, 0.05), strap, Vector3(8, 0, s * -6))
	_box(b, Vector3(0, -1.62, 0.7), Vector3(0.95, 0.1, 0.05), strap)
	_box(b, Vector3(0, -1.62, 0.73), Vector3(0.18, 0.16, 0.04), _m(Color(0.8, 0.82, 0.85), 0.3, 0.8))
	_tube(b, Vector3(-0.55, -1.2, 0.58), 0.13, 0.03, _m(Color(0.1, 0.15, 0.3)), Vector3(80, 0, 0), -1.0, 10)
	_head.position = Vector3(0, 0.0, 0)
	var u := _up
	var skin := _m(SKIN)
	var fz := func(y: float) -> float: return 0.9 * (0.5 - 0.08 * (y + 0.6) / 1.2)
	_split(0.5 / 0.7071, 0.42 / 0.7071, -0.6, 0.6, -0.24, 0.9, skin)
	# blonde krullen: een bol van losse krulletjes over de kruin, achter en langs de zijkant,
	# en een rij krullen als pony boven de ogen
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var blond := [_m(Color(0.98, 0.82, 0.4), 0.7), _m(Color(0.92, 0.72, 0.3), 0.7), _m(Color(1.0, 0.9, 0.55), 0.7)]
	for i in 46:
		var th := rng.randf() * TAU
		var ph := rng.randf_range(-0.25, 1.35)
		var dir := Vector3(sin(th) * cos(ph), sin(ph), cos(th) * cos(ph))
		# niet voor het gezicht
		if dir.z > 0.55 and dir.y < 0.45:
			continue
		var pos := Vector3(dir.x * 0.56, 0.34 + dir.y * 0.42, dir.z * 0.5)
		_ball(u, pos, rng.randf_range(0.11, 0.16), blond[i % 3], Vector3.ONE, 7, 5)
	for i in 8:
		var x := -0.42 + i * 0.12
		var pos := Vector3(x, 0.42 + rng.randf_range(-0.03, 0.03), fz.call(0.42) + 0.02)
		_ball(u, pos, 0.1, blond[i % 3], Vector3.ONE, 7, 5)
		if i % 2 == 0:
			_ring(u, pos + Vector3(0, -0.05, 0.08), 0.06, 0.025, blond[(i + 1) % 3], Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		for k in 3:
			_ball(u, Vector3(s * 0.52, 0.2 - k * 0.14, -0.05 - k * 0.04), 0.12, blond[k], Vector3.ONE, 7, 5)
	# oren, ogen, wenkbrauwen, neus, sproeten
	for s in [-1.0, 1.0]:
		_elf_ear(u, Vector3(s * 0.47, 0.0, 0.05), s, 0.42, skin, Color(0.85, 0.55, 0.5))
		_eye(u, Vector3(s * 0.16, 0.12, fz.call(0.12) + 0.02), 0.115, Vector2(s * -0.2, 0.1))
		_eye(u, Vector3(s * 0.34, 0.0, fz.call(0.0) + 0.01), 0.075, Vector2(s * 0.3, 0.0))
		_brow(u, Vector3(s * 0.17, 0.28, fz.call(0.28) + 0.03), 0.22, s * 16)
	_nose(u, 0.26, -0.1, fz.call(0.05) - 0.02, 0.09, skin, 0.065)
	_dots(u, [Vector2(-0.3, -0.1), Vector2(-0.24, -0.15), Vector2(-0.34, -0.16), Vector2(0.3, -0.1), Vector2(0.24, -0.15), Vector2(0.34, -0.16)], fz.call(-0.13) + 0.01)
	# blonde snor net boven de snijlijn: daar klapt het hoofd open
	var zs: float = fz.call(-0.22) + 0.04
	for s in [-1.0, 1.0]:
		_ball(u, Vector3(s * 0.1, -0.2, zs), 0.09, blond[0], Vector3(1.4, 0.55, 0.6), 8, 4).rotation_degrees.z = s * -14
		_ball(u, Vector3(s * 0.22, -0.24, zs - 0.02), 0.05, blond[1], Vector3(1.2, 0.7, 0.7), 6, 4).rotation_degrees.z = s * 30
		_ball(u, Vector3(s * 0.27, -0.2, zs - 0.03), 0.035, blond[2], Vector3.ONE, 6, 3)


# Commandant Reyes (schets 6): smal blokgezicht met rode huid in een gordijn van lang steil groen
# haar met een scheiding en een pony met een inkeping, twee grote en twee kleine ogen en een lange
# driehoeksneus met een donkere punt. Marineblauwe jas met epauletten.
func _reyes() -> void:
	var skin_c := Color(0.8, 0.24, 0.2)
	_torso({jacket = Color(0.14, 0.18, 0.3), trim = Color(0.2, 0.25, 0.4), shirt = Color(0.92, 0.92, 0.9),
		glove = Color(0.92, 0.92, 0.9), w = 0.74, skin = skin_c})
	var b := _body
	var gold := _m(Color(1.0, 0.72, 0.28), 0.3, 0.7, 0.3)
	for s in [-1.0, 1.0]:
		_box(b, Vector3(s * 0.7, -0.78, 0), Vector3(0.42, 0.06, 0.34), gold, Vector3(0, 0, s * -14))
	for i in 3:
		_box(b, Vector3(0.38 + i * 0.09, -1.18, 0.62), Vector3(0.06, 0.14, 0.02), gold)
		_ball(b, Vector3(0, -1.4 - i * 0.2, 0.68), 0.04, gold, Vector3(1, 1, 0.5), 6, 3)
	_head.position = Vector3(0, 0.06, 0)
	var u := _up
	var skin := _m(skin_c)
	var hair := _m(Color(0.22, 0.7, 0.32), 0.7)
	var strand := _m(Color(0.06, 0.3, 0.12), 0.8, 0.0, 0.0, false)
	var fz := 0.38
	_split(0.4 / 0.7071, 0.4 / 0.7071, -0.625, 0.625, -0.26, 0.95, skin)
	# haar: kap met scheiding, pony met een V-inkeping, gordijnen tot onder de kin, achterkant
	for s in [-1.0, 1.0]:
		_box(u, Vector3(s * 0.25, 0.68, 0), Vector3(0.52, 0.2, 0.95), hair, Vector3(0, 0, s * -10))
		_box(u, Vector3(s * 0.2, 0.47, fz + 0.04), Vector3(0.36, 0.24, 0.08), hair)
		var cur := _box(u, Vector3(s * 0.52, -0.25, 0.04), Vector3(0.22, 1.75, 0.92), hair, Vector3(0, 0, s * 4))
		for k in 2:
			_box(cur, Vector3(-s * 0.02 + (k - 0.5) * 0.08, -0.1, 0.47), Vector3(0.015, 1.4, 0.02), strand)
	_wedge(u, Vector3(0, 0.38, fz + 0.06), Vector3(0.1, 0.16, 0.06), skin)
	_box(u, Vector3(0, -0.2, -0.47), Vector3(1.28, 1.75, 0.14), hair)
	for s in [-1.0, 1.0]:
		_eye(u, Vector3(s * 0.15, 0.19, fz + 0.02), 0.125, Vector2(0.0, 0.0))
		_eye(u, Vector3(s * 0.31, 0.06, fz + 0.05), 0.075, Vector2(s * 0.3, 0.2))
		_brow(u, Vector3(s * 0.15, 0.36, fz + 0.03), 0.12, s * 8, 0.3)
	_nose(u, 0.38, -0.14, fz - 0.02, 0.1, skin, 0.0, true)
	var lip := _m(Color(0.05, 0.62, 0.3), 0.2, 0.2)
	for s in [-1.0, 1.0]:
		_ball(u, Vector3(s * 0.06, -0.21, fz + 0.02), 0.07, lip, Vector3(1.5, 0.6, 0.6), 8, 4).rotation_degrees.z = s * -10
	_ball(_head, Vector3(0, -0.31, fz + 0.02), 0.1, lip, Vector3(1.55, 0.5, 0.55), 8, 4)


# Sergeant Brannock (schets 11): klokvormig hoofd met een plukje, één heel boze wenkbrauw,
# ronde ogen, een eendensnavel (boven- en ondersnavel horen bij de twee helften) en stoppels.
# Groen veldvest met zakken.
func _brannock() -> void:
	var skin_c := Color(0.7, 0.75, 0.62)
	_torso({jacket = Color(0.28, 0.36, 0.22), trim = Color(0.2, 0.26, 0.16), shirt = Color(0.45, 0.42, 0.32),
		glove = Color(0.25, 0.18, 0.12), w = 0.92, collar = false, skin = skin_c})
	var b := _body
	var pouch := _m(Color(0.22, 0.28, 0.17), 0.8)
	for s in [-1.0, 1.0]:
		_box(b, Vector3(s * 0.42, -1.45, 0.7), Vector3(0.32, 0.3, 0.12), pouch)
		_box(b, Vector3(s * 0.42, -1.31, 0.76), Vector3(0.34, 0.06, 0.06), pouch)
	_box(b, Vector3(0, -1.12, 0.53), Vector3(0.1, 0.15, 0.02), _m(Color(0.8, 0.8, 0.82), 0.3, 0.9), Vector3(0, 0, 8))
	for i in 3:
		_wedge(b, Vector3(-0.98, -1.15 - i * 0.09, 0.15), Vector3(0.2, 0.08, 0.06), _m(Color(1, 0.8, 0.3), 0.4, 0.3, 0.3), Vector3(0, -60, 180))
	_head.position = Vector3(0, 0.02, 0)
	var u := _up
	var skin := _m(skin_c)
	_split(0.6, 0.52, -0.6, 0.45, -0.2, 0.85, skin, 8, false)
	_dome(u, Vector3(0, 0.45, 0), 0.52, skin, Vector3(1, 0.65, 0.85))
	for i in 3:
		_wedge(u, Vector3(-0.38 + i * 0.1, 0.72 - i * 0.04, 0.05), Vector3(0.14, 0.22, 0.2), skin, Vector3(0, 0, 25 - i * 10))
	var fz := 0.47
	_eye(u, Vector3(-0.17, 0.12, fz), 0.12, Vector2(0.25, 0.0))
	_eye(u, Vector3(0.17, 0.12, fz), 0.13, Vector2(-0.25, 0.0))
	_brow(u, Vector3(-0.17, 0.29, fz + 0.03), 0.18, -12, 0.35)
	_brow(u, Vector3(0.19, 0.32, fz + 0.03), 0.28, 28, 0.42)
	# snavel: bovenste helft aan de bovenkant, onderste aan de onderkant
	_dome(u, Vector3(0, -0.2, fz + 0.08), 0.15, _m(Color(1.0, 0.64, 0.22), 0.45), Vector3(1.5, 0.9, 1.4))
	_dots(u, [Vector2(-0.05, -0.12), Vector2(0.05, -0.12)], fz + 0.27, 0.018)
	_dome(_head, Vector3(0, -0.2, fz + 0.08), 0.14, _m(Color(0.92, 0.52, 0.16), 0.45), Vector3(1.45, 0.6, 1.3), Vector3(180, 0, 0))
	_dots(u, [Vector2(-0.33, -0.06), Vector2(-0.28, -0.13), Vector2(-0.37, -0.15), Vector2(0.32, -0.08), Vector2(0.28, -0.16), Vector2(0.36, -0.17)], fz)
	_dots(_head, [Vector2(-0.3, -0.26), Vector2(0.31, -0.27), Vector2(-0.08, -0.38), Vector2(0.06, -0.4)], fz)


# Kit (schets 7): een mollige ster met ronde punten, ogen met wimpers en sproetjes. De ster is
# horizontaal doorgesneden. Zweeft op een stuwring en heeft twee losse handjes.
func _kit() -> void:
	_head.position = Vector3(0, -0.3, 0)
	var u := _up
	var body := _m(Color(0.76, 0.62, 1.0), 0.4, 0.0, 0.15)
	var dark := _m(Color(0.2, 0.03, 0.08), 0.9, 0.0, 0.0, false)
	_dome(u, Vector3.ZERO, 0.55, body, Vector3(1, 1, 0.6))
	_dome(_head, Vector3.ZERO, 0.55, body, Vector3(1, 1, 0.6), Vector3(180, 0, 0))
	for part in 2:
		_tube(u if part == 1 else _head, Vector3(0, 0.012 if part == 1 else -0.012, 0), 0.53, 0.02, dark, Vector3.ZERO, -1.0, 10).scale = Vector3(1, 1, 0.6)
	var wob := [0.0, 8.0, -6.0, 5.0, -9.0]
	for i in 5:
		var a := TAU * i / 5.0 + deg_to_rad(wob[i])
		var arm := Node3D.new()
		arm.rotation.z = a
		(u if cos(a) > 0.0 else _head).add_child(arm)
		_tube(arm, Vector3(0, 0.72, 0), 0.34, 0.62, body, Vector3.ZERO, 0.13, 6).scale = Vector3(1, 1, 0.6)
		_ball(arm, Vector3(0, 1.02, 0), 0.14, body, Vector3(1, 1, 0.6), 8, 4)
	_pivot = Vector3(0, 0, -0.3)
	var fz := 0.32
	var ink := _m(INK, 0.6, 0.0, 0.0, false)
	for s in [-1.0, 1.0]:
		var e := _eye(u, Vector3(s * 0.17, 0.17, fz - 0.02), 0.13, Vector2(s * -0.15, 0.15))
		for k in 3:
			var a := deg_to_rad(60.0 + k * 30.0) if s < 0.0 else deg_to_rad(120.0 - k * 30.0)
			_wedge(e, Vector3(cos(a) * 0.16, sin(a) * 0.16, 0.02), Vector3(0.04, 0.09, 0.03), ink, Vector3(0, 0, rad_to_deg(a) - 90.0))
	_dots(_head, [Vector2(-0.3, -0.1), Vector2(-0.24, -0.14), Vector2(-0.33, -0.17), Vector2(0.3, -0.1), Vector2(0.24, -0.14), Vector2(0.33, -0.17)], fz - 0.03)
	# stuwring met gloed
	_ring(_body, Vector3(0, -1.45, 0), 0.4, 0.1, _m(Color(0.3, 0.3, 0.38), 0.3, 0.8), Vector3(10, 0, 0))
	_tube(_body, Vector3(0, -1.75, 0), 0.3, 0.5, _m(Color(0.4, 0.9, 1.0), 0.3, 0.0, 1.8, false), Vector3.ZERO, 0.05, 8)
	for s in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(s * 1.0, -0.6, 0.1)
		sh.set_meta("side", s)
		_body.add_child(sh)
		var el := Node3D.new()
		el.position = Vector3(0, -0.4, 0)
		sh.add_child(el)
		_ball(el, Vector3(0, -0.2, 0), 0.14, body, Vector3(1, 0.9, 0.8), 8, 5)
		_ball(el, Vector3(-s * 0.12, -0.12, 0.04), 0.06, body, Vector3.ONE, 6, 3)
		if s > 0.0:
			_arm = sh
			_elbow = el


# Admiraal Vorn (schets 1, linksonder): kaal klokhoofd met zwarte hoorntjes en een krulletje,
# zware zwarte wenkbrauwen, loerende ogen met dikke oogleden, een grote knobbelneus, rimpels,
# elfenoren en grote ringoorbellen. Zwarte admiraalsjas.
func _vorn() -> void:
	var skin_c := Color(0.74, 0.3, 0.24)
	_torso({jacket = Color(0.09, 0.09, 0.11), trim = Color(0.6, 0.08, 0.08), shirt = Color(0.25, 0.05, 0.06),
		glove = Color(0.06, 0.06, 0.07), w = 0.9, skin = skin_c})
	var b := _body
	var gold := _m(Color(1.0, 0.75, 0.3), 0.25, 0.9, 0.2)
	var steel := _m(Color(0.35, 0.36, 0.4), 0.3, 0.8)
	for s in [-1.0, 1.0]:
		_dome(b, Vector3(s * 0.85, -0.85, 0), 0.4, steel, Vector3(1.1, 0.8, 1.0), Vector3(0, 0, s * -15))
	for i in 3:
		_box(b, Vector3(-0.42 + i * 0.12, -1.5, 0.68), Vector3(0.08, 0.1, 0.02), _m([Color(0.8, 0.1, 0.1), Color(0.2, 0.2, 0.8), Color(0.9, 0.8, 0.2)][i]))
		_ball(b, Vector3(-0.42 + i * 0.12, -1.6, 0.69), 0.045, gold, Vector3(1, 1, 0.4), 6, 3)
	_head.position = Vector3(0, 0.0, 0)
	var u := _up
	var skin := _m(skin_c, 0.55)
	var horn := _m(Color(0.1, 0.08, 0.1), 0.4)
	var ink := _m(INK, 0.6, 0.0, 0.0, false)
	_split(0.62, 0.5, -0.6, 0.4, -0.24, 0.82, skin, 8, false)
	_dome(u, Vector3(0, 0.4, 0), 0.5, skin, Vector3(1, 0.75, 0.82))
	var fz := 0.48
	for s in [-1.0, 1.0]:
		_tube(u, Vector3(s * 0.52, 0.62, 0), 0.12, 0.32, horn, Vector3(0, 0, s * -55), 0.07, 6)
		_tube(u, Vector3(s * 0.66, 0.84, 0), 0.075, 0.3, horn, Vector3(0, 0, s * -10), 0.0, 6)
		_brow(u, Vector3(s * 0.22, 0.33, fz), 0.26, s * -6, 0.45)
		_eye(u, Vector3(s * 0.2, 0.15, fz + 0.01), 0.1, Vector2(s * -0.3, -0.3), 0.45)
		_box(u, Vector3(s * 0.2, 0.03, fz + 0.02), Vector3(0.14, 0.018, 0.02), ink, Vector3(0, 0, s * 8))
		_box(u, Vector3(s * 0.3, -0.12, fz - 0.01), Vector3(0.025, 0.2, 0.03), ink, Vector3(0, 0, s * 25))
		_elf_ear(u, Vector3(s * 0.56, 0.05, 0), s, 0.4, skin, Color(0.5, 0.15, 0.12))
		_hoop(u, Vector3(s * 0.62, -0.32, 0.06), 0.13)
	_ring(u, Vector3(0.0, 0.82, 0.05), 0.07, 0.022, horn, Vector3(90, 0, 0))
	_tube(u, Vector3(0.0, 0.74, 0.05), 0.02, 0.08, horn)
	_nose(u, 0.3, -0.06, fz - 0.03, 0.12, skin, 0.1)
	_wedge(_head, Vector3(0, -0.5, fz + 0.02), Vector3(0.08, 0.06, 0.03), ink, Vector3(0, 0, 180))
	# scherpe tanden: een rij aan de bovenkant (met twee lange hoektanden) en twee die van onderen
	# omhoog steken; zo zie je waar het hoofd openklapt
	var tooth := _m(Color(0.96, 0.93, 0.82), 0.3)
	var zt := fz - 0.01
	for i in 7:
		var x := -0.21 + i * 0.07
		var long := i == 1 or i == 5
		var ln := 0.16 if long else 0.08
		_wedge(u, Vector3(x, -0.24 - ln * 0.5, zt - absf(x) * 0.12), Vector3(0.06, ln, 0.04), tooth, Vector3(0, 0, 180))
	for s in [-1.0, 1.0]:
		_wedge(_head, Vector3(s * 0.27, -0.3, zt - 0.03), Vector3(0.07, 0.13, 0.04), tooth)



# Spark (Night Owls): jong en snel. Rond hoofd met oranje stekelhaar, een vliegbril op het
# voorhoofd, grote glanzende ogen en sproeten. Oranje vliegjack.
func _spark() -> void:
	_torso({jacket = Color(0.85, 0.42, 0.12), trim = Color(0.2, 0.2, 0.24), shirt = Color(0.95, 0.9, 0.8),
		glove = Color(0.2, 0.2, 0.22), w = 0.72})
	_head.position = Vector3(0, -0.02, 0)
	var u := _up
	var skin := _m(Color(0.95, 0.78, 0.62))
	var fz := 0.46
	_split(0.48, 0.44, -0.55, 0.5, -0.2, 0.9, skin, 8, false)
	_dome(u, Vector3(0, 0.5, 0), 0.46, skin, Vector3(1, 0.8, 0.95))
	var hair := [_m(Color(1.0, 0.5, 0.12), 0.6), _m(Color(1.0, 0.66, 0.2), 0.6)]
	for i in 11:
		var a := -1.3 + i * 0.26
		_tube(u, Vector3(sin(a) * 0.38, 0.72 + cos(a) * 0.1, -0.05 + cos(a * 2.0) * 0.08), 0.12, 0.5, hair[i % 2], Vector3(-15, 0, -rad_to_deg(a) * 0.9), 0.0, 5)
	# Vliegbril op het voorhoofd
	var strap := _m(Color(0.15, 0.15, 0.17), 0.5)
	_box(u, Vector3(0, 0.42, fz - 0.06), Vector3(0.95, 0.09, 0.1), strap)
	for s in [-1.0, 1.0]:
		_ring(u, Vector3(s * 0.17, 0.44, fz + 0.02), 0.12, 0.04, _m(Color(0.75, 0.75, 0.78), 0.3, 0.8), Vector3(90, 0, 0))
		_ball(u, Vector3(s * 0.17, 0.44, fz + 0.01), 0.1, _m(Color(0.4, 0.85, 1.0), 0.1, 0.2, 0.6), Vector3(1, 1, 0.4), 8, 4)
		_eye(u, Vector3(s * 0.17, 0.16, fz + 0.01), 0.13, Vector2(s * -0.1, 0.1))
		_brow(u, Vector3(s * 0.18, 0.31, fz + 0.03), 0.16, s * -10, 0.3)
	_nose(u, 0.14, -0.06, fz - 0.02, 0.06, skin, 0.05)
	_dots(u, [Vector2(-0.28, -0.02), Vector2(-0.22, -0.07), Vector2(-0.32, -0.08), Vector2(0.28, -0.02), Vector2(0.22, -0.07), Vector2(0.32, -0.08)], fz - 0.02)
	_headset(_head, 0.47, -0.05, 0.0, Color(0.25, 0.2, 0.18))


# Bolt (Night Owls): de sluipschutter. Een helm met een teal vizier dat het halve gezicht
# bedekt, één groot vizierlampje, een rustige mond (snor) en een donker teal pak.
func _bolt() -> void:
	_torso({jacket = Color(0.12, 0.3, 0.3), trim = Color(0.08, 0.18, 0.18), shirt = Color(0.25, 0.25, 0.27),
		glove = Color(0.1, 0.1, 0.12), w = 0.8})
	_head.position = Vector3(0, 0.0, 0)
	var u := _up
	var skin := _m(Color(0.55, 0.38, 0.28))
	var fz := 0.47
	_split(0.5, 0.48, -0.58, 0.45, -0.22, 0.9, skin, 8, false)
	var helm := _m(Color(0.2, 0.3, 0.32), 0.35, 0.5)
	_dome(u, Vector3(0, 0.42, 0), 0.56, helm, Vector3(1, 0.85, 1.0))
	_box(u, Vector3(0, 0.17, fz + 0.03), Vector3(0.86, 0.28, 0.1), _m(Color(0.3, 0.9, 0.8), 0.1, 0.3, 0.9))
	_ball(u, Vector3(0.2, 0.17, fz + 0.1), 0.11, _m(Color(1.0, 0.3, 0.2), 0.1, 0.0, 2.0), Vector3(1, 1, 0.5), 8, 4)
	_ring(u, Vector3(0.2, 0.17, fz + 0.1), 0.14, 0.04, _m(Color(0.1, 0.1, 0.1), 0.4, 0.6), Vector3(90, 0, 0))
	_box(u, Vector3(0.48, 0.3, 0.0), Vector3(0.08, 0.3, 0.5), helm)
	_tube(u, Vector3(-0.5, 0.6, -0.1), 0.02, 0.6, _m(Color(0.1, 0.1, 0.1)), Vector3(0, 0, 10))
	_nose(u, 0.05, -0.1, fz - 0.02, 0.08, skin, 0.04)
	var stache := _m(Color(0.15, 0.1, 0.08), 0.8)
	for s in [-1.0, 1.0]:
		_ball(u, Vector3(s * 0.1, -0.17, fz + 0.03), 0.08, stache, Vector3(1.5, 0.5, 0.6), 8, 4).rotation_degrees.z = s * 12


# Dominion-radio: geen gezicht, een onderschepte zender. Een kastje met een rood rooster,
# een antenne en een knipperlampje; het deksel klapt op en neer bij het praten.
func _dom() -> void:
	_head.position = Vector3(0, -0.4, 0)
	var u := _up
	var case_m := _m(Color(0.2, 0.2, 0.23), 0.5, 0.4)
	var red := _m(Color(1.0, 0.25, 0.2), 0.3, 0.0, 1.4, false)
	_box(_head, Vector3(0, -0.35, 0), Vector3(1.5, 0.9, 0.7), case_m)
	_box(u, Vector3(0, 0.25, 0), Vector3(1.5, 0.35, 0.7), case_m)
	for i in 6:
		_box(_head, Vector3(-0.35, -0.6 + i * 0.1, 0.36), Vector3(0.55, 0.04, 0.02), red)
	_ring(_head, Vector3(0.38, -0.35, 0.36), 0.25, 0.05, _m(Color(0.6, 0.6, 0.62), 0.3, 0.8), Vector3(90, 0, 0))
	_ball(_head, Vector3(0.38, -0.35, 0.33), 0.2, _m(Color(0.1, 0.1, 0.1), 0.8), Vector3(1, 1, 0.4), 10, 5)
	_tube(u, Vector3(0.55, 0.9, 0), 0.03, 1.0, _m(Color(0.5, 0.5, 0.52), 0.3, 0.8))
	_ball(u, Vector3(0.55, 1.42, 0), 0.08, red)
	_box(u, Vector3(0, 0.45, 0.2), Vector3(0.9, 0.05, 0.2), _m(Color(0.6, 0.1, 0.08), 0.5))
