class_name TownGame
extends SwarmGame
## Defend the persistent town instead of merely surviving. All upgrades, weapons,
## boss progression and insect siege systems are inherited from Swarm.

const REPAIR_SECONDS := 20.0
const WOOD_HP := 12.0
var town: TownMap
var town_hp := 360.0
var town_max_hp := 360.0
var repair_t := 0.0
var carried_wood := 0
var stored_wood := 0
var wood_delivered := 0
var wood_drops: Array[Dictionary] = []
var _town_attack_t := 1.0
var _repair_tick := 0.0
var _town_clock := 0.0


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	town = map as TownMap
	town_max_hp = [480.0, 360.0, 300.0][diff]
	town_hp = town_max_hp
	# The flat garden's y=0 safety clamp is incompatible with a real hillside.
	# Ordinary physics collision and crash recovery still function here.
	drone.garden_ground_bounce = false


func best_key() -> String:
	return "town_best"


func alt(p: Vector3) -> float:
	return p.y - town.ground_y(p)


func world_block(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 0.00001:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [drone.get_rid()]
	q.collide_with_areas = false
	return level.get_world_3d().direct_space_state.intersect_ray(q)


func _army_target() -> Vector3:
	return town.castle_center + Vector3.UP * 1.5 * s


func _spawn_point(force_air: bool) -> Vector3:
	var a := rng.randf()*TAU
	var distance := rng.randf_range(70.0, 95.0)*s
	var p := town.castle_center + Vector3(cos(a),0,sin(a))*distance
	p = ground_point(p)
	if force_air:
		p.y += rng.randf_range(4,13)*s
	return p


func _boss_spawn_point() -> Vector3:
	var a := rng.randf_range(0.1, PI-0.1)
	var p := town.castle_center + Vector3(cos(a),0,sin(a))*64.0*s
	return ground_point(p) + Vector3.UP*5.0*s


func _aa_site_position(siege: bool) -> Vector3:
	# Spawn far enough out that workers build visibly rather than in a house.
	var a := rng.randf_range(-PI*0.95, 0.0)
	if rng.randf() < 0.5:
		a = -a
	var p := town.castle_center + Vector3(cos(a),0,sin(a))*(rng.randf_range(46,51) if not siege else 72.0)*s
	# Avoid constructing inside the houses south of the castle.
	if p.z > 0.0 and absf(p.x) < 59.0*s:
		p.z = -75.0*s
	return ground_point(p)


func should_relocate(e: SwarmEnemy) -> bool:
	return not e.boss and e.position.distance_to(town.castle_center) > 160.0*s


func _pick_kind() -> String:
	# No levitating ground-only towers on the slopes; the defense roster still
	# includes all ordinary insects, formations, elites and siege builders.
	var pool := _wave_kinds()
	var total := 0.0
	for weight: float in pool.values():
		total += weight
	var r := rng.randf()*total
	for k: String in pool:
		r -= float(pool[k])
		if r <= 0.0:
			return k
	return "ant"


func _spawn(dt: float) -> void:
	if repair_t <= 0.0:
		super._spawn(dt)


func enemy_aim_point(e: SwarmEnemy) -> Vector3:
	if e.kind == "ant_catapult":
		return town.castle_center + Vector3.UP*2.0*s
	if e.anchored or e.kind == "rocket_beetle" or e.kind == "brood_carrier":
		return super.enemy_aim_point(e)
	# Aggressive infantry and flying raiders press toward the castle, but
	# nearby pilots can distract them. Other insects still pursue the pilot.
	if e.position.distance_to(dpos) < 7.0*s and not e.boss:
		return super.enemy_aim_point(e)
	if e.boss or e.seed_f < 72.0:
		var target := town.castle_center
		if e.air:
			target.y += 5.0*s
		return target
	return super.enemy_aim_point(e)


func catapult_target(_dp: Vector3) -> Vector3:
	return town.castle_center + Vector3.UP*1.6*s


func _rocket_burst(p: Vector3, dmg: float, what := "cricket rocket") -> void:
	super._rocket_burst(p,dmg,what)
	if what == "catapult seed" and p.distance_to(town.castle_center) < 29.0*s:
		damage_town(dmg*0.90)


func damage_town(amount: float) -> void:
	if repair_t > 0.0 or over:
		return
	town_hp = maxf(0.0, town_hp - amount)
	town.show_integrity(town_hp/town_max_hp)
	add_fx(town.castle_center + Vector3.UP*2*s, 0.5*s, 5*s, 0.38, Color(1.0,0.43,0.16,0.75))
	if town_hp <= 0.0:
		_game_over()


func loss_title() -> String:
	return "TOWN LOST" if town_hp <= 0.0 else super.loss_title()


func _process(dt: float) -> void:
	var was_repair := repair_t > 0.0
	super._process(dt)
	if over:
		return
	_town_clock += dt
	town.update_villagers(dt,_town_clock,enemies,not started or repair_t>0.0)
	if not started:
		return
	if was_repair:
		wave_time = maxf(0.0,wave_time-dt)
		repair_t = maxf(0.0,repair_t-dt)
		_repair_tick -= dt
		if _repair_tick <= 0.0:
			_repair_tick = 0.45
			repair_from_stock()
		if repair_t <= 0.0:
			town.set_repair_phase(false)
			_army_t = 3.0
			_aa_t = 8.0
			Sound.play("boss",1.3,-8.0)
	else:
		_town_attack_t -= dt
		if _town_attack_t <= 0.0:
			_town_attack_t = 1.0
			_tick_town_attack()
	_collect_wood(dt)


func _tick_town_attack() -> void:
	var pressure := 0.0
	for e: SwarmEnemy in enemies:
		if not is_instance_valid(e) or e.hp <= 0.0 or e.anchored or e.objective or e.army_worker or e.stun_t > 0.0:
			continue
		var p := e.position-town.castle_center
		if Vector2(p.x,p.z).length() < 26.0*s and absf(p.y) < 20.0*s:
			pressure += (5.0 if e.boss else (0.95 if e.air else 0.65))
	if pressure > 0.0:
		damage_town(minf(pressure,[7.0,11.0,15.0][diff]) * [0.65,1.0,1.22][diff])


func _kill(e: SwarmEnemy) -> void:
	if e.kind in SIEGE_CONSTRUCTIONS:
		_drop_wood(e.position, 6 if e.kind == "ant_catapult" else (10 if e.kind=="siege_laser" else 4))
	super._kill(e)


func _drop_wood(p: Vector3, count: int) -> void:
	if wood_drops.size() >= 60:
		# Merge rather than lose an earned resource bundle.
		var item := wood_drops[0]
		item.count = int(item.count) + count
		return
	var root := Node3D.new()
	town.town_root.add_child(root)
	root.position = ground_point(p) + Vector3.UP*0.8*s
	for i in 3:
		var a := Vector3(-0.75,0.12+i*0.12,(i-1)*0.36)*s
		town._log(root,a,a+Vector3.RIGHT*1.5*s,0.24*s,town._mat("loot_wood",Color("#d3a462")))
	var ring := TorusMesh.new()
	ring.inner_radius = 1.0*s
	ring.outer_radius = 1.11*s
	town._mesh(root,ring,Vector3.ZERO,town._glow("wood_marker",Color("#f5cf7c"),1.1))
	wood_drops.append({node=root,count=count,base=root.position,phase=rng.randf()*TAU})


func _collect_wood(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for item: Dictionary in wood_drops:
		var n: Node3D = item.node
		n.rotate_y(dt*1.2)
		n.position = item.base + Vector3.UP*sin(_town_clock*2.7+float(item.phase))*0.17*s
		if dpos.distance_to(n.position) < 4.5*s:
			carried_wood += int(item.count)
			add_fx(n.position,0.1*s,1.8*s,0.4,Color("#f5cf7c"))
			_play2d("pickup",1.0,-5.0)
			n.queue_free()
		else:
			keep.append(item)
	wood_drops = keep
	if carried_wood > 0 and dpos.distance_to(town.depot) < 6.5*s:
		stored_wood += carried_wood
		wood_delivered += carried_wood
		carried_wood = 0
		_play2d("pickup",0.7,-2.0)
		add_fx(town.depot,0.5*s,5.0*s,0.7,Color("#78e2bb"))


func repair_from_stock() -> void:
	# Called only during the post-boss repair window. Wood may be banked any
	# time, but the castle never repairs while an attack is in progress.
	if repair_t <= 0.0 or stored_wood <= 0 or town_hp >= town_max_hp:
		return
	stored_wood -= 1
	town_hp = minf(town_max_hp,town_hp+WOOD_HP)
	town.show_integrity(town_hp/town_max_hp)
	add_fx(town.castle_center+Vector3.UP*2*s,0.6*s,5.0*s,0.55,Color("#98edaa"))


func _boss_dead(e: SwarmEnemy) -> void:
	super._boss_dead(e)
	repair_t = REPAIR_SECONDS
	_repair_tick = 0.0
	town.set_repair_phase(true)
	# Surviving attackers retreat immediately: no residual hits or hidden
	# construction attacks during the repair window. Loot already earned stays.
	for enemy: SwarmEnemy in enemies.duplicate():
		if is_instance_valid(enemy):
			enemy.hp = 0.0
			enemy.queue_free()
	enemies.clear()
	_shield_guards.clear()
	_army_squads.clear()
	_aa_sites.clear()
	_grass_trap_pairs.clear()
	_nest.clear()
	eproj.clear()
	for warning: Dictionary in tells:
		if is_instance_valid(warning.node):
			warning.node.queue_free()
	tells.clear()
	for hazard: Dictionary in pools + acid_bubbles:
		if is_instance_valid(hazard.node):
			hazard.node.queue_free()
	pools.clear()
	acid_bubbles.clear()
	acid_t = 0.0
	for web: Dictionary in webs.webs:
		if is_instance_valid(web.node):
			web.node.queue_free()
	webs.webs.clear()
	webs.shots.clear()
	stuck = 0.0
	frozen = 0.0
	burns.clear()
	_reset_siege_weight()
	_town_attack_t = 1.0


func make_result() -> Dictionary:
	var result := super.make_result()
	result.town_integrity = roundi(100.0*town_hp/town_max_hp)
	result.wood_delivered = wood_delivered
	return result


func draw_town_hud(c: Control, font: Font, sz: Vector2) -> void:
	var fraction := town_hp/town_max_hp
	var rect := Rect2(sz.x-225,70,200,12)
	var color := Color("#73dcb6").lerp(Color("#ee694a"),1.0-fraction)
	c.draw_rect(rect,Color(0,0,0,0.65))
	c.draw_rect(Rect2(rect.position,Vector2(rect.size.x*fraction,rect.size.y)),color)
	c.draw_rect(rect,color,false)
	c.draw_string_outline(font,rect.position+Vector2(0,-5),"TOWN %d%%"%ceili(fraction*100),HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color.BLACK)
	c.draw_string(font,rect.position+Vector2(0,-5),"TOWN %d%%"%ceili(fraction*100),HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
	var wood_text := "WOOD  %d carried / %d stored"%[carried_wood,stored_wood]
	var xy := rect.position+Vector2(0,30)
	c.draw_string_outline(font,xy,wood_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,3,Color.BLACK)
	c.draw_string(font,xy,wood_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#f5cf7c"))
	if repair_t > 0.0:
		var pos := xy+Vector2(0,20)
		c.draw_string_outline(font,pos,"REPAIR  %ds"%ceili(repair_t),HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color.BLACK)
		c.draw_string(font,pos,"REPAIR  %ds"%ceili(repair_t),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#f5cf7c"))
	# When carrying wood, a small direction arrow leads back to the market.
	if carried_wood > 0:
		var local := drone.camera.global_basis.inverse()*(town.depot-drone.camera.global_position)
		var angle := atan2(local.x,-local.z)
		var center := Vector2(sz.x*0.5,145)
		var d := Vector2(sin(angle),-cos(angle))
		var side := Vector2(-d.y,d.x)
		c.draw_colored_polygon(PackedVector2Array([center+d*13,center-d*7+side*7,center-d*7-side*7]),Color("#f5cf7c"))
