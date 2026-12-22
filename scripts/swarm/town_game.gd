class_name TownGame
extends SwarmGame
## King of the Hill: protect the key, invest collected gold in the empire,
## and hold an ever larger perimeter against progressively tougher armies.

const OFFER_STEP := 24
const REST_SECONDS := 8.0
const START_DEFENSES := ["rocket","turret","mine"]
const DEFENSES := {
	"rocket": {name="Rocket launcher", icon="missiles", cost=28, range=41.0, rate=2.8, dmg=32.0, desc="Homing rockets. Prioritizes bosses and hits nearby enemies."},
	"turret": {name="Repeater turret", icon="blaster", cost=12, range=25.0, rate=0.65, dmg=15.0, desc="Quick shots at approaching insects."},
	"harpoon": {name="Harpoon launcher", icon="smart", cost=19, range=32.0, rate=2.2, dmg=25.0, desc="Pins enemies and briefly stuns them."},
	"cannon": {name="Seed cannon", icon="missiles", cost=28, range=40.0, rate=3.0, dmg=40.0, desc="Heavy explosive splash against groups."},
	"mine": {name="Mine launcher", icon="cryo", cost=32, range=33.0, rate=3.6, dmg=48.0, desc="Lobs proximity mines into ground formations."},
	"repair": {name="Reinforce", icon="armor", cost=16, desc="Repairs 60 integrity and strengthens the key house."},
}
var town: TownMap
var town_hp := 260.0
var town_max_hp := 260.0
var empire_rank := 1
var wallet := 0
var gold_earned := 0
var gold_spent := 0
var next_offer_at := OFFER_STEP
var shop_offers: Array[Dictionary] = []
var defense_lv := {"rocket":0,"turret":0,"harpoon":0,"cannon":0,"mine":0,"repair":0}
var start_defense:=""
var defenses: Array[Dictionary] = []
var defense_shots: Array[Dictionary] = []
var shop: HillMerchant
var repair_t := 0.0
var _town_attack_t := 1.0
var _town_clock := 0.0
var _shop_latch := false


func setup(sess: FlightSession) -> void:
	super.setup(sess)
	town = map as TownMap
	town_max_hp = [440.0,340.0,270.0][diff]
	town_hp = town_max_hp
	drone.garden_ground_bounce = false


func _ready() -> void:
	super._ready()
	shop = HillMerchant.new()
	shop.game = self
	add_child(shop)
	_open_initial_defense.call_deferred()


func _open_initial_defense() -> void:
	if not start_defense.is_empty() or over: return
	var offers:Array[Dictionary]=[]
	for id:String in START_DEFENSES:
		var card:=_offer(id)
		card.cost=0
		offers.append(card)
	shop.open(offers,true)


func choose_start_defense(id:String) -> bool:
	if not start_defense.is_empty() or not id in START_DEFENSES or over: return false
	start_defense=id
	defense_lv[id]=1
	defenses.append(town.build_defense(id,0))
	Sound.play("ding")
	return true


func best_key() -> String:
	return "hill_best"


func alt(p: Vector3) -> float:
	return p.y-town.ground_y(p)


func world_block(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 0.00001:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a,b)
	q.exclude = [drone.get_rid()]
	q.collide_with_areas = false
	return level.get_world_3d().direct_space_state.intersect_ray(q)


func perimeter() -> float:
	return minf(62.0,7.5+float(empire_rank-1)*2.65)*s


func threat() -> float:
	# Expanding invites greater numbers, while even a player who never buys
	# anything faces the endlessly growing pressure of successive bosses.
	return 1.0 + 0.028*float(empire_rank-1) + 0.012*float(wave-1)


func _enemy_cap() -> int:
	return mini(190,super._enemy_cap()+mini(55,2*(empire_rank-1)))


func _enemy_rate() -> float:
	return super._enemy_rate()*minf(threat(),2.8)


func _enemy_health_mult() -> float:
	return super._enemy_health_mult()*threat()


func _enemy_damage_mult() -> float:
	return super._enemy_damage_mult()*sqrt(threat())


func _army_target() -> Vector3:
	return town.castle_center+Vector3.UP*1.5*s


func _spawn_point(force_air: bool) -> Vector3:
	var a := rng.randf()*TAU
	var dist := maxf(34.0*s,perimeter()+rng.randf_range(24.0,38.0)*s)
	var p := ground_point(town.castle_center+Vector3(cos(a),0,sin(a))*dist)
	if force_air:
		p.y += rng.randf_range(4,13)*s
	return p


func _boss_spawn_point() -> Vector3:
	var a := rng.randf()*TAU
	return ground_point(town.castle_center+Vector3(cos(a),0,sin(a))*(perimeter()+32*s))+Vector3.UP*5*s


func _aa_site_position(siege: bool) -> Vector3:
	var a := rng.randf()*TAU
	return ground_point(town.castle_center+Vector3(cos(a),0,sin(a))*(perimeter()+(45.0 if siege else rng.randf_range(18,26))*s))


func should_relocate(e: SwarmEnemy) -> bool:
	return not e.boss and e.position.distance_to(town.castle_center)>170*s


func _spawn(dt: float) -> void:
	if repair_t <= 0.0:
		super._spawn(dt)


func enemy_aim_point(e: SwarmEnemy) -> Vector3:
	if e.kind == "ant_catapult":
		return town.castle_center+Vector3.UP*2*s
	if e.anchored or e.kind in ["rocket_beetle","brood_carrier"]:
		return super.enemy_aim_point(e)
	if e.position.distance_to(dpos)<6.0*s and not e.boss:
		return super.enemy_aim_point(e)
	if e.boss or e.seed_f<82.0:
		# Enemies attack a point on the increasingly broad outer perimeter.
		var angle := e.seed_f*0.176
		var target := ground_point(town.castle_center+Vector3(cos(angle),0,sin(angle))*maxf(0.0,perimeter()-3*s))
		if e.air:
			target.y += 3.5*s
		return target
	return super.enemy_aim_point(e)


func catapult_target(_dp: Vector3) -> Vector3:
	return town.castle_center+Vector3.UP*1.6*s


func _rocket_burst(p: Vector3, dmg: float, what := "cricket rocket") -> void:
	super._rocket_burst(p,dmg,what)
	if what=="catapult seed" and Vector2(p.x-town.castle_center.x,p.z-town.castle_center.z).length()<perimeter()+4*s:
		town.damage_near(p,dmg*1.25)
		damage_town(dmg*0.75)


func damage_town(amount: float) -> void:
	if repair_t>0.0 or over:
		return
	town_hp=maxf(0.0,town_hp-amount)
	town.show_integrity(town_hp/town_max_hp)
	if town_hp<=0.0:
		_game_over()


func loss_title() -> String:
	return "THE KEY IS LOST" if town_hp<=0.0 else super.loss_title()


func _process(dt: float) -> void:
	var was_rest := repair_t>0.0
	super._process(dt)
	if over:
		return
	_town_clock += dt
	if is_instance_valid(town.key_root):
		town.key_root.rotation.y = _town_clock*0.55
		town.key_root.position.y = town.castle_center.y+(2.5+sin(_town_clock*2.0)*0.12)*s*TownMap.KEY_SCALE
	town.update_villagers(dt,_town_clock,enemies,not started or repair_t>0.0)
	if not started:
		return
	if was_rest:
		wave_time=maxf(0.0,wave_time-dt)
		repair_t=maxf(0.0,repair_t-dt)
		if repair_t<=0.0:
			_army_t=3.0
			_aa_t=8.0
	else:
		_town_attack_t -= dt
		if _town_attack_t<=0.0:
			_town_attack_t=1.0
			_tick_town_attack()
		_update_defenses(dt)
	if over:
		return
	var held := Calibration.bumper_pressed(true) or Input.is_physical_key_pressed(KEY_E)
	if held and not _shop_latch and can_shop():
		open_shop()
	_shop_latch=held


func _tick_town_attack() -> void:
	var pressure := 0.0
	for e: SwarmEnemy in enemies:
		if not is_instance_valid(e) or e.hp<=0 or e.anchored or e.objective or e.army_worker or e.stun_t>0:
			continue
		var p := e.position-town.castle_center
		if Vector2(p.x,p.z).length()<perimeter()+1.5*s and alt(e.position)<10*s:
			var hit:=4.5 if e.boss else (0.40 if e.air else 0.32)
			pressure+=hit
			town.damage_near(e.position,hit*2.0*[0.60,1.0,1.22][diff])
	if pressure>0.0:
		# Larger perimeter increases exposed frontage: no artificial forced loss.
		var exposure := 1.0+float(empire_rank-1)*0.042+float(wave-1)*0.035
		damage_town(pressure*exposure*[0.60,1.0,1.22][diff])


func _kill(e: SwarmEnemy) -> void:
	if is_instance_valid(e) and not e.objective and not is_instance_valid(e.weak_of):
		loot.drop_coins(e.position+Vector3.UP*e.radius*0.55,12 if e.boss else (3 if e.kind in SIEGE_CONSTRUCTIONS else 1))
	super._kill(e)


func collect_empire_coins(count: int) -> void:
	wallet += count
	gold_earned += count
	if gold_earned>=next_offer_at and shop_offers.is_empty() and _can_afford_offer():
		_make_offers()


func _price(id: String) -> int:
	return int(DEFENSES[id].cost)+(0 if id=="repair" else 5*int(defense_lv[id]))


func _can_afford_offer() -> bool:
	for id: String in DEFENSES:
		if _price(id)<=wallet:
			return true
	return false


func _offer(id: String) -> Dictionary:
	var data: Dictionary=DEFENSES[id]
	var rank:=int(defense_lv[id])+1
	var desc:=String(data.desc)
	if id=="rocket" and rank>1:
		desc=["Wider blast and +damage.","Twin homing salvo.","EMP blast stuns nearby enemies.","Triple homing salvo."][mini(rank-2,3)] if rank<=5 else "+damage, range and fire rate."
	elif id=="turret" and rank>1:
		desc=["Rapid fire and extra range.","Twin burst.","Ricochet: hits another nearby enemy.","Triple burst."][mini(rank-2,3)] if rank<=5 else "+damage, range and fire rate."
	elif id=="mine" and rank>1:
		desc=["Larger proximity and blast radius.","Two mines per launch.","Vortex pulls and briefly stuns enemies.","Three mines per launch."][mini(rank-2,3)] if rank<=5 else "+damage, range and fire rate."
	return {id=id,name=data.name,icon=data.icon,desc=desc,lv=rank,cost=_price(id)}


func _make_offers() -> void:
	var cheap: Array[String]=[]
	var costly: Array[String]=[]
	for id: String in DEFENSES:
		if _price(id)<=wallet:
			cheap.append(id)
		else:
			costly.append(id)
	# Prefer mixed affordability, but prices remain fixed: saving is rewarded
	# and a wealthy player may legitimately afford all three offers.
	cheap.shuffle()
	costly.shuffle()
	var ids: Array[String]=[]
	if not start_defense.is_empty():
		ids.append(start_defense)
		cheap.erase(start_defense)
		costly.erase(start_defense)
	if not cheap.is_empty() and (ids.is_empty() or _price(ids[0])>wallet):
		ids.append(cheap.pop_back())
	if not costly.is_empty() and ids.size()<3 and (ids.is_empty() or _price(ids[0])<=wallet or ids.size()==1):
		ids.append(costly.pop_back())
	var remaining: Array[String]=cheap+costly
	remaining.shuffle()
	while ids.size()<3 and not remaining.is_empty():
		ids.append(remaining.pop_back())
	ids.shuffle()
	shop_offers.clear()
	for id: String in ids:
		shop_offers.append(_offer(id))
	town.set_merchant_ready(true)
	Sound.play("levelup",1.1,-7.0)


func can_shop() -> bool:
	return not over and not choosing and not get_tree().paused and not shop_offers.is_empty() and dpos.distance_to(town.depot)<22*s


func open_shop() -> void:
	if can_shop():
		shop.open(shop_offers)


func resolve_shop(index: int) -> bool:
	if shop_offers.is_empty() or over:
		return false
	if index>=0:
		if index>=shop_offers.size():
			return false
		var offer: Dictionary=shop_offers[index]
		var cost:=int(offer.cost)
		if wallet<cost:
			return false
		wallet-=cost
		gold_spent+=cost
		_buy(String(offer.id))
	# Skip is free; all earlier threshold crossings remain banked. If a large
	# purchase drains the wallet, a banked opportunity waits for spendable gold.
	shop_offers.clear()
	next_offer_at+=OFFER_STEP
	town.set_merchant_ready(false)
	if gold_earned>=next_offer_at and _can_afford_offer():
		_make_offers()
	return true


func _grow_empire() -> void:
	empire_rank+=1
	town_max_hp+=16.0
	town_hp=minf(town_max_hp,town_hp+16.0)
	town.grow_empire(empire_rank)
	town.show_integrity(town_hp/town_max_hp)
	add_fx(town.castle_center,0.5*s,perimeter(),0.55,Color("#8bdfb3"))


func _buy(id: String) -> void:
	defense_lv[id]=int(defense_lv[id])+1
	_grow_empire()
	if id=="repair":
		town_max_hp+=12
		town_hp=minf(town_max_hp,town_hp+60)
		town.repair_structures(0.35)
	else:
		# New tower on first purchase and every third rank. Existing towers
		# of the same kind gain rate/damage on every purchase.
		var rank:=int(defense_lv[id])
		if rank==1 or (rank-1)%3==0:
			if defenses.size()<24:
				defenses.append(town.build_defense(id,defenses.size()))
	town.show_integrity(town_hp/town_max_hp)
	Sound.play("ding")


func _defense_target(origin: Vector3, reach: float, ground_only: bool, prefer_boss:=false, avoid:SwarmEnemy=null) -> SwarmEnemy:
	var target: SwarmEnemy=null
	var best:=INF
	for e: SwarmEnemy in enemies:
		if not is_instance_valid(e) or e==avoid or e.hp<=0.0 or not e.visible or e.entry_t>0.0 or is_instance_valid(e.weak_of) or (ground_only and (e.air or alt(e.position)>3*s)):
			continue
		var distance:=origin.distance_to(e.position)
		if distance>reach:
			continue
		var urgency:=e.position.distance_to(town.castle_center)+distance*0.35
		if prefer_boss and e.boss: urgency-=1000*s
		if urgency<best:
			best=urgency
			target=e
	return target


func _update_defenses(dt: float) -> void:
	for tower: Dictionary in defenses:
		if not town.structure_operational(int(tower.structure)): continue
		tower.t=float(tower.t)-dt
		if float(tower.t)>0 or defense_shots.size()>=90:
			continue
		var kind:=String(tower.kind)
		var spec: Dictionary=DEFENSES[kind]
		var rank:=int(defense_lv[kind])
		var origin: Vector3=tower.position
		var e:=_defense_target(origin,(float(spec.range)+minf(8.0,rank*0.45))*s,kind=="mine",kind=="rocket")
		if e==null:
			tower.t=0.18
			continue
		var pivot: Node3D=tower.pivot
		var dir:=e.position-origin
		pivot.rotation.y=atan2(-dir.x,-dir.z)
		tower.t=maxf(float(spec.rate)*0.42,float(spec.rate)/(1.0+0.07*(rank-1)))
		var count:=1 if rank<3 or not kind in START_DEFENSES else (2 if rank<5 else 3)
		var dmg:=float(spec.dmg)*(1.0+0.19*(rank-1))/pow(float(count),0.45)
		for i in count:
			_fire_defense(tower,e,dmg,i,count)
	_update_defense_shots(dt)


func _fire_defense(tower: Dictionary,e: SwarmEnemy,dmg:float,lane:=0,count:=1) -> void:
	var kind:=String(tower.kind)
	var start: Vector3=tower.position+Vector3.UP*0.35*s
	var end:=e.position+Vector3.UP*e.radius*0.4
	var side:Vector3=(tower.pivot as Node3D).global_basis.x
	var spread:=float(lane)-float(count-1)*0.5
	start+=side*spread*0.55*s
	var rank:=int(defense_lv[kind])
	if kind=="mine":
		end=ground_point(e.position+e.vel*0.5+side*spread*4.5*s)+Vector3.UP*0.15*s
	var col:=Color("#8ef6c4") if kind=="turret" else (Color("#e8c575") if kind=="harpoon" else Color("#f6a64e"))
	var node:MeshInstance3D
	if kind=="rocket":
		node=MeshInstance3D.new()
		node.mesh=mm_rocket.multimesh.mesh
		node.position=start
		node.scale=Vector3.ONE*0.55*s
		town.town_root.add_child(node)
	else:
		node=town._sphere(town.town_root,start,Vector3(0.22,0.22,0.65 if kind=="harpoon" else 0.38)*s,town._glow("guard_shot_"+kind,col,1.4))
	var duration:=maxf(0.12,start.distance_to(end)/((55.0 if kind=="turret" else 30.0)*s))
	defense_shots.append({kind=kind,node=node,start=start,end=end,target=e,dmg=dmg,t=-0.08*lane,duration=duration,armed=false,life=12.0,rank=rank})
	play_at("shoot" if kind=="turret" else "launch",start,1.2,-11)


func _update_defense_shots(dt:float) -> void:
	var keep: Array[Dictionary]=[]
	for shot: Dictionary in defense_shots.duplicate():
		var node: Node3D=shot.node
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var kind:=String(shot.kind)
		var rank:=int(shot.rank)
		shot.t=float(shot.t)+dt
		if float(shot.t)<0.0:
			keep.append(shot)
			continue
		if not bool(shot.armed):
			var k:=minf(1.0,float(shot.t)/float(shot.duration))
			var e: Variant=shot.target
			if kind=="rocket" and (not is_instance_valid(e) or e.hp<=0):
				e=_defense_target(node.position,12*s,false,true)
				shot.target=e
			if kind in ["turret","harpoon","rocket"] and is_instance_valid(e) and e.hp>0:
				shot.end=e.position+Vector3.UP*e.radius*0.4
			var p: Vector3=(shot.start as Vector3).lerp(shot.end,k)
			if kind in ["cannon","mine"]:
				p.y+=sin(k*PI)*4.0*s
			if kind=="rocket":
				p.y+=sin(k*PI)*2.8*s
				var dir:=p-node.position
				if dir.length_squared()>0.00001:
					node.basis=Basis(Quaternion(Vector3.UP,dir.normalized())).scaled_local(Vector3.ONE*0.55*s)
			node.position=p
			if k<1.0:
				keep.append(shot)
				continue
			if kind=="mine":
				shot.armed=true
				keep.append(shot)
				continue
			if kind=="cannon":
				_defense_blast(p,4.0*s,float(shot.dmg),kind)
			elif kind=="rocket":
				_defense_blast(p,(4.5 if rank>=2 else 3.2)*s,float(shot.dmg),kind,rank)
			elif is_instance_valid(e) and e.hp>0:
				var before:=dmg_src
				dmg_src="hill_"+kind
				if kind=="harpoon":
					e.stun_t=maxf(e.stun_t,0.45 if e.boss else 1.25)
					if not e.boss and e.air:
						e.position.y=maxf(ground_point(e.position).y+0.3*s,e.position.y-2.0*s)
				damage(e,float(shot.dmg),p)
				if kind=="turret" and rank>=4:
					var ricochet:=_defense_target(p,6*s,false,false,e)
					if is_instance_valid(ricochet):
						_spark(ricochet.position,Color("#a1f2c0"),5)
						damage(ricochet,float(shot.dmg)*0.55,ricochet.position)
				dmg_src=before
				_spark(p,Color("#a1f2c0"),4)
		else:
			shot.life=float(shot.life)-dt
			var target:=_defense_target(node.position,(5.0 if rank>=2 else 3.8)*s,true)
			if target!=null:
				_defense_blast(node.position,(7.0 if rank>=2 else 5.0)*s,float(shot.dmg),kind,rank)
			elif float(shot.life)>0:
				keep.append(shot)
				continue
		node.queue_free()
	# Boss death can clear shots while a hit is being resolved.
	defense_shots=keep.filter(func(x:Dictionary)->bool: return is_instance_valid(x.node) and not x.node.is_queued_for_deletion())


func _defense_blast(p:Vector3,radius:float,dmg:float,kind:String,rank:=1) -> void:
	var previous:=dmg_src
	dmg_src="hill_"+kind
	for e: SwarmEnemy in enemies.duplicate():
		if is_instance_valid(e) and e.hp>0 and e.position.distance_to(p)<radius+e.radius:
			if rank>=4 and kind in ["mine","rocket"]:
				e.stun_t=maxf(e.stun_t,0.3 if e.boss else 1.1)
				if not e.boss and not e.anchored:
					if kind=="mine":
						var pulled:=e.position.lerp(p,0.52)
						pulled.y=maxf(ground_point(pulled).y+0.25*s,pulled.y)
						e.position=pulled
					elif e.air:
						e.position.y=maxf(ground_point(e.position).y+0.3*s,e.position.y-2.8*s)
			damage(e,dmg*(1.0-0.35*clampf(e.position.distance_to(p)/radius,0,1)),p)
	dmg_src=previous
	add_fx(p,0.3*s,radius,0.4,Color("#9f8cff") if rank>=4 and kind in ["rocket","mine"] else Color("#ffc16d"))
	play_at("boom",p,1.0,-6)


func _boss_dead(e: SwarmEnemy) -> void:
	super._boss_dead(e)
	_grow_empire()
	town_hp=minf(town_max_hp,town_hp+town_max_hp*0.055)
	town.show_integrity(town_hp/town_max_hp)
	town.repair_structures(0.25)
	repair_t=REST_SECONDS
	# Brief recovery between waves; the loot and empire stay intact.
	for enemy: SwarmEnemy in enemies.duplicate():
		if is_instance_valid(enemy):
			enemy.hp=0.0
			enemy.queue_free()
	enemies.clear()
	_shield_guards.clear()
	_army_squads.clear()
	_aa_sites.clear()
	_grass_trap_pairs.clear()
	_nest.clear()
	eproj.clear()
	for warning: Dictionary in tells:
		if is_instance_valid(warning.node): warning.node.queue_free()
	tells.clear()
	for hazard: Dictionary in pools+acid_bubbles:
		if is_instance_valid(hazard.node): hazard.node.queue_free()
	pools.clear()
	acid_bubbles.clear()
	acid_t=0.0
	for web: Dictionary in webs.webs:
		if is_instance_valid(web.node): web.node.queue_free()
	webs.webs.clear()
	webs.shots.clear()
	for shot: Dictionary in defense_shots:
		if is_instance_valid(shot.node): shot.node.queue_free()
	defense_shots.clear()
	stuck=0.0
	frozen=0.0
	burns.clear()
	_reset_siege_weight()
	_town_attack_t=1.0


func make_result() -> Dictionary:
	var result:=super.make_result()
	result.town_integrity=roundi(100.0*town_hp/town_max_hp)
	result.empire_rank=empire_rank
	result.gold_spent=gold_spent
	result.gold_remaining=wallet
	result.coin_credits=0
	return result


func draw_town_hud(c: Control,font:Font,sz:Vector2) -> void:
	var f:=town_hp/town_max_hp
	var rect:=Rect2(sz.x-225,70,200,12)
	var color:=Color("#73dcb6").lerp(Color("#ee694a"),1.0-f)
	c.draw_rect(rect,Color(0,0,0,0.6))
	c.draw_rect(Rect2(rect.position,Vector2(rect.size.x*f,rect.size.y)),color)
	c.draw_rect(rect,color,false)
	var text:="KINGDOM %d  ·  %d%%"%[empire_rank,ceili(f*100)]
	c.draw_string_outline(font,rect.position+Vector2(0,-5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color.BLACK)
	c.draw_string(font,rect.position+Vector2(0,-5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
	var xy:=rect.position+Vector2(0,31)
	var label:="LB / E  ·  MERCHANT" if not shop_offers.is_empty() else "%d/%d  ·  NEXT OFFER"%[clampi(OFFER_STEP-maxi(0,next_offer_at-gold_earned),0,OFFER_STEP),OFFER_STEP]
	c.draw_string_outline(font,xy,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,3,Color.BLACK)
	c.draw_string(font,xy,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#f5cf7c"))
	if not shop_offers.is_empty() and dpos.distance_to(town.depot)>=22*s:
		var local:=drone.camera.global_basis.inverse()*(town.depot-drone.camera.global_position)
		var angle:=atan2(local.x,-local.z)
		var ctr:=Vector2(sz.x*0.5,145)
		var d:=Vector2(sin(angle),-cos(angle))
		var side:=Vector2(-d.y,d.x)
		c.draw_colored_polygon(PackedVector2Array([ctr+d*13,ctr-d*7+side*7,ctr-d*7-side*7]),Color("#f5cf7c"))
