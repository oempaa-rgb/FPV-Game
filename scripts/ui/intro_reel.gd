class_name IntroReel
extends Control
## FINAL FREQUENCY (produced by Locust FPV): intro-film bij het opstarten (± 45 s, overslaan met elke toets/knop). Een trailer in de stijl
## van de game zelf: pixel-look, neon-gloed, Pixelify-letters en 8-bit geluid. Uit te zetten in Instellingen.
##
##  0  Kikvorsperspectief: een mier wandelt rustig door het gras... tot er een raket inslaat.
##  1  Achtervolging in twee takes: de drone schiet zich door de zwerm en bestookt de koning met raketten.
##  2  Eén race-take in Living Room Run: soepele camera op de vrije vlieglijn, alleen door de hoepels.
##  3  Dogfight in de ruimte: front flip midden door een formatie jagers, de schokgolf blaast ze op.
##  4  Barrel roll, XP opzuigen, schild, logo en tot slot het startscherm.

signal finished

const PIXEL_SHADER := preload("res://shaders/pixel_post.gdshader")
const FPV_COL := Color("ff7a3d")
const SB_COL := Color("ff4fd8")
const SHOTS := [8.0, 10.0, 9.0, 8.0, 9.6]

var t := 0.0
var shot := -1
var st := 0.0  # tijd binnen de shot
var _done := false
var _fired := {}  # gebeurtenissen die al gebeurd zijn (per shot)

var vc: SubViewportContainer
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var ov: Overlay
var rng := RandomNumberGenerator.new()

var fx: Array = []  # {n, age, life, kind, v, ...}
var shake := 0.0
var _cam_xf := Transform3D()
var _cam_init := false

# Shot-objecten
var level: Level
var drone: Node3D
var ant: SwarmEnemy
var bugs: Array = []  # {e, kind, pos, die, how, done}
var racers: Array = []  # {n, lag, curve}
var hoops: Array = []
var ship: Node3D
var _ship_parts: Array = []
var bust: SBBust
var music: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.seed = 7
	vc = SubViewportContainer.new()
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vc.stretch = true
	vc.stretch_shrink = 3
	vc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = PIXEL_SHADER
	mat.set_shader_parameter("pixel_size", 3.0)
	mat.set_shader_parameter("dither_strength", 0.55)
	mat.set_shader_parameter("color_levels", 20.0)
	mat.set_shader_parameter("vignette", 0.5)
	vc.material = mat
	add_child(vc)
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 1024
	vc.add_child(vp)
	ov = Overlay.new()
	ov.reel = self
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ov)
	music = AudioStreamPlayer.new()
	music.stream = load("res://assets/music/train_overdrive.ogg")
	music.bus = "Music"
	add_child(music)
	_start_shot(0)


## Voor tests: meteen naar shot i, op tijd `at` (snel vooruitspoelen zonder te tekenen).
func seek(i: int, at: float) -> void:
	for k in i:
		t += SHOTS[k]
	_start_shot(i)
	var n := int(at * 30.0)
	for k in n:
		_process(1.0 / 30.0)


func _input(e: InputEvent) -> void:
	if _done:
		return
	var press: bool = (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed) \
		or (e is InputEventMouseButton and e.pressed)
	if press and t > 0.4:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(music, "volume_db", -40.0, 0.35)
	tw.tween_callback(func() -> void:
		finished.emit()
		queue_free())


func _process(dt: float) -> void:
	# De menumuziek mag niet onder de intro door spelen
	var snd := get_node_or_null("/root/Sound")
	if snd != null and snd.get("music_player") != null and (snd.music_player as AudioStreamPlayer).playing:
		(snd.music_player as AudioStreamPlayer).stop()
	dt = minf(dt, 0.05)
	# Overslaan met je zender: roll-stick ver naar links of rechts
	if t > 1.0 and absf(float(Calibration.get_sticks(dt).get("roll", 0.0))) > 0.8:
		_finish()
		return
	t += dt
	st += dt
	if st >= SHOTS[shot]:
		if shot + 1 >= SHOTS.size():
			_finish()
			return
		_start_shot(shot + 1)
	match shot:
		0: _ant_shot(dt)
		1: _chase_shot(dt)
		2: _race_shot(dt)
		3: _space_shot(dt)
		4: _logo_shot(dt)
	_update_fx(dt)
	# Schudden: na het plaatsen van de camera een kleine willekeurige verschuiving
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 2.2)
		var k := shake * shake
		cam.global_transform = cam.global_transform.translated_local(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * k * 0.35)
		cam.rotate_object_local(Vector3.FORWARD, rng.randf_range(-1, 1) * k * 0.05)
	ov.queue_redraw()


## Eén keer per shot iets laten gebeuren zodra de tijd voorbij `at` is.
func once(key: String, at: float) -> bool:
	if st >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false


func _start_shot(i: int) -> void:
	GameState.diagnostic_trace("intro: shot %d building" % i)
	shot = i
	st = 0.0
	_fired = {}
	_cam_init = false
	_cut = ""
	match i:
		0:
			_build_world()
			_build_swarm()
			_build_ant()
		1:
			_build_chase()
		2:
			_build_world()
			_build_race()
		3:
			_build_world()
			_build_space2()
		4:
			_build_world()
			_build_finale()
	GameState.diagnostic_trace("intro: shot %d ready" % i)


func _build_world() -> void:
	if world != null:
		world.queue_free()
	for f: Dictionary in fx:
		if is_instance_valid(f.n):
			f.n.queue_free()
	fx.clear()
	bugs.clear()
	_bomb = null
	racers.clear()
	hoops.clear()
	_ship_parts.clear()
	drone = null
	world = Node3D.new()
	vp.add_child(world)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.03
	cam.far = 3000.0
	world.add_child(cam)
	cam.current = true


func _env(kind: String) -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.6
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	match kind:
		"day":
			sm.sky_top_color = Color(0.22, 0.38, 0.72)
			sm.sky_horizon_color = Color(0.8, 0.78, 0.7)
			sm.ground_horizon_color = sm.sky_horizon_color
			sm.ground_bottom_color = Color(0.2, 0.22, 0.2)
			sm.sun_angle_max = 30.0
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.7
			env.ambient_light_energy = 0.9
			env.glow_hdr_threshold = 1.2
			env.fog_light_color = sm.sky_horizon_color
			env.fog_light_energy = 0.8
			env.fog_density = 0.0045
			sun.rotation_degrees = Vector3(-32.0, 150.0, 0.0)
			sun.light_color = Color(1.0, 0.86, 0.68)
			sun.light_energy = 1.8
			sun.directional_shadow_max_distance = 60.0
			env.ssao_enabled = GameState.forward_plus_effects_allowed()
			env.ssao_radius = 0.6
		"night":
			sm.sky_top_color = Color(0.02, 0.02, 0.07)
			sm.sky_horizon_color = Color(0.25, 0.08, 0.3)
			sm.ground_horizon_color = sm.sky_horizon_color
			sm.ground_bottom_color = Color(0.0, 0.0, 0.01)
			sm.sun_angle_max = 0.0
			sm.sky_energy_multiplier = 0.7
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.25, 0.22, 0.45)
			env.ambient_light_energy = 0.9
			env.tonemap_exposure = 1.2
			env.glow_hdr_threshold = 0.8
			env.glow_intensity = 1.2
			env.fog_light_color = Color(0.2, 0.06, 0.22)
			env.fog_light_energy = 1.0
			env.fog_density = 0.012
			env.ssr_enabled = GameState.forward_plus_effects_allowed()
			env.ssr_max_steps = 48
			sun.rotation_degrees = Vector3(-50.0, 25.0, 0.0)
			sun.light_color = Color(0.55, 0.6, 1.0)
			sun.light_energy = 0.25
			sun.shadow_enabled = false
		"space":
			var ssm := ShaderMaterial.new()
			ssm.shader = load("res://shaders/space_sky.gdshader")
			sky.sky_material = ssm
			env.fog_enabled = false
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.45, 0.52, 0.7)
			env.ambient_light_energy = 0.75
			env.tonemap_exposure = 1.1
			env.glow_hdr_threshold = 0.9
			sun.rotation_degrees = Vector3(-35.0, 140.0, 0.0)
			sun.light_color = Color(1.0, 0.97, 0.92)
			sun.light_energy = 1.7
			sun.directional_shadow_max_distance = 400.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	world.add_child(sun)


# ------------------------------------------------------------------ hulpjes

static func _glow_mat(c: Color, e: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _solid(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _mesh(m: Mesh, mat: Material, p: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else world).add_child(mi)
	mi.position = p
	return mi


func _sphere(r: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	return sm


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _drone(ids: Variant, sc: float) -> Node3D:
	var root := Node3D.new()
	var m := DroneModel.build(ids if ids is DroneBuild else DroneBuild.from_ids(ids))
	m.scale = Vector3.ONE * sc
	root.add_child(m)
	root.set_meta("props", m.get_meta("props", []))
	world.add_child(root)
	return root


func _spin_props(n: Node3D, dt: float) -> void:
	for p: Node3D in n.get_meta("props", []):
		if is_instance_valid(p):
			p.rotate_y(dt * 70.0)


## Drone in de vliegrichting zetten, met kanteling in de bocht.
func _orient(n: Node3D, pos: Vector3, vel: Vector3, acc: Vector3, dt: float) -> void:
	n.global_position = pos
	if vel.length() < 0.01:
		return
	var fwd := vel.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var bank := clampf(acc.dot(right) * 0.06, -1.0, 1.0)
	var pitch := clampf(vel.length() * 0.012, 0.0, 0.5)
	var b := Basis.looking_at(fwd, Vector3.UP)
	b = b * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.FORWARD, -bank)
	n.global_basis = n.global_basis.orthonormalized().slerp(b.orthonormalized(), 1.0 - exp(-dt * 10.0)) if n.has_meta("o") else b
	n.set_meta("o", true)


## Camera zacht laten volgen (van positie naar positie, kijkend naar een punt).
func _cam_follow(pos: Vector3, look: Vector3, dt: float, k := 6.0, roll := 0.0) -> void:
	var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	if roll != 0.0:
		xf.basis = xf.basis * Basis(Vector3.FORWARD, roll)
	if not _cam_init:
		_cam_xf = xf
		_cam_init = true
	else:
		var a := 1.0 - exp(-dt * k)
		_cam_xf = Transform3D(_cam_xf.basis.slerp(xf.basis, a).orthonormalized(), _cam_xf.origin.lerp(xf.origin, a))
	cam.global_transform = _cam_xf


var _cut := ""
var _anchor := Vector3.ZERO


## Toeschouwer-camera met harde jump cuts: cuts = [[vanaf st, modus], ...]. R = afstandsschaal.
## Standpunten: zij, voor (drone komt op je af), vaste toeschouwer (camera staat stil en draait
## mee), hoog, boven, orbit, laag en achter. Bij elke cut een klein schokje.
func _spectate(p: Vector3, fwd: Vector3, R: float, cuts: Array, boxes: Array = []) -> String:
	var mode := ""
	var idx := -1
	for i in cuts.size():
		if st >= float(cuts[i][0]):
			mode = cuts[i][1]
			idx = i
	if idx < 0:
		return ""
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	if right.length() < 0.1:
		right = Vector3.RIGHT
	var sd := 1.0 if idx % 2 == 0 else -1.0
	var key := "%s@%.2f" % [mode, float(cuts[idx][0])]
	if key != _cut:
		_cut = key
		shake = maxf(shake, 0.12)
		match mode:
			"stand":
				_anchor = p + fwd * R * 3.2 + right * R * 1.3 * sd + Vector3.UP * R * -0.15
			"stand_hi":
				_anchor = p + fwd * R * 2.4 + right * R * 1.0 * sd + Vector3.UP * R * 1.5
	var cp := p
	var look := p
	var fov := 72.0
	match mode:
		"side":
			cp = p + right * R * sd + Vector3.UP * R * 0.25 - fwd * R * 0.15
			look = p + fwd * R * 0.5
			fov = 68.0
		"front":
			cp = p + fwd * R * 1.4 + right * R * 0.4 * sd + Vector3.UP * R * 0.15
			fov = 74.0
		"top":
			cp = p + Vector3.UP * R * 1.7 + fwd * R * 0.2
			look = p + fwd * R * 0.9
			fov = 70.0
		"orbit":
			var a := st * 2.8
			cp = p + (right * cos(a) + fwd * sin(a)) * R * 1.1 + Vector3.UP * R * 0.3
			fov = 78.0
		"low":
			cp = p - fwd * R * 0.5 + right * R * 0.45 * sd - Vector3.UP * R * 0.4
			look = p + fwd * R * 2.0
			fov = 84.0
		"stand", "stand_hi":
			cp = _anchor
			fov = 52.0
		_:
			cp = p - fwd * R + Vector3.UP * R * 0.3
			look = p + fwd * R * 2.0
			fov = 74.0
	if not boxes.is_empty():
		cp = _clear_pt(cp, boxes, 0.12)
	if cp.distance_to(look) < 0.01:
		look = cp + fwd
	_cam_set(cp, look)
	cam.fov = fov
	return mode


func _cam_set(pos: Vector3, look: Vector3, roll := 0.0) -> void:
	_cam_init = false
	var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	if roll != 0.0:
		xf.basis = xf.basis * Basis(Vector3.FORWARD, roll)
	cam.global_transform = xf


func sfx(n: String, pitch := 1.0, db := 0.0) -> void:
	# Via het pad: zo werkt het ook als de intro los gestart wordt
	var snd := get_node_or_null("/root/Sound")
	if snd != null:
		snd.call("play", n, pitch, db)


# ------------------------------------------------------------------ effecten

func explosion(p: Vector3, size: float, big := false) -> void:
	sfx("boom_big" if big else "boom", rng.randf_range(0.85, 1.1), 2.0 if big else 0.0)
	var core := _mesh(_sphere(1.0), _glow_mat(Color(1.0, 0.95, 0.7), 6.0), p)
	fx.append({n = core, age = 0.0, life = 0.22, kind = "grow", s0 = size * 0.2, s1 = size * 0.6})
	var ball := _mesh(_sphere(1.0), _glow_mat(Color(1.0, 0.5, 0.12), 4.0), p)
	fx.append({n = ball, age = 0.0, life = 0.5, kind = "grow", s0 = size * 0.3, s1 = size * 1.0})
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring.material_override = _glow_mat(Color(1.0, 0.8, 0.4), 4.0)
	world.add_child(ring)
	ring.position = p
	ring.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	fx.append({n = ring, age = 0.0, life = 0.35, kind = "grow", s0 = size * 0.3, s1 = size * 2.2})
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 8.0
	light.omni_range = size * 8.0
	world.add_child(light)
	light.position = p + Vector3(0, size * 0.5, 0)
	fx.append({n = light, age = 0.0, life = 0.45, kind = "light", e = 8.0})
	var cols := [Color(1.0, 0.6, 0.15), Color(1.0, 0.85, 0.3), Color(0.25, 0.2, 0.17)]
	for k in (22 if big else 12):
		var c: Color = cols[k % 3]
		var d := _mesh(_box(Vector3.ONE * size * rng.randf_range(0.04, 0.1)), _glow_mat(c, 3.0 if k % 3 != 2 else 0.0) if k % 3 != 2 else _solid(c), p)
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.4, 1.6), rng.randf_range(-1, 1)) * size * rng.randf_range(3.0, 7.0)
		fx.append({n = d, age = 0.0, life = rng.randf_range(0.6, 1.2), kind = "debris", v = v, g = size * 9.0,
			w = Vector3(rng.randf_range(-9, 9), rng.randf_range(-9, 9), rng.randf_range(-9, 9))})
	for k in (5 if big else 2):
		var sm := _mesh(_sphere(1.0), _smoke_mat(), p + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * size * 0.5)
		fx.append({n = sm, age = -0.2, life = rng.randf_range(1.0, 1.8), kind = "smoke", s0 = size * 0.25, s1 = size * rng.randf_range(0.6, 1.0),
			v = Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)) * size * 0.6})


func _smoke_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.09, 0.09, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Laserschot van a naar b (dun gloeiend staafje dat er snel heen schiet).
func laser(a: Vector3, b: Vector3, c: Color, speed := 90.0, w := 0.06) -> void:
	var n := Node3D.new()
	world.add_child(n)
	var mi := _mesh(_box(Vector3(w, w, 1.6)), _glow_mat(c, 5.0), Vector3.ZERO, n)
	mi.position = Vector3.ZERO
	n.global_position = a
	if a.distance_to(b) > 0.01:
		n.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	fx.append({n = n, age = 0.0, life = a.distance_to(b) / speed, kind = "move", a = a, b = b})


## Raket met rookspoor; ontploft bij aankomst.
func rocket(a: Vector3, b: Vector3, dur: float, boom := 1.0, big := false) -> void:
	var n := Node3D.new()
	world.add_child(n)
	var body := CylinderMesh.new()
	body.top_radius = 0.05
	body.bottom_radius = 0.05
	body.height = 0.5
	var mi := _mesh(body, _solid(Color(0.85, 0.85, 0.9), 0.4, 0.5), Vector3.ZERO, n)
	mi.rotation_degrees.x = 90
	var fl := _mesh(_sphere(0.12), _glow_mat(Color(1.0, 0.6, 0.2), 6.0), Vector3(0, 0, 0.3), n)
	fl.scale = Vector3(1, 1, 2.2)
	n.global_position = a
	n.scale = Vector3.ONE * boom
	n.look_at(b, Vector3.UP)
	fx.append({n = n, age = 0.0, life = dur, kind = "rocket", a = a, b = b, boom = boom, big = big, puff = 0.0,
		arc = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.0), 0) * a.distance_to(b) * 0.08})
	sfx("launch", 1.3, -4.0)


func _update_fx(dt: float) -> void:
	var keep: Array = []
	for f: Dictionary in fx:
		f.age += dt
		var n: Node3D = f.n
		if not is_instance_valid(n):
			continue
		var u: float = clampf(f.age / f.life, 0.0, 1.0)
		if f.age < 0.0:
			n.visible = false
			keep.append(f)
			continue
		n.visible = true
		match String(f.kind):
			"grow":
				n.scale = Vector3.ONE * lerpf(f.s0, f.s1, 1.0 - pow(1.0 - u, 3.0))
				_alpha(n, 1.0 - u * u)
			"light":
				(n as OmniLight3D).light_energy = float(f.e) * (1.0 - u)
			"debris":
				f.v = (f.v as Vector3) + Vector3.DOWN * float(f.g) * dt
				n.position += (f.v as Vector3) * dt
				n.rotation += (f.w as Vector3) * dt
				n.scale = Vector3.ONE * (1.0 - u * 0.7)
			"smoke":
				n.position += (f.v as Vector3) * dt
				n.scale = Vector3.ONE * lerpf(f.s0, f.s1, sqrt(u))
				_alpha(n, 0.4 * (1.0 - u))
			"fade":
				_alpha(n, float(f.get("a0", 1.0)) * (1.0 - u))
				if f.has("s1"):
					n.scale = Vector3.ONE * lerpf(f.s0, f.s1, u)
			"move":
				n.global_position = (f.a as Vector3).lerp(f.b, u)
			"rocket":
				var a: Vector3 = f.a
				var b: Vector3 = f.b
				var e := u * u * (0.6 + 0.4 * u) / 1.0
				var p := a.lerp(b, e) + (f.arc as Vector3) * sin(e * PI)
				var prev := n.global_position
				n.global_position = p
				if p.distance_to(prev) > 0.001:
					n.look_at(p + (p - prev), Vector3.UP)
				f.puff -= dt
				if f.puff <= 0.0:
					f.puff = 0.016
					var sz: float = f.boom
					var sm := _mesh(_sphere(0.12 * sz), _smoke_mat(), p)
					fx.append({n = sm, age = 0.0, life = 0.9, kind = "fade", a0 = 0.55, s0 = 1.0, s1 = 3.0})
					var gl := _mesh(_sphere(0.1 * sz), _glow_mat(Color(1.0, 0.7, 0.3), 4.0), p)
					fx.append({n = gl, age = 0.0, life = 0.15, kind = "fade", s0 = 1.0, s1 = 0.3})
				if u >= 1.0:
					explosion(b, float(f.boom) * 1.2, bool(f.big))
					shake = maxf(shake, 0.6 if f.big else 0.35)
		if f.age >= f.life:
			n.queue_free()
		else:
			keep.append(f)
	fx = keep


func _alpha(n: Node, a: float) -> void:
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		if m != null:
			m.albedo_color.a = a
			if m.emission_enabled:
				m.emission_energy_multiplier = maxf(0.0, m.emission_energy_multiplier * 0.0 + 4.0 * a)
	for c in n.get_children():
		_alpha(c, a)


# ------------------------------------------------------------------ shot 0+1: de zwerm

func _build_swarm() -> void:
	_env("day")
	level = Level.new()
	world.add_child(level)
	level.build({map = "swarm", scale = 1.0, seed = 31, theme = "park", indoor = false})
	# Het startplatform van de survival hoort hier niet
	for c in level.get_children():
		if c is MeshInstance3D and ((c as MeshInstance3D).mesh is CylinderMesh or (c as MeshInstance3D).mesh is TorusMesh):
			c.visible = false


func _swarm_update(p: Vector3) -> void:
	var m := level.bando as SwarmMap
	m.update(p)
	var n := 0
	while not m._queue.is_empty() and n < 2:
		m._build_chunk(m._queue.pop_front())
		n += 1


func _bug(kind: String, pos: Vector3, yaw: float) -> SwarmEnemy:
	var e := SwarmEnemy.new()
	e.setup(kind, 1.0, 1.0, 1.0, 1.0)
	world.add_child(e)
	e.position = pos
	e._yaw = yaw
	e.transform.basis = Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3.ONE * e.size * e.s)
	return e


func _bug_anim(e: SwarmEnemy, dt: float, speed_frac: float) -> void:
	e.anim += dt
	e.vel = Vector3(-sin(e._yaw), 0, -cos(e._yaw)) * e.speed * speed_frac
	e._animate(dt)


func _build_ant() -> void:
	ant = _bug("ant", Vector3(-2.4, 0, -2.2), -PI * 0.5)
	# Een paar andere mieren ver weg, op de achtergrond
	for k in 3:
		var e := _bug("ant", Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-14, -9)), rng.randf_range(0, TAU))
		bugs.append({e = e, kind = "ant", spd = rng.randf_range(0.15, 0.3), die = 99.0, done = false})
	drone = _drone({frame = "frame_75", motors = "mot_1002", props = "prop_40_3b", battery = "bat_2s_300", camera = "cam_micro"}, 3.0)
	drone.position = Vector3(1.5, 9.0, -60.0)
	_swarm_update(Vector3.ZERO)
	_swarm_update(Vector3(0, 0, -40))


func _ant_shot(dt: float) -> void:
	# Kikvorsperspectief: camera vlak boven de grond, licht omhoog kijkend. Staat stil.
	var base := Vector3(0.0, 0.12, 0.6)
	_cam_set(base, Vector3(-0.4, 0.55, -6.0))
	cam.fov = 58.0
	# De mier wandelt rustig van links naar het midden, blijft staan en snuffelt
	if is_instance_valid(ant):
		var walking := st < 3.6
		if walking:
			ant.position += Vector3(-sin(ant._yaw), 0, -cos(ant._yaw)) * 0.55 * dt
		else:
			ant._yaw = lerp_angle(ant._yaw, PI * 0.85, 1.0 - exp(-dt * 3.0))
		ant.anim += dt
		ant.vel = Vector3(-sin(ant._yaw), 0, -cos(ant._yaw)) * ant.speed * (0.6 if walking else 0.0)
		ant._animate(dt)
		ant.transform.basis = Basis.from_euler(Vector3(0, ant._yaw, 0)) * Basis.from_scale(Vector3.ONE * ant.size * ant.s)
	for b: Dictionary in bugs:
		if is_instance_valid(b.e):
			var e: SwarmEnemy = b.e
			e.position += Vector3(-sin(e._yaw), 0, -cos(e._yaw)) * float(b.spd) * dt
			_bug_anim(e, dt, 0.5)
			e.transform.basis = Basis.from_euler(Vector3(0, e._yaw, 0)) * Basis.from_scale(Vector3.ONE * e.size * e.s)
	if once("rustle", 0.3):
		sfx("rustle", 0.8, -6.0)
	# De drone komt ver weg aanvliegen en blijft even hangen
	var dp := Vector3(1.5, 9.0, -60.0).lerp(Vector3(0.6, 3.2, -24.0), smoothstep(3.0, 4.6, st))
	dp.y += sin(st * 2.0) * 0.15
	if st > 5.4:
		# ...en raast daarna rakelings over de camera heen
		var u := clampf((st - 5.4) / 1.1, 0.0, 1.0)
		dp = Vector3(0.6, 3.2, -24.0).lerp(Vector3(0.0, 0.9, 6.0), u * u)
	var prev := drone.global_position
	_orient(drone, dp, (dp - prev) / maxf(dt, 0.001) + Vector3(0, 0, -0.5), Vector3.ZERO, dt)
	_spin_props(drone, dt)
	if once("arm", 4.2):
		sfx("arm", 1.0, -6.0)
	if once("fire", 4.6) and is_instance_valid(ant):
		rocket(drone.global_position + Vector3(0, -0.2, 0.4), ant.position + Vector3(0, 0.25, 0), 0.6, 0.6, false)
	if once("hit", 5.2) and is_instance_valid(ant):
		_gib(ant)
		ant.queue_free()
		music.play(0.0)
		shake = 1.0
	if once("whoosh", 5.9):
		sfx("gap", 0.8, 2.0)
	_swarm_update(Vector3.ZERO)


## Insect uit elkaar: pootjes en lijf vliegen weg als brokstukken.
func _gib(e: SwarmEnemy) -> void:
	for c in e.get_children():
		if c is MeshInstance3D:
			var piece := MeshInstance3D.new()
			piece.mesh = (c as MeshInstance3D).mesh
			world.add_child(piece)
			piece.global_transform = (c as MeshInstance3D).global_transform
			var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(1.0, 2.2), rng.randf_range(-1, 1)) * 3.0
			fx.append({n = piece, age = 0.0, life = 1.4, kind = "debris", v = v, g = 9.0,
				w = Vector3(rng.randf_range(-12, 12), rng.randf_range(-12, 12), rng.randf_range(-12, 12))})


# Pad van de drone in shot 1: slingert laag over het gras naar -Z.
func _chase_pos(u: float) -> Vector3:
	return Vector3(sin(u * 0.55) * 5.0 + sin(u * 1.7) * 1.2, 2.0 + sin(u * 1.1) * 0.5 + smoothstep(7.5, 9.0, u) * 2.5, -u * 10.0 - 6.0)


func _build_chase() -> void:
	ant = null
	(drone.get_child(0) as Node3D).scale *= 1.6
	for b: Dictionary in bugs:
		if is_instance_valid(b.e):
			b.e.queue_free()
	bugs.clear()
	# Doelen langs de route: [soort, tijd van de treffer, zijwaarts, hoogte, wapen]
	var plan := [
		["ant", 1.0, -2.5, 0.0, "laser"], ["ant", 1.35, 2.0, 0.0, "laser"], ["wasp", 1.9, 1.0, 3.0, "laser"],
		["spitter", 2.6, -3.0, 0.0, "rocket"], ["ant", 3.1, 3.0, 0.0, "laser"], ["ant", 3.3, 1.0, 0.0, "laser"],
		["wasp", 3.9, -1.5, 3.5, "laser"], ["wasp", 4.2, 1.5, 3.8, "laser"], ["spitter", 4.9, 2.5, 0.0, "rocket"],
		["ant", 5.4, -2.0, 0.0, "laser"], ["ant", 5.6, -0.5, 0.0, "laser"], ["ant", 5.8, 1.0, 0.0, "laser"],
		["titan", 8.2, 0.0, 0.0, "barrage"],
	]
	for row: Array in plan:
		var hit_t: float = row[1]
		var lead := 1.1 if row[4] == "laser" else 1.6
		if row[0] == "titan":
			lead = 0.0
		var dp := _chase_pos(hit_t + lead)
		var pos := Vector3(dp.x + float(row[2]), float(row[3]), dp.z - (6.0 if row[0] != "titan" else 26.0))
		if row[0] == "titan":
			pos = Vector3(_chase_pos(9.0).x, 0, -100.0)
		var e := _bug(row[0], pos, PI + rng.randf_range(-0.5, 0.5))
		bugs.append({e = e, kind = row[0], die = hit_t, how = row[4], done = false, fired = false, spd = 0.6})


func _chase_shot(dt: float) -> void:
	var u := st
	var p := _chase_pos(u)
	var v := (_chase_pos(u + 0.05) - _chase_pos(u - 0.05)) / 0.1
	var acc := (_chase_pos(u + 0.1) - 2.0 * p + _chase_pos(u - 0.1)) / 0.01
	if st > 8.6:
		# Na de baas: steil omhoog de lucht in, naar de volgende scène
		var k := smoothstep(8.6, 10.0, st)
		p.y += k * k * 14.0
		v = v.lerp(Vector3(0, 16, -5), k)
	_orient(drone, p, v, acc, dt)
	_spin_props(drone, dt)
	var fwd := Vector3(v.x, 0, v.z).normalized()
	var cpos := p - fwd * 1.1 + Vector3(0, 0.38, 0)
	var look := p + fwd * 3.0 + Vector3(0, 0.05, 0)
	if st > 8.6:
		var k := smoothstep(8.6, 10.0, st)
		cpos = cpos.lerp(p + Vector3(0.5, -2.2, 1.4), k)
		look = look.lerp(p + Vector3(0, 8, -2), k)
	if st < 5.2:
		# Take 1: soepel achter de drone aan
		_cam_follow(cpos, look, dt, 14.0, -acc.x * 0.008)
		cam.fov = 70.0
	elif st < 8.6:
		# Take 2: één harde cut naar opzij en iets vóór de drone, met de koning in beeld
		if once("cut2", 5.2):
			_cam_init = false
		var king := Vector3(_chase_pos(9.0).x, 1.5, -100.0)
		var right := fwd.cross(Vector3.UP).normalized()
		_cam_follow(p + right * 2.0 + Vector3(0, 0.45, 0) - fwd * 1.1, p + (king - p).normalized() * 4.0, dt, 14.0)
		cam.fov = 64.0
	else:
		_cam_follow(cpos, look, dt, 9.0, -acc.x * 0.01)
		cam.fov = 70.0 + smoothstep(8.6, 10.0, st) * 25.0
	_swarm_update(p)
	# Doelen
	for b: Dictionary in bugs:
		if b.done or not is_instance_valid(b.e):
			continue
		var e: SwarmEnemy = b.e
		var to := p - e.position
		if b.kind == "wasp":
			e.position.y = float(e.position.y) + sin(t * 3.0 + e.seed_f) * 0.01
			e._yaw = atan2(-to.x, -to.z)
			e.anim += dt
			e._animate(dt)
			e.transform.basis = Basis.from_euler(Vector3(0, e._yaw, 0)) * Basis.from_scale(Vector3.ONE * e.size * e.s)
		else:
			e._yaw = lerp_angle(e._yaw, atan2(-to.x, -to.z), 1.0 - exp(-dt * 2.0))
			var spd := 2.5 if b.kind == "ant" else (0.8 if b.kind == "spitter" else 0.0)
			e.position += Vector3(-sin(e._yaw), 0, -cos(e._yaw)) * spd * dt
			_bug_anim(e, dt, 0.8 if b.kind != "titan" else 0.0)
			if b.kind == "titan":
				e.anim += dt
				e.vel = Vector3(0, 0, 1) * e.speed * 0.6
				e._animate(dt)
			e.transform.basis = Basis.from_euler(Vector3(0, e._yaw, 0)) * Basis.from_scale(Vector3.ONE * e.size * e.s)
		var tgt := e.position + Vector3(0, 0.3 * e.size, 0)
		var gun := drone.global_position + Vector3(0, -0.1, 0)
		match String(b.how):
			"laser":
				if not b.fired and st >= float(b.die) - 0.12:
					b.fired = true
					laser(gun, tgt, Color(0.4, 1.0, 0.9), 70.0)
					laser(gun + Vector3(0.2, 0, 0), tgt + Vector3(0.1, 0.1, 0), Color(0.4, 1.0, 0.9), 70.0)
					sfx("shoot", rng.randf_range(0.9, 1.2), -4.0)
			"rocket":
				if not b.fired and st >= float(b.die) - 0.5:
					b.fired = true
					rocket(gun, tgt, 0.5, 1.4)
			"barrage":
				var k0 := float(b.die) - 1.5
				for i in 8:
					if once("bar%d" % i, k0 + i * 0.1):
						var off := Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(0.5, 3.0), rng.randf_range(-1, 1))
						rocket(gun, tgt + off, 1.2 + i * 0.02, 1.4, i == 7)
				if once("boss", 6.0):
					sfx("boss", 1.0, -2.0)
		if b.how != "barrage" and b.how != "rocket" and st >= float(b.die):
			b.done = true
			explosion(tgt, 0.6 * e.size)
			_gib(e)
			e.queue_free()
		elif b.how == "rocket" and st >= float(b.die):
			b.done = true
			_gib(e)
			e.queue_free()
		elif b.how == "barrage" and st >= float(b.die) + 0.35:
			b.done = true
			explosion(tgt + Vector3(0, 1.5, 0), 3.5, true)
			explosion(tgt + Vector3(2, 0.5, 1), 2.5, true)
			_gib(e)
			e.queue_free()
			shake = 1.2
	# Losse vuurstoten naar voren, voor het tempo
	if st < 8.0 and fmod(st, 0.22) < dt:
		var g := drone.global_position
		laser(g, g + v.normalized() * 30.0 + Vector3(rng.randf_range(-2, 2), -1.5, 0), Color(0.4, 1.0, 0.9), 80.0, 0.04)
	if once("dive", 8.7):
		sfx("launch", 0.8, 2.0)


# ------------------------------------------------------------------ shot 2: straatrace

## Race in het eerste racelevel (Living Room Run): drie whoops door neon-hoepels.
func _build_race() -> void:
	var th: Dictionary = Level.THEMES["home"]
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = th.sky_top
	sm.sky_horizon_color = th.sky_horizon
	sm.ground_horizon_color = th.sky_horizon
	sm.ground_bottom_color = Color(0.01, 0.01, 0.02)
	sm.sun_angle_max = 0.0
	sm.sky_energy_multiplier = 0.6
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.85
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (th.ambient as Color).lerp(Color(1.0, 0.72, 0.5) * 0.35, 0.22)
	env.ambient_light_energy = 1.9
	env.tonemap_exposure = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = (th.fog as Color).lerp(Color(0.12, 0.07, 0.05), 0.2)
	env.fog_density = 0.03
	env.ssr_enabled = GameState.forward_plus_effects_allowed()
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50.0, 25.0, 0.0)
	moon.light_color = Color(0.6, 0.68, 1.0)
	moon.light_energy = 0.25
	world.add_child(moon)
	level = Level.new()
	world.add_child(level)
	var def: Dictionary = LevelDefs.get_level("t1_living").duplicate()
	level.build(def)
	# Vlieglijn: midden door de gang, op ooghoogte van een whoop, met een lichte slinger.
	# Elk punt wordt uit muren en obstakels geduwd (botsingsblokken van het level).
	var boxes := _level_boxes(level)
	var curve := Curve3D.new()
	var d := 0.0
	var h := level.base_height
	while d < level._path_len - 2.0:
		var a := _path_point(d)
		var b := _path_point(minf(d + 1.0, level._path_len))
		var tan := (b - a).normalized()
		var nrm := Vector3(-tan.z, 0, tan.x)
		var cp := a + Vector3.UP * h * (0.4 + 0.05 * sin(d * 0.35)) + nrm * sin(d * 0.22) * level.base_width * 0.04
		curve.add_point(_clear_pt(cp, boxes, 0.5))
		d += 1.0
	for k in curve.point_count:
		var a := curve.get_point_position(maxi(k - 1, 0))
		var b := curve.get_point_position(mini(k + 1, curve.point_count - 1))
		curve.set_point_in(k, -(b - a) * 0.2)
		curve.set_point_out(k, (b - a) * 0.2)
	curve.bake_interval = 0.1
	# Tweede ronde: ook de gladde lijn tussen de punten mag nergens door een blok gaan
	for it in 4:
		for k in curve.point_count:
			curve.set_point_position(k, _clear_pt(curve.get_point_position(k), boxes, 0.5))
		var bl := curve.get_baked_length()
		var dd0 := 0.0
		var bad := false
		while dd0 < bl:
			var q := curve.sample_baked(dd0, true)
			if _clear_pt(q, boxes, 0.35) != q:
				bad = true
				var kk := clampi(int(round(dd0 / maxf(bl, 0.01) * (curve.point_count - 1))), 0, curve.point_count - 1)
				curve.set_point_position(kk, _clear_pt(curve.get_point_position(kk) + (_clear_pt(q, boxes, 0.6) - q), boxes, 0.5))
			dd0 += 0.25
		if not bad:
			break
	set_meta("curve", curve)
	set_meta("boxes", boxes)
	# Neon-hoepels op de lijn
	var len := curve.get_baked_length()
	var dd := 9.0
	var n := 0
	while dd < len - 4.0:
		var hp := curve.sample_baked(dd, true)
		var nx := curve.sample_baked(dd + 0.5, true)
		# Alleen een hoepel waar hij helemaal vrij hangt (niet in een muur of meubel)
		if _clear_pt(hp, boxes, 0.7) != hp:
			dd += 1.0
			continue
		var ring := Node3D.new()
		world.add_child(ring)
		ring.position = hp
		ring.look_at(nx, Vector3.UP)
		var tm := TorusMesh.new()
		tm.inner_radius = 0.55
		tm.outer_radius = 0.62
		tm.rings = 24
		var col := Color(1.0, 0.25, 0.75) if n % 2 == 0 else Color(0.25, 0.85, 1.0)
		var mi := _mesh(tm, _glow_mat(col, 3.5), Vector3.ZERO, ring)
		mi.rotation_degrees.x = 90
		var lt := OmniLight3D.new()
		lt.light_color = col
		lt.light_energy = 1.2
		lt.omni_range = 3.0
		ring.add_child(lt)
		hoops.append({n = ring, mi = mi, col = col, d = dd, hit = false})
		dd += 7.5
		n += 1
	var builds := [
		{frame = "frame_75", motors = "mot_1103", props = "prop_40_4b", battery = "bat_2s_450", camera = "cam_micro"},
		{frame = "frame_65", motors = "mot_0802", props = "prop_31_4b", battery = "bat_1s_450", camera = "cam_wide"},
		{frame = "frame_75", motors = "mot_1002", props = "prop_40_3b", battery = "bat_2s_300", camera = "cam_micro"},
	]
	var offs := [Vector3.ZERO, Vector3(0.18, 0.1, 0), Vector3(-0.16, -0.06, 0)]
	for i in 3:
		var dr := _drone(builds[i], 1.6)
		racers.append({n = dr, lag = -i * 1.3, off = offs[i], trail = 0.0, col = [Color(1.0, 0.5, 0.2), Color(0.5, 0.4, 1.0), Color(0.3, 1.0, 0.5)][i]})
	drone = racers[0].n


## Alle botsingsblokken (muren, meubels, obstakels) van het level: [transform, halve maat].
func _level_boxes(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is CollisionShape3D and n.get_parent() is StaticBody3D and (n as CollisionShape3D).shape is BoxShape3D:
			var cs := n as CollisionShape3D
			out.append([cs.global_transform, (cs.shape as BoxShape3D).size * 0.5])
	return out


## Duw een punt uit elk blok waar het (met marge r) in zit, langs de kortste weg naar buiten.
func _clear_pt(p: Vector3, boxes: Array, r: float) -> Vector3:
	for it in 3:
		var moved := false
		for bx: Array in boxes:
			var xf: Transform3D = bx[0]
			var he: Vector3 = bx[1]
			var sc := xf.basis.get_scale()
			var ob := Transform3D(xf.basis.orthonormalized(), xf.origin)
			var l := ob.affine_inverse() * p
			var ext := he * sc + Vector3.ONE * r
			if absf(l.x) >= ext.x or absf(l.y) >= ext.y or absf(l.z) >= ext.z:
				continue
			var pen := ext - l.abs()
			# Liever opzij of omlaag dan door het plafond omhoog
			if pen.x <= pen.y and pen.x <= pen.z:
				l.x = signf(l.x if l.x != 0.0 else 1.0) * ext.x
			elif pen.z <= pen.y:
				l.z = signf(l.z if l.z != 0.0 else 1.0) * ext.z
			else:
				l.y = signf(l.y if l.y != 0.0 else 1.0) * ext.y
			p = ob * l
			moved = true
		if not moved:
			break
	return p


## Punt op het middenpad van het level op afstand d.
func _path_point(d: float) -> Vector3:
	var pts: PackedVector3Array = level._path
	var pd: PackedFloat32Array = level._path_d
	for k in range(1, pts.size()):
		if pd[k] >= d:
			var u := (d - pd[k - 1]) / maxf(pd[k] - pd[k - 1], 0.001)
			return pts[k - 1].lerp(pts[k], u)
	return pts[pts.size() - 1]


func _race_shot(dt: float) -> void:
	var curve: Curve3D = get_meta("curve")
	var len := curve.get_baked_length()
	var speed := 10.5
	var lead_d := 4.0 + st * speed
	for r: Dictionary in racers:
		var d := clampf(lead_d - float(r.lag), 0.0, len - 0.5)
		var bx: Array = get_meta("boxes")
		var p := _clear_pt(curve.sample_baked(d, true) + (r.off as Vector3), bx, 0.2)
		var ahead := _clear_pt(curve.sample_baked(minf(d + 0.6, len), true) + (r.off as Vector3), bx, 0.2)
		var behind := _clear_pt(curve.sample_baked(maxf(d - 0.6, 0.0), true) + (r.off as Vector3), bx, 0.2)
		var acc := (ahead - 2.0 * p + behind) * 300.0
		_orient(r.n, p, (ahead - p) / 0.6 * speed, acc, dt)
		_spin_props(r.n, dt)
		r.trail = float(r.trail) - dt
		if r.trail <= 0.0:
			r.trail = 0.02
			var tr := _mesh(_sphere(0.03), _glow_mat(r.col, 4.0), p)
			fx.append({n = tr, age = 0.0, life = 0.4, kind = "fade", s0 = 1.0, s1 = 0.2})
	# Hoepels lichten op als de leider erdoor vliegt
	for h: Dictionary in hoops:
		if not h.hit and lead_d > float(h.d):
			h.hit = true
			sfx("checkpoint", 1.0 + hoops.find(h) * 0.04, -3.0)
			var m: StandardMaterial3D = (h.mi as MeshInstance3D).material_override
			m.albedo_color = Color(0.4, 1.0, 0.5)
			m.emission = Color(0.4, 1.0, 0.5)
			var flash := _mesh(TorusMesh.new(), _glow_mat(Color(0.6, 1.0, 0.7), 5.0), Vector3.ZERO, h.n)
			(flash.mesh as TorusMesh).inner_radius = 0.55
			(flash.mesh as TorusMesh).outer_radius = 0.62
			flash.rotation_degrees.x = 90
			fx.append({n = flash, age = 0.0, life = 0.5, kind = "fade", s0 = 1.0, s1 = 1.8})
	# Eén strakke take: de camera hangt op de vlieglijn zelf (die uit alle muren is geduwd)
	# een stukje achter de leider en volgt hem soepel.
	var boxes: Array = get_meta("boxes")
	var dd := clampf(lead_d, 0.0, len - 0.5)
	var lp: Vector3 = (racers[0].n as Node3D).global_position
	var fwd := (curve.sample_baked(minf(dd + 1.0, len), true) - curve.sample_baked(dd, true)).normalized()
	var back := 1.15 + 1.2 * (1.0 - smoothstep(0.0, 1.8, st))
	var cp := curve.sample_baked(maxf(dd - back, 0.0), true) + Vector3.UP * (0.32 + 0.5 * (1.0 - smoothstep(0.0, 1.8, st)))
	cp = _clear_pt(cp, boxes, 0.15)
	_cam_follow(cp, lp + fwd * 1.6, dt, 7.0)
	# Positie niet uitsmeren (anders snijdt de camera bochten af, door de muur): alleen de kijkrichting
	_cam_xf.origin = cp
	cam.global_position = cp
	cam.fov = 82.0
	if once("whoosh_r", 5.9):
		sfx("gap", 1.3, 3.0)
	if once("launch_r", 0.2):
		sfx("launch", 0.9, 0.0)


# ------------------------------------------------------------------ shot 3: missie

## Shot 3: de drone vliegt recht op een formatie jagers af, maakt midden ertussen een front flip
## en de schokgolf blaast ze allemaal op. Twee takes: achtervolgen en dan van opzij kijken.
const SP_FLIP := 3.3
const SP_BLAST := 3.9


func _sp_pos(u: float) -> Vector3:
	return Vector3(sin(u * 0.7) * 6.0, 30.0 + sin(u * 1.1) * 2.5, 160.0 - u * 22.0)


func _sp_fighter(i: int, u: float) -> Vector3:
	var off: Vector3 = [Vector3(-7, 3, 0), Vector3(7, 3, 0), Vector3(-13, -2, 6), Vector3(13, -2, 6), Vector3(0, 7, 8), Vector3(0, -6, 4)][i]
	var meet := _sp_pos(SP_BLAST)
	# Ze vliegen je tegemoet en zitten precies bij de schokgolf om je heen
	return meet + off + Vector3(sin(u * 1.3 + i) * 1.2, cos(u * 1.1 + i) * 0.8, (u - SP_BLAST) * 14.0)


func _build_space2() -> void:
	_env("space")
	ship = Node3D.new()
	world.add_child(ship)
	var mi := MeshInstance3D.new()
	mi.mesh = SpaceMeshes.get_parts("cruiser").body
	ship.add_child(mi)
	ship.scale = Vector3.ONE * 7.0
	ship.position = Vector3(-40, -20, -160)
	ship.rotation_degrees = Vector3(0, 35, 0)
	drone = _drone(SBStory.interceptor(), 13.0)
	drone.position = _sp_pos(0.0)
	bugs.clear()
	for k in 6:
		var f := MeshInstance3D.new()
		f.mesh = SpaceMeshes.get_parts("fighter").body
		world.add_child(f)
		f.scale = Vector3.ONE * 2.2
		f.position = _sp_fighter(k, 0.0)
		bugs.append({e = f, kind = "fighter", done = false})


func _space_shot(dt: float) -> void:
	ship.rotate_y(dt * 0.01)
	var u := st
	var p := _sp_pos(u)
	var vel := (_sp_pos(u + 0.05) - _sp_pos(u - 0.05)) / 0.1
	var acc := (_sp_pos(u + 0.05) - 2.0 * p + _sp_pos(u - 0.05)) / 0.0025
	_orient(drone, p, vel, acc * 0.08, dt)
	_spin_props(drone, dt)
	# Front flip: het model maakt een hele salto voorover, daarna de schokgolf
	var model := drone.get_child(0) as Node3D
	var fk := smoothstep(SP_FLIP, SP_BLAST, u)
	model.rotation.x = -TAU * fk if fk < 1.0 else 0.0
	if once("flip_snd", SP_FLIP):
		sfx("gap", 1.1, 2.0)
	if once("blast", SP_BLAST):
		_flip_blast2(p)
	for i in bugs.size():
		var b: Dictionary = bugs[i]
		if b.done or not is_instance_valid(b.e):
			continue
		var f: Node3D = b.e
		var c := _sp_fighter(i, u)
		f.position = c
		f.look_at(_sp_fighter(i, u + 0.05), Vector3.UP)
		# Ze schieten rode lasers langs je heen
		if u > 0.8 and u < SP_FLIP and fmod(u + i * 0.07, 0.45) < dt:
			laser(c, p + Vector3(rng.randf_range(-4, 4), rng.randf_range(-3, 3), rng.randf_range(-2, 2)), Color(1.0, 0.2, 0.15), 140.0, 0.18)
	# De drone schiet terug
	if u > 1.0 and u < SP_FLIP - 0.2 and fmod(u, 0.12) < dt:
		laser(p, p + vel.normalized() * 60.0 + Vector3(rng.randf_range(-3, 3), rng.randf_range(-2, 2), 0), Color(0.4, 1.0, 0.9), 220.0, 0.12)
		sfx("shoot", rng.randf_range(0.9, 1.2), -8.0)
	var fwd := vel.normalized()
	if u < 2.7:
		# Take 1: achtervolgen, de formatie komt recht op je af
		_cam_follow(p - fwd * 24.0 + Vector3(0, 6.0, 0), p + fwd * 30.0, dt, 4.0)
		cam.fov = 70.0
	else:
		# Take 2: van opzij, de flip en de schokgolf midden tussen de jagers
		if once("cut_sp", 2.7):
			_cam_init = false
		var meet := _sp_pos(SP_BLAST)
		_cam_follow(meet + Vector3(48.0, 12.0, 34.0), p.lerp(meet, 0.6), dt, 4.0)
		cam.fov = 38.0


## Schokgolf na de front flip: alle jagers in de buurt spatten uiteen.
func _flip_blast2(p: Vector3) -> void:
	sfx("boom_big", 0.75, 4.0)
	sfx("zap", 0.5, 0.0)
	shake = 1.0
	var core := _mesh(_sphere(1.0), _glow_mat(Color(0.6, 0.8, 1.0, 0.4), 1.2), p)
	fx.append({n = core, age = 0.0, life = 0.2, kind = "grow", s0 = 0.6, s1 = 2.5})
	var ball := _mesh(_sphere(1.0), _glow_mat(Color(0.12, 0.35, 0.6, 0.35), 1.0), p)
	fx.append({n = ball, age = 0.0, life = 0.55, kind = "grow", s0 = 2.0, s1 = 16.0})
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.95
		tm.outer_radius = 1.0
		ring.mesh = tm
		ring.material_override = _glow_mat(Color(0.5, 0.9, 1.0), 5.0)
		world.add_child(ring)
		ring.position = p
		ring.rotation = Vector3(0.3 if k == 0 else 1.4, 0, 0.2)
		fx.append({n = ring, age = 0.0, life = 0.5, kind = "grow", s0 = 3.0, s1 = 34.0})
	for b: Dictionary in bugs:
		if b.done or not is_instance_valid(b.e):
			continue
		b.done = true
		explosion((b.e as Node3D).position, 2.6, false)
		(b.e as Node3D).queue_free()


func _build_space() -> void:
	_env("space")
	ship = Node3D.new()
	world.add_child(ship)
	var mi := MeshInstance3D.new()
	mi.mesh = SpaceMeshes.get_parts("cruiser").body
	ship.add_child(mi)
	ship.scale = Vector3.ONE * 7.0
	ship.position = Vector3(0, 0, -120)
	ship.rotation_degrees = Vector3(0, 35, 0)
	# Groot genoeg naast de jagers (eerst leek hij een stipje)
	drone = _drone(SBStory.interceptor(), 13.0)
	drone.position = Vector3(30, 8, 120)
	# Jagers die het schip bewaken
	for k in 5:
		var f := MeshInstance3D.new()
		f.mesh = SpaceMeshes.get_parts("fighter").body
		world.add_child(f)
		f.scale = Vector3.ONE * 2.2
		f.position = Vector3(rng.randf_range(-40, 40), rng.randf_range(5, 30), rng.randf_range(-40, 30))
		bugs.append({e = f, kind = "fighter", ph = rng.randf() * TAU, done = false})
	bust = SBBust.new()
	bust.who = "reyes"
	bust.talk = true
	bust.size = Vector2(220, 260)
	ov.add_child(bust)


func _ship_point(local: Vector3) -> Vector3:
	return ship.global_transform * local


## Dogfight-route van de drone (u = tijd na de briefing): slingert naar het schip toe.
func _df_pos(u: float) -> Vector3:
	return Vector3(sin(u * 0.8) * 40.0 + 40.0, 30.0 + sin(u * 1.4) * 8.0, 170.0 - u * 16.0)


## Zweefpunt boven de romp (in schip-coördinaten) en waar de bom landt.
const HOVER := Vector3(0.0, 2.9, -4.0)
const BOMB_AT := Vector3(0.0, 1.6, -4.0)
## Tijden (u = seconden na de briefing): dogfight, aanvliegen, zweven, wegvluchten.
const U_FLIP := 2.6
const U_BLAST := 3.2
const U_DF_END := 4.6
const U_HOVER := 7.0
const U_DROP := 7.7
const U_LEAVE := 9.2
const U_GONE := 11.8
const BOMB_FALL := 0.8
var _bomb: Node3D


## Hermite-stuk tussen twee sleutels [u, positie, snelheid]: positie én snelheid lopen door,
## dus de drone remt en trekt vloeiend op (geen knikken tussen de fases).
func _herm(k0: Array, k1: Array, u: float) -> Vector3:
	var T := float(k1[0]) - float(k0[0])
	var x := clampf((u - float(k0[0])) / T, 0.0, 1.0)
	var x2 := x * x
	var x3 := x2 * x
	return (k0[1] as Vector3) * (2.0 * x3 - 3.0 * x2 + 1.0) + (k0[2] as Vector3) * T * (x3 - 2.0 * x2 + x) \
		+ (k1[1] as Vector3) * (-2.0 * x3 + 3.0 * x2) + (k1[2] as Vector3) * T * (x3 - x2)


## Route van de drone: eerst de slingerende dogfight, dan soepel naar het zweefpunt, even
## stilhangen (bom los), en dan met een boog weg van het schip.
func _route(u: float) -> Vector3:
	if u < U_DF_END:
		return _df_pos(u)
	var hov := _ship_point(HOVER)
	var esc := Vector3(-110, 80, 170)
	var k0 := [U_DF_END, _df_pos(U_DF_END), (_df_pos(U_DF_END + 0.05) - _df_pos(U_DF_END - 0.05)) / 0.1]
	var k1 := [U_HOVER, hov, Vector3.ZERO]
	var k2 := [U_LEAVE, hov, Vector3.ZERO]
	var k3 := [U_GONE, esc, (esc - hov).normalized() * 110.0]
	if u < U_HOVER:
		return _herm(k0, k1, u)
	if u < U_LEAVE:
		# Zweven: licht deinen
		return hov + Vector3(sin(u * 2.3) * 0.5, sin(u * 3.1) * 0.6, cos(u * 1.7) * 0.4) * smoothstep(U_HOVER, U_HOVER + 0.4, u)
	return _herm(k2, k3, u)


func _mission_shot(dt: float) -> void:
	ship.rotate_y(dt * 0.01)
	var u := st - 4.0
	# Jagers: de eerste drie zitten in de dogfight, de rest cirkelt rond het schip
	for i in bugs.size():
		var b: Dictionary = bugs[i]
		if b.done or not is_instance_valid(b.e):
			continue
		var f: Node3D = b.e
		var c: Vector3
		var nxt: Vector3
		if i < 3 and u > -0.5 and u < 5.0:
			c = _fighter_pos(i, u)
			nxt = _fighter_pos(i, u + 0.05)
		else:
			b.ph = float(b.ph) + dt * 0.5
			c = Vector3(cos(b.ph) * 55.0, 18.0 + sin(b.ph * 2.0) * 6.0, sin(b.ph) * 55.0 - 60.0)
			nxt = Vector3(cos(b.ph + 0.05) * 55.0, 18.0 + sin((b.ph + 0.05) * 2.0) * 6.0, sin(b.ph + 0.05) * 55.0 - 60.0)
		f.position = c
		if c.distance_to(nxt) > 0.001:
			f.look_at(nxt, Vector3.UP)
	if st < 4.0:
		# Briefing: camera draait langzaam om het schip, met het portret en de tekst ervoor
		var a := 0.6 + st * 0.06
		var cp := Vector3(sin(a) * 260.0, 70.0, cos(a) * 260.0 - 120.0)
		var side := (ship.position - cp).normalized().cross(Vector3.UP).normalized()
		_cam_set(cp, ship.position + Vector3(0, -10, 0) - side * 70.0)
		cam.fov = 45.0
		bust.visible = true
		bust.position = Vector2(size.x * 0.08, size.y * 0.5 - 130)
		if once("radio", 0.1):
			sfx("radio", 1.0, -2.0)
		if fmod(st, 0.09) < dt and st > 0.6 and st < 3.4:
			sfx("blip", rng.randf_range(0.9, 1.2), -10.0)
		drone.visible = false
		return
	bust.visible = false
	drone.visible = true
	var p := _route(u)
	var vel := (_route(u + 0.05) - _route(u - 0.05)) / 0.1
	if u < U_DF_END:
		_dogfight(u, dt)
	elif u < U_LEAVE and fmod(u, 0.18) < dt:
		# Geschuttorens op het schip schieten (mis) op de drone
		var from := _ship_point(Vector3(rng.randf_range(-2, 2), 2.0, rng.randf_range(-8, 8)))
		laser(from, p + Vector3(rng.randf_range(-6, 6), rng.randf_range(-4, 4), rng.randf_range(-6, 6)), Color(1.0, 0.2, 0.15), 160.0, 0.25)
	var hovering := u >= U_HOVER - 0.3 and u < U_LEAVE + 0.2
	var face := (_ship_point(HOVER + Vector3(0, 0, -3)) - _ship_point(HOVER)).normalized()
	if hovering and vel.length() < 8.0:
		_orient(drone, p, face * 0.5, Vector3.ZERO, dt)
	else:
		var acc := (_route(u + 0.05) - 2.0 * p + _route(u - 0.05)) / 0.0025
		_orient(drone, p, vel, acc * 0.08, dt)
	_spin_props(drone, dt)
	# Front flip: het model maakt een hele salto voorover, daarna een schokgolf
	var model := drone.get_child(0) as Node3D
	var fk := smoothstep(U_FLIP, U_BLAST, u)
	model.rotation.x = -TAU * fk if fk < 1.0 else 0.0
	if once("flip_snd", 4.0 + U_FLIP):
		sfx("gap", 1.1, 2.0)
	if once("blast", 4.0 + U_BLAST):
		_flip_blast(p)
	var fwd := vel.normalized() if vel.length() > 0.5 else face
	var right := fwd.cross(Vector3.UP).normalized()
	if u < U_DF_END:
		_spectate(p, fwd, 9.0, [[4.0, "chase"], [4.8, "front"], [5.4, "stand"], [6.3, "side"], [7.15, "stand_hi"], [7.9, "orbit"]])
	elif u < U_HOVER - 0.4:
		_spectate(p, fwd, 22.0, [[4.0 + U_DF_END, "stand"], [4.0 + U_DF_END + 1.1, "front"]])
	elif u < U_LEAVE + 0.6:
		# Zij-aanzicht: drone hangt boven de romp, de bom valt eronder weg
		var tgt := _ship_point(BOMB_AT)
		_cam_follow(_ship_point(HOVER + Vector3(-0.9, 0.15, 0.8)), p.lerp(tgt, 0.35), dt, 3.0)
		cam.fov = 66.0
	else:
		# Camera blijft achter bij het schip en kijkt de drone na, daarna het schip in de hens
		var w2 := u - U_LEAVE
		_cam_follow(_ship_point(Vector3(-10, 8, 22)), p.lerp(_ship_point(Vector3(0, 0, 0)), smoothstep(1.6, 2.8, w2)), dt, 3.0)
		cam.fov = 70.0
	# Bom loslaten: valt versnellend op de romp en knippert daar
	if once("drop", 4.0 + U_DROP):
		_bomb = _mesh(_sphere(1.1), _glow_mat(Color(1.0, 0.15, 0.1), 6.0), p)
		sfx("launch", 0.7, -2.0)
	if _bomb != null and is_instance_valid(_bomb):
		var bk := clampf((u - U_DROP) / BOMB_FALL, 0.0, 1.0)
		var from := _route(U_DROP) + Vector3.DOWN * 1.2
		_bomb.global_position = from.lerp(_ship_point(BOMB_AT), bk * bk)
		_bomb.visible = bk < 1.0 or fmod(st * 6.0, 1.0) < 0.5
		if bk >= 1.0 and once("arm", 0.0):
			sfx("arm", 1.0, 0.0)
			var fl := _mesh(_sphere(1.0), _glow_mat(Color(1.0, 0.4, 0.2), 4.0), _ship_point(BOMB_AT))
			fx.append({n = fl, age = 0.0, life = 0.4, kind = "grow", s0 = 1.0, s1 = 6.0})
	# Kettingreactie over het hele schip, kort nadat de drone weg is
	var t0 := 4.0 + U_LEAVE + 0.5
	var chain := [[0.0, BOMB_AT], [0.25, Vector3(2, 0, 4)], [0.45, Vector3(-2, 1, -9)], [0.65, Vector3(0, 0, 9)],
		[0.8, Vector3(3, -1, -12)], [0.95, Vector3(-3, 1, 2)], [1.1, Vector3(0, 3, 6)], [1.25, Vector3(0, 0, 12)]]
	for i in chain.size():
		if once("chain%d" % i, t0 + float(chain[i][0])):
			explosion(_ship_point(chain[i][1]), 10.0 + i * 1.5, i % 2 == 0)
			shake = 0.8
			if i == 0 and _bomb != null and is_instance_valid(_bomb):
				_bomb.queue_free()
	if once("final", t0 + 1.6):
		explosion(ship.position, 60.0, true)
		shake = 1.5
		ship.visible = false
	if st > t0 + 1.65:
		ship.visible = false


## Schokgolf na de front flip: blauwe bol en ring, en de jagers in de buurt spatten uiteen.
func _flip_blast(p: Vector3) -> void:
	sfx("boom_big", 0.75, 4.0)
	sfx("zap", 0.5, 0.0)
	shake = 1.0
	var core := _mesh(_sphere(1.0), _glow_mat(Color(0.6, 0.8, 1.0, 0.6), 2.0), p)
	fx.append({n = core, age = 0.0, life = 0.2, kind = "grow", s0 = 1.0, s1 = 4.0})
	var ball := _mesh(_sphere(1.0), _glow_mat(Color(0.12, 0.35, 0.6, 0.35), 1.0), p)
	fx.append({n = ball, age = 0.0, life = 0.55, kind = "grow", s0 = 2.0, s1 = 26.0})
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.95
		tm.outer_radius = 1.0
		ring.mesh = tm
		ring.material_override = _glow_mat(Color(0.5, 0.9, 1.0), 5.0)
		world.add_child(ring)
		ring.position = p
		ring.rotation = Vector3(0.3 if k == 0 else 1.4, 0, 0.2)
		fx.append({n = ring, age = 0.0, life = 0.5, kind = "grow", s0 = 3.0, s1 = 60.0})
	for i in [1, 2]:
		var b: Dictionary = bugs[i]
		if b.done or not is_instance_valid(b.e):
			continue
		b.done = true
		explosion((b.e as Node3D).position, 5.0, true)
		(b.e as Node3D).queue_free()


## Jager i in de dogfight: 0 en 1 vliegen voor je uit, 2 zit eerst achter je en schiet je voorbij.
func _fighter_pos(i: int, u: float) -> Vector3:
	match i:
		0:
			return _df_pos(u + 0.8) + Vector3(sin(u * 2.3) * 5.0, 2.0 + sin(u * 3.1) * 2.0, 0)
		1:
			return _df_pos(u + 1.0) + Vector3(-6.0 + sin(u * 1.7) * 4.0, -2.0, 0)
		_:
			var k := smoothstep(2.2, 3.0, u)
			return (_df_pos(u - 0.6) + Vector3(4, 1.5, 0)).lerp(_df_pos(u + 0.5) + Vector3(-3, 1, 0), k)


func _dogfight(u: float, dt: float) -> void:
	var gun := drone.global_position
	# Jager 2 zit op je staart en schiet rode lasers langs je heen
	if u < U_FLIP and fmod(u, 0.2) < dt and not bugs[2].done:
		var f2: Node3D = bugs[2].e
		laser(f2.position, _df_pos(u + 0.6) + Vector3(rng.randf_range(-3, 3), rng.randf_range(-2, 2), 0), Color(1.0, 0.2, 0.15), 120.0, 0.18)
		if fmod(u, 0.6) < dt:
			sfx("zap", 1.3, -10.0)
	# Salvo op de eerste jager; de andere twee gaan eraan door de flip-schokgolf
	var b: Dictionary = bugs[0]
	if not b.done:
		var f: Node3D = b.e
		if u >= 1.0 and u < 1.6 and fmod(u, 0.08) < dt:
			laser(gun, f.position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), 0), Color(0.4, 1.0, 0.9), 220.0, 0.12)
			sfx("shoot", rng.randf_range(0.9, 1.2), -6.0)
		if u >= 1.6:
			b.done = true
			explosion(f.position, 4.0, true)
			shake = 0.5
			f.queue_free()


# ------------------------------------------------------------------ shot 4: logo

const FIN_REST := Vector3(0, -2.9, -6.0)
## Slot: eerst de trick (barrel roll, XP opzuigen, schild), vanaf LOGO_AT het logo.
const LOGO_AT := 3.2
var _orbs: Array = []  # {n, p0, got}
var _shield: MeshInstance3D
var _menu: Control


func _build_finale() -> void:
	_env("space")
	drone = _drone({frame = "frame_5in", motors = "mot_2306", props = "prop_5in_tri", battery = "bat_6s_1100", camera = "cam_hd"}, 8.0)
	drone.position = Vector3(-16, -1.0, -14)
	_orbs.clear()
	# XP-bolletjes langs de route (groen-blauwe blokjes, zoals in de game)
	for k in 14:
		var a := k * 2.4
		var c := Vector3(-6.0 + k * 0.45, -2.4 + sin(a) * 1.2, -9.0 + cos(a) * 1.4)
		var o := _mesh(_box(Vector3.ONE * 0.16), _glow_mat(Color(0.35, 1.0, 0.75), 4.0), c)
		_orbs.append({n = o, p0 = c, got = false})
	_shield = _mesh(_sphere(1.0), _glow_mat(Color(0.06, 0.22, 0.42, 0.15), 0.5), FIN_REST)
	_shield.visible = false


func _fin_pos(t: float) -> Vector3:
	var k0 := [0.0, Vector3(-16, -1.0, -14), Vector3(9.0, -0.6, 2.0)]
	var k1 := [2.6, FIN_REST, Vector3.ZERO]
	if t >= 2.6:
		return FIN_REST
	return _herm(k0, k1, t)


func _logo_shot(dt: float) -> void:
	var p := _fin_pos(st)
	if st < LOGO_AT:
		var vel := (_fin_pos(st + 0.05) - _fin_pos(maxf(st - 0.05, 0.0))) / 0.1
		if vel.length() > 0.3:
			_orient(drone, p, vel, Vector3.ZERO, dt)
		else:
			drone.position = p
		# Barrel roll: hele draai om de lengte-as
		var rk := smoothstep(0.9, 1.6, st)
		(drone.get_child(0) as Node3D).rotation.z = TAU * rk if rk < 1.0 else 0.0
		if once("roll", 0.9):
			sfx("gap", 1.2, 2.0)
		# Eén rustige take: camera schuin voor de drone, die de roll recht op je af maakt
		_cam_follow(p + Vector3(1.6, 0.7, 3.4), p, dt, 4.0)
		cam.fov = 62.0
	else:
		var a := (st - LOGO_AT) * 0.05
		_cam_set(Vector3(sin(a) * 4.0, 0.8, 4.0), Vector3(0, -0.2, -20))
		cam.fov = 60.0
		drone.position = FIN_REST + Vector3(0, sin(st * 1.6) * 0.12, 0)
		drone.rotation = Vector3(0.08, PI + sin(st * 0.7) * 0.15, sin(st * 1.1) * 0.05)
	_spin_props(drone, dt)
	# Na de roll worden de XP-bolletjes naar de drone gezogen; elk bolletje = een blip
	var dpos := drone.global_position
	var got := 0
	for o: Dictionary in _orbs:
		var n: Node3D = o.n
		if o.got:
			got += 1
			continue
		n.rotation += Vector3(2.0, 3.0, 0) * dt
		if st > 1.3:
			var to := dpos - n.global_position
			var sp := 6.0 + (st - 1.3) * 22.0
			n.global_position += to.limit_length(sp * dt)
			if to.length() < 0.35:
				o.got = true
				n.visible = false
				sfx("blip", 1.0 + got * 0.06, -6.0)
	# Schild: groeit met elk bolletje en ploft vol als alles binnen is
	if got > 0:
		_shield.visible = true
		var full := got >= _orbs.size()
		var r := lerpf(0.4, 1.0, float(got) / _orbs.size()) * (1.0 + 0.04 * sin(st * 9.0))
		_shield.global_position = dpos
		_shield.scale = Vector3.ONE * r
		_shield.rotation.y += dt * 1.5
		if full and once("shield_full", 0.0):
			sfx("zap", 1.4, 0.0)
			var pop := _mesh(_sphere(1.0), _glow_mat(Color(0.5, 0.9, 1.0), 4.0), dpos)
			fx.append({n = pop, age = 0.0, life = 0.4, kind = "grow", s0 = 0.9, s1 = 2.2})
			shake = 0.4
	if once("fanfare", LOGO_AT + 0.6):
		sfx("fanfare", 1.0, -2.0)
	# Daarna het startscherm (het echte, met de drie vakken)
	if st > LOGO_AT + 3.6 and _menu == null:
		_menu = ModeSelect.new()
		_menu.set("_chosen", true)  # alleen tonen, niet bedienbaar tijdens de intro
		_menu.modulate.a = 0.0
		add_child(_menu)
		create_tween().tween_property(_menu, "modulate:a", 1.0, 0.6)
	if st > SHOTS[4] - 1.0:
		music.volume_db = lerpf(0.0, -30.0, (st - SHOTS[4] + 1.0) / 1.0)


# ------------------------------------------------------------------ tekst en overgangen

class Overlay extends Control:
	var reel: IntroReel
	var font: Font

	func _ready() -> void:
		font = UI.pixel_font()

	func _draw() -> void:
		var r := reel
		var sz := size
		var t: float = r.st
		# Balken boven en onder (breedbeeld) behalve bij het logo
		var bar := sz.y * 0.1 if r.shot < 4 or t < r.LOGO_AT else 0.0
		draw_rect(Rect2(0, 0, sz.x, bar), Color.BLACK)
		draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color.BLACK)
		match r.shot:
			0:
				_fade_in(t, 1.2)
				if t > 5.2 and t < 5.32:
					draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.85))
				if t > 6.2:
					_slam("SMALL DRONE.", Vector2(sz.x * 0.5, sz.y * 0.42), 72, Color.WHITE, t - 6.2)
				if t > 6.9:
					_slam("BIG TROUBLE.", Vector2(sz.x * 0.5, sz.y * 0.58), 72, FPV_COL, t - 6.9)
			1:
				_tag("SURVIVAL", "SURVIVE THE SWARM", t, 0.8, 4.0, Color("ff5a3d"))
				_tag("50 BOSSES", "BLOW UP EVERYTHING", t, 5.0, 7.8, Color("ffd23f"))
				_white(t, 9.3, 10.0)
			2:
				if t < 0.5:
					draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 1.0 - t / 0.5))
				_tag("RACES", "RACE THROUGH THE HOUSE", t, 2.4, 5.0, UI.BLUE)
				_tag("FREESTYLE", "FLY IT LIKE YOU MEAN IT", t, 5.8, 8.6, Color("ff4fd8"))
				_white(t, 8.6, 9.0)
			3:
				if t < 0.4:
					draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 1.0 - t / 0.4))
				_tag("STARBREAKER", "DOGFIGHT IN DEEP SPACE", t, 0.6, 3.0, SB_COL)
				_tag("FRONT FLIP", "YOUR TRICKS ARE WEAPONS", t, 4.4, 7.0, Color(0.5, 0.9, 1.0))
				_white(t, 7.3, 8.0, true)
			4:
				if t < 0.6:
					draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 1.0 - t / 0.6))
				var lt := t - r.LOGO_AT
				if lt > 0.0:
					if lt < 0.25:
						draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.8 * (1.0 - lt / 0.25)))
					_logo(lt)


	func _fade_in(t: float, d: float) -> void:
		if t < d:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 1.0 - t / d))

	func _white(t: float, a: float, b: float, hold := false) -> void:
		if t > a:
			var k := clampf((t - a) / maxf(b - a, 0.01), 0.0, 1.0)
			if not hold:
				k = k * k
			else:
				k = minf(1.0, k * 3.0)
			draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, k))

	## Neon-tekst: een paar zachte lagen gloed eronder, dan de letters zelf.
	func _neon(text: String, pos: Vector2, fs: int, col: Color, a := 1.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := pos
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			p.x -= w * 0.5
		for k in 3:
			var o := (3 - k) * maxi(2, fs / 9)
			draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, o, Color(col, 0.18 * a))
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 12), Color(col.darkened(0.5), a))
		draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.35), a))

	func _center(text: String, pos: Vector2, fs: int, col: Color) -> void:
		_neon(text, pos, fs, col)

	## Tekst die keihard binnenkomt: groot → normaal, met een flits.
	func _slam(text: String, pos: Vector2, fs: int, col: Color, age: float) -> void:
		var k := clampf(age / 0.12, 0.0, 1.0)
		var f := int(lerpf(fs * 1.8, fs, k))
		_neon(text, pos + Vector2(0, f * 0.35), f, col, k)

	## Titelkaartje links onderin: klein label met daaronder de grote regel.
	func _tag(small: String, big: String, t: float, a: float, b: float, col: Color) -> void:
		if t < a or t > b:
			return
		var u := t - a
		var out := clampf((b - t) / 0.25, 0.0, 1.0)
		var slide := (1.0 - clampf(u / 0.25, 0.0, 1.0))
		var x := size.x * 0.07 - slide * 80.0
		var y := size.y * 0.76
		# Typemachine voor de grote regel
		var n := clampi(int(u * 40.0), 0, big.length())
		draw_rect(Rect2(x, y - 58, 6, 78), Color(col, out))
		_neon(small, Vector2(x + 20, y - 34), 22, col, out, HORIZONTAL_ALIGNMENT_LEFT)
		_neon(big.substr(0, n), Vector2(x + 20, y + 12), 46, Color.WHITE.lerp(col, 0.25), out, HORIZONTAL_ALIGNMENT_LEFT)

	## Simpele OSD tijdens de FPV-beelden.
	func _osd(t: float) -> void:
		var c := Color(1, 1, 1, 0.85)
		var sz := size
		var y0 := sz.y * 0.1 + 30
		draw_string(font, Vector2(40, y0), "LAP 2/3", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
		draw_string(font, Vector2(40, y0 + 28), "%0.2f" % (31.4 + t), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
		draw_string(font, Vector2(sz.x - 160, y0), "16.4V", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
		draw_string(font, Vector2(sz.x - 160, y0 + 28), "P1", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.4, 1.0, 0.5))
		var cx := sz.x * 0.5
		var cy := sz.y * 0.5
		draw_line(Vector2(cx - 18, cy), Vector2(cx - 6, cy), c, 2)
		draw_line(Vector2(cx + 6, cy), Vector2(cx + 18, cy), c, 2)
		draw_line(Vector2(cx, cy - 6), Vector2(cx, cy - 2), c, 2)

	func _briefing(t: float) -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.02, 0.05, 0.45))
		# Scanlijnen
		var y := fmod(t * 160.0, sz.y)
		draw_rect(Rect2(0, y, sz.x, 3), Color(0.4, 0.9, 1.0, 0.12))
		var blink := fmod(t, 0.6) < 0.4
		_neon("INCOMING TRANSMISSION", Vector2(sz.x * 0.5, sz.y * 0.17), 30, Color(1.0, 0.3, 0.25), 1.0 if blink else 0.6)
		# Kader rond het portret
		var bp := Vector2(sz.x * 0.08, sz.y * 0.5 - 130)
		draw_rect(Rect2(bp - Vector2(6, 6), Vector2(232, 272)), Color(0.4, 0.9, 1.0, 0.8), false, 3)
		draw_string(font, bp + Vector2(0, 296), "CMDR. REYES", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 0.95, 1.0))
		# Tekst
		var lines := ["A Dominion warship is hiding", "in orbit above our world.", "", "Get in close. Plant the charge.", "Then get out of there, pilot."]
		var total := 0
		var x := sz.x * 0.08 + 270
		var ly := sz.y * 0.5 - 90
		var shown := int(maxf(0.0, t - 0.5) * 34.0)
		for l: String in lines:
			var n := clampi(shown - total, 0, l.length())
			total += l.length()
			draw_string(font, Vector2(x, ly), l.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.92, 0.95, 1.0))
			ly += 40
		# Doelwit-kader rond het schip
		var tgt := Vector2(sz.x * 0.72, sz.y * 0.32)
		if reel.cam != null and is_instance_valid(reel.ship):
			tgt = reel.cam.unproject_position(reel.ship.global_position) * float(reel.vc.stretch_shrink)
		var cs := 110.0
		var cc := Color(1.0, 0.3, 0.25, 0.9 if fmod(t, 0.5) < 0.35 else 0.5)
		for dx: float in [-1.0, 1.0]:
			for dy: float in [-1.0, 1.0]:
				var c := tgt + Vector2(dx, dy) * cs
				draw_line(c, c - Vector2(dx * 18, 0), cc, 3)
				draw_line(c, c - Vector2(0, dy * 18), cc, 3)
		if t > 1.2:
			draw_string(font, tgt + Vector2(-cs, cs + 26), "TARGET: DOMINION WARSHIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cc)

	func _logo(t: float) -> void:
		var sz := size
		var k := clampf((t - 0.5) / 0.35, 0.0, 1.0)
		var cy := sz.y * 0.3
		var band := clampf((t - 0.3) / 0.5, 0.0, 1.0)
		for i in 8:
			var h := sz.y * (0.06 + i * 0.045)
			draw_rect(Rect2(0, cy - 20 - h * 0.5 + 60, sz.x, h), Color(0.0, 0.0, 0.03, 0.1 * band))
		if t > 0.5:
			var f := int(lerpf(220.0, 120.0, k))
			_neon("FINAL", Vector2(sz.x * 0.5, cy + f * 0.3), f, FPV_COL, k)
		if t > 0.8:
			var k2 := clampf((t - 0.8) / 0.3, 0.0, 1.0)
			var f2 := int(lerpf(150.0, 84.0, k2))
			_neon("FREQUENCY", Vector2(sz.x * 0.5, cy + 112 + f2 * 0.2), f2, UI.BLUE, k2)
		if t > 1.6:
			var k3 := clampf((t - 1.6) / 0.4, 0.0, 1.0)
			_neon("RACES  ·  TRICKS  ·  SURVIVAL  ·  STARBREAKER", Vector2(sz.x * 0.5, cy + 172), 24, Color(0.9, 0.9, 1.0), k3)
		if t > 2.2:
			var k4 := clampf((t - 2.2) / 0.5, 0.0, 1.0)
			_neon("PRODUCED BY", Vector2(sz.x * 0.5, cy + 236), 18, Color(0.75, 0.75, 0.85), k4)
			_neon("LOCUST FPV", Vector2(sz.x * 0.5, cy + 276), 36, Color("8cff5a"), k4)
		if t > 2.6 and fmod(t, 0.9) < 0.6:
			_neon("PRESS ANY BUTTON", Vector2(sz.x * 0.5, sz.y * 0.88), 30, FPV_COL)
