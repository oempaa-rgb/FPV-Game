class_name TownMap
extends SwarmMap
## The King of the Hill kingdom starts as one house and expands ring by ring.

const TERRAIN_HALF := 204.0
const TERRAIN_STEP := 4.0
const CASTLE_Z := -32.0
const WOOD := Color("#916745")
const DARK_WOOD := Color("#614731")
const LEAF := Color("#72963b")
const GOLD := Color("#e7bd60")
const KEY_SCALE := 0.72
var town_root: Node3D
var castle_center := Vector3.ZERO
var depot := Vector3.ZERO
var villagers: Array[Dictionary] = []
var roof_panels: Array[MeshInstance3D] = []
var empire_buildings := 0
var structures: Array[Dictionary] = []
var _damage_materials := {}
var key_structure := -1
var key_root: Node3D
var _depot_ring: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _town_boxes: Dictionary = {}
var _town_sphere: SphereMesh
var _town_log: CylinderMesh
var _town_leaf: ArrayMesh


func terrain_height(x: float, z: float) -> float:
	var radius := Vector2(x, z).length()
	var hill := 14.0 * (1.0 - smoothstep(14.0, 62.0, radius))
	var channel := absf(x - river_x(z))
	return lerpf(hill, -1.3, 1.0 - smoothstep(4.5, 10.0, channel))


func river_x(z: float) -> float:
	return 94.0 + sin(z * 0.035) * 9.0 + sin(z * 0.012) * 7.0


func ground_y(p: Vector3) -> float:
	return terrain_height(p.x / s, p.z / s) * s


func at(x: float, z: float, h := 0.0) -> Vector3:
	return Vector3(x, terrain_height(x, z) + h, z) * s


func build_map() -> void:
	s = L.s
	_rng.seed = 31807
	town_root = Node3D.new()
	town_root.name = "Kingdom"
	L.add_child(town_root)
	GameState.crumb("town: terrain")
	_build_terrain()
	_build_river()
	GameState.crumb("hill: key house")
	castle_center = at(0,0)
	_build_key_house()
	_road(0, 19, 7, 31)
	_build_market()
	for z: float in [-48.0, 43.0]:
		_town_bridge(z)
	_build_landmarks()
	_build_outer_grass()
	_box(town_root, at(0, 34, 0.15), Vector3(5, 0.3, 5) * s, _mat("town_pad", Color("#b4ad82")), true)
	L.spawn_transform = Transform3D(Basis.IDENTITY, at(0, 34, 0.7))
	GameState.crumb("town: map ready")


func update(_p: Vector3) -> void:
	# Unlike Swarm, the town is persistent. No buildings vanish when flying away.
	pass


func _build_key_house() -> void:
	var p := castle_center
	var first := town_root.get_child_count()
	var u := s*KEY_SCALE
	var wood := _mat("key_wood",Color("#a1744f"))
	var dark := _mat("town_wood_dark",DARK_WOOD)
	var roof := _mat("key_roof",Color("#536d39"))
	var wall := _mat("key_wall",Color("#755238"))
	# Actual doorway and open front reveal the glowing key inside.
	_box(town_root,p+Vector3(0,0.12,0)*u,Vector3(7.5,0.24,6.6)*u,wood,true)
	_box(town_root,p+Vector3(0,2.1,-3.0)*u,Vector3(7,4.2,0.55)*u,wall,true)
	for side: float in [-1,1]:
		_box(town_root,p+Vector3(side*3.35,2.1,0)*u,Vector3(0.55,4.2,6)*u,wall,true)
		_box(town_root,p+Vector3(side*2.7,2.1,3)*u,Vector3(1.25,4.2,0.5)*u,wood,true)
		_box(town_root,p+Vector3(side*1.98,4.9,0)*u,Vector3(4.5,0.35,7.4)*u,roof,true,Vector3(0,0,-side*29))
		_leaf_roof(p+Vector3(side*1.98,5.08,0)*u,4.7*u,7.4*u,-side*29.0,5)
		for z: float in [-3,3]:
			_log(town_root,p+Vector3(side*3.3,0,z)*u,p+Vector3(side*3.3,4.3,z)*u,0.18*u,dark)
	_box(town_root,p+Vector3(0,0.75,-0.5)*u,Vector3(1.8,1.3,1.8)*u,dark)
	_twig_walls(p,3.35*u,3.0*u,4.2*u,u)
	_log(town_root,p+Vector3(-3.3,3.9,3.1)*u,p+Vector3(3.3,3.9,3.1)*u,0.20*u,wood)
	_leaf_tile(town_root,p+Vector3(0,4.15,3.42)*u,2.1*u,2.7*u,Vector3(14,0,0),1)
	key_structure=_register_structure(first,p,3.8*u,"key",100.0)
	key_root = Node3D.new()
	key_root.position = p+Vector3(0,2.5,-0.5)*u
	key_root.scale=Vector3.ONE*KEY_SCALE
	town_root.add_child(key_root)
	var gold := _glow("universe_key",Color("#ffd66e"),2.6)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.47*s
	ring.outer_radius = 0.65*s
	_mesh(key_root,ring,Vector3(0,0.55,0)*s,gold,Vector3(90,0,0))
	_box(key_root,Vector3(0,-0.44,0)*s,Vector3(0.22,1.2,0.22)*s,gold)
	for i in 2:
		_box(key_root,Vector3(0.23,-0.78+i*0.28,0)*s,Vector3(0.47,0.16,0.24)*s,gold)


func _build_market() -> void:
	depot = at(0,21,0.35)
	var wood := _mat("town_wood",WOOD)
	var cloth := _mat("merchant_cloth",Color("#536d39"))
	var p := at(6,21)
	var first:=town_root.get_child_count()
	_box(town_root,p+Vector3(0,0.9,0)*s,Vector3(4.4,1.8,2.2)*s,wood,true)
	for x: float in [-1.9,1.9]:
		_log(town_root,p+Vector3(x,0,0.9)*s,p+Vector3(x,4,0.9)*s,0.15*s,wood)
	_box(town_root,p+Vector3(0,4,0)*s,Vector3(5.4,0.22,3.8)*s,cloth,true,Vector3(9,0,0))
	for i in 5:
		_leaf_tile(town_root,p+Vector3((i-2)*1.03,4.18,0)*s,1.8*s,4.1*s,Vector3(9,0,0),i)
	for i in 6:
		var xx:float=(float(i)-2.5)*0.70
		_log(town_root,p+Vector3(xx,0,1.1)*s,p+Vector3(xx,1.85,1.1)*s,0.14*s,_twig_mat(i))
	_register_structure(first,p,2.8*s,"market",100.0)
	_add_villager(at(6,22.7),at(6,19.5),0.2)
	var ring := TorusMesh.new()
	ring.inner_radius = 3.2*s
	ring.outer_radius = 3.45*s
	_depot_ring = _mesh(town_root,ring,depot,_glow("merchant_idle",Color("#468b83"),0.4))


func set_merchant_ready(active: bool) -> void:
	_depot_ring.material_override = _glow("merchant_ready",GOLD,2.2) if active else _glow("merchant_idle",Color("#468b83"),0.4)


## One district for each growth event. Leave radial flight lanes open and
## cap physical districts; the empire's economic threat continues growing.
func grow_empire(rank: int) -> void:
	while empire_buildings < mini(rank-1,24):
		var i := empire_buildings
		var ring := i / 8
		var angle := TAU*float(i%8)/8.0 + 0.25 + float(ring)*0.20
		var radius := 13.0+float(ring)*17.0
		var x := cos(angle)*radius
		var z := sin(angle)*radius
		# Keep the merchant and the main flight approach unobstructed.
		if z > 0 and absf(x) < 6.5:
			x += 9.5
		_house(x,z,0.55+0.12*float(ring))
		if i%3 == 2:
			var p := at(x,z)
			var first:=town_root.get_child_count()
			var side := Vector3(cos(angle),0,sin(angle))*4.5*s
			for k in 3:
				var q := p+side+Vector3(-sin(angle),0,cos(angle))*float(k-1)*1.6*s
				q.y = ground_y(q)
				roof_panels.append(_log(town_root,q,q+Vector3.UP*2.5*s,0.25*s,_mat("town_wood",WOOD)))
			_register_structure(first,p+side,2.0*s,"fence",45.0)
		if i in [3,7,15,23]:
			_build_watchtower(x+cos(angle)*5.5,z+sin(angle)*5.5,ring)
		empire_buildings += 1


func _build_watchtower(x:float,z:float,ring:int) -> void:
	var p:=at(x,z)
	var first:=town_root.get_child_count()
	var h:=6.0+ring*1.5
	var wood:=_mat("town_wood",WOOD)
	var dark:=_mat("town_wood_dark",DARK_WOOD)
	for sx:float in [-1,1]:
		for zz:float in [-1,1]:
			var q:=p+Vector3(sx*1.8,0,zz*1.8)*s
			q.y=ground_y(q)
			_log(town_root,q,p+Vector3(sx*1.8,h,zz*1.8)*s,0.25*s,wood)
	_box(town_root,p+Vector3.UP*h*s,Vector3(4.5,0.55,4.5)*s,dark,true)
	for sx:float in [-1,1]:
		_box(town_root,p+Vector3(sx*1.25,h+2.0,0)*s,Vector3(3.0,0.3,5.0)*s,_mat("castle_leaf",LEAF),true,Vector3(0,0,-sx*28))
		_leaf_roof(p+Vector3(sx*1.25,h+2.16,0)*s,3.25*s,5.2*s,-sx*28.0,4)
		_log(town_root,p+Vector3(sx*1.8,0,-1.8)*s,p+Vector3(sx*1.8,h,1.8)*s,0.16*s,wood)
	_log(town_root,p+Vector3.UP*(h+2.2)*s,p+Vector3.UP*(h+4.4)*s,0.13*s,dark)
	_box(town_root,p+Vector3(0.9,h+3.8,0)*s,Vector3(1.7,1.0,0.1)*s,_mat("town_banner",Color("#63a7a5")))

	_register_structure(first,p,2.8*s,"watchtower",95.0)

func _build_outer_grass() -> void:
	# Paired stems provide real perch locations for the survival snipers and webs.
	for i in 12:
		var a:=TAU*float(i)/12.0
		for j in 2:
			var angle:=a+float(j)*0.10
			var p:=at(cos(angle)*69.0,sin(angle)*69.0)
			var h:=9.0+_rng.randf_range(0,4)
			var tip:=p+Vector3(cos(angle)*1.5,h,sin(angle)*1.5)*s
			_log(town_root,p,tip,0.17*s,_mat("outer_grass",Color("#578348")))
			var ck:=Vector2i(floori(p.x/(CH*s)),floori(p.z/(CH*s)))
			if not perches.has(ck): perches[ck]=[]
			perches[ck].append({p=p.lerp(tip,0.75),n=Vector3(-cos(angle),0,-sin(angle)),t=Vector3.UP})


func build_defense(kind: String, slot: int) -> Dictionary:
	var angle := TAU*float(slot%8)/8.0+0.25+PI/8.0+float(slot/8)*0.20
	var radius := 8.5+float(slot/8)*17.0
	var p := at(cos(angle)*radius,sin(angle)*radius)
	if p.z > 0 and absf(p.x) < 4*s:
		p.x += 5*s
		p.y = ground_y(p)
	var wood := _mat("town_wood_dark",DARK_WOOD)
	var steel := _mat("guard_seed_shell",Color("#80603b"))
	var team := _glow("guard_mark",Color("#63e1c4"),0.85)
	var first:=town_root.get_child_count()
	_box(town_root,p+Vector3.UP*0.9*s,Vector3(2.6,1.8,2.6)*s,wood,true)
	for i in 12:
		var a:=TAU*float(i)/12.0
		var q:=p+Vector3(cos(a),0,sin(a))*1.28*s
		_log(town_root,q,q+Vector3.UP*(1.9+0.12*sin(i*2.9))*s,0.19*s,_twig_mat(i))
		if i%3==0:
			_leaf_tile(town_root,q+Vector3.UP*1.45*s,1.05*s,1.6*s,Vector3(64,rad_to_deg(a),0),i)
	var pivot := Node3D.new()
	pivot.position = p+Vector3.UP*2.05*s
	town_root.add_child(pivot)
	_box(pivot,Vector3.ZERO,Vector3(1.4,0.6,1.4)*s,steel)
	for side:float in [-1,1]:
		_leaf_tile(pivot,Vector3(side*0.68,0.10,0.25)*s,0.95*s,1.65*s,Vector3(0,0,side*27),int(side+1))
	_box(pivot,Vector3(0,0.05,0.6)*s,Vector3(1.7,0.18,0.22)*s,team)
	if kind == "harpoon":
		_log(pivot,Vector3(-1.25,0.3,0)*s,Vector3(1.25,0.3,0)*s,0.14*s,wood)
		_log(pivot,Vector3(0,0.28,0.7)*s,Vector3(0,0.28,-1.7)*s,0.12*s,steel)
	elif kind == "rocket":
		for side:float in [-1,1]:
			_log(pivot,Vector3(side*0.43,0.4,0.55)*s,Vector3(side*0.43,1.15,-1.30)*s,0.31*s,steel)
			_sphere(pivot,Vector3(side*0.43,1.15,-1.30)*s,Vector3(0.46,0.46,0.53)*s,team)
	elif kind == "mine":
		_log(pivot,Vector3(0,0.15,0.65)*s,Vector3(0,0.85,-0.95)*s,0.38*s,steel)
		_sphere(pivot,Vector3(0,0.85,-0.95)*s,Vector3(0.9,0.52,0.9)*s,_mat("mine_seed",Color("#988354")))
	elif kind == "cannon":
		_log(pivot,Vector3(0,0.4,0.55)*s,Vector3(0,0.4,-1.85)*s,0.4*s,steel)
	else:
		for side: float in [-1,1]:
			_log(pivot,Vector3(side*0.28,0.37,0.3)*s,Vector3(side*0.28,0.37,-1.55)*s,0.14*s,steel)
	var id:=_register_structure(first,p,1.5*s,"defense",85.0)
	return {pivot=pivot,kind=kind,t=0.25,position=pivot.position,structure=id}


func _twig_mat(i:int) -> StandardMaterial3D:
	var idx:=posmod(i,3)
	return _mat("twig_bark_%d"%idx,[Color("#795537"),Color("#9b7049"),Color("#b18c60")][idx])


## Shared pointed leaf mesh, folded down both sides of the raised centre vein.
func _craft_leaf() -> ArrayMesh:
	if _town_leaf!=null: return _town_leaf
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths:=[0.0,0.31,0.48,0.50,0.37,0.18,0.0]
	for i in range(widths.size()-1):
		var z0:=-0.5+float(i)/6.0
		var z1:=-0.5+float(i+1)/6.0
		var a:=Vector3(0,0.085*sin((z0+0.5)*PI),z0)
		var b:=Vector3(0,0.085*sin((z1+0.5)*PI),z1)
		for side:float in [-1,1]:
			var c:=Vector3(side*float(widths[i]),0,z0)
			var d:=Vector3(side*float(widths[i+1]),0,z1)
			var normal:=Vector3(side*0.22,1,0).normalized()
			for v:Vector3 in [a,c,b,b,c,d]:
				st.set_normal(normal)
				st.set_color(Color(0.96,1.0,0.76) if absf(v.x)<0.001 else Color(0.62,0.78,0.54))
				st.add_vertex(v)
	_town_leaf=st.commit()
	return _town_leaf


func _leaf_tile(parent:Node3D,p:Vector3,width:float,length:float,rot:Vector3,variant:int) -> MeshInstance3D:
	var idx:=posmod(variant,3)
	var mat:=_mat("crafted_leaf_%d"%idx,[Color("#729747"),Color("#819d50"),Color("#56783c")][idx])
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	var m:=_mesh(parent,_craft_leaf(),p,mat,rot)
	m.scale=Vector3(width,length*0.8,length)
	return m


func _leaf_roof(p:Vector3,slope:float,depth:float,roll:float,count:int) -> void:
	var basis:=Basis(Vector3.BACK,deg_to_rad(roll))*Basis(Vector3.UP,PI*0.5)
	for i in count:
		var z:=(float(i)+0.5)/float(count)*depth-depth*0.5
		var m:=_leaf_tile(town_root,p+Vector3(0,0,z),depth/count*1.62,slope,Vector3.ZERO,i)
		m.basis=basis.scaled_local(m.scale)


func _twig_walls(p:Vector3,x:float,z:float,h:float,u:float) -> void:
	var fibre:=_mat("vine_binding",Color("#c0a27a"))
	for side:float in [-1,1]:
		for i in 8:
			var zz:=-z+float(i)*z*2.0/7.0
			var q:=p+Vector3(side*(x+0.08*u),0,zz)
			_log(town_root,q,q+Vector3(0.07*u,h+sin(i*2.5)*0.13*u,0),0.17*u,_twig_mat(i))
		for y:float in [0.20,0.76]:
			_log(town_root,p+Vector3(side*(x+0.23*u),h*y,-z),p+Vector3(side*(x+0.23*u),h*y,z),0.10*u,fibre)
	for i in 10:
		var xx:=-x+2.0*x*float(i)/9.0
		var q:=p+Vector3(xx,0,-z-0.1*u)
		_log(town_root,q,q+Vector3(0,h+sin(i*1.8)*0.1*u,0),0.17*u,_twig_mat(i))

func _mesh(parent: Node3D, model: Mesh, p: Vector3, mat: Material, rotation_deg := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = model
	m.material_override = mat
	m.position = p
	m.rotation_degrees = rotation_deg
	parent.add_child(m)
	return m


func _box(parent: Node3D, p: Vector3, dim: Vector3, mat: Material, solid := false, rot := Vector3.ZERO) -> MeshInstance3D:
	# Reuse primitive resources; creating hundreds of identical GPU buffers on
	# the first frame puts unnecessary pressure on the renderer and driver.
	if not _town_boxes.has(dim):
		var proto := BoxMesh.new()
		proto.size = dim
		_town_boxes[dim] = proto
	var b: BoxMesh = _town_boxes[dim]
	var m := _mesh(parent, b, p, mat, rot)
	if solid:
		var body := StaticBody3D.new()
		m.add_child(body)
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dim
		c.shape = shape
		body.add_child(c)
	return m


func _log(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	if _town_log == null:
		_town_log = CylinderMesh.new()
		_town_log.top_radius = 0.85
		_town_log.bottom_radius = 1.0
		_town_log.height = 1.0
		_town_log.radial_segments = 7
	var m := _mesh(parent, _town_log, (a + b) * 0.5, mat)
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled_local(Vector3(radius, a.distance_to(b), radius))
	return m


func _sphere(parent: Node3D, p: Vector3, dim: Vector3, mat: Material) -> MeshInstance3D:
	if _town_sphere == null:
		_town_sphere = SphereMesh.new()
		_town_sphere.radius = 0.5
		_town_sphere.height = 1.0
		_town_sphere.radial_segments = 9
		_town_sphere.rings = 5
	var m := _mesh(parent, _town_sphere, p, mat)
	m.scale = dim
	return m


func _terrain_color(x: float, z: float) -> Color:
	var h := terrain_height(x, z)
	var noise := sin(x * 0.15 + z * 0.11) * 0.045 + sin(z * 0.27 - x * 0.13) * 0.028
	var color := Color("#66864c").lerp(Color("#86945c"), clampf(h / 12.0, 0.0, 1.0))
	if absf(x - river_x(z)) < 10.0:
		color = color.lerp(Color("#a08a69"), 1.0 - smoothstep(5.0, 10.0, absf(x - river_x(z))))
	return color.lightened(noise) if noise > 0 else color.darkened(-noise)


func _build_terrain() -> void:
	var n := roundi(TERRAIN_HALF * 2.0 / TERRAIN_STEP)
	var stride := n + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var heights := PackedFloat32Array()
	var indices := PackedInt32Array()
	# Build the indexed grid directly, with one vertex per sample and no
	# SurfaceTool indexing/normal-generation pass over duplicate triangles.
	for iz in stride:
		for ix in stride:
			var x := -TERRAIN_HALF + ix * TERRAIN_STEP
			var z := -TERRAIN_HALF + iz * TERRAIN_STEP
			var h := terrain_height(x, z)
			verts.append(Vector3(x,h,z)*s)
			normals.append(Vector3(terrain_height(x-1,z)-terrain_height(x+1,z),2.0,terrain_height(x,z-1)-terrain_height(x,z+1)).normalized())
			colors.append(_terrain_color(x,z))
			heights.append(h/TERRAIN_STEP)
	for iz in n:
		for ix in n:
			var a := iz * stride + ix
			indices.append_array(PackedInt32Array([a,a+1,a+stride+1,a,a+stride+1,a+stride]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.15
	ground = _mesh(town_root, mesh, Vector3.ZERO, mat)
	var body := StaticBody3D.new()
	body.name = "TownTerrain"
	town_root.add_child(body)
	var c := CollisionShape3D.new()
	# A height field is considerably smaller than the generated triangle soup.
	# Both physics and the terrain mesh use exactly the same samples; uniform
	# scale preserves the grid spacing without a sheared collision transform.
	var heightfield := HeightMapShape3D.new()
	heightfield.map_width = stride
	heightfield.map_depth = stride
	heightfield.map_data = heights
	c.shape = heightfield
	c.scale = Vector3.ONE * TERRAIN_STEP * s
	body.add_child(c)
	# Outside the scenic area, a lower endless floor prevents falling into void.
	var floor_body := StaticBody3D.new()
	town_root.add_child(floor_body)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_shape.position.y = -2.0 * s
	floor_body.add_child(floor_shape)
	_box(town_root, Vector3(0, -2.2, 0) * s, Vector3(1600, 0.2, 1600) * s, _mat("hinterland", Color("#789356")))


func _build_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 100:
		var z0 := -200.0 + i * 4.0
		var z1 := z0 + 4.0
		var a := Vector3(river_x(z0) - 6, 0.04, z0) * s
		var b := Vector3(river_x(z0) + 6, 0.04, z0) * s
		var c := Vector3(river_x(z1) + 6, 0.04, z1) * s
		var d := Vector3(river_x(z1) - 6, 0.04, z1) * s
		for p: Vector3 in [a, b, c, a, c, d]:
			st.set_uv(Vector2(p.x, p.z) / (20.0 * s))
			st.add_vertex(p)
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/town_water.gdshader")
	_mesh(town_root, st.commit(), Vector3.ZERO, mat)


func _road(x: float, z: float, w: float, l: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := maxi(1, ceili(w / 4))
	var nz := maxi(1, ceili(l / 4))
	for i in nx:
		for j in nz:
			var a := x - w * 0.5 + w * i / nx
			var b := z - l * 0.5 + l * j / nz
			var aa := a + w / nx
			var bb := b + l / nz
			for p: Vector3 in [at(a,b,0.07), at(aa,b,0.07), at(aa,bb,0.07), at(a,b,0.07), at(aa,bb,0.07), at(a,bb,0.07)]:
				st.add_vertex(p)
	st.generate_normals()
	_mesh(town_root, st.commit(), Vector3.ZERO, _mat("town_road", Color("#c8b188")))


func _house(x: float, z: float, k: float) -> void:
	var p := at(x, z)
	var first:=town_root.get_child_count()
	var r := _rng.randf()
	var wall := _mat("house_wall_%d" % int(r * 4), Color("#8d6645").lerp(Color("#725b3c"), r))
	var wood := _mat("town_wood", WOOD)
	var dark := _mat("town_wood_dark", DARK_WOOD)
	var roof := _mat("roof_%d" % int(r * 3), LEAF.lerp(Color("#a8b455"), r * 0.65))
	var lamp := _glow("town_window", Color("#ffcd84"), 0.45)
	var q := 5.2 * k * s
	var tall := 5.8 * k * s
	var depth := 4.6 * k * s
	_box(town_root,p+Vector3(0,0.12*s,0),Vector3(q*2,0.24*s,depth*2),wood,true)
	_box(town_root,p+Vector3(0,tall*0.5,-depth),Vector3(q*2,tall,0.35*s),wall,true)
	for side:float in [-1,1]:
		_box(town_root,p+Vector3(side*q,tall*0.5,0),Vector3(0.35*s,tall,depth*2),wall,true)
		_box(town_root,p+Vector3(side*q*0.64,tall*0.5,depth),Vector3(q*0.72,tall,0.35*s),wall,true)
	for sx: float in [-1.0, 1.0]:
		_box(town_root, p + Vector3(sx * q * 0.57, tall + 1.4 * k * s, 0), Vector3(q * 1.29, 0.38 * s, depth * 2.3), roof, true, Vector3(0, 0, -sx * 27))
		_leaf_roof(p+Vector3(sx*q*0.57,tall+1.4*k*s+0.25*s,0),q*1.36,depth*2.4,-sx*27,5)
		for zz: float in [-1.0, 1.0]:
			_log(town_root, p + Vector3(sx*q, 0, zz*depth), p + Vector3(sx*q, tall + 0.15*s, zz*depth), 0.38*s, dark)
			var foot := p + Vector3(sx*q,0,zz*depth)
			var floor := Vector3(foot.x,ground_y(foot)-0.25*s,foot.z)
			if floor.y < foot.y:
				_log(town_root,floor,foot+Vector3.UP*0.2*s,0.40*s,dark)
		_box(town_root, p + Vector3(sx * q * 0.61, tall * 0.61, depth+0.03*s), Vector3(1.7, 1.7, 0.13)*s, dark)
		_box(town_root, p + Vector3(sx * q * 0.61, tall * 0.61, depth+0.12*s), Vector3(1.35, 1.35, 0.09)*s, lamp)
	_log(town_root, p + Vector3(-q, tall, depth), p + Vector3(q, tall, depth), 0.22*s, wood)
	_log(town_root, p + Vector3(0, tall+2.7*k*s, -depth*1.12), p + Vector3(0, tall+2.7*k*s, depth*1.12), 0.32*s, dark)
	_box(town_root, p + Vector3(0, 1.65*s, depth+0.08*s), Vector3(1.8, 3.3, 0.15)*s, dark)
	_twig_walls(p,q,depth,tall,k*s)
	_register_structure(first,p,maxf(q,depth),"house",70.0)
	var door := at(x, z + depth/s + 0.65)
	_add_villager(door, at(x + (2.5 if x < 0 else -2.5), z + 8.5), r)


func _build_castle() -> void:
	castle_center = at(0, CASTLE_Z)
	var wood := _mat("town_wood", WOOD)
	var dark := _mat("town_wood_dark", DARK_WOOD)
	var leaf := _mat("castle_leaf", Color("#658c36"))
	var banner := _mat("town_banner", Color("#63a7a5"))
	var amber := _glow("town_lantern", GOLD, 0.8)
	# Four 14m gaps; wall segments, wooden battlements and leaf-roofed turrets.
	for side: float in [-1.0, 1.0]:
		for offset: float in [-1.0, 1.0]:
			var a := castle_center + Vector3(offset * 15, 3.6, side * 20) * s
			_box(town_root, a, Vector3(16, 7.2, 1.5)*s, dark, true)
			var b := castle_center + Vector3(side * 23, 3.6, offset * 14) * s
			_box(town_root, b, Vector3(1.5, 7.2, 12)*s, dark, true)
			for i in 11:
				var xx := offset * 15 + (i - 5) * 1.45
				var h := 7.9 + _rng.randf_range(-0.2, 0.7)
				roof_panels.append(_log(town_root, castle_center + Vector3(xx,0,side*20.8)*s, castle_center+Vector3(xx,h,side*20.8)*s, 0.67*s, wood))
			for i in 8:
				var zz := offset*14 + (i-3.5)*1.5
				_log(town_root,castle_center+Vector3(side*23.8,0,zz)*s,castle_center+Vector3(side*23.8,8,zz)*s,0.67*s,wood)
		for zside: float in [-1.0, 1.0]:
			var p := castle_center + Vector3(side * 23, 0, zside*20)*s
			_box(town_root, p + Vector3(0,5.5,0)*s, Vector3(8,11,8)*s, wood, true)
			_box(town_root, p + Vector3(0,10.6,0)*s, Vector3(9.4,0.7,9.4)*s, dark, true)
			for sx: float in [-1.0,1.0]:
				_box(town_root,p+Vector3(sx*2.7,13,0)*s,Vector3(6,0.55,10)*s,leaf,true,Vector3(0,0,-sx*32))
			_log(town_root,p+Vector3(0,14.4,0)*s,p+Vector3(0,18,0)*s,0.18*s,dark)
			_box(town_root,p+Vector3(1.6,16.9,0)*s,Vector3(3.2,1.7,0.08)*s,banner)
			_sphere(town_root,p+Vector3(0,7.9,4.2)*s,Vector3.ONE*0.8*s,amber)
	# High timber arch over front gap: plenty of space below it for a drone.
	for sx: float in [-1.0,1.0]:
		_log(town_root,castle_center+Vector3(sx*7.5,0,20)*s,castle_center+Vector3(sx*7.5,11,20)*s,0.6*s,wood)
	_box(town_root,castle_center+Vector3(0,11.3,20)*s,Vector3(16.2,0.75,2.4)*s,leaf,true)
	_road(0, CASTLE_Z, 14, 43)


func _field(x: float, z: float, w: float, depth: float) -> void:
	for i in 10:
		var xx := x - w*0.5 + (i+0.5)*w/10
		var p := at(xx,z,0.045)
		_box(town_root,p,Vector3(w/10*0.80,0.12,depth)*s,_mat("field_soil",Color("#98714b")))
		for j in 9:
			var zz := z - depth*0.5 + (j+0.5)*depth/9
			var sz := _rng.randf_range(0.48,1.1)
			_sphere(town_root,at(xx,zz,0.36*sz),Vector3(0.65,0.9,0.65)*sz*s,_mat("crops_%d"%(i%2),Color("#8da53b") if i%2==0 else Color("#c0ad47")))


func _town_bridge(z: float) -> void:
	var x := river_x(z)
	var center := Vector3(x, 1.3, z) * s
	var wood := _mat("town_wood", WOOD)
	_box(town_root, center, Vector3(22,0.65,10)*s,wood,true)
	for i in 12:
		_box(town_root,center+Vector3(-10.2+i*1.85,0.35,0)*s,Vector3(1.7,0.12,9.7)*s,_mat("plank_light", Color("#a67e50")))
	for side: float in [-1,1]:
		_log(town_root,center+Vector3(-10.5,1.8,side*4.8)*s,center+Vector3(10.5,1.8,side*4.8)*s,0.20*s,wood)
		for i in 5:
			var p := center + Vector3(-10.5+i*5.25,0.3,side*4.8)*s
			_log(town_root,p,p+Vector3.UP*1.8*s,0.19*s,wood)


func _build_depot() -> void:
	depot = at(0, 5, 0.4)
	var ring := TorusMesh.new()
	ring.inner_radius = 4.4*s
	ring.outer_radius = 4.65*s
	_depot_ring = _mesh(town_root,ring,depot,_glow("depot_ring",Color("#78e2bb"),1.0))
	_box(town_root,depot-Vector3.UP*0.3*s,Vector3(8,0.22,8)*s,_mat("market", Color("#c9a673")),true)
	# Central stockpile with a low leaf canopy; fly over or through the arc.
	for i in 5:
		var a := depot + Vector3(-3.3,0.3+i*0.12,-2.3+i*0.55)*s
		_log(town_root, a, a+Vector3.RIGHT*2.5*s,0.28*s,_mat("town_wood", WOOD))


func _build_landmarks() -> void:
	var wood := _mat("town_wood", WOOD)
	var trees := _mat("town_tree",Color("#588044"))
	var tree2 := _mat("town_tree2",Color("#90a755"))
	for i in 48:
		var a := _rng.randf()*TAU
		var radius := _rng.randf_range(103,173)
		var x := cos(a)*radius
		var z := sin(a)*radius
		if absf(x-river_x(z)) < 13:
			continue
		var p := at(x,z)
		var h := _rng.randf_range(8,19)
		_log(town_root,p,p+Vector3(0,h,0)*s,0.55*s,wood)
		_sphere(town_root,p+Vector3(0,h,0)*s,Vector3(h*0.88,h*0.7,h*0.78)*s,trees if i%2==0 else tree2)
	# Gardens and small flowers framed along the quiet square, clear of the street.
	for i in 32:
		var x := (-1.0 if i%2==0 else 1.0)*_rng.randf_range(9.5,14.0)
		var z := _rng.randf_range(7.5,26.0)
		var p := at(x,z,0.3)
		_log(town_root,p-Vector3.UP*0.3*s,p+Vector3.UP*0.45*s,0.05*s,trees)
		_sphere(town_root,p+Vector3.UP*0.5*s,Vector3(0.42,0.24,0.42)*s,_mat("flower_%d"%(i%3),[Color("#f3d37e"),Color("#e9a1a1"),Color("#e7e2c5")][i%3]))


func _add_villager(home: Vector3, stroll: Vector3, seed: float) -> void:
	var root := Node3D.new()
	town_root.add_child(root)
	root.position = stroll
	var cloth := _mat("villager_%d"%int(seed*4),Color("#73baa3").lerp(Color("#d4ae71"), seed))
	var body := _sphere(root,Vector3(0,0.48,0.12)*s,Vector3(0.56,0.58,0.77)*s,cloth)
	_sphere(root,Vector3(0,0.78,-0.23)*s,Vector3.ONE*0.48*s,_mat("villager_head",Color("#ac8052")))
	for sign_x: float in [-1,1]:
		_log(root,Vector3(sign_x*0.16,0.83,-0.29)*s,Vector3(sign_x*0.27,1.16,-0.37)*s,0.035*s,_mat("town_wood_dark",DARK_WOOD))
		for i in 3:
			_log(root,Vector3(sign_x*0.16,0.42,(i-1)*0.20)*s,Vector3(sign_x*0.43,0.04,(i-1)*0.24)*s,0.045*s,_mat("town_wood_dark",DARK_WOOD))
	villagers.append({node=root, body=body, home=home, stroll=stroll, seed=seed, hidden=false})


func update_villagers(dt: float, clock: float, enemies: Array, peaceful: bool) -> void:
	for v: Dictionary in villagers:
		var root: Node3D = v.node
		var danger := false
		if not peaceful:
			for e: SwarmEnemy in enemies:
				if is_instance_valid(e) and e.hp > 0.0 and root.position.distance_squared_to(e.position) < pow(15.0*s,2):
					danger = true
					break
		if bool(v.hidden) and not peaceful:
			continue
		if bool(v.hidden):
			v.hidden = false
			root.visible = true
		var destination: Vector3 = v.home if danger else v.stroll + Vector3(sin(clock*0.38+float(v.seed)*TAU)*2.5*s,0,0)
		var flat := destination-root.position
		flat.y = 0.0
		if danger and flat.length() < 0.5*s:
			v.hidden = true
			root.visible = false
			continue
		if flat.length() > 0.06*s:
			var next := root.position.move_toward(root.position+flat, (5.0 if danger else 1.2)*s*dt)
			next.y = ground_y(next)
			root.position = next
			root.rotation.y = lerp_angle(root.rotation.y,atan2(-flat.x,-flat.z),minf(1,dt*9))
		(v.body as MeshInstance3D).position.y = (0.48+0.075*sin(clock*(14 if danger else 5)+float(v.seed)*10))*s


## Cache original materials and switch geometry/colliders only on a stage change.
func _register_structure(first:int, p:Vector3, radius:float, kind:String, hp:float) -> int:
	var parts:Array[Dictionary]=[]
	for i in range(first,town_root.get_child_count()):
		var node:=town_root.get_child(i)
		var meshes:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
		if node is MeshInstance3D: meshes.push_front(node)
		for child:Node in meshes:
			var mesh:=child as MeshInstance3D
			parts.append({node=mesh,mat=mesh.material_override,colliders=mesh.find_children("*","CollisionShape3D",true,false)})
	parts.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return a.node.global_position.y>b.node.global_position.y)
	var rubble:Array[MeshInstance3D]=[]
	var dark:=_mat("broken_timber",Color("#56442f"))
	for i in 8:
		var angle:=float(i)*2.39996
		var q:=p+Vector3(cos(angle),0,sin(angle))*radius*(0.68+0.12*float(i%3))
		q.y=ground_y(q)+0.13*s
		var m:MeshInstance3D
		if i%3==0:
			m=_leaf_tile(town_root,q,0.7*s,1.5*s,Vector3(8,rad_to_deg(angle),12),i)
		else:
			m=_log(town_root,q,q+Vector3(cos(angle),0.13,sin(angle))*(0.85+float(i%3)*0.45)*s,0.10*s,dark)
		m.hide()
		rubble.append(m)
	structures.append({kind=kind,p=p,radius=radius,hp=hp,max_hp=hp,stage=0,parts=parts,rubble=rubble})
	return structures.size()-1


func _stage_material(original:Material, stage:int) -> Material:
	if stage==0 or not original is StandardMaterial3D:
		return original
	var k:="%d_%d"%[original.get_instance_id(),stage]
	if not _damage_materials.has(k):
		var mat:=original.duplicate() as StandardMaterial3D
		mat.albedo_color=mat.albedo_color.lerp(Color("#5b5040"),0.14*stage)
		mat.emission_energy_multiplier*=maxf(0.08,1.0-0.23*stage)
		_damage_materials[k]=mat
	return _damage_materials[k]


func _refresh_structure(id:int) -> void:
	var b:=structures[id]
	var f:=clampf(float(b.hp)/float(b.max_hp),0.0,1.0)
	var stage:=clampi(floori((1.0-f)*5.0+0.0001),0,4)
	if stage==int(b.stage): return
	b.stage=stage
	var parts:Array=b.parts
	var removed:=mini(parts.size()-1,ceili(parts.size()*[0.0,0.0,0.23,0.56,0.88][stage]))
	for i in parts.size():
		var part:Dictionary=parts[i]
		var mesh:MeshInstance3D=part.node
		var present:=i>=removed
		mesh.visible=present
		mesh.material_override=_stage_material(part.mat,stage)
		for shape:CollisionShape3D in part.colliders:
			shape.set_deferred("disabled",not present)
	for i in b.rubble.size():
		b.rubble[i].visible=i<stage*2


func damage_structure(id:int,amount:float) -> void:
	if id<0 or id>=structures.size() or id==key_structure: return
	var b:=structures[id]
	b.hp=maxf(0.0,float(b.hp)-maxf(amount,0.0))
	_refresh_structure(id)


func damage_near(p:Vector3,amount:float) -> void:
	var best:=INF
	var target:=-1
	for i in structures.size():
		var b:=structures[i]
		if i!=key_structure and float(b.hp)<=0.0: continue
		var d:=Vector2(p.x-b.p.x,p.z-b.p.z).length()-float(b.radius)
		if d<best:
			best=d
			target=i
	if target>=0 and best<8*s:
		damage_structure(target,amount)


func structure_operational(id:int) -> bool:
	return id>=0 and id<structures.size() and int(structures[id].stage)<4


func repair_structures(fraction:float) -> void:
	for i in structures.size():
		if i==key_structure: continue
		var b:=structures[i]
		b.hp=minf(float(b.max_hp),float(b.hp)+float(b.max_hp)*fraction)
		_refresh_structure(i)


func show_integrity(fraction: float) -> void:
	if key_structure<0: return
	var b:=structures[key_structure]
	b.hp=clampf(fraction,0.0,1.0)*float(b.max_hp)
	_refresh_structure(key_structure)

func set_repair_phase(active: bool) -> void:
	_depot_ring.material_override = _glow("depot_repair",Color("#f0d275"),1.8) if active else _glow("depot_ring",Color("#78e2bb"),1.0)
