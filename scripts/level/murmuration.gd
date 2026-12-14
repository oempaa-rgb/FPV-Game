class_name Murmuration
extends MultiMeshInstance3D
## Een "murmuration": honderden spreeuwen die samen één wolk vormen die golft,
## uitrekt en draait, hoog boven het terrein (boven de schoorstenen en de blimp).
## Eén MultiMesh, vleugels klapperen in de shader, dus goedkoop.
## Vlieg ín de wolk mee voor de doorlopende trick "Murmuration".
##
## Alle maten in wereld-eenheden (al vermenigvuldigd met de levelschaal).

var count: int = 320
var area_center := Vector3(0, 62, -80)  # midden van de route
var area_size := Vector2(50, 60)  # x/z-uitslag van de route
var altitude := 62.0
var cloud_size := Vector3(20, 7, 14)  # halve maten van de wolk
var bird_size: float = 0.5
var speed: float = 9.0  # ongeveer hoe snel de wolk beweegt

var _base: PackedVector3Array = []
var _pos: PackedVector3Array = []
var _vel: PackedVector3Array = []
var _push: PackedVector3Array = []
var _t: float = 0.0
var _route_t: float = 0.0
var _center := Vector3.ZERO
var _center_vel := Vector3.ZERO
var _drone: Node3D
var _rng := RandomNumberGenerator.new()

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 body : source_color = vec4(0.08, 0.08, 0.12, 1.0);
uniform vec4 glow : source_color = vec4(0.35, 0.45, 0.8, 1.0);
void vertex() {
	float side = abs(VERTEX.x);
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.y += side * sin(TIME * 13.0 + ph) * 0.9;
}
void fragment() {
	ALBEDO = body.rgb;
	EMISSION = glow.rgb * 0.7;
	ROUGHNESS = 0.9;
}
"""


func _ready() -> void:
	_rng.seed = 4242
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _bird_mesh()
	mm.instance_count = count
	multimesh = mm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	sm.shader = sh
	material_override = sm
	_center = _route(0.0)
	for i in count:
		# Gelijkmatig in een ellipsoïde.
		var p := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		while p.length() > 1.0:
			p = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		_base.append(p)
		_pos.append(_center + p * cloud_size)
		_vel.append(Vector3.ZERO)
		_push.append(Vector3.ZERO)
		mm.set_instance_custom_data(i, Color(_rng.randf(), 0, 0, 0))
	# Grote AABB zodat hij nooit weggeclipt wordt.
	custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))


func _bird_mesh() -> ArrayMesh:
	var S := bird_size
	var v := PackedVector3Array()
	# Lijf (twee driehoeken, kruisvormig) + twee vleugels; -Z is vooruit.
	v.append_array([Vector3(0, 0, -0.5), Vector3(-0.08, 0, 0.4), Vector3(0.08, 0, 0.4)])
	v.append_array([Vector3(0, 0, -0.5), Vector3(0, -0.08, 0.4), Vector3(0, 0.08, 0.4)])
	for side in [-1.0, 1.0]:
		v.append_array([Vector3(0, 0, -0.2), Vector3(side * 0.9, 0, 0.05), Vector3(0, 0, 0.2)])
	for i in v.size():
		v[i] *= S
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Langzame Lissajous-route hoog boven het terrein.
func _route(t: float) -> Vector3:
	return Vector3(
		area_center.x + sin(t * 0.9) * area_size.x,
		altitude + sin(t * 1.7 + 0.6) * cloud_size.y * 1.1,
		area_center.z + sin(t * 0.55 + 1.3) * area_size.y)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	# Route-tempo zo dat de wolk ongeveer "speed" vliegt.
	var ahead := _route(_route_t + 0.01)
	var d := maxf(ahead.distance_to(_route(_route_t)), 0.0001)
	_route_t += delta * speed / d * 0.01
	var c := _route(_route_t)
	_center_vel = (c - _center) / delta
	_center = c
	if _drone == null or not is_instance_valid(_drone):
		_drone = get_tree().get_first_node_in_group("drone") as Node3D
	var dp := _drone.global_position if _drone != null else Vector3(0, -9999, 0)
	var scare := cloud_size.y * 1.2

	# Vorm van de wolk: draait langzaam mee en rekt/knijpt golvend.
	var yaw := atan2(_center_vel.x, _center_vel.z) + sin(_t * 0.3) * 0.6
	var basis := Basis(Vector3.UP, yaw)
	var stretch := Vector3(1.0 + 0.45 * sin(_t * 0.37), 1.0 + 0.5 * sin(_t * 0.51 + 1.0), 1.0 + 0.4 * sin(_t * 0.29 + 2.0))
	var mm := multimesh
	for i in count:
		var b := _base[i]
		# Golf die door de wolk heen trekt (het "ademen" van een murmuration).
		var wave := Vector3(
			sin(b.y * 3.0 + _t * 1.3),
			sin(b.z * 2.5 + _t * 1.7) * 0.8,
			sin(b.x * 2.0 + _t * 1.1))
		var local := (b + wave * 0.35) * stretch * cloud_size
		var target := _center + basis * local
		# Wegvluchten van de drone.
		var away := _pos[i] - dp
		var dist := away.length()
		if dist < scare and dist > 0.001:
			_push[i] += away / dist * (scare - dist) * delta * 6.0
		_push[i] *= exp(-delta * 1.2)
		target += _push[i]
		var np := _pos[i].lerp(target, 1.0 - exp(-delta * 2.5))
		var vel := (np - _pos[i]) / delta
		_vel[i] = _vel[i].lerp(vel, 1.0 - exp(-delta * 6.0))
		_pos[i] = np
		var fwd := _vel[i]
		if fwd.length_squared() < 0.01:
			fwd = _center_vel
		var tr := Transform3D(Basis.IDENTITY, np)
		if fwd.length_squared() > 0.0001 and absf(fwd.normalized().dot(Vector3.UP)) < 0.98:
			tr = Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), np)
		mm.set_instance_transform(i, tr)


## 0 = niet in de wolk, 1 = middenin en met de wolk mee.
func buddy_factor(pos: Vector3, vel: Vector3) -> float:
	var rel := pos - _center
	var r := cloud_size * 1.6
	var e := Vector3(rel.x / r.x, rel.y / r.y, rel.z / r.z).length()
	if e > 1.0:
		return 0.0
	var spd := vel.length()
	if spd < speed * 0.3 or _center_vel.length() < 0.1:
		return 0.0
	var align := vel.normalized().dot(_center_vel.normalized())
	if align < 0.2:
		return 0.0
	return clampf((1.0 - e) * 0.5 + align * 0.5, 0.0, 1.0)


func center() -> Vector3:
	return _center
