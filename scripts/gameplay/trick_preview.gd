class_name TrickPreview
extends Node3D
## Trick School: korte "video" van de trick. Een demodrone vliegt het gate-pad door de arena,
## een camera volgt hem schuin van achteren. Met slow = true op ongeveer 35% van de snelheid.
## Je eigen drone staat zolang stil; na afloop (of LB / Enter) krijg je de besturing terug.

signal finished

const SPEED := 8.0  # eenheden per seconde (× s) bij normale snelheid
const SLOW := 0.35

var path: TrickPath
var drone: Drone
var slow := false

var _pts: PackedVector3Array = []
var _atts: Array[Quaternion] = []
var _len: Array[float] = []
var _total := 0.0
var _d := 0.0
var _demo: Node3D
var _cam: Camera3D
var _cam_pos := Vector3.ZERO
var _label: Label
var _layer: CanvasLayer
var _was_input := true
var _lb_was := true
var _done := false


func _ready() -> void:
	var s := path.s
	# Route: aanloop vóór de eerste gate, alle gates, en een stukje uitloop
	var g0: Transform3D = path.gates[0].xf
	_pts.append(g0.origin + g0.basis.z * 5.0 * s)
	_atts.append(Quaternion(path.gates[0].att as Basis))
	for g in path.gates:
		_pts.append((g.xf as Transform3D).origin)
		_atts.append(Quaternion(g.att as Basis))
	var gl: Transform3D = path.gates.back().xf
	_pts.append(gl.origin - gl.basis.z * 3.0 * s)
	_atts.append(Quaternion(path.gates.back().att as Basis))
	_len.append(0.0)
	for i in range(1, _pts.size()):
		_total += _pts[i].distance_to(_pts[i - 1])
		_len.append(_total)
	# Demodrone: lichtgevend frame met een oranje neus en gele bovenvin
	_demo = Node3D.new()
	add_child(_demo)
	var gs := 0.6 * s
	var body := _mat(Color(0.75, 0.95, 1.0), 1.4)
	_box(_demo, Vector3.ZERO, Vector3(0.5, 0.1, 0.6) * gs, body)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(_demo, Vector3(sx * 0.42, 0.04, sz * 0.42) * gs, Vector3(0.36, 0.02, 0.36) * gs, body)
	_box(_demo, Vector3(0, 0.02, -0.42) * gs, Vector3(0.18, 0.12, 0.3) * gs, _mat(Color(1.0, 0.5, 0.1), 2.0))
	_box(_demo, Vector3(0, 0.16, 0.05) * gs, Vector3(0.06, 0.24, 0.3) * gs, _mat(Color(1.0, 0.9, 0.2), 2.0))
	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	_place(0.0)
	_cam.global_position = _cam_pos
	_cam.current = true
	_was_input = drone.input_enabled
	drone.input_enabled = false
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_label = UI.label(("SLOW-MO PREVIEW" if slow else "PREVIEW") + "  ·  LB = skip", 15, UI.YELLOW, 3)
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = -220
	_label.offset_right = 220
	_label.offset_top = -100
	_label.offset_bottom = -76
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_label)


func _process(delta: float) -> void:
	if _done:
		return
	var lb := Calibration.menu_click_pressed()
	if (lb and not _lb_was) or Input.is_action_just_pressed("ui_accept"):
		stop()
		return
	_lb_was = lb
	# Rustig op gang komen en aan het eind uitlopen
	var k := _d / maxf(_total, 0.01)
	var spk := clampf(0.35 + k * 4.0, 0.35, 1.0) * clampf((1.0 - k) * 6.0 + 0.3, 0.3, 1.0)
	_d += delta * SPEED * path.s * (SLOW if slow else 1.0) * spk
	if _d >= _total:
		stop()
		return
	_place(delta)


## Demodrone op afstand _d langs de route, camera er schuin achter.
func _place(delta: float) -> void:
	var i := 1
	while i < _len.size() - 1 and _len[i] < _d:
		i += 1
	var seg := maxf(_len[i] - _len[i - 1], 0.001)
	var u := clampf((_d - _len[i - 1]) / seg, 0.0, 1.0)
	var p0 := _pts[maxi(i - 2, 0)]
	var p1 := _pts[i - 1]
	var p2 := _pts[i]
	var p3 := _pts[mini(i + 1, _pts.size() - 1)]
	var p := _catmull(p0, p1, p2, p3, u)
	var q := _atts[i - 1].slerp(_atts[i], u)
	_demo.global_transform = Transform3D(Basis(q), p)
	var dir := (p2 - p1).normalized()
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.2:
		flat = Vector3(0, 0, -1)
	flat = flat.normalized()
	var right := flat.cross(Vector3.UP).normalized()
	var want := p - flat * 3.6 * path.s + Vector3.UP * 1.4 * path.s + right * 1.6 * path.s
	_cam_pos = want if delta == 0.0 else _cam_pos.lerp(want, clampf(delta * 4.0, 0.0, 1.0))
	if _cam:
		_cam.global_position = _cam_pos
		if _cam_pos.distance_to(p) > 0.01:
			_cam.look_at(p, Vector3.UP)


func stop() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(drone):
		drone.input_enabled = _was_input
		if drone.camera:
			drone.camera.current = true
	finished.emit()
	queue_free()


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _mat(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
