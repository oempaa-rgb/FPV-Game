extends AnimatableBody3D
## Draaiend obstakel (ventilator/molen). Draait om de eigen Z-as.

var speed: float = 1.5


func _physics_process(delta: float) -> void:
	rotate_object_local(Vector3.FORWARD, speed * delta)
