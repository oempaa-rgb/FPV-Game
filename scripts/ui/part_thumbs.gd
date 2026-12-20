class_name PartThumbs
extends Node
## Rendert plaatjes van onderdelen (één voor één, in een verborgen SubViewport)
## en onthoudt ze, zodat de garage ze snel kan laten zien.

signal thumb_ready(part_id: String, tex: Texture2D)

const SIZE := 160

static var cache: Dictionary = {}

var _queue: Array[String] = []
var _vp: SubViewport
var _holder: Node3D
var _cam: Camera3D
var _running: bool = false


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED if GameState.diagnostic_low_fx else Viewport.MSAA_4X
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.5)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 1.6
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 200, 0)
	rim.light_color = Color(0.3, 0.55, 1.0)
	rim.light_energy = 1.4
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_vp.add_child(_cam)
	_holder = Node3D.new()
	_vp.add_child(_holder)


## Vraag plaatjes aan; die uit de cache komen meteen terug.
func request(ids: Array) -> void:
	for id in ids:
		if cache.has(id):
			thumb_ready.emit.call_deferred(id, cache[id])
		elif not _queue.has(id):
			_queue.append(id)
	if not _running:
		_run()


func _run() -> void:
	_running = true
	while not _queue.is_empty():
		var id: String = _queue.pop_front()
		var p := PartsCatalog.get_part(id)
		if p == null:
			continue
		for c in _holder.get_children():
			c.free()
		var model := DroneModel.part_model(p)
		_holder.add_child(model)
		_frame(model)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		GameState.diagnostic_trace("garage: thumbnail %s GPU readback" % id)
		var img := _vp.get_texture().get_image()
		if img == null or img.is_empty():
			continue
		var tex := ImageTexture.create_from_image(img)
		cache[id] = tex
		GameState.diagnostic_trace("garage: thumbnail %s ready" % id)
		thumb_ready.emit(id, tex)
	_running = false


func _frame(model: Node3D) -> void:
	var aabb := DroneModel.local_aabb(model)
	var center := aabb.get_center()
	var radius := maxf(aabb.size.length() * 0.5, 0.001)
	var dist := radius / sin(deg_to_rad(_cam.fov * 0.5)) * 1.05
	var dir := Vector3(0.75, 0.6, 1.0).normalized()
	_cam.position = center + dir * dist
	_cam.near = dist * 0.05
	_cam.far = dist * 4.0
	_cam.look_at(center)
