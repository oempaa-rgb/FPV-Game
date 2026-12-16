class_name Monkey
extends Node3D
## Aap die op een tak zit en stenen naar de drone gooit.
## - Gooit alleen als hij je ziet (geen muur ertussen) en je nog vóór hem vliegt.
## - Mikt op waar je straks bent (snelheid wordt meegerekend), dus blijf bewegen!
## - Geraakt = crash. Rakelings ontweken = "Stone Dodge" punten.

var s: float = 1.0
var level: Level
var rng_seed: int = 0
var throw_interval: float = 3.0
var reach: float = 20.0  # whoop-meters

var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _anim: float = 0.0
var _drone: Drone
var _body: Node3D
var _arm: Node3D
var _head: Node3D
var _tail: Node3D
var _stone_in_hand: MeshInstance3D
var _ray := PhysicsRayQueryParameters3D.new()

static var _mats: Dictionary = {}


func _ready() -> void:
	_rng.seed = rng_seed
	_t = _rng.randf_range(0.8, throw_interval)
	_build()


func _m(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := c.to_html() + str(glow)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


func _ball(parent: Node3D, pos: Vector3, size: Vector3, c: Color, glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 10
	sm.rings = 5
	sm.material = _m(c, glow)
	mi.mesh = sm
	mi.position = pos * s
	mi.scale = size * s
	parent.add_child(mi)
	return mi


func _build() -> void:
	var fur := Color("5a3a22")
	var face := Color("c89a72")
	_body = Node3D.new()
	add_child(_body)
	_ball(_body, Vector3(0, 0.22, 0), Vector3(0.34, 0.4, 0.3), fur)
	_ball(_body, Vector3(0, 0.2, 0.1), Vector3(0.22, 0.28, 0.14), face)  # buik
	# Benen (gehurkt)
	for sx in [-1.0, 1.0]:
		_ball(_body, Vector3(sx * 0.13, 0.06, 0.08), Vector3(0.14, 0.12, 0.22), fur)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.5, 0.02) * s
	_body.add_child(_head)
	_ball(_head, Vector3.ZERO, Vector3(0.28, 0.26, 0.26), fur)
	_ball(_head, Vector3(0, -0.03, 0.1), Vector3(0.2, 0.16, 0.12), face)
	for sx in [-1.0, 1.0]:
		_ball(_head, Vector3(sx * 0.15, 0.03, 0), Vector3(0.1, 0.12, 0.05), face)  # oren
		_ball(_head, Vector3(sx * 0.06, 0.04, 0.13), Vector3(0.05, 0.05, 0.03), Color(1.0, 0.75, 0.2), 4.0)  # ogen
	# Staart (krul)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.08, -0.15) * s
	_body.add_child(_tail)
	for k in 6:
		var a := k * 0.5
		_ball(_tail, Vector3(0, -0.05 + sin(a) * 0.12, -0.05 - k * 0.06 + cos(a) * 0.02), Vector3(0.05, 0.05, 0.08), fur)
	# Gooi-arm (rechts) en gewone arm (links)
	_ball(_body, Vector3(-0.2, 0.25, 0.05), Vector3(0.08, 0.3, 0.08), fur)
	_arm = Node3D.new()
	_arm.position = Vector3(0.2, 0.38, 0) * s
	_body.add_child(_arm)
	_ball(_arm, Vector3(0, -0.12, 0), Vector3(0.08, 0.3, 0.08), fur)
	_stone_in_hand = _ball(_arm, Vector3(0, -0.28, 0.02), Vector3(0.12, 0.11, 0.12), Color(0.55, 0.52, 0.48))


func _process(delta: float) -> void:
	_anim += delta
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_tree().get_first_node_in_group("drone") as Drone
	# Hoofd en lijf draaien naar de drone, en wat gewiebel.
	_body.position.y = absf(sin(_anim * 3.0)) * 0.03 * s
	_tail.rotation.x = sin(_anim * 2.0) * 0.3
	if _drone == null:
		return
	# In de ruimte van de ouder rekenen: het segment kan in een bocht gedraaid staan.
	var par := get_parent() as Node3D
	var to := (par.to_local(_drone.global_position) - position) if par != null else (_drone.global_position - global_position)
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > 0.01:
		var yaw := atan2(flat.x, flat.z) - rotation.y
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, 1.0 - exp(-delta * 5.0))
	var in_front := to.z > -0.5 * s
	var close := to.length() < reach * s
	if not (_drone.armed and in_front and close):
		_arm.rotation.x = lerpf(_arm.rotation.x, 0.0, 1.0 - exp(-delta * 6.0))
		_t = maxf(_t, 0.6)
		return
	_t -= delta
	# Uithalen: arm naar achteren in de laatste halve seconde.
	var windup := clampf(1.0 - _t / 0.5, 0.0, 1.0)
	_arm.rotation.x = -windup * 2.4
	_stone_in_hand.visible = true
	if _t <= 0.0:
		_t = throw_interval * _rng.randf_range(0.8, 1.25)
		if _can_see():
			_throw()


func _can_see() -> bool:
	var space := get_world_3d().direct_space_state
	_ray.from = global_position + Vector3(0, 0.5 * s, 0)
	_ray.to = _drone.global_position
	_ray.exclude = [_drone.get_rid()]
	return space.intersect_ray(_ray).is_empty()


func _throw() -> void:
	_arm.rotation.x = 1.2
	var start := _stone_in_hand.global_position
	var g := Vector3(0, -6.0 * s, 0)
	var spd := 9.0 * s
	# Voorspel waar de drone is als de steen aankomt (twee keer bijschaven).
	var target := _drone.global_position
	var t := start.distance_to(target) / spd
	for i in 2:
		target = _drone.global_position + _drone.linear_velocity * t * 0.85
		t = clampf(start.distance_to(target) / spd, 0.15, 3.0)
	var vel := (target - start) / t - 0.5 * g * t
	var stone := Stone.new()
	stone.s = s
	stone.level = level
	stone.vel = vel
	stone.gravity = g
	stone.drone = _drone
	stone.position = start
	level.add_child(stone)
	Sound.play("monkey", _rng.randf_range(0.9, 1.15))


## Gegooide steen: vliegt ballistisch, raakt de drone of spat uiteen op een muur.
class Stone:
	extends Node3D

	var s: float = 1.0
	var level: Level
	var vel := Vector3.ZERO
	var gravity := Vector3.ZERO
	var drone: Drone
	var life: float = 4.0
	var min_dist: float = 1e9
	var dodged: bool = false
	var _ray := PhysicsRayQueryParameters3D.new()
	var _mesh: MeshInstance3D

	func _ready() -> void:
		_mesh = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.1 * s
		sm.height = 0.18 * s
		sm.radial_segments = 6
		sm.rings = 3
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.6, 0.56, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.2)
		m.emission_energy_multiplier = 1.6  # gloed, zodat je hem ziet aankomen
		sm.material = m
		_mesh.mesh = sm
		add_child(_mesh)

	func _physics_process(dt: float) -> void:
		life -= dt
		if life <= 0.0:
			queue_free()
			return
		var from := global_position
		vel += gravity * dt
		var to := from + vel * dt
		_mesh.rotation += Vector3(7, 5, 3) * dt
		# Drone geraakt?
		if drone != null and is_instance_valid(drone):
			var hit_r := 0.1 * s + drone.build.size_m() * 0.7
			var d := _seg_dist(drone.global_position, from, to)
			if d < hit_r and drone.armed:
				drone.hit(vel.normalized() + Vector3.UP * 0.2, 2.5 * s, "steen van een aap")
				queue_free()
				return
			# Rakelings gemist?
			min_dist = minf(min_dist, d)
			var dd := drone.global_position.distance_to(to)
			if not dodged and min_dist < 1.0 * s and dd > min_dist + 0.6 * s and drone.armed:
				dodged = true
				level.gap_cleared.emit("Stone Dodge", 200)
		# Muur geraakt?
		_ray.from = from
		_ray.to = to
		if drone != null and is_instance_valid(drone):
			_ray.exclude = [drone.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			queue_free()
			return
		global_position = to

	static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0:
			t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return p.distance_to(a + ab * t)
