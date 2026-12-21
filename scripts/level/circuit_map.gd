class_name CircuitMap
extends BandoMap
## Copperworks: a compact, closed FPV circuit through an abandoned industrial yard.
## Dimensions scale with the host's drone, just like the other multiplayer maps.
## All gates use the bisector of the incoming and outgoing flight lines.

const TRACK := [
	Vector3(0, 2.5, 0), Vector3(0, 3.2, -15), Vector3(0, 6.3, -28),
	Vector3(7, 13, -40), Vector3(19, 17, -45), Vector3(27, 10.5, -42),
	Vector3(35, 3.2, -31), Vector3(35, 2.3, -19), Vector3(35, 2.3, -5),
	Vector3(33, 4.5, 8), Vector3(21, 8.5, 19), Vector3(5, 7.5, 23),
	Vector3(-10, 4.0, 19), Vector3(-12, 3, 10), Vector3(-3.5, 2.5, 8)
]
const GATE_SIZES := [
	Vector2(5, 4), Vector2(4.5, 3.4), Vector2(4.8, 4.2),
	Vector2(5, 4), Vector2(6, 5), Vector2(5.5, 4.5),
	Vector2(5, 4), Vector2(3.8, 3.2), Vector2(3.8, 3.2),
	Vector2(5, 4), Vector2(5.5, 5), Vector2(5, 4.5),
	Vector2(5, 4), Vector2(4.5, 3.6), Vector2(5, 4)
]
const CW_RUST := Color("7a4734")
const CW_SLATE := Color("38434b")
const CW_DARK := Color("252e34")
const CW_CONCRETE := Color("686d67")
const CW_GOLD := Color("e9b766")


func _block(pos: Vector3, size: Vector3, col: Color, collide := true) -> Node3D:
	return L._box(pos * s, size * s, col, collide)


func _light(pos: Vector3, size: Vector3, col: Color = CW_GOLD) -> void:
	L._neon_box(pos * s, size * s, col, 1.4)


func build_map() -> void:
	s = L.s
	W = 100.0
	H = 30.0
	# All gates and structural dimensions are in the same units; the floor is a continuous body.
	_block(Vector3(10, -0.5, -12), Vector3(120, 1, 120), CW_DARK)
	# Launch area, overhead entry gantry and three ascending bridge spans.
	_block(Vector3(0, 0.045, 8), Vector3(7, 0.09, 8), CW_CONCRETE)
	for x in [-3.1, 3.1]:
		_light(Vector3(x, 0.105, 8), Vector3(0.12, 0.04, 8), Color(0.5, 0.85, 0.67))
		_block(Vector3(x * 1.15, 3.1, -15), Vector3(0.65, 6.2, 1), CW_RUST)
	_block(Vector3(0, 6.15, -15), Vector3(8.1, 0.8, 1.6), CW_SLATE)
	# Cooling stacks are beside, never in, the climb / dive line.
	_block(Vector3(-7.3, 6.8, -31), Vector3(5.6, 13.6, 11), CW_SLATE)
	_block(Vector3(14, 5.8, -53), Vector3(8.5, 11.6, 6.0), CW_RUST)
	_block(Vector3(20, 6.25, -36), Vector3(6, 12.5, 6), CW_CONCRETE)
	for x in [9.5, 27.5]:
		_block(Vector3(x, 7, -50.5), Vector3(1.0, 14, 1.0), CW_SLATE)
		_light(Vector3(x, 14.1, -50.5), Vector3(1.2, 0.14, 1.2))
	# High gate between tall pillars, followed by a steep dive to the warehouse.
	for dz in [-4.3, 4.3]:
		_block(Vector3(19, 9.0, -45 + dz), Vector3(1.1, 18, 1.1), CW_RUST)
		_light(Vector3(19, 17.7, -45 + dz), Vector3(1.15, 0.15, 1.15))
	# Warehouse tunnel: gate openings run lengthwise through the structure.
	for x in [31.9, 38.1]:
		_block(Vector3(x, 2.5, -12), Vector3(0.5, 5, 24), CW_SLATE)
		for z in [-22.0, -12.0, -2.0]:
			_block(Vector3(x, 3.0, z), Vector3(0.8, 6, 0.8), CW_RUST)
	_block(Vector3(35, 5.1, -12), Vector3(6.7, 0.5, 24), CW_DARK)
	for z in [-22.0, -12.0, -2.0]:
		_light(Vector3(35, 4.81, z), Vector3(5.8, 0.10, 0.10))
	# Broad highline: an abandoned viaduct beneath the returning flyover.
	_block(Vector3(13, 3.2, 22), Vector3(22, 0.6, 5.4), CW_CONCRETE)
	for x in [5, 15, 22]:
		_block(Vector3(x, 1.4, 22), Vector3(1.4, 2.8, 2.0), CW_CONCRETE)
	# Slalom yard and the return to the start.
	for z in [8, 16, 23]:
		_block(Vector3(-19, 3.6, z), Vector3(4, 7.2, 3.2), CW_RUST)
	for z in [-18, -6, 6]:
		_block(Vector3(12, 2.0, z), Vector3(5.5, 4, 4.0), CW_SLATE)
		_light(Vector3(12, 4.08, z), Vector3(5.5, 0.12, 0.15))
	# Ground markings, distant skyline and warm lights provide depth without GI.
	for i in 12:
		var z := -53.0 + i * 7.0
		_block(Vector3(-29, 1.7 + float(i % 3), z), Vector3(3.5, 3.4 + float(i % 3) * 2.0, 4.0), CW_DARK)
		_block(Vector3(48, 3.0 + float(i % 4), z), Vector3(5, 6.0 + float(i % 4) * 2.0, 4.5), CW_SLATE)
		_light(Vector3(-24, 0.025, z), Vector3(0.18, 0.05, 2.8))
		_light(Vector3(44, 0.025, z), Vector3(0.18, 0.05, 2.8))
	for i in TRACK.size():
		var p: Vector3 = TRACK[i]
		var previous: Vector3 = TRACK[posmod(i - 1, TRACK.size())]
		var next: Vector3 = TRACK[(i + 1) % TRACK.size()]
		var heading := ((p - previous).normalized() + (next - p).normalized()).normalized()
		var gate := RaceGate.new()
		gate.transform = Transform3D(Basis.looking_at(heading, Vector3.UP), p * s)
		L.add_child(gate)
		gate.setup(i, GATE_SIZES[i] * s, 0.10 * s)
		L.race_gates.append(gate)
		# Point-in-space landmarks under the gates, not a continuous artificial rail.
		if i not in [7, 8, 10, 11]:
			_light(Vector3(p.x, 0.03, p.z), Vector3(1.2, 0.05, 1.2), Color(0.36, 0.7, 0.85))
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.23, 8.2) * s)
