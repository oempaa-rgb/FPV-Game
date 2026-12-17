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
## Springt even op als er iemand anders gaat praten (0..1).
var pop := 0.0
## Achtergrond en lijst in de kleur van het personage.
var frame := true

var _vp: SubViewport
var _holder: Node3D
var _body: Node3D
var _head: Node3D
var _jaw: Node3D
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
var _jaw_rest := Vector3.ZERO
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
	_vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(_vp)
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
	for e in _eyes:
		if is_instance_valid(e):
			e.scale.y = lid
	# Kaak: getrapt open/dicht zoals een 8-bit mondje, alleen tijdens praten
	if _jaw:
		var steps := floorf(_t * 11.0)
		var open := absf(sin(steps * 1.7)) * _talk_amt
		_jaw.position = _jaw_rest + Vector3(0, -0.1 * open, 0.02 * open)
		_jaw.rotation.x = 0.25 * open
	# Gebaren: tijdens praten af en toe de hand omhoog
	_gesture_timer -= d
	if _gesture_timer <= 0.0:
		_gesture_timer = 0.8 + randf() * 1.6
		_gesture_target = randf_range(0.5, 1.0) if talk and randf() < 0.7 else 0.0
	if not talk:
		_gesture_target = 0.0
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
	queue_redraw()


func _draw() -> void:
	if not frame:
		return
	var c: Dictionary = SBStory.CAST.get(who, SBStory.CAST.reyes)
	var col: Color = c.col
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.03, 0.04, 0.08, 0.95))
	var ctr := size * Vector2(0.5, 0.4)
	for i in 6:
		draw_circle(ctr, size.x * (0.5 - i * 0.07), Color(col, 0.05 + i * 0.015))
	# Een paar horizontale lijnen (gang van het schip) achter het personage
	for i in 4:
		var y := size.y * (0.12 + i * 0.09)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(col, 0.06), 2.0)
	draw_rect(r, col, false, 3.0)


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


## Volle lippen: bovenlip met een boogje (twee bolletjes), donkere mond, twee voortanden.
## De onderlip hangt aan een kaak-knoop die open en dicht gaat. Geeft de kaak terug.
func _lips(p: Node3D, y: float, z: float, w: float, col: Color, teeth := true) -> Node3D:
	var lip := _m(col, 0.4)
	for s in [-1.0, 1.0]:
		_ball(p, Vector3(s * w * 0.27, y + 0.01, z), w * 0.32, lip, Vector3(1.6, 0.55, 0.6), 8, 4).rotation_degrees.z = s * -8
	_box(p, Vector3(0, y - w * 0.18, z - 0.03), Vector3(w * 1.25, w * 0.3, 0.05), _m(Color(0.12, 0.03, 0.04), 0.8, 0.0, 0.0, false))
	if teeth:
		for s in [-1.0, 1.0]:
			_box(p, Vector3(s * w * 0.08, y - w * 0.1, z + 0.0), Vector3(w * 0.14, w * 0.17, 0.04), _m(Color(0.97, 0.95, 0.88), 0.3, 0.0, 0.0, false))
	var jaw := Node3D.new()
	jaw.position = Vector3(0, y - w * 0.3, z)
	p.add_child(jaw)
	_ball(jaw, Vector3.ZERO, w * 0.42, lip, Vector3(1.55, 0.5, 0.55), 8, 4)
	# kuiltje onder de lip, zoals in de tekeningen
	_box(jaw, Vector3(0, -w * 0.32, -0.02), Vector3(w * 0.12, w * 0.12, 0.04), _m(INK, 0.6, 0.0, 0.0, false), Vector3(0, 0, 45))
	return jaw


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
	var mi := _tube(p, pos, bottom / 0.7071, h, m, Vector3(0, 45, 0), top / 0.7071, 4)
	mi.scale = Vector3(1, 1, depth)
	return mi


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


# ------------------------------------------------------------------ personages

func _build() -> void:
	_rebuild = false
	if not _holder:
		return
	for ch in _holder.get_children():
		ch.queue_free()
	_eyes.clear()
	_jaw = null
	_arm = null
	_elbow = null
	_body = Node3D.new()
	_holder.add_child(_body)
	_head = Node3D.new()
	_body.add_child(_head)
	match who:
		"thomas": _thomas()
		"brannock": _brannock()
		"kit": _kit()
		"vorn": _vorn()
		_: _reyes()
	if _jaw:
		_jaw_rest = _jaw.position
	_head_rest = _head.position


# Thomas (schets 1, linksboven): blokhoofd, slordige pony, vier ronde ogen (twee groot, twee
# klein ernaast), boze zwarte wenkbrauwen, lange neus, volle lippen, elfenoren en sproeten.
# Blauw vliegpak met oranje kraag, harnasriemen en een vliegbril op zijn haar.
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
	var h := _head
	h.position = Vector3(0, 0.02, 0)
	var skin := _m(SKIN)
	var hair := _m(Color(0.3, 0.19, 0.12), 0.8)
	var fz := func(y: float) -> float: return 0.9 * (0.5 - 0.08 * (y + 0.6) / 1.2)
	_block_head(h, Vector3.ZERO, 0.5, 0.42, 1.2, 0.9, skin)
	# haar: kap, slordige pony van lokken en plukken langs de zijkant
	_block_head(h, Vector3(0, 0.55, -0.03), 0.47, 0.34, 0.32, 0.98, hair)
	var lens := [0.3, 0.38, 0.26, 0.4, 0.3, 0.36, 0.28]
	for i in 7:
		var x := -0.39 + i * 0.13
		_wedge(h, Vector3(x, 0.46 - float(lens[i]) * 0.4, fz.call(0.4) + 0.03), Vector3(0.17, lens[i], 0.1), hair, Vector3(0, 0, 180 + (i - 3) * 6))
	for s in [-1.0, 1.0]:
		_wedge(h, Vector3(s * 0.45, 0.12, 0.05), Vector3(0.16, 0.6, 0.5), hair, Vector3(0, 0, 180 + s * 8))
	_box(h, Vector3(0, 0.1, -0.42), Vector3(0.95, 0.9, 0.12), hair)
	# vliegbril op het haar
	var strapm := _m(Color(0.25, 0.2, 0.15), 0.7)
	_box(h, Vector3(0, 0.52, 0.0), Vector3(1.02, 0.08, 0.86), strapm)
	for s in [-1.0, 1.0]:
		_ring(h, Vector3(s * 0.15, 0.55, fz.call(0.55) + 0.06), 0.1, 0.035, _m(Color(0.6, 0.62, 0.65), 0.3, 0.8), Vector3(90, 0, 0))
		_ball(h, Vector3(s * 0.15, 0.55, fz.call(0.55) + 0.06), 0.085, _m(Color(0.3, 0.85, 1.0), 0.1, 0.0, 0.8, false), Vector3(1, 1, 0.35), 8, 3)
	# oren, ogen, wenkbrauwen
	for s in [-1.0, 1.0]:
		_elf_ear(h, Vector3(s * 0.46, 0.02, 0), s, 0.42, skin, Color(0.85, 0.55, 0.5))
		_eye(h, Vector3(s * 0.16, 0.12, fz.call(0.12) + 0.02), 0.115, Vector2(s * -0.2, 0.1))
		_eye(h, Vector3(s * 0.34, 0.0, fz.call(0.0) + 0.01), 0.075, Vector2(s * 0.3, 0.0))
		_brow(h, Vector3(s * 0.17, 0.28, fz.call(0.28) + 0.03), 0.22, s * 16)
	_nose(h, 0.26, -0.13, fz.call(0.05) - 0.02, 0.09, skin, 0.065)
	_jaw = _lips(h, -0.3, fz.call(-0.3) + 0.03, 0.27, Color(0.82, 0.42, 0.4))
	_dots(h, [Vector2(-0.3, -0.12), Vector2(-0.24, -0.17), Vector2(-0.34, -0.18), Vector2(0.3, -0.12), Vector2(0.24, -0.17), Vector2(0.34, -0.18)], fz.call(-0.15) + 0.01)


# Commandant Reyes (schets 6): smal blokgezicht in een gordijn van lang steil haar met een
# scheiding en een pony met een inkeping, twee grote en twee kleine ogen, een lange
# driehoeksneus met een donkere punt en brede lippen. Marineblauwe jas met epauletten.
func _reyes() -> void:
	_torso({jacket = Color(0.14, 0.18, 0.3), trim = Color(0.2, 0.25, 0.4), shirt = Color(0.92, 0.92, 0.9),
		glove = Color(0.92, 0.92, 0.9), w = 0.74, skin = Color(0.8, 0.6, 0.47)})
	var b := _body
	var gold := _m(Color(1.0, 0.72, 0.28), 0.3, 0.7, 0.3)
	for s in [-1.0, 1.0]:
		_box(b, Vector3(s * 0.7, -0.78, 0), Vector3(0.42, 0.06, 0.34), gold, Vector3(0, 0, s * -14))
	for i in 3:
		_box(b, Vector3(0.38 + i * 0.09, -1.18, 0.62), Vector3(0.06, 0.14, 0.02), gold)
		_ball(b, Vector3(0, -1.4 - i * 0.2, 0.68), 0.04, gold, Vector3(1, 1, 0.5), 6, 3)
	var h := _head
	h.position = Vector3(0, 0.06, 0)
	var skin := _m(Color(0.8, 0.6, 0.47))
	var hair := _m(Color(0.12, 0.09, 0.09), 0.75)
	var strand := _m(Color(0.04, 0.03, 0.03), 0.8, 0.0, 0.0, false)
	var fz := 0.38
	_block_head(h, Vector3.ZERO, 0.4, 0.4, 1.25, 0.95, skin)
	# haar: kap met scheiding, pony met een V-inkeping, gordijnen tot onder de kin, achterkant
	for s in [-1.0, 1.0]:
		_box(h, Vector3(s * 0.25, 0.68, 0), Vector3(0.52, 0.2, 0.95), hair, Vector3(0, 0, s * -10))
		_box(h, Vector3(s * 0.2, 0.47, fz + 0.04), Vector3(0.36, 0.24, 0.08), hair)
		var cur := _box(h, Vector3(s * 0.52, -0.25, 0.04), Vector3(0.22, 1.75, 0.92), hair, Vector3(0, 0, s * 4))
		for k in 2:
			_box(cur, Vector3(-s * 0.02 + (k - 0.5) * 0.08, -0.1, 0.47), Vector3(0.015, 1.4, 0.02), strand)
	_wedge(h, Vector3(0, 0.38, fz + 0.06), Vector3(0.1, 0.16, 0.06), skin)
	_box(h, Vector3(0, -0.2, -0.47), Vector3(1.28, 1.75, 0.14), hair)
	for s in [-1.0, 1.0]:
		_eye(h, Vector3(s * 0.15, 0.19, fz + 0.02), 0.125, Vector2(0.0, 0.0))
		_eye(h, Vector3(s * 0.31, 0.06, fz + 0.05), 0.075, Vector2(s * 0.3, 0.2))
		_brow(h, Vector3(s * 0.15, 0.36, fz + 0.03), 0.12, s * 8, 0.3)
		_box(h, Vector3(s * 0.2, -0.36, fz + 0.01), Vector3(0.02, 0.09, 0.03), strand, Vector3(0, 0, s * 30))
	_nose(h, 0.38, -0.14, fz - 0.02, 0.1, skin, 0.0, true)
	_jaw = _lips(h, -0.32, fz + 0.04, 0.3, Color(0.78, 0.3, 0.32), false)
	_tube(h, Vector3(0.0, -0.62, 0.0), 0.04, 0.02, strand)


# Sergeant Brannock (schets 11): klokvormig hoofd met een plukje, één heel boze wenkbrauw,
# ronde ogen, een eendensnavel met lippen en stoppelpuntjes. Groen veldvest met zakken.
func _brannock() -> void:
	_torso({jacket = Color(0.28, 0.36, 0.22), trim = Color(0.2, 0.26, 0.16), shirt = Color(0.45, 0.42, 0.32),
		glove = Color(0.25, 0.18, 0.12), w = 0.92, collar = false, skin = Color(0.7, 0.75, 0.62)})
	var b := _body
	var pouch := _m(Color(0.22, 0.28, 0.17), 0.8)
	for s in [-1.0, 1.0]:
		_box(b, Vector3(s * 0.42, -1.45, 0.7), Vector3(0.32, 0.3, 0.12), pouch)
		_box(b, Vector3(s * 0.42, -1.31, 0.76), Vector3(0.34, 0.06, 0.06), pouch)
	_box(b, Vector3(0, -1.12, 0.53), Vector3(0.1, 0.15, 0.02), _m(Color(0.8, 0.8, 0.82), 0.3, 0.9), Vector3(0, 0, 8))
	for i in 3:
		_wedge(b, Vector3(-0.98, -1.15 - i * 0.09, 0.15), Vector3(0.2, 0.08, 0.06), _m(Color(1, 0.8, 0.3), 0.4, 0.3, 0.3), Vector3(0, -60, 180))
	var h := _head
	h.position = Vector3(0, 0.02, 0)
	var skin := _m(Color(0.7, 0.75, 0.62))
	_tube(h, Vector3(0, -0.08, 0), 0.6, 1.05, skin, Vector3.ZERO, 0.52, 8).scale = Vector3(1, 1, 0.85)
	_dome(h, Vector3(0, 0.44, 0), 0.52, skin, Vector3(1, 0.65, 0.85))
	# plukje linksboven, zoals in de schets
	for i in 3:
		_wedge(h, Vector3(-0.38 + i * 0.1, 0.72 - i * 0.04, 0.05), Vector3(0.14, 0.22, 0.2), skin, Vector3(0, 0, 25 - i * 10))
	var fz := 0.47
	_eye(h, Vector3(-0.17, 0.12, fz), 0.12, Vector2(0.25, 0.0))
	_eye(h, Vector3(0.17, 0.12, fz), 0.13, Vector2(-0.25, 0.0))
	_brow(h, Vector3(-0.17, 0.29, fz + 0.03), 0.18, -12, 0.35)
	_brow(h, Vector3(0.19, 0.32, fz + 0.03), 0.28, 28, 0.42)
	var beak := _m(Color(1.0, 0.64, 0.22), 0.45)
	_ball(h, Vector3(0, -0.12, fz + 0.12), 0.14, beak, Vector3(1.5, 0.55, 1.3), 10, 5)
	_box(h, Vector3(0, -0.11, fz + 0.27), Vector3(0.18, 0.015, 0.02), _m(INK, 0.6, 0.0, 0.0, false))
	_dots(h, [Vector2(-0.05, -0.06), Vector2(0.05, -0.06)], fz + 0.24, 0.018)
	_box(h, Vector3(0, -0.2, fz + 0.06), Vector3(0.3, 0.06, 0.12), _m(Color(0.2, 0.05, 0.05), 0.8, 0.0, 0.0, false))
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.24, fz + 0.1)
	h.add_child(_jaw)
	_ball(_jaw, Vector3.ZERO, 0.13, _m(Color(0.92, 0.52, 0.16), 0.45), Vector3(1.35, 0.45, 1.1), 10, 5)
	_dots(h, [Vector2(-0.33, -0.06), Vector2(-0.28, -0.13), Vector2(-0.37, -0.15), Vector2(-0.3, -0.22),
		Vector2(0.32, -0.08), Vector2(0.28, -0.16), Vector2(0.36, -0.17), Vector2(-0.08, -0.38), Vector2(0.06, -0.4)], fz + 0.0)


# Kit (schets 7): een mollige ster met ronde punten, ogen met wimpers, sproetjes en een klein
# getuit mondje. Zweeft op een stuwring en heeft twee losse handjes.
func _kit() -> void:
	var h := _head
	h.position = Vector3(0, -0.3, 0)
	var body := _m(Color(0.76, 0.62, 1.0), 0.4, 0.0, 0.15)
	_ball(h, Vector3.ZERO, 0.55, body, Vector3(1, 1, 0.6), 12, 7)
	var wob := [0.0, 8.0, -6.0, 5.0, -9.0]
	for i in 5:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / 5.0 + deg_to_rad(wob[i])
		h.add_child(arm)
		_tube(arm, Vector3(0, 0.72, 0), 0.34, 0.62, body, Vector3.ZERO, 0.13, 6).scale = Vector3(1, 1, 0.6)
		_ball(arm, Vector3(0, 1.02, 0), 0.14, body, Vector3(1, 1, 0.6), 8, 4)
	var fz := 0.32
	var ink := _m(INK, 0.6, 0.0, 0.0, false)
	for s in [-1.0, 1.0]:
		var e := _eye(h, Vector3(s * 0.17, 0.1, fz), 0.13, Vector2(s * -0.15, 0.15))
		for k in 3:
			var a := deg_to_rad(60.0 + k * 30.0) if s < 0.0 else deg_to_rad(120.0 - k * 30.0)
			_wedge(e, Vector3(cos(a) * 0.16, sin(a) * 0.16, 0.02), Vector3(0.04, 0.09, 0.03), ink, Vector3(0, 0, rad_to_deg(a) - 90.0))
	_dots(h, [Vector2(-0.3, -0.08), Vector2(-0.25, -0.12), Vector2(-0.33, -0.14), Vector2(0.3, -0.08), Vector2(0.25, -0.12), Vector2(0.33, -0.14)], fz - 0.01)
	_jaw = _lips(h, -0.14, fz + 0.03, 0.14, Color(1.0, 0.5, 0.65), false)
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
# enorme lippen met voortanden, elfenoren en grote ringoorbellen. Zwarte admiraalsjas.
func _vorn() -> void:
	_torso({jacket = Color(0.09, 0.09, 0.11), trim = Color(0.6, 0.08, 0.08), shirt = Color(0.25, 0.05, 0.06),
		glove = Color(0.06, 0.06, 0.07), w = 0.9, skin = Color(0.74, 0.3, 0.24)})
	var b := _body
	var gold := _m(Color(1.0, 0.75, 0.3), 0.25, 0.9, 0.2)
	var steel := _m(Color(0.35, 0.36, 0.4), 0.3, 0.8)
	for s in [-1.0, 1.0]:
		_dome(b, Vector3(s * 0.85, -0.85, 0), 0.4, steel, Vector3(1.1, 0.8, 1.0), Vector3(0, 0, s * -15))
	for i in 3:
		_box(b, Vector3(-0.42 + i * 0.12, -1.5, 0.68), Vector3(0.08, 0.1, 0.02), _m([Color(0.8, 0.1, 0.1), Color(0.2, 0.2, 0.8), Color(0.9, 0.8, 0.2)][i]))
		_ball(b, Vector3(-0.42 + i * 0.12, -1.6, 0.69), 0.045, gold, Vector3(1, 1, 0.4), 6, 3)
	var h := _head
	h.position = Vector3(0, 0.0, 0)
	var skin := _m(Color(0.74, 0.3, 0.24), 0.55)
	var horn := _m(Color(0.1, 0.08, 0.1), 0.4)
	var ink := _m(INK, 0.6, 0.0, 0.0, false)
	_tube(h, Vector3(0, -0.1, 0), 0.62, 1.0, skin, Vector3.ZERO, 0.5, 8).scale = Vector3(1, 1, 0.82)
	_dome(h, Vector3(0, 0.4, 0), 0.5, skin, Vector3(1, 0.75, 0.82))
	var fz := 0.48
	for s in [-1.0, 1.0]:
		_tube(h, Vector3(s * 0.52, 0.62, 0), 0.12, 0.32, horn, Vector3(0, 0, s * -55), 0.07, 6)
		_tube(h, Vector3(s * 0.66, 0.84, 0), 0.075, 0.3, horn, Vector3(0, 0, s * -10), 0.0, 6)
		_brow(h, Vector3(s * 0.22, 0.33, fz), 0.26, s * -6, 0.45)
		_eye(h, Vector3(s * 0.2, 0.15, fz + 0.01), 0.1, Vector2(s * -0.3, -0.3), 0.45)
		_box(h, Vector3(s * 0.2, 0.03, fz + 0.02), Vector3(0.14, 0.018, 0.02), ink, Vector3(0, 0, s * 8))
		_box(h, Vector3(s * 0.3, -0.13, fz - 0.01), Vector3(0.025, 0.24, 0.03), ink, Vector3(0, 0, s * 25))
		_elf_ear(h, Vector3(s * 0.56, 0.05, 0), s, 0.4, skin, Color(0.5, 0.15, 0.12))
		_hoop(h, Vector3(s * 0.62, -0.32, 0.06), 0.13)
	# krulletje bovenop
	_ring(h, Vector3(0.0, 0.82, 0.05), 0.07, 0.022, horn, Vector3(90, 0, 0))
	_tube(h, Vector3(0.0, 0.74, 0.05), 0.02, 0.08, horn)
	_nose(h, 0.3, -0.08, fz - 0.03, 0.12, skin, 0.1)
	_jaw = _lips(h, -0.3, fz + 0.04, 0.42, Color(0.5, 0.12, 0.14))
	_wedge(h, Vector3(0, -0.58, fz - 0.03), Vector3(0.08, 0.06, 0.03), ink, Vector3(0, 0, 180))
