class_name BirdFlock
extends Node3D
## Een zwerm vogels die rondjes vliegt (cirkel of ovaal), met klapperende vleugels.
## Vlieg mee in de zwerm voor de doorlopende trick "Bird Buddy".
## Duiven (perched = true) zitten eerst stil en vliegen op als de drone dichtbij komt.
##
## Alle maten in wereld-eenheden (dus al met de levelschaal vermenigvuldigd).

var kind: String = "crow"  # crow, gull, pigeon, starling, swan, parrot, eagle, swallow, flamingo, dove
var center := Vector3.ZERO
var radius := Vector2(10, 10)  # x- en z-straal van het ovaal
var height := Vector2(10, 14)  # min/max vlieghoogte
var speed: float = 6.0
var count: int = 10
var bird_size: float = 0.4
var perched: bool = false
var perch_points: Array[Vector3] = []
var startle_radius: float = 4.0

var birds: Array[Dictionary] = []
var _t: float = 0.0
var _drone: Node3D
var _rng := RandomNumberGenerator.new()

static var _mesh_cache: Dictionary = {}

## Vogels kijken ~10x per seconde vooruit met een straal: zit er een muur, dak of
## schoorsteen in de weg, dan buigen ze af (omhoog en langs de muur).
const RAY_INTERVAL := 0.1
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	_rng.seed = hash(kind) + count
	for i in count:
		var b := _make_bird()
		add_child(b.node)
		b.phase = _rng.randf() * TAU
		b.u = float(i) / count * TAU + _rng.randf_range(-0.2, 0.2)
		b.off = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		var fr: Vector2 = _spec("flap", Vector2(9, 13))
		b.flap = _rng.randf_range(fr.x, fr.y)
		b.state = "perched" if perched and i < perch_points.size() else "fly"
		if b.state == "perched":
			b.pos = perch_points[i]
			b.node.position = b.pos
			b.node.rotation.y = _rng.randf() * TAU
		else:
			b.pos = _path_pos(b.u, b.off)
		b.vel = Vector3.ZERO
		b.avoid = Vector3.ZERO
		b.ray_t = _rng.randf() * RAY_INTERVAL
		birds.append(b)


## Per soort: lijf-grootte, spanwijdte, vleugelslag (min/max) en of hij zweeft.
const SPECIES := {
	"gull": {size = 1.4, span = 1.05, flap = Vector2(5, 7), glide = true},
	"swan": {size = 2.0, span = 1.2, flap = Vector2(3.5, 4.5), glide = false, neck = 0.45},
	"eagle": {size = 2.3, span = 1.5, flap = Vector2(2.5, 3.5), glide = true},
	"parrot": {size = 0.9, span = 0.8, flap = Vector2(11, 14), glide = false},
	"swallow": {size = 0.6, span = 1.0, flap = Vector2(14, 18), glide = false},
	"flamingo": {size = 1.6, span = 1.0, flap = Vector2(4.5, 6), glide = false, neck = 0.6, legs = true},
	"dove": {size = 0.9, span = 0.8, flap = Vector2(9, 12), glide = false},
}


func _spec(key: String, def: Variant) -> Variant:
	return SPECIES.get(kind, {}).get(key, def)


func _colors() -> Array:
	match kind:
		"swan":
			return [Color(0.97, 0.97, 0.99), Color(0.9, 0.9, 0.93), Color(1.0, 0.45, 0.1)]
		"eagle":
			return [Color(0.32, 0.2, 0.1), Color(0.22, 0.14, 0.08), Color(1.0, 0.8, 0.1)]
		"parrot":
			return [Color(0.1, 0.75, 0.25), [Color(0.9, 0.12, 0.1), Color(0.1, 0.4, 1.0), Color(1.0, 0.8, 0.1)][_rng.randi() % 3], Color(1.0, 0.85, 0.2)]
		"swallow":
			return [Color(0.08, 0.12, 0.3), Color(0.05, 0.08, 0.22), Color(0.85, 0.35, 0.2)]
		"flamingo":
			return [Color(1.0, 0.5, 0.6), Color(1.0, 0.38, 0.5), Color(0.15, 0.12, 0.12)]
		"dove":
			return [Color(0.98, 0.98, 1.0), Color(0.88, 0.9, 0.95), Color(1.0, 0.7, 0.5)]
		"gull":
			return [Color(0.85, 0.86, 0.9), Color(0.35, 0.36, 0.4), Color(1.0, 0.75, 0.2)]
		"pigeon":
			return [Color(0.42, 0.44, 0.52), Color(0.3, 0.32, 0.4), Color(0.9, 0.5, 0.2)]
		"starling":
			return [Color(0.12, 0.12, 0.18), Color(0.2, 0.25, 0.45), Color(0.9, 0.8, 0.2)]
	return [Color(0.06, 0.06, 0.08), Color(0.1, 0.1, 0.14), Color(0.25, 0.25, 0.25)]


func _mat(c: Color) -> StandardMaterial3D:
	var key := "bird_" + c.to_html()
	if not _mesh_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Een beetje eigen gloed, anders zie je ze 's nachts niet.
		m.emission_enabled = true
		m.emission = c.lightened(0.3)
		m.emission_energy_multiplier = 0.35
		_mesh_cache[key] = m
	return _mesh_cache[key]


func _mesh(shape: String, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh: PrimitiveMesh
	if shape == "sphere":
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		mesh = sm
	else:
		mesh = BoxMesh.new()
	mesh.material = _mat(c)
	mi.mesh = mesh
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _eye_mat() -> StandardMaterial3D:
	var key := "eye_" + kind
	if not _mesh_cache.has(key):
		var m := StandardMaterial3D.new()
		var c := Color(1.0, 0.15, 0.1) if kind == "crow" else Color(1.0, 0.85, 0.3)
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 4.0
		_mesh_cache[key] = m
	return _mesh_cache[key]


func _make_bird() -> Dictionary:
	var col: Array = _colors()
	var S := bird_size * float(_spec("size", 1.0))
	var root := Node3D.new()
	var body := _mesh("sphere", Vector3(0.28, 0.24, 0.75) * S, col[0])
	root.add_child(body)
	var head := _mesh("sphere", Vector3(0.2, 0.2, 0.22) * S, col[0])
	head.position = Vector3(0, 0.06, -0.42) * S
	root.add_child(head)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.035 * S
		em.height = 0.07 * S
		em.radial_segments = 6
		em.rings = 3
		em.material = _eye_mat()
		eye.mesh = em
		eye.position = Vector3(side * 0.08, 0.1, -0.48) * S
		root.add_child(eye)
	var beak := _mesh("box", Vector3(0.05, 0.05, 0.14) * S, col[2])
	beak.position = Vector3(0, 0.04, -0.58) * S
	root.add_child(beak)
	var tail := _mesh("box", Vector3(0.22, 0.03, 0.3) * S, col[1])
	tail.position = Vector3(0, 0.0, 0.45) * S
	root.add_child(tail)
	var wings: Array[Node3D] = []
	var span: float = _spec("span", 0.75)
	# Lange hals (zwaan, flamingo) en poten (flamingo) – steken naar voren/achteren
	var neck: float = _spec("neck", 0.0)
	if neck > 0.0:
		var nk := _mesh("box", Vector3(0.07, 0.07, neck) * S, col[0])
		nk.position = Vector3(0, 0.08, -0.38 - neck * 0.5) * S
		root.add_child(nk)
		head.position = Vector3(0, 0.1, -0.42 - neck) * S
		beak.position = Vector3(0, 0.08, -0.58 - neck) * S
		for c in root.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh and c != body and c != head:
				c.position.z -= neck * S
	if _spec("legs", false):
		var lg := _mesh("box", Vector3(0.04, 0.04, 0.7) * S, col[0].darkened(0.2))
		lg.position = Vector3(0, -0.02, 0.7) * S
		root.add_child(lg)
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.1, 0.05, -0.05) * S
		root.add_child(pivot)
		var w := _mesh("box", Vector3(span, 0.025, 0.32) * S, col[1])
		w.position = Vector3(side * span * 0.5, 0, 0.02) * S
		pivot.add_child(w)
		var tip := _mesh("box", Vector3(span * 0.45, 0.02, 0.2) * S, col[0])
		tip.position = Vector3(side * span * 1.15, 0, 0.06) * S
		pivot.add_child(tip)
		pivot.set_meta("side", side)
		wings.append(pivot)
	return {node = root, wings = wings}


func _path_pos(u: float, off: Vector3) -> Vector3:
	var r := radius + Vector2(off.x, off.z) * bird_size * 6.0
	var y := lerpf(height.x, height.y, 0.5 + 0.5 * sin(u * 2.0 + off.y * 3.0))
	return center + Vector3(cos(u) * r.x, y - center.y, sin(u) * r.y)


func _process(delta: float) -> void:
	_t += delta
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_tree().get_first_node_in_group("drone") as Node3D
	var avg_r := (radius.x + radius.y) * 0.5
	for b in birds:
		var node: Node3D = b.node
		var flapping := true
		match b.state:
			"perched":
				flapping = false
				# Af en toe pikken / koppie draaien
				node.rotation.x = maxf(0.0, sin(_t * 2.0 + b.phase) - 0.85) * 2.0
				if _drone != null and _drone.global_position.distance_to(b.pos) < startle_radius:
					b.state = "startle"
					b.timer = 0.0
					var away: Vector3 = (b.pos - _drone.global_position)
					away.y = 0.0
					b.vel = (away.normalized() + Vector3.UP * 1.2).normalized() * speed * 0.8
			"startle":
				b.timer += delta
				b.vel += Vector3.UP * delta * speed * 0.3 + b.avoid * delta * 3.0
				b.pos += b.vel * delta
				if b.timer > 1.6:
					b.state = "join"
					b.u = atan2(b.pos.z - center.z, b.pos.x - center.x)
			"join", "fly":
				b.u += speed / avg_r * delta
				var target := _path_pos(b.u, b.off + Vector3(sin(_t * 0.3 + b.phase), sin(_t * 0.5 + b.phase), cos(_t * 0.4 + b.phase)) * 0.3)
				var k := 3.0 if b.state == "fly" else 1.2
				var desired: Vector3 = (target - b.pos) * k + b.avoid
				b.vel = b.vel.lerp(desired, 1.0 - exp(-delta * 3.0))
				b.pos += b.vel * delta
				if b.state == "join" and b.pos.distance_to(target) < bird_size * 4.0:
					b.state = "fly"
		if b.state != "perched":
			_avoid_walls(b, delta)
		node.position = b.pos
		var vel: Vector3 = b.vel
		if b.state != "perched" and vel.length() > 0.05:
			var fwd := vel.normalized()
			if absf(fwd.dot(Vector3.UP)) < 0.98:
				node.look_at(node.position + fwd, Vector3.UP)
		# Vleugels
		var flap := 0.0
		if flapping:
			var glide: bool = _spec("glide", false) and sin(_t * 0.7 + b.phase) > -0.2
			if glide:
				flap = deg_to_rad(8.0)
			else:
				flap = sin(_t * float(b.flap) + float(b.phase)) * deg_to_rad(45.0)
		else:
			flap = deg_to_rad(-75.0)  # gevouwen
		for w: Node3D in b.wings:
			w.rotation.z = flap * float(w.get_meta("side"))


## Kijk vooruit; bij een obstakel een ontwijk-stuur opbouwen en nooit door de muur heen schuiven.
func _avoid_walls(b: Dictionary, delta: float) -> void:
	var vel: Vector3 = b.vel
	var spd := vel.length()
	b.avoid = (b.avoid as Vector3) * exp(-delta * 1.5)
	if spd < 0.05:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var dir := vel / spd
	var look := maxf(speed * 1.3, bird_size * 5.0)
	b.ray_t -= delta
	if b.ray_t <= 0.0:
		b.ray_t = RAY_INTERVAL
		var hit := _cast(space, b.pos, b.pos + dir * look)
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			var closeness: float = 1.0 - b.pos.distance_to(hit.position) / look
			# Langs de muur glijden + ervan weg + omhoog.
			var slide: Vector3 = dir - n * dir.dot(n)
			var steer: Vector3 = slide * 0.6 + n * 0.9 + Vector3.UP * 0.6
			b.avoid = steer.normalized() * speed * (1.5 + 3.0 * closeness)
	# Harde check voor deze stap (pos is al verplaatst): nooit door geometrie heen.
	var step := vel * delta
	var prev: Vector3 = b.pos - step
	var near := _cast(space, prev, b.pos + dir * bird_size * 0.6)
	if not near.is_empty():
		var n2: Vector3 = near.normal
		b.vel = vel - n2 * vel.dot(n2) + n2 * spd * 0.3
		var to: Vector3 = prev + (b.vel as Vector3) * delta
		var again := _cast(space, prev, to + n2 * bird_size * 0.3)
		b.pos = prev if not again.is_empty() else to
		b.avoid = (n2 + Vector3.UP * 0.7).normalized() * speed * 3.0


func _cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	_ray.collide_with_areas = false
	if _drone != null and _drone is CollisionObject3D:
		_ray.exclude = [(_drone as CollisionObject3D).get_rid()]
	return space.intersect_ray(_ray)


## Hoe dicht vlieg je bij een vogel, in de vliegrichting mee? 0 = niet, 1 = vleugel aan vleugel.
func buddy_factor(pos: Vector3, vel: Vector3, near: float) -> float:
	var spd := vel.length()
	if spd < speed * 0.4:
		return 0.0
	var best := 0.0
	for b in birds:
		if b.state == "perched":
			continue
		var d: float = pos.distance_to(b.pos)
		if d > near:
			continue
		var bv: Vector3 = b.vel
		if bv.length() < 0.1 or vel.normalized().dot(bv.normalized()) < 0.5:
			continue
		best = maxf(best, 1.0 - d / near)
	return best
