class_name SBSimMap
extends BandoMap
## De simulator van Starbreaker: een eindeloze neonbaan. De obstakels zelf maakt SBTraining;
## hier alleen het startplatform (met botsing, zodat de drone erop kan staan).

const LANE_W := 10.0
const LANE_H := 8.0


func build_map() -> void:
	s = L.s
	var body := StaticBody3D.new()
	L.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 0.2, 2.4) * s
	cs.shape = bs
	cs.position = Vector3(0, 0.1, 0) * s
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bs.size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.07, 0.1)
	m.metallic = 0.6
	m.roughness = 0.35
	mi.material_override = m
	mi.position = cs.position
	L.add_child(mi)
	# Neonrand om het platform
	for k in 4:
		var e := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(2.45, 0.04, 0.06) * s if k < 2 else Vector3(0.06, 0.04, 2.45) * s
		e.mesh = em
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(0.3, 0.95, 1.0) * 3.0
		e.material_override = gm
		var o := 1.2 * s
		e.position = Vector3(0, 0.2 * s, -o if k == 0 else o) if k < 2 else Vector3(-o if k == 2 else o, 0.2 * s, 0)
		L.add_child(e)
	L.spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.26 * s, 0))
