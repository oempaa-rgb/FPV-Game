class_name SwarmLoot
extends Node3D
## Buit in de zwerm-survival:
## - Schatkisten verschijnen af en toe ergens in de buurt (met een lichtzuil zodat je ze ziet).
##   Vlieg ertegenaan of schiet erop om ze open te maken. Er komen munten, energie en soms
##   rupsen uit. De baas laat een gouden kist achter met een gratis upgrade.
## - Munten worden credits voor de garage.
## - Rupsen kruipen weg; vang ze voor pantser-herstel.

const COIN_CREDITS := 5
const BEAM_SH := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.3, 0.6);
varying float h;
void vertex() { h = VERTEX.y + 0.5; }
void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = col.rgb;
	ALPHA = col.a * pow(1.0 - h, 1.6) * (0.35 + rim);
}
"

var game: SwarmGame
var s := 1.0
var rng := RandomNumberGenerator.new()
var chests: Array = []
## Aanvliegen van een kist: zoveel seconden, van zoveel meter hoog
const DROP_T := 1.4
const DROP_H := 32.0
var coins: Array = []
var cats: Array = []
var collected := 0
var _next_chest := 18.0
var mm_coin: MultiMeshInstance3D
var _beam_mesh: CylinderMesh
var _beam_mats: Dictionary = {}


func setup(g: SwarmGame) -> void:
	game = g
	s = g.s
	rng.seed = int(Time.get_ticks_usec()) + 13
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.5
	_beam_mesh.bottom_radius = 0.5
	_beam_mesh.height = 1.0
	_beam_mesh.radial_segments = 12
	_beam_mesh.rings = 1
	_beam_mesh.cap_top = false
	_beam_mesh.cap_bottom = false
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.14
	cm.radial_segments = 10
	cm.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.78, 0.2)
	m.metallic = 0.9
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1.0, 0.65, 0.1)
	m.emission_energy_multiplier = 0.8
	cm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = 200
	mm.visible_instance_count = 0
	mm_coin = MultiMeshInstance3D.new()
	mm_coin.multimesh = mm
	mm_coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm_coin.extra_cull_margin = 16384.0
	add_child(mm_coin)


func _beam_mat(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if not _beam_mats.has(key):
		var sh := Shader.new()
		sh.code = BEAM_SH
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("col", c)
		_beam_mats[key] = m
	return _beam_mats[key]


# ------------------------------------------------------------------ kisten

func spawn_chest(p: Vector3, gold: bool) -> void:
	var space := game is SpaceGame
	var d := SwarmMeshes.supply_pod(gold) if space else SwarmMeshes.chest(gold)
	var root := Node3D.new()
	var gp := game.ground_point(p)
	var u := game.up_at(gp)
	var ax := u.cross(Vector3.FORWARD if absf(u.z) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(ax, u, ax.cross(u)) * Basis(Vector3.UP, rng.randf() * TAU)
	root.transform = Transform3D(b.scaled(Vector3.ONE * (1.7 if not gold else 2.3) * s), gp)
	var base := MeshInstance3D.new()
	base.mesh = d.base
	root.add_child(base)
	var lid := MeshInstance3D.new()
	lid.mesh = d.lid
	lid.position = d.hinge
	root.add_child(lid)
	var beam := MeshInstance3D.new()
	beam.mesh = _beam_mesh
	beam.material_override = _beam_mat(Color(1.0, 0.75, 0.25, 0.55) if not gold else Color(1.0, 0.35, 1.0, 0.7))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.scale = Vector3(0.5, 14.0, 0.5)
	beam.position = Vector3(0, 7.0, 0)
	root.add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.3) if not gold else Color(1.0, 0.4, 1.0)
	light.omni_range = 2.5
	light.light_energy = 1.2
	light.position = Vector3(0, 0.8, 0)
	root.add_child(light)
	add_child(root)
	# Komt aanvliegen: uit de lucht (of in de ruimte: vanaf het moederschip) met een vuurstaart
	var land := gp
	root.position = gp + u * DROP_H * s
	beam.visible = false
	chests.append({node = root, lid = lid, beam = beam, light = light, gold = gold, open = -1.0, hp = 3.0, t = 0.0,
		drop = DROP_T, land = land, up = u})
	game.play_at("launch", gp, 0.6, -2.0)
	if gold:
		game.hud.add_feed("The boss dropped a GOLDEN CHEST!")
	else:
		game.hud.add_feed("A treasure chest appeared!")


## Kist-posities voor de HUD-pijltjes (alleen dichte kisten).
func chest_targets() -> Array:
	var out: Array = []
	for c: Dictionary in chests:
		if float(c.open) < 0.0:
			out.append([(c.node as Node3D).position + Vector3(0, 0.6 * s, 0), bool(c.gold)])
	return out


func _chest_spawner(dt: float) -> void:
	_next_chest -= dt
	if _next_chest > 0.0:
		return
	_next_chest = rng.randf_range(28.0, 40.0)
	var closed := 0
	for c: Dictionary in chests:
		if float(c.open) < 0.0:
			closed += 1
	if closed >= 3:
		return
	var d := rng.randf_range(16.0, 30.0) * s
	spawn_chest(game.spawn_rel(rng.randf_range(-1.4, 1.4), d, 0.0), false)


## Projectiel-veegtest tegen dichte kisten.
func hit_segment(a: Vector3, b: Vector3, r: float) -> bool:
	for c: Dictionary in chests:
		if float(c.open) >= 0.0 or float(c.drop) > 0.0:
			continue
		var cp: Vector3 = (c.node as Node3D).position + game.up_at((c.node as Node3D).position) * 0.5 * s
		var q := Geometry3D.get_closest_point_to_segment(cp, a, b)
		if q.distance_to(cp) < 0.9 * s * (1.35 if c.gold else 1.0) + r:
			c.hp = float(c.hp) - 1.0
			game.spark(q, Color(1.0, 0.8, 0.3), 4)
			if float(c.hp) <= 0.0:
				_open(c)
			return true
	return false


func blast(p: Vector3, r: float) -> void:
	for c: Dictionary in chests:
		if float(c.open) < 0.0 and float(c.drop) <= 0.0 and (c.node as Node3D).position.distance_to(p) < r + 0.5 * s:
			_open(c)


func _open(c: Dictionary) -> void:
	c.open = 0.0
	game.chests_opened += 1
	var p: Vector3 = (c.node as Node3D).position + game.up_at((c.node as Node3D).position) * 0.6 * s * (1.5 if c.gold else 1.0)
	var gold: bool = c.gold
	game.play_at("levelup", p, 1.3, -2.0)
	game.add_fx(p, 0.2 * s, 2.5 * s, 0.5, Color(1.0, 0.8, 0.3, 0.8))
	var n_coins := rng.randi_range(6, 12) if not gold else 30
	for k in n_coins:
		var v := (Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5 + game.up_at(p) * rng.randf_range(1.2, 2.4)) * 2.6 * s
		coins.append({p = p, v = v, t = 0.0, spin = rng.randf_range(4.0, 9.0), ph = rng.randf() * TAU})
	var n_orbs := rng.randi_range(5, 10) if not gold else 18
	for k in n_orbs:
		var off := (Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.7 + game.up_at(p)) * s
		game.orbs.append({p = p + off * 0.3, v = off * 3.0, val = 2 + game.wave, t = rng.randf() * 6.0})
	var n_cats := 0
	var r := rng.randf()
	if not game.has_caterpillars():
		pass
	elif gold:
		n_cats = 2
	elif r < 0.45:
		n_cats = 1
	elif r < 0.6:
		n_cats = 2
	for k in n_cats:
		_spawn_cat((c.node as Node3D).position + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.6 * s)
	var msg := "CHEST OPEN: %d coins" % n_coins
	if n_cats > 0:
		msg += ", %d %s!" % [n_cats, "larva" if n_cats == 1 else "larvae"]
	game.hud.add_feed(msg)
	if gold:
		game.hud.show_message("GOLDEN CHEST: free upgrade!", Color(1.0, 0.5, 1.0), 2.0)
		game.free_upgrade()


func _update_chests(dt: float) -> void:
	var keep: Array = []
	for c: Dictionary in chests:
		var node := c.node as Node3D
		c.t = float(c.t) + dt
		if float(c.drop) > 0.0:
			_drop_step(c, dt)
			keep.append(c)
			continue
		if float(c.open) < 0.0:
			# Deksel wiebelt af en toe: er zit iets in!
			var wig := maxf(0.0, sin(float(c.t) * 2.2) - 0.8) * 2.0
			(c.lid as Node3D).rotation.x = -wig * 0.15
			(c.light as OmniLight3D).light_energy = 1.0 + 0.4 * sin(float(c.t) * 3.0)
			if node.position.distance_to(game.dpos) < 1.8 * s * (1.35 if c.gold else 1.0):
				_open(c)
			elif node.position.distance_to(game.dpos) > 120.0 * s:
				node.queue_free()
				continue
		else:
			c.open = float(c.open) + dt
			var k := clampf(float(c.open) / 0.35, 0.0, 1.0)
			(c.lid as Node3D).rotation.x = -ease(k, 0.3) * 1.9
			(c.beam as Node3D).scale = Vector3(0.5 * (1.0 - k), 14.0, 0.5 * (1.0 - k))
			(c.light as OmniLight3D).light_energy = 2.0 * (1.0 - clampf((float(c.open) - 1.0) / 2.0, 0.0, 1.0))
			if float(c.open) > 6.0:
				# Kist zakt de grond in
				node.position -= game.up_at(node.position) * dt * 0.4 * s
				if float(c.open) > 9.0:
					node.queue_free()
					continue
		keep.append(c)
	chests = keep


## Kist valt naar beneden (versnellend), met vlammen en rook erachter; bij de landing een klap.
func _drop_step(c: Dictionary, dt: float) -> void:
	var node := c.node as Node3D
	var u: Vector3 = c.up
	c.drop = float(c.drop) - dt
	var k := 1.0 - clampf(float(c.drop) / DROP_T, 0.0, 1.0)
	node.position = (c.land as Vector3) + u * DROP_H * s * (1.0 - k) * (1.0 - k)
	(c.light as OmniLight3D).light_energy = 3.0
	(c.light as OmniLight3D).omni_range = 6.0
	var gold: bool = c.gold
	for i in 2:
		var hot := rng.randf() < 0.6
		game.debris.append({p = node.position + u * rng.randf_range(0.0, 0.6) * s,
			v = (u * rng.randf_range(2.0, 5.0) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))) * s,
			t = 0.5, life = 0.5, col = (Color(1.0, 0.6, 0.2) if not gold else Color(1.0, 0.4, 1.0)) if hot else Color(0.35, 0.35, 0.4),
			sz = 0.2 * s, g = 0.0})
	if float(c.drop) <= 0.0:
		node.position = c.land
		(c.beam as Node3D).visible = true
		(c.light as OmniLight3D).omni_range = 2.5
		var p: Vector3 = c.land
		game.add_fx(p + u * 0.3 * s, 0.2 * s, 4.0 * s, 0.45, Color(1.0, 0.75, 0.35, 0.8) if not gold else Color(1.0, 0.45, 1.0, 0.8))
		game.add_fx(p + u * 0.2 * s, 0.1 * s, 2.2 * s, 0.25, Color(1.0, 1.0, 0.85, 1.0))
		for i in 14:
			var a := rng.randf() * TAU
			var side := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD).normalized().rotated(u, a)
			game.debris.append({p = p + u * 0.2 * s, v = (side * rng.randf_range(3.0, 7.0) + u * rng.randf_range(0.5, 2.5)) * s,
				t = 0.7, life = 0.7, col = Color(0.5, 0.48, 0.45), sz = 0.18 * s, g = 6.0})
		game.play_at("boom", p, 1.4, -4.0)


# ------------------------------------------------------------------ munten

## King of the Hill enemy drops. Multiple gold pieces can share one rendered
## coin bundle, so late armies do not create an unbounded amount of geometry.
func drop_coins(p:Vector3,count:int) -> void:
	if count<=0:
		return
	if coins.size()>=190:
		var nearest:Dictionary=coins[0]
		var dist:=INF
		for coin:Dictionary in coins:
			var d:=p.distance_squared_to(coin.p)
			if d<dist:
				dist=d
				nearest=coin
		nearest.count=int(nearest.get("count",1))+count
		nearest.t=0.0
		return
	coins.append({p=p,v=Vector3(rng.randf_range(-1,1),2.0,rng.randf_range(-1,1))*s,t=0.0,spin=rng.randf_range(4,9),ph=rng.randf()*TAU,count=count})


func _update_coins(dt: float) -> void:
	var magnet := (5.0 + 2.0 * int(game.passives.get("magnet", 0))) * s * 1.3
	var keep: Array = []
	for c: Dictionary in coins:
		c.t = float(c.t) + dt
		var p: Vector3 = c.p
		var to := game.dpos - p
		var d := to.length()
		if float(c.t) > 0.6 and d < magnet:
			c.v = (c.v as Vector3).lerp(to / maxf(d, 0.001) * maxf(14.0 * s, d * 5.0), 1.0 - exp(-dt * 7.0))
		else:
			c.v = (c.v as Vector3) + game.grav_dir(p) * 9.0 * s * dt
			if game.alt(p) < 0.12 * s:
				var u := game.up_at(p)
				var vv: Vector3 = c.v
				var vn := vv.dot(u)
				c.v = (vv - u * vn) * 0.6 + u * absf(vn) * 0.35
				p = game.keep_above(p, 0.12 * s)
		c.p = p + (c.v as Vector3) * dt
		if d < 0.8 * s:
			var count:=int(c.get("count",1))
			collected += count
			if game is TownGame:
				(game as TownGame).collect_empire_coins(count)
			else:
				GameState.credits += COIN_CREDITS*count
			game.combo.add_bonus(25*count)
			Sound.play("pickup", 1.8 + rng.randf() * 0.2, -10.0)
			continue
		if float(c.t) > 40.0:
			continue
		keep.append(c)
	coins = keep
	var mm := mm_coin.multimesh
	var n := 0
	for c: Dictionary in coins:
		if n >= mm.instance_count:
			break
		var b := Basis(Vector3.UP, float(c.t) * float(c.spin) + float(c.ph)) * Basis(Vector3.RIGHT, PI * 0.5)
		# Vlak voor de camera krimpen, anders vliegt er een reuzenmunt door beeld
		var near := clampf((c.p as Vector3).distance_to(game.cam_pos) / (2.0 * s), 0.15, 1.0)
		mm.set_instance_transform(n, Transform3D(b.scaled(Vector3.ONE * 0.32 * s * near), c.p))
		n += 1
	mm.visible_instance_count = n


# ------------------------------------------------------------------ rupsen

func _spawn_cat(p: Vector3) -> void:
	var d := SwarmMeshes.larva()
	var root := Node3D.new()
	root.position = Vector3(p.x, 0, p.z)
	root.rotation.y = rng.randf() * TAU
	var body := Node3D.new()
	root.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = d.body
	body.add_child(mi)
	# Zes stompe pootjes die in de lucht spartelen
	var legs: Array[Node3D] = []
	for i in 6:
		var lg := MeshInstance3D.new()
		lg.mesh = d.leg
		lg.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * 0.27, 0.22, -0.32 + int(i / 2) * 0.24)
		body.add_child(lg)
		legs.append(lg)
	body.scale = Vector3.ONE * 0.62 * s
	add_child(root)
	cats.append({node = root, body = body, legs = legs, t = rng.randf() * 3.0, life = 40.0})


func _update_cats(dt: float) -> void:
	var keep: Array = []
	for c: Dictionary in cats:
		var node := c.node as Node3D
		c.t = float(c.t) + dt
		c.life = float(c.life) - dt
		var to := game.dpos - node.position
		var flat := Vector2(to.x, to.z)
		# Tijdens de speed boost zuig je larven op waar je vlak langs/overheen vliegt
		var suck := game.boost_t > 0.0 and to.length() < 3.5 * s
		if suck:
			node.position = node.position.move_toward(game.dpos, dt * 30.0 * s)
			to = game.dpos - node.position
		if to.length() < (1.3 if suck else 0.8) * s:
			game.heal(20.0, "Larva eaten")
			game.add_fx(node.position + Vector3(0, 0.2 * s, 0), 0.1 * s, 1.2 * s, 0.3, Color(0.4, 1.0, 0.3, 0.8))
			game.add_fx(node.position + Vector3(0, 0.3 * s, 0), 0.05 * s, 0.6 * s, 0.25, Color(1.0, 0.2, 0.2, 0.8))
			node.queue_free()
			continue
		if float(c.life) <= 0.0 or flat.length() > 130.0 * s:
			node.queue_free()
			continue
		# Ligt op zijn rug en wiebelt: van links naar rechts rollen, ademen, pootjes spartelen
		var t := float(c.t)
		var body := c.body as Node3D
		var near := 1.0 if flat.length() < 6.0 * s else 0.0
		var wob := sin(t * (2.2 + near * 3.0)) * (0.18 + near * 0.15)
		body.rotation = Vector3(sin(t * 1.3) * 0.06, 0.0, wob)
		var breath := 1.0 + 0.05 * sin(t * 3.0)
		body.scale = Vector3(breath, 1.0 / breath, 1.0) * 0.62 * s
		body.position.y = 0.2 * s
		var legs: Array = c.legs
		for i in legs.size():
			var lg := legs[i] as Node3D
			lg.rotation = Vector3(sin(t * 12.0 + i * 1.7) * 0.6, 0.0, (-1.0 if i % 2 == 0 else 1.0) * (0.4 + sin(t * 9.0 + i) * 0.3))
		keep.append(c)
	cats = keep


## Dichtstbijzijnde larve bij p binnen r (leeg als er geen is), voor Medic Wing.
func nearest_cat(p: Vector3, r: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := r
	for c: Dictionary in cats:
		if not is_instance_valid(c.node) or (c.node as Node).is_queued_for_deletion():
			continue
		var d := (c.node as Node3D).position.distance_to(p)
		if d < bd:
			bd = d
			best = c
	return best


## Rupsen-posities voor de HUD (klein groen pijltje).
func cat_targets() -> Array:
	var out: Array = []
	for c: Dictionary in cats:
		out.append((c.node as Node3D).position + Vector3(0, 0.2 * s, 0))
	return out


func update(dt: float) -> void:
	_chest_spawner(dt)
	_update_chests(dt)
	_update_coins(dt)
	_update_cats(dt)
