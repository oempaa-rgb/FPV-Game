class_name CoopRelayMap
extends BandoMap
## A small two-pilot puzzle course. Each chamber has separate elevated energy nodes,
## both of which must be occupied to unlock the common shutter.
const BLUE_ROLE := Color("58dcff")
const GOLD_ROLE := Color("ffc365")
const STAGE_COUNT := 3
const NODE_RADIUS := 1.75
var stages: Array[Dictionary] = []


func _wall(pos: Vector3, dimensions: Vector3, col: Color) -> StaticBody3D:
	return L._box(pos * s, dimensions * s, col) as StaticBody3D


func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func build_map() -> void:
	s = L.s
	W = 24.0
	H = 13.0
	var concrete := Color("414951")
	var metal := Color("233039")
	_wall(Vector3(0, -0.5, -40), Vector3(25, 1, 108), metal)
	_wall(Vector3(0, 13.2, -40), Vector3(25, 0.4, 108), metal)
	for x in [-12.5, 12.5]:
		_wall(Vector3(x, 6.5, -40), Vector3(1, 13, 108), concrete)
	_wall(Vector3(0, 6.5, 14), Vector3(25, 13, 1), concrete)
	_wall(Vector3(0, 6.5, -94), Vector3(25, 13, 1), concrete)
	# Straight-forward entry, alternating low/high challenges and a shared central doorway.
	for i in STAGE_COUNT:
		var z := -12.0 - i * 27.0
		var gate_z := z - 10.0
		# Soft local light, plus visible strips. No GI or shadow-casting room lights.
		for x in [-6.0, 6.0]:
			L._neon_box(Vector3(x, 12.95, z) * s, Vector3(0.25, 0.10, 14) * s, Color("b9e8dd"), 1.5)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, 10.8, z) * s
			lamp.light_color = Color("b9e8dd")
			lamp.light_energy = 1.6
			lamp.omni_range = 17.0 * s
			lamp.shadow_enabled = false
			L.add_child(lamp)
		var points: Array[Vector3] = [
			Vector3(-7.3 if i != 1 else 7.3, 3.2 if i == 0 else (8.5 if i == 1 else 9.0), z) * s,
			Vector3(7.3 if i != 1 else -7.3, 8.5 if i == 0 else (3.2 if i == 1 else 2.8), z) * s
		]
		# Two bays, one lower and one upper; their pillars make different approach lines.
		for role in 2:
			var p := points[role] / s
			_wall(Vector3(p.x, p.y - 2.4, p.z), Vector3(3.8, 0.4, 3.5), concrete)
			_wall(Vector3(p.x + signf(p.x) * 2.2, p.y + 0.4, p.z), Vector3(0.7, 5.2, 4.4), metal)
		for x in [-8.0, 8.0]:
			_wall(Vector3(x, 6.5, gate_z), Vector3(8.0, 13.0, 0.8), concrete)
		_wall(Vector3(0, 10.5, gate_z), Vector3(8.0, 5.0, 0.8), concrete)
		var door := _wall(Vector3(0, 4, gate_z), Vector3(8.0, 8.0, 0.9), Color("63848c"))
		var mesh := door.get_child(1) as MeshInstance3D
		mesh.material_override = _glow(Color("537987"), 0.3)
		var rings: Array[MeshInstance3D] = []
		for role in 2:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = (NODE_RADIUS - 0.10) * s
			tm.outer_radius = NODE_RADIUS * s
			tm.rings = 24
			tm.ring_segments = 12
			ring.mesh = tm
			ring.rotation.x = PI * 0.5
			ring.position = points[role]
			ring.material_override = _glow(BLUE_ROLE if role == 0 else GOLD_ROLE, 0.6)
			L.add_child(ring)
			rings.append(ring)
			# A matching small floor/ceiling landmark indicates the role's approach.
			L._neon_box(Vector3(points[role].x, 0.03 * s, points[role].z), Vector3(1.0, 0.04, 1.0) * s, BLUE_ROLE if role == 0 else GOLD_ROLE, 1.5)
		stages.append({points = points, rings = rings, door = door, gate_z = gate_z * s, base = 4.0 * s, open_k = 0.0})
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.23, 7.0) * s)


func contains_node(stage: int, role: int, p: Vector3) -> bool:
	return stage >= 0 and stage < stages.size() and role >= 0 and role < 2 and p.distance_to(stages[stage].points[role]) <= NODE_RADIUS * s


func crossed(stage: int, p: Vector3) -> bool:
	return stage >= 0 and stage < stages.size() and p.z < float(stages[stage].gate_z) - 1.0 * s


func animate_state(stage: int, opened: bool, blue: bool, gold: bool, dt: float) -> void:
	for i in stages.size():
		var item := stages[i]
		var open := i < stage or (i == stage and opened)
		var door: StaticBody3D = item.door
		var col := door.get_child(0) as CollisionShape3D
		if col.disabled != open:
			col.set_deferred("disabled", open)
		item.open_k = move_toward(float(item.open_k), 1.0 if open else 0.0, dt * 2.0)
		door.position.y = float(item.base) + float(item.open_k) * 9.0 * s
		for role in 2:
			var ring: MeshInstance3D = item.rings[role]
			ring.visible = i >= stage
			var mat := ring.material_override as StandardMaterial3D
			var ready := blue if role == 0 else gold
			mat.emission_energy_multiplier = 3.0 if i == stage and (ready or opened) else (1.0 if i == stage else 0.15)
