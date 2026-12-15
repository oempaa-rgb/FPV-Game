class_name TrickZone
extends Area3D
## Gebied rond een object waar een bepaalde trick extra oplevert (zie ObjectTricks).
## kind: "sign" (trick-bord voor een obstakel) of "pole" (paal: spins en orbits).

var kind: String = "sign"
var label: String = ""
var tricks: Array = []
var points: int = 300
var used: bool = false
## Paal: straal waarbinnen een rondje als Orbit telt.
var orbit_radius: float = 3.0
var orbit_acc: float = 0.0
var orbit_prev: float = INF
## Bord dat oplicht als de bonus gehaald is.
var sign_mesh: MeshInstance3D

var _inside: bool = false
var _left_at: float = -100.0


func setup(k: String, lbl: String, trick_list: Array, pts: int, shape: Shape3D) -> void:
	kind = k
	label = lbl
	tricks = trick_list
	points = pts
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(func(b: Node3D) -> void:
		if b is Drone:
			_inside = true)
	body_exited.connect(func(b: Node3D) -> void:
		if b is Drone:
			_inside = false
			_left_at = Time.get_ticks_msec() / 1000.0)


## Binnen, of net (0,6 s) naar buiten: tricks eindigen vaak net ná het object.
func is_active() -> bool:
	return _inside or Time.get_ticks_msec() / 1000.0 - _left_at < 0.6


func light_up() -> void:
	if sign_mesh == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 1.0, 0.45)
	m.emission_enabled = true
	m.emission = Color(0.3, 1.0, 0.45)
	m.emission_energy_multiplier = 2.5
	sign_mesh.material_override = m


## Doorgang (raam van een ladder) die in beide richtingen telt.
class Passage:
	extends Area3D

	var ladder_id: int = 0
	var index: int = 0
	var total: int = 1
	var level: Level
	var _z_in: float = 0.0

	func setup(size: Vector3) -> void:
		monitoring = true
		monitorable = false
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
		add_child(cs)
		body_entered.connect(func(body: Node3D) -> void:
			if body is Drone:
				_z_in = to_local(body.global_position).z)
		body_exited.connect(func(body: Node3D) -> void:
			if not (body is Drone) or not (body as Drone).armed:
				return
			var z_out := to_local(body.global_position).z
			if signf(z_out) != signf(_z_in) and _z_in != 0.0:
				level.ladder_window.emit(ladder_id, index, total)
				level.gap_cleared.emit("Ladder Window", 150))
