class_name DroneModel
extends RefCounted
## Bouwt een 3D-model van een drone uit de onderdelen (alleen visueel, geen botsing).
## Alle maten in meters, op echte schaal: een 65mm whoop is ±8 cm, een 5" freestyle ±22 cm.
##
## Stijlen (frame.style), gebaseerd op echte FPV-drones:
##   whoop      – ducts rond de props, canopy over de FC, batterij eronder (tinywhoop/cinewhoop)
##   toothpick  – superdunne carbon armen, kleine pod, batterij bovenop
##   freestyle  – true-X carbon frame, top plate op standoffs, camera-cage, GoPro bovenop, TPU-mounts
##   race       – stretched-X, laag profiel, batterij bovenop, armbeschermers
##
## Het model ligt met de voorkant richting -Z (net als de drone in het spel).

const CARBON := Color(0.06, 0.06, 0.07)
const ALU := Color(0.75, 0.77, 0.8)

static var _mats: Dictionary = {}


static func mat(c: Color, rough: float = 0.5, metal: float = 0.0, emit: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f_%.2f" % [c.to_html(), rough, metal, emit, alpha]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, alpha)
		m.roughness = rough
		m.metallic = metal
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = emit
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func carbon() -> StandardMaterial3D:
	return mat(CARBON, 0.35, 0.3)


# ------------------------------------------------------------------ primitieven

static func box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = m
	return _add(parent, bm, pos, rot)


static func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, m: Material,
		rot: Vector3 = Vector3.ZERO, top_r: float = -1.0, caps: bool = true) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_r < 0.0 else top_r
	cm.height = height
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = caps
	cm.cap_bottom = caps
	cm.material = m
	return _add(parent, cm, pos, rot)


static func sphere(parent: Node3D, pos: Vector3, radius: float, m: Material, hemi: bool = false,
		scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * (1.0 if hemi else 2.0)
	sm.is_hemisphere = hemi
	sm.radial_segments = 16
	sm.rings = 8
	sm.material = m
	var mi := _add(parent, sm, pos, Vector3.ZERO)
	mi.scale = scale
	return mi


static func torus(parent: Node3D, pos: Vector3, outer: float, thickness: float, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.outer_radius = outer
	tm.inner_radius = outer - thickness
	tm.rings = 24
	tm.ring_segments = 8
	tm.material = m
	return _add(parent, tm, pos, rot)


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ complete drone

static func build(b: DroneBuild) -> Node3D:
	var root := Node3D.new()
	root.name = "DroneModel"
	var frame := b.part("frame")
	if frame == null:
		return root
	var S := frame.size_m
	var style := frame.style if frame.style != "" else ("whoop" if frame.ducted else "freestyle")
	var props: Array[Node3D] = []

	# Eigen lak uit de garage: een kopie van het onderdeel met een andere kleur.
	frame = _repaint(frame, b.livery_color("frame"))
	frame_model(root, frame, S, b.livery_color("led"))
	var mp := motor_positions(style, S)
	var motor := _repaint(b.part("motors"), b.livery_color("motors"))
	var prop := _repaint(b.part("props"), b.livery_color("props"))
	for i in mp.size():
		var pos: Vector3 = mp[i]
		var mh := 0.0
		if motor != null:
			mh = motor_model(root, motor, pos, S)
		if prop != null:
			var pn := prop_model(root, prop, pos + Vector3(0, mh + S * 0.008, 0), S, style == "whoop", i % 2 == 1)
			props.append(pn)
	if b.part("battery") != null:
		battery_model(root, b.part("battery"), S, style)
	if b.part("camera") != null:
		var cam := b.part("camera")
		camera_model(root, cam, S, style, float(b.livery.get("cam_tilt", cam.tilt)))
	root.set_meta("props", props)
	return root


## Kopie van een onderdeel in een andere kleur (c.a == 0: gewoon het origineel).
static func _repaint(p: DronePart, c: Color) -> DronePart:
	if p == null or c.a <= 0.0:
		return p
	var q := p.duplicate() as DronePart
	q.color = c
	return q


## LED-kleur: de gekozen kleur, anders de standaard van het frame.
static func _led(led: Color, fallback: Color) -> StandardMaterial3D:
	return mat(led if led.a > 0.0 else fallback, 0.3, 0.0, 3.0)


static func motor_positions(style: String, S: float) -> Array[Vector3]:
	var a := S * 0.354
	var sx := 1.0
	var sz := 1.0
	if style == "race":
		sx = 0.85
		sz = 1.18
	var out: Array[Vector3] = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		out.append(Vector3(c.x * a * sx, S * 0.02, c.y * a * sz))
	return out


static func prop_radius(S: float, ducted: bool) -> float:
	return S * (0.185 if ducted else 0.28)


# ------------------------------------------------------------------ frames

static func frame_model(root: Node3D, f: DronePart, S: float, led: Color = Color(0, 0, 0, 0)) -> void:
	var style := f.style if f.style != "" else ("whoop" if f.ducted else "freestyle")
	match style:
		"whoop":
			_whoop_frame(root, f, S, led)
		"toothpick":
			_toothpick_frame(root, f, S, led)
		"race":
			_race_frame(root, f, S, led)
		_:
			_freestyle_frame(root, f, S, led)


static func _whoop_frame(root: Node3D, f: DronePart, S: float, led: Color) -> void:
	var duct_m := mat(f.accent, 0.45)
	var pr := prop_radius(S, true)
	var duct_r := pr + S * 0.012
	var duct_h := S * 0.13
	# Onderplaat (één stuk kunststof) die de ducts verbindt.
	box(root, Vector3(0, 0, 0), Vector3(S * 0.36, S * 0.025, S * 0.36), duct_m)
	for p in motor_positions("whoop", S):
		var pos: Vector3 = p
		cyl(root, Vector3(pos.x, duct_h * 0.45, pos.z), duct_r, duct_h, duct_m, Vector3.ZERO, -1.0, false)
		torus(root, Vector3(pos.x, duct_h * 0.9, pos.z), duct_r + S * 0.012, S * 0.02, duct_m)
		torus(root, Vector3(pos.x, 0.0, pos.z), duct_r + S * 0.008, S * 0.016, duct_m)
		# Spaken van de motorhouder
		for k in 3:
			box(root, Vector3(pos.x, 0.0, pos.z), Vector3(duct_r * 2.0, S * 0.012, S * 0.018), duct_m, Vector3(0, k * 120 + 15, 0))
	# FC-board + canopy
	box(root, Vector3(0, S * 0.03, 0), Vector3(S * 0.28, S * 0.012, S * 0.28), mat(Color(0.1, 0.35, 0.2), 0.4))
	sphere(root, Vector3(0, S * 0.035, S * 0.02), S * 0.17, mat(f.color, 0.25, 0.0, 0.0, 0.85), true, Vector3(0.85, 0.9, 1.15))
	# Rode/blauwe LED achterop
	box(root, Vector3(0, S * 0.05, S * 0.19), Vector3(S * 0.1, S * 0.015, S * 0.01), _led(led, f.color))
	if led.a > 0.0:
		# Eigen LED-kleur: ook een ring LEDs onder de ducts
		for p in motor_positions("whoop", S):
			torus(root, Vector3(p.x, -S * 0.004, p.z), duct_r + S * 0.004, S * 0.008, _led(led, f.color))


static func _toothpick_frame(root: Node3D, f: DronePart, S: float, led: Color) -> void:
	var c := carbon()
	for p in motor_positions("toothpick", S):
		var pos: Vector3 = p
		var arm_len := Vector2(pos.x, pos.z).length()
		box(root, pos * 0.5, Vector3(S * 0.045, S * 0.018, arm_len), c, Vector3(0, rad_to_deg(atan2(pos.x, pos.z)), 0))
		# Motormount-rondje
		cyl(root, Vector3(pos.x, 0, pos.z), S * 0.05, S * 0.018, c)
	box(root, Vector3(0, 0, 0), Vector3(S * 0.2, S * 0.02, S * 0.28), c)
	box(root, Vector3(0, S * 0.025, 0), Vector3(S * 0.18, S * 0.01, S * 0.18), mat(Color(0.1, 0.3, 0.6), 0.4))
	# Gekleurde pod/canopy
	sphere(root, Vector3(0, S * 0.03, -S * 0.02), S * 0.11, mat(f.color, 0.3), true, Vector3(0.9, 1.0, 1.4))
	box(root, Vector3(0, S * 0.012, S * 0.15), Vector3(S * 0.06, S * 0.01, S * 0.05), _led(led, f.color))


static func _freestyle_frame(root: Node3D, f: DronePart, S: float, led: Color) -> void:
	var c := carbon()
	var t := S * 0.022
	for p in motor_positions("freestyle", S):
		var pos: Vector3 = p
		var arm_len := Vector2(pos.x, pos.z).length() + S * 0.03
		var yaw := rad_to_deg(atan2(pos.x, pos.z))
		box(root, pos * 0.5, Vector3(S * 0.1, t, arm_len), c, Vector3(0, yaw, 0))
		cyl(root, Vector3(pos.x, 0, pos.z), S * 0.075, t, c)
		# LED-strip op de achterste armen
		if pos.z > 0:
			box(root, pos * 0.5 + Vector3(0, t * 0.7, 0), Vector3(S * 0.04, S * 0.006, arm_len * 0.6), _led(led, f.accent), Vector3(0, yaw, 0))
	# Bodemplaat en top plate op standoffs
	box(root, Vector3.ZERO, Vector3(S * 0.24, t, S * 0.44), c)
	var top_y := S * 0.15
	box(root, Vector3(0, top_y, S * 0.02), Vector3(S * 0.22, t * 0.8, S * 0.36), c)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]:
			cyl(root, Vector3(sx * S * 0.09, top_y * 0.5, sz * S * 0.14 + S * 0.02), S * 0.012, top_y, mat(f.accent, 0.25, 0.8))
	# Camera-cage (zijplaten)
	for sx in [-1.0, 1.0]:
		box(root, Vector3(sx * S * 0.075, top_y * 0.5, -S * 0.17), Vector3(t * 0.7, top_y * 0.9, S * 0.1), c)
	# FC/ESC-stack
	box(root, Vector3(0, S * 0.04, S * 0.03), Vector3(S * 0.15, S * 0.03, S * 0.15), mat(Color(0.08, 0.2, 0.45), 0.4))
	# TPU-antennemounts met antennes achterop
	for sx in [-1.0, 1.0]:
		box(root, Vector3(sx * S * 0.07, top_y * 0.7, S * 0.21), Vector3(S * 0.04, S * 0.08, S * 0.04), mat(f.color, 0.7), Vector3(-30, 0, 0))
		cyl(root, Vector3(sx * S * 0.075, top_y * 0.9, S * 0.28), S * 0.007, S * 0.16, mat(f.color, 0.6), Vector3(-55, sx * 15, 0))
	# Bumper/arm-guards in TPU
	box(root, Vector3(0, -t, 0), Vector3(S * 0.18, t * 0.6, S * 0.35), mat(f.color, 0.8))


static func _race_frame(root: Node3D, f: DronePart, S: float, led: Color) -> void:
	var c := carbon()
	var t := S * 0.02
	for p in motor_positions("race", S):
		var pos: Vector3 = p
		var arm_len := Vector2(pos.x, pos.z).length() + S * 0.02
		var yaw := rad_to_deg(atan2(pos.x, pos.z))
		box(root, pos * 0.5, Vector3(S * 0.08, t, arm_len), c, Vector3(0, yaw, 0))
		cyl(root, Vector3(pos.x, 0, pos.z), S * 0.065, t, c)
		# Gekleurde armbeschermer
		box(root, pos * 0.7 + Vector3(0, -t, 0), Vector3(S * 0.09, t * 0.8, arm_len * 0.35), mat(f.color, 0.7), Vector3(0, yaw, 0))
	box(root, Vector3.ZERO, Vector3(S * 0.18, t, S * 0.5), c)
	box(root, Vector3(0, S * 0.06, 0), Vector3(S * 0.16, t * 0.8, S * 0.42), c)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			cyl(root, Vector3(sx * S * 0.065, S * 0.03, sz * S * 0.17), S * 0.01, S * 0.06, mat(f.accent, 0.25, 0.8))
	# Gestroomlijnde neus + LED-strip
	sphere(root, Vector3(0, S * 0.04, -S * 0.22), S * 0.07, mat(f.color, 0.3), false, Vector3(1.1, 0.6, 1.6))
	box(root, Vector3(0, S * 0.075, S * 0.2), Vector3(S * 0.15, S * 0.008, S * 0.03), _led(led, f.accent))
	# Eén lange antenne recht omhoog (race-stijl)
	cyl(root, Vector3(0, S * 0.14, S * 0.22), S * 0.006, S * 0.18, mat(f.accent, 0.5))


# ------------------------------------------------------------------ motoren, props

## Bouwt één motor. Geeft de hoogte terug (om de prop erop te zetten).
static func motor_model(root: Node3D, m: DronePart, pos: Vector3, S: float) -> float:
	var r := S * 0.06 * clampf(sqrt(m.thrust_g / (S * 1000.0 * 0.3)), 0.8, 1.25)
	var h := r * 1.3
	var holder := Node3D.new()
	holder.position = pos
	root.add_child(holder)
	cyl(holder, Vector3(0, h * 0.15, 0), r * 0.95, h * 0.3, mat(Color(0.15, 0.15, 0.17), 0.5, 0.6))
	cyl(holder, Vector3(0, h * 0.62, 0), r, h * 0.65, mat(m.color, 0.25, 0.85))
	# Koelgaten/strepen op de bell
	cyl(holder, Vector3(0, h * 0.97, 0), r * 0.7, h * 0.04, mat(m.accent, 0.4, 0.3))
	for k in 6:
		box(holder, Vector3(0, h * 0.62, 0), Vector3(r * 2.02, h * 0.12, r * 0.14), mat(m.accent, 0.4, 0.2), Vector3(0, k * 30, 0))
	cyl(holder, Vector3(0, h * 1.1, 0), r * 0.15, h * 0.3, mat(ALU, 0.2, 1.0))
	return h * 1.15


## Bouwt één prop (naaf + bladen). Geeft de node terug (om te laten draaien).
static func prop_model(root: Node3D, p: DronePart, pos: Vector3, S: float, ducted: bool, reverse: bool = false) -> Node3D:
	var pr := prop_radius(S, ducted)
	var holder := Node3D.new()
	holder.position = pos
	root.add_child(holder)
	var pm := mat(p.color, 0.3, 0.0, 0.25, 0.88)
	cyl(holder, Vector3.ZERO, pr * 0.14, S * 0.02, pm)
	var n := maxi(p.blades, 2)
	for k in n:
		var a := TAU * k / n
		var blade := Node3D.new()
		blade.rotation.y = a
		holder.add_child(blade)
		var pitch := -14.0 if not reverse else 14.0
		box(blade, Vector3(pr * 0.55, 0, 0), Vector3(pr * 0.9, S * 0.005, pr * (0.26 if n <= 3 else 0.22)), pm, Vector3(pitch, 0, 0))
		# Afgeronde tip
		sphere(blade, Vector3(pr * 0.98, 0, 0), pr * 0.1, pm, false, Vector3(1.0, 0.25, 1.0))
	return holder


# ------------------------------------------------------------------ batterij, camera

## Batterijformaat uit het gewicht (lipo ≈ 2 g/cm³).
static func battery_size(b: DronePart) -> Vector3:
	var vol_cm3 := b.mass_g / 2.0
	var k := pow(vol_cm3 / 1.9, 1.0 / 3.0) / 100.0
	return Vector3(k, k * 0.95, k * 1.9)


static func battery_model(root: Node3D, b: DronePart, S: float, style: String) -> void:
	var size := battery_size(b)
	var y: float
	match style:
		"whoop":
			y = -S * 0.015 - size.y * 0.5
		"freestyle":
			y = S * 0.15 + S * 0.012 + size.y * 0.5
		"race":
			y = S * 0.07 + size.y * 0.5
		_:
			y = S * 0.02 + size.y * 0.5
	var holder := Node3D.new()
	holder.position = Vector3(0, y, S * 0.02)
	root.add_child(holder)
	battery_pack(holder, b, size, S)


static func battery_pack(holder: Node3D, b: DronePart, size: Vector3, S: float) -> void:
	box(holder, Vector3.ZERO, size, mat(b.color, 0.35))
	# Label en celnaden
	box(holder, Vector3(0, size.y * 0.5 + 0.0002, 0), Vector3(size.x * 0.8, 0.0004, size.z * 0.5), mat(Color(0.95, 0.95, 0.95), 0.6))
	for c in b.cells - 1:
		var x := -size.x * 0.5 + (c + 1) * size.x / b.cells
		box(holder, Vector3(x, 0, 0), Vector3(size.x * 0.02, size.y * 1.01, size.z * 1.01), mat(b.color.darkened(0.4), 0.5))
	# Strap
	box(holder, Vector3(0, 0, 0), Vector3(size.x * 1.06, size.y * 1.06, size.z * 0.12), mat(Color(0.08, 0.08, 0.08), 0.8))
	# Kabels + connector (geel XT/BT)
	for sx in [-0.15, 0.15]:
		cyl(holder, Vector3(size.x * sx, 0, size.z * 0.5 + size.z * 0.08), size.x * 0.05, size.z * 0.16,
			mat(Color(0.8, 0.1, 0.1) if sx < 0 else Color(0.05, 0.05, 0.05), 0.5), Vector3(90, 0, 0))
	box(holder, Vector3(0, 0, size.z * 0.5 + size.z * 0.18), Vector3(size.x * 0.4, size.y * 0.3, size.z * 0.08), mat(Color(1.0, 0.8, 0.1), 0.4))


## Camera-afmeting uit het gewicht.
static func camera_side(c: DronePart) -> float:
	return pow(c.mass_g / 1.5, 1.0 / 3.0) / 100.0


static func camera_model(root: Node3D, c: DronePart, S: float, style: String, tilt: float = -999.0) -> void:
	if tilt < -900.0:
		tilt = c.tilt
	var side := camera_side(c)
	var holder := Node3D.new()
	var y := S * 0.05
	var z := -S * 0.17
	match style:
		"whoop":
			y = S * 0.07
			z = -S * 0.12
		"freestyle":
			y = S * 0.08
			z = -S * 0.17
		"race":
			y = S * 0.04
			z = -S * 0.2
		"toothpick":
			y = S * 0.045
			z = -S * 0.13
	if c.style == "hd":
		# Actiecamera bovenop (GoPro-stijl), plus een kleine FPV-cam vooraan.
		y = S * 0.17 + side * 0.5 if style == "freestyle" else S * 0.1 + side * 0.5
		z = -S * 0.12
	holder.position = Vector3(0, y, z)
	holder.rotation_degrees.x = tilt
	root.add_child(holder)
	camera_body(holder, c, side)
	if c.style == "hd":
		var fpv := Node3D.new()
		fpv.position = Vector3(0, S * 0.08 if style == "freestyle" else S * 0.04, -S * 0.17)
		fpv.rotation_degrees.x = tilt
		root.add_child(fpv)
		var small := DronePart.make({style = "fpv", color = Color(0.1, 0.1, 0.12), mass_g = 1.5})
		camera_body(fpv, small, camera_side(small) * 1.4)


static func camera_body(holder: Node3D, c: DronePart, side: float) -> void:
	if c.style == "hd":
		box(holder, Vector3.ZERO, Vector3(side * 1.4, side * 1.0, side * 0.75), mat(c.color, 0.6))
		cyl(holder, Vector3(side * 0.3, 0, -side * 0.45), side * 0.28, side * 0.2, mat(Color(0.1, 0.1, 0.1), 0.3), Vector3(90, 0, 0))
		cyl(holder, Vector3(side * 0.3, 0, -side * 0.56), side * 0.2, side * 0.04, mat(Color(0.2, 0.35, 0.8), 0.05, 0.8, 0.6), Vector3(90, 0, 0))
		box(holder, Vector3(-side * 0.4, side * 0.51, 0), Vector3(side * 0.25, side * 0.04, side * 0.2), mat(Color(1, 0.1, 0.1), 0.4, 0.0, 2.0))
		return
	box(holder, Vector3.ZERO, Vector3(side, side, side * 0.9), mat(c.color, 0.5))
	cyl(holder, Vector3(0, 0, -side * 0.6), side * 0.38, side * 0.45, mat(Color(0.08, 0.08, 0.09), 0.4), Vector3(90, 0, 0))
	cyl(holder, Vector3(0, 0, -side * 0.84), side * 0.3, side * 0.03, mat(Color(0.25, 0.4, 0.9), 0.05, 0.8, 0.6), Vector3(90, 0, 0))


# ------------------------------------------------------------------ losse onderdelen (garage)

## Model van één onderdeel, voor de garage-plaatjes. Rond de oorsprong.
static func part_model(p: DronePart) -> Node3D:
	var root := Node3D.new()
	match p.slot:
		"frame":
			frame_model(root, p, p.size_m)
		"motors":
			var S := _size_for_class(p.size_class)
			motor_model(root, p, Vector3.ZERO, S)
		"props":
			var S := _size_for_class(p.size_class)
			var ducted := p.size_class in ["65", "75"]
			var pr := prop_model(root, p, Vector3.ZERO, S, ducted)
			pr.rotation_degrees.x = 0.0
		"battery":
			var holder := Node3D.new()
			root.add_child(holder)
			battery_pack(holder, p, battery_size(p), 0.1)
			holder.rotation_degrees.y = 90.0
		"camera":
			var holder := Node3D.new()
			root.add_child(holder)
			camera_body(holder, p, camera_side(p))
			holder.rotation_degrees.y = 200.0
	return root


static func _size_for_class(sc: String) -> float:
	match sc:
		"65":
			return 0.085
		"75":
			return 0.1
		"3in":
			return 0.14
		"5in":
			return 0.22
	return 0.1


## Bounding box van alle meshes onder `node` (in de ruimte van `node`).
static func local_aabb(node: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		for child in n.get_children():
			if child is Node3D:
				var cxf: Transform3D = xf * (child as Node3D).transform
				if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
					var box_aabb: AABB = cxf * (child as MeshInstance3D).mesh.get_aabb()
					if first:
						result = box_aabb
						first = false
					else:
						result = result.merge(box_aabb)
				stack.append([child, cxf])
	return result
