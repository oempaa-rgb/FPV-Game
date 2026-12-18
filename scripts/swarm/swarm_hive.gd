class_name SwarmHive
extends SwarmEnemy
## Alien-korf als spawner. Hij slaapt tot je dichtbij komt; dan spuugt hij steeds nieuwe vijanden
## uit tot je hem kapotschiet. Het model hoort bij de map (SwarmMap.hives); dit is het raakbare deel.

var hive_id := ""
var awake := false
var _spawn_cd := 1.0
var _light: OmniLight3D


func init_hive(id: String, p: Vector3, scale_s: float, hp_mult: float, light: OmniLight3D) -> void:
	hive_id = id
	kind = "hive"
	s = scale_s
	size = 1.0
	radius = 4.5 * s
	hp = 220.0 * hp_mult
	max_hp = hp
	speed = 0.0
	dmg = 0.0
	xp = 30
	points = 2500
	air = false
	anchored = true
	objective = true  # geen contactschade
	title = "ALIEN HIVE"
	position = p + Vector3(0, 1.0 * s, 0)
	body = MeshInstance3D.new()
	add_child(body)
	_light = light


func update(dt: float, g: SwarmGame) -> void:
	anim += dt
	if flash > 0.0:
		flash -= dt
	var d := position.distance_to(g.dpos)
	if not awake and d < 45.0 * s:
		awake = true
		g.hive_woke(self)
	if awake:
		_spawn_cd -= dt
		if _spawn_cd <= 0.0:
			_spawn_cd = maxf(0.9, 2.0 - 0.06 * g.wave)
			g.hive_spawn(self)
		if is_instance_valid(_light):
			_light.light_energy = 2.5 + 2.5 * absf(sin(anim * 4.0))
