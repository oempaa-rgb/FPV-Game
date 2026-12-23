class_name Workbench
extends Node3D
## Werktafel voor de garage: houten blad met snijmat en draaiplateau voor je drone,
## een gaatjesbord met gereedschap erachter, een bureaulamp en soldeerstation.
## Losse onderdelen liggen op tafel; die van de gekozen categorie liggen vooraan en lichten op.
## Zelfde schaal als de showroom: de drone is ±0.5 breed, het tafelblad ligt op y = 0.

const ORANGE := Color(1.0, 0.45, 0.12)
const BLUE := Color(0.25, 0.55, 1.0)
## Hoogte van de bovenkant van het draaiplateau (daar staat de drone op).
const TURNTABLE_TOP := 0.05
## Hoe groot een onderdeel op tafel wordt (breedste maat), per slot.
const PIECE_SIZE := {"frame": 0.3, "motors": 0.075, "props": 0.2, "battery": 0.14, "camera": 0.075}
## Plekken vooraan (gekozen categorie) en aan de zijkanten (de rest).
const FRONT_SPOTS := [Vector2(0.0, 0.55), Vector2(-0.26, 0.5), Vector2(0.26, 0.5), Vector2(-0.13, 0.76),
	Vector2(0.13, 0.76), Vector2(-0.4, 0.74), Vector2(0.4, 0.74)]
const SIDE_SPOTS := [Vector2(-0.5, 0.36), Vector2(0.5, 0.36), Vector2(-0.56, 0.05), Vector2(0.56, 0.05),
	Vector2(-0.52, 0.66), Vector2(0.52, 0.66), Vector2(-0.9, 0.2), Vector2(0.9, 0.2), Vector2(-0.92, 0.55),
	Vector2(0.92, 0.55), Vector2(-0.95, -0.15), Vector2(0.95, -0.15), Vector2(-1.2, 0.35), Vector2(1.2, 0.35)]

var _pieces: Node3D
var _spin: Array[Node3D] = []
var _rings: Array[MeshInstance3D] = []
var _t: float = 0.0
var turntable: Node3D


func _ready() -> void:
	_build_bench()
	_pieces = Node3D.new()
	add_child(_pieces)


func _process(delta: float) -> void:
	_t += delta
	for n in _spin:
		if is_instance_valid(n):
			n.rotation.y += delta * 0.5
	var pulse := 2.0 + sin(_t * 3.0) * 0.8
	for r in _rings:
		if is_instance_valid(r):
			(r.material_override as StandardMaterial3D).emission_energy_multiplier = pulse


## Leg onderdelen op tafel. `focus` = slot (of "paint") dat vooraan ligt en oplicht; "" = niets.
## `shop` = onderdelen uit de winkel van die categorie: die staan in een doosje vooraan.
func set_parts(ids: Array, focus: String, shop: Array = []) -> void:
	for c in _pieces.get_children():
		c.queue_free()
	_spin.clear()
	_rings.clear()
	var front := 0
	var side := 0
	if focus == "paint":
		for i in Garage.SWATCHES.size() - 1:
			if front >= FRONT_SPOTS.size():
				break
			_spray_can(FRONT_SPOTS[front], Garage.SWATCHES[i + 1][1])
			front += 1
	for id: String in ids:
		var p := PartsCatalog.get_part(id)
		if p == null:
			continue
		if p.slot == focus and front < FRONT_SPOTS.size():
			_place(p, FRONT_SPOTS[front], true, false)
			front += 1
		elif side < SIDE_SPOTS.size():
			_place(p, SIDE_SPOTS[side], false, false)
			side += 1
	for id: String in shop:
		var p := PartsCatalog.get_part(id)
		if p != null and front < FRONT_SPOTS.size():
			_place(p, FRONT_SPOTS[front], true, true)
			front += 1


func _place(p: DronePart, spot: Vector2, focused: bool, boxed: bool) -> void:
	var piece := Node3D.new()
	piece.position = Vector3(spot.x, 0.0, spot.y)
	# Een beetje schuin, net als neergelegd
	piece.rotation.y = fmod(float(p.id.hash() % 1000) * 0.013, 1.2) - 0.6
	_pieces.add_child(piece)
	var y0 := 0.0
	if boxed:
		# Nieuw, nog in de doos (winkel): kartonnen doosje met het onderdeel erop
		var bs := Vector3(0.17, 0.05, 0.17)
		_box(piece, Vector3(0, bs.y * 0.5, 0), bs, _mat(Color(0.62, 0.45, 0.26), 0.9))
		_box(piece, Vector3(0, bs.y + 0.001, 0), Vector3(bs.x * 0.3, 0.002, bs.z * 1.01), _mat(Color(0.75, 0.6, 0.4), 0.7))
		_box(piece, Vector3(bs.x * 0.3, bs.y + 0.002, bs.z * 0.3), Vector3(0.04, 0.002, 0.03), _mat(Color(1.0, 0.85, 0.2), 0.6, 0.6))
		y0 = bs.y
	var model := DroneModel.part_model(p)
	var aabb := DroneModel.local_aabb(model)
	var big := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var k: float = float(PIECE_SIZE.get(p.slot, 0.1)) / maxf(big, 0.0001)
	if boxed:
		k *= 0.8
	var holder := Node3D.new()
	holder.position.y = y0
	piece.add_child(holder)
	model.scale = Vector3.ONE * k
	model.position = Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z) * k
	holder.add_child(model)
	if focused:
		_spin.append(holder)
		var r := maxf(aabb.size.x, aabb.size.z) * k * 0.62 + 0.02
		var ring := _torus(piece, Vector3(0, 0.003, 0), r, 0.008, null)
		ring.material_override = _ring_mat(ORANGE)
		_rings.append(ring)


func _spray_can(spot: Vector2, html: String) -> void:
	var c := Color.from_string(html, Color.WHITE)
	var piece := Node3D.new()
	piece.position = Vector3(spot.x, 0.0, spot.y)
	_pieces.add_child(piece)
	var can := Node3D.new()
	piece.add_child(can)
	_cyl(can, Vector3(0, 0.07, 0), 0.03, 0.14, _mat(c, 0.35, 0.3))
	_cyl(can, Vector3(0, 0.145, 0), 0.03, 0.012, _mat(Color(0.8, 0.8, 0.82), 0.3, 0.9), 0.022)
	_cyl(can, Vector3(0, 0.16, 0), 0.016, 0.02, _mat(c.lightened(0.2), 0.4))
	_box(can, Vector3(0, 0.168, -0.012), Vector3(0.008, 0.008, 0.01), _mat(Color(0.1, 0.1, 0.1), 0.5))
	_box(can, Vector3(0, 0.07, -0.0305), Vector3(0.035, 0.05, 0.002), _mat(Color(0.95, 0.95, 0.92), 0.8))
	_spin.append(can)
	var ring := _torus(piece, Vector3(0, 0.003, 0), 0.05, 0.006, null)
	ring.material_override = _ring_mat(c)
	_rings.append(ring)


## Eigen materiaal per ring (de gloed pulseert, dus niet uit de gedeelde cache).
func _ring_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 2.0
	return m


# ------------------------------------------------------------------ vaste inrichting

func _build_bench() -> void:
	# Tafelblad van planken
	var wood := _wood_mat()
	_box(self, Vector3(0, -0.045, 0.1), Vector3(3.6, 0.09, 1.7), wood)
	_box(self, Vector3(0, -0.06, 0.955), Vector3(3.6, 0.12, 0.03), _mat(Color(0.3, 0.19, 0.1), 0.8))
	# Snijmat met raster
	var mat_g := _mat(Color(0.1, 0.3, 0.24), 0.85)
	_box(self, Vector3(0, 0.003, 0.12), Vector3(1.2, 0.006, 0.95), mat_g)
	var line := _mat(Color(0.35, 0.6, 0.5), 0.8)
	for i in 13:
		_box(self, Vector3(-0.57 + i * 0.095, 0.0065, 0.12), Vector3(0.004, 0.001, 0.92), line)
	for i in 10:
		_box(self, Vector3(0, 0.0065, -0.31 + i * 0.095), Vector3(1.17, 0.001, 0.004), line)
	# Draaiplateau met neonrand
	turntable = Node3D.new()
	add_child(turntable)
	_cyl(self, Vector3(0, 0.02, 0), 0.3, 0.03, _mat(Color(0.1, 0.1, 0.12), 0.4, 0.5), 0.31)
	_cyl(turntable, Vector3(0, 0.042, 0), 0.29, 0.016, _mat(Color(0.16, 0.16, 0.19), 0.6, 0.2))
	_torus(self, Vector3(0, 0.036, 0), 0.315, 0.012, _glow(ORANGE, 2.2))
	for i in 6:
		_box(turntable, Vector3(0, 0.051, 0), Vector3(0.5, 0.002, 0.012), _mat(Color(0.22, 0.22, 0.26), 0.6), Vector3(0, i * 30, 0))

	_pegboard()
	_lamp(Vector3(-0.95, 0, -0.55))
	_solder_station(Vector3(0.95, 0, -0.3))
	_clutter()


func _pegboard() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.36, 0.22))
	for x in 16:
		img.set_pixel(x, 15, Color(0.45, 0.32, 0.2))
	img.set_pixel(7, 7, Color(0.08, 0.05, 0.03))
	img.set_pixel(8, 7, Color(0.08, 0.05, 0.03))
	img.set_pixel(7, 8, Color(0.08, 0.05, 0.03))
	img.set_pixel(8, 8, Color(0.08, 0.05, 0.03))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(44, 22, 1)
	m.roughness = 0.9
	_box(self, Vector3(0, 1.05, -0.78), Vector3(4.4, 2.2, 0.04), m)
	# Lijst eromheen en een plank met spullen
	var trim := _mat(Color(0.28, 0.18, 0.1), 0.8)
	_box(self, Vector3(0, 0.02, -0.74), Vector3(4.4, 0.05, 0.05), trim)
	_box(self, Vector3(0, 1.32, -0.62), Vector3(2.6, 0.03, 0.3), trim)
	# Neonbuizen boven de plank
	_box(self, Vector3(0, 1.75, -0.74), Vector3(3.2, 0.025, 0.025), _glow(BLUE, 2.2))
	_box(self, Vector3(0, 1.36, -0.49), Vector3(2.4, 0.012, 0.012), _glow(ORANGE, 1.6))
	# Op de plank: lipo-tas, lader, dozen
	_box(self, Vector3(-0.8, 1.42, -0.63), Vector3(0.32, 0.17, 0.2), _mat(Color(0.85, 0.3, 0.1), 0.85))
	_box(self, Vector3(-0.8, 1.42, -0.527), Vector3(0.2, 0.06, 0.004), _mat(Color(0.95, 0.85, 0.2), 0.7))
	_box(self, Vector3(-0.2, 1.4, -0.63), Vector3(0.26, 0.13, 0.18), _mat(Color(0.12, 0.12, 0.14), 0.5))
	_box(self, Vector3(-0.2, 1.42, -0.539), Vector3(0.1, 0.05, 0.004), _glow(Color(0.3, 1.0, 0.5), 1.5))
	for i in 3:
		_box(self, Vector3(0.35 + i * 0.22, 1.4 + (i % 2) * 0.02, -0.63), Vector3(0.18, 0.13 + (i % 2) * 0.04, 0.2),
			_mat(Color(0.6, 0.44, 0.27).darkened(i * 0.08), 0.9))
	# Gereedschap aan haakjes: inbussleutels, tang, schroevendraaiers, reserveprops
	var handles := [Color(0.85, 0.15, 0.15), Color(0.2, 0.45, 0.95), Color(0.95, 0.75, 0.15), Color(0.15, 0.15, 0.17), Color(0.3, 0.8, 0.4)]
	for i in handles.size():
		var x := -0.85 + i * 0.12
		_cyl(self, Vector3(x, 1.0, -0.73), 0.022, 0.13, _mat(handles[i], 0.5))
		_cyl(self, Vector3(x, 0.86, -0.73), 0.006, 0.16, _mat(Color(0.75, 0.77, 0.8), 0.25, 0.9))
	# Tang
	for s in [-1.0, 1.0]:
		_box(self, Vector3(-0.15 + s * 0.03, 0.95, -0.735), Vector3(0.025, 0.2, 0.015), _mat(Color(0.9, 0.3, 0.1), 0.6), Vector3(0, 0, s * 8))
	_box(self, Vector3(-0.15, 1.08, -0.735), Vector3(0.03, 0.08, 0.016), _mat(Color(0.6, 0.62, 0.66), 0.3, 0.8))
	# Rol tape en rol soldeertin
	_torus(self, Vector3(0.12, 1.0, -0.72), 0.07, 0.035, _mat(Color(0.2, 0.2, 0.22), 0.6), Vector3(90, 0, 0))
	_torus(self, Vector3(0.32, 0.95, -0.72), 0.06, 0.03, _mat(Color(0.9, 0.85, 0.2), 0.5), Vector3(90, 0, 0))
	# Reserveprops aan een haakje
	for i in 3:
		var hold := Node3D.new()
		hold.position = Vector3(0.55 + i * 0.17, 1.0, -0.73)
		hold.rotation_degrees = Vector3(90, 0, i * 25)
		add_child(hold)
		for k in 3:
			_box(hold, Vector3(0, 0, 0), Vector3(0.14, 0.004, 0.025),
				_mat([Color(1.0, 0.35, 0.65), Color(0.3, 0.7, 1.0), Color(0.4, 0.9, 0.4)][i], 0.4), Vector3(0, k * 60, 0))


func _lamp(pos: Vector3) -> void:
	var m := _mat(Color(0.12, 0.12, 0.14), 0.4, 0.6)
	_cyl(self, pos + Vector3(0, 0.015, 0), 0.09, 0.03, m)
	var arm1 := Node3D.new()
	arm1.position = pos + Vector3(0, 0.03, 0)
	arm1.rotation_degrees = Vector3(0, 0, -25)
	add_child(arm1)
	_cyl(arm1, Vector3(0, 0.3, 0), 0.012, 0.6, m)
	var arm2 := Node3D.new()
	arm2.position = Vector3(0, 0.6, 0)
	arm2.rotation_degrees = Vector3(0, 0, -95)
	arm1.add_child(arm2)
	_cyl(arm2, Vector3(0, 0.25, 0), 0.01, 0.5, m)
	var head := Node3D.new()
	head.position = Vector3(0, 0.5, 0)
	head.rotation_degrees = Vector3(0, 0, -60)
	arm2.add_child(head)
	_cyl(head, Vector3(0, 0.06, 0), 0.05, 0.12, _mat(ORANGE.darkened(0.2), 0.5), 0.11)
	_cyl(head, Vector3(0, 0.12, 0), 0.1, 0.006, _glow(Color(1.0, 0.92, 0.75), 4.0))
	# Licht uit de lamp op de snijmat
	var spot := SpotLight3D.new()
	add_child(spot)
	spot.global_position = head.global_position if head.is_inside_tree() else pos + Vector3(0.6, 0.85, 0)
	spot.light_color = Color(1.0, 0.88, 0.7)
	spot.light_energy = 1.6
	spot.spot_range = 3.0
	spot.spot_angle = 40.0
	spot.shadow_enabled = true
	spot.look_at(Vector3(0.1, 0.0, 0.45))


func _solder_station(pos: Vector3) -> void:
	_box(self, pos + Vector3(0, 0.06, 0), Vector3(0.24, 0.12, 0.18), _mat(Color(0.14, 0.14, 0.16), 0.5))
	_box(self, pos + Vector3(0, 0.07, 0.091), Vector3(0.1, 0.045, 0.004), _glow(Color(1.0, 0.3, 0.1), 2.0))
	_cyl(self, pos + Vector3(0.06, 0.03, 0.12), 0.015, 0.012, _mat(Color(0.8, 0.1, 0.1), 0.4), -1.0, Vector3(90, 0, 0))
	# Houder met spiraal en de bout erin
	var st := pos + Vector3(-0.3, 0, 0.12)
	_cyl(self, st + Vector3(0, 0.012, 0), 0.06, 0.024, _mat(Color(0.1, 0.1, 0.11), 0.5))
	for i in 6:
		_torus(self, st + Vector3(0.0, 0.04 + i * 0.016, 0.0), 0.028, 0.006, _mat(Color(0.7, 0.72, 0.75), 0.3, 0.9))
	var iron := Node3D.new()
	iron.position = st + Vector3(0.0, 0.09, 0.0)
	iron.rotation_degrees = Vector3(-55, 30, 0)
	add_child(iron)
	_cyl(iron, Vector3(0, 0.06, 0), 0.016, 0.14, _mat(Color(0.15, 0.4, 0.9), 0.5))
	_cyl(iron, Vector3(0, -0.04, 0), 0.006, 0.08, _mat(Color(0.75, 0.75, 0.78), 0.3, 0.9), 0.003)
	# Spons
	_box(self, st + Vector3(0.12, 0.012, 0.06), Vector3(0.08, 0.024, 0.06), _mat(Color(0.9, 0.8, 0.3), 0.95))


func _clutter() -> void:
	# Tie-wraps
	var zc := [Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), Color(1.0, 0.45, 0.12)]
	for i in 7:
		_box(self, Vector3(0.68 + i * 0.022, 0.003, 0.82 - i * 0.01), Vector3(0.006, 0.004, 0.2), _mat(zc[i % 3], 0.6), Vector3(0, 12 + i * 9, 0))
	# Inbussleutel en schroevendraaier los op tafel
	var drv := Node3D.new()
	drv.position = Vector3(-0.78, 0.018, 0.78)
	drv.rotation_degrees = Vector3(0, 0, 90)
	drv.rotate_y(0.5)
	add_child(drv)
	_cyl(drv, Vector3(0, 0.0, 0), 0.018, 0.12, _mat(Color(0.85, 0.15, 0.15), 0.5))
	_cyl(drv, Vector3(0, 0.12, 0), 0.005, 0.13, _mat(Color(0.75, 0.77, 0.8), 0.25, 0.9))
	# Schroefjes in een bakje
	_cyl(self, Vector3(0.82, 0.015, 0.45), 0.07, 0.03, _mat(Color(0.75, 0.77, 0.8), 0.3, 0.8), 0.075)
	for i in 8:
		var a := i * 0.8
		_cyl(self, Vector3(0.82 + cos(a) * 0.035 * (i % 3) * 0.6, 0.032, 0.45 + sin(a) * 0.03), 0.006, 0.01, _mat(Color(0.1, 0.1, 0.12), 0.4, 0.6))
	# Rolletje soldeertin
	_cyl(self, Vector3(-0.78, 0.03, 0.42), 0.055, 0.06, _mat(Color(0.25, 0.25, 0.28), 0.5))
	_cyl(self, Vector3(-0.78, 0.03, 0.42), 0.045, 0.04, _mat(Color(0.75, 0.76, 0.8), 0.3, 0.9))


# ------------------------------------------------------------------ hulpjes

func _wood_mat() -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 32:
		var plank := y / 8
		var base := Color(0.5, 0.33, 0.19).darkened(0.08 * float(plank % 2) + rng.randf() * 0.04)
		for x in 32:
			var c := base.darkened(0.08 * sin(float(x) * 0.7 + float(plank) * 2.0 + float(y) * 0.2) + rng.randf() * 0.05)
			if y % 8 == 7:
				c = Color(0.22, 0.13, 0.07)
			img.set_pixel(x, y, c)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_scale = Vector3(6, 3, 1)
	m.roughness = 0.75
	return m


func _mat(c: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	return DroneModel.mat(c, rough, metal)


func _glow(c: Color, e: float) -> StandardMaterial3D:
	return DroneModel.mat(c, 0.3, 0.0, e)


func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return DroneModel.box(parent, pos, size, m, rot)


func _cyl(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, top_r: float = -1.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return DroneModel.cyl(parent, pos, r, h, m, rot, top_r)


func _torus(parent: Node3D, pos: Vector3, outer: float, thick: float, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return DroneModel.torus(parent, pos, outer, thick, m, rot)
