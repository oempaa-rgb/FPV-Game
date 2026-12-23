class_name DroneShowroom
extends SubViewportContainer
## 3D-achtergrond voor menu en garage: je drone zweeft en draait op een neon-platform
## in een donkere garage, met gloeiend stof. Zelfde pixel-look als in het spel.

const PIXEL_SHADER := preload("res://shaders/pixel_post.gdshader")
const DOT_SHADER := preload("res://shaders/firefly.gdshader")
const BLUE := Color(0.25, 0.55, 1.0)
const ORANGE := Color(1.0, 0.45, 0.12)
const YELLOW := Color(1.0, 0.85, 0.2)

## Schuift de drone in beeld naar links (+) of rechts (-), zodat er ruimte is voor panelen.
var view_offset: float = 0.0
var pixel_size: int = 2
var spin_speed: float = 0.35
## Menu: de drone volgt je sticks (rustiger dan echt), zodat je ziet wat roll/pitch/yaw doen.
var interactive: bool = false
## Dag-look (licht, blauwe lucht) in plaats van de nachtgarage.
var day: bool = false
## Garage: de drone staat op een draaiplateau op een werktafel (zie Workbench) i.p.v. te zweven.
## Zetten vóór add_child.
var workbench: bool = false
var bench: Workbench
## Camerapositie en kijkpunt bij de werktafel (garage kan die aanpassen).
var bench_cam := Vector3(0, 1.3, 1.75)
var bench_look := Vector3(0, 0.05, 0.2)
var _rest_y: float = 0.42
var _env: Environment
var _sun: DirectionalLight3D
## Hoe snel de drone in het menu draait t.o.v. je echte rates (langzamer = beter te volgen).
var demo_speed: float = 0.4
var sticks: Dictionary = {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
var active: bool = false  # sticks worden nu bewogen
var _idle: float = 99.0
var _lift: float = 0.0

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var holder: Node3D
var _model: Node3D
var _props: Array = []
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	stretch_shrink = pixel_size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = PIXEL_SHADER
	m.set_shader_parameter("pixel_size", float(pixel_size))
	m.set_shader_parameter("color_levels", 28.0)
	m.set_shader_parameter("dither_strength", 0.45)
	material = m

	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	_build_scene()


func set_build(b: DroneBuild) -> void:
	if _model != null:
		_model.queue_free()
	_model = DroneModel.build(b)
	_props = _model.get_meta("props", [])
	# Elke drone even groot in beeld, ongeacht het echte formaat.
	var S := b.size_m() if b.part("frame") != null else 0.1
	_model.scale = Vector3.ONE * (0.5 / S)
	holder.add_child(_model)
	if workbench:
		# Op het plateau laten staan: onderkant van het model op de bovenkant van het plateau.
		var aabb := DroneModel.local_aabb(_model)
		_rest_y = Workbench.TURNTABLE_TOP - aabb.position.y * _model.scale.y + 0.004
		holder.position.y = _rest_y


func _process(delta: float) -> void:
	_t += delta
	var spin_props := 40.0
	if interactive:
		_stick_control(delta)
		spin_props = 25.0 + float(sticks.throttle) * 120.0
	elif holder != null and workbench:
		# Draaiplateau: langzaam rond, props stil (hij staat op tafel)
		holder.rotation.y += delta * spin_speed * 0.6
		holder.position.y = _rest_y
		bench.turntable.rotation.y = holder.rotation.y
		spin_props = 0.0
	elif holder != null:
		holder.rotation.y += delta * spin_speed
		holder.position.y = 0.42 + sin(_t * 1.6) * 0.025
		holder.rotation.z = sin(_t * 1.1) * 0.04
	for i in _props.size():
		(_props[i] as Node3D).rotate_y((delta * spin_props) * (1.0 if i % 2 == 0 else -1.0))
	if camera != null and workbench:
		camera.h_offset = view_offset
		var sway := sin(_t * 0.2) * 0.06
		camera.position = camera.position.lerp(bench_cam + Vector3(sway, 0, 0), 1.0 - exp(-delta * 2.0))
		camera.look_at(bench_look)
	elif camera != null:
		camera.h_offset = view_offset
		if interactive and _idle < 2.0:
			# Achter de drone: dan zie je roll en pitch zoals je ze stuurt.
			camera.position = camera.position.lerp(Vector3(0, 1.0, 1.6), 1.0 - exp(-delta * 3.0))
		else:
			var orbit := sin(_t * 0.15) * 0.25
			camera.position = camera.position.lerp(Vector3(sin(orbit) * 1.45, 1.1, cos(orbit) * 1.45), 1.0 - exp(-delta * 2.0))
		camera.look_at(Vector3(0, 0.3 + _lift * 0.5, 0))


func _stick_control(delta: float) -> void:
	if holder == null:
		return
	sticks = Calibration.get_sticks(delta)
	var moving: bool = absf(sticks.roll) + absf(sticks.pitch) + absf(sticks.yaw) > 0.06
	active = moving or float(sticks.throttle) > 0.08
	_idle = 0.0 if active else _idle + delta
	if moving:
		var a := GameState.rate_for("pitch")
		var b := GameState.rate_for("yaw")
		var c := GameState.rate_for("roll")
		var pr := deg_to_rad(DroneBuild.actual_rate(sticks.pitch, a.center, a.max, a.expo)) * demo_speed
		var yr := deg_to_rad(DroneBuild.actual_rate(sticks.yaw, b.center, b.max, b.expo)) * demo_speed
		var rr := deg_to_rad(DroneBuild.actual_rate(sticks.roll, c.center, c.max, c.expo)) * demo_speed
		# Zelfde assen als in de echte drone: pitch + = neus omlaag, roll + = rechts omlaag.
		holder.rotate_object_local(Vector3.RIGHT, -pr * delta)
		holder.rotate_object_local(Vector3.UP, -yr * delta)
		holder.rotate_object_local(Vector3.BACK, -rr * delta)
	_lift = lerpf(_lift, float(sticks.throttle) * 0.3, 1.0 - exp(-delta * 4.0))
	holder.position.y = 0.42 + _lift + sin(_t * 1.6) * 0.02
	if _idle > 1.5:
		# Losgelaten: rustig terug naar horizontaal en weer langzaam ronddraaien.
		var target := Basis(Vector3.UP, holder.rotation.y + delta * spin_speed)
		holder.basis = holder.basis.orthonormalized().slerp(target, 1.0 - exp(-delta * 3.0))


## Welke beweging je nu maakt, in woorden (voor het menu).
func action_text() -> String:
	if not active:
		return ""
	var names := []
	if absf(sticks.roll) > 0.15:
		names.append("ROLL " + ("right" if sticks.roll > 0 else "left"))
	if absf(sticks.pitch) > 0.15:
		names.append("PITCH " + ("forward (front flip)" if sticks.pitch > 0 else "backward (back flip)"))
	if absf(sticks.yaw) > 0.15:
		names.append("YAW " + ("right" if sticks.yaw > 0 else "left"))
	if float(sticks.throttle) > 0.15:
		names.append("THROTTLE %d%%" % int(float(sticks.throttle) * 100))
	return "  ·  ".join(names)


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.2, 0.35)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.03, 0.08)
	env.fog_density = 0.12
	env.ssr_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, 30, 0)
	_sun.light_color = Color(1.0, 0.93, 0.8)
	_sun.light_energy = 1.4
	_sun.shadow_enabled = true
	world.add_child(_sun)
	set_day(day)

	camera = Camera3D.new()
	camera.fov = 45.0
	camera.position = Vector3(0, 0.62, 1.55)
	world.add_child(camera)
	camera.look_at(Vector3(0, 0.36, 0))
	if workbench:
		_bench_scene()
		return

	# Glimmende donkere vloer
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color(0.05, 0.05, 0.07)
	floor_m.metallic = 0.6
	floor_m.roughness = 0.18
	_box(Vector3(0, -0.05, 0), Vector3(12, 0.1, 12), floor_m)
	# Neon-platform
	_torus(Vector3(0, 0.01, 0), 0.55, 0.025, _neon(ORANGE, 2.5))
	_torus(Vector3(0, 0.01, 0), 0.42, 0.012, _neon(BLUE, 2.0))
	var pad := StandardMaterial3D.new()
	pad.albedo_color = Color(0.09, 0.09, 0.12)
	pad.metallic = 0.4
	pad.roughness = 0.3
	var cm := CylinderMesh.new()
	cm.top_radius = 0.53
	cm.bottom_radius = 0.56
	cm.height = 0.04
	cm.material = pad
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	world.add_child(mi)
	# Garagemuur met neonstrepen en een "FPV"-bord
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.06, 0.06, 0.09)
	_box(Vector3(0, 1.5, -2.2), Vector3(8, 3.2, 0.1), wall)
	for i in 5:
		var c := BLUE if i % 2 == 0 else ORANGE
		_box(Vector3(-2.4 + i * 1.2, 1.3, -2.14), Vector3(0.03, 2.2, 0.02), _neon(c, 2.2))
	_box(Vector3(0, 0.12, -2.14), Vector3(8, 0.03, 0.02), _neon(YELLOW, 1.5))
	# Gereedschapsbord-silhouetten
	for i in 7:
		_box(Vector3(1.4 + (i % 4) * 0.22, 1.2 + (i / 4) * 0.35, -2.13), Vector3(0.05, 0.25, 0.01),
			_neon([BLUE, ORANGE, YELLOW][i % 3], 0.6))

	# Licht
	var key := SpotLight3D.new()
	key.position = Vector3(0.6, 2.2, 1.0)
	key.light_color = Color(1.0, 0.9, 0.8)
	key.light_energy = 3.0
	key.spot_range = 5.0
	key.spot_angle = 30.0
	key.shadow_enabled = true
	world.add_child(key)
	key.look_at(Vector3(0, 0.4, 0))
	for data in [[Vector3(-1.2, 0.6, -0.3), BLUE], [Vector3(1.2, 0.5, -0.4), ORANGE]]:
		var l := OmniLight3D.new()
		l.position = data[0]
		l.light_color = data[1]
		l.light_energy = 2.0
		l.omni_range = 3.0
		world.add_child(l)

	holder = Node3D.new()
	holder.position = Vector3(0, 0.42, 0)
	world.add_child(holder)
	_dust()


## Werktafel i.p.v. neon-platform: warmer licht, weinig mist, drone op het draaiplateau.
func _bench_scene() -> void:
	_env.ambient_light_color = Color(0.32, 0.3, 0.36)
	_env.ambient_light_energy = 0.7
	_env.fog_density = 0.03
	_env.ssr_enabled = false
	_sun.visible = false
	camera.position = bench_cam
	camera.look_at(bench_look)
	bench = Workbench.new()
	world.add_child(bench)
	# Zacht vullicht van voren en gekleurde accenten opzij
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.3, 1.2, 1.4)
	fill.light_color = Color(1.0, 0.95, 0.9)
	fill.light_energy = 1.2
	fill.omni_range = 4.0
	world.add_child(fill)
	for data in [[Vector3(-1.3, 0.5, 0.2), BLUE], [Vector3(1.3, 0.5, 0.2), ORANGE]]:
		var l := OmniLight3D.new()
		l.position = data[0]
		l.light_color = data[1]
		l.light_energy = 1.2
		l.omni_range = 2.0
		world.add_child(l)
	holder = Node3D.new()
	holder.position = Vector3(0, _rest_y, 0)
	world.add_child(holder)
	_dust()


func set_day(on: bool) -> void:
	day = on
	if _env == null:
		return
	_sun.visible = on and not workbench
	if workbench:
		return
	if on:
		_env.background_color = Color(0.42, 0.58, 0.78)
		_env.ambient_light_color = Color(0.75, 0.78, 0.85)
		_env.ambient_light_energy = 1.0
		_env.fog_light_color = Color(0.5, 0.62, 0.78)
		_env.fog_density = 0.06
	else:
		_env.background_color = Color(0.015, 0.015, 0.03)
		_env.ambient_light_color = Color(0.18, 0.2, 0.35)
		_env.ambient_light_energy = 0.8
		_env.fog_light_color = Color(0.03, 0.03, 0.08)
		_env.fog_density = 0.12


func _dust() -> void:
	var p := GPUParticles3D.new()
	p.amount = 160
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.position = Vector3(0, 0.8, -0.3)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.5, 0.9, 1.5)
	pm.gravity = Vector3(0, 0.02, 0)
	pm.initial_velocity_min = 0.01
	pm.initial_velocity_max = 0.05
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_influence_max = 0.05
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.6, 0.9])
	g.colors = PackedColorArray([BLUE, ORANGE, YELLOW])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.012
	var sm := ShaderMaterial.new()
	sm.shader = DOT_SHADER
	q.material = sm
	p.draw_pass_1 = q
	world.add_child(p)


func _neon(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _box(pos: Vector3, size: Vector3, m: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	world.add_child(mi)


func _torus(pos: Vector3, outer: float, thick: float, m: Material) -> void:
	var tm := TorusMesh.new()
	tm.outer_radius = outer
	tm.inner_radius = outer - thick
	tm.rings = 48
	tm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.position = pos
	world.add_child(mi)
