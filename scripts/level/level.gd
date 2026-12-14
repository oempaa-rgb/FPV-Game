class_name Level
extends Node3D
## Bouwt een lineair level procedureel op uit een level-definitie (zie LevelDefs).
##
## Het level is een lange gang richting -Z, opgedeeld in segmenten.
## Elk segment heeft een checkpoint aan het begin en een obstakel in het midden.
## Obstakels hebben vaak een optionele "gap" voor bonuspunten.

signal finished
signal checkpoint_reached(index: int)
signal gap_cleared(gap_name: String, points: int)

const SPINNER_SCRIPT := preload("res://scripts/level/spinner.gd")

const THEMES := {
	"home": {floor_a = Color("c9a27a"), floor_b = Color("b48c66"), wall = Color("e8e1d4"),
		obstacle = Color("5b8bd9"), accent = Color("ff7a3d"), sky_top = Color("8fc6ff"), sky_horizon = Color("fff1d6")},
	"garage": {floor_a = Color("7d7f85"), floor_b = Color("6d6f75"), wall = Color("a9a59b"),
		obstacle = Color("d94f3d"), accent = Color("f2c230"), sky_top = Color("9fb7d0"), sky_horizon = Color("e6e2d8")},
	"gym": {floor_a = Color("d8a35b"), floor_b = Color("c9934c"), wall = Color("dfe6ee"),
		obstacle = Color("2e9e6a"), accent = Color("e8423f"), sky_top = Color("a3d3ff"), sky_horizon = Color("f2f7fb")},
	"concrete": {floor_a = Color("8e8f91"), floor_b = Color("7f8082"), wall = Color("a3a4a6"),
		obstacle = Color("e0b12f"), accent = Color("3ab6e0"), sky_top = Color("6f9fd8"), sky_horizon = Color("d8e4ef")},
	"park": {floor_a = Color("6fae4f"), floor_b = Color("63a045"), wall = Color("c7c2b5"),
		obstacle = Color("e05b8c"), accent = Color("4fc3e8"), sky_top = Color("4c8fe0"), sky_horizon = Color("cfe6ff")},
	"quarry": {floor_a = Color("c09a6b"), floor_b = Color("b08a5c"), wall = Color("a8865e"),
		obstacle = Color("3c6fd1"), accent = Color("f06a2b"), sky_top = Color("5a95db"), sky_horizon = Color("f3dcc0")},
}

var def: Dictionary
var theme: Dictionary
var s: float = 1.0
var width: float
var height: float
var seg_len: float
var spawn_transform: Transform3D
var checkpoints: Array[Transform3D] = []
var last_checkpoint: int = 0
var finish_z: float
var rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}


func build(d: Dictionary) -> void:
	def = d
	theme = THEMES.get(d.get("theme", "home"), THEMES["home"])
	s = d.get("scale", 1.0)
	rng.seed = int(d.get("seed", 1))
	width = 4.0 * s
	height = (2.6 if d.get("indoor", true) else 4.0) * s
	seg_len = 10.0 * s
	var segments: int = d.get("segments", 10)
	var start_len := 8.0 * s
	finish_z = -(start_len + segments * seg_len)
	var total_len := -finish_z + 6.0 * s

	_build_shell(total_len)

	# Startplatform
	_box(Vector3(0, 0.02 * s, -1.0 * s), Vector3(1.2 * s, 0.04 * s, 1.2 * s), theme.accent)
	spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.15 * s, -1.0 * s))
	checkpoints.append(spawn_transform)

	var z := -start_len
	var kinds := ["gate", "gate", "gate", "bar", "bar", "pillars", "pillars", "table", "table", "tunnel", "spinner"]
	var last_kind := ""
	for i in segments:
		_add_checkpoint(z, i + 1)
		var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		if kind == last_kind:
			kind = kinds[rng.randi_range(0, kinds.size() - 1)]
		last_kind = kind
		_add_obstacle(kind, z - seg_len * 0.5)
		z -= seg_len

	_add_finish(finish_z)


func respawn_transform() -> Transform3D:
	return checkpoints[last_checkpoint]


func progress(z: float) -> float:
	return clampf(z / finish_z, 0.0, 1.0)


# ------------------------------------------------------------------ opbouw

func _build_shell(total_len: float) -> void:
	var tile := seg_len * 0.5
	var n := int(ceil(total_len / tile)) + 2
	for i in n:
		var col: Color = theme.floor_a if i % 2 == 0 else theme.floor_b
		_box(Vector3(0, -0.1 * s, 3.0 * s - (i + 0.5) * tile), Vector3(width + 0.4 * s, 0.2 * s, tile), col)
	var mid_z := 3.0 * s - total_len * 0.5
	var wall_h := height if def.get("indoor", true) else height * 1.0
	for side in [-1.0, 1.0]:
		_box(Vector3(side * (width * 0.5 + 0.1 * s), wall_h * 0.5, mid_z), Vector3(0.2 * s, wall_h, total_len), theme.wall)
		# Accentstrepen op de muur voor snelheidsgevoel.
		for i in int(total_len / (seg_len * 0.5)):
			_box(Vector3(side * (width * 0.5 - 0.005 * s), wall_h * 0.15, 3.0 * s - i * seg_len * 0.5),
				Vector3(0.02 * s, wall_h * 0.06, seg_len * 0.12), theme.accent, false)
	# Achterwand
	_box(Vector3(0, height * 0.5, 3.1 * s), Vector3(width, height, 0.2 * s), theme.wall)
	if def.get("indoor", true):
		var ceiling := _box(Vector3(0, height + 0.1 * s, mid_z), Vector3(width + 0.4 * s, 0.2 * s, total_len), theme.wall)
		(ceiling.get_child(1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Lampen
		for i in int(total_len / seg_len):
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0, height * 0.85, -i * seg_len)
			lamp.omni_range = seg_len * 0.9
			lamp.light_energy = 1.2
			add_child(lamp)
	else:
		# Onzichtbare grens boven de muren zodat je de route niet afsnijdt.
		for side in [-1.0, 1.0]:
			_invisible_box(Vector3(side * (width * 0.5 + 0.1 * s), height * 2.0, mid_z), Vector3(0.2 * s, height * 2.0, total_len))
		_invisible_box(Vector3(0, height * 3.0, mid_z), Vector3(width, 0.2 * s, total_len))
		# Decor buiten de gang, voor diepte.
		var deco_rng := RandomNumberGenerator.new()
		deco_rng.seed = rng.seed + 1
		for i in int(total_len / (seg_len * 0.4)):
			var side := -1.0 if i % 2 == 0 else 1.0
			var h := deco_rng.randf_range(1.0, 4.0) * height
			var w := deco_rng.randf_range(0.5, 1.5) * width
			_box(Vector3(side * (width * 0.5 + w * 0.5 + deco_rng.randf_range(1.0, 6.0) * s), h * 0.5,
				3.0 * s - i * seg_len * 0.4), Vector3(w, h, w), theme.wall.darkened(deco_rng.randf_range(0.0, 0.3)))
		_box(Vector3(0, -0.3 * s, mid_z), Vector3(width * 30.0, 0.2 * s, total_len * 1.5), theme.floor_b.darkened(0.1))


func _add_checkpoint(z: float, index: int) -> void:
	checkpoints.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.15 * s, z)))
	var area := Area3D.new()
	area.position = Vector3(0, height * 0.5, z)
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height * 3.0, 0.4 * s)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Drone and index > last_checkpoint:
			last_checkpoint = index
			checkpoint_reached.emit(index))


func _add_finish(z: float) -> void:
	var post_w := 0.25 * s
	for i in 8:
		var col := Color.WHITE if i % 2 == 0 else Color(0.1, 0.1, 0.1)
		var y := (i + 0.5) * height / 8.0
		_box(Vector3(-width * 0.5 + post_w * 0.5, y, z), Vector3(post_w, height / 8.0, post_w), col, false)
		_box(Vector3(width * 0.5 - post_w * 0.5, y, z), Vector3(post_w, height / 8.0, post_w), col, false)
	var area := Area3D.new()
	area.position = Vector3(0, height * 0.5, z)
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height * 3.0, 0.5 * s)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Drone:
			finished.emit())
	# Eindmuur na de finish
	_box(Vector3(0, height * 0.5, z - 5.5 * s), Vector3(width, height, 0.2 * s), theme.wall)


func _add_obstacle(kind: String, z: float) -> void:
	match kind:
		"gate":
			_gate(z)
		"bar":
			_bar(z)
		"pillars":
			_pillars(z)
		"table":
			_table(z)
		"tunnel":
			_tunnel(z)
		"spinner":
			_spinner(z)


## Muur over de hele gang met een raam erin. Je moet erdoor.
func _gate(z: float) -> void:
	var hw := rng.randf_range(0.8, 1.3) * s
	var hh := rng.randf_range(0.7, 1.1) * s
	var cx := rng.randf_range(-width * 0.5 + hw * 0.5 + 0.2 * s, width * 0.5 - hw * 0.5 - 0.2 * s)
	var cy := rng.randf_range(hh * 0.5 + 0.2 * s, height - hh * 0.5 - 0.2 * s)
	var t := 0.15 * s
	_wall_with_hole(z, Vector2(cx, cy), Vector2(hw, hh), t, theme.obstacle)
	# Kleine ramen zijn meer punten waard.
	var pts := int(600.0 / (hw * hh / (s * s)))
	_gap("Window Shopping" if hw * hh > 1.0 * s * s else "Thread the Needle", clampi(pts, 400, 900),
		Vector3(cx, cy, z), Vector3(hw * 0.9, hh * 0.9, t * 3.0))


## Horizontale balk: erover of eronder (onder = gap).
func _bar(z: float) -> void:
	var y := rng.randf_range(0.35, 0.6) * height
	var t := 0.18 * s
	_box(Vector3(0, y, z), Vector3(width, t, t), theme.obstacle)
	_gap("Limbo", 450, Vector3(0, (y - t * 0.5) * 0.5, z), Vector3(width * 0.95, y - t * 0.5, t * 3.0))


## Een paar pilaren om omheen te slalommen.
func _pillars(z: float) -> void:
	var n := rng.randi_range(3, 5)
	for i in n:
		var r := rng.randf_range(0.12, 0.25) * s
		var x := rng.randf_range(-width * 0.5 + r + 0.3 * s, width * 0.5 - r - 0.3 * s)
		var pz := z + rng.randf_range(-seg_len * 0.3, seg_len * 0.3)
		_cylinder(Vector3(x, height * 0.5, pz), r, height, theme.obstacle)


## Tafel / brug: optioneel eronder door voor punten.
func _table(z: float) -> void:
	var tw := width * rng.randf_range(0.45, 0.7)
	var td := rng.randf_range(1.5, 3.0) * s
	var ty := rng.randf_range(0.28, 0.4) * height
	var cx := rng.randf_range(-width * 0.5 + tw * 0.5, width * 0.5 - tw * 0.5)
	var top_t := 0.06 * s
	_box(Vector3(cx, ty, z), Vector3(tw, top_t, td), theme.obstacle)
	var leg := 0.06 * s
	for lx in [-1.0, 1.0]:
		for lz in [-1.0, 1.0]:
			_box(Vector3(cx + lx * (tw * 0.5 - leg), ty * 0.5, z + lz * (td * 0.5 - leg)),
				Vector3(leg, ty, leg), theme.accent)
	var gap_name := "Under the Table" if def.get("indoor", true) else "Under the Bridge"
	_gap(gap_name, 550, Vector3(cx, ty * 0.45, z), Vector3(tw - leg * 2.5, ty * 0.85, td))


## Optionele tunnel naast de route.
func _tunnel(z: float) -> void:
	var tw := 0.9 * s
	var th := 0.8 * s
	var tl := rng.randf_range(3.0, 5.0) * s
	var cx := (width * 0.5 - tw * 0.5 - 0.15 * s) * (-1.0 if rng.randf() < 0.5 else 1.0)
	var cy := th * 0.5 + 0.05 * s
	var t := 0.08 * s
	_box(Vector3(cx, cy + th * 0.5 + t * 0.5, z), Vector3(tw + t * 2.0, t, tl), theme.obstacle)
	_box(Vector3(cx - tw * 0.5 - t * 0.5, cy, z), Vector3(t, th, tl), theme.obstacle)
	_box(Vector3(cx + tw * 0.5 + t * 0.5, cy, z), Vector3(t, th, tl), theme.obstacle)
	_gap("Tunnel Vision", 650, Vector3(cx, cy, z), Vector3(tw * 0.9, th * 0.9, tl))


## Draaiende ventilator midden in de gang.
func _spinner(z: float) -> void:
	var body := AnimatableBody3D.new()
	body.set_script(SPINNER_SCRIPT)
	body.position = Vector3(0, height * 0.5, z)
	body.set("speed", rng.randf_range(0.8, 1.6) * (-1.0 if rng.randf() < 0.5 else 1.0))
	add_child(body)
	var blade_len := minf(width, height) * 0.8
	var t := 0.12 * s
	for angle in [0.0, PI * 0.5]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(blade_len, t, t)
		cs.shape = box
		cs.rotation.z = angle
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		bm.material = _mat(theme.accent)
		mi.mesh = bm
		mi.rotation.z = angle
		body.add_child(mi)
	_cylinder(Vector3(0, height * 0.25, z + t), 0.08 * s, height * 0.5, theme.obstacle)
	_gap("Blender", 700, Vector3(0, height * 0.5, z), Vector3(blade_len * 0.9, blade_len * 0.9, t * 3.0))


# ------------------------------------------------------------------ helpers

func _wall_with_hole(z: float, c: Vector2, size: Vector2, t: float, col: Color) -> void:
	var left := -width * 0.5
	var right := width * 0.5
	var x0 := c.x - size.x * 0.5
	var x1 := c.x + size.x * 0.5
	var y0 := c.y - size.y * 0.5
	var y1 := c.y + size.y * 0.5
	_box(Vector3((left + x0) * 0.5, height * 0.5, z), Vector3(x0 - left, height, t), col)
	_box(Vector3((x1 + right) * 0.5, height * 0.5, z), Vector3(right - x1, height, t), col)
	_box(Vector3(c.x, y0 * 0.5, z), Vector3(size.x, y0, t), col)
	_box(Vector3(c.x, (y1 + height) * 0.5, z), Vector3(size.x, height - y1, t), col)
	# Rand om het raam
	var f := 0.04 * s
	_box(Vector3(c.x, y0, z), Vector3(size.x, f, t * 1.4), theme.accent, false)
	_box(Vector3(c.x, y1, z), Vector3(size.x, f, t * 1.4), theme.accent, false)
	_box(Vector3(x0, c.y, z), Vector3(f, size.y, t * 1.4), theme.accent, false)
	_box(Vector3(x1, c.y, z), Vector3(f, size.y, t * 1.4), theme.accent, false)


func _gap(gap_name: String, pts: int, pos: Vector3, size: Vector3) -> void:
	var g := GapZone.new()
	g.position = pos
	add_child(g)
	g.setup(gap_name, pts, size)
	g.gap_cleared.connect(func(n: String, p: int) -> void: gap_cleared.emit(n, p))


func _box(pos: Vector3, size: Vector3, col: Color, collide: bool = true) -> Node3D:
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001:
		return Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col)
	mi.mesh = bm
	if not collide:
		mi.position = pos
		add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.add_child(mi)
	add_child(body)
	return body


func _invisible_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)


func _cylinder(pos: Vector3, r: float, h: float, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.material = _mat(col)
	mi.mesh = cm
	body.add_child(mi)
	add_child(body)


func _mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.85
		_mats[key] = m
	return _mats[key]
