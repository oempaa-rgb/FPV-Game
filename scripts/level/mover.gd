extends Node3D
## Laat een (deel van een) obstakel bewegen. Werkt op gewone Node3D's (alleen visueel)
## en op AnimatableBody3D's (met botsing).
##
## mode:
##   spin  – draaien om `axis` (lokaal), `speed` rad/s
##   bob   – heen en weer langs `axis`, afstand `amount`
##   swing – slingeren om `axis`, hoek `amount` (rad)
##   slam  – piston: lang wachten, snel dichtklappen langs `axis` over `amount`
##   pulse – opblazen/krimpen (alleen visueel!)
##   look  – kijkt naar de drone (ogen)

var mode: String = "spin"
var axis: Vector3 = Vector3.UP
var speed: float = 1.0
var amount: float = 1.0
var phase: float = 0.0

var _base: Transform3D
var _t: float = 0.0
var _target: Node3D


func _ready() -> void:
	_base = transform
	_t = phase


func _physics_process(dt: float) -> void:
	_t += dt
	match mode:
		"spin":
			transform = Transform3D(_base.basis * Basis(axis.normalized(), _t * speed), _base.origin)
		"bob":
			position = _base.origin + axis * sin(_t * speed) * amount
		"swing":
			basis = _base.basis * Basis(axis.normalized(), sin(_t * speed) * amount)
		"slam":
			var k := clampf(sin(_t * speed) * 3.0, -1.0, 1.0) * 0.5 + 0.5
			position = _base.origin + axis * k * amount
		"pulse":
			scale = Vector3.ONE * (1.0 + sin(_t * speed) * amount)
		"look":
			if _target == null or not is_instance_valid(_target):
				_target = get_tree().get_first_node_in_group("drone") as Node3D
			if _target != null and global_position.distance_to(_target.global_position) > 0.01:
				look_at(_target.global_position, Vector3.UP)
