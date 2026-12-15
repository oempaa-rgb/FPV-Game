class_name RaceGate
extends Area3D
## Race-gate voor de race-modus in vrije maps. Vlieg ze in volgorde door (richting maakt niet uit).
## De volgende gate licht groen op, de gate daarna geel; gehaalde gates worden grijs.

signal passed(gate: RaceGate)

var index: int = 0
var size := Vector2(2, 2)
var _frame: Array[MeshInstance3D] = []
var _z_in: float = 0.0
var _label: Label3D

static var _mats: Dictionary = {}


func setup(idx: int, gate_size: Vector2, thickness: float) -> void:
	index = idx
	size = gate_size
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(size.x * 0.95, size.y * 0.95, thickness * 4.0)
	cs.shape = b
	add_child(cs)
	var t := thickness
	for part in [[Vector3(0, size.y * 0.5, 0), Vector3(size.x + t, t, t)], [Vector3(0, -size.y * 0.5, 0), Vector3(size.x + t, t, t)],
			[Vector3(-size.x * 0.5, 0, 0), Vector3(t, size.y, t)], [Vector3(size.x * 0.5, 0, 0), Vector3(t, size.y, t)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		mi.mesh = bm
		mi.position = part[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_frame.append(mi)
	_label = Label3D.new()
	_label.text = str(idx + 1)
	_label.font_size = 64
	_label.pixel_size = size.y * 0.004
	_label.outline_size = 10
	_label.position = Vector3(0, size.y * 0.5 + size.y * 0.15, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)
	set_state("later")
	body_entered.connect(func(body: Node3D) -> void:
		if body is Drone:
			_z_in = to_local(body.global_position).z)
	body_exited.connect(func(body: Node3D) -> void:
		if body is Drone and signf(to_local(body.global_position).z) != signf(_z_in):
			passed.emit(self))


static func _mat(c: Color, e: float) -> StandardMaterial3D:
	var key := c.to_html() + str(e)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = e > 0.0
		m.emission = c
		m.emission_energy_multiplier = e
		_mats[key] = m
	return _mats[key]


## state: "next" (groen), "after" (geel), "later" (blauw, zwak), "done" (grijs)
func set_state(state: String) -> void:
	var m: StandardMaterial3D
	match state:
		"next":
			m = _mat(Color(0.25, 1.0, 0.4), 4.0)
		"after":
			m = _mat(Color(1.0, 0.85, 0.2), 1.6)
		"done":
			m = _mat(Color(0.3, 0.3, 0.33), 0.0)
		_:
			m = _mat(Color(0.25, 0.55, 1.0), 0.8)
	for mi in _frame:
		mi.material_override = m
	_label.modulate = m.albedo_color
	_label.visible = state != "done"
