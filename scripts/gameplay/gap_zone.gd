class_name GapZone
extends Area3D
## Een "gap" zoals in Tony Hawk: vlieg erdoorheen voor bonuspunten.
## Telt pas als je er aan de voorkant in gaat en er aan de achterkant uit komt.

signal gap_cleared(gap_name: String, points: int)

var gap_name: String = "Gap"
var points: int = 500
var _entered_at: Dictionary = {}  # body -> lokale z bij binnenkomst
var _size := Vector3.ONE
## Hoe krap was de laatst gehaalde gap? (kleinste opening / dronegrootte; laag = krap)
static var last_ratio: float = 99.0
## Hoe dicht bij het midden (0 = precies midden, 1 = rand)
static var last_offset: float = 0.0


func setup(n: String, pts: int, size: Vector3, show_hint: bool = true) -> void:
	gap_name = n
	points = pts
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_size = size
	cs.shape = box
	add_child(cs)
	if show_hint:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.1, 0.07)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.material = mat
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node3D) -> void:
	if body is Drone:
		_entered_at[body] = to_local(body.global_position).z


func _on_exit(body: Node3D) -> void:
	if not (body is Drone) or not _entered_at.has(body):
		return
	var z_in: float = _entered_at[body]
	_entered_at.erase(body)
	var z_out := to_local(body.global_position).z
	# Level loopt richting -Z: binnen aan de +Z kant, buiten aan de -Z kant.
	if z_in > 0.0 and z_out < 0.0 and (body as Drone).armed:
		var d := body as Drone
		last_ratio = minf(_size.x, _size.y) / maxf(d.build.size_m(), 0.01)
		var lp := to_local(d.global_position)
		last_offset = maxf(absf(lp.x) / (_size.x * 0.5), absf(lp.y) / (_size.y * 0.5))
		gap_cleared.emit(gap_name, points)
