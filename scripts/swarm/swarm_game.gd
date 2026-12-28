class_name SwarmGame
extends Node
## Zwerm-survival: overleef golven insect-aliens terwijl je FPV vliegt.
##
## - Je wapens vuren vanzelf. Jij stuurt de drone; de Pulslaser schiet waar je camera heen kijkt.
## - Vijanden laten energie (XP) achter. Zuig die op; bij een nieuw level kies je 1 van 3 upgrades.
## - Elke golf duurt een minuut en eindigt met een baas. Versla de baas voor de volgende golf.
## - Tricks (flips, rolls…) geven ook energie en een korte TRICK BOOST (sneller schieten).
## - Er zijn geen randen: de grond gaat eindeloos door en de zwerm komt van alle kanten.

const WAVE_LEN := 60.0
const SIEGE_CONSTRUCTIONS := ["twig_aa", "ant_catapult", "crossbow", "harpoon_launcher", "siege_laser"]
const BOSSES := ["queen", "mother", "titan"]
const DIFF := [
	# naam, vijand-snelheid, schade, hp, spawn-tempo, richthulp-extra
	["Easy", 0.8, 0.45, 0.75, 0.65, 4.0],
	["Normal", 0.95, 0.85, 0.95, 0.88, 1.0],
	["Hard", 1.18, 1.45, 1.3, 1.35, -1.5],
	# Alleen voor Starbreaker-missies (Insanity)
	["Insanity", 1.4, 2.2, 1.75, 1.75, -3.0],
]

var session: FlightSession
var drone: Drone
var level: Level
var hud: HUD
var combo: ComboSystem
var map: SwarmMap
var s := 1.0
var diff := 1

var started := false
var over := false
var time := 0.0
var wave := 1
var wave_time := 0.0
var siege_weight_t := 0.0
var siege_weight_duration := 1.0
var siege_weight_multiplier := 1.0
var _siege_base_mass := 0.0
var boss: SwarmEnemy = null
var boss_spawned := false

var hp := 100.0
var max_hp := 100.0
var inv := 0.0
var hurt_flash := 0.0
var xp := 0
var lvl := 1
var xp_need := 10
var pending := 0
var choosing := false
## Energie-bolletjes vallen naar de grond (uit in Starbreaker-missies: daar zweven ze in de ruimte).
var orbs_fall := true
## Stofzuiger: na een (barrel) roll worden even ALLE energie-bolletjes naar je toe gezogen.
var vacuum_t := 0.0
var vacuum_cd := 0.0
const VACUUM_CD := 20.0
const OVERLOAD_AT := 100.0       # boven deze waarde: Shield Overload-explosie
var _roll_xp_t := 0.0             # zolang > 0 geeft opgeraapte XP schild
const VACUUM_TIME := 2.0
var rerolls := 2         # nieuwe keuzes trekken, twee keer per run
var kills := 0
## Kills per wapen/ability: dmg_src is de bron van de schade die nu wordt uitgedeeld.
var dmg_src := ""
var kills_by := {}
var dmg_by := {}   # echte schade per wapen (overkill telt niet mee)
## Perks die aan staan voor deze run (SwarmPerks; alleen in Survival)
var perks := {}
var perks_new: Array = []
var _perks_done := false
var oshield := 0.0        # Nanoshield: extra schild uit de reparatie bij volle HP
var overcharge_pool := 0.0
var overcharge_kills := 0
const OVERCHARGE_SHIELD_TIME := 5.0
var overcharge_t := 0.0
var overcharge_burst_t := 0.0
var overcharge_soul_flash_t := 0.0
var overcharge_visual_charge := 0.0
var _overcharge_fx_cd := 0.0
var overcharge_souls: Array = []
var _overcharge_releasing := false
var _salvo_serial := 0
var missile_salvos: Dictionary = {}
const MISSILE_BOSS_SALVO_CAP := 0.40
const MISSILE_MISS_CHANCE := 0.20
var _active_missile_salvo: Dictionary = {}
var burns: Dictionary = {}
var _shield_hits := 0     # Iron Bubble: hoeveel klappen het schild nog opvangt (0 = gewoon op tijd)
var _gusts := 0           # Hurricane: elke 3e Prop Wash
var _kills_save_t := 0.0
var trick_boost := 0.0
## Zwevende schadegetallen: {p, up, val, crit, t, life, eid, side}
var dmg_nums: Array = []
var crits := 0
# Stats voor de badges op het eindscherm
var chests_opened := 0
var dmg_taken := 0.0
var tricks_done := 0
var abilities_fired := 0
var bosses_killed := 0
var bosses_spawned := 0
var auto_pick := false

var weapons := {"blaster": 1}
var passives := {}
## Trick-abilities (id -> level) en hun toestand
var abilities := {}
var ab_cd := {}           # id -> resterende cooldown
var _ab_pending := {}     # {id, t, calm}: trick gedaan, wacht tot je strak doorvliegt
var shield_t := 0.0
## Flip Shield vangt maximaal zoveel schade op (geen volledig pantser meer).
const SHIELD_CAP := 25.0
var shield_pool := 0.0
var shield_max := 1.0
var blast_flash := 0.0   # oranje flits over het beeld bij een Flip Blast
var shake := 0.0
var _blast_rings: Array = []  # {d: vertraging, r, life, col}
var storm_t := 0.0
var _storm_tick := 0.0
var boost_t := 0.0
# Throttle punch: vol gas, gas helemaal dicht en meteen weer vol = korte speed boost (altijd beschikbaar)
const PUNCH_CD := 2.5
const PUNCH_TIME := 0.8
const PUNCH_DMG := 12.0
var punch_cd := 0.0
## Dash-ladingen: normaal 1; met Double Dash (vrij bij 3 wapens op max) spaar je er 2 op.
var punch_charges := 1
var double_dash := false
## Gekozen speciale perks (SwarmUpgrades.SPECIALS)
var specials := {}
var momentum_charge := 0.0
var momentum_flash_t := 0.0
var afterimage_t := 0.0
var afterimage_node: Node3D
var afterimage_pos := Vector3.ZERO
var afterimage_start := Vector3.ZERO
var afterimage_goal := Vector3.ZERO
var afterimage_forward := Vector3.FORWARD
var afterimage_fire_cd := 0.0
var afterimage_shots := 0
var storm_clouds: Array = []


## Cooldown van de barrel roll-stofzuiger (Quick Roll halveert hem)
func vacuum_cd_max() -> float:
	return VACUUM_CD * (0.5 if specials.has("quick_roll") else 1.0) * (0.75 if specials.has("myco_flux") else 1.0)
var _punch_state := 0   # 0 = wacht op vol gas, 1 = vol gas, 2 = gas dicht (wacht op vol)
var _punch_t := 0.0
var punches := 0
var _boost_dir := Vector3.ZERO
var _shield_mesh: MeshInstance3D
var cds := {}

var dpos := Vector3.ZERO
var dvel := Vector3.ZERO
var cam_fwd := Vector3.FORWARD
var cam_pos := Vector3.ZERO

var enemies: Array[SwarmEnemy] = []
var proj: Array = []
var eproj: Array = []
var orbs: Array = []
var debris: Array = []
var fx: Array = []
var pulse_rings: Array = [] # {p, axis, r0, r1, t, life, col}
var bolts: Array = []
var _day_t := 0.0
var day_force := -1.0   # test: dagdeel vastzetten (0..1)
var mine_zones: Array = []   # [{c, ring, rx, rz}] doelovalen van de Lure Mines
var mine_aim_t := 0.0
var mine_fade := 0.0
var tesla_locks: Array = []   # [{e, p, i, at, pinged}] tijdens het locken
var tesla_lock_t := 0.0
var tesla_events: Array = []   # bliksemsprongen die nog moeten gebeuren
var _tesla_clock := 0.0
var _tesla_end_t := -1.0
var _tesla_total := 0
var tesla_seek := false
var _tesla_seek_t := 0.0
var _tesla_wait := 0.0
const TESLA_LOCK_TIME := 0.9
## Magneetklem: paren vijanden die naar elkaar toe getrokken worden
var magnet_pairs: Array = []
## Hoe snel vijanden opnieuw schieten (missies zetten dit lager)
var enemy_fire_mult := 1.0
## Extra vijand-hp per golf
var hp_per_wave := 0.3
var smart_targets: Array = []
var smart_projectile_targets: Array = []
## Doelwit binnen het richtvierkant (voor de HUD)
var aim_target: SwarmEnemy = null
var bolt_col := Color(0.3, 0.9, 1.0)
var grid := {}
const CELL := 4.0

var rng := RandomNumberGenerator.new()
var _spawn_acc := 0.0
var _burst_t := 15.0
## Insectenleger: geordende aanvalsgolven naast de bestaande baasgolven.
var army_assault := 0
var _army_t := 4.0
var _army_squads: Array = []
var _construction_serial := 0
var _grass_enemy_t := 12.0
var _grass_trap_pairs: Array = []
var _shield_guards: Array[SwarmEnemy] = []
var _aa_t := 10.0
var _aa_sites: Array = []
const SIEGE_BUILD_TIME := 16.0
const CASTLE_AURA := 18.0
var _siege_t := 12.0
var _castle_root: Node3D
var _castle_center := Vector3.ZERO
var _castle_turrets: Array[SwarmEnemy] = []
var _castle_convert_t := 0.0
var _castle_brood_t := 0.0
var _queen_perches: Array[Dictionary] = []
var _queen_generators: Array[SwarmEnemy] = []
var _queen_generators_ready := false
var orbit_discs: Array[Dictionary] = []
var _disc_angle := 0.0
var _disc_heading := Vector3.ZERO
var nova_flash_t := 0.0 # kort HUD-signaal zodra Shockwave pulseert
var nova_burst_t := 0.0 # aanvullende FPV-puls bij de 3D-ring
var static_charge_t := 0.0
var _static_fx_t := 0.0
const MAX_BLOOD_MARKS := 120
var blood_marks: Array = []
var mm_blood: MultiMeshInstance3D
## Krekels: timer tot de volgende, en treffers op zwakke plekken (voor schade-dubbeltelling).
var _cricket_t := 8.0
var _weak_frame := {}  # bron -> frame waarin de neus geraakt werd
var _host_frame := {}  # bron -> frame waarin het lijf zelf geraakt werd
var weak_hits := 0
## Medic Wing: de larve die nu opgehaald wordt.
var _fetch: Dictionary = {}
var _pickup_snd := 0.0
var _shoot_snd := 0.0
var _regen_acc := 0.0

var mm_proj: MultiMeshInstance3D
var mm_rocket: MultiMeshInstance3D
var mm_rocket_flame: MultiMeshInstance3D
var mm_orb: MultiMeshInstance3D
var mm_deb: MultiMeshInstance3D
var mm_fx: MultiMeshInstance3D
var mm_pulse_glow: MultiMeshInstance3D
var mm_souls: MultiMeshInstance3D
var mm_pulse_core: MultiMeshInstance3D
var mm_disc: MultiMeshInstance3D
var mm_mine: MultiMeshInstance3D
var lightning: MeshInstance3D
var _imesh: ImmediateMesh
var wings: Array = []   # Prop Wash-vleugelklappen [{t, size, nodes}]
var _wing_mesh: ArrayMesh
# Sweep Laser: hoe lang de straal nog brandt, en een tikje-teller voor de schade
var beam_t := 0.0
## Sweep Laser lock-on: vlak voor het vuren 0,6 s richten. Zit je vizier binnen ~10° van een vijand,
## dan klikt de lock vast en volgt de straal dat doelwit (zolang het binnen ~16° blijft).
var beam_lock_t := 0.0
var beam_target: SwarmEnemy = null
var beam_cluster_anchor := Vector3.INF # vaste positie van het eerste lock-doel
var beam_point := Vector3.INF # werkelijk zichtbare straalpunt, ook tijdens de overgang
var beam_trace_point := Vector3.INF
var beam_sweep_from := Vector3.INF
var beam_sweep_elapsed := 0.0
var beam_sweep_duration := 0.0
const BEAM_LOCK_TIME := 0.75
var beam_aim_deg := 10.0   # compacte centrale auto-aim-kegel (10–16 graden)
var beam_seek := false     # laser is klaar maar zoekt nog een doelwit
var _beam_tick := 0.0
# Wingman Drones: kleine hulpdrones die met je meevliegen
var wingmen: Array[Node3D] = []
var _wing_cd: Array[float] = []
var _wing_ang := 0.0
var muzzle: OmniLight3D
var ui: SwarmHUD
var webs: SwarmWebs
var loot: SwarmLoot
## Hoe lang de drone nog vastzit in een web
var stuck := 0.0
## Bevroren door een ijsbol (vries-turret): drone trager, ijs op het scherm.
var frozen := 0.0
const FREEZE_MAX := 2.4
# Eindbaas-trucs: waarschuwingen (cirkels/strepen die vollopen), zuurplassen, zuur op je drone
var tells: Array = []
var pools: Array = []
## Zuurbellen die uit de plassen opstijgen en in de lucht ploffen.
var acid_bubbles: Array = []
var _bubble_prev_dpos := Vector3.INF
var acid_t := 0.0
var _acid_tick := 0.0
var _players: Array[AudioStreamPlayer3D] = []
var _pnext := 0


func setup(sess: FlightSession) -> void:
	session = sess
	drone = sess.drone
	level = sess.level
	hud = sess.hud
	combo = sess.combo
	map = level.bando as SwarmMap
	s = level.s
	diff = clampi(GameState.swarm_difficulty, 0, 2)
	rng.seed = int(Time.get_ticks_usec())
	if insect_army_enabled():
		hud.minimal_combat_text = true
		drone.garden_ground_bounce = true
		sess.tricks.allow_trippy_spin = false
		_army_t = 12.0 if diff == 0 else 7.0
		if diff == 0:
			max_hp = 125.0
			hp = max_hp
			xp_need = 8
	if sess.level_def.get("survival", false):
		for id: String in GameState.perks_on:
			if SwarmPerks.unlocked(id) and SwarmPerks.PERKS.has(id):
				perks[id] = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var world := level.get_parent() as Node3D
	mm_proj = _mm(world, _proj_mesh(), _glow_mm_mat(false), 600)
	mm_rocket = _mm(world, _rocket_mesh(), null, 300)
	mm_rocket_flame = _mm(world, _rocket_flame_mesh(), _glow_mm_mat(false), 300)
	mm_orb = _mm(world, _orb_mesh(), _glow_mm_mat(false), 500)
	mm_deb = _mm(world, _deb_mesh(), _deb_mat(), 500)
	if insect_army_enabled():
		var stain := CylinderMesh.new()
		stain.top_radius = 0.5
		stain.bottom_radius = 0.5
		stain.height = 1.0
		stain.radial_segments = 8
		stain.rings = 1
		var bm := StandardMaterial3D.new()
		bm.vertex_color_use_as_albedo = true
		bm.roughness = 0.82
		mm_blood = _mm(world, stain, bm, MAX_BLOOD_MARKS)
	mm_fx = _mm(world, _fx_mesh(), _glow_mm_mat(true), 80)
	var ring_mat := _pulse_ring_mat()
	mm_pulse_glow = _mm(world, _pulse_ring_mesh(0.80), ring_mat, 24)
	mm_souls = _mm(world, _orb_mesh(), _glow_mm_mat(false), 48)
	mm_pulse_core = _mm(world, _pulse_ring_mesh(0.965), ring_mat, 24)
	mm_disc = _mm(world, _disc_mesh(), null, 24)
	mm_mine = _mm(world, _mine_mesh(), null, 40)
	_imesh = ImmediateMesh.new()
	lightning = MeshInstance3D.new()
	lightning.mesh = _imesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	lm.albedo_color = Color(2.5, 2.5, 3.0)
	lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.no_depth_test = false
	lightning.material_override = lm
	lightning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(lightning)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(0.4, 0.9, 1.0)
	muzzle.omni_range = 3.0 * s
	muzzle.light_energy = 0.0
	muzzle.shadow_enabled = false
	drone.add_child(muzzle)
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 8.0 * s
		p.max_db = 3.0
		world.add_child(p)
		_players.append(p)
	webs = SwarmWebs.new()
	webs.setup(self)
	world.add_child(webs)
	loot = SwarmLoot.new()
	loot.setup(self)
	world.add_child(loot)
	ui = SwarmHUD.new()
	ui.game = self
	add_child(ui)
	drone.crashed.connect(_on_crash)
	combo.trick_performed.connect(_on_trick)
	_intro()


func _intro() -> void:
	hud.add_feed("SWARM (%s): arm and fly!" % DIFF[diff][0])
	hud.add_feed("Weapons fire on their own. Vacuum up the energy.")
	if insect_army_enabled():
		hud.add_feed("Watch for marching squads and enemy engineers.")
	if not perks.is_empty():
		var names: PackedStringArray = []
		for id: String in perks:
			names.append(String(SwarmPerks.PERKS[id].name))
		hud.add_feed("Perks: " + ", ".join(names))


## De drone is gearmd: het spel begint.
func _on_start() -> void:
	hud.show_message("WAVE 1", Color(1.0, 0.85, 0.3), 2.0)
	Sound.play("boss", 1.6, -6.0)


## Botst een schot tussen a en b ergens tegenaan (muren, schepen, missiedoelen)?
## Geeft de raycast-uitkomst terug, of {} als er niets in de weg zit. Op de vlakke zwermkaart
## doen we dit niet (daar zijn de grond, webben en kisten genoeg).
func world_block(_a: Vector3, _b: Vector3) -> Dictionary:
	return {}


## Naam van het record in GameState (zwerm en ruimtestation hebben elk hun eigen record).
func best_key() -> String:
	return "swarm_best"


## De tuin is de enige modus met insectenlegers. De afgeleide SpaceGame/SBMission blijven apart.
func insect_army_enabled() -> bool:
	return map != null and session != null and bool(session.level_def.get("survival", false))


func hud_head() -> String:
	return "WAVE %d / ASSAULT %d" % [wave, maxi(1, army_assault)] if insect_army_enabled() else "WAVE %d" % wave


# ================================================================== hoofdlus

func _process(delta: float) -> void:
	dpos = drone.global_position
	dvel = drone.linear_velocity
	cam_pos = drone.camera.global_position
	cam_fwd = -drone.camera.global_basis.z
	if map != null:
		map.update(dpos)
	_update_fx(delta)
	_tesla_events_tick(delta)
	_update_daycycle(delta)
	_update_wings(delta)
	_update_debris(delta)
	_update_blood_marks(delta)
	_update_shake(delta)
	_update_nums(delta)
	if over:
		_render()
		return
	if not started:
		if drone.armed:
			started = true
			_on_start()
		_render()
		return
	var dt := delta
	_tick_siege_weight(dt)
	time += dt
	wave_time += dt
	inv = maxf(0.0, inv - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)
	trick_boost = maxf(0.0, trick_boost - dt)
	nova_flash_t = maxf(0.0, nova_flash_t - dt)
	nova_burst_t = maxf(0.0, nova_burst_t - dt)
	_update_overcharge(dt)
	_update_expansion_buffs(dt)
	_update_abilities(dt)
	_update_static(dt)
	dmg_src = ""
	_pickup_snd -= dt
	_shoot_snd -= dt
	var nano: int = passives.get("nano", 0)
	var regen := 0.3 * nano + (0.5 if specials.has("myco_regen") else 0.0)
	if regen > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + regen * dt)
	elif nano > 0 and perks.has("regen_shield"):
		var cap := oshield_cap()
		if oshield < cap:
			oshield = minf(cap, oshield + 1.2 * nano * dt)
			if oshield >= cap:
				hud.add_feed("Nanoshield charged")
	_spawn(dt)
	if insect_army_enabled():
		_update_army_squads(dt)
		_update_aa_sites(dt)
		_update_spider_traps(dt)
		_update_castle(dt)
	_update_stage_boss()
	for e: SwarmEnemy in enemies.duplicate():
		e.weapon_heat = maxf(0.0, e.weapon_heat - dt * 0.12)
		e.missile_stun_lockout = maxf(0.0, e.missile_stun_lockout - dt)
		e.update(dt, self)
		if over:
			return
		if e.is_queued_for_deletion():
			continue
		if should_relocate(e):
			_relocate(e)
	_rebuild_grid()
	_separate(dt)
	_weapons(dt)
	_update_proj(dt)
	dmg_src = ""
	_kills_save_t += dt
	if _kills_save_t >= 10.0:
		_kills_save_t = 0.0
		save_kill_log(false)
	_update_eproj(dt)
	_update_tells(dt)
	_update_pools(dt)
	_update_burns(dt)
	_contacts()
	_update_orbs(dt)
	_update_bolts(dt)
	webs.update(dt)
	loot.update(dt)
	var cut_web := insect_army_enabled() and weapons.has("disc")
	if webs.drone_check(dpos, cut_web) and (stuck <= 0.0 or cut_web):
		if cut_web:
			stuck = 0.0
			hud.show_message("BOOMERANG WEB SHRED!", Color(1.0, 0.75, 0.3), 0.8)
			_play2d("hit", 1.8, -5.0)
		elif perks.has("web_dash") and boost_t > 0.0:
			# Web Breaker: met de dash scheur je er dwars doorheen
			hud.show_message("WEB TORN!", Color(0.85, 0.95, 1.0), 0.8)
			_spark(dpos, Color(0.95, 0.95, 1.0), 12)
		elif perks.has("web_cutter") and (weapons.has("disc") or weapons.has("blades")):
			# Web Cutter: de schijf/rotorbladen snijden je meteen los
			hud.show_message("WEB CUT!", Color(0.6, 1.0, 0.4), 0.8)
			_spark(dpos, Color(0.9, 1.0, 0.8), 10)
		else:
			stuck = 1.3
			hurt(5.0, "spinnenweb")
			hud.show_message("STUCK IN THE WEB!", Color(0.9, 0.9, 1.0), 1.2)
	if stuck > 0.0 and cut_web:
		stuck = 0.0
	if stuck > 0.0:
		stuck -= dt
		# Kleverig: de drone wordt flink afgeremd en hangt even in de draden
		drone.linear_velocity = drone.linear_velocity * exp(-dt * 7.0)
		drone.angular_velocity = drone.angular_velocity * exp(-dt * 4.0)
	if frozen > 0.0:
		frozen -= dt
		# Bevroren: alles stroef, maar je kunt nog net bijsturen
		drone.linear_velocity = drone.linear_velocity * exp(-dt * 3.2)
		drone.angular_velocity = drone.angular_velocity * exp(-dt * 6.0)
	if wave_time >= WAVE_LEN and not boss_spawned:
		_spawn_boss()
	muzzle.light_energy = maxf(0.0, muzzle.light_energy - dt * 30.0)
	_render()


# ================================================================== wereld (plat of bol)
## De zwerm speelt op een vlakke grond; het ruimtestation (SpaceGame) op een bol. Alles wat met
## "omhoog", "grond" of "zwaartekracht" te maken heeft gaat via deze functies.

## Hoogte boven de grond.
func alt(p: Vector3) -> float:
	return p.y


## Richting "omhoog" op die plek.
func up_at(_p: Vector3) -> Vector3:
	return Vector3.UP


## Richting van de zwaartekracht (lengte 1).
func grav_dir(p: Vector3) -> Vector3:
	return -up_at(p)


## Het punt op de grond onder p.
func ground_point(p: Vector3) -> Vector3:
	return p - up_at(p) * alt(p)


func should_relocate(e: SwarmEnemy) -> bool:
	return e.position.distance_to(dpos) > (110.0 if e.kind != "cricket" else 75.0) * s and not e.boss and e.kind != "larva_generator" and not (e.kind == "elite_wasp" and is_instance_valid(e.queen_guard_home) and e.queen_guard_home.hp > 0.0)


func _army_target() -> Vector3:
	return dpos


## Zorg dat p minstens h boven de grond ligt.
func keep_above(p: Vector3, h: float) -> Vector3:
	var a := alt(p)
	if a < h:
		return p + up_at(p) * (h - a)
	return p


## Een punt op afstand d van de drone, onder een hoek (radialen) t.o.v. waar de camera heen kijkt,
## op hoogte h boven de grond.
func spawn_rel(angle: float, d: float, h: float) -> Vector3:
	var fwd := Vector2(cam_fwd.x, cam_fwd.z)
	var a := (atan2(fwd.y, fwd.x) if fwd.length() > 0.01 else 0.0) + angle
	var p := dpos + Vector3(cos(a) * d, 0, sin(a) * d)
	p.y = h
	return p


## Alleen voor het ruimtestation (SpaceGame); hier niet gebruikt.
func spawn_space(k: String, p: Vector3) -> SwarmEnemy:
	return spawn_enemy(k, p)


func enemy_laser(from: Vector3, v: Vector3, dmg: float, col: Color = Color(0.35, 1.0, 0.35)) -> void:
	eproj.append({p = from, v = v, dmg = dmg, life = 2.5, r = 0.13 * s, col = col, g = 0.0, kind = "bolt"})


func enemy_plasma(from: Vector3, v: Vector3, dmg: float) -> void:
	eproj.append({p = from, v = v, dmg = dmg, life = 5.0, r = 0.38 * s, col = Color(1.0, 0.45, 0.15), g = 0.0})


## Rupsen horen bij de tuin, niet bij het ruimtestation.
func has_caterpillars() -> bool:
	return true


## Halve grootte (in graden) van het richtvierkant van de Pulslaser: alles binnen dat vierkant
## wordt automatisch geraakt (met voorhouden).
func aim_box_deg() -> float:
	# Het geprojecteerde lock-vierkant is 20% kleiner dan de vorige 3×-versie.
	# HUD, targetselectie en voorhouden blijven dezelfde hoek gebruiken.
	var base := 5.1 + float(DIFF[diff][5]) * 0.3 + 0.55 * int(passives.get("optics", 0))
	return rad_to_deg(atan(tan(deg_to_rad(base)) * 2.4))


# ================================================================== spawnen

## Alleen voor tests: vaste mix van vijanden.
var force_kinds := {}


func _wave_kinds() -> Dictionary:
	if not force_kinds.is_empty():
		return force_kinds
	if insect_army_enabled():
		# Nieuwe bedreigingen komen geleidelijk bij, niet allemaal in de eerste twee golven.
		var stage := maxi(1, wave - (1 if diff == 0 else 0))
		var pool := {"ant": 5.0, "fly": 4.5}
		if stage >= 2:
			pool.merge({"wasp": 1.3, "jumper": 0.75}, true)
		if stage >= 3:
			pool.merge({"spitter": 1.0, "mite": 0.55}, true)
		if stage >= 4:
			pool.merge({"dragonfly": 1.0, "acidspitter": 0.5}, true)
		if stage >= 5:
			pool["weaver"] = 0.32
		return pool
	match wave:
		1:
			return {"ant": 5.0, "fly": 4.5, "jumper": 0.8}
		2:
			return {"ant": 4.0, "fly": 4.0, "wasp": 2.0, "spitter": 1.2, "jumper": 1.2, "mite": 1.0}
		3:
			return {"ant": 3.0, "fly": 3.0, "wasp": 2.0, "spitter": 1.6, "dragonfly": 1.2, "jumper": 1.4, "weaver": 0.35, "mite": 1.2, "acidspitter": 0.6}
	return {"ant": 3.0, "fly": 3.0, "wasp": 3.0, "spitter": 1.6, "dragonfly": 2.2, "jumper": 1.6, "weaver": 0.45, "mite": 1.4, "acidspitter": 0.9}


func _pick_kind() -> String:
	# Levende mierentorens (tuin, vanaf golf 4), niet te veel tegelijk
	if wave >= (5 if insect_army_enabled() and diff == 0 else 4) and force_kinds.is_empty() and has_caterpillars() and rng.randf() < (0.025 if insect_army_enabled() else 0.04):
		var n := 0
		for e in enemies:
			if e is SwarmWorm:
				n += 1
		if n < 3 + wave / 6:
			return "ant_tower"
	var w := _wave_kinds()
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k: String in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return "ant"


## Survival-only tuning: andere modi behouden exact hun bestaande moeilijkheid.
func _enemy_cap() -> int:
	if insect_army_enabled():
		return mini(90, 24 + 8 * (wave - 1)) if diff == 0 else mini(190, (38 if diff == 1 else 48) + (15 if diff == 1 else 19) * (wave - 1))
	return int(minf(48.0 + wave * 26.0, 190.0) * [0.75, 1.0, 1.15, 1.35][diff])


func _enemy_rate() -> float:
	if insect_army_enabled():
		return (0.85 + (0.20 if diff == 0 else 0.30) * (wave - 1) + wave_time * (0.008 if diff == 0 else 0.014)) * float(DIFF[diff][4])
	return (0.9 + 0.55 * (wave - 1) + wave_time * 0.025) * float(DIFF[diff][4])


func _enemy_speed_mult() -> float:
	return float(DIFF[diff][1]) * (0.85 if insect_army_enabled() and diff == 0 else 1.0)


func _enemy_health_mult() -> float:
	if insect_army_enabled():
		var late := clampi(wave - 10, 0, 10)
		return (1.0 + (0.18 if diff == 0 else 0.27) * (wave - 1)) * float(DIFF[diff][3]) * (0.76 if diff == 0 else 1.0) * (1.0 + late * [0.015, 0.045, 0.060][diff])
	return (1.0 + 0.42 * (wave - 1)) * float(DIFF[diff][3])


func _enemy_damage_mult() -> float:
	if insect_army_enabled():
		return float(DIFF[diff][2]) * (0.72 if diff == 0 else 1.0) * (1.0 + clampi(wave - 10, 0, 10) * [0.008, 0.025, 0.035][diff])
	return float(DIFF[diff][2])


func _sniper_unlocked() -> bool:
	return insect_army_enabled() and bosses_killed >= 5


func _siege_unlocked() -> bool:
	return insect_army_enabled() and (bosses_killed >= 10 or (wave == 10 and boss_spawned))


func _spawn(dt: float) -> void:
	var cap := _enemy_cap()
	var rate := _enemy_rate()
	var army := insect_army_enabled() and force_kinds.is_empty()
	if army:
		# Minder losse druppels; budget vrijhouden voor aanvallende pelotons.
		rate *= 0.70
	if boss != null:
		rate *= 0.25 if insect_army_enabled() and diff == 0 else 0.5
	_spawn_acc += rate * dt
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		if enemies.size() < cap:
			_spawn_wave_enemy(_pick_kind(), _spawn_point(false))
	_spawn_crickets(dt)
	_fly_nest(dt, cap)
	_hives(dt)
	_stink(dt)
	if army:
		_army_spawn(dt, cap)
		return
	# Af en toe een hele zwerm vliegen tegelijk
	_burst_t -= dt
	if _burst_t <= 0.0:
		_burst_t = rng.randf_range(16.0, 24.0)
		var c := _spawn_point(true)
		var mouth := _wave_burrow(c)
		if _uses_ground_burrows() and mouth == Vector3.INF:
			return
		var k := "fly" if wave < 3 or rng.randf() < 0.6 else "wasp"
		for i in 6 + wave * 2:
			if enemies.size() < cap + 20:
				var offset := Vector3(rng.randf_range(-2, 2), rng.randf_range(-1, 2), rng.randf_range(-2, 2)) * s
				if mouth != Vector3.INF:
					_spawn_emerging(k, mouth, offset, minf(float(i) * 0.055, 1.8))
				else:
					spawn_enemy(k, c + offset)
		hud.add_feed("A swarm is coming!")


## Eén assault per ~10-13 s: infanterielijnen, vliegende V's en diepe colonnes.
## De bestaande golf van 60 s + baas blijft werken; assaults zijn de tactische subgolven.
func _army_spawn(dt: float, cap: int) -> void:
	if _siege_unlocked():
		_siege_t -= dt
		if _siege_t <= 0.0:
			_siege_t = 8.0
			if enemies.size() <= cap - 7 and not enemies.any(func(e: SwarmEnemy) -> bool: return e.kind == "siege_laser" and e.hp > 0.0):
				_spawn_aa_site("siege_laser")
				_siege_t = 38.0 if diff == 0 else 28.0
	_army_t -= dt
	if _army_t <= 0.0:
		if cap - enemies.size() < 4 or (diff == 0 and boss != null):
			_army_t = 5.0
		else:
			_army_t = rng.randf_range(14.0, 18.0) / sqrt(float(DIFF[diff][4])) * (1.2 if diff == 0 else 1.0)
			_spawn_army_squad(cap)
	if wave < (4 if diff == 0 else 3):
		return
	_aa_t -= dt
	if _aa_t <= 0.0:
		_aa_t = rng.randf_range(24.0, 34.0) / sqrt(float(DIFF[diff][4]))
		var cannons := 0
		for e: SwarmEnemy in enemies:
			if e.kind in SIEGE_CONSTRUCTIONS and e.kind != "siege_laser" and e.hp > 0.0:
				cannons += 1
		var limit := mini(4, 1 + floori(wave / 2.0))
		if cannons < limit and enemies.size() <= cap - 4:
			_construction_serial += 1
			var kinds: Array[String] = ["twig_aa"]
			if wave >= (5 if diff == 0 else 4):
				kinds.append("crossbow")
			if wave >= (6 if diff == 0 else 5):
				kinds.append("ant_catapult")
			if wave >= (8 if diff == 0 else 7):
				kinds.append("harpoon_launcher")
			_spawn_aa_site(kinds[(_construction_serial - 1) % kinds.size()])
	if (wave >= (6 if diff == 0 else 5) or _sniper_unlocked()) and map != null:
		_grass_enemy_t -= dt
		if _grass_enemy_t <= 0.0 and enemies.size() < cap - 3:
			_grass_enemy_t = rng.randf_range(20.0, 29.0)
			_spawn_grass_enemies()


func _spawn_army_squad(cap: int) -> void:
	var room := cap - enemies.size()
	if room < 4:
		return
	army_assault += 1
	var variant := (army_assault - 1) % 3
	var air_group := variant == 1
	var n := mini(room, mini(10, 4 + wave) if diff == 0 else mini(18, 6 + wave + diff))
	var c := _spawn_point(air_group)
	var mouth := _wave_burrow(c)
	if _uses_ground_burrows() and mouth == Vector3.INF:
		army_assault -= 1
		return
	if mouth != Vector3.INF:
		c = mouth + Vector3.UP * (clampf(c.y, 3.0 * s, 9.0 * s) if air_group else 0.0)
	var objective := _army_target()
	var f := Vector3(objective.x - c.x, 0, objective.z - c.z).normalized()
	if f.length_squared() < 0.1:
		f = Vector3.FORWARD
	if mouth != Vector3.INF:
		c += f * 3.0 * s
	var side := Vector3(-f.z, 0, f.x)
	var members: Array = []
	var squad_name := "INFANTRY LINE" if variant == 0 else ("AIR WEDGE" if air_group else "MARCHING COLUMN")
	var elite_count := 0
	for e: SwarmEnemy in enemies:
		if e.kind == "rocket_beetle" and e.hp > 0.0:
			elite_count += 1
	var elite := not air_group and wave >= (4 if diff == 0 else 3) and elite_count < mini(2 if diff == 0 else 4, 1 + floori(wave / 3.0))
	var carriers := 0
	for e: SwarmEnemy in enemies:
		if e.kind == "brood_carrier" and e.hp > 0.0:
			carriers += 1
	var brood := air_group and wave >= (5 if diff == 0 else 4) and carriers < mini(2, 1 + floori(wave / 6.0))
	for i in n:
		var offset := Vector3.ZERO
		var k := "ant"
		if air_group:
			var rank := floori((i + 1) / 2.0)
			offset = Vector3(rank * (1.0 if i % 2 == 1 else -1.0) * 1.15, sin(rank * 0.9) * 0.45, -rank * 0.9)
			k = "wasp" if wave >= (3 if diff == 0 else 2) and i % 3 == 0 else "fly"
			if brood and i == n - 1:
				k = "brood_carrier"
				offset = Vector3(0, 1.0, -4.5)
		else:
			var cols := 5 if variant == 0 else 3
			var row := floori(i / float(cols))
			var col := i % cols
			offset = Vector3((col - (cols - 1) * 0.5) * 1.4, 0, -row * 1.5)
			if (wave >= (4 if diff == 0 else 3) or elite) and row > 0 and i % 3 == 0:
				k = "spitter"
			elif wave >= (4 if diff == 0 else 3) and i % 5 == 0:
				k = "jumper"
			if wave >= (4 if diff == 0 else 3) and variant == 0 and row == 0 and i % 2 == 0:
				k = "shield_ant"
			if elite and i == n - 1:
				k = "rocket_beetle"
				offset = Vector3(0, 0, -maxf(2.0, (row + 1) * 1.65))
		offset *= s
		var pos := c + side * offset.x + f * offset.z + Vector3.UP * offset.y
		var e := _spawn_emerging(k, mouth, pos - mouth, float(i) * 0.075) if mouth != Vector3.INF else spawn_enemy(k, pos)
		e.formation_active = true
		e.formation_target = pos if mouth != Vector3.INF else e.position
		members.append({e = e, offset = offset})
	_army_squads.append({members = members, center = c, heading = f, air = air_group, age = 0.0, assemble = 1.6 if mouth != Vector3.INF else 0.0,
		speed = (4.4 if air_group else 3.1) * s * _enemy_speed_mult()})
	hud.add_feed("ASSAULT %d: %s (%d)" % [army_assault, squad_name, n])
	if elite:
		hud.add_feed("ELITE ROCKET BEETLE in the rear guard!")
	if brood:
		hud.add_feed("ELITE BROOD CARRIER - incoming dive squad!")
	Sound.play("boss", 1.8, -14.0)


func _release_army_member(e: SwarmEnemy) -> void:
	e.formation_active = false
	if e.army_worker:
		e.set_army_worker(false)


func _update_army_squads(dt: float) -> void:
	var keep: Array = []
	for sq: Dictionary in _army_squads:
		var c: Vector3 = sq.center
		var target := _army_target()
		var to := target - c
		var flat := Vector3(to.x, 0, to.z)
		var heading: Vector3 = sq.heading
		if flat.length_squared() > 0.25 * s * s:
			var next := heading.lerp(flat.normalized(), 1.0 - exp(-dt * 1.8))
			if next.length_squared() > 0.001:
				heading = next.normalized()
		sq.heading = heading
		sq.age = float(sq.age) + dt
		var gap := to.length() if bool(sq.air) else flat.length()
		# Een korte mars gaat snel over in een individuele charge; geen passieve wachtende groep.
		var assembling := float(sq.age) < float(sq.get("assemble", 0.0))
		var release := not assembling and (gap < 14.0 * s or float(sq.age) >= 6.0)
		if not assembling:
			c += heading * float(sq.speed) * dt
		if bool(sq.air):
			c.y = move_toward(c.y, maxf(1.7 * s, target.y), dt * 2.5 * s)
		else:
			c = ground_point(c)
		sq.center = c
		var side := Vector3(-heading.z, 0, heading.x)
		var alive := 0
		for item: Dictionary in sq.members:
			if not is_instance_valid(item.e):
				continue
			var e: SwarmEnemy = item.e
			if e.hp <= 0.0 or e.is_queued_for_deletion() or not e.formation_active:
				continue
			if release:
				_release_army_member(e)
				continue
			var off: Vector3 = item.offset
			e.formation_target = c + side * off.x + heading * off.z + Vector3.UP * off.y
			alive += 1
		if alive > 0:
			keep.append(sq)
	_army_squads = keep


## Werkmieren leveren takjes/bladeren. Het kanon is tijdens bouw al raakbaar.
func _aa_site_position(siege: bool) -> Vector3:
	var angle := rng.randf_range(-1.3, 1.3)
	var distance := rng.randf_range(22.0, 34.0)
	if siege:
		angle = rng.randf_range(0.9, 1.5) * (-1.0 if rng.randf() < 0.5 else 1.0)
		distance = rng.randf_range(42.0, 52.0)
	return ground_point(spawn_rel(angle, distance * s, 0.0))


func _spawn_aa_site(site_kind := "twig_aa") -> void:
	var siege := site_kind == "siege_laser"
	if siege and not _siege_unlocked():
		return
	var p := _aa_site_position(siege)
	if is_instance_valid(_castle_root) and p.distance_to(_castle_center) < (CASTLE_AURA + 8.0) * s:
		return
	for e: SwarmEnemy in enemies:
		if e.kind == "siege_laser" and siege:
			return
		if e.kind in SIEGE_CONSTRUCTIONS and e.position.distance_to(p) < 12.0 * s:
			return
	var site := spawn_enemy(site_kind, p)
	site.set_construction_progress(0.0 if siege else 0.08)
	var workers: Array = []
	var count := 6 if siege else 3
	var build_ring := 3.6 * s if siege else 1.35 * s
	for i in count:
		var a := i * TAU / count
		var off := Vector3(cos(a), 0, sin(a))
		var e := spawn_enemy("ant", p + off * (7.0 + rng.randf() * 2.0 if siege else 4.0 + rng.randf() * 2.0) * s)
		e.formation_active = true
		e.formation_target = p + off * build_ring
		e.set_army_worker(true)
		workers.append({e = e, off = off})
	_aa_sites.append({site = site, workers = workers, age = 0.0})
	if siege:
		hud.show_message("SIEGE LASER UNDER CONSTRUCTION!\nDestroy the engineers or cannon before it comes online.", Color(1.0, 0.55, 0.2), 3.0)
	else:
		hud.add_feed("ENEMY ENGINEERS: destroy the %s construction!" % ("CATAPULT" if site_kind == "ant_catapult" else "AA"))
	add_fx(p + Vector3.UP * 0.25 * s, 0.3 * s, 3.0 * s, 0.8, Color(1.0, 0.7, 0.25, 0.65))


func _update_aa_sites(dt: float) -> void:
	var keep: Array = []
	for entry: Dictionary in _aa_sites:
		var site: SwarmEnemy = null
		if is_instance_valid(entry.site):
			site = entry.site as SwarmEnemy
		var site_alive := is_instance_valid(site) and site.hp > 0.0 and not site.is_queued_for_deletion()
		var siege := site_alive and site.kind == "siege_laser"
		var alive := 0
		var building := 0
		var workers: Array = entry.workers
		for item: Dictionary in workers:
			if not is_instance_valid(item.e):
				continue
			var e: SwarmEnemy = item.e
			if e.hp <= 0.0 or e.is_queued_for_deletion():
				continue
			if not site_alive:
				_release_army_member(e)
				continue
			if not e.army_worker or not e.formation_active:
				_release_army_member(e)
				continue
			alive += 1
			var off: Vector3 = item.off
			e.formation_target = site.position + off * (3.6 if siege else 1.35) * s
			if e.position.distance_to(e.formation_target) < 0.85 * s and e.stun_t <= 0.0:
				building += 1
		if not site_alive:
			continue
		entry.age = float(entry.age) + dt
		if alive == 0 or float(entry.age) > (100.0 if siege else 28.0):
			for item: Dictionary in workers:
				if is_instance_valid(item.e) and not item.e.is_queued_for_deletion():
					_release_army_member(item.e)
			enemies.erase(site)
			site.queue_free()
			hud.add_feed("%s construction abandoned" % site.display_name())
			continue
		if building > 0:
			# Six ants cannot build faster than 30 full seconds; losses slow construction.
			var progress := dt * minf(float(building) / 3.0, 1.0) / SIEGE_BUILD_TIME if siege else dt * building * 0.064
			site.set_construction_progress(site.construction_progress + progress)
		if site.construction_progress >= 1.0:
			site.timer = 2.0 if siege else 1.6
			for item: Dictionary in workers:
				if is_instance_valid(item.e) and not item.e.is_queued_for_deletion():
					_release_army_member(item.e)
			hud.add_feed("%s ONLINE - keep moving!" % site.display_name().to_upper())
			add_fx(site.position + Vector3.UP * s, 0.3 * s, 3.0 * s, 0.6, Color(1.0, 0.55, 0.12, 0.8))
			Sound.play("boss", 1.7, -9.0)
			continue
		keep.append(entry)
	_aa_sites = keep


## Brood carrier spawnt een V van vijf kleine duikkevers.
func spawn_brood_wedge(carrier: SwarmEnemy) -> void:
	var room := mini(5, _enemy_cap() + 5 - enemies.size())
	if room < 3:
		return
	var f := Vector3(dpos.x - carrier.position.x, 0, dpos.z - carrier.position.z).normalized()
	if f.length_squared() < 0.01:
		f = Vector3.FORWARD
	var side := Vector3(-f.z, 0, f.x)
	var c := carrier.position + f * 1.8 * s
	var members: Array = []
	for i in room:
		var rank := floori(float(i + 1) / 2.0)
		var offset := Vector3(rank * (1.0 if i % 2 else -1.0) * 0.95, 0, -rank * 0.9) * s
		var e := spawn_enemy("baby_beetle", c + side * offset.x + f * offset.z)
		e.formation_active = true
		e.formation_target = e.position
		e.timer = 0.5
		members.append({e = e, offset = offset})
	_army_squads.append({members = members, center = c, heading = f, air = true, age = 4.0, speed = 5.5 * s})
	hud.add_feed("BROOD WEDGE: %d dive beetles" % room)


func _spawn_perched(kind: String, pd: Dictionary) -> SwarmEnemy:
	var e := spawn_enemy(kind, pd.p)
	e.perch = pd.p
	e.perch_n = pd.n
	e.perch_t = pd.t
	e.position = e.perch + e.perch_n * 0.03 * s
	e.timer = 2.5
	return e


func _spawn_grass_enemies() -> void:
	var taken: Array = []
	var snipers := 0
	for e: SwarmEnemy in enemies:
		if e.kind in ["cricket", "sniper_spider", "trap_spider", "larva_generator"]:
			taken.append(e.perch)
		if e.kind == "sniper_spider":
			snipers += 1
	var first := map.perch_near(dpos, 12.0 * s, 40.0 * s, rng, taken)
	if first.is_empty():
		return
	if _sniper_unlocked() and snipers < (1 if diff == 0 else mini(2, 1 + floori(wave / 8.0))):
		_spawn_perched("sniper_spider", first)
		hud.add_feed("ELITE SHARPSHOOTER: cocoon turret!")
		taken.append(first.p)
		first = map.perch_near(dpos, 10.0 * s, 35.0 * s, rng, taken)
	if first.is_empty() or wave < (6 if diff == 0 else 5) or _grass_trap_pairs.size() >= (1 if diff == 0 else 2):
		return
	taken.append(first.p)
	var second := map.perch_near(first.p, 5.0 * s, 10.0 * s, rng, taken)
	if second.is_empty():
		return
	var a := _spawn_perched("trap_spider", first)
	var b := _spawn_perched("trap_spider", second)
	_grass_trap_pairs.append({a = a, b = b, timer = 2.0, web = {}})
	hud.add_feed("TRAP WEAVERS: webs between the grass!")


func _update_spider_traps(dt: float) -> void:
	var keep: Array = []
	for pair: Dictionary in _grass_trap_pairs:
		if not is_instance_valid(pair.a) or not is_instance_valid(pair.b) or pair.a.hp <= 0.0 or pair.b.hp <= 0.0:
			for survivor: Variant in [pair.a, pair.b]:
				if is_instance_valid(survivor) and survivor.hp > 0.0 and not survivor.is_queued_for_deletion():
					survivor.kind = "weaver"
					survivor.title = "Web Spider"
					survivor.anchored = false
					survivor.speed = 2.0 * s
					survivor.position.y = 0.0
					survivor.perch = Vector3.INF
			continue
		pair.timer = float(pair.timer) - dt
		var web: Dictionary = pair.web
		if not web.is_empty() and not webs.webs.has(web):
			pair.web = {}
			pair.timer = 8.0
		if pair.web.is_empty() and float(pair.timer) <= 0.0:
			if pair.a.stun_t <= 0.0 and pair.b.stun_t <= 0.0:
				pair.web = webs.make_grass_trap(pair.a.position, pair.b.position)
			pair.timer = 8.0
		keep.append(pair)
	_grass_trap_pairs = keep


## Alien-korven: komen als doelwit tot leven als je in de buurt bent (raakbaar met alle wapens).
var _hive_e := {}  # id -> SwarmHive
var _hive_scan := 0.0


func _hives(dt: float) -> void:
	if map == null or not force_kinds.is_empty():
		return
	_hive_scan -= dt
	if _hive_scan > 0.0:
		return
	_hive_scan = 0.4
	for id: String in _hive_e.keys():
		var e: SwarmHive = _hive_e[id]
		if not is_instance_valid(e):
			_hive_e.erase(id)
		elif not map.hives.has(id) or e.position.distance_to(dpos) > 150.0 * s:
			enemies.erase(e)
			e.queue_free()
			_hive_e.erase(id)
	for id: String in map.hives:
		if _hive_e.has(id):
			continue
		var h: Dictionary = map.hives[id]
		var hp_v: Vector3 = h.p
		if hp_v.distance_to(dpos) < 90.0 * s:
			var e := SwarmHive.new()
			e.init_hive(id, hp_v, s, _enemy_health_mult(), h.light)
			level.get_parent().add_child(e)
			enemies.append(e)
			_hive_e[id] = e


func hive_woke(e: SwarmHive) -> void:
	hud.add_feed("A hive woke up! Destroy it!")
	add_fx(e.position, 1.0 * s, 9.0 * s, 0.6, Color(1.0, 0.3, 0.7, 0.6))
	play_at("boss", e.position, 1.6, -6.0)


func hive_spawn(e: SwarmHive) -> void:
	if insect_army_enabled() and diff == 0 and wave < 3:
		return
	var cap := _enemy_cap()
	if enemies.size() >= cap + (5 if insect_army_enabled() and diff == 0 else 15 if insect_army_enabled() else 30):
		return
	var a := rng.randf() * TAU
	var p := e.position + Vector3(cos(a) * 4.0, 2.0, sin(a) * 4.0) * s
	var mouth := map.burrow_near(e.position, p, 0.0, 16.0 * s) if _uses_ground_burrows() else Vector3.INF
	if mouth != Vector3.INF:
		_spawn_emerging(_pick_kind(), mouth, dpos - mouth)
	else:
		spawn_enemy(_pick_kind(), p) # Actual hive remains a special spawn source.
	add_fx(p, 0.3 * s, 2.5 * s, 0.4, Color(1.0, 0.35, 0.75, 0.6))


func _hive_dead(e: SwarmHive) -> void:
	map.kill_hive(e.hive_id)
	_hive_e.erase(e.hive_id)
	add_fx(e.position, 1.0 * s, 16.0 * s, 0.8, Color(1.0, 0.4, 0.8, 0.8))
	Sound.play("boom_big", 0.9)
	shake = maxf(shake, 0.4)
	hud.add_feed("Hive destroyed!")


## Knaagdier-klauw: rode streep voor zijn neus, na de aankondiging mept hij. Raak = flinke
## schade en je wordt omlaag en weg geslagen.
func claw_tell(e: SwarmEnemy) -> void:
	var nose := e.nose_world() if e.nose_local != Vector3.INF else e.position
	add_fx(nose, 0.2 * s, e.radius * 1.2, 0.5, Color(1.0, 0.15, 0.1, 0.5))
	play_at("click", nose, 0.5, 0.0)
	get_tree().create_timer(0.5, false).timeout.connect(func() -> void:
		if not is_instance_valid(e) or e.hp <= 0.0 or over:
			return
		var n := e.nose_world() if e.nose_local != Vector3.INF else e.position
		for k in 3:
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.0), rng.randf_range(-1, 1)) * e.radius * 0.6
			add_fx(n + off, 0.1 * s, e.radius * 0.8, 0.25, Color(1.0, 0.9, 0.85, 0.9))
		play_at("launch", n, 0.5, 2.0)
		if dpos.distance_to(n) < e.radius * 2.4:
			var away := (dpos - e.position)
			away.y = 0.0
			hurt(e.dmg * 1.3, "claw", away)
			drone.linear_velocity += away.normalized() * 9.0 * s + Vector3.DOWN * 7.0 * s
			hud.show_message("SWATTED!", Color(1.0, 0.3, 0.2), 0.9)
			add_shake(0.6))


## Schreeuw: grote ringen, en binnen 45 m vallen je wapens een paar seconden stil.
var silence_t := 0.0


func boss_scream(e: SwarmEnemy) -> void:
	var c := e.position + Vector3(0, e.radius, 0)
	for k in 4:
		add_fx(c, 0.5 * s, (6.0 + k * 6.0) * s, 0.5 + k * 0.15, Color(1.0, 0.85, 0.7, 0.45))
	play_at("boss", c, 1.4, 4.0)
	add_shake(0.5)
	if dpos.distance_to(c) < 45.0 * s:
		silence_t = 3.0
		hud.show_message("SCREECH! WEAPONS JAMMED", Color(1.0, 0.7, 0.3), 2.0)


## Baas brult: schokgolf-ringen, gegil en een trillend scherm. Bij de entree alleen dat;
## later roept hij er ook een paar jongen bij die uit de grond (of de lucht) komen.
func boss_roar(e: SwarmEnemy, entrance: bool) -> void:
	if not is_instance_valid(e) or e.hp <= 0.0:
		return
	var c := e.position + up_at(e.position) * e.radius
	for k in 3:
		add_fx(c, 0.4 * s, e.radius * (2.0 + k * 1.6), 0.45 + k * 0.12, Color(1.0, 0.35, 0.25, 0.5))
	play_at("boss", c, rng.randf_range(0.6, 0.8), 6.0)
	play_at("zap", c, 0.35, 0.0)
	add_shake(0.6 if entrance else 0.35)
	e.flash = 0.25
	if entrance:
		boss_blast_fx(e.position, e.radius * 2.2)
		return
	if enemies.size() > 140:
		return
	var kind_m := e.minion if e.minion != "" else ("fly" if e.air else "ant")
	var n := mini(3 + wave / 8, 6)
	for i in n:
		var a := rng.randf() * TAU
		var p := e.position + Vector3(cos(a), 0, sin(a)) * (e.radius * 1.5 + rng.randf_range(1.0, 3.0) * s)
		if not e.air:
			p = ground_point(p)
			dirt(p, 0.8 * s)
		spawn_enemy(kind_m, p)
	add_fx(e.position, 0.3 * s, e.radius * 2.0, 0.4, Color(1.0, 0.5, 0.3, 0.5))


## Ingraven: stofwolk en weg. Opduiken: onder de drone omhoog springen.
func burrow_down(e: SwarmEnemy) -> void:
	boss_blast_fx(e.position, e.radius * 2.0)
	e.visible = false
	if e.weak != null and is_instance_valid(e.weak):
		e.weak.visible = false
	hud.add_feed("It dug into the ground!")


func dirt(p: Vector3, r: float) -> void:
	debris.append({p = p + Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1)) * r * 0.6, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(1.5, 3.0), rng.randf_range(-1, 1)) * s,
		t = 0.6, life = 0.6, col = Color(0.35, 0.25, 0.18), sz = 0.12 * s, g = 6.0})


func burrow_up(e: SwarmEnemy) -> void:
	if not is_instance_valid(e) or e.hp <= 0.0:
		return
	e.visible = true
	if e.weak != null and is_instance_valid(e.weak):
		e.weak.visible = true
	e._burrow_t = 0.0
	boss_blast_fx(e.position, e.radius * 2.5)
	add_shake(0.7)
	play_at("boom", e.position, 0.5, 4.0)
	var d := dpos - e.position
	if Vector2(d.x, d.z).length() < e.radius * 2.4 and alt(dpos) < e.radius * 3.5:
		hurt(e.dmg * 1.5, "ambush", Vector3.UP)
		drone.linear_velocity += Vector3.UP * 10.0 * s
		hud.show_message("AMBUSH FROM BELOW!", Color(1.0, 0.3, 0.2), 1.2)


func boss_blast_fx(p: Vector3, r: float) -> void:
	add_fx(p, 0.3 * s, r, 0.5, Color(0.55, 0.4, 0.28, 0.7))
	for k in 30:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.3, 1.5), rng.randf_range(-1, 1)).normalized()
		debris.append({p = p, v = d * r * rng.randf_range(1.0, 2.2), t = 0.9, life = 0.9, col = Color(0.4, 0.28, 0.18) if k % 2 == 0 else Color(0.2, 0.15, 0.1), sz = 0.2 * s, g = 7.0})


## Vlinder-baas: een wolk gifstof van de vleugels, trage gloeiende bollen die op je af drijven.
func boss_dust(e: SwarmEnemy) -> void:
	var to := (dpos - e.position).normalized()
	var side := to.cross(Vector3.UP).normalized()
	var col := Color(0.95, 0.5, 1.0)
	if e._tint_mat != null:
		col = e._tint_mat.albedo_color.lightened(0.3)
	for i in 10:
		var d := (to + side * rng.randf_range(-0.6, 0.6) + Vector3.UP * rng.randf_range(-0.3, 0.4)).normalized()
		eproj.append({p = e.position + side * rng.randf_range(-1, 1) * e.radius, v = d * rng.randf_range(4.0, 7.0) * s,
			dmg = e.dmg * 0.3, life = 4.5, r = 0.32 * s, col = col, g = 0.0})
	add_fx(e.position, 0.3 * s, e.radius * 2.5, 0.5, Color(col, 0.5))
	play_at("zap", e.position, 0.5, -2.0)


## Wesp-baas: de stekels op zijn rug zijn raketten. Ze schieten omhoog en zoeken je dan op.
func boss_stingers(e: SwarmEnemy) -> void:
	var up := Vector3.UP
	var to := (dpos - e.position).normalized()
	var side := to.cross(up).normalized()
	for i in 6:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var from := e.position + up * e.radius * 0.9 + side * sx * e.radius * 0.25
		var v := (up * 1.0 + side * sx * rng.randf_range(0.3, 0.8) + to * 0.3).normalized() * 11.0 * s
		eproj.append({p = from, v = v, dmg = e.dmg * 0.45, life = 3.4 + i * 0.12, r = 0.2 * s, col = Color(1.0, 0.95, 0.6), g = 0.0, kind = "rocket"})
	play_at("launch", e.position, 1.2, 0.0)


## Vliegennest (vanaf golf 3): een plek op de grond waar 5-10 seconden lang vliegen uit blijven komen.
var _nest: Dictionary = {}
var _nest_t := 30.0


func _fly_nest(dt: float, cap: int) -> void:
	if map == null or not force_kinds.is_empty() or wave < (5 if insect_army_enabled() and diff == 0 else 4 if insect_army_enabled() else 3):
		return
	if _nest.is_empty():
		_nest_t -= dt
		if _nest_t <= 0.0:
			_nest_t = rng.randf_range(30.0, 45.0) / float(DIFF[diff][4])
			var p := _spawn_point(false)
			var mouth := _wave_burrow(p)
			if _uses_ground_burrows() and mouth == Vector3.INF:
				_nest_t = 3.0
				return
			_nest = {p = mouth if mouth != Vector3.INF else ground_point(p), t = rng.randf_range(5.0, 10.0), acc = 0.0, burrow = mouth != Vector3.INF}
			hud.add_feed("A fly nest burst open!")
		return
	_nest.t = float(_nest.t) - dt
	_nest.acc = float(_nest.acc) + dt
	var np: Vector3 = _nest.p
	if bool(_nest.get("burrow", false)) and Vector2(np.x - dpos.x, np.z - dpos.z).length() > 75.0 * s:
		_nest = {}
		return
	while float(_nest.acc) >= 0.28:
		_nest.acc = float(_nest.acc) - 0.28
		if enemies.size() < cap + (5 if insect_army_enabled() and diff == 0 else 15 if insect_army_enabled() else 30):
			if bool(_nest.get("burrow", false)):
				_spawn_emerging("fly", np, dpos - np + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)) * s)
			else:
				spawn_enemy("fly", np + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.8, 1.6), rng.randf_range(-0.6, 0.6)) * s)
		add_fx(np, 0.3 * s, 2.0 * s, 0.5, Color(0.55, 0.45, 0.2, 0.5))
	if float(_nest.t) <= 0.0:
		_nest = {}


## Stinkvlieg-baas: groene stankwolk om hem heen die je pijn doet zolang je erin hangt.
var _stink_t := 0.0


func _stink(dt: float) -> void:
	if boss == null or not is_instance_valid(boss) or boss.hp <= 0.0 or not ("stink" in boss.traits):
		return
	_stink_t -= dt
	if _stink_t > 0.0:
		return
	_stink_t = 0.5
	var r := boss.radius + 5.0 * s
	add_fx(boss.position, r * 0.4, r, 0.6, Color(0.5, 0.75, 0.2, 0.35))
	for k in 5:
		var a := rng.randf() * TAU
		debris.append({p = boss.position + Vector3(cos(a), rng.randf_range(-0.3, 0.5), sin(a)) * r * rng.randf(), v = Vector3(0, 0.6, 0) * s,
			t = 1.0, life = 1.0, col = Color(0.55, 0.7, 0.25), sz = 0.25 * s, g = 0.0})
	if dpos.distance_to(boss.position) < r:
		hurt(5.0 * float(DIFF[diff][2]), "stink cloud", dpos - boss.position)


## Krekels op grassprieten (vanaf golf 2): een paar tegelijk, meer naarmate de golven stijgen.
func _spawn_crickets(dt: float) -> void:
	if map == null or not force_kinds.is_empty() or wave < (4 if insect_army_enabled() and diff == 0 else (3 if insect_army_enabled() else 2)):
		return
	_cricket_t -= dt
	if _cricket_t > 0.0:
		return
	_cricket_t = rng.randf_range(5.0, 8.0) / float(DIFF[diff][4])
	var want := mini(1 + wave / 2, (2 if insect_army_enabled() and diff == 0 else [3, 5, 7, 9][diff]))
	var taken: Array = []
	for e in enemies:
		if e.kind == "cricket":
			taken.append(e.perch)
	if taken.size() >= want:
		return
	spawn_cricket()


## Eén krekel op een vrije grasspriet voor je uit (of ergens rond je).
func spawn_cricket() -> SwarmEnemy:
	var taken: Array = []
	for e in enemies:
		if e.kind in ["cricket", "sniper_spider", "trap_spider", "larva_generator"]:
			taken.append(e.perch)
	var ahead := dpos + Vector3(cam_fwd.x, 0, cam_fwd.z).normalized() * 25.0 * s
	var pd := map.perch_near(ahead, 0.0, 30.0 * s, rng, taken)
	if pd.is_empty():
		pd = map.perch_near(dpos, 18.0 * s, 55.0 * s, rng, taken)
	if pd.is_empty():
		return null
	var e := spawn_enemy("cricket", pd.p)
	e.perch = pd.p
	e.perch_n = pd.n
	e.perch_t = pd.t
	e.position = e.perch + e.perch_n * 0.03 * s
	e.timer = rng.randf_range(2.5, 4.0)
	return e


## Krekelraket: vliegt redelijk recht (stuurt een beetje bij) en ontploft in de lucht zodra hij
## dichtbij is of zijn lont op is. De knal duwt je weg en doet schade.
func cricket_rocket(from: Vector3, d: Vector3, dmg: float, what := "cricket rocket") -> void:
	var v := (d + Vector3(0, 0.12, 0)).normalized() * 15.0 * s
	eproj.append({p = from, v = v, dmg = dmg, life = 3.2, r = 0.2 * s, col = Color(1.0, 0.55, 0.15), g = 0.0, kind = "rocket", what = what})
	play_at("launch", from, 1.5, -2.0)


func army_seed_shot(from: Vector3, dir: Vector3, dmg: float) -> void:
	if eproj.size() >= 240:
		return
	eproj.append({p = from, v = dir * 24.0 * s, dmg = dmg, life = 2.5, r = 0.19 * s,
		col = Color(1.0, 0.72, 0.22), g = 0.0, kind = "bolt", what = "twig AA cannon"})
	play_at("launch", from, 1.8, -7.0)


## Physical bolts use the same swept hit and Seeker interception code as
## other enemy projectiles. Harpoons impart a greater, longer weight penalty.
func siege_bolt(from: Vector3, dir: Vector3, dmg: float, harpoon: bool) -> void:
	if eproj.size() >= 240:
		return
	eproj.append({p=from, v=dir*(31.0 if harpoon else 42.0)*s, dmg=dmg,
		life=2.6, r=(0.20 if harpoon else 0.12)*s, col=Color("#efaa63") if harpoon else Color("#ffdb9c"),
		g=0.0, kind="bolt", what="harpoon" if harpoon else "crossbow bolt",
		weight=1.65 if harpoon else 1.25, weight_time=5.0 if harpoon else 3.0})
	play_at("launch",from,0.7 if harpoon else 1.7,-5.0)


func _apply_siege_weight(multiplier: float, duration: float) -> void:
	if not insect_army_enabled() or over or duration <= 0.0:
		return
	if siege_weight_t <= 0.0:
		_siege_base_mass = drone.mass
		siege_weight_multiplier = 1.0
	siege_weight_multiplier = maxf(siege_weight_multiplier,multiplier)
	siege_weight_t = maxf(siege_weight_t,duration)
	siege_weight_duration = maxf(siege_weight_duration,duration)
	# Motor power stays unchanged: extra rigid-body mass genuinely reduces
	# thrust-to-weight and responsiveness. Repeated hits are capped, not stacked.
	drone.mass = _siege_base_mass*siege_weight_multiplier
	_pulse_ring(1.45*s,0.35,Color("#efaa63"))
	_play2d("hit",0.6,-4.0)


func _tick_siege_weight(dt: float) -> void:
	if siege_weight_t <= 0.0:
		return
	siege_weight_t = maxf(0.0,siege_weight_t-dt)
	if siege_weight_t <= 0.0:
		_reset_siege_weight()


func _reset_siege_weight() -> void:
	if _siege_base_mass > 0.0 and is_instance_valid(drone):
		drone.mass = _siege_base_mass
	_siege_base_mass = 0.0
	siege_weight_t = 0.0
	siege_weight_duration = 1.0
	siege_weight_multiplier = 1.0


func catapult_target(dp: Vector3) -> Vector3:
	return dp + dvel*0.8


## One telegraphed, fixed beam rather than an unavoidable tracking ray.
func siege_laser_fire(from: Vector3, end: Vector3, dmg: float) -> void:
	var hit := world_block(from, end)
	if not hit.is_empty():
		end = hit.position
	bolts.append({pts = PackedVector3Array([from, end]), t = 0.65, t0 = 0.65, w = 0.52, jit = 0.0, col = Color(1.0, 0.21, 0.04)})
	add_fx(from, 0.35 * s, 2.6 * s, 0.4, Color(1.0, 0.65, 0.12, 0.9))
	play_at("boom", from, 0.6, -2.0)
	play_at("zap", from, 0.5, 0.0)
	if Geometry3D.get_closest_point_to_segment(dpos, from, end).distance_to(dpos) <= 1.1 * s:
		hurt(dmg, "siege laser", (end - from).normalized())
		add_shake(0.7)


func catapult_seed(from: Vector3, target: Vector3, dmg: float) -> void:
	if eproj.size() >= 240:
		return
	var t := 1.35
	var grav := 9.0 * s
	var v := (target - from) / t - grav_dir(from) * 0.5 * grav * t
	eproj.append({p = from, v = v, dmg = dmg, life = t, r = 0.30 * s, col = Color(1.0, 0.55, 0.12), g = grav, kind = "seed"})
	play_at("launch", from, 0.8, -5.0)


func _rocket_burst(p: Vector3, dmg: float, what := "cricket rocket") -> void:
	var r := 3.4 * s
	add_fx(p, 0.3 * s, r, 0.35, Color(1.0, 0.55, 0.15, 0.85))
	add_fx(p, 0.1 * s, r * 0.6, 0.2, Color(1.0, 0.95, 0.6, 0.9))
	for k in 8:
		debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 6.0 * s,
			t = 0.4, life = 0.4, col = Color(1.0, 0.6, 0.2), sz = 0.07 * s, g = 0.0})
	play_at("boom", p, 1.3, -2.0)
	var d := dpos.distance_to(p)
	if d < r:
		var k := 1.0 - d / r
		var away := (dpos - p).normalized() if d > 0.01 else Vector3.UP
		# De klap duwt je altijd weg, ook als een schild de schade opvangt
		drone.apply_central_impulse(away * drone.mass * (2.0 + 4.0 * k) * s)
		add_shake(0.5 * k + 0.2)
		hurt(dmg * (0.5 + 0.5 * k), what, away)


func _spawn_point(force_air: bool) -> Vector3:
	var fwd := Vector2(cam_fwd.x, cam_fwd.z)
	var base_a := atan2(fwd.y, fwd.x) if fwd.length() > 0.01 else rng.randf() * TAU
	var a := base_a + rng.randf_range(-1.2, 1.2) if rng.randf() < 0.55 else rng.randf() * TAU
	var d := rng.randf_range(28.0, 42.0) * s
	var p := dpos + Vector3(cos(a) * d, 0, sin(a) * d)
	p.y = clampf(dpos.y + rng.randf_range(-4.0, 9.0) * s, 1.5 * s, dpos.y + 15.0 * s) if force_air else 0.0
	return p


## The endless garden has streamed nest mouths. Mission/Town/Space spawn rules stay separate.
func _uses_ground_burrows() -> bool:
	return map != null and not (map is TownMap) and force_kinds.is_empty()


func _wave_burrow(preferred: Vector3) -> Vector3:
	return map.burrow_near(dpos, preferred, 18.0 * s, 64.0 * s) if _uses_ground_burrows() else Vector3.INF


func _spawn_emerging(k: String, mouth: Vector3, direction: Vector3, delay: float = 0.0) -> SwarmEnemy:
	var e := spawn_enemy(k, mouth)
	# Ant Towers assemble themselves with their own existing ground animation.
	if not (e is SwarmWorm):
		e.begin_emergence(mouth, direction, delay)
	return e


func _spawn_wave_enemy(k: String, preferred: Vector3) -> void:
	if not _uses_ground_burrows():
		spawn_enemy(k, preferred)
		return
	var mouth := _wave_burrow(preferred)
	if mouth != Vector3.INF:
		_spawn_emerging(k, mouth, dpos - mouth)


func spawn_enemy(k: String, p: Vector3) -> SwarmEnemy:
	var hpm := _enemy_health_mult()
	if k in ["ant_tower", "worm"]:  # oude interne spawn-key blijft compatibel
		var w := SwarmWorm.new()
		w.init_ant_tower(p, s, hpm, _enemy_damage_mult())
		level.get_parent().add_child(w)
		enemies.append(w)
		return w
	var e := SwarmEnemy.new()
	e.setup(k, s, hpm, _enemy_speed_mult(), _enemy_damage_mult())
	if e.air and alt(p) < 1.0 * s:
		p.y = clampf(dpos.y + rng.randf_range(-4.0, 9.0) * s, 1.5 * s, dpos.y + 15.0 * s)
		p = keep_above(p, 1.5*s)
	if not e.air:
		p = ground_point(p)
	e.position = p
	level.get_parent().add_child(e)
	enemies.append(e)
	if k == "shield_ant":
		_shield_guards.append(e)
	return e


func _relocate(e: SwarmEnemy) -> void:
	if e.kind == "castle_turret":
		return
	if e.formation_active or e.army_worker:
		_release_army_member(e)
	if e.kind in SIEGE_CONSTRUCTIONS or e.kind in ["cricket", "sniper_spider", "trap_spider"]:
		# Krekel te ver weg: hij verdwijnt (er komt vanzelf een nieuwe op een spriet in de buurt)
		enemies.erase(e)
		e.queue_free()
		return
	var p := _spawn_point(e.air)
	if _uses_ground_burrows():
		var mouth := _wave_burrow(p)
		if mouth == Vector3.INF:
			return
		if not (e is SwarmWorm):
			e.begin_emergence(mouth, dpos - mouth)
			return
		p = mouth
	if not e.air:
		p = ground_point(p)
	e.position = p
	e.vel = Vector3.ZERO


func _boss_spawn_point() -> Vector3:
	var p := dpos + Vector3(cam_fwd.x, 0, cam_fwd.z).normalized() * 34.0 * s
	p.y = dpos.y + 4.0 * s
	return p


func _spawn_boss() -> void:
	boss_spawned = true
	if insect_army_enabled() and wave == 10 and not session.level_def.get("town_defense",false):
		_spawn_castle_boss()
		return
	# 50 eindbazen na elkaar (SwarmBosses); daarna opnieuw, maar taaier
	# Elke 10e golf een reuzenknaagdier, anders de volgende insect-baas
	var v := SwarmBosses.for_wave(wave)
	var cycle := (wave - 1) / (SwarmBosses.LIST.size() + SwarmBosses.LIST.size() / 9)
	var p := _boss_spawn_point()
	# Extra trucs: libellen schieten bliksem, knaagdieren dashen en stampen
	var tr: Array = (v.traits as Array).duplicate()
	var staged := v.has("phases")
	if String(v.base) == "dragonfly" and not "lightning" in tr:
		tr.append("lightning")
	if bool(v.rodent) and not staged:
		for t: String in ["dash", "pulse", "meteor", "claw", "scream", "burrow"]:
			if not t in tr:
				tr.append(t)
	# Wespen schieten de stekels op hun rug af als raketten en chargen met hun angel
	if String(v.base) == "wasp":
		for t: String in ["stingers", "dash"]:
			if not t in tr:
				tr.append(t)
	# Elke baas heeft een schild óf regenereert
	if not "shield" in tr and not "regen" in tr and not staged:
		tr.append("shield" if wave % 2 == 0 else "regen")
	v.traits = tr
	boss = spawn_enemy(String(v.base), p)
	boss.make_boss(v)
	# Bazen gingen te snel dood: flink meer leven (×3 ten opzichte van eerst)
	boss.hp *= (1.0 + 0.6 * cycle) * [1.3, 1.8, 2.0, 2.0][diff] * 3.0
	# De eerste bazen zijn milder: baas 1 heeft 3× minder leven, baas 2 2× minder
	bosses_spawned += 1
	if bosses_spawned == 1:
		boss.hp /= 3.0
	elif bosses_spawned == 2:
		boss.hp /= 2.0
	# Alle bazen 20% minder leven
	boss.hp *= 0.8
	# Alle bazen (insecten en knaagdieren) nog eens de helft minder leven
	boss.hp *= 0.5
	boss.max_hp = boss.hp
	if insect_army_enabled():
		# Late-game boss pressure grows independently of the army. Easy remains gentle.
		boss.hp *= (0.75 if diff == 0 else 1.0) * (1.0 + clampi(wave - 10, 0, 10) * [0.005, 0.02, 0.025][diff])
		boss.max_hp = boss.hp
	if wave >= (7 if insect_army_enabled() and diff == 0 else 5 if insect_army_enabled() else 4) and not bool(v.rodent) and not staged:
		_boss_guards(boss, v)
	if staged:
		# Fase-baas: meer leven (hij is ook een tijd onkwetsbaar achter zijn schild)
		boss.hp *= 1.3 * (1.0 + 0.5 * float(v.get("cycle", 0)))
		boss.max_hp = boss.hp
		boss.stage_cfg = v
		boss.stage = 0
		_stage_clear()
	# Entree: uit de grond klimmen (of uit de lucht duiken), daarna een brul
	boss.roar_t = 7.0
	boss.start_entry(self, 2.4)
	var info := SwarmBosses.describe(v.traits)
	if bool(v.rodent):
		boss.timer2 = 6.0
		_add_weakspot(boss)
		info = "WEAK SPOT: hit the glowing nose for 2× damage" + ((" · " + info) if info != "" else "")
		hud.show_message("⚠  GIANT BOSS: %s  ⚠\n%s" % [boss.display_name(), info], Color(1.0, 0.45, 0.2), 4.0)
	elif v.has("phases"):
		hud.show_message("⚠  BOSS %d: %s  ⚠\n%d PHASES · %s" % [int(v.num), boss.display_name(), (v.phases as Array).size() + 1, info], Color(1.0, 0.3, 0.3), 4.0)
	else:
		hud.show_message("⚠  BOSS %d: %s  ⚠%s" % [int(v.num), boss.display_name(), ("\n" + info) if info != "" else ""], Color(1.0, 0.3, 0.3), 3.5)
	Sound.play("boss")


# ------------------------------------------------------------------ fase-bazen

var _stage_objs: Array[SwarmEnemy] = []
var _stage_links: Array[MeshInstance3D] = []
var _stage_pending: Dictionary = {}


func _stage_clear() -> void:
	for o in _stage_objs:
		if is_instance_valid(o) and o.hp > 0.0:
			o.hp = 0.0
			o.queue_free()
	for l in _stage_links:
		if is_instance_valid(l):
			l.queue_free()
	_stage_objs.clear()
	_stage_links.clear()
	_stage_pending = {}


func _update_stage_boss() -> void:
	if not is_instance_valid(boss) or boss.stage_cfg.is_empty() or boss.hp <= 0.0:
		return
	var phases: Array = boss.stage_cfg.phases
	if boss.stage_lock:
		var live := 0
		for i in _stage_objs.size():
			var o := _stage_objs[i]
			var l := _stage_links[i] if i < _stage_links.size() else null
			var alive := is_instance_valid(o) and o.hp > 0.0 and not o.is_queued_for_deletion()
			if alive:
				live += 1
			if is_instance_valid(l):
				l.visible = alive
				if alive:
					var a := o.position + Vector3.UP * o.radius * 0.8
					var b := boss.position + Vector3.UP * boss.radius * 0.6
					var d := b - a
					if d.length_squared() > 0.01:
						l.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), a + d * 0.5)
		if live == 0:
			boss.stage_lock = false
			boss.queen_shield(false)
			for l in _stage_links:
				if is_instance_valid(l):
					l.queue_free()
			_stage_links.clear()
			_stage_objs.clear()
			add_fx(boss.position + Vector3.UP * boss.radius * 0.5, 0.5 * s, boss.radius * 3.0, 0.9, Color(0.4, 0.85, 1.0, 0.8))
			for t: String in _stage_pending.get("add", []):
				boss.add_trait(t)
			hud.show_message("SHIELD DOWN!  PHASE %d\n%s" % [boss.stage + 1, SwarmBosses.describe(_stage_pending.get("add", []))], Color(0.5, 0.9, 1.0), 3.0)
			play_at("boss", boss.position, 0.9)
			_stage_pending = {}
		return
	if boss.stage >= phases.size() or boss.hp > boss.max_hp * float(phases[boss.stage].at) + 0.01:
		return
	var ph: Dictionary = phases[boss.stage]
	boss.stage += 1
	add_shake(0.3)
	var mn: Array = ph.get("minions", [])
	if mn.size() == 2:
		for i in int(mn[1]) + (1 if diff >= 2 else 0):
			var a := float(i) * TAU / maxf(1.0, float(mn[1])) + rng.randf() * 0.4
			spawn_enemy(String(mn[0]), keep_above(boss.position + Vector3(cos(a), 0.3, sin(a)) * (boss.radius + 4.0 * s), 0.3 * s))
	if ph.has("obj"):
		_stage_pending = ph
		boss.stage_lock = true
		boss.queen_shield(true)
		var n := int(ph.n) - (1 if diff == 0 else 0)
		var center := ground_point(boss.position)
		for i in n:
			var a := float(i) * TAU / float(n) + rng.randf_range(-0.3, 0.3)
			var gp := ground_point(center + Vector3(cos(a), 0, sin(a)) * rng.randf_range(16.0, 22.0) * s)
			var o: SwarmEnemy
			if String(ph.obj) == "pylons":
				o = spawn_enemy("castle_turret", gp)
				o.timer = rng.randf_range(1.5, 3.5)
			else:
				o = spawn_enemy("larva_generator", gp)
				for k in (1 if diff == 0 else 2):
					var ga := float(k) * PI
					var guard := spawn_enemy("elite_wasp", gp + Vector3(cos(ga) * 4.0, 1.5, sin(ga) * 4.0) * s)
					guard.queen_guard_home = o
					guard.queen_guard_slot = ga
			o.position = gp
			_stage_objs.append(o)
			var link := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.07 * s
			cyl.bottom_radius = 0.07 * s
			cyl.height = 1.0
			cyl.radial_segments = 6
			link.mesh = cyl
			link.material_override = _tell_mat(Color(1.0, 0.35, 0.2) if String(ph.obj) == "pylons" else Color(0.1, 0.85, 1.0), 0.85)
			link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			link.top_level = true
			o.add_child(link)
			_stage_links.append(link)
			add_fx(gp, 0.3 * s, 3.8 * s, 0.7, Color(1.0, 0.5, 0.2, 0.75))
		hud.show_message("⚠  PHASE %d  ⚠\n%s" % [boss.stage + 1, String(ph.msg)], Color(1.0, 0.55, 0.2), 4.0)
		Sound.play("boss")
		return
	for t: String in ph.get("add", []):
		boss.add_trait(t)
	if bool(ph.get("rage", false)):
		boss.stage_rage(self)
	var info := SwarmBosses.describe(ph.get("add", []))
	hud.show_message("⚠  PHASE %d  ⚠\n%s%s" % [boss.stage + 1, String(ph.msg), ("\n" + info) if info != "" else ""], Color(1.0, 0.3, 0.25), 3.5)
	Sound.play("boss")


## Boss 10 only: an open twig-and-leaf stronghold, with killable artillery and a
## giant stationary larva in its central nest. Other modes keep their old boss.
func _spawn_castle_boss() -> void:
	_castle_center = ground_point(spawn_rel(0.0, 48.0 * s, 0.0))
	var root := StaticBody3D.new()
	root.name = "AntCastle"
	root.position = _castle_center
	level.get_parent().add_child(root)
	_castle_root = root
	var mesh := MeshInstance3D.new()
	mesh.mesh = SwarmMeshes.ant_castle()
	mesh.scale = Vector3.ONE * s
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	# Simple collision boxes coincide with the visible walls and platforms.
	for side: float in [-1.0, 1.0]:
		_castle_collision(root, Vector3(side * 9.0, 1.8, 0), Vector3(0.65, 3.6, 18.0))
		_castle_collision(root, Vector3(side * 6.0, 1.8, 9.0), Vector3(6.0, 3.6, 0.65))
		for side_z: float in [-1.0, 1.0]:
			_castle_collision(root, Vector3(side * 9.0, 2.65, side_z * 9.0), Vector3(3.0, 5.3, 3.0))
	_castle_collision(root, Vector3(0, 1.8, -9.0), Vector3(18.0, 3.6, 0.65))
	_castle_collision(root, Vector3(0, 0.65, 0), Vector3(9.0, 1.3, 9.0))
	boss = spawn_enemy("queen_larva", _castle_center)
	boss.position = _castle_center + Vector3.UP * 1.4 * s
	boss.make_boss({name = "QUEEN LARVA - ANT CASTLE", size = 1.0, hp = 3.0, spd = 0.0, traits = [], minion = "", tint = null})
	boss.hp *= [1.3, 1.8, 2.0, 2.0][diff] * 3.0 * 0.8 * 0.5
	if diff == 0:
		boss.hp *= 0.75
	boss.max_hp = boss.hp
	boss.timer = 0.9
	bosses_spawned += 1
	_prepare_queen_perches()
	_queen_generators_ready = false
	_queen_generators.clear()
	_castle_turrets.clear()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			if diff == 0 and z < 0.0:
				continue
			var p := _castle_center + Vector3(x * 9.0, 5.55, z * 9.0) * s
			var turret := spawn_enemy("castle_turret", p)
			turret.position = p
			turret.timer = rng.randf_range(2.0, 4.0)
			_castle_turrets.append(turret)
	_castle_convert_t = 0.0
	_castle_brood_t = 0.0
	_siege_t = 2.0
	hud.show_message("BOSS 10: ANT CASTLE\nDestroy the Queen Larva! Ants become airborne near the fortress.", Color(1.0, 0.40, 0.18), 4.5)
	Sound.play("boss")
	_update_castle(0.0)
	_spawn_aa_site("siege_laser")


func _castle_collision(root: StaticBody3D, at: Vector3, dimensions: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions * s
	cs.shape = shape
	cs.position = at * s
	root.add_child(cs)


func _update_castle(dt: float) -> void:
	if not is_instance_valid(_castle_root) or not is_instance_valid(boss) or boss.kind != "queen_larva" or boss.hp <= 0.0:
		return
	_update_queen_generators()
	_castle_brood_t -= dt
	if _castle_brood_t <= 0.0:
		_castle_brood_t = 8.0 if diff == 0 else 5.5
		_pulse_ring(CASTLE_AURA * s, 1.0, Color(0.60, 1.0, 0.22, 0.60), 0.0, Vector3.UP, _castle_center + Vector3.UP * 0.2 * s)
		# Reinforcements arrive from the gate and mutate in the queen's aura.
		var n := mini(3 if diff == 0 else 5, maxi(0, _enemy_cap() + 8 - enemies.size()))
		for i in n:
			var p := _castle_center + Vector3(rng.randf_range(-2.2, 2.2), 0, rng.randf_range(10.0, 13.0)) * s
			spawn_enemy("ant", p)
	_castle_convert_t -= dt
	if _castle_convert_t > 0.0:
		return
	_castle_convert_t = 0.25
	for e: SwarmEnemy in enemies:
		if e.hp <= 0.0 or e.boss or e.kind not in ["ant", "shield_ant"]:
			continue
		var off := e.position - _castle_center
		if Vector2(off.x, off.z).length() > CASTLE_AURA * s:
			continue
		_shield_guards.erase(e)
		e.become_flying_ant()
		add_fx(e.position + Vector3.UP * 0.35 * s, 0.12 * s, 1.1 * s, 0.45, Color(0.7, 1.0, 0.3, 0.7))


## Reserve distinct visible grass blades before the fight. Pin just their chunks, not
## the arena, so the shield cannot become an invisible or relocated objective.
func _prepare_queen_perches() -> void:
	_queen_perches.clear()
	if not is_instance_valid(map):
		return
	map.queen_perch_chunks.clear()
	var count := 2 if diff == 0 else (4 if diff == 3 else 3)
	var candidates: Array[Dictionary] = []
	for chunk in map.perches:
		for pd: Dictionary in map.perches[chunk]:
			var p: Vector3 = pd.p
			var off := p - _castle_center
			var dist := Vector2(off.x, off.z).length() / s
			if dist >= 13.5 and dist <= 46.0 and p.y > 1.5 * s:
				candidates.append({p = p, n = pd.n, t = pd.t, chunk = chunk})
	for i in count:
		var az := float(i) * TAU / float(count)
		var desired := _castle_center + Vector3(cos(az), 7.0 / 24.0, sin(az)) * 24.0 * s
		var best: Dictionary = {}
		var best_d := INF
		for pd in candidates:
			var p: Vector3 = pd.p
			var free := true
			for chosen in _queen_perches:
				if p.distance_to(chosen.p) < 7.0 * s:
					free = false
					break
			if free and p.distance_squared_to(desired) < best_d:
				best_d = p.distance_squared_to(desired)
				best = pd
		if not best.is_empty():
			_queen_perches.append(best)
			map.queen_perch_chunks[best.chunk] = true


func _update_queen_generators() -> void:
	if boss.queen_phase != 1:
		return
	if not _queen_generators_ready:
		_queen_generators_ready = true
		for pd in _queen_perches:
			var gen := _spawn_perched("larva_generator", pd)
			gen._orient(1.0)
			_queen_generators.append(gen)
			var link := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.065 * s
			cylinder.bottom_radius = 0.065 * s
			cylinder.height = 1.0
			cylinder.radial_segments = 6
			link.mesh = cylinder
			link.material_override = _tell_mat(Color(0.10, 0.85, 1.0), 0.85)
			link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gen.add_child(link)
			link.top_level = true
			gen.queen_link = link
			var guard_count := 1 if diff == 0 else 2
			for i in guard_count:
				var a := float(i) * TAU / float(guard_count)
				var guard := spawn_enemy("elite_wasp", gen.position + Vector3(cos(a) * 4.1, 1.5, sin(a) * 4.1) * s)
				guard.queen_guard_home = gen
				guard.queen_guard_slot = a
			add_fx(gen.position, 0.3 * s, 3.8 * s, 0.7, Color(0.1, 0.8, 1.0, 0.75))
		play_at("levelup", boss.position, 0.7)
	var live := 0
	for gen in _queen_generators:
		if not is_instance_valid(gen) or gen.hp <= 0.0 or gen.is_queued_for_deletion():
			continue
		live += 1
		var a := gen.position + gen.transform.basis * Vector3(0, 0.32, 0)
		var b := boss.position + Vector3.UP * boss.radius * 0.75
		var delta := b - a
		if delta.length_squared() > 0.001:
			var basis := Basis(Quaternion(Vector3.UP, delta.normalized())) * Basis.from_scale(Vector3(1, delta.length(), 1))
			gen.queen_link.global_transform = Transform3D(basis, (a + b) * 0.5)
	if live == 0:
		# Never soft-lock if the last generator is destroyed or no perch was available.
		boss.queen_phase = 2
		boss.queen_shield(false)
		_queen_generators.clear()
		if is_instance_valid(map):
			map.queen_perch_chunks.clear()
		add_fx(boss.position + Vector3.UP * boss.radius * 0.5, boss.radius, boss.radius * 2.4, 0.6, Color(0.15, 0.85, 1.0, 0.7))
		play_at("boom", boss.position, 0.7)


func _collapse_castle() -> void:
	for gen in _queen_generators:
		if is_instance_valid(gen) and not gen.is_queued_for_deletion():
			enemies.erase(gen)
			gen.queue_free()
	_queen_generators.clear()
	_queen_perches.clear()
	_queen_generators_ready = false
	if is_instance_valid(map):
		map.queen_perch_chunks.clear()
	for turret: SwarmEnemy in _castle_turrets:
		if is_instance_valid(turret) and not turret.is_queued_for_deletion():
			enemies.erase(turret)
			add_fx(turret.position, 0.3 * s, 3.0 * s, 0.55, Color(1.0, 0.6, 0.18, 0.8))
			turret.queue_free()
	_castle_turrets.clear()
	if is_instance_valid(_castle_root):
		add_fx(_castle_center + Vector3.UP * 2.0 * s, 1.0 * s, 14.0 * s, 1.0, Color(0.75, 0.6, 0.35, 0.65))
		_castle_root.queue_free()
		_castle_root = null


## Twee mini-bazen die met de baas meekomen: kleiner, eigen naam, één truc van de baas.
func _boss_guards(b: SwarmEnemy, v: Dictionary) -> void:
	var t := "dash"
	for x: String in b.traits:
		if x in ["pulse", "acid", "nova", "lightning", "acorns", "stingers", "dust", "claw"]:
			t = x
			break
	var to := (dpos - b.position).normalized()
	var side := to.cross(Vector3.UP).normalized()
	for sx: float in [-1.0, 1.0]:
		var m := spawn_enemy(String(v.base), b.position + side * sx * 7.0 * s)
		var mv := v.duplicate()
		mv.name = "%s GUARD" % String(v.name)
		mv.size = float(v.size) * 0.5
		mv.traits = [t]
		mv.minion = ""
		m.make_boss(mv)
		m.hp = b.max_hp * 0.15
		m.max_hp = m.hp
		m.xp = 25
		m.points = 1500
	hud.add_feed("The boss brought two guards!")


## Zwakke plek op de neus van een knaagdier: een eigen (onzichtbaar-groot) doelwit dat de neus
## volgt. Wapens kunnen erop richten; schade erop gaat dubbel naar het knaagdier.
func _add_weakspot(host: SwarmEnemy) -> void:
	if host.nose_local == Vector3.INF:
		return
	var w := SwarmEnemy.new()
	w.setup("weakspot", s, 1.0, 1.0, float(DIFF[diff][2]))
	w.size = host.size
	w.radius = 0.11 * host.size * s
	w.hp = 1.0
	w.max_hp = 1.0
	w.boss = true
	w.dmg = host.dmg * 0.5
	w.weak_of = host
	w.position = host.nose_world()
	level.get_parent().add_child(w)
	enemies.append(w)
	host.weak = w


# ================================================================== wapens

func _mult_dmg() -> float:
	return (1.0 + 0.15 * int(passives.get("power", 0))) * (1.0 + momentum_charge * 0.15 * int(passives.get("momentum", 0))) * (1.15 if specials.has("myco_power") else 1.0)


func _mult_rate() -> float:
	return (1.0 + 0.12 * int(passives.get("cooling", 0))) * (1.5 if trick_boost > 0.0 else 1.0) * (1.12 if specials.has("myco_cooling") else 1.0)


## Vast bereik (m) voor Pulslaser en Sweep Laser; 0 = het normale bereik van het wapen.
## Starbreaker zet dit op (bijna) oneindig: wat in je richtvierkant staat, wordt beschoten.
func aim_reach() -> float:
	return 0.0


func _mult_speed() -> float:
	return 1.0 + 0.2 * int(passives.get("optics", 0))


func _cd(id: String, dt: float, interval: float) -> bool:
	var c: float = cds.get(id, 0.0) - dt * _mult_rate()
	if c <= 0.0:
		cds[id] = c + interval
		if cds[id] < 0.0:
			cds[id] = interval
		return true
	cds[id] = c
	return false


func _weapons(dt: float) -> void:
	if silence_t > 0.0:
		# Knaagdier-schreeuw: wapens even stil
		silence_t -= dt
		return
	var origin := cam_pos + cam_fwd * 0.12 * s
	var cam_up := drone.camera.global_basis.y
	smart_targets.clear()
	smart_projectile_targets.clear()
	for id: String in weapons:
		var lv: int = weapons[id]
		var st := SwarmUpgrades.stats(id, lv)
		# Starbreaker: Pulslaser en Sweep Laser vuren op alles in het richtvierkant, hoe ver ook
		if (id == "blaster" or id == "beam") and aim_reach() > 0.0:
			st.reach = aim_reach()
			if id == "blaster":
				st.speed = float(st.speed) * 1.8
		dmg_src = id
		var n_proj := proj.size()
		match id:
			"blaster":
				# Richtvierkant: elk frame bijwerken (de HUD tekent het slot erop)
				var tg := find_target_box(cam_pos, drone.camera.global_basis, deg_to_rad(aim_box_deg()), float(st.reach) * s)
				aim_target = tg
				# Alleen schieten als er iets in het auto-aim-vizier zit (geen kogels in het niets)
				if tg != null and _cd(id, dt, 1.0 / float(st.rate)):
					var d := cam_fwd
					if tg != null:
						d = _blaster_dir(tg, origin, drone.camera.global_basis, float(st.speed) * s * _mult_speed())
					var n: int = st.count
					for k in n:
						var off := (k - (n - 1) * 0.5) * deg_to_rad(2.5)
						var dd := d.rotated(cam_up, off)
						_fire(origin, dd * float(st.speed) * s * _mult_speed(), float(st.dmg), float(st.reach) * s, bolt_col, st.pierce, "bolt")
					muzzle.light_energy = 2.0
					if _shoot_snd <= 0.0:
						_shoot_snd = 0.09
						_play2d("shoot", rng.randf_range(0.95, 1.08), -13.0)
			"smart":
				var cone := deg_to_rad(float(st.cone) + 4.0 * int(passives.get("optics", 0)) + float(DIFF[diff][5]))
				var reach := float(st.reach) * s
				var threats := _smart_projectiles(origin, cam_fwd, cone, reach, int(st.targets))
				var ex: Array = []
				for k in int(st.targets) - threats.size():
					var tg := find_target(origin, cam_fwd, cone, reach, ex)
					if tg == null:
						break
					ex.append(tg)
				smart_targets = ex
				smart_projectile_targets = threats
				if (not ex.is_empty() or not threats.is_empty()) and _cd(id, dt, 1.0 / float(st.rate)):
					var sp := float(st.speed) * s * _mult_speed()
					for shot: Dictionary in threats:
						var d := (_lead_projectile(shot, origin, sp) - origin).normalized()
						_fire(origin, d * sp, float(st.dmg), reach * 1.3, Color(1.0, 0.85, 0.2), 0, "bolt")
						proj.back().intercept = shot
					for tg: SwarmEnemy in ex:
						var d := (_lead(tg, origin, sp) - origin).normalized()
						_fire(origin, d * sp, float(st.dmg), reach * 1.3, Color(1.0, 0.85, 0.2), 0, "bolt")
					_play2d("shoot", 0.7, -11.0)
			"tractor":
				if _cd(id, dt, float(st.interval)):
					_magnet_grab(origin, st)
			"missiles":
				if _cd(id, dt, float(st.interval)):
					_launch_salvo(st)
			"blades":
				pass # laadt uit kills; ontlaadt alleen bij schildbreuk
			"tesla":
				_tesla_tick(dt, id, st)
			"nova":
				if _cd(id, dt, float(st.interval)):
					nova_flash_t = 0.18
					nova_burst_t = 0.5
					shockwave_player(float(st.radius) * s, float(st.dmg))
			"gust":
				if _cd(id, dt, float(st.interval)):
					_gust(st)
			"beam":
				beam_aim_deg = float(st.aim)
				var breach := float(st.reach) * s
				if beam_t <= 0.0 and beam_lock_t <= 0.0 and not beam_seek and _cd(id, dt, float(st.interval)):
					beam_seek = true
					beam_target = null
				if beam_seek:
					# Klaar om te vuren: wacht tot er een doelwit in de auto-aim-kegel komt
					beam_target = _beam_pick(breach, beam_aim_deg)
					if beam_target != null:
						beam_seek = false
						beam_lock_t = BEAM_LOCK_TIME
						_play2d("click", 1.2, -8.0)
				elif beam_lock_t > 0.0:
					# Locken: het doelwit knippert 3× snel; houd het in je auto-aim-kegel. Glipt het weg,
					# dan zoekt de laser opnieuw.
					var prev := beam_lock_t
					beam_lock_t -= dt
					if beam_target == null or not is_instance_valid(beam_target) or beam_target.hp <= 0.0 or not _beam_holds(beam_target, breach, beam_aim_deg):
						beam_target = null
						beam_lock_t = 0.0
						beam_seek = true
					else:
						for b in 3:
							var at := BEAM_LOCK_TIME * (1.0 - (b + 0.5) / 3.5)
							if prev > at and beam_lock_t <= at:
								beam_target.flash = 0.09
								_play2d("click", 1.8 + b * 0.5, -6.0)
						if beam_lock_t <= 0.0:
							beam_lock_t = 0.0
							beam_t = float(st.time)
							beam_cluster_anchor = beam_target.position
							beam_point = beam_target.position + up_at(beam_target.position) * beam_target.radius * 0.4
							beam_trace_point = beam_point
							beam_sweep_from = Vector3.INF
							beam_sweep_elapsed = 0.0
							beam_sweep_duration = 0.0
							_beam_tick = 0.0
							_play2d("zap", 0.45, -4.0)
							_play2d("click", 3.0, -2.0)
				if beam_t > 0.0:
					_sweep_beam(dt, st, cam_up)
			"cryo":
				_mine_tick(dt, id, st)
			"disc":
				_disc_orbit(dt, st)
			"wingman":
				_wingmen(dt, st)
		# Nieuwe schoten onthouden van welk wapen ze komen
		for i in range(n_proj, proj.size()):
			if not (proj[i] as Dictionary).has("src"):
				proj[i].src = id
	dmg_src = ""
	if not weapons.has("wingman"):
		for w in wingmen:
			w.visible = false
	if not weapons.has("cryo"):
		mine_zones.clear()
	if not weapons.has("disc"):
		orbit_discs.clear()
	_update_magnet(dt)


## Prop Wash: een windstoot in een kegel naar voren. Schade en alles wordt weggeblazen.
## Prop Wash: twee grote vleugels klappen rond je drone neer. Schade en terugduw RONDOM
## (niet alleen vooruit), en elke klap geeft je een beetje schild (nooit meer dan 25).
func _gust(st: Dictionary) -> void:
	var reach := float(st.reach) * s
	var dmg := float(st.dmg) * _mult_dmg()
	_gusts += 1
	if perks.has("gust_boom") and _gusts % 3 == 0:
		_hurricane(reach * 10.0, dmg * 2.0)
		return
	var u := up_at(dpos)
	for e: SwarmEnemy in enemies.duplicate():
		if not is_instance_valid(e) or e.hp <= 0.0:
			continue
		var to := e.position + up_at(e.position) * e.radius * 0.4 - dpos
		var d := to.length()
		if d > reach + e.radius or d < 0.001:
			continue
		damage(e, dmg, dpos)
		if is_instance_valid(e) and e.hp > 0.0 and not e.boss and not e.anchored:
			var push := (to / d + u * 0.25).normalized() * float(st.push) * s * (1.0 - 0.5 * d / reach)
			e.vel += push
			e.position += push * 0.06
	webs.blast(dpos, reach, dmg * 2.0)
	# Schild erbij
	var add := float(st.shield)
	if shield_t <= 0.0:
		shield_pool = 0.0
		shield_t = 4.0
		shield_max = 4.0
	elif shield_t < 4.0:
		shield_t = 4.0
	shield_pool = maxf(shield_pool, minf(SHIELD_CAP, shield_pool + add))
	# Beeld: vleugelklap + drukgolf langs de grond + stof dat rondom wegwaait
	_spawn_wings(reach)
	add_fx(dpos, 0.3 * s, reach * 1.05, 0.4, Color(0.8, 0.95, 1.0, 0.22))
	add_fx(dpos - u * 0.2 * s, 0.2 * s, reach * 0.7, 0.3, Color(0.6, 0.9, 1.0, 0.3))
	var fl := drone.global_basis.x
	var ff := fl.cross(u).normalized()
	fl = u.cross(ff).normalized()
	for k in 36:
		var an := TAU * k / 36.0 + rng.randf() * 0.15
		var dir := (fl * cos(an) + ff * sin(an) + u * rng.randf_range(-0.1, 0.25)).normalized()
		debris.append({p = dpos + dir * 0.4 * s, v = dir * reach * rng.randf_range(1.8, 2.8), t = 0.45, life = 0.45,
			col = Color(0.9, 0.97, 1.0, 0.85), sz = 0.06 * s, g = 0.0})
	_play2d("wingflap", rng.randf_range(0.9, 1.05), 0.0)


## Twee doorschijnende vleugels die van boven naar beneden rond de drone meppen.
func _spawn_wings(reach: float) -> void:
	if _wing_mesh == null:
		var am := ArrayMesh.new()
		var outline := [Vector2(0.0, 0.06), Vector2(0.3, 0.26), Vector2(0.62, 0.34), Vector2(0.88, 0.28), Vector2(1.0, 0.12),
			Vector2(0.96, -0.04), Vector2(0.78, -0.16), Vector2(0.55, -0.2), Vector2(0.32, -0.16), Vector2(0.12, -0.08), Vector2(0.0, -0.04)]
		var v := PackedVector3Array()
		var cols := PackedColorArray()
		for i in outline.size() - 1:
			var p0: Vector2 = outline[i]
			var p1: Vector2 = outline[i + 1]
			v.append_array([Vector3.ZERO, Vector3(p0.x, 0, -p0.y), Vector3(p1.x, 0, -p1.y)])
			# Rand feller dan de wortel: ziet eruit als een vlies met een gloeiende rand
			cols.append_array([Color(0.5, 0.85, 1.0, 0.05), Color(0.8, 0.97, 1.0, 0.5), Color(0.8, 0.97, 1.0, 0.5)])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = cols
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		am.surface_set_material(0, m)
		_wing_mesh = am
	var pair: Array[MeshInstance3D] = []
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _wing_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.get_parent().add_child(mi)
		pair.append(mi)
	wings.append({t = 0.0, size = reach * 0.8, nodes = pair})


func _update_wings(dt: float) -> void:
	if wings.is_empty():
		return
	var u := up_at(dpos)
	var fw := -drone.global_basis.z
	fw = (fw - u * fw.dot(u)).normalized() if (fw - u * fw.dot(u)).length() > 0.05 else Vector3.FORWARD
	var rt := fw.cross(u).normalized()
	var keep: Array = []
	for w: Dictionary in wings:
		w.t = float(w.t) + dt
		var t: float = w.t
		var nodes: Array = w.nodes
		if t > 0.5:
			for n: MeshInstance3D in nodes:
				n.queue_free()
			continue
		keep.append(w)
		# Snelle mep: van 80° omhoog naar 35° omlaag in 0,22 s (ease-in), daarna uitfaden
		var k := clampf(t / 0.22, 0.0, 1.0)
		var ang := deg_to_rad(lerpf(80.0, -35.0, k * k))
		var sz := float(w.size) * (1.0 + 0.15 * k)
		var fade := 1.0 - clampf((t - 0.22) / 0.28, 0.0, 1.0)
		var base := Basis(rt, u, -fw)
		for i in 2:
			var side := 1.0 if i == 0 else -1.0
			var b := base * Basis(Vector3(0, 0, 1), ang * side) * Basis.from_scale(Vector3(side, 1, 1) * sz * maxf(fade, 0.01))
			(nodes[i] as MeshInstance3D).global_transform = Transform3D(b, dpos + rt * side * 0.15 * s)
			(nodes[i] as MeshInstance3D).transparency = 1.0 - fade
	wings = keep


## Bosses get priority only if their centre lies within the same central cone.
func _beam_pick(reach: float, max_deg: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	for e: SwarmEnemy in enemies:
		if not _weapon_target_valid(e) or e.weak_of != null or not _beam_holds(e, reach, max_deg):
			continue
		if best == null or (e.boss and not best.boss) or (e.boss == best.boss and e.hp > best.hp):
			best = e
	return best


## The same angular limit applies to all targets, including bosses.
func _beam_point_in_cone(p: Vector3, reach: float, max_deg: float) -> bool:
	var d := p - cam_pos
	return d.length_squared() > 0.000001 and d.length() <= reach and cam_fwd.dot(d.normalized()) >= cos(deg_to_rad(max_deg))


func _beam_holds(e: SwarmEnemy, reach: float, max_deg: float) -> bool:
	if not _weapon_target_valid(e):
		return false
	return _beam_point_in_cone(e.position + up_at(e.position) * e.radius * 0.4, reach, max_deg)


func beam_aim_point() -> Variant:
	if beam_t > 0.0 and beam_point != Vector3.INF:
		return beam_point
	if not _weapon_target_valid(beam_target):
		return null
	return beam_target.position + up_at(beam_target.position) * beam_target.radius * 0.4


## Na een kill zoekt de straal alleen rond de oorspronkelijke lock-positie.
func _beam_cluster_target(reach: float, beam_reach: float, max_deg: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_d := INF
	if beam_cluster_anchor == Vector3.INF:
		return null
	# Zoek nog steeds rond het oorspronkelijke doel, maar kies de kortste volgende streek.
	var from := beam_cluster_anchor if beam_point == Vector3.INF else beam_point
	for e: SwarmEnemy in enemies:
		if not _weapon_target_valid(e) or e.weak_of != null or e.position.distance_to(beam_cluster_anchor) > reach or not _beam_holds(e, beam_reach, max_deg):
			continue
		var d := e.position.distance_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


func _stop_sweep_beam() -> void:
	beam_t = 0.0
	beam_target = null
	beam_cluster_anchor = Vector3.INF
	beam_point = Vector3.INF
	beam_trace_point = Vector3.INF
	beam_sweep_from = Vector3.INF
	beam_sweep_elapsed = 0.0
	beam_sweep_duration = 0.0
	for bolt: Dictionary in bolts.duplicate():
		if bool(bolt.get("sweep_visual", false)):
			bolts.erase(bolt)


func _sweep_beam(dt: float, st: Dictionary, cam_up: Vector3) -> void:
	beam_t -= dt
	var lock_reach := float(st.reach) * s
	var lock_deg := float(st.aim)
	# A live target leaving the central circle breaks the shot. Do not bend it off-screen.
	if _weapon_target_valid(beam_target) and not _beam_holds(beam_target, lock_reach, lock_deg):
		_stop_sweep_beam()
		return
	if beam_cluster_anchor == Vector3.INF and _weapon_target_valid(beam_target):
		beam_cluster_anchor = beam_target.position
	if not _weapon_target_valid(beam_target):
		# Houd het laatste straalpunt vast en sleep het vloeiend naar het volgende lokale doel.
		if beam_point == Vector3.INF:
			beam_point = beam_cluster_anchor
		beam_target = _beam_cluster_target(float(st.chain_range) * s, lock_reach, lock_deg)
		if beam_target == null:
			_stop_sweep_beam()
			return
		# The old point may have moved outside the cone if the player turned after the kill.
		if not _beam_point_in_cone(beam_point, lock_reach, lock_deg):
			_stop_sweep_beam()
			return
		beam_sweep_from = beam_point
		beam_sweep_elapsed = 0.0
		beam_sweep_duration = clampf(beam_point.distance_to(beam_target.position) / (20.0 * s), 0.22, 0.58)
	var target_point := beam_target.position + up_at(beam_target.position) * beam_target.radius * 0.4
	if beam_sweep_from != Vector3.INF:
		beam_sweep_elapsed = minf(beam_sweep_duration, beam_sweep_elapsed + dt)
		var k := smoothstep(0.0, 1.0, beam_sweep_elapsed / maxf(0.001, beam_sweep_duration))
		beam_point = beam_sweep_from.lerp(target_point, k)
		if beam_sweep_elapsed >= beam_sweep_duration:
			beam_sweep_from = Vector3.INF
	else:
		beam_point = target_point
	if not _beam_point_in_cone(beam_point, lock_reach, lock_deg):
		_stop_sweep_beam()
		return
	var origin := cam_pos + cam_fwd * 0.5 * s - cam_up * 0.45 * s
	var td := beam_point - origin
	var aim := td.normalized() if td.length_squared() >= 0.000001 else cam_fwd
	var end0 := beam_point + aim * beam_target.radius * 0.5
	if beam_sweep_from != Vector3.INF:
		end0 = beam_point + aim * 0.2 * s
	var ends: Array[Vector3] = [end0]
	if int(st.beams) >= 2:
		# The second beam is also directed inside the central area, even at its edges.
		var ray := (beam_point - cam_pos).normalized()
		var side_ray := ray.rotated(cam_up, deg_to_rad(-12.0))
		if cam_fwd.dot(side_ray) < cos(deg_to_rad(lock_deg)):
			side_ray = ray.rotated(cam_up, deg_to_rad(12.0))
		if cam_fwd.dot(side_ray) < cos(deg_to_rad(lock_deg)):
			var side_angle := cam_fwd.angle_to(side_ray)
			side_ray = cam_fwd.slerp(side_ray, deg_to_rad(lock_deg) / maxf(side_angle, 0.001)).normalized()
		ends.append(cam_pos + side_ray * lock_reach)
	# Verwijder vorige frame-stralen: er is steeds exact één zichtbare, doorgaande stroke.
	for bolt: Dictionary in bolts.duplicate():
		if bool(bolt.get("sweep_visual", false)):
			bolts.erase(bolt)
	_beam_tick -= dt
	var tick := _beam_tick <= 0.0
	if tick:
		_beam_tick = 0.12
	var previous := beam_trace_point if beam_trace_point != Vector3.INF and _beam_point_in_cone(beam_trace_point, lock_reach, lock_deg) else beam_point
	for di in ends.size():
		var end: Vector3 = ends[di]
		if di != 0:
			var wh := world_block(origin, end)
			if not wh.is_empty():
				end = wh.position
			if alt(end) < 0.0:
				end = ground_point(end)
		var bt := dt + 0.02
		bolts.append({pts = PackedVector3Array([origin, end]), t = bt, t0 = bt, w = float(st.width) * 0.3, jit = 0.0,
			col = Color(1.0, 0.1, 0.12), soft = true, sweep_visual = true})
		if rng.randf() < 0.3:
			_spark(end, Color(1.0, 0.35, 0.3), 1)
		if not tick:
			continue
		var w := float(st.width) * s
		# Test ook tussen de vorige tick en deze tick: de bewegende lichtstraal snijdt
		# daadwerkelijk door insecten die hij onderweg kruist, zonder extra DPS per tick.
		var samples := clampi(ceili(previous.distance_to(beam_point) / maxf(w, 0.1)), 1, 8) if di == 0 else 1
		for e: SwarmEnemy in enemies.duplicate():
			if not is_instance_valid(e) or e.hp <= 0.0:
				continue
			var c := e.position + up_at(e.position) * e.radius * 0.4
			var cp := Geometry3D.get_closest_point_to_segment(c, origin, end)
			var hit := cp.distance_to(c) < e.radius + w
			if di == 0 and not hit and samples > 1:
				for k in range(samples):
					var mid := previous.lerp(beam_point, float(k) / float(samples))
					cp = Geometry3D.get_closest_point_to_segment(c, origin, mid)
					if cp.distance_to(c) < e.radius + w:
						hit = true
						break
			if hit:
				var boss_x := 2.5 if e.boss or (e.weak_of != null and is_instance_valid(e.weak_of) and e.weak_of.boss) else 1.0
				damage(e, float(st.dps) * 0.12 * boss_x * _mult_dmg(), cp)
		webs.hit_segment(origin, end, float(st.dps) * 0.5)
	if tick:
		beam_trace_point = beam_point
	if beam_t <= 0.0:
		_stop_sweep_beam()

## Wingman Drones: vliegen schuin voor je (zodat je ze ziet) en schieten zelf op de dichtstbijzijnde vijand.
func _wingmen(dt: float, st: Dictionary) -> void:
	var n := int(st.count)
	while wingmen.size() < n:
		wingmen.append(_make_wingman())
		_wing_cd.append(rng.randf() * 0.5)
	_wing_ang += dt * 1.4
	var u := up_at(dpos)
	var back := -cam_fwd
	var side := cam_fwd.cross(u).normalized()
	for i in wingmen.size():
		var w := wingmen[i]
		w.visible = i < n
		if i >= n:
			continue
		var a := _wing_ang + TAU * i / maxf(n, 1)
		var want := dpos - back * (1.8 + 0.3 * sin(a)) * s + u * (0.45 + 0.1 * sin(a * 2.0)) * s + side * cos(a) * 1.1 * s
		# Monster Hunter: vliegt zelf naar een spin of baas toe en cirkelt eromheen
		if perks.has("wingman_hunter"):
			var prey := _hunter_target(dpos, float(st.reach) * s * 2.0)
			if prey != null and _is_scary(prey):
				var ring := prey.radius + 2.5 * s
				want = prey.position + u * (prey.radius + 1.0 * s) + (side * cos(a * 1.7) + back * sin(a * 1.7)) * ring
		# Medic Wing: bij weinig HP haalt de eerste wingman een larve op en brengt hem naar je toe
		var fetching := false
		if i == 0 and perks.has("larva_medic"):
			fetching = _medic_fetch(w, dt, u)
		if fetching:
			pass
		else:
			w.global_position = w.global_position.lerp(want, 1.0 - exp(-dt * 6.0)) if w.global_position.distance_to(want) < 8.0 * s else want
		w.rotate_object_local(Vector3.UP, dt * 2.0)
		# Propjes draaien
		for prop in w.get_children():
			if prop.has_meta("prop"):
				(prop as Node3D).rotate_object_local(Vector3.UP, dt * 40.0)
		_wing_cd[i] -= dt * _mult_rate()
		if _wing_cd[i] > 0.0:
			continue
		var tg: SwarmEnemy = null
		var bd := float(st.reach) * s
		if perks.has("wingman_hunter"):
			tg = _hunter_target(w.global_position, bd * 2.0)
		if tg == null:
			for e: SwarmEnemy in query(w.global_position, bd):
				var d := e.position.distance_to(w.global_position)
				if d < bd and e.hp > 0.0:
					bd = d
					tg = e
		if tg == null:
			_wing_cd[i] = 0.2
			continue
		_wing_cd[i] = 1.0 / float(st.rate)
		var sp := float(st.speed) * s * _mult_speed()
		var dir := (_lead(tg, w.global_position, sp) - w.global_position).normalized()
		_fire(w.global_position, dir * sp, float(st.dmg), float(st.reach) * s * 1.2, Color(0.55, 1.0, 0.6), int(st.pierce), "bolt")
		if _shoot_snd <= 0.0:
			_shoot_snd = 0.09
			_play2d("shoot", 1.5, -16.0)


## Medic Wing: true zolang deze wingman bezig is met een larve ophalen of afleveren.
func _medic_fetch(w: Node3D, dt: float, u: Vector3) -> bool:
	if _fetch.is_empty() or not (_fetch in loot.cats) or not is_instance_valid(_fetch.node):
		_fetch = {}
		if hp > max_hp * 0.4:
			return false
		_fetch = loot.nearest_cat(dpos, 70.0 * s)
		if _fetch.is_empty():
			return false
		hud.add_feed("Medic Wing: fetching a larva")
	var node := _fetch.node as Node3D
	var fly := 22.0 * s
	if not bool(_fetch.get("carried", false)):
		var tgt := node.position + u * 0.5 * s
		w.global_position = w.global_position.move_toward(tgt, fly * dt)
		if w.global_position.distance_to(tgt) < 0.6 * s:
			_fetch["carried"] = true
			play_at("ding", node.position, 1.3, -6.0)
	else:
		# Met de larve eronder terug naar de drone (oppakken gaat vanzelf als hij dichtbij is)
		w.global_position = w.global_position.move_toward(dpos + u * 0.25 * s, fly * 1.2 * dt)
		node.position = w.global_position - u * 0.4 * s
	return true


func _make_wingman() -> Node3D:
	var root := Node3D.new()
	root.scale = Vector3.ONE * 0.45
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.32, 0.27)
	m.metallic = 0.4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.55, 1.8, 0.7)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.06, 0.16) * s
	bm.material = m
	body.mesh = bm
	root.add_child(body)
	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.035 * s
	em.height = 0.07 * s
	em.material = glow
	eye.mesh = em
	eye.position = Vector3(0, 0.02, -0.08) * s
	root.add_child(eye)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var prop := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.07 * s
		pm.bottom_radius = 0.07 * s
		pm.height = 0.008 * s
		pm.radial_segments = 10
		pm.material = glow
		prop.mesh = pm
		prop.position = Vector3(cos(a), 0.4, sin(a)) * 0.13 * s
		prop.set_meta("prop", true)
		root.add_child(prop)
	for c in root.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.get_parent().add_child(root)
	root.global_position = dpos
	return root


## Cryo-mijn ontploft: schade en alles in de buurt wordt bevroren (trager).
func cryo_blast(p: Vector3, r: float, dmg: float, slow: float) -> void:
	for e: SwarmEnemy in enemies.duplicate():
		if not is_instance_valid(e) or e.hp <= 0.0:
			continue
		var d := e.position.distance_to(p)
		if d < r + e.radius:
			damage(e, dmg * _mult_dmg(), p)
			if is_instance_valid(e) and e.hp > 0.0:
				e.slow_t = maxf(e.slow_t, slow * (0.5 if e.boss else 1.0))
	webs.blast(p, r, dmg * 2.0)
	add_fx(p, 0.2 * s, r, 0.45, Color(0.6, 0.95, 1.0, 0.75))
	add_fx(p, 0.1 * s, r * 0.6, 0.3, Color(0.95, 1.0, 1.0, 0.9))
	for k in 16:
		var dir := (Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1), rng.randf_range(-1, 1))).normalized()
		debris.append({p = p, v = dir * r * rng.randf_range(1.0, 2.0), t = 0.6, life = 0.6,
			col = Color(0.7, 0.95, 1.0) if k % 2 == 0 else Color(1, 1, 1), sz = 0.07 * s, g = 3.0})
	play_at("hit", p, 0.55, -2.0)


func _fire(p: Vector3, v: Vector3, dmg: float, reach: float, col: Color, pierce: int, kind: String) -> void:
	proj.append({p = p, v = v, dmg = dmg, life = reach / maxf(v.length(), 0.001), r = 0.12 * s, col = col,
		pierce = pierce, kind = kind, hit = []})


func _lead(e: SwarmEnemy, from: Vector3, sp: float) -> Vector3:
	var t := from.distance_to(e.position) / maxf(sp, 0.001)
	return e.position + e.vel * t * 0.8 + up_at(e.position) * e.radius * 0.3


## Voorhouden mag de laser niet voorbij de rand van zijn lock-vierkant laten sturen.
func _blaster_dir(target: SwarmEnemy, origin: Vector3, cb: Basis, speed: float) -> Vector3:
	var l := cb.inverse() * (_lead(target, origin, speed) - origin)
	if l.z >= -0.01:
		return -cb.z.normalized()
	var edge := -l.z * tan(deg_to_rad(aim_box_deg()))
	l.x = clampf(l.x, -edge, edge)
	l.y = clampf(l.y, -edge, edge)
	return (cb * l).normalized()


## Alleen het doelpunt binnen het zichtbare richtvierkant (half = halve hoek) telt.
func find_target_box(origin: Vector3, cb: Basis, half: float, reach: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_a := 99.0
	var th := tan(half)
	var inv := cb.inverse()
	for e in enemies:
		if e.hp <= 0.0 or e.shielded or not e.visible or e.entry_t > 0.0 or e.emergence_t > 0.0:
			continue
		var to := e.position + up_at(e.position) * e.radius * 0.3 - origin
		var d := to.length()
		if d > reach or d < 0.01:
			continue
		var l := inv * to
		if l.z > -0.01:
			continue
		var ax := absf(l.x / -l.z)
		var ay := absf(l.y / -l.z)
		if ax > th or ay > th:
			continue
		var a := maxf(ax, ay)
		if a < best_a:
			best_a = a
			best = e
	return best


## Nearest incoming projectiles take priority over enemies inside the same aim cone.
func _smart_projectiles(origin: Vector3, axis: Vector3, cone: float, reach: float, count: int) -> Array:
	var near: Array = []
	var cos_c := cos(cone)
	for shot: Dictionary in eproj:
		var to: Vector3 = shot.p - origin
		var dist := to.length()
		if dist > reach or dist < 0.01 or axis.dot(to / dist) < cos_c or float(shot.life) <= 0.0:
			continue
		if String(shot.get("kind", "")) != "rocket" and (dpos - (shot.p as Vector3)).dot((shot.v as Vector3) - dvel) <= 0.0:
			continue
		near.append(shot)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return origin.distance_squared_to(a.p) < origin.distance_squared_to(b.p))
	return near.slice(0, mini(count, near.size()))


func _lead_projectile(shot: Dictionary, origin: Vector3, speed: float) -> Vector3:
	var at: Vector3 = shot.p
	var vel: Vector3 = shot.v
	var acceleration := grav_dir(at) * float(shot.g)
	var aim := at
	for k in 5:
		var t := origin.distance_to(aim) / maxf(speed, 0.001)
		aim = at + vel * t + acceleration * 0.5 * t * t
	return aim


## Relative swept-sphere test: bullet and enemy projectile move during the same physics tick.
func _intercept_projectile(old: Vector3, next: Vector3, radius: float, dt: float) -> bool:
	var best: Dictionary = {}
	var best_dist := INF
	for shot: Dictionary in eproj:
		var ep: Vector3 = shot.p
		var ev: Vector3 = shot.v
		var end := ep + (ev + grav_dir(ep) * float(shot.g) * dt) * dt
		var near := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, old - ep, next - end)
		if near.length() > radius + float(shot.r) + 0.10 * s:
			continue
		var dist := old.distance_squared_to(ep)
		if dist < best_dist:
			best_dist = dist
			best = shot
	if best.is_empty():
		return false
	var at: Vector3 = best.p
	eproj.erase(best)
	_spark(at, Color(1.0, 0.88, 0.42), 8)
	add_fx(at, 0.05 * s, 0.65 * s, 0.18, Color(1.0, 0.84, 0.28, 0.9))
	_play2d("hit", 1.6, -12.0)
	return true


## Vijand die het dichtst bij het midden van je beeld zit, binnen de kegel.
func find_target(origin: Vector3, axis: Vector3, cone: float, reach: float, exclude: Array) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_a := cone
	var cos_c := cos(cone)
	for e in enemies:
		if e in exclude or e.shielded:
			continue
		var to := e.position + Vector3(0, e.radius * 0.3, 0) - origin
		var d := to.length()
		if d > reach or d < 0.01:
			continue
		var c := axis.dot(to / d)
		if c < cos_c:
			continue
		var a := acos(clampf(c, -1.0, 1.0))
		# Grote vijanden (bazen) tellen iets ruimer
		a -= atan(e.radius / d) * 0.5
		if a < best_a:
			best_a = a
			best = e
	return best


func _random_targets(n: int, reach: float) -> Array:
	var near: Array = []
	for e in enemies:
		if e.position.distance_to(dpos) < reach and not e.shielded:
			near.append(e)
	near.sort_custom(func(a: SwarmEnemy, b: SwarmEnemy) -> bool: return a.position.distance_squared_to(dpos) < b.position.distance_squared_to(dpos))
	var out: Array = []
	for i in mini(n, near.size()):
		out.append(near[i])
	if boss != null and (boss in near) and not (boss in out) and not out.is_empty():
		out[0] = boss
	return out


func overcharge_stats() -> Dictionary:
	return SwarmUpgrades.stats("blades", int(weapons.get("blades", 1)))


## Alleen kills met andere wapens laden het schild; geen oneindige kettingreactie.
func _charge_overcharge(src: String, at: Vector3) -> void:
	if not weapons.has("blades") or overcharge_pool > 0.0 or _overcharge_releasing or src == "blades":
		return
	# De kill telt direct; de paarse ziel vliegt zichtbaar en gegarandeerd naar de drone.
	if overcharge_souls.size() >= 48:
		overcharge_souls.pop_front()
	var life := clampf(at.distance_to(dpos) / (28.0 * s), 0.18, 0.75)
	overcharge_souls.append({start = at, p = at, v = Vector3.ZERO, t = 0.0, life = life, side = drone.global_basis.x.normalized() * rng.randf_range(-1.0, 1.0) * s})
	overcharge_soul_flash_t = 0.22
	overcharge_kills += 1
	var st := overcharge_stats()
	if overcharge_kills >= int(st.kills):
		overcharge_kills = 0
		overcharge_pool = float(st.shield)
		overcharge_t = OVERCHARGE_SHIELD_TIME
		_overcharge_fx_cd = 0.0
		overcharge_visual_charge = 1.0
		# Korte violette laadpuls rond de eigen as (geen schermvullende schildbol).
		_pulse_ring(2.4 * s, 0.42, Color(0.65, 0.32, 1.0, 0.85))
		_pulse_ring(1.7 * s, 0.35, Color(0.85, 0.65, 1.0, 0.55), 0.09)
		_spark(dpos, Color(0.7, 0.45, 1.0), 12)
		hud.add_feed("OVERCHARGE: +%d shield" % int(overcharge_pool))
		_play2d("zap", 1.5, -9.0)


## HUD-waarschuwing begint als de helft van de actieve schildtijd op is.
func overcharge_warning() -> bool:
	return overcharge_pool > 0.0 and overcharge_t > 0.0 and overcharge_t <= OVERCHARGE_SHIELD_TIME * 0.5


## De vijf seconden lopen alleen tijdens actieve gameplay (geen level-up/pausetijd).
func _update_overcharge(dt: float) -> void:
	overcharge_burst_t = maxf(0.0, overcharge_burst_t - dt)
	overcharge_soul_flash_t = maxf(0.0, overcharge_soul_flash_t - dt)
	if not weapons.has("blades"):
		overcharge_pool = 0.0
		overcharge_t = 0.0
		return
	if overcharge_pool <= 0.0:
		overcharge_t = 0.0
		var ratio := float(overcharge_kills) / maxf(float(overcharge_stats().kills), 1.0)
		overcharge_visual_charge = move_toward(overcharge_visual_charge, ratio, dt * 4.0)
		return
	overcharge_t = maxf(0.0, overcharge_t - dt)
	if overcharge_t <= 0.0:
		_discharge_overcharge()
		return
	# Naarmate de timer afloopt trekken de energieboogjes sneller rond het frame.
	_overcharge_fx_cd -= dt
	if _overcharge_fx_cd <= 0.0:
		_overcharge_fx_cd = lerpf(0.055, 0.24, overcharge_t / OVERCHARGE_SHIELD_TIME)
		var axis := drone.global_basis.y.normalized()
		for k in 3:
			var dir := drone.global_basis.x.rotated(axis, time * 8.0 + k * TAU / 3.0).normalized()
			var origin := dpos + dir * 0.25 * s
			var tip := dpos + dir.rotated(axis, 0.85) * 0.8 * s + axis * 0.22 * s
			bolts.append({pts = PackedVector3Array([origin, tip]), t = 0.15, t0 = 0.15, w = 0.045, jit = 0.13, col = Color(0.7, 0.3, 1.0)})
		if overcharge_t < 1.0:
			_pulse_ring(1.3 * s, 0.17, Color(0.82, 0.32, 1.0, 0.7))


## Schildbreuk of timer afgelopen: drie bliksempaden springen door verschillende clusters.
func _discharge_overcharge() -> void:
	if not weapons.has("blades") or _overcharge_releasing:
		return
	_overcharge_releasing = true
	overcharge_pool = 0.0
	overcharge_t = 0.0
	overcharge_burst_t = 0.6
	overcharge_visual_charge = 0.0
	var st := overcharge_stats()
	var prev_src := dmg_src
	dmg_src = "blades"
	var visited: Dictionary = {}
	var endpoints: Array[Vector3] = [dpos, dpos, dpos]
	var reach := float(st.reach) * s
	var hop := float(st.hop) * s
	var max_hits := int(st.hits)
	var strikes := 0
	# De schildbreuk maakt een echte uitbreidende ring met een felle kern en nagolf.
	var axis := drone.global_basis.y.normalized()
	var right := drone.global_basis.x.normalized()
	var front := axis.cross(right).normalized()
	# Een felle voorflits plus vier ringen, waaronder twee schuin over de drone.
	_pulse_ring(reach * 1.12, 0.72, Color(0.78, 0.25, 1.0, 1.0))
	_pulse_ring(reach * 0.87, 0.62, Color(0.97, 0.56, 1.0, 0.9), 0.09)
	_pulse_ring(reach * 0.72, 0.56, Color(0.68, 0.22, 1.0, 0.85), 0.16, axis.rotated(front, 0.48))
	_pulse_ring(reach * 0.63, 0.54, Color(0.92, 0.4, 1.0, 0.7), 0.23, axis.rotated(right, -0.55))
	_pulse_ring(reach * 0.48, 0.4, Color(0.82, 0.42, 1.0, 0.65), 0.31)
	for k in mini(64, maxi(0, 470 - debris.size())):
		var a := TAU * k / 64.0
		var dir := right * cos(a) + front * sin(a)
		var life := rng.randf_range(0.35, 0.9)
		debris.append({p = dpos + dir * 0.4 * s, v = dir * reach * rng.randf_range(1.1, 2.3) + axis * rng.randf_range(-2, 2) * s, t = life, life = life, col = Color(0.97, 0.82, 1.0) if k % 3 == 0 else Color(0.67, 0.22, 1.0), sz = rng.randf_range(0.09, 0.16) * s, g = 0.0})
	for k in 10:
		var a := TAU * k / 10.0
		var dir := right * cos(a) + front * sin(a)
		var end := dpos + dir * reach * rng.randf_range(0.27, 0.62) + axis * rng.randf_range(-1.5, 1.5) * s
		bolts.append({pts = PackedVector3Array([dpos + dir * 0.25 * s, end]), t = 0.33, t0 = 0.33, w = 0.075, jit = 0.36, col = Color(0.76, 0.29, 1.0)})
	for n in max_hits:
		var branch := n % endpoints.size()
		var from := endpoints[branch]
		var best: SwarmEnemy = null
		var best_d := INF
		var search := reach if from == dpos else hop
		for e: SwarmEnemy in enemies:
			if not is_instance_valid(e) or e.hp <= 0.0 or e.shielded or not e.visible or e.entry_t > 0.0 or e.emergence_t > 0.0 or e.weak_of != null or visited.has(e.get_instance_id()):
				continue
			var d := e.position.distance_to(from)
			if d <= search + e.radius and e.position.distance_to(dpos) <= reach * 1.7 + e.radius and d < best_d:
				best_d = d
				best = e
		if best == null:
			endpoints[branch] = dpos
			continue
		visited[best.get_instance_id()] = true
		var at := best.position + up_at(best.position) * best.radius * 0.4
		endpoints[branch] = at
		bolts.append({pts = PackedVector3Array([from, at]), t = 0.45, t0 = 0.45, w = 0.15, jit = 0.5, col = Color(0.68, 0.25, 1.0)})
		bolts.append({pts = PackedVector3Array([from, at]), t = 0.27, t0 = 0.27, w = 0.045, jit = 0.22, col = Color.WHITE})
		add_fx(at, 0.1 * s, 1.25 * s, 0.25, Color(0.8, 0.46, 1.0, 0.8))
		damage(best, float(st.dmg) * _mult_dmg(), from)
		_stun(best, 1.6)
		strikes += 1
	dmg_src = prev_src
	_overcharge_releasing = false
	if specials.has("thunderstorm"):
		_make_storm_cloud(dpos)
	_play2d("boom_big", 1.25, -5.0)
	_play2d("zap", 0.75, -2.0)
	add_shake(0.68)
	hud.add_feed("OVERCHARGE DISCHARGE: %d hits!" % strikes)

## Upgrade-animaties en effecten blijven op hun wereldpositie achter.
func _spawn_afterimage() -> void:
	if is_instance_valid(afterimage_node):
		afterimage_node.queue_free()
	afterimage_node = _make_wingman()
	afterimage_node.scale = Vector3.ONE * 1.8
	afterimage_node.global_position = dpos
	afterimage_node.global_basis = drone.global_basis.orthonormalized().scaled(Vector3.ONE * 1.8)
	afterimage_pos = dpos
	afterimage_start = dpos
	afterimage_forward = cam_fwd.normalized()
	var side := afterimage_forward.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = drone.global_basis.x.normalized()
	var sign_x := -1.0 if rng.randf() < 0.5 else 1.0
	afterimage_goal = keep_above(dpos + side * sign_x * 5.0 * s + afterimage_forward * 2.0 * s, 0.3 * s)
	afterimage_t = 2.0
	afterimage_fire_cd = 0.18
	afterimage_shots = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.35, 1.0, 0.60, 0.55)
	for c: Node in afterimage_node.get_children():
		if c is MeshInstance3D:
			c.material_override = mat
	add_fx(dpos, 0.2 * s, 2.0 * s, 0.5, Color(0.4, 1.0, 0.6, 0.7))


func enemy_aim_point(e: SwarmEnemy) -> Vector3:
	if afterimage_t > 0.0 and not e.boss and not e.anchored and not e.kind in ["rocket_beetle", "brood_carrier"] and e.position.distance_to(afterimage_pos) < 14.0 * s:
		return afterimage_pos
	return dpos


func _make_storm_cloud(at: Vector3) -> void:
	if storm_clouds.size() >= 3:
		var old: Dictionary = storm_clouds.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()
	var cloud := Node3D.new()
	level.get_parent().add_child(cloud)
	cloud.global_position = at + Vector3.UP * 1.8 * s
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.30, 0.13, 0.52, 0.38)
	for i in 7:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(i) / 7.0
		puff.position = Vector3(cos(a) * 2.4, sin(a * 2.0) * 0.6, sin(a) * 2.4) * s
		puff.scale = Vector3(4.0, 1.5, 4.0) * s
		cloud.add_child(puff)
	storm_clouds.append({node = cloud, p = at, life = 5.0, tick = 0.0, mat = mat})
	hud.add_feed("THUNDERSTORM!")


func _update_expansion_buffs(dt: float) -> void:
	momentum_flash_t = maxf(0.0, momentum_flash_t - dt)
	if passives.has("momentum"):
		var before := momentum_charge
		momentum_charge = move_toward(momentum_charge, 1.0 if dvel.length() >= 5.0 * s else 0.0, dt * (0.1 if dvel.length() >= 5.0 * s else 0.35))
		if (before <= 0.0 and momentum_charge > 0.0) or (before < 1.0 and momentum_charge >= 1.0):
			momentum_flash_t = 0.65
	else:
		momentum_charge = 0.0
		momentum_flash_t = 0.0
	if afterimage_t > 0.0:
		afterimage_t = maxf(0.0, afterimage_t - dt)
		if is_instance_valid(afterimage_node):
			if afterimage_t <= 0.0:
				afterimage_node.queue_free()
			else:
				var c := afterimage_node.get_child(0) as MeshInstance3D
				(c.material_override as StandardMaterial3D).albedo_color.a = 0.55 * minf(1.0, afterimage_t * 2.0)
				var age := 2.0 - afterimage_t
				var progress := clampf(age / 0.62, 0.0, 1.0)
				afterimage_pos = afterimage_start.lerp(afterimage_goal, 1.0 - pow(1.0 - progress, 2.0))
				afterimage_node.global_position = afterimage_pos
				afterimage_fire_cd -= dt
				if afterimage_shots > 0 and afterimage_fire_cd <= 0.0 and age < 1.2:
					afterimage_shots -= 1
					afterimage_fire_cd = 0.19
					var target: SwarmEnemy = null
					var nearest := 24.0 * s
					for e: SwarmEnemy in enemies:
						if not _weapon_target_valid(e):
							continue
						var dist := e.position.distance_to(afterimage_pos)
						if dist < nearest:
							nearest = dist
							target = e
					var shot_dir := afterimage_forward
					if target != null:
						shot_dir = (_lead(target, afterimage_pos, 42.0 * s) - afterimage_pos).normalized()
					var muzzle_pos := afterimage_pos + shot_dir * 0.24 * s
					_fire(muzzle_pos, shot_dir * 42.0 * s, 6.0, 26.0 * s, Color(0.35, 1.0, 0.60), 0, "bolt")
					proj.back().src = "afterimage"
					add_fx(muzzle_pos, 0.05 * s, 0.25 * s, 0.12, Color(0.4, 1.0, 0.6, 0.65))
					play_at("shoot", muzzle_pos, 1.35, -15.0)
	var prev_src := dmg_src
	var keep: Array = []
	for cloud: Dictionary in storm_clouds:
		cloud.life = float(cloud.life) - dt
		if float(cloud.life) <= 0.0:
			if is_instance_valid(cloud.node):
				cloud.node.queue_free()
			continue
		var mat: StandardMaterial3D = cloud.mat
		mat.albedo_color.a = 0.38 * minf(1.0, float(cloud.life))
		cloud.tick = float(cloud.tick) - dt
		if float(cloud.tick) <= 0.0:
			cloud.tick = 0.55
			dmg_src = "blades"
			var hits := 0
			var at: Vector3 = cloud.p
			for e: SwarmEnemy in enemies.duplicate():
				if hits >= 3:
					break
				if not _weapon_target_valid(e) or e.position.distance_to(at) > 8.0 * s:
					continue
				var tip := e.position
				bolts.append({pts = PackedVector3Array([at + Vector3.UP * 2.2 * s, tip]), t = 0.3, t0 = 0.3, w = 0.13, jit = 0.45, col = Color(0.8, 0.45, 1.0)})
				damage(e, 10.0 * _mult_dmg(), at)
				_stun(e, 0.4)
				hits += 1
			if hits > 0:
				play_at("zap", at, 0.85, -10.0)
		keep.append(cloud)
	storm_clouds = keep
	dmg_src = prev_src


## Magneetklem: om de paar seconden pakt hij vanzelf twee vijanden en trekt ze naar elkaar toe.
## Liefst vijanden die je in beeld hebt (dan zie je de klap), anders de dichtstbijzijnde.
## Als ze botsen ontploffen ze samen (en alles eromheen krijgt de klap mee).
func _magnet_grab(_origin: Vector3, st: Dictionary) -> void:
	var busy: Array = []
	for m: Dictionary in magnet_pairs:
		busy.append(m.a)
		busy.append(m.b)
	var reach := float(st.reach) * s
	var big := 2.0 if perks.has("big_magnet") else 1.0
	reach *= big
	for k in int(st.pairs):
		var a := _magnet_pick(busy, dpos, reach, null)
		if a == null:
			return
		busy.append(a)
		var b := _magnet_pick(busy, a.position, 40.0 * s * big, a)
		if b == null:
			return
		busy.append(b)
		magnet_pairs.append({a = a, b = b, t = 0.0, ring = 0.0, dmg = float(st.dmg), r = float(st.radius) * s * big, pull = float(st.pull) * s * (1.5 if big > 1.0 else 1.0),
			spin = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()})
		_play2d("zap", 0.55, -10.0)
		_play2d("suck", rng.randf_range(0.92, 1.08), -4.0)


## Kies een vijand voor de magneet: dichtbij `from`, met een flinke voorkeur voor wat in beeld is.
func _magnet_pick(busy: Array, from: Vector3, reach: float, partner: SwarmEnemy) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_score := INF
	for e in enemies:
		if e in busy or e.hp <= 0.0 or e.shielded:
			continue
		if partner != null and e.boss and partner.boss:
			continue
		var d := e.position.distance_to(from)
		if d > reach:
			continue
		var to := e.position - cam_pos
		var view := cam_fwd.dot(to.normalized()) if to.length() > 0.01 else 1.0
		# In beeld (ongeveer binnen het blikveld) telt als veel dichterbij
		var score := d * (0.35 if view > 0.7 else (0.7 if view > 0.3 else 1.6))
		if score < best_score:
			best_score = score
			best = e
	return best


func _update_magnet(dt: float) -> void:
	dmg_src = "tractor"
	var keep: Array = []
	for m: Dictionary in magnet_pairs:
		var a: Variant = m.a
		var b: Variant = m.b
		if not (is_instance_valid(a) and is_instance_valid(b)) or (a as SwarmEnemy).hp <= 0.0 or (b as SwarmEnemy).hp <= 0.0 \
				or not (a as SwarmEnemy).is_inside_tree() or not (b as SwarmEnemy).is_inside_tree():
			continue
		var ea := a as SwarmEnemy
		var eb := b as SwarmEnemy
		m.t = float(m.t) + dt
		# Eerst even "vastgezogen" (trillen), dan steeds harder trekken (kwadratisch): ze schieten
		# op het eind echt op elkaar af. Een baas blijft staan en de ander vliegt erin.
		var tt := float(m.t)
		var sp := float(m.pull) * (0.15 + tt * tt * 3.2)
		var mid := (ea.position + eb.position) * 0.5
		if ea.boss:
			mid = ea.position
		elif eb.boss:
			mid = eb.position
		var gap0 := ea.position.distance_to(eb.position)
		for e: SwarmEnemy in [ea, eb]:
			if not e.boss:
				var before := e.position
				e.position = e.position.move_toward(mid, sp * dt)
				e.vel = Vector3.ZERO
				# Tollen en trillen terwijl ze meegesleurd worden
				e.rotate(m.spin, dt * (3.0 + tt * 14.0))
				if tt < 0.35:
					e.position += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.05 * s
				# Snelheidsstrepen achter het beest
				var mv := e.position - before
				if mv.length() > 0.02 * s:
					bolts.append({pts = PackedVector3Array([e.position, e.position - mv.normalized() * minf(mv.length() * 6.0, 2.5 * s) - mv * 2.0]),
						t = 0.05, col = Color(0.6, 0.9, 1.0, 0.8), jit = 0.0})
		var gap := ea.position.distance_to(eb.position)
		# Deeltjes en energieringen worden het midden in gezogen
		var cnt := 2 + int(tt * 4.0)
		for q in cnt:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			var rr := maxf(gap0 * 0.6, 1.5 * s) * rng.randf_range(0.7, 1.2)
			var life := 0.28
			debris.append({p = mid + dir * rr, v = -dir * rr / life, t = life, life = life,
				col = Color(0.45, 0.85, 1.0) if q % 2 == 0 else Color(0.85, 0.5, 1.0), sz = 0.05 * s, g = 0.0})
		m.ring = float(m.ring) - dt
		if float(m.ring) <= 0.0:
			m.ring = maxf(0.22 - tt * 0.1, 0.07)
			add_fx(mid, maxf(gap0 * 0.7, 2.0 * s), 0.1 * s, 0.3, Color(0.4, 0.8, 1.0, 0.55))
		if gap < (ea.radius + eb.radius) * 0.9 or tt > 2.5:
			var p := (ea.position + eb.position) * 0.5
			# Beide flink raken, daarna de explosie voor de omgeving
			damage(ea, float(m.dmg) * _mult_dmg(), p)
			damage(eb, float(m.dmg) * _mult_dmg(), p)
			explode(p, float(m.r), float(m.dmg) * 0.6)
			# De klap: witte flits, dubbele schokgolf, vonkenregen en schermschok
			add_fx(p, 0.1 * s, float(m.r) * 0.7, 0.14, Color(1.0, 1.0, 1.0, 0.95))
			add_fx(p, 0.2 * s, float(m.r) * 1.5, 0.35, Color(0.4, 0.8, 1.0, 0.85))
			add_fx(p, 0.2 * s, float(m.r) * 2.3, 0.55, Color(0.75, 0.45, 1.0, 0.5))
			for q in 26:
				var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized()
				debris.append({p = p, v = dir * rng.randf_range(6.0, 14.0) * s, t = 0.5, life = 0.5,
					col = [Color(1.0, 0.95, 0.7), Color(0.45, 0.85, 1.0), Color(1.0, 0.5, 0.2)][q % 3], sz = rng.randf_range(0.05, 0.11) * s, g = 6.0})
			shake = maxf(shake, 0.35 if p.distance_to(dpos) < 25.0 * s else 0.15)
			_play2d("slam", rng.randf_range(0.9, 1.1), -2.0)
			continue
		# Magneetstraal: van het vizier naar allebei, en tussen de twee in
		var cp := cam_pos + cam_fwd * 0.6 * s - drone.camera.global_basis.y * 0.15 * s
		bolts.append({pts = PackedVector3Array([ea.position, eb.position]), t = 0.02, col = Color(0.4, 0.85, 1.0), jit = 0.12 + tt * 0.1})
		bolts.append({pts = PackedVector3Array([ea.position, mid, eb.position]), t = 0.02, col = Color(0.85, 0.5, 1.0, 0.8), jit = 0.25})
		bolts.append({pts = PackedVector3Array([cp, ea.position]), t = 0.02, col = Color(0.3, 0.6, 1.0, 0.6), jit = 0.05})
		bolts.append({pts = PackedVector3Array([cp, eb.position]), t = 0.02, col = Color(0.3, 0.6, 1.0, 0.6), jit = 0.05})
		keep.append(m)
	magnet_pairs = keep


## Overbelasting: om de zoveel seconden een enorme ontlading rond de drone. Alles in de buurt krijgt
## een flinke klap, wordt weggeduwd en bliksem schiet naar de getroffen vijanden.
## Tesla Coil: lockt 2-5 doelwitten/clusters aan de rand van je beeld (buiten de middelste
## cirkel). Na de lock-animatie springt de bliksem door alle doelwitten en slaat vanaf elk
## doelwit over op alle insecten die er dichtbij zitten (en van daar nog één stap verder),
## tot maximaal 60 treffers.
func tesla_inner_deg() -> float:
	var deg := 16.0
	if weapons.has("smart"):
		var sst := SwarmUpgrades.stats("smart", int(weapons.smart))
		deg = maxf(deg, float(sst.cone) + 4.0 * int(passives.get("optics", 0)) + float(DIFF[diff][5]))
	return deg


func _tesla_tick(dt: float, id: String, st: Dictionary) -> void:
	if tesla_lock_t > 0.0:
		tesla_lock_t -= dt
		# Vergrendelde doelwitten: positie bijhouden (ook als er één doodgaat)
		for L: Dictionary in tesla_locks:
			var e: Variant = L.e
			if e != null and is_instance_valid(e) and (e as SwarmEnemy).hp > 0.0:
				L.p = (e as SwarmEnemy).position + up_at((e as SwarmEnemy).position) * (e as SwarmEnemy).radius * 0.4
		var k := 1.0 - tesla_lock_t / TESLA_LOCK_TIME
		for L: Dictionary in tesla_locks:
			if not bool(L.pinged) and k >= float(L.at):
				L.pinged = true
				_play2d("click", 2.4 + 0.3 * float(L.i), -9.0)
		if tesla_lock_t <= 0.0:
			tesla_lock_t = 0.0
			_tesla_fire(st)
			tesla_locks.clear()
		return
	if not tesla_seek:
		if _cd(id, dt, float(st.interval)):
			tesla_seek = true
			_tesla_seek_t = 0.0
			_tesla_wait = 0.0
		return
	_tesla_wait += dt
	_tesla_seek_t -= dt
	if _tesla_seek_t > 0.0:
		return
	_tesla_seek_t = 0.1
	var picks := _tesla_pick(st)
	# Liever wachten (tot 1,5 s) op genoeg doelwitten dan de grote klap op één insect te verspillen
	if picks.is_empty() or (picks.size() < int(st.locks) and _tesla_wait < 1.5):
		return
	tesla_seek = false
	tesla_lock_t = TESLA_LOCK_TIME
	tesla_locks.clear()
	for i in picks.size():
		var e: SwarmEnemy = picks[i]
		tesla_locks.append({e = e, p = e.position + up_at(e.position) * e.radius * 0.4, i = i,
			at = float(i) / float(picks.size()) * 0.6, pinged = false})
	_play2d("zap", 1.8, -12.0)


## Kiest clusters: vijanden in beeld, buiten de middelste cirkel, binnen bereik. Steeds het
## insect met de meeste buren binnen de splash-straal; buren tellen daarna niet meer mee.
func _tesla_pick(st: Dictionary) -> Array:
	var cam := drone.camera
	var reach := float(st.reach) * s
	var inner := deg_to_rad(tesla_inner_deg())
	var splash := float(st.splash) * s
	var cand: Array = []
	for e: SwarmEnemy in enemies:
		if not is_instance_valid(e) or e.hp <= 0.0 or not e.visible or e.weak_of != null:
			continue
		var c := e.position + up_at(e.position) * e.radius * 0.4
		var d := c - cam_pos
		if d.length() > reach or cam_fwd.angle_to(d) < inner or not cam.is_position_in_frustum(c):
			continue
		cand.append(e)
	var picks: Array = []
	var taken := {}
	for n in int(st.locks):
		var best: SwarmEnemy = null
		var best_n := -1
		for e: SwarmEnemy in cand:
			if taken.has(e):
				continue
			var cnt := 0
			for o: SwarmEnemy in cand:
				if not taken.has(o) and o.position.distance_to(e.position) < splash:
					cnt += 1
			if cnt > best_n or (cnt == best_n and e.boss):
				best_n = cnt
				best = e
		if best == null:
			break
		picks.append(best)
		for o: SwarmEnemy in cand:
			if o.position.distance_to(best.position) < splash:
				taken[o] = true
	# Volgorde: rond het scherm (op hoek om het vizier), zodat de bliksem een mooie boog maakt
	var mid := cam.get_viewport().get_visible_rect().size * 0.5
	picks.sort_custom(func(a: SwarmEnemy, b: SwarmEnemy) -> bool:
		return (cam.unproject_position(a.position) - mid).angle() < (cam.unproject_position(b.position) - mid).angle())
	return picks


## Verdoven (bazen veel korter)
func _stun(e: Variant, t: float) -> void:
	if e == null or not is_instance_valid(e) or (e as SwarmEnemy).hp <= 0.0:
		return
	var en := e as SwarmEnemy
	en.stun_t = maxf(en.stun_t, t * (0.25 if en.boss else 1.0))


## Vuren: eerst wordt het hele pad uitgerekend, daarna loopt de bliksem er zichtbaar
## doorheen: hop voor hop naar elk gelockt doelwit (met oplopende zaps), en vanaf elk
## doelwit vertakt hij een fractie later in de insecten eromheen. Elke treffer flitst,
## vonkt en tikt; aan het eind een dreun en een schokje als er veel geraakt is.
func _tesla_fire(st: Dictionary) -> void:
	var dmg := float(st.dmg) * _mult_dmg()
	var splash := float(st.splash) * s
	var max_hits := int(st.max_hits)
	var stun := float(st.stun)
	var hit := {}
	var count := 0
	# Start iets vóór en onder de camera, anders vult de straal je hele beeld
	var prev := cam_pos + cam_fwd * 1.2 * s - up_at(dpos) * 0.35 * s
	var t := 0.0
	var ev: Array = []
	var hop := 0
	for L: Dictionary in tesla_locks:
		var tp: Vector3 = L.p
		var e: Variant = L.e
		var ok: bool = e != null and is_instance_valid(e) and (e as SwarmEnemy).hp > 0.0 and not hit.has(e) and count < max_hits
		if ok:
			hit[e] = true
			count += 1
		ev.append({t = t, a = prev, b = tp, e = e if ok else null, dmg = dmg, main = true, hop = hop})
		hop += 1
		# Vertakken (2 stappen diep), iets na de hoofdtreffer
		var front: Array = [tp]
		for depth in 2:
			var nxt: Array = []
			for fp: Vector3 in front:
				for o: SwarmEnemy in enemies:
					if count >= max_hits:
						break
					if not is_instance_valid(o) or o.hp <= 0.0 or hit.has(o) or o.weak_of != null:
						continue
					var op := o.position + up_at(o.position) * o.radius * 0.4
					if op.distance_to(fp) > splash * (1.0 if depth == 0 else 0.7):
						continue
					hit[o] = true
					count += 1
					ev.append({t = t + 0.05 + depth * 0.06 + rng.randf() * 0.03, a = fp, b = op, e = o,
						dmg = dmg * (1.0 if depth == 0 else 0.8), main = false, hop = hop})
					nxt.append(op)
			front = nxt
		prev = tp
		t += 0.07
	for x: Dictionary in ev:
		x.stun = stun
	tesla_events.append_array(ev)
	_tesla_clock = 0.0
	_tesla_total = count
	_tesla_end_t = t + 0.15
	_play2d("zap", 0.7, -2.0)


## Speelt de bliksem-gebeurtenissen af die aan de beurt zijn.
func _tesla_events_tick(dt: float) -> void:
	if tesla_events.is_empty() and _tesla_end_t < 0.0:
		return
	_tesla_clock += dt
	var keep: Array = []
	var ticks := 0
	for x: Dictionary in tesla_events:
		if float(x.t) > _tesla_clock:
			keep.append(x)
			continue
		var a: Vector3 = x.a
		var b: Vector3 = x.b
		var e: Variant = x.e
		# Leeft het doelwit nog, dan eindigt de bliksem op zijn huidige plek
		if e != null and is_instance_valid(e) and (e as SwarmEnemy).hp > 0.0:
			var en := e as SwarmEnemy
			b = en.position + up_at(en.position) * en.radius * 0.4
		if bool(x.main):
			# Dikke paarse straal + witte kern + zijtakjes
			bolts.append({pts = PackedVector3Array([a, b]), t = 0.45, t0 = 0.45, w = 0.16, jit = 0.4, col = Color(0.55, 0.42, 1.0)})
			bolts.append({pts = PackedVector3Array([a, b]), t = 0.3, t0 = 0.3, w = 0.05, jit = 0.2, col = Color(1.0, 0.97, 1.0)})
			for k in 4:
				var tip := b + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)) * 2.0 * s
				bolts.append({pts = PackedVector3Array([b, tip]), t = 0.22, t0 = 0.22, w = 0.04, jit = 0.3, col = Color(0.7, 0.55, 1.0)})
			add_fx(b, 0.1 * s, 2.0 * s, 0.25, Color(0.75, 0.6, 1.0, 0.95))
			add_fx(b, 0.05 * s, 0.9 * s, 0.15, Color(1.0, 1.0, 1.0, 1.0))
			_play2d("zap", 0.9 + 0.15 * float(x.hop), -3.0)
			add_shake(0.12)
		else:
			bolts.append({pts = PackedVector3Array([a, b]), t = 0.32, t0 = 0.32, w = 0.06, jit = 0.35, col = Color(0.72, 0.6, 1.0)})
			add_fx(b, 0.05 * s, 0.9 * s, 0.18, Color(0.8, 0.7, 1.0, 0.85))
			if ticks < 3:
				ticks += 1
				_play2d("hit", rng.randf_range(1.6, 2.2), -10.0)
		for k in 3:
			debris.append({p = b, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 7.0 * s,
				t = 0.3, life = 0.3, col = Color(0.9, 0.85, 1.0), sz = 0.06 * s, g = 0.0})
		if e != null and is_instance_valid(e) and (e as SwarmEnemy).hp > 0.0:
			dmg_src = "tesla"
			damage(e as SwarmEnemy, float(x.dmg), a)
			_stun(e, float(x.stun))
			dmg_src = ""
	tesla_events = keep
	if tesla_events.is_empty() and _tesla_end_t >= 0.0 and _tesla_clock >= _tesla_end_t:
		_tesla_end_t = -1.0
		if _tesla_total > 8:
			_play2d("boom", 1.5, -6.0)
			add_shake(0.25)


## Exacte laadfractie van Shockwave, inclusief Cooling en trick-boost via _cd.
func shockwave_charge() -> float:
	if not weapons.has("nova"):
		return 0.0
	var st := SwarmUpgrades.stats("nova", int(weapons.nova))
	return clampf(1.0 - float(cds.get("nova", 0.0)) / maxf(float(st.interval), 0.01), 0.0, 1.0)


func shockwave_player(r: float, dmg: float) -> void:
	for e: SwarmEnemy in enemies.duplicate():
		var to := e.position - dpos
		var d := to.length()
		if d < r + e.radius:
			damage(e, dmg * _mult_dmg(), dpos)
			if not e.boss and not e.anchored:
				e.vel += to.normalized() * 10.0 * s
				e.position += to.normalized() * 0.8 * s
	webs.blast(dpos, r, dmg * 2.0)
	if dmg_src == "nova":
		# Shockwave heeft dezelfde leesbare radiale puls als Overcharge, zonder extra schade.
		_pulse_ring(r * 1.04, 0.60, Color(0.83, 0.30, 1.0, 1.0))
		_pulse_ring(r * 0.88, 0.46, Color(0.95, 0.52, 1.0, 0.80), 0.08)
		_pulse_ring(r * 0.63, 0.38, Color(0.68, 0.22, 1.0, 0.54), 0.16)
		var axis := drone.global_basis.y.normalized()
		for k in mini(32, maxi(0, 470 - debris.size())):
			var dir := drone.global_basis.x.rotated(axis, TAU * k / 32.0).normalized()
			var life := rng.randf_range(0.25, 0.5)
			debris.append({p = dpos + dir * 0.3 * s, v = dir * r * rng.randf_range(1.8, 2.7), t = life, life = life, col = Color(0.8, 0.3, 1.0) if k % 3 else Color(0.96, 0.8, 1.0), sz = 0.08 * s, g = 0.0})
		_play2d("shockwave", 1.0, -5.0)
	else:
		add_fx(dpos, 0.4 * s, r, 0.35, Color(1.0, 0.5, 0.9, 0.5))
		_play2d("boom", 1.5, -8.0)


# ================================================================== projectielen

func _update_proj(dt: float) -> void:
	for id in missile_salvos.keys():
		var salvo: Dictionary = missile_salvos[id]
		salvo.ttl = float(salvo.ttl) - dt
		if float(salvo.ttl) <= 0.0:
			missile_salvos.erase(id)
	var keep: Array = []
	for p: Dictionary in proj:
		p.life -= dt
		var kind: String = p.kind
		dmg_src = String(p.get("src", ""))
		if kind == "missile":
			if _update_player_missile(p, dt):
				keep.append(p)
			continue
		if kind == "mine":
			if _update_mine(p, dt):
				keep.append(p)
			continue
		if kind == "bomb" and p.has("fuse"):
			# Bait Bombs: ligt even op de grond en trekt grondbeestjes aan
			p.fuse = float(p.fuse) - dt
			_lure(p.p, 11.0 * s, dt)
			if rng.randf() < 0.4:
				_spark(p.p + up_at(p.p) * 0.2 * s, Color(1.0, 0.5, 0.15), 1)
			if float(p.fuse) <= 0.0:
				explode(p.p, float(p.blast) * 1.35, float(p.dmg))
			else:
				keep.append(p)
			continue
		if kind == "bomb":
			p.v = (p.v as Vector3) + grav_dir(p.p) * 9.0 * s * dt
		var old: Vector3 = p.p
		# Mild guidance only for interception shots, to account for steering rockets.
		if p.has("intercept") and p.intercept in eproj:
			var speed := (p.v as Vector3).length()
			var want := (_lead_projectile(p.intercept, old, speed) - old).normalized() * speed
			p.v = (p.v as Vector3).lerp(want, 1.0 - exp(-dt * 14.0)).normalized() * speed
		p.p = old + (p.v as Vector3) * dt
		var alive: bool = p.life > 0.0
		# Grond
		if alive and alt(p.p) <= 0.05 * s and kind == "bomb" and perks.has("bomb_lure"):
			p.fuse = 1.3
			p.v = Vector3.ZERO
			p.p = keep_above(p.p, 0.1 * s)
			keep.append(p)
			continue
		if alive and alt(p.p) <= 0.05 * s:
			alive = false
			if kind == "bomb" or kind == "missile":
				explode(p.p, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
			else:
				_spark(p.p, p.col, 3)
		# Webben en kisten zitten in de weg (en gaan kapot)
		if alive and webs.hit_segment(old, p.p, float(p.dmg) * _mult_dmg()):
			alive = false
			if kind == "bomb" or kind == "missile":
				explode(p.p, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
		if alive and loot.hit_segment(old, p.p, float(p.r)):
			alive = false
			if kind == "bomb" or kind == "missile":
				explode(p.p, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
		# Enemy projectiles can be physically intercepted by Seeker shots.
		if alive and dmg_src == "smart" and _intercept_projectile(old, p.p, float(p.r), dt):
			alive = false
		# Vijanden (veegtest langs het stuk dat het projectiel aflegde)
		if alive:
			var mid: Vector3 = (old + (p.p as Vector3)) * 0.5
			var seg_len: float = old.distance_to(p.p)
			for e: SwarmEnemy in query(mid, seg_len * 0.5 + float(p.r)):
				if (e in p.hit) or e.hp <= 0.0:
					continue
				var cp := Geometry3D.get_closest_point_to_segment(e.position + Vector3(0, e.radius * 0.4, 0), old, p.p)
				if cp.distance_to(e.position + Vector3(0, e.radius * 0.4, 0)) < e.radius + float(p.r):
					if kind == "bomb" or kind == "missile":
						explode(cp, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
						alive = false
						break
					damage(e, float(p.dmg) * _mult_dmg(), cp)
					_spark(cp, p.col, 4)
					(p.hit as Array).append(e)
					if int(p.pierce) <= 0:
						alive = false
						break
					p.pierce = int(p.pierce) - 1
		# Muren, schepen en missiedoelen houden schoten tegen
		if alive:
			var wh := world_block(old, p.p)
			if not wh.is_empty():
				alive = false
				var hp_at: Vector3 = wh.position
				var col: Object = wh.collider
				if col != null and col.has_meta("sb_target"):
					var tg: Variant = col.get_meta("sb_target")
					if is_instance_valid(tg) and not (tg in p.hit):
						if kind == "bomb" or kind == "missile":
							explode(hp_at, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
						else:
							damage(tg as SwarmEnemy, float(p.dmg) * _mult_dmg(), hp_at)
							_spark(hp_at, p.col, 4)
				elif kind == "bomb" or kind == "missile":
					explode(hp_at, float(p.blast), float(p.dmg), 2.0 if kind == "missile" else 1.0)
				else:
					_spark(hp_at, p.col, 3)
		if alive:
			keep.append(p)
	proj = keep


## Cryo-mijn: valt naar de grond, blijft liggen en knippert; komt er iets dichtbij, dan ontploft hij.
## Lure Mine: één mijn met een lont van 3 s. Hij zoekt zelf niets op: hij vliegt in een boog
## naar voren (links onder je vizier) en blijft liggen waar hij valt. Het laatste stukje van de lont
## zuigt hij alle beesten in de buurt naar zich toe (ook vliegers) en dan ontploft hij,
## ook als hij nog in de lucht hangt.
func _update_mine(p: Dictionary, dt: float) -> bool:
	if not bool(p.landed):
		p.v = (p.v as Vector3) + grav_dir(p.p) * 9.0 * s * dt
		p.p = (p.p as Vector3) + (p.v as Vector3) * dt
		if _agl(p.p) <= 0.12 * s:
			p.landed = true
			p.v = Vector3.ZERO
			p.p = ground_point(p.p) + up_at(p.p) * 0.12 * s
	p.fuse = float(p.fuse) - dt
	var fuse := float(p.fuse)
	# Knipperen: steeds sneller naarmate de lont opbrandt
	var blink := 0.5 + 0.5 * sin(fuse * (8.0 if fuse > 1.0 else 26.0))
	p.col = Color(0.45, 0.9, 1.0).lerp(Color(1, 1, 1), blink * 0.6)
	var pull_t := float(p.pull_t)
	if fuse <= pull_t:
		# Implosie: alles in de buurt wordt hard naar de mijn gezogen
		_lure(p.p, float(p.lure), dt, float(p.pull), true)
		p.pulse = float(p.get("pulse", 0.0)) - dt
		if float(p.pulse) <= 0.0:
			p.pulse = 0.18
			add_fx(p.p, float(p.lure), 0.3 * s, 0.22, Color(0.45, 0.9, 1.0, 0.22))
			if rng.randf() < 0.6:
				_spark(p.p, Color(0.6, 0.95, 1.0), 3)
	if fuse > 0.0:
		return true
	cryo_blast(p.p, float(p.blast), float(p.dmg), float(p.slow))
	if specials.has("implosion") and not bool(p.get("mini", false)):
		_implosion_wave(p.p)
	add_fx(p.p, 0.3 * s, float(p.blast) * 1.15, 0.35, Color(1.0, 0.6, 0.25, 0.6))
	play_at("boom", p.p, 1.1, -4.0)
	shake = maxf(shake, 0.25)
	# Cluster Mines: drie kleine mijnen vliegen eruit en zuigen de zwerm opnieuw samen
	if perks.has("bomb_lure") and not bool(p.get("mini", false)):
		for k in 3:
			var ang := TAU * k / 3.0 + rng.randf() * 0.6
			var side := Vector3(cos(ang), 0, sin(ang)) * 3.5 * s
			proj.append({p = (p.p as Vector3) + up_at(p.p) * 0.3 * s, v = side + up_at(p.p) * 4.0 * s, dmg = float(p.dmg) * 0.4,
				life = 9.0, r = 0.16 * s, col = Color(0.45, 0.9, 1.0), pierce = 0, kind = "mine", blast = float(p.blast) * 0.6,
				slow = float(p.slow), landed = false, hit = [], mini = true, fuse = 1.6, pull_t = 0.5,
				lure = float(p.lure) * 0.6, pull = float(p.pull), pulse = 0.0, src = p.get("src", "cryo")})
	return false


# ================================================================== dag/nacht (survival)

## Sleutelmomenten van de dag. p = 0 bij de start (zonsopgang), p = 1 bij baas 10 (nacht).
## [p, lucht boven, horizon, grond, zon-hoogte, zon-richting, zonkleur, zonsterkte,
##  omgevingskleur, omgevingssterkte, belichting, nacht]
const DAY_KEYS := [
	[0.0, Color(0.25, 0.3, 0.62), Color(1.0, 0.62, 0.42), Color(0.2, 0.22, 0.2), 8.0, 160.0, Color(1.0, 0.7, 0.45), 1.5, Color(0.85, 0.75, 0.65), 0.9, 1.0, 0.0],
	[0.3, Color(0.3, 0.42, 0.74), Color(1.0, 0.7, 0.46), Color(0.24, 0.2, 0.15), 42.0, 190.0, Color(1.0, 0.82, 0.58), 1.7, Color(0.9, 0.72, 0.55), 0.8, 0.95, 0.0],
	[0.55, Color(0.26, 0.3, 0.58), Color(1.0, 0.55, 0.28), Color(0.24, 0.16, 0.12), 20.0, 220.0, Color(1.0, 0.64, 0.34), 1.65, Color(0.92, 0.6, 0.42), 0.8, 0.98, 0.0],
	[0.75, Color(0.18, 0.15, 0.4), Color(1.0, 0.36, 0.2), Color(0.16, 0.1, 0.1), 3.0, 245.0, Color(1.0, 0.45, 0.25), 1.1, Color(0.72, 0.42, 0.38), 0.8, 1.05, 0.1],
	[0.87, Color(0.05, 0.06, 0.2), Color(0.3, 0.16, 0.26), Color(0.05, 0.04, 0.07), -3.0, 255.0, Color(0.8, 0.4, 0.3), 0.04, Color(0.34, 0.32, 0.5), 0.8, 1.15, 0.6],
	[1.0, Color(0.01, 0.02, 0.08), Color(0.08, 0.11, 0.25), Color(0.02, 0.03, 0.05), 40.0, 60.0, Color(0.62, 0.72, 1.0), 0.7, Color(0.34, 0.4, 0.66), 1.0, 1.2, 1.0],
]
const MOON_ROT := Vector3(-40.0, 60.0, 0.0)


func day_phase() -> float:
	if day_force >= 0.0:
		return day_force
	return clampf((float(wave - 1) + clampf(wave_time / WAVE_LEN, 0.0, 1.0)) / 10.0, 0.0, 1.0)


func _update_daycycle(dt: float) -> void:
	if session == null or session.day_sky == null:
		return
	_day_t -= dt
	session.day_sky.set_shader_parameter("time_s", time)
	if _day_t > 0.0:
		return
	_day_t = 0.25
	var p := day_phase()
	var i := 0
	while i < DAY_KEYS.size() - 2 and p > float(DAY_KEYS[i + 1][0]):
		i += 1
	var a: Array = DAY_KEYS[i]
	var b: Array = DAY_KEYS[i + 1]
	var k := clampf((p - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var top := (a[1] as Color).lerp(b[1], k)
	var hor := (a[2] as Color).lerp(b[2], k)
	var gnd := (a[3] as Color).lerp(b[3], k)
	var scol := (a[6] as Color).lerp(b[6], k)
	var nightv := lerpf(float(a[11]), float(b[11]), k)
	var sun := session.sun_light
	# Na de schemering wordt de zon de maan (op dat moment is het licht bijna uit: geen sprong)
	if p > 0.87:
		sun.rotation_degrees = MOON_ROT
		sun.light_energy = lerpf(0.04, 0.7, k)
	else:
		sun.rotation_degrees = Vector3(-lerpf(float(a[4]), float(b[4]), k), lerpf(float(a[5]), float(b[5]), k), 0.0)
		sun.light_energy = lerpf(float(a[7]), float(b[7]), k)
	sun.light_color = scol
	var env := session.environment
	env.ambient_light_color = (a[8] as Color).lerp(b[8], k)
	env.ambient_light_energy = lerpf(float(a[9]), float(b[9]), k)
	env.tonemap_exposure = lerpf(float(a[10]), float(b[10]), k)
	env.fog_light_color = hor.lerp(top, 0.3) * 0.85
	var sm := session.day_sky
	sm.set_shader_parameter("top_color", Vector3(top.r, top.g, top.b))
	sm.set_shader_parameter("horizon_color", Vector3(hor.r, hor.g, hor.b))
	sm.set_shader_parameter("ground_color", Vector3(gnd.r, gnd.g, gnd.b))
	sm.set_shader_parameter("sun_color", Vector3(scol.r, scol.g, scol.b))
	sm.set_shader_parameter("sun_vis", 0.0 if p > 0.87 else clampf(1.0 - nightv * 1.5, 0.0, 1.0))
	if p <= 0.87:
		sm.set_shader_parameter("sun_dir", sun.global_basis.z)
	var mb := Basis.from_euler(MOON_ROT * (PI / 180.0))
	sm.set_shader_parameter("moon_dir", mb.z)
	sm.set_shader_parameter("night", nightv)


## Lure Mines: is de cooldown klaar, dan liggen er links en rechts van je vizier twee ovale
## doelgebieden op de grond (ze volgen de vorm van de grond en bewegen mee met je camera).
## Na een korte richttijd worden de mijnen er in een boog naartoe geschoten. Loopt er iets
## in het ovaal, dan ontploffen ze meteen bij de landing; anders blijven ze als mijnenveld liggen.
const MINE_AIM_TIME := 0.8
const MINE_FLIGHT := 0.7


func _agl(p: Vector3) -> float:
	return (p - ground_point(p)).dot(up_at(p))


## Middelpunt van een doelovaal: straal vanuit de camera, side graden opzij, schuin naar beneden.
func _mine_spot(side_deg: float, down_deg := 12.0) -> Vector3:
	var up := up_at(dpos)
	var f := cam_fwd
	var flat := (f - up * f.dot(up)).normalized()
	if flat.length() < 0.1:
		flat = -drone.global_basis.z
	# Minstens 12° naar beneden kijken, zodat het ovaal altijd vóór je op de grond ligt
	var right := flat.cross(up).normalized()
	var pitch := minf(f.dot(up) - sin(deg_to_rad(down_deg - 12.0)), -sin(deg_to_rad(down_deg)))
	var dir := (flat * sqrt(maxf(0.0, 1.0 - pitch * pitch)) + up * pitch).rotated(up, deg_to_rad(-side_deg)).normalized()
	var p := cam_pos
	var step := 0.6 * s
	for i in 70:
		p += dir * step
		if _agl(p) <= 0.0:
			break
	var d := (p - cam_pos).length()
	if d < 6.0 * s:
		p = cam_pos + dir * 6.0 * s
	return ground_point(p)


## Ringpunten van een ovaal op de grond (volgt de grondvorm).
func _mine_ring(c: Vector3, rx: float, rz: float, n: int) -> PackedVector3Array:
	var up := up_at(c)
	var f := cam_fwd - up * cam_fwd.dot(up)
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var r := f.cross(up).normalized()
	var pts := PackedVector3Array()
	for i in n + 1:
		var a := TAU * i / n
		var q := c + r * cos(a) * rx + f * sin(a) * rz
		pts.append(ground_point(q) + up_at(q) * 0.08 * s)
	return pts


var _mine_c := Vector3.ZERO
var _mine_has_c := false


## Waar de mijnencirkel ligt: links-onder in beeld (linker ~40%, onderste ~65%) zoekt hij de
## plek met de meeste vijand-HP eromheen: een grote groep of één dikke vijand. Niets daar?
## Dan de vaste plek links onder het vizier. De cirkel glijdt soepel naar zijn doel.
func _mine_target(zone_r: float) -> Vector3:
	var cam := drone.camera
	var vs := cam.get_viewport().get_visible_rect().size
	var cand: Array = []
	for e: SwarmEnemy in enemies:
		if not is_instance_valid(e) or e.hp <= 0.0 or not e.visible or e.weak_of != null:
			continue
		if _agl(e.position) > 3.0 * s or e.position.distance_to(cam_pos) > 55.0 * s:
			continue
		if not cam.is_position_in_frustum(e.position):
			continue
		var sp := cam.unproject_position(e.position)
		if sp.x < vs.x * 0.42 and sp.y > vs.y * 0.35:
			cand.append(e)
	var goal := _mine_spot(-18.0, 16.0)
	var best := 0.0
	for e: SwarmEnemy in cand:
		var score := 0.0
		for o: SwarmEnemy in cand:
			if o.position.distance_to(e.position) < zone_r * 1.6:
				score += o.hp
		if score > best:
			best = score
			goal = ground_point(e.position)
	if not _mine_has_c or _mine_c.distance_to(goal) > 30.0 * s:
		_mine_c = goal
		_mine_has_c = true
	else:
		_mine_c = ground_point(_mine_c.lerp(goal, 0.12))
	return _mine_c


func _mine_tick(dt: float, id: String, st: Dictionary) -> void:
	# Geen doelcirkel meer: elke keer dat hij klaar is gaat er één mijn naar voren
	mine_zones.clear()
	if _cd(id, dt, float(st.interval)):
		_mine_launch(st)


func _mine_launch(st: Dictionary) -> void:
	var g := 9.0 * s
	var tgt := _mine_spot(-12.0, 14.0) + up_at(dpos) * 0.12 * s
	var p0 := dpos - drone.global_basis.x * 0.25 * s
	var T := MINE_FLIGHT
	# Ballistische boog: v = verschil / T  minus  zwaartekracht × T / 2
	var v := (tgt - p0) / T - grav_dir(p0) * g * T * 0.5
	proj.append({p = p0, v = v, dmg = float(st.dmg), life = 99.0,
		r = 0.3 * s, col = Color(0.45, 0.9, 1.0), pierce = 0, kind = "mine", blast = float(st.radius) * s,
		slow = float(st.slow), landed = false, hit = [], fuse = float(st.fuse), pull_t = float(st.pull_t),
		lure = float(st.lure) * s, pull = float(st.pull) * s, pulse = 0.0})
	_play2d("launch", 1.1, -7.0)


## Boemerangschijf: vliegt rechtdoor, keert om en komt terug naar de drone. Snijdt door alles heen;
## op de terugweg kan hij dezelfde vijanden nog een keer raken.
## Boemerangs blijven permanent in een wijde, snelle baan; elke upgrade voegt er één toe.
func _disc_orbit(dt: float, st: Dictionary) -> void:
	var count := int(st.count)
	var changed := orbit_discs.size() != count
	while orbit_discs.size() < count:
		orbit_discs.append({p = dpos, age = 0.0, hr = float(st.r) * s, kind = "disc", col = Color(1.0, 0.65, 0.2)})
	while orbit_discs.size() > count:
		orbit_discs.pop_back()
	_disc_angle = fposmod(_disc_angle + float(st.spin) * dt, TAU)
	var up := up_at(dpos)
	# De lange as wijst in de vliegrichting; vloeiende rotatie vermijdt een teleport bij yaw.
	var desired := cam_fwd - up * cam_fwd.dot(up)
	var heading := _disc_heading - up * _disc_heading.dot(up)
	if heading.length_squared() < 0.001:
		heading = desired if desired.length_squared() > 0.001 else up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	heading = heading.normalized()
	if desired.length_squared() > 0.02:
		desired = desired.normalized()
		# Een ellips is 180 graden symmetrisch: neem de kortste draai.
		if desired.dot(heading) < 0.0:
			desired = -desired
		heading = heading.lerp(desired, 1.0 - exp(-dt * 5.0)).normalized()
	_disc_heading = heading
	var ax := heading.cross(up).normalized()
	var r := float(st.radius) * s
	var long_r := float(st.long_radius) * s
	var hr := float(st.r) * s
	var dmg := float(st.dmg) * _mult_dmg()
	for j in count:
		var disc: Dictionary = orbit_discs[j]
		var angle := _disc_angle + TAU * j / count
		var next := keep_above(dpos + ax * cos(angle) * r + heading * sin(angle) * long_r + up * (sin(angle * 2.0) * 0.55 - 0.12) * s, 0.15 * s)
		var old: Vector3 = disc.p
		if changed or old.distance_to(next) > 14.0 * s:
			old = next
		disc.p = next
		disc.age = float(disc.age) + dt
		var mid := (old + next) * 0.5
		for e: SwarmEnemy in query(mid, old.distance_to(next) * 0.5 + hr):
			if not _weapon_target_valid(e) or float(e.disc_hit_until.get(j, -1.0)) > time:
				continue
			var center := e.position + up_at(e.position) * e.radius * 0.4
			var cp := Geometry3D.get_closest_point_to_segment(center, old, next)
			if cp.distance_to(center) < hr + e.radius:
				e.disc_hit_until[j] = time + 0.30
				damage(e, dmg, cp)
				_spark(cp, Color(1.0, 0.8, 0.35), 4)
		webs.hit_segment(old, next, dmg)
		if perks.has("disc_harvest"):
			for o: Dictionary in orbs:
				if Geometry3D.get_closest_point_to_segment(o.p, old, next).distance_to(o.p) < hr + 0.9 * s:
					o.p = dpos
					o.v = Vector3.ZERO
		if debris.size() < 470 and rng.randf() < 0.7:
			debris.append({p = old, v = (old - next) * 2.0, t = 0.15, life = 0.15, col = Color(1.0, 0.66, 0.24), sz = 0.12 * s, g = 0.0})

## Levende baas binnen bereik (of null): raketten gaan daar eerst op af.
func _weapon_target_valid(raw: Variant) -> bool:
	if not is_instance_valid(raw) or not raw is SwarmEnemy:
		return false
	var e := raw as SwarmEnemy
	return e.hp > 0.0 and e.visible and not e.shielded and not e.stage_lock and e.queen_rage_t <= 0.0 and e.entry_t <= 0.0 and e.emergence_t <= 0.0 and not e.is_queued_for_deletion()


func _boss_target(reach: float) -> SwarmEnemy:
	if _weapon_target_valid(boss) and boss.position.distance_to(dpos) < reach:
		return boss
	for e: SwarmEnemy in enemies:
		if _weapon_target_valid(e) and e.boss and e.position.distance_to(dpos) < reach:
			return e
	return null


func _hot_target(from: Vector3, reach: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_score := -INF
	for e: SwarmEnemy in enemies:
		if not _weapon_target_valid(e) or e.weak_of != null:
			continue
		var d := e.position.distance_to(from)
		if d > reach:
			continue
		var score := e.weapon_heat * 100.0 + minf(e.hp, 50.0) * 0.1 - d / s * 0.08
		if score > best_score:
			best_score = score
			best = e
	return best


## Willekeurig doel in de buurt (gewogen: wie meer schiet/dichterbij is, iets vaker).
func _random_target(from: Vector3, reach: float) -> SwarmEnemy:
	var pool: Array[SwarmEnemy] = []
	var w: Array[float] = []
	var tot := 0.0
	for e: SwarmEnemy in enemies:
		if not _weapon_target_valid(e) or e.weak_of != null:
			continue
		var d := e.position.distance_to(from)
		if d > reach:
			continue
		var wt := 1.0 + e.weapon_heat * 2.0 + (1.0 - d / reach)
		pool.append(e)
		w.append(wt)
		tot += wt
	if pool.is_empty():
		return null
	var r := rng.randf() * tot
	for i in pool.size():
		r -= w[i]
		if r <= 0.0:
			return pool[i]
	return pool.back()


## Elke raket kiest zijn eigen doel: 75% kans op de baas (als die er is), anders een
## willekeurige vijand in de buurt. Het salvo (FULL SALVO-stun) telt alleen de baasraketten.
func _launch_salvo(st: Dictionary) -> void:
	var bt := _boss_target(INF)
	var count := int(st.count)
	var targets: Array[SwarmEnemy] = []
	var boss_n := 0
	for k in count:
		var tg: SwarmEnemy = null
		if bt != null and rng.randf() < 0.75:
			tg = bt
		else:
			tg = _random_target(dpos, 55.0 * s)
			if tg == null:
				tg = bt
		if tg == null:
			continue
		if tg == bt:
			boss_n += 1
		targets.append(tg)
	if targets.is_empty():
		return
	_salvo_serial += 1
	var speed := float(st.speed) * s * _mult_speed()
	var life := 6.0
	for tg in targets:
		life = maxf(life, dpos.distance_to(tg.position) / maxf(speed, 0.01) + 3.0)
	life = minf(life, 18.0)
	if boss_n > 0:
		missile_salvos[_salvo_serial] = {pending = boss_n, total = boss_n, hits = 0, target_id = 0, failed = false, ttl = life + 1.0, boss_damage = {}}
	for k in targets.size():
		var tg := targets[k]
		var up := up_at(tg.position)
		var side := (tg.position - dpos).cross(up).normalized()
		if side.length_squared() < 0.001:
			side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		var clearance := maxf(4.5 * s, tg.radius + (float(st.radius) + 2.0) * s)
		var will_miss := rng.randf() < MISSILE_MISS_CHANCE
		var miss_offset := side * clearance * (-1.0 if k % 2 == 0 else 1.0) + up * 1.2 * s
		var miss_point := keep_above(tg.position + up * tg.radius * 0.4 + miss_offset, 0.15 * s)
		var v0 := (Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)) * 0.6 + up_at(dpos)).normalized() * 8.0 * s + dvel
		proj.append({p = dpos + up_at(dpos) * 0.15 * s, v = v0, dmg = float(st.dmg), life = life, r = 0.2 * s,
			col = Color(1.0, 0.35, 0.3), pierce = 0, kind = "missile", src = "missiles", target = tg, sp = speed,
			blast = float(st.radius) * s, hit = [], heat = 0.0, salvo = _salvo_serial,
			will_miss = will_miss, miss_offset = miss_offset, miss_point = miss_point})
		if tg != bt:
			proj.back().salvo = -1  # bijdoel: telt niet mee voor de salvo-stun
	_play2d("launch", 1.3, -9.0)


## Een succesvolle EMP-splash verdooft en laat gewone vliegers vallen.
func _emp_burst(at: Vector3, r: float) -> void:
	_pulse_ring(r, 0.45, Color(0.35, 0.85, 1.0, 0.9), 0.0, Vector3.UP, at)
	for e: SwarmEnemy in enemies.duplicate():
		if not _weapon_target_valid(e) or e.boss or e.weak_of != null or e.position.distance_to(at) > r + e.radius:
			continue
		_stun(e, 1.5)
		if e.air:
			e.emp_fall_t = maxf(e.emp_fall_t, 1.5)
			e.vel = Vector3.DOWN * 2.0 * s


func _implosion_wave(at: Vector3) -> void:
	var st := SwarmUpgrades.stats("nova", int(weapons.get("nova", 5)))
	var r := float(st.radius) * s
	var prev_src := dmg_src
	dmg_src = "nova"
	for e: SwarmEnemy in enemies.duplicate():
		if not _weapon_target_valid(e):
			continue
		var off := e.position - at
		if off.length() <= r + e.radius:
			damage(e, float(st.dmg) * _mult_dmg(), at)
			if not e.boss and not e.anchored and e.hp > 0.0:
				e.vel += off.normalized() * 10.0 * s
				e.position += off.normalized() * 0.8 * s
	webs.blast(at, r, float(st.dmg) * 2.0)
	_pulse_ring(r, 0.55, Color(0.9, 0.35, 1.0, 0.9), 0.0, Vector3.UP, at)
	_pulse_ring(r * 0.8, 0.4, Color(0.8, 0.65, 1.0, 0.75), 0.08, Vector3.UP, at)
	play_at("shockwave", at, 1.0, -6.0)
	dmg_src = prev_src


## Een misser, onderschepping of hit op een ander doel breekt de streak van dit salvo.
func _salvo_result(p: Dictionary, target: SwarmEnemy) -> void:
	var id := int(p.get("salvo", -1))
	if not missile_salvos.has(id):
		return
	var salvo: Dictionary = missile_salvos[id]
	salvo.pending = int(salvo.pending) - 1
	if _weapon_target_valid(target) and target.boss and target._shield_t <= 0.0:
		var eid := target.get_instance_id()
		if int(salvo.target_id) == 0:
			salvo.target_id = eid
		if int(salvo.target_id) == eid:
			salvo.hits = int(salvo.hits) + 1
		else:
			salvo.failed = true
	else:
		salvo.failed = true
	if int(salvo.pending) > 0:
		return
	if not bool(salvo.failed) and int(salvo.hits) == int(salvo.total) and _weapon_target_valid(target) and target.missile_stun_lockout <= 0.0:
		target.stun_t = maxf(target.stun_t, 2.2)
		target.missile_stun_lockout = 5.0
		add_fx(target.position + up_at(target.position) * target.radius * 0.4, 0.1 * s, target.radius * 2.4, 0.5, Color(1.0, 0.9, 0.35, 0.9))
		hud.show_message("FULL SALVO — BOSS STUNNED!", Color(1.0, 0.8, 0.35), 1.4)
		_play2d("zap", 0.85, -4.0)
	missile_salvos.erase(id)


func _missile_damage(p: Dictionary, target: SwarmEnemy) -> float:
	var heat := float(p.get("heat", 0.0))
	if _weapon_target_valid(target):
		heat = maxf(heat, target.weapon_heat)
	return float(p.dmg) * (1.0 + clampf(heat, 0.0, 1.0) * (1.0 if perks.has("heat_seekers") else 0.6))


func _missile_impact(p: Dictionary, at: Vector3, target: SwarmEnemy = null) -> void:
	if bool(p.get("will_miss", false)):
		# Mislukte lock: visuele plof, geen treffer, splash, hitte op doel of stun.
		_salvo_result(p, null)
		add_fx(at, 0.1 * s, 0.95 * s, 0.32, Color(1.0, 0.43, 0.15, 0.8))
		add_fx(at, 0.08 * s, 0.55 * s, 0.2, Color(1.0, 0.9, 0.45, 0.85))
		_spark(at, Color(1.0, 0.55, 0.2), 5)
		play_at("boom", at, 1.5, -10.0)
		return
	var hit_boss := target
	if is_instance_valid(target) and is_instance_valid(target.weak_of):
		hit_boss = target.weak_of
	var dmg := _missile_damage(p, hit_boss)
	# Bewaar de gedeelde salvoruimte ook voor de laatste raket (die het salvo wist).
	var previous_salvo := _active_missile_salvo
	_active_missile_salvo = missile_salvos.get(int(p.get("salvo", -1)), {})
	_salvo_result(p, hit_boss)
	explode(at, float(p.blast), dmg, 1.65, target)
	if specials.has("emp_salvo"):
		_emp_burst(at, maxf(float(p.blast) * 1.5, 4.0 * s))
	_active_missile_salvo = previous_salvo


## Het doel en de motor verhitten een raket; warmte verhoogt schade en snelheid.
## Veegtest voorkomt dat een snelle raket door zijn doel heen schiet.
func _update_player_missile(p: Dictionary, dt: float) -> bool:
	if bool(p.get("will_miss", false)):
		return _update_diverted_missile(p, dt)
	var seek := perks.has("heat_seekers")
	var tg := _boss_target(INF)
	if tg == null:
		var raw: Variant = p.target
		tg = raw as SwarmEnemy if _weapon_target_valid(raw) else _hot_target(p.p, 65.0 * s)
	p.target = tg
	var heat := minf(1.0, float(p.get("heat", 0.0)) + dt * 0.16)
	if tg != null:
		heat = maxf(heat, tg.weapon_heat)
	p.heat = heat
	p.col = Color(1.0, 0.32, 0.12).lerp(Color(1.0, 1.0, 0.65), heat)
	if tg != null:
		var aim := keep_above(tg.position + up_at(tg.position) * tg.radius * 0.4, 0.15 * s)
		var want := (aim - (p.p as Vector3)).normalized() * float(p.sp) * (1.0 + heat * 0.22) * (1.15 if seek else 1.0)
		p.v = (p.v as Vector3).lerp(want, 1.0 - exp(-dt * (15.0 if seek else 9.0)))
	var old: Vector3 = p.p
	var next := old + (p.v as Vector3) * dt
	var len := old.distance_to(next)
	var candidates := query((old + next) * 0.5, len * 0.5 + float(p.r))
	if tg != null and not (tg in candidates):
		candidates.append(tg)
	var direct: SwarmEnemy = null
	var end := next
	var closest := len + 0.001
	for e: SwarmEnemy in candidates:
		if not _weapon_target_valid(e):
			continue
		var center := e.position + up_at(e.position) * e.radius * 0.4
		var cp := Geometry3D.get_closest_point_to_segment(center, old, next)
		var fuse := float(p.r) + (0.25 * s if e == tg else 0.0)
		if seek and e == tg:
			fuse += 0.30 * s
		var dist := old.distance_to(cp)
		if cp.distance_to(center) <= e.radius + fuse and dist < closest:
			closest = dist
			direct = e
			end = cp
	var wh := world_block(old, end)
	if not wh.is_empty():
		var collider: Object = wh.collider
		var blocked: SwarmEnemy = null
		if is_instance_valid(collider) and collider.has_meta("sb_target"):
			var raw: Variant = collider.get_meta("sb_target")
			if is_instance_valid(raw) and raw is SwarmEnemy:
				blocked = raw
		_missile_impact(p, wh.position, blocked)
		return false
	if alt(end) <= 0.05 * s or webs.hit_segment(old, end, _missile_damage(p, tg) * _mult_dmg()) or loot.hit_segment(old, end, float(p.r)):
		_missile_impact(p, end)
		return false
	if direct != null:
		_missile_impact(p, end, direct)
		return false
	p.p = next
	_missile_trail(p, dt)
	if float(p.life) <= 0.0:
		_missile_impact(p, next)
		return false
	return true


## De 20%-misser volgt een punt ver naast het oorspronkelijke doel; hij kan niet opnieuw locken.
func _update_diverted_missile(p: Dictionary, dt: float) -> bool:
	var raw: Variant = p.target
	if _weapon_target_valid(raw):
		var target := raw as SwarmEnemy
		p.miss_point = keep_above(target.position + up_at(target.position) * target.radius * 0.4 + (p.miss_offset as Vector3), 0.15 * s)
	var aim: Vector3 = p.miss_point
	var old: Vector3 = p.p
	var heat := minf(1.0, float(p.get("heat", 0.0)) + dt * 0.16)
	p.heat = heat
	p.col = Color(1.0, 0.32, 0.12).lerp(Color(1.0, 1.0, 0.65), heat)
	var seek := perks.has("heat_seekers")
	var want := (aim - old).normalized() * float(p.sp) * (1.0 + heat * 0.22) * (1.15 if seek else 1.0)
	p.v = (p.v as Vector3).lerp(want, 1.0 - exp(-dt * 9.0))
	var next := old + (p.v as Vector3) * dt
	var wh := world_block(old, next)
	if not wh.is_empty():
		_missile_impact(p, wh.position)
		return false
	var cp := Geometry3D.get_closest_point_to_segment(aim, old, next)
	if cp.distance_to(aim) <= 0.65 * s or alt(next) <= 0.05 * s or float(p.life) <= 0.0:
		_missile_impact(p, cp if cp.distance_to(aim) <= 0.65 * s else next)
		return false
	p.p = next
	_missile_trail(p, dt)
	return true


func _missile_trail(p: Dictionary, dt: float) -> void:
	var next: Vector3 = p.p
	# Kort heet uitlaatspoor gevolgd door een wat langere donkere rookpluim.
	p.trail_t = float(p.get("trail_t", 0.0)) - dt
	if float(p.trail_t) <= 0.0 and debris.size() < 466:
		p.trail_t = 0.045
		var back := -(p.v as Vector3).normalized()
		var tail := next + back * 0.52 * s
		debris.append({p = tail, v = back * 3.2 * s, t = 0.20, life = 0.20, col = p.col, sz = 0.11 * s, g = 0.0})
		debris.append({p = tail + back * 0.16 * s, v = back * 1.2 * s + up_at(tail) * 0.3 * s, t = 0.55, life = 0.55, col = Color(0.42, 0.39, 0.38), sz = 0.16 * s, g = -0.3})

func explode(p: Vector3, r: float, dmg: float, boss_x := 1.0, direct: SwarmEnemy = null) -> void:
	# Een echte raket-treffer telt volledig; ook bij een grote baas of zwakke plek.
	var host: SwarmEnemy = null
	if is_instance_valid(direct) and direct.hp > 0.0:
		var weak_hit := is_instance_valid(direct.weak_of)
		host = direct.weak_of if weak_hit else direct
		if is_instance_valid(host) and host.hp > 0.0:
			var hit_dmg := dmg * _mult_dmg() * (boss_x if host.boss else 1.0) * (2.0 if weak_hit else 1.0)
			if not host.shielded:
				damage_direct(host, hit_dmg, p)
			else:
				damage(host, hit_dmg, p)
	for e: SwarmEnemy in enemies.duplicate():
		if not is_instance_valid(e) or e.hp <= 0.0 or (host != null and (e == host or e.weak_of == host)):
			continue
		var d := e.position.distance_to(p)
		if d < r + e.radius:
			# boss_x: wapens kunnen een aparte schadebonus op bazen hebben.
			damage(e, dmg * _mult_dmg() * (1.0 - 0.4 * clampf(d / r, 0.0, 1.0)) * (boss_x if (e.boss or e.weak_of != null) else 1.0), p)
	webs.blast(p, r, dmg * 2.0)
	loot.blast(p, r * 0.6)
	add_fx(p, 0.3 * s, r, 0.4, Color(1.0, 0.55, 0.15, 0.85))
	add_fx(p, 0.2 * s, r * 0.6, 0.25, Color(1.0, 0.95, 0.6, 1.0))
	for k in 10:
		debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.3, 1.5), rng.randf_range(-1, 1)) * 5.0 * s,
			t = 0.8, life = 0.8, col = Color(0.35, 0.28, 0.2), sz = 0.15 * s, g = 9.0})
	play_at("boom", p, rng.randf_range(0.85, 1.15))


func enemy_lob(from: Vector3, target: Vector3, t: float, dmg: float, r: float) -> void:
	var g := 9.0 * s
	var v := (target - from) / t - grav_dir(from) * 0.5 * g * t
	eproj.append({p = from, v = v, dmg = dmg, life = t * 2.0, r = r, col = Color(0.6, 1.0, 0.15), g = g})


func enemy_shot(from: Vector3, v: Vector3, dmg: float, r: float) -> void:
	eproj.append({p = from, v = v, dmg = dmg, life = 3.0, r = r, col = Color(1.0, 0.3, 0.6), g = 0.0})


func _update_eproj(dt: float) -> void:
	var keep: Array = []
	var dr := 0.22 * s
	for p: Dictionary in eproj:
		p.life -= dt
		if String(p.get("kind", "")) == "seed":
			var old_seed: Vector3 = p.p
			p.v = (p.v as Vector3) + grav_dir(p.p) * float(p.g) * dt
			p.p = old_seed + (p.v as Vector3) * dt
			var near := Geometry3D.get_closest_point_to_segment(dpos, old_seed, p.p).distance_to(dpos) < 1.2 * s
			if near or float(p.life) <= 0.0 or alt(p.p) <= 0.0 or not world_block(old_seed, p.p).is_empty():
				_rocket_burst(p.p, float(p.dmg), "catapult seed")
			else:
				keep.append(p)
			continue
		if String(p.get("kind", "")) == "rocket":
			if _update_rocket(p, dt):
				keep.append(p)
			continue
		p.v = (p.v as Vector3) + grav_dir(p.p) * float(p.g) * dt
		var old: Vector3 = p.p
		p.p = old + (p.v as Vector3) * dt
		var alive: bool = p.life > 0.0
		if alive and alt(p.p) <= 0.0:
			alive = false
			_spark(p.p, p.col, 4)
		if alive:
			var cp := Geometry3D.get_closest_point_to_segment(dpos, old, p.p)
			if cp.distance_to(dpos) < dr + float(p.r) and (not p.has("weight") or world_block(old,cp).is_empty()):
				alive = false
				var before := hp
				hurt(float(p.dmg), String(p.get("what", "acid" if float(p.g) > 0.0 else ("laser" if String(p.get("kind", "")) == "bolt" else "stinger"))), p.v)
				if p.has("weight") and hp < before:
					_apply_siege_weight(float(p.weight),float(p.weight_time))
				_spark(p.p, p.col, 6)
		if alive:
			var wh := world_block(old, p.p)
			if not wh.is_empty():
				alive = false
				_spark(wh.position, p.col, 3)
		if alive:
			keep.append(p)
	eproj = keep


## Krekelraket: stuurt een beetje bij naar de drone, rookspoor, en ontploft in de lucht.
func _update_rocket(p: Dictionary, dt: float) -> bool:
	var to := dpos - (p.p as Vector3)
	var want := to.normalized() * 15.0 * s
	p.v = (p.v as Vector3).lerp(want, 1.0 - exp(-dt * 1.3))
	var old: Vector3 = p.p
	p.p = old + (p.v as Vector3) * dt
	if rng.randf() < 0.7:
		debris.append({p = old, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * 0.6 * s,
			t = 0.5, life = 0.5, col = Color(0.75, 0.72, 0.7) if rng.randf() < 0.7 else Color(1.0, 0.6, 0.2), sz = 0.07 * s, g = -1.0})
	# Blinkt: zo zie je hem aankomen
	p.col = Color(1.0, 0.55, 0.15) if fmod(float(p.life), 0.2) < 0.1 else Color(1.0, 0.95, 0.5)
	var near := Geometry3D.get_closest_point_to_segment(dpos, old, p.p).distance_to(dpos) < 2.2 * s
	if near or float(p.life) <= 0.0 or alt(p.p) <= 0.0 or not world_block(old, p.p).is_empty():
		_rocket_burst(p.p, float(p.dmg), String(p.get("what", "cricket rocket")))
		return false
	return true


# ================================================================== schade

## Kans op een kritieke treffer (0..1) en de vermenigvuldiger. Upgrade "Kritiek" verhoogt
## allebei; tijdens een trick boost is de kans extra groot.
func crit_chance() -> float:
	return 0.08 + 0.07 * int(passives.get("crit", 0)) + (0.15 if trick_boost > 0.0 else 0.0)


func crit_mult() -> float:
	return 2.0 + 0.35 * int(passives.get("crit", 0))


func damage(e: SwarmEnemy, amount: float, from: Vector3) -> void:
	if not is_instance_valid(e) or e.hp <= 0.0:
		return
	if e.weak_of != null or e.weak != null:
		# Zwakke plek: samen telt een treffer ×2. Raakt één wapen in hetzelfde frame zowel het lijf
		# als de neus (een explosie bv.), dan telt het niet dubbel op.
		var fr := Engine.get_process_frames()
		var src := dmg_src
		if e.weak_of != null:
			var host := e.weak_of
			if not is_instance_valid(host) or host.hp <= 0.0:
				return
			if int(_weak_frame.get(src, -1)) == fr:
				return
			_weak_frame[src] = fr
			e.flash = 0.1
			weak_hits += 1
			add_fx(e.position + Vector3(0, e.radius * 0.5, 0), 0.05 * s, e.radius * 2.5, 0.18, Color(1.0, 0.3, 0.75, 0.9))
			var extra := 1.0 if int(_host_frame.get(src, -1)) == fr else 2.0
			_host_frame[src] = fr
			damage_direct(host, amount * extra, from)
			return
		if int(_host_frame.get(src, -1)) == fr:
			if int(_weak_frame.get(src, -1)) == fr:
				return
		_host_frame[src] = fr
	damage_direct(e, amount, from)


## Leaf shields block a line from the damage source to infantry behind them.
func _shield_wall_factor(e: SwarmEnemy, from: Vector3, src: String) -> float:
	if e.boss or e.air or e.anchored or e.kind == "shield_ant":
		return 1.0
	var origin := dpos if src in ["blaster", "smart", "beam"] else from
	var target := e.position + Vector3.UP * 0.35 * s
	if origin.distance_to(target) < 0.1 * s:
		return 1.0
	for guard: SwarmEnemy in _shield_guards:
		if not is_instance_valid(guard) or guard.is_queued_for_deletion() or guard.hp <= 0.0 or guard.stun_t > 0.0 or guard.position.distance_to(e.position) > 5.5 * s:
			continue
		var center := guard.position + Vector3.UP * 0.60 * guard.size * s
		var cp := Geometry3D.get_closest_point_to_segment(center, origin, target)
		if cp.distance_to(center) < 0.85 * s and origin.distance_to(center) < origin.distance_to(target):
			return 0.25
	return 1.0


func damage_direct(e: SwarmEnemy, amount: float, from: Vector3, dot := false) -> void:
	if not is_instance_valid(e) or e.hp <= 0.0:
		return
	if not e.visible or e.entry_t > 0.0 or e.emergence_t > 0.0:
		return  # ingegraven / baas komt nog binnen
	if e._shield_t > 0.0 or e.stage_lock or (e.kind == "queen_larva" and (e.shielded or e.queen_rage_t > 0.0)):
		# Baas met schild: kaatst af
		if rng.randf() < 0.3:
			add_fx(e.position + up_at(e.position) * e.radius * 0.6, 0.1 * s, e.radius * 1.3, 0.15, Color(0.4, 0.8, 1.0, 0.6))
		return
	if not dot and insect_army_enabled():
		amount *= _shield_wall_factor(e, from, dmg_src)
	var crit := not dot and rng.randf() < crit_chance()
	if crit:
		amount *= crit_mult()
	# Health gates apply to every damage source, crits, splash and DoT included.
	if e == boss and e.kind == "queen_larva":
		var gate := 0.75 if e.queen_phase == 0 else (0.50 if e.queen_phase == 2 else 0.0)
		if gate > 0.0:
			amount = minf(amount, maxf(0.0, e.hp - e.max_hp * gate))
			if amount <= 0.0:
				return
	# Fase-baas: leven stopt bij de volgende fasegrens tot die fase begonnen is
	if e == boss and not e.stage_cfg.is_empty() and e.stage < (e.stage_cfg.phases as Array).size():
		var sg := float((e.stage_cfg.phases as Array)[e.stage].at)
		amount = minf(amount, maxf(0.0, e.hp - e.max_hp * sg))
		if amount <= 0.0:
			return
	# Begrens daadwerkelijke boss-schade van alle treffers en splash in hetzelfde salvo,
	# inclusief hitte, crits, power en zwakke plekken.
	if e.boss and dmg_src == "missiles" and not _active_missile_salvo.is_empty():
		var budget: Dictionary = _active_missile_salvo.boss_damage
		var eid := e.get_instance_id()
		var used := float(budget.get(eid, 0.0))
		amount = minf(amount, maxf(0.0, e.max_hp * MISSILE_BOSS_SALVO_CAP - used))
		if amount <= 0.0:
			return
		budget[eid] = used + minf(amount, e.hp)
	e.on_hit()
	if crit:
		crits += 1
		var hp0 := e.position + up_at(e.position) * e.radius * 0.6
		add_fx(hp0, 0.05 * s, (0.6 + e.radius * 0.6), 0.16, Color(1.0, 0.85, 0.3, 0.8))
		for k in 5:
			debris.append({p = hp0, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 5.0 * s,
				t = 0.35, life = 0.35, col = Color(1.0, 0.9, 0.4), sz = 0.06 * s, g = 0.0})
		play_at("hit", e.position, rng.randf_range(1.5, 1.8), -1.0)
	_add_num(e, amount, crit)
	var dsrc := dmg_src if dmg_src != "" else "other"
	var actual := minf(amount, e.hp)
	dmg_by[dsrc] = float(dmg_by.get(dsrc, 0.0)) + actual
	e.hp -= amount
	if e == boss and e.kind == "queen_larva":
		if e.queen_phase == 0 and e.hp <= e.max_hp * 0.75 + 0.0001:
			e.hp = e.max_hp * 0.75
			e.queen_phase = 1
			e.queen_shield(true)
		elif e.queen_phase == 2 and e.hp <= e.max_hp * 0.50 + 0.0001:
			e.hp = e.max_hp * 0.50
			e.queen_enrage(self)
	if dsrc in ["beam", "missiles"] and actual > 0.0:
		e.weapon_heat = clampf(e.weapon_heat + actual / 45.0, 0.0, 1.0)
	if not dot and specials.has("solar_flare") and dsrc in ["blaster", "smart"] and actual > 0.0 and e.hp > 0.0:
		_ignite(e, actual * 0.5)
	if not dot and dsrc == "beam" and actual > 0.0 and e.hp > 0.0:
		var burn_ratio := float(SwarmUpgrades.stats("beam", clampi(int(weapons.get("beam", 1)), 1, 5)).burn)
		if perks.has("burning_beam"):
			burn_ratio += 0.5
		if burn_ratio > 0.0:
			_ignite(e, actual * burn_ratio)
	if not dot:
		e.flash = 0.07
		if e.hp > 0.0:
			_bug_blood(e, false)
	if not dot and not e.boss and not e.kind in SIEGE_CONSTRUCTIONS and not e.kind in ["sniper_spider", "trap_spider", "castle_turret", "larva_generator"]:
		var push := (e.position - from)
		if not e.air:
			var u := up_at(e.position)
			push -= u * push.dot(u)
		e.position += push.normalized() * 0.08 * s
	if e.hp <= 0.0:
		_kill(e)
	elif not dot and rng.randf() < 0.3:
		play_at("hit", e.position, rng.randf_range(0.8, 1.3), -6.0)


func _kill(e: SwarmEnemy) -> void:
	enemies.erase(e)
	_shield_guards.erase(e)
	if e.weak != null and is_instance_valid(e.weak):
		enemies.erase(e.weak)
		e.weak.queue_free()
		e.weak = null
	kills += 1
	var src := dmg_src if dmg_src != "" else "other"
	kills_by[src] = int(kills_by.get(src, 0)) + 1
	burns.erase(e.get_instance_id())
	if not e.objective:
		_charge_overcharge(src, e.position + up_at(e.position) * e.radius * 0.5)
	if e == boss:
		bosses_killed += 1
	combo.add_bonus(e.points)
	var n := mini(e.xp, 6) if not e.boss else 14
	var per := maxi(1, e.xp / n)
	for k in n:
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * (0.3 if not e.boss else 2.0) * s
		var op := e.position + Vector3(0, e.radius * 0.6, 0) + off
		orbs.append({p = op, v = off * 2.0, val = per, t = rng.randf() * 6.0})
	_bug_blood(e, true)
	var col := Color(0.4, 1.0, 0.5) if not e.kind in SIEGE_CONSTRUCTIONS and not e.kind in ["fighter", "ace", "bomber", "cruiser", "carrier", "turret", "larva_generator"] else Color(0.85, 0.48, 0.20)
	for k in (8 if not e.boss else 40):
		debris.append({p = e.position + Vector3(0, e.radius * 0.5, 0), v = Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.6), rng.randf_range(-1, 1)) * (3.0 if not e.boss else 9.0) * s,
			t = 1.0, life = 1.0, col = col if k % 2 == 0 else Color(0.25, 0.12, 0.1), sz = (0.08 if not e.boss else 0.12) * e.size * s, g = 9.0})
	add_fx(e.position + Vector3(0, e.radius * 0.5, 0), 0.1 * s, e.radius * 1.8, 0.3, Color(0.5, 1.0, 0.4, 0.7))
	play_at("boom", e.position, rng.randf_range(1.6, 2.2) if not e.boss else 0.6, -8.0 if not e.boss else 4.0)
	if e is SwarmHive:
		_hive_dead(e as SwarmHive)
	if e == boss:
		if "split" in e.traits:
			_boss_split(e)
		_boss_dead(e)
	if e.kind == "larva_generator" and is_instance_valid(boss) and boss.kind == "queen_larva":
		_update_queen_generators()
	e.queue_free()


## Splitsende baas: drie kleine (geen baas meer) met een stuk van zijn leven.
func _boss_split(e: SwarmEnemy) -> void:
	for i in 3:
		var a := i * TAU / 3.0
		var m := spawn_enemy(e.kind, e.position + Vector3(cos(a), 0, sin(a)) * e.radius * 1.5)
		m.size = e.size * 0.45
		m.radius = e.radius * 0.45
		m.boss = false
		m.hp = e.max_hp * 0.12
		m.max_hp = m.hp
		m.speed = e.speed * 1.3
		m.title = "SPLINTER"
		if e._tint_mat != null:
			m._tint(e._tint_mat.albedo_color)
	hud.add_feed("It split apart!")


# ================================================================== waarschuwingen en baas-aanvallen

func _tell_mat(col: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(col, a)
	return m


## Rode (of gekleurde) cirkel op de grond die in `life` seconden volloopt; dan gaat cb af.
## follow: de cirkel loopt mee met dat beest (bv. een baas die gaat ontploffen).
func warn_circle(p: Vector3, r: float, life: float, col: Color, cb: Callable = Callable(), follow: Node3D = null) -> void:
	var root := Node3D.new()
	level.get_parent().add_child(root)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 40
	disc.mesh = cm
	disc.material_override = _tell_mat(col, 0.12)
	root.add_child(disc)
	var fill := MeshInstance3D.new()
	fill.mesh = cm
	fill.material_override = _tell_mat(col, 0.3)
	fill.position.y = 0.01
	root.add_child(fill)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 40
	ring.mesh = tm
	ring.material_override = _tell_mat(col, 0.9)
	root.add_child(ring)
	root.scale = Vector3(r, r, r)
	var gp := ground_point(p) if follow == null or not (follow is SwarmEnemy and (follow as SwarmEnemy).air) else p
	root.global_position = gp + up_at(gp) * 0.06 * s
	tells.append({node = root, fill = fill, ring = ring, t = 0.0, life = life, cb = cb, src = _cb_owner(cb), follow = follow, line = false})


## Van wie is deze aanval? Een zwakke verwijzing, zodat we later kunnen zien of dat beest nog bestaat.
func _cb_owner(cb: Callable) -> Variant:
	if cb.is_null():
		return null
	var o := cb.get_object()
	if o == null or o == self:
		return null
	return weakref(o)


## Streep (baan van een dash of bliksem) die volloopt van a naar b; dan gaat cb af.
func warn_line(a: Vector3, b: Vector3, w: float, life: float, col: Color, cb: Callable = Callable(), tag := "") -> void:
	var root := Node3D.new()
	level.get_parent().add_child(root)
	var L := maxf(a.distance_to(b), 0.01)
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.02, 1)
	var back := MeshInstance3D.new()
	back.mesh = bm
	back.material_override = _tell_mat(col, 0.14)
	back.scale = Vector3(w, 1, L)
	back.position = Vector3(0, 0, -L * 0.5)
	root.add_child(back)
	var fill := MeshInstance3D.new()
	fill.mesh = bm
	fill.material_override = _tell_mat(col, 0.45)
	root.add_child(fill)
	for side: float in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		edge.mesh = bm
		edge.material_override = _tell_mat(col, 0.9)
		edge.scale = Vector3(w * 0.06, 1, L)
		edge.position = Vector3(side * w * 0.5, 0.005, -L * 0.5)
		root.add_child(edge)
	var fwd := (b - a).normalized()
	var upv := up_at(a)
	if absf(fwd.dot(upv)) > 0.95:
		upv = Vector3.FORWARD
	root.global_transform = Transform3D(Basis.looking_at(fwd, upv), a)
	tells.append({node = root, fill = fill, t = 0.0, life = life, cb = cb, src = _cb_owner(cb), follow = null, line = true, L = L, w = w, tag = tag, a = a, b = b})


func _siege_tell_alive(w: Dictionary) -> bool:
	var src: Variant = w.get("src")
	if not src is WeakRef:
		return false
	var source: Variant = (src as WeakRef).get_ref()
	return is_instance_valid(source) and source is SwarmEnemy and source.hp > 0.0 and not source.is_queued_for_deletion() and source.state == 1


## HUD and actual laser share the same telegraph, not two independent clocks.
func siege_lock_warning() -> Dictionary:
	var best := {}
	var shortest := INF
	for w: Dictionary in tells:
		if String(w.get("tag", "")) != "siege_laser" or not _siege_tell_alive(w):
			continue
		var remaining := maxf(0.0, float(w.life) - float(w.t))
		if remaining >= shortest:
			continue
		shortest = remaining
		var a: Vector3 = w.a
		var b: Vector3 = w.b
		var danger := Geometry3D.get_closest_point_to_segment(dpos, a, b).distance_to(dpos) <= float(w.w) * 0.5
		best = {remaining = remaining, charge = clampf(float(w.t) / maxf(float(w.life), 0.001), 0.0, 1.0), danger = danger, origin = a}
	return best


func _update_tells(dt: float) -> void:
	var keep: Array = []
	for w: Dictionary in tells:
		# A destroyed siege cannon cannot leave a phantom lock or beam warning.
		if String(w.get("tag", "")) == "siege_laser" and not _siege_tell_alive(w):
			if is_instance_valid(w.node):
				w.node.queue_free()
			continue
		w.t = float(w.t) + dt
		var k := clampf(float(w.t) / float(w.life), 0.0, 1.0)
		var node := w.node as Node3D
		var f: Variant = w.follow
		if f != null:
			if is_instance_valid(f):
				var fp := (f as Node3D).global_position
				node.global_position = fp + up_at(fp) * 0.06 * s if (f as SwarmEnemy).air else ground_point(fp) + up_at(fp) * 0.06 * s
		if bool(w.line):
			var L := float(w.L)
			(w.fill as Node3D).scale = Vector3(float(w.w), 1, maxf(L * k, 0.01))
			(w.fill as Node3D).position = Vector3(0, 0.003, -L * k * 0.5)
		else:
			(w.fill as Node3D).scale = Vector3(k, 1, k)
			var pulse := 1.0 + 0.04 * sin(float(w.t) * 25.0) * k
			(w.ring as Node3D).scale = Vector3(pulse, 1, pulse)
		if k >= 1.0:
			node.queue_free()
			var cb: Callable = w.cb
			# Is het beest dat deze aanval deed intussen dood en opgeruimd? Dan niet meer afvuren
			# (anders gebruikt de aanval een monster dat niet meer bestaat en crasht het spel).
			var src: Variant = w.src
			var alive := src == null or (src as WeakRef).get_ref() != null
			if alive and cb.is_valid():
				cb.call()
			continue
		keep.append(w)
	tells = keep


## Ontploffing van een baas (pulse, mijn): raakt de drone als hij binnen de straal is.
func boss_blast(p: Vector3, r: float, dmg: float) -> void:
	add_fx(p, 0.3 * s, r, 0.5, Color(1.0, 0.45, 0.15, 0.8))
	add_fx(p, 0.2 * s, r * 0.6, 0.3, Color(1.0, 0.9, 0.6, 0.9))
	for k in 24:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)).normalized()
		debris.append({p = p, v = d * r * rng.randf_range(1.0, 2.0), t = 0.6, life = 0.6, col = Color(1.0, 0.6, 0.2) if k % 2 == 0 else Color(0.3, 0.2, 0.15), sz = 0.15 * s, g = 4.0})
	play_at("boom", p, 0.7, 2.0)
	add_shake(0.4)
	if dpos.distance_to(p) < r:
		hurt(dmg, "explosion", dpos - p)


## Ring kogels in alle richtingen (nova).
func boss_nova(e: SwarmEnemy) -> void:
	var c := e.position + up_at(e.position) * e.radius
	var n := 16
	var tilt := clampf((dpos.y - c.y) / maxf(dpos.distance_to(c), 0.1), -0.5, 0.5)
	for i in n:
		var a := i * TAU / n + e.anim
		var d := Vector3(cos(a), tilt, sin(a)).normalized()
		enemy_shot(c, d * 11.0 * s, e.dmg * 0.45, 0.22 * s)
	play_at("launch", c, 1.3)


## Bliksemstraal langs de aangekondigde streep.
func boss_zap(a: Vector3, b: Vector3, dmg: float) -> void:
	bolts.append({pts = PackedVector3Array([a, b]), t = 0.35, t0 = 0.35, w = 0.12, jit = 0.35, col = Color(0.5, 0.85, 1.0)})
	play_at("zap", a, 0.6, 2.0)
	var ab := b - a
	var k := clampf((dpos - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	if dpos.distance_to(a + ab * k) < 1.3 * s:
		hurt(dmg, "lightning", dpos - (a + ab * k))


## Een steen valt uit de lucht.
func boss_meteor(p: Vector3, r: float, dmg: float) -> void:
	var top := p + up_at(p) * 14.0 * s
	debris.append({p = top, v = -up_at(p) * 30.0 * s, t = 0.45, life = 0.45, col = Color(0.5, 0.35, 0.25), sz = 0.8 * s, g = 0.0})
	boss_blast(p, r, dmg)


## Zuurplas: blijft een tijdje liggen; vlieg je er laag overheen, dan krijg je zuur (schade per seconde).
func add_pool(p: Vector3, r: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.03
	mi.mesh = cm
	mi.material_override = _tell_mat(Color(0.4, 1.0, 0.15), 0.45)
	level.get_parent().add_child(mi)
	mi.global_position = ground_point(p) + up_at(p) * 0.04 * s
	mi.scale = Vector3(r, 1, r)
	pools.append({p = ground_point(p), r = r, t = life, life = life, node = mi, bub = randf_range(0.6, 1.4)})
	play_at("hit", p, 0.5, -4.0)


func _update_pools(dt: float) -> void:
	var keep: Array = []
	for pl: Dictionary in pools:
		pl.t = float(pl.t) - dt
		var node := pl.node as MeshInstance3D
		if float(pl.t) <= 0.0:
			node.queue_free()
			continue
		var k := clampf(float(pl.t) / 1.0, 0.0, 1.0)
		var r := float(pl.r) * (1.0 + 0.05 * sin(time * 6.0 + float(pl.life)))
		node.scale = Vector3(r, 1, r) * Vector3(k, 1, k).max(Vector3(0.05, 1, 0.05))
		if rng.randf() < dt * 6.0:
			var bp: Vector3 = pl.p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * float(pl.r) * 0.7
			add_fx(bp, 0.05 * s, 0.35 * s, 0.4, Color(0.5, 1.0, 0.2, 0.7))
		# Langzaam blaast de plas een bel op die omhoog drijft
		pl.bub = float(pl.bub) - dt
		if float(pl.bub) <= 0.0 and float(pl.t) > 1.5 and acid_bubbles.size() < 24:
			pl.bub = rng.randf_range(1.6, 2.6)
			var bp: Vector3 = pl.p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * float(pl.r) * 0.5
			_spawn_bubble(bp)
		var flat := (dpos - (pl.p as Vector3))
		flat -= up_at(dpos) * flat.dot(up_at(dpos))
		if flat.length() < float(pl.r) and alt(dpos) < 2.5 * s:
			if acid_t <= 0.0:
				hud.add_feed("Acid! It burns")
			acid_t = 2.0
		keep.append(pl)
	pools = keep
	_update_bubbles(dt)
	# Zuur op je drone: kleine schade per seconde, ook als je net geraakt bent
	if acid_t > 0.0 and not over:
		acid_t -= dt
		_acid_tick -= dt
		if _acid_tick <= 0.0:
			_acid_tick = 0.5
			if shield_t <= 0.0:
				hp -= 2.0
				dmg_taken += 2.0
				hurt_flash = maxf(hurt_flash, 0.12)
				if hp <= 0.0:
					hp = 0.0
					_game_over()


func _boss_dead(e: SwarmEnemy) -> void:
	if e.kind == "queen_larva":
		_collapse_castle()
	if not e.stage_cfg.is_empty():
		_stage_clear()
	boss = null
	add_fx(e.position, 1.0 * s, 14.0 * s, 0.8, Color(1.0, 0.8, 0.3, 0.8))
	Sound.play("boom_big")
	combo.add_bonus(1000 * wave)
	hp = minf(max_hp, hp + (55.0 if insect_army_enabled() and diff == 0 else 35.0))
	loot.spawn_chest(e.position, true)
	hud.show_message("%s DEFEATED!  WAVE %d" % [e.display_name(), wave + 1], Color(0.5, 1.0, 0.5), 3.0)
	Sound.play("fanfare")
	wave += 1
	wave_time = 0.0
	boss_spawned = false
	army_assault = 0
	_army_t = (8.0 if diff == 0 else 5.0) if insect_army_enabled() else 3.0


## Ijsbeet (frost mite): korter en lichter dan bevriezen, zelfde ijs op het scherm.
func chill(t: float) -> void:
	if over:
		return
	if frozen <= 0.0:
		hud.add_feed("Frost bite! Your drone slows down")
	frozen = maxf(frozen, t)


func freeze(t: float, from: Vector3) -> void:
	if over:
		return
	var fresh := frozen <= 0.0
	frozen = maxf(frozen, t)
	hurt(4.0, "ijsbol", (dpos - from).normalized())
	add_shake(0.35)
	if fresh:
		hud.show_message("FROZEN!", Color(0.6, 0.95, 1.0), 1.2)
		Sound.play("hit", 0.5, -2.0)


func hurt(amount: float, what: String, from_dir: Vector3 = Vector3.ZERO) -> void:
	if inv > 0.0 or over:
		return
	if insect_army_enabled() and diff == 0:
		amount *= 0.72
	# Het kleine kill-schild is reactief en heeft voorrang op gewone schilden.
	if overcharge_pool > 0.0:
		var took := minf(overcharge_pool, amount)
		overcharge_pool -= took
		amount -= took
		_pulse_ring(1.15 * s, 0.18, Color(0.72, 0.35, 1.0, 0.65))
		if overcharge_pool <= 0.0:
			_discharge_overcharge()
		if amount <= 0.0:
			inv = 0.15
			return
	if shield_t > 0.0 and shield_pool > 0.0:
		# Het schild vangt schade op tot zijn 25 punten op zijn
		var took := minf(shield_pool, amount)
		shield_pool -= took
		amount -= took
		add_fx(dpos, 0.3 * s, 1.2 * s, 0.2, Color(0.4, 0.85, 1.0, 0.9))
		Sound.play("hit", 1.8, -6.0)
		if shield_pool <= 0.0:
			shield_t = 0.0
			_shield_hits = 0
			hud.add_feed("Shield broken")
		if amount <= 0.0:
			inv = 0.15
			return
	if oshield > 0.0:
		# Nanoshield vangt resterende schade op
		var took := minf(oshield, amount)
		oshield -= took
		amount -= took
		add_fx(dpos, 0.3 * s, 1.0 * s, 0.2, Color(0.4, 1.0, 0.8, 0.8))
		if amount <= 0.0:
			inv = 0.3
			Sound.play("hit", 1.6, -8.0)
			return
	hp -= amount
	dmg_taken += amount
	inv = 0.55
	hurt_flash = 0.35
	Sound.play("hurt", rng.randf_range(0.9, 1.1), -4.0)
	if from_dir.length() > 0.01:
		drone.apply_central_impulse(from_dir.normalized() * drone.mass * 1.2 * s)
	hud.add_feed("Hit: %s (-%d)" % [what, int(amount)])
	if hp <= 0.0:
		hp = 0.0
		_game_over()


## Swallowed during the actual charge: bypass temporary invulnerability and every shield.
func queen_devour() -> void:
	if over:
		return
	dmg_taken += hp
	hp = 0.0
	overcharge_pool = 0.0
	shield_pool = 0.0
	shield_t = 0.0
	oshield = 0.0
	inv = 0.0
	_game_over()


func _contacts() -> void:
	var dr := 0.2 * s
	for e: SwarmEnemy in query(dpos, 3.5 * s):
		if e.hp <= 0.0 or e.objective or e.kind in SIEGE_CONSTRUCTIONS or e.kind in ["sniper_spider", "trap_spider", "castle_turret", "larva_generator"]:
			continue
		var c := e.position + Vector3(0, e.radius * 0.6, 0)
		var d := c.distance_to(dpos)
		if d < e.radius + dr:
			var push := (dpos - c).normalized()
			hurt(e.dmg, e.display_name().to_lower(), push)
			if e.kind == "mite":
				chill(1.6)
			if not e.boss:
				e.vel = -push * e.speed
				e.position -= push * 0.4 * s
				if e.kind in ["wasp", "elite_wasp"] and e.state == 2:
					e.state = 3
					e.timer = 1.0


func shockwave(p: Vector3, r: float, dmg: float) -> void:
	add_fx(p + Vector3(0, 0.2 * s, 0), 0.5 * s, r, 0.5, Color(1.0, 0.45, 0.2, 0.6))
	play_at("boom", p, 0.7)
	if dpos.distance_to(p) < r and alt(dpos) < 3.0 * s:
		hurt(dmg, "shockwave", dpos - p)


func _on_crash(_impact: float) -> void:
	momentum_charge = 0.0
	momentum_flash_t = 0.0
	if started and not over:
		hurt(8.0, "crash")


func _on_trick(n: String, _p: int) -> void:
	if not started or over or n.begins_with("Gap") or (insect_army_enabled() and n == "Trippy Spin"):
		return
	trick_boost = 2.5
	tricks_done += 1
	# Tricks leveren hier geen XP of punten op: ze laden alleen je trick-abilities
	ui.boost_flash()
	if (n == "Barrel Roll" or n == "Roll") and vacuum_cd <= 0.0:
		vacuum_cd = vacuum_cd_max()
		_vacuum()
	_ability_trick(n)


## Barrel roll: alle energie op de map komt naar je toe vliegen.
func _vacuum() -> void:
	vacuum_t = VACUUM_TIME
	# In de tuin is XP-schild nu een gekozen Roll Shield-talent, niet meer gratis.
	# Ruimte en Starbreaker houden de bestaande mechaniek.
	if not insect_army_enabled():
		_roll_xp_t = VACUUM_TIME + 1.5
	if not orbs.is_empty():
		hud.show_message("VACUUM! %d energy" % orbs.size(), Color(0.4, 1.0, 0.85), 1.2)
	add_fx(dpos, 0.2 * s, 3.0 * s, 0.4, Color(0.3, 1.0, 0.85, 0.6))
	_play2d("pickup", 0.6, -4.0)


# ================================================================== trick-abilities

## Een trick gedaan: hoort er een ability bij? Flips moeten "strak" zijn: precies één flip
## en dan rechtdoor vliegen. Een tweede flip of een roll erachteraan maakt hem ongeldig.
func _ability_trick(n: String) -> void:
	# Alleen draai-tricks maken een "strakke" flip ongeldig (een Dive of Wall Ride erna mag)
	const SPINS := ["Front Flip", "Back Flip", "Power Loop", "Roll", "Barrel Roll", "Corkscrew", "Split-S",
		"Reverse Split-S", "Matty Flip", "Juicy Flick", "Trippy Spin", "360 Yaw"]
	if not _ab_pending.is_empty() and n in SPINS:
		var pa: Dictionary = SwarmUpgrades.ABILITIES[_ab_pending.id]
		hud.add_feed("Too many tricks: no %s" % pa.name)
		_ab_pending = {}
		return
	for id: String in abilities:
		if id == "afterimage" or not SwarmUpgrades.ability_available(id, insect_army_enabled()):
			continue
		var a: Dictionary = SwarmUpgrades.ABILITIES[id]
		if String(a.trick) != n and not (id == "roll_shield" and n == "Roll"):
			continue
		if float(ab_cd.get(id, 0.0)) > 0.0:
			hud.add_feed("%s recharging (%d s)" % [a.name, int(ceil(float(ab_cd[id])))])
			return
		if bool(a.clean):
			_ab_pending = {id = id, t = 0.0, calm = 0.0}
		else:
			_fire_ability(id)
		return


func _update_abilities(dt: float) -> void:
	for id in ab_cd.keys():
		ab_cd[id] = maxf(0.0, float(ab_cd[id]) - dt)
	# Wachten op "strak doorvliegen": weinig draaien gedurende 0,3 s, binnen 1,3 s na de trick
	if not _ab_pending.is_empty():
		_ab_pending.t = float(_ab_pending.t) + dt
		if drone.angular_velocity.length() < 2.6:
			_ab_pending.calm = float(_ab_pending.calm) + dt
		else:
			_ab_pending.calm = 0.0
		if float(_ab_pending.calm) >= 0.3:
			var id: String = _ab_pending.id
			_ab_pending = {}
			_fire_ability(id)
		elif float(_ab_pending.t) > 1.3:
			hud.add_feed("Not clean: fly straight after the trick")
			_ab_pending = {}
	# Schild
	if shield_t > 0.0:
		if _shield_hits == 0:
			shield_t -= dt
		# Geen bol meer om de camera (die kleurde het hele beeld): de HUD tekent blauwe hoeken
		if _shield_mesh != null:
			_shield_mesh.visible = false
		if shield_t <= 0.0:
			hud.add_feed("Shield down")
	elif _shield_mesh != null:
		# Overcharge kleurt niet meer het hele beeld: de HUD toont een blauwe rand en een balk
		_shield_mesh.visible = false
	# Oude Spin Storm-state kan in insecten-Survival nooit actief worden.
	if insect_army_enabled():
		storm_t = 0.0
	# Bliksemstorm: om de zoveel tijd een kettingbliksem in een willekeurige richting
	if storm_t > 0.0:
		storm_t -= dt
		_storm_tick -= dt
		var st := SwarmUpgrades.ability_stats("spin_storm", int(abilities.get("spin_storm", 1)))
		if _storm_tick <= 0.0:
			_storm_tick = float(st.every)
			_storm_bolt(st)
	_update_punch(dt)
	# Snelheidsboost (throttle punch): duwt je vooruit en je ramt vijanden kapot
	if boost_t > 0.0:
		boost_t -= dt
		var fwd := drone.linear_velocity
		if fwd.length() < 1.0 * s:
			fwd = _boost_dir
		fwd = fwd.normalized()
		var want := maxf(14.0 * s, _boost_speed)
		var along := drone.linear_velocity.dot(fwd)
		if along < want:
			drone.linear_velocity += fwd * minf(want - along, want * 4.0 * dt)
		for e: SwarmEnemy in query(dpos, 1.6 * s):
			if e.hp > 0.0 and not e.objective and e.position.distance_to(dpos) < e.radius + 0.8 * s and e.punch_hit_until <= time:
				e.punch_hit_until = time + 0.3
				dmg_src = "punch"
				damage(e, PUNCH_DMG * _mult_dmg(), dpos)
		for k in 3:
			debris.append({p = dpos - fwd * 0.3 * s, v = -fwd * rng.randf_range(3.0, 6.0) * s + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * s,
				t = 0.35, life = 0.35, col = Color(0.4, 1.0, 0.6) if k % 2 == 0 else Color(1, 1, 1), sz = 0.1 * s, g = 0.0})
		inv = maxf(inv, 0.1)


## Throttle punch herkennen: hard gas (>80%), loslaten (<25%) en meteen weer hard gas.
## Ruim gemeten: het loslaten en het weer vol geven mogen elk 0,6 s duren, en de stick mag
## daarbij rustig door het midden zakken.
const PUNCH_HI := 0.8
const PUNCH_LO := 0.25
const PUNCH_WINDOW := 0.6
var _punch_hi_t := 99.0   # hoe lang geleden het gas voor het laatst hoog was


func _update_punch(dt: float) -> void:
	var max_ch := 2 if double_dash else 1
	if punch_charges < max_ch:
		if punch_cd <= 0.0:
			punch_cd = PUNCH_CD
		punch_cd -= dt
		if punch_cd <= 0.0:
			punch_charges += 1
			punch_cd = PUNCH_CD if punch_charges < max_ch else 0.0
	else:
		punch_cd = 0.0
	var thr := float(drone.sticks.get("throttle", 0.0))
	_punch_t += dt
	match _punch_state:
		0:
			# Wacht op hard gas
			if thr > PUNCH_HI:
				_punch_state = 1
				_punch_hi_t = 0.0
		1:
			# Hard gas gehad: zakt hij snel genoeg naar "los"?
			if thr > PUNCH_HI:
				_punch_hi_t = 0.0
			else:
				_punch_hi_t += dt
				if thr < PUNCH_LO and _punch_hi_t < PUNCH_WINDOW:
					_punch_state = 2
					_punch_t = 0.0
				elif _punch_hi_t >= PUNCH_WINDOW:
					_punch_state = 0
		2:
			# Los: binnen de tijd weer hard gas = boost
			if thr > PUNCH_HI:
				_punch_state = 1
				_punch_hi_t = 0.0
				if punch_charges > 0:
					_throttle_punch()
			elif _punch_t > PUNCH_WINDOW and thr > PUNCH_LO:
				_punch_state = 0
			elif _punch_t > PUNCH_WINDOW * 2.5:
				_punch_state = 0


var _boost_speed := 0.0


func _throttle_punch() -> void:
	punch_charges -= 1
	if punch_cd <= 0.0:
		punch_cd = PUNCH_CD
	punches += 1
	boost_t = PUNCH_TIME
	_boost_dir = cam_fwd
	if insect_army_enabled() and abilities.has("afterimage"):
		_spawn_afterimage()
		abilities_fired += 1
	# I-frames: heel even onkwetsbaar
	inv = maxf(inv, 0.35)
	if stuck > 0.0 and perks.has("web_dash"):
		stuck = 0.0
		hud.show_message("BROKE FREE!", Color(0.85, 0.95, 1.0), 1.0)
		_spark(dpos, Color(0.95, 0.95, 1.0), 14)
	# 40% sneller dan je nu vliegt (minstens een flinke duw)
	_boost_speed = drone.linear_velocity.length() * 1.4 + 4.0 * s
	add_fx(dpos, 0.2 * s, 1.4 * s, 0.25, Color(0.4, 1.0, 0.6, 0.8))
	ui.boost_flash()
	Sound.play("launch", 1.6, -5.0)


## Extra beeld bij de Flip Blast: een strakke ring scherven die vlak over de grond uitwaaiert,
## zes vuurzuilen rondom die omhoog schieten, en een draaiende spiraal vonken.
func _flip_blast_fx(r: float) -> void:
	var up := up_at(dpos)
	var gp := ground_point(dpos)
	var t1 := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var t2 := up.cross(t1).normalized()
	var hgt := minf(_agl(dpos), r)
	for k in 48:
		var a := TAU * k / 48.0
		var d := t1 * cos(a) + t2 * sin(a)
		debris.append({p = dpos - up * hgt * 0.6 + d * 0.3 * s, v = d * r * 2.6, t = 0.4, life = 0.4,
			col = Color(1.0, 0.9, 0.6) if k % 3 == 0 else Color(1.0, 0.45, 0.1), sz = 0.2 * s, g = 0.0})
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf() * 0.4
		var base := ground_point(gp + (t1 * cos(a) + t2 * sin(a)) * r * 0.65)
		var pts := PackedVector3Array()
		for j in 6:
			pts.append(base + up * (j * r * 0.12) + (t1 * cos(a) + t2 * sin(a)) * sin(j * 0.9) * 0.2 * s)
		bolts.append({pts = pts, t = 0.4, t0 = 0.4, w = 0.22, jit = 0.15, col = Color(1.0, 0.55, 0.15)})
		add_fx(base, 0.2 * s, r * 0.18, 0.4, Color(1.0, 0.6, 0.2, 0.7))
	for k in 36:
		var a := k * 0.55
		var d := t1 * cos(a) + t2 * sin(a)
		debris.append({p = dpos + d * 0.4 * s, v = (d * (1.0 + k * 0.05) + up * 0.6) * r * 1.2 + d.cross(up) * r * 0.8,
			t = 0.6, life = 0.6, col = Color(1.0, 0.95, 0.7), sz = 0.1 * s, g = 4.0})
	_play2d("zap", 0.5, -6.0)


func _fire_ability(id: String) -> void:
	# Afterimage gebruikt uitsluitend de echte dash-charges.
	if id == "afterimage":
		return
	# Ook oude/geforceerde ability-IDs mogen nooit een Flip Shield activeren in de tuin.
	if not SwarmUpgrades.ability_available(id, insect_army_enabled()):
		return
	dmg_src = id
	var lv := int(abilities.get(id, 1))
	var st := SwarmUpgrades.ability_stats(id, lv)
	ab_cd[id] = float(st.cd)
	abilities_fired += 1
	match id:
		"flip_blast":
			var r := float(st.radius) * s
			add_fx(dpos, 0.2 * s, r * 0.3, 0.12, Color(1, 1, 0.9, 1.0))
			add_fx(dpos, 0.3 * s, r, 0.5, Color(1.0, 0.5, 0.15, 0.85))
			add_fx(dpos, 0.2 * s, r * 0.75, 0.35, Color(1.0, 0.85, 0.4, 0.9))
			add_fx(dpos, 0.5 * s, r * 1.2, 0.7, Color(1.0, 0.3, 0.1, 0.3))
			# Nagolven: nog twee schokgolven die na elkaar uitdijen
			_blast_rings.append({d = 0.12, r = r * 1.35, life = 0.6, col = Color(1.0, 0.75, 0.35, 0.55)})
			_blast_rings.append({d = 0.26, r = r * 1.6, life = 0.7, col = Color(1.0, 0.95, 0.8, 0.3)})
			blast_flash = 1.0
			add_shake(0.9)
			_flip_blast_fx(r)
			var hit_n := 0
			for e: SwarmEnemy in enemies.duplicate():
				if not is_instance_valid(e) or e.hp <= 0.0:
					continue
				var to := e.position - dpos
				var d := to.length()
				if d < r + e.radius:
					# Vurige straal van jou naar elke getroffen vijand
					if hit_n < 14:
						hit_n += 1
						bolts.append({pts = PackedVector3Array([dpos, e.position + up_at(e.position) * e.radius * 0.4]), t = 0.28, t0 = 0.28, w = 0.09, jit = 0.25, col = Color(1.0, 0.6, 0.2)})
					damage(e, float(st.dmg) * _mult_dmg() * (1.0 - 0.4 * clampf(d / r, 0.0, 1.0)), dpos)
					if is_instance_valid(e) and e.hp > 0.0 and not e.boss:
						e.vel += to.normalized() * 12.0 * s
			webs.blast(dpos, r, float(st.dmg) * 2.0)
			loot.blast(dpos, r * 0.5)
			for k in 90:
				var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
				var life := rng.randf_range(0.5, 1.1)
				debris.append({p = dpos, v = dir * r * rng.randf_range(1.2, 3.2), t = life, life = life,
					col = [Color(1.0, 0.95, 0.6), Color(1.0, 0.85, 0.3), Color(1.0, 0.45, 0.1), Color(0.3, 0.25, 0.2)][k % 4], sz = rng.randf_range(0.1, 0.24) * s, g = 0.0})
			Sound.play("boom_big", 1.0, -2.0)
			Sound.play("boom", 0.6, -4.0)
			if perks.has("flip_combo"):
				# Blast Shield: na de explosie meteen een schild
				if _shield_hits == 0 and shield_t < 3.0:
					shield_t = 3.0
					shield_max = 3.0
					shield_pool = maxf(shield_pool, SHIELD_CAP)
				add_fx(dpos, 0.2 * s, 1.6 * s, 0.3, Color(0.4, 0.8, 1.0, 0.9))
		"spin_storm":
			storm_t = float(st.time)
			_storm_tick = 0.0
			Sound.play("zap", 0.6, -2.0)
		"backdraft":
			static_charge_t = float(st.hold)
			_static_fx_t = 0.0
			_play2d("zap", 1.65, -12.0)
			_update_static(0.0)
		"roll_shield", "flip_shield":
			if shield_t <= 0.0:
				shield_pool = 0.0
			shield_t = maxf(shield_t, float(st.time))
			shield_max = shield_t
			shield_pool = maxf(shield_pool, float(st.get("shield", SHIELD_CAP)))
			if id == "roll_shield" and vacuum_t > 0.0:
				_roll_xp_t = vacuum_t + 1.5
			if perks.has("lasting_shield"):
				# Iron Bubble: blijft staan tot de 25 punten op zijn
				shield_t = 9999.0
				shield_max = 9999.0
				_shield_hits = 1
			add_fx(dpos, 0.2 * s, 1.6 * s, 0.3, Color(0.4, 0.8, 1.0, 0.9))
			Sound.play("levelup", 1.5, -4.0)


## Static: één backflip laadt een eenmalige, krachtige stroomstoot op.
## Een baas heeft voorrang; anders het grootste maximale leven binnen bereik.
func _update_static(dt: float) -> void:
	if static_charge_t <= 0.0:
		return
	static_charge_t = maxf(0.0, static_charge_t - dt)
	if static_charge_t <= 0.0:
		return
	var st := SwarmUpgrades.ability_stats("backdraft", int(abilities.get("backdraft", 1)))
	var reach := float(st.radius) * s
	var col := Color(0.5, 0.72, 1.0, 0.85)
	_static_fx_t -= dt
	if _static_fx_t <= 0.0:
		_static_fx_t = 0.08
		# Knetterende losse stroomboogjes, geen blauwe bol die op een schild lijkt.
		for k in 3:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			var origin := dpos + dir * 0.25 * s
			var tip := dpos + dir * rng.randf_range(0.65, 1.1) * s
			bolts.append({pts = PackedVector3Array([origin, tip]), t = 0.13, t0 = 0.13, w = 0.032, jit = 0.12, col = Color(0.65, 0.85, 1.0)})
		for k in mini(8, maxi(0, 470 - debris.size())):
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
			debris.append({p = dpos + dir * 0.4 * s, v = dir * 4.0 * s, t = 0.20, life = 0.20, col = Color(0.75, 0.9, 1.0), sz = 0.045 * s, g = 0.0})
	var target: SwarmEnemy = null
	var strongest := -INF
	var closest := INF
	for e: SwarmEnemy in enemies:
		if not _weapon_target_valid(e) or e.weak_of != null or e._shield_t > 0.0:
			continue
		var distance := e.position.distance_to(dpos)
		if distance > reach + e.radius:
			continue
		var score := e.max_hp + (1000000.0 if e.boss else 0.0)
		if score > strongest or (is_equal_approx(score, strongest) and distance < closest):
			strongest = score
			closest = distance
			target = e
	if target == null:
		return
	static_charge_t = 0.0
	var at := target.position + up_at(target.position) * target.radius * 0.4
	# Eén dikke inslag met een wit centrum, twee dunne vertakkingen en een sterrenregen.
	var from := dpos + cam_fwd * 0.35 * s
	var line := PackedVector3Array([from, from.lerp(at, 0.28), from.lerp(at, 0.66), at])
	bolts.append({pts = line, t = 0.52, t0 = 0.52, w = 0.22, jit = 0.38, col = Color(0.30, 0.56, 1.0)})
	for k in 3:
		var bend := from.lerp(at, 0.3 + k * 0.19) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8 * s
		bolts.append({pts = PackedVector3Array([from, bend, at]), t = 0.30, t0 = 0.30, w = 0.055, jit = 0.22, col = Color(0.68, 0.86, 1.0)})
	for k in 9:
		var tip := at + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized() * maxf(1.3 * s, target.radius) * rng.randf_range(0.7, 1.8)
		bolts.append({pts = PackedVector3Array([at, tip]), t = 0.32, t0 = 0.32, w = 0.05, jit = 0.24, col = col})
	add_fx(at, 0.08 * s, maxf(1.1 * s, target.radius), 0.14, Color(0.9, 0.98, 1.0, 1.0))
	add_fx(at, 0.2 * s, maxf(2.2 * s, target.radius * 2.0), 0.4, Color(0.4, 0.65, 1.0, 0.48))
	for k in mini(32, maxi(0, 470 - debris.size())):
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.55, 1), rng.randf_range(-1, 1)).normalized()
		var life := rng.randf_range(0.25, 0.7)
		debris.append({p = at, v = dir * rng.randf_range(5.0, 12.0) * s, t = life, life = life, col = Color(0.85, 0.96, 1.0) if k % 3 == 0 else Color(0.3, 0.58, 1.0), sz = rng.randf_range(0.045, 0.12) * s, g = 1.0})
	add_shake(0.35)
	var prev_src := dmg_src
	dmg_src = "backdraft"
	damage(target, float(st.dmg) * _mult_dmg(), dpos)
	_stun(target, float(st.stun))
	dmg_src = prev_src
	hud.show_message("STATIC ZAP", col, 0.65)
	Sound.play("zap", 0.75, -1.0)
	play_at("hit", at, 1.25, -5.0)

## Camera schudden (SBMission heeft een eigen schudder; die neemt het daar over).
func add_shake(v: float) -> void:
	shake = maxf(shake, v)


func _update_shake(dt: float) -> void:
	blast_flash = maxf(0.0, blast_flash - dt * 2.2)
	# Vertraagde schokgolven van de Flip Blast
	var keep: Array = []
	for b: Dictionary in _blast_rings:
		b.d = float(b.d) - dt
		if float(b.d) <= 0.0:
			add_fx(dpos, 0.3 * s, float(b.r), float(b.life), b.col)
		else:
			keep.append(b)
	_blast_rings = keep
	if shake <= 0.0:
		return
	shake = maxf(0.0, shake - dt * 1.6)
	var cam := drone.camera
	cam.h_offset = rng.randf_range(-1, 1) * 0.03 * s * shake
	cam.v_offset = rng.randf_range(-1, 1) * 0.03 * s * shake
	if shake <= 0.0:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


## Eén kettingbliksem van de bliksemstorm: naar een vijand in een willekeurige richting,
## en dan door naar de volgende. Zonder vijanden in de buurt: een losse bliksemstraal in de lucht.
func _storm_bolt(st: Dictionary) -> void:
	dmg_src = "spin_storm"
	var reach := float(st.reach) * s
	var cands: Array = []
	for e in enemies:
		if e.hp > 0.0 and not e.shielded and e.position.distance_to(dpos) < reach:
			cands.append(e)
	var col := Color(0.6, 0.5, 1.0)
	if cands.is_empty():
		var tip := dpos + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * reach * 0.4
		bolts.append({pts = PackedVector3Array([dpos, tip]), t = 0.2, t0 = 0.2, w = 0.06, jit = 0.4, col = col})
		return
	var cur: SwarmEnemy = cands[rng.randi() % cands.size()]
	var pts := PackedVector3Array([dpos])
	var hit: Array = []
	for j in int(st.jumps) + 1:
		hit.append(cur)
		var hp0 := cur.position + up_at(cur.position) * cur.radius * 0.4
		pts.append(hp0)
		add_fx(hp0, 0.05 * s, 1.0 * s, 0.2, Color(0.75, 0.65, 1.0, 0.9))
		damage(cur, float(st.dmg) * _mult_dmg(), pts[pts.size() - 2])
		var nxt: SwarmEnemy = null
		var nd := 8.0 * s
		for e in enemies:
			if e in hit or e.hp <= 0.0:
				continue
			var d := e.position.distance_to(cur.position)
			if d < nd:
				nd = d
				nxt = e
		if nxt == null:
			break
		cur = nxt
	bolts.append({pts = pts, t = 0.28, t0 = 0.28, w = 0.08, jit = 0.35, col = col})
	_play2d("zap", rng.randf_range(0.8, 1.3), -7.0)


# ================================================================== energie / levels

func _update_orbs(dt: float) -> void:
	var magnet := (5.0 + 2.0 * int(passives.get("magnet", 0))) * s
	var keep: Array = []
	vacuum_t = maxf(0.0, vacuum_t - dt)
	vacuum_cd = maxf(0.0, vacuum_cd - dt)
	var was_roll := _roll_xp_t > 0.0
	_roll_xp_t = maxf(0.0, _roll_xp_t - dt)
	# Einde van het XP-venster: schild boven de 100 → ontploffen
	if was_roll and _roll_xp_t <= 0.0 and shield_pool > OVERLOAD_AT:
		_shield_overload()
	for o: Dictionary in orbs:
		o.t += dt
		var to: Vector3 = dpos - (o.p as Vector3)
		var d := to.length()
		if vacuum_t > 0.0:
			# Stofzuiger: van overal snel naar je toe (verre bolletjes vliegen harder)
			o.v = (o.v as Vector3).lerp(to / maxf(d, 0.001) * maxf(22.0 * s, d * 3.5), 1.0 - exp(-dt * 6.0))
		elif d < magnet:
			o.v = (o.v as Vector3).lerp(to / maxf(d, 0.001) * maxf(14.0 * s, d * 5.0), 1.0 - exp(-dt * 7.0))
		elif orbs_fall:
			# Vallen naar de grond, een keer stuiteren en dan blijven liggen
			var v: Vector3 = o.v
			var u := up_at(o.p)
			var hv := v - u * v.dot(u)
			v = hv * exp(-dt * 2.5) + u * v.dot(u) + grav_dir(o.p) * 9.0 * s * dt
			o.v = v
		else:
			o.v = (o.v as Vector3) * exp(-dt * 3.0)
		o.p = (o.p as Vector3) + (o.v as Vector3) * dt
		var rest := 0.16 * s
		if alt(o.p) < rest:
			o.p = keep_above(o.p, rest)
			var u2 := up_at(o.p)
			var vv: Vector3 = o.v
			var down := vv.dot(u2)
			if down < 0.0:
				# Klein stuitertje, daarna stil
				o.v = vv - u2 * down * (1.35 if down < -1.5 * s else 1.0)
				o.v = (o.v as Vector3) * 0.6
		if d < 0.7 * s:
			gain_xp(int(o.val))
			if _pickup_snd <= 0.0:
				_pickup_snd = 0.05
				_play2d("pickup", 1.0 + minf(xp / float(xp_need), 1.0) * 0.6, -12.0)
			continue
		keep.append(o)
	if keep.size() > 450:
		keep = keep.slice(keep.size() - 450)
	orbs = keep


func gain_xp(n: int) -> void:
	xp += n
	if _roll_xp_t > 0.0 and n > 0:
		_xp_shield(0.5 * n)
	while xp >= xp_need:
		xp -= xp_need
		lvl += 1
		xp_need = 10 + (lvl - 1) * 7 + (lvl - 1) * (lvl - 1)
		if insect_army_enabled():
			if diff == 0:
				xp_need = maxi(8, roundi(float(xp_need) * 0.72))
			else:
				# Keep early upgrades snappy; stretch the higher player levels by at most 20%.
				xp_need = roundi(float(xp_need) * (1.0 + 0.01 * clampi(lvl - 12, 0, 20)))
		pending += 1
	if pending > 0 and not choosing and not over and not run_ended():
		_open_choice()


## Barrel roll + XP: 0,5 schild per XP-punt, zonder maximum. Tijdens het opzuigen stapelt het
## op; komt het boven de 100, dan ontploft het schild (Shield Overload) zodra het venster
## voorbij is. Kracht = (schild - 25) / 100: 125 → 100%, 225 → 200%. Daarna blijft 25 over.
func _xp_shield(add: float) -> void:
	if shield_t <= 0.0:
		shield_pool = 0.0
	shield_t = maxf(shield_t, 8.0)
	shield_max = maxf(shield_max, shield_t)
	shield_pool += add
	if shield_pool > OVERLOAD_AT and _roll_xp_t <= 0.0:
		_shield_overload()


func _shield_overload() -> void:
	var previous_src := dmg_src
	if insect_army_enabled():
		dmg_src = "roll_shield"
	var power := maxf(0.25, (shield_pool - SHIELD_CAP) / 100.0)
	var r := 14.0 * s * sqrt(power)
	explode(dpos, r, 160.0 * power)
	add_fx(dpos, 0.4 * s, r * 1.2, 0.6, Color(0.4, 0.85, 1.0, 0.8))
	add_fx(dpos, 0.2 * s, r * 0.7, 0.4, Color(0.85, 0.97, 1.0, 1.0))
	for k in 60:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1), rng.randf_range(-1, 1)).normalized()
		debris.append({p = dpos, v = dir * r * rng.randf_range(1.5, 3.0), t = 0.6, life = 0.6,
			col = Color(0.5, 0.9, 1.0) if k % 2 == 0 else Color(1, 1, 1), sz = 0.12 * s, g = 0.0})
	shield_pool = SHIELD_CAP
	inv = maxf(inv, 0.5)
	blast_flash = 1.0
	hud.show_message("SHIELD OVERLOAD!  %d%%" % roundi(power * 100.0), Color(0.5, 0.9, 1.0), 1.4)
	add_shake(0.5 * minf(power, 2.0))
	_play2d("boom_big", 0.8, 0.0)
	_play2d("zap", 0.6, -4.0)
	dmg_src = previous_src


## Is de run al voorbij (missie gehaald)? Dan geen level-up-keuzes meer: die pauzeren het spel.
func run_ended() -> bool:
	return over


## Sluit een open upgrade-keuze zonder iets te kiezen (en hef de pauze op).
func close_choice() -> void:
	if choosing:
		choosing = false
		pending = 0
		ui.choice_root.visible = false
		get_tree().paused = false


func _open_choice() -> void:
	pending -= 1
	choosing = true
	# Tijdens de pauze lopen de wapens niet: geen oude (misschien al vernietigde) doelen bewaren
	smart_targets.clear()
	smart_projectile_targets.clear()
	Sound.play("levelup")
	var ch := SwarmUpgrades.choices(weapons, passives, rng, excluded_weapons(), abilities, specials, insect_army_enabled(), wave)
	if auto_pick:
		_apply_choice(ch[rng.randi_range(0, ch.size() - 1)])
		return
	get_tree().paused = true
	ui.show_choices(ch)


## Reroll: drie nieuwe kaarten trekken (twee keer per run).
func reroll_choice() -> void:
	if not choosing or rerolls <= 0:
		return
	rerolls -= 1
	Sound.play("levelup", 1.3, -4.0)
	ui.show_choices(SwarmUpgrades.choices(weapons, passives, rng, excluded_weapons(), abilities, specials, insect_army_enabled(), wave))


## Wapens die in deze spelvorm niet aangeboden worden.
## Survival heeft de Magnet Clamp uit Starbreaker (vijanden tegen elkaar smijten) in plaats
## van de oude Magnet-passive (alleen grotere oppakafstand).
func excluded_weapons() -> Array:
	return ["magnet"]


func apply_choice(c: Dictionary) -> void:
	get_tree().paused = false
	_apply_choice(c)


func _apply_choice(c: Dictionary) -> void:
	choosing = false
	match String(c.kind):
		"weapon":
			weapons[c.id] = int(c.lv)
			hud.add_feed("%s  lv %d" % [SwarmUpgrades.WEAPONS[c.id].name, int(c.lv)])
		"passive":
			passives[c.id] = int(c.lv)
			if c.id == "armor":
				max_hp += 25.0
				hp = minf(max_hp, hp + 25.0)
			hud.add_feed("%s  lv %d" % [SwarmUpgrades.PASSIVES[c.id].name, int(c.lv)])
		"ability":
			if SwarmUpgrades.ability_available(String(c.id), insect_army_enabled()):
				abilities[c.id] = int(c.lv)
				var a: Dictionary = SwarmUpgrades.ABILITIES[c.id]
				hud.add_feed("%s  lv %d: %s" % [a.name, int(c.lv), a.trick])
		"heal":
			hp = minf(max_hp, hp + 50.0)
		"special":
			if specials.has(c.id):
				return
			if bool(SwarmUpgrades.SPECIALS[c.id].get("evolution", false)) and (not insect_army_enabled() or not SwarmUpgrades.evolution_unlocked(wave, specials) or not SwarmUpgrades.evolution_ready(c.id, weapons, abilities)):
				return
			if bool(SwarmUpgrades.SPECIALS[c.id].get("late", false)) and (not insect_army_enabled() or not SwarmUpgrades.late_unlocked(wave, specials)):
				return
			specials[c.id] = true
			if c.id == "myco_shell":
				max_hp += 35.0
				hp = minf(max_hp, hp + 35.0)
			if c.id == "double_dash":
				double_dash = true
			hud.add_feed("SPECIAL: %s" % SwarmUpgrades.SPECIALS[c.id].name)
		"score":
			combo.add_bonus(2500)
	inv = maxf(inv, 1.0)
	if pending > 0 and not run_ended():
		_open_choice()


## Uitslag voor het resultatenscherm (ook als je tussentijds stopt met Esc).
func make_result() -> Dictionary:
	save_kill_log(true)
	# Survival: kills en tijd tellen mee voor de perks (één keer per run)
	if not _perks_done and session.level_def.get("survival", false):
		_perks_done = true
		perks_new = SwarmPerks.commit_run(kills_by, time)
	return {"survival": true, "wave": wave, "kills": kills, "crits": crits, "survived": time, "lvl": lvl,
		"difficulty": DIFF[diff][0], "swarm_record": false, "coins": loot.collected,
		"coin_credits": loot.collected * SwarmLoot.COIN_CREDITS,
		"chests": chests_opened, "dmg_taken": dmg_taken, "tricks": tricks_done,
		"abilities_fired": abilities_fired, "bosses": bosses_killed, "best_combo": combo.best_combo,
		"kills_by": kills_by.duplicate(), "dmg_by": dmg_by.duplicate(), "perks_new": perks_new.duplicate()}


## Schrijft de kills per wapen naar user://last_survival.txt (elke 10 s en aan het eind),
## zodat je ook na een crash nog ziet hoe de run ging.
func save_kill_log(finished: bool) -> void:
	var lines := PackedStringArray()
	lines.append("%s  wave %d  %d:%02d  %d kills  level %d" % ["FINISHED" if finished else "RUNNING", wave, int(time) / 60, int(time) % 60, kills, lvl])
	lines.append("-- kills per wapen --")
	for row: Array in SwarmUpgrades.kill_rows(kills_by):
		lines.append("%s\t%d" % [row[0], row[1]])
	lines.append("-- schade per wapen (procent van totaal) --")
	var tot := 0.0
	for k: String in dmg_by:
		tot += float(dmg_by[k])
	for row: Array in SwarmUpgrades.dmg_rows(dmg_by):
		lines.append("%s\t%d\t%d%%" % [row[0], int(row[1]), int(round(float(row[1]) / maxf(tot, 1.0) * 100.0))])
	var f := FileAccess.open(SwarmUpgrades.KILL_LOG, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.flush()
	if not finished and int(time) % 60 < 10:
		GameState.crumb("survival: golf %d, %d kills" % [wave, kills])


func spark(p: Vector3, col: Color, n: int) -> void:
	_spark(p, col, n)


func shoot_web(from: Vector3) -> void:
	webs.shoot(from)


func heal(amount: float, why: String) -> void:
	hp = minf(max_hp, hp + amount)
	hud.add_feed("%s: +%d armor" % [why, int(amount)])
	Sound.play("pickup", 0.7, -4.0)


## Gouden kist: meteen een extra upgrade kiezen.
func free_upgrade() -> void:
	pending += 1
	if not choosing and not over and not run_ended():
		_open_choice()


func loss_title() -> String:
	return "DRONE DESTROYED"


func _game_over() -> void:
	over = true
	_reset_siege_weight()
	if choosing:
		get_tree().paused = false
		choosing = false
	hud.show_message(loss_title(), Color(1.0, 0.25, 0.2), 0.0)
	Sound.play("boom_big")
	explode(dpos, 2.0 * s, 0.0)
	drone.input_enabled = false
	ui.game_over()
	var best: Dictionary = GameState.get(best_key())
	var rec := false
	if wave > int(best.get("wave", 0)) or (wave == int(best.get("wave", 0)) and time > float(best.get("time", 0.0))):
		GameState.set(best_key(), {"wave": wave, "time": time, "kills": kills, "lvl": lvl})
		GameState.save_game()
		rec = true
	session.extra_result = make_result()
	session.extra_result.swarm_record = rec
	await get_tree().create_timer(2.5).timeout
	session.finish_now()


# ================================================================== perks (SwarmPerks)

## Schildbol om de drone (Flip Shield, Overcharge).
func _ensure_shield_mesh() -> void:
	if _shield_mesh == null:
		_shield_mesh = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		_shield_mesh.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.25, 0.65, 1.0, 0.35)
		_shield_mesh.material_override = m
		_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.get_parent().add_child(_shield_mesh)


## Overcharge: hoeveel extra schild de reparatie mag opbouwen.
func oshield_cap() -> float:
	return 20.0 + 8.0 * int(passives.get("nano", 0))


## Hurricane: een enorme schokgolf rondom je (elke 3e Prop Wash).
func _hurricane(r: float, dmg: float) -> void:
	r = minf(r, 90.0 * s)
	shockwave_player(r, dmg)
	for k in 4:
		_blast_rings.append({d = 0.05 + k * 0.12, r = r * (0.4 + k * 0.2), life = 0.7, col = Color(0.8, 0.95, 1.0, 0.45 - k * 0.08)})
	add_fx(dpos, 0.3 * s, r * 0.25, 0.4, Color(0.9, 0.98, 1.0, 0.7))
	add_shake(0.7)
	for k in 60:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.6), rng.randf_range(-1, 1)).normalized()
		debris.append({p = dpos, v = dir * rng.randf_range(20.0, 45.0) * s, t = 0.8, life = 0.8,
			col = Color(0.85, 0.97, 1.0, 0.9), sz = 0.08 * s, g = 0.0})
	hud.add_feed("HURRICANE!")
	_play2d("boom", 0.7, -2.0)
	_play2d("rustle", 0.4, 0.0)


## Sweep Laser lv 3 en Scorched Earth stapelen elk +50% werkelijk geraakte HP als burn.
## Meerdere treffers stapelen hun resterende schade; een nieuwe hit ververst de drie seconden.
func _ignite(e: SwarmEnemy, extra: float) -> void:
	var id := e.get_instance_id()
	var burn: Dictionary = burns.get(id, {e = e, remaining = 0.0, time = 3.0, tick = 0.0, sources = {}})
	var src := dmg_src if dmg_src in ["beam", "blaster", "smart"] else "beam"
	var sources: Dictionary = burn.sources
	sources[src] = float(sources.get(src, 0.0)) + extra
	burn.remaining = float(burn.remaining) + extra
	burn.time = 3.0
	burns[id] = burn


func _update_burns(dt: float) -> void:
	if burns.is_empty():
		return
	var prev_src := dmg_src
	dmg_src = "beam"
	for id in burns.keys():
		var burn: Dictionary = burns[id]
		var raw: Variant = burn.e
		if not is_instance_valid(raw) or (raw as SwarmEnemy).hp <= 0.0:
			burns.erase(id)
			continue
		var e := raw as SwarmEnemy
		# Tijdens een baas-schild of ingraafanimatie pauzeert de burn.
		if e.shielded or e._shield_t > 0.0 or e.queen_rage_t > 0.0 or e.entry_t > 0.0 or e.emergence_t > 0.0 or not e.visible:
			continue
		e.weapon_heat = maxf(e.weapon_heat, 0.35)
		burn.tick = float(burn.tick) + dt
		if float(burn.tick) < 0.25 and float(burn.tick) < float(burn.time):
			continue
		var elapsed := minf(float(burn.tick), float(burn.time))
		var amount := float(burn.remaining) * elapsed / maxf(float(burn.time), 0.001)
		burn.time = maxf(0.0, float(burn.time) - elapsed)
		burn.remaining = maxf(0.0, float(burn.remaining) - amount)
		burn.tick = 0.0
		var at := e.position + up_at(e.position) * e.radius * 0.5
		for j in mini(4, maxi(0, 470 - debris.size())):
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * e.radius * 0.55
			debris.append({p = at + off, v = up_at(at) * rng.randf_range(1.0, 3.0) * s, t = 0.55, life = 0.55,
				col = Color(1.0, 0.3 + j * 0.17, 0.06), sz = clampf(e.radius * 0.12, 0.07 * s, 0.35 * s), g = -1.0})
		# Exacte DoT per schadebron: geen extra crit, knockback of nieuwe burn.
		var sources: Dictionary = burn.sources
		var total := float(burn.remaining) + amount
		for src: String in sources.keys():
			var part := amount * float(sources[src]) / maxf(total, 0.001)
			sources[src] = maxf(0.0, float(sources[src]) - part)
			dmg_src = src
			damage_direct(e, part, e.position, true)
			if e.hp <= 0.0:
				break
		if e.hp <= 0.0 or float(burn.time) <= 0.001 or float(burn.remaining) <= 0.001:
			burns.erase(id)
	dmg_src = prev_src

func _is_scary(e: SwarmEnemy) -> bool:
	return e.boss or e.kind in ["jumper", "weaver", "mite", "rocket_beetle", "twig_aa"]


## Monster Hunter: eerst bazen, dan spinnen, anders de dichtstbijzijnde.
func _hunter_target(from: Vector3, reach: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var best_score := INF
	for e in enemies:
		if e.hp <= 0.0 or e.shielded:
			continue
		var d := e.position.distance_to(from)
		if d > reach:
			continue
		var score := d * (0.2 if e.boss else (0.4 if _is_scary(e) else 1.0))
		if score < best_score:
			best_score = score
			best = e
	return best


## Heat Seekers: de vijand met de meeste HP in de buurt.
func _biggest_target(from: Vector3, reach: float) -> SwarmEnemy:
	var best: SwarmEnemy = null
	var most := -1.0
	for e in enemies:
		if e.hp <= 0.0 or e.shielded or e.position.distance_to(from) > reach:
			continue
		if e.hp > most:
			most = e.hp
			best = e
	return best


## Bait Bombs: grondbeestjes in de buurt naar de bom toe trekken.
func _lure(p: Vector3, r: float, dt: float, speed: float = -1.0, air_too := false) -> void:
	if r <= 0.0:
		return
	var sp := 5.0 * s if speed < 0.0 else speed
	for e: SwarmEnemy in query(p, r):
		if e.hp <= 0.0 or (e.air and not air_too) or e.boss or e.anchored:
			continue
		var to := p - e.position
		var d := to.length()
		if d < r and d > 0.3 * s:
			e.position += to / d * minf(d - 0.3 * s, sp * dt)


# ================================================================== grid + scheiden

func _key(p: Vector3) -> Vector3i:
	var c := CELL * s
	return Vector3i(floori(p.x / c), floori(p.y / c), floori(p.z / c))


func _rebuild_grid() -> void:
	grid.clear()
	var c := CELL * s
	for e in enemies:
		if e.emergence_t > 0.0:
			continue
		var r := int(ceil(e.radius / c))
		# Midden van het lijf (de oorsprong van grondbeestjes zit op de grond)
		var k := _key(e.position + up_at(e.position) * e.radius * 0.5)
		for ix in range(k.x - r, k.x + r + 1):
			for iy in range(k.y - r, k.y + r + 1):
				for iz in range(k.z - r, k.z + r + 1):
					var kk := Vector3i(ix, iy, iz)
					if not grid.has(kk):
						grid[kk] = []
					(grid[kk] as Array).append(e)


## Vijanden in de buurt van p (straal r, grof gefilterd per cel).
func query(p: Vector3, r: float) -> Array:
	var out: Array = []
	var k0 := _key(p - Vector3(r, r, r))
	var k1 := _key(p + Vector3(r, r, r))
	for ix in range(k0.x, k1.x + 1):
		for iy in range(k0.y, k1.y + 1):
			for iz in range(k0.z, k1.z + 1):
				var kk := Vector3i(ix, iy, iz)
				if grid.has(kk):
					for e in grid[kk]:
						# Het rooster wordt pas halverwege het frame ververst: vijanden die al
						# opgeruimd zijn (bv. door de Throttle Punch eerder in het frame) overslaan
						if not is_instance_valid(e) or (e as Node).is_queued_for_deletion():
							continue
						if not (e in out):
							out.append(e)
	return out


func _separate(dt: float) -> void:
	for e in enemies:
		if e.boss or e.anchored or e.emergence_t > 0.0:
			continue
		var k := _key(e.position + up_at(e.position) * e.radius * 0.5)
		if not grid.has(k):
			continue
		for o in grid[k]:
			if o == e:
				continue
			var to: Vector3 = e.position - (o as SwarmEnemy).position
			if not e.air:
				var u := up_at(e.position)
				to -= u * to.dot(u)
			var d := to.length()
			var want := (e.radius + (o as SwarmEnemy).radius) * 0.9
			if d < want and d > 0.0001:
				e.position += to / d * (want - d) * minf(1.0, dt * 8.0)


# ================================================================== effecten

func add_fx(p: Vector3, r0: float, r1: float, life: float, col: Color) -> void:
	if fx.size() < 80:
		fx.append({p = p, r0 = r0, r1 = r1, t = 0.0, life = life, col = col})


func _spark(p: Vector3, col: Color, n: int) -> void:
	for k in n:
		debris.append({p = p, v = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1.2), rng.randf_range(-1, 1)) * 3.0 * s,
			t = 0.3, life = 0.3, col = col, sz = 0.05 * s, g = 4.0})


## Bevries middelpunt en oriëntatie op het afvuurmoment; de puls verplaatst zich naar buiten.
func _pulse_ring(radius: float, life: float, col: Color, delay := 0.0, custom_axis := Vector3.ZERO, center := Vector3.INF) -> void:
	if pulse_rings.size() >= 24:
		pulse_rings.pop_front()
	var axis := drone.global_basis.y.normalized() if custom_axis == Vector3.ZERO else custom_axis.normalized()
	pulse_rings.append({p = dpos if center == Vector3.INF else center, axis = axis, r0 = 0.4 * s, r1 = radius, t = -delay, life = life, col = col})


func _update_fx(dt: float) -> void:
	# Souls bewegen naar de huidige dronepositie, ook als jij doorvliegt.
	var souls: Array = []
	for soul: Dictionary in overcharge_souls:
		soul.t = float(soul.t) + dt
		var k := clampf(float(soul.t) / float(soul.life), 0.0, 1.0)
		var old: Vector3 = soul.p
		var aim := dpos + up_at(dpos) * 0.15 * s
		var pos := (soul.start as Vector3).lerp(aim, k * k) + (soul.side as Vector3) * sin(PI * k) + up_at(aim) * sin(PI * k) * 0.7 * s
		soul.p = pos
		soul.v = (pos - old) / maxf(dt, 0.001)
		if k < 1.0:
			souls.append(soul)
		else:
			overcharge_soul_flash_t = 0.18
			_spark(aim, Color(0.8, 0.4, 1.0), 2)
	overcharge_souls = souls
	var rings: Array = []
	for ring: Dictionary in pulse_rings:
		ring.t = float(ring.t) + dt
		if float(ring.t) < float(ring.life):
			rings.append(ring)
	pulse_rings = rings
	var keep: Array = []
	for f: Dictionary in fx:
		f.t += dt
		if f.t < f.life:
			keep.append(f)
	fx = keep


func _add_num(e: SwarmEnemy, amount: float, crit: bool) -> void:
	var eid := e.get_instance_id()
	# Snelle treffers op hetzelfde beest tellen op in één getal (geen getallenregen)
	for i in range(dmg_nums.size() - 1, maxi(-1, dmg_nums.size() - 25), -1):
		var n: Dictionary = dmg_nums[i]
		if int(n.eid) == eid and bool(n.crit) == crit and float(n.t) < 0.18:
			n.val = float(n.val) + amount
			n.t = 0.0
			return
	if dmg_nums.size() >= 70:
		dmg_nums.pop_front()
	var u := up_at(e.position)
	dmg_nums.append({p = e.position + u * e.radius * (0.7 if not e.boss else 0.4), up = u, val = amount, crit = crit, t = 0.0,
		life = 1.15 if crit else 0.8, eid = eid, side = rng.randf_range(-1.0, 1.0)})


func _update_nums(dt: float) -> void:
	var keep: Array = []
	for n: Dictionary in dmg_nums:
		n.t = float(n.t) + dt
		if float(n.t) < float(n.life):
			keep.append(n)
	dmg_nums = keep


## Hemolymfe: verzadigde groene druppels en donkere vlekjes, met bestaande MultiMesh-debris.
## Geen losse particle-nodes per vijand; grote kettingreacties blijven begrensd.
func _bug_blood(e: SwarmEnemy, killed: bool) -> void:
	if not insect_army_enabled() or e.kind in SIEGE_CONSTRUCTIONS or e.kind in ["castle_turret", "larva_generator", "weakspot", "hive", "rat", "mouse", "squirrel"]:
		return
	var count := 24 if killed else 5
	if e.boss:
		count = 40 if killed else 8
	count = mini(count, maxi(0, 470 - debris.size()))
	var center := e.position + Vector3.UP * e.radius * 0.6
	var scale0 := clampf(e.size * 0.14, 0.045, 0.35) * s
	for i in count:
		var life := rng.randf_range(0.65, 1.4) if killed else rng.randf_range(0.35, 0.7)
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.4), rng.randf_range(-1, 1))
		v *= (rng.randf_range(3.0, 8.0) if killed else rng.randf_range(1.0, 4.0)) * s
		debris.append({p = center, v = v, t = life, life = life, g = 12.0,
			col = Color(0.24, 1.0, 0.08) if i % 3 == 0 else Color(0.055, 0.60, 0.035),
			sz = scale0 * rng.randf_range(0.45, 1.3), blood = i % 4 == 0})
	if killed:
		add_fx(center, 0.08 * s, e.radius * 1.85, 0.22, Color(0.24, 1.0, 0.08, 0.6))
		if alt(e.position) < 1.1 * s:
			_blood_mark(e.position, clampf(e.radius * 1.5, 0.15 * s, 2.4 * s))


func _blood_mark(p: Vector3, radius: float) -> void:
	if mm_blood == null:
		return
	if blood_marks.size() >= MAX_BLOOD_MARKS:
		blood_marks.pop_front()
	var life := rng.randf_range(8.0, 14.0)
	blood_marks.append({p = ground_point(p) + Vector3.UP * 0.025 * s, r = radius, t = life, life = life,
		rot = rng.randf() * TAU, aspect = rng.randf_range(0.65, 1.5)})


func _update_blood_marks(dt: float) -> void:
	var keep: Array = []
	for b: Dictionary in blood_marks:
		b.t = float(b.t) - dt
		if b.t > 0.0 and (b.p as Vector3).distance_to(dpos) < 100.0 * s:
			keep.append(b)
	blood_marks = keep


func _render_blood_marks() -> void:
	if mm_blood == null:
		return
	var mm := mm_blood.multimesh
	for i in blood_marks.size():
		var b: Dictionary = blood_marks[i]
		var r := float(b.r) * minf(1.0, float(b.t) / 2.0)
		var basis0 := Basis(Vector3.UP, float(b.rot)) * Basis.from_scale(Vector3(r * 2.0, 0.016 * s, r * 2.0 * float(b.aspect)))
		mm.set_instance_transform(i, Transform3D(basis0, b.p))
		mm.set_instance_color(i, Color(0.065, 0.37, 0.026))
	mm.visible_instance_count = blood_marks.size()


func _update_debris(dt: float) -> void:
	var keep: Array = []
	for d: Dictionary in debris:
		d.t -= dt
		d.v = (d.v as Vector3) + grav_dir(d.p) * float(d.g) * s * dt
		d.p = (d.p as Vector3) + (d.v as Vector3) * dt
		if alt(d.p) < 0.02 * s:
			if bool(d.get("blood", false)):
				_blood_mark(d.p, clampf(float(d.sz) * 2.8, 0.08 * s, 0.8 * s))
				d.blood = false
			d.p = keep_above(d.p, 0.02 * s)
			d.v = (d.v as Vector3) * 0.4
		if d.t > 0.0:
			keep.append(d)
	if keep.size() > 480:
		keep = keep.slice(keep.size() - 480)
	debris = keep


func _update_bolts(dt: float) -> void:
	var keep: Array = []
	for b: Dictionary in bolts:
		b.t -= dt
		if b.t > 0.0:
			keep.append(b)
	bolts = keep


func _render_pulse_rings() -> void:
	var glow := mm_pulse_glow.multimesh
	var core := mm_pulse_core.multimesh
	var n := 0
	for ring: Dictionary in pulse_rings:
		if float(ring.t) < 0.0 or n >= glow.instance_count:
			continue
		var k := clampf(float(ring.t) / maxf(float(ring.life), 0.001), 0.0, 1.0)
		var radius := lerpf(float(ring.r0), float(ring.r1), 1.0 - pow(1.0 - k, 1.6))
		var axis: Vector3 = ring.axis
		var basis := Basis(Quaternion(Vector3.UP, axis)) * Basis.from_scale(Vector3(radius, radius * 0.62, radius))
		var tr := Transform3D(basis, ring.p)
		var col: Color = ring.col
		var alpha := pow(1.0 - k, 0.8) * col.a
		glow.set_instance_transform(n, tr)
		glow.set_instance_color(n, Color(col, alpha * 0.60))
		core.set_instance_transform(n, tr)
		core.set_instance_color(n, Color(col.lerp(Color(0.97, 0.87, 1.0), 0.58), alpha))
		n += 1
	glow.visible_instance_count = n
	core.visible_instance_count = n


func _render_souls() -> void:
	var mm := mm_souls.multimesh
	for i in overcharge_souls.size():
		var soul: Dictionary = overcharge_souls[i]
		var v: Vector3 = soul.v
		var b := Basis(Quaternion(Vector3.UP, v.normalized())) if v.length_squared() > 0.0001 else Basis.IDENTITY
		var sc := 0.24 * s * clampf((soul.p as Vector3).distance_to(cam_pos) / (0.8 * s), 0.15, 1.0)
		mm.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(sc, sc * 2.5, sc)), soul.p))
		mm.set_instance_color(i, Color(0.72, 0.25, 1.0))
	mm.visible_instance_count = overcharge_souls.size()


func _render() -> void:
	_render_blood_marks()
	_render_pulse_rings()
	_render_souls()
	# Projectielen
	var mm := mm_proj.multimesh
	var n := 0
	var discs: Array = []
	var mines: Array = []
	var rockets: Array = []
	for p: Dictionary in orbit_discs + proj + eproj:
		if String(p.get("kind", "")) in ["missile", "rocket"]:
			rockets.append(p)
			continue
		if n >= mm.instance_count:
			break
		if p.has("kind") and String(p.kind) == "disc":
			discs.append(p)
			continue
		if p.has("kind") and String(p.kind) == "mine":
			mines.append(p)
			# Alleen het knipperlampje bovenop (klein en blokkig)
			var lr := float(p.r) * 0.32
			var lp: Vector3 = (p.p as Vector3) + up_at(p.p) * float(p.r) * 0.55
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * lr * 2.0), lp))
			var on := not bool(p.landed) or sin(float(p.life) * (6.0 if float(p.life) > 3.0 else 16.0)) > 0.0
			mm.set_instance_color(n, Color(1.0, 0.25, 0.2) if on else Color(0.25, 0.05, 0.05))
			n += 1
			continue
		var v: Vector3 = p.v
		var b := Basis.IDENTITY
		var ln := 1.0
		if p.has("kind") and String(p.kind) == "bolt":
			ln = 4.0
		if v.length() > 0.01:
			b = Basis(Quaternion(Vector3.UP, v.normalized()))
		var r: float = p.r
		# Vlak langs de camera: kleiner, anders vult één schot het hele beeld
		r *= clampf((p.p as Vector3).distance_to(cam_pos) / (1.5 * s), 0.12, 1.0)
		mm.set_instance_transform(n, Transform3D(b * Basis.from_scale(Vector3(r, r * ln, r) * 2.0), p.p))
		mm.set_instance_color(n, p.col)
		n += 1
	mm.visible_instance_count = n
	# Raketten hebben een echt silhouet: romp, neus, vinnen en een bewegende uitlaatvlam.
	var rm := mm_rocket.multimesh
	var fm := mm_rocket_flame.multimesh
	var rn := 0
	for p: Dictionary in rockets:
		if rn >= rm.instance_count:
			break
		var v: Vector3 = p.v
		var dir := v.normalized() if v.length_squared() > 0.00001 else Vector3.UP
		var basis := Basis(Quaternion(Vector3.UP, dir))
		var pos: Vector3 = p.p
		var size := float(p.r) * 2.0 * clampf(pos.distance_to(cam_pos) / (1.5 * s), 0.12, 1.0)
		var enemy := String(p.kind) == "rocket"
		rm.set_instance_transform(rn, Transform3D(basis.scaled(Vector3.ONE * size), pos))
		rm.set_instance_color(rn, Color(1.0, 0.75, 0.55) if enemy else Color.WHITE)
		var flame_len := 0.95 + 0.22 * sin(time * 48.0 + pos.x * 17.0)
		fm.set_instance_transform(rn, Transform3D(basis.scaled(Vector3(0.55, flame_len, 0.55) * size), pos - dir * (1.17 + flame_len * 0.5) * size))
		fm.set_instance_color(rn, Color(1.0, 0.3, 0.07).lerp(Color(1.0, 0.98, 0.62), clampf(float(p.get("heat", 0.25)), 0.0, 1.0)))
		rn += 1
	rm.visible_instance_count = rn
	fm.visible_instance_count = rn
	# Boemerangschijven: plat, liggend in de vliegrichting, en ze tollen snel rond
	var dm := mm_disc.multimesh
	var dn := 0
	for p: Dictionary in discs:
		if dn >= dm.instance_count:
			break
		# Schuin naar de camera gekanteld (zoals een frisbee), zodat je de bovenkant ziet
		var u := up_at(p.p)
		var nrm := (u + ((cam_pos - (p.p as Vector3)).normalized()) * 0.9).normalized()
		var b := Basis(Quaternion(Vector3.UP, nrm)) * Basis(Vector3.UP, float(p.age) * 28.0)
		var rr := float(p.hr) * 0.85
		dm.set_instance_transform(dn, Transform3D(b.scaled(Vector3(rr, rr, rr)), p.p))
		dm.set_instance_color(dn, Color(1, 1, 1, 1))
		dn += 1
	dm.visible_instance_count = dn
	# Mijnen: plat blokkig lijf dat met de grond meekantelt; in de lucht tolt hij rond
	var mmm := mm_mine.multimesh
	var mn := 0
	for p: Dictionary in mines:
		if mn >= mmm.instance_count:
			break
		var u := up_at(p.p)
		var b := Basis(Quaternion(Vector3.UP, u))
		if not bool(p.landed):
			b = b * Basis(Vector3(1, 0, 0.4).normalized(), float(p.life) * 9.0)
		else:
			b = b * Basis(Vector3.UP, float(p.p.x) * 3.1)
		var rr := float(p.r) * 1.25
		mmm.set_instance_transform(mn, Transform3D(b.scaled(Vector3(rr, rr, rr)), p.p))
		mmm.set_instance_color(mn, Color(1, 1, 1, 1))
		mn += 1
	mmm.visible_instance_count = mn
	# Energie-bolletjes
	mm = mm_orb.multimesh
	n = 0
	for o: Dictionary in orbs:
		if n >= mm.instance_count:
			break
		var t: float = o.t
		var sc := (0.16 + 0.04 * sin(t * 6.0)) * s * (1.0 + 0.25 * minf(float(o.val) - 1.0, 4.0))
		sc *= clampf((o.p as Vector3).distance_to(cam_pos) / (2.0 * s), 0.15, 1.0)
		mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, t * 3.0) * Basis.from_scale(Vector3.ONE * sc), (o.p as Vector3) + up_at(o.p) * (sin(t * 3.0) * 0.05 * s if not orbs_fall else 0.0)))
		mm.set_instance_color(n, Color(0.3, 1.0, 0.85) if int(o.val) < 3 else Color(1.0, 0.85, 0.3))
		n += 1
	mm.visible_instance_count = n
	# Brokstukken en vonken
	mm = mm_deb.multimesh
	n = 0
	for d: Dictionary in debris:
		if n >= mm.instance_count:
			break
		var k := clampf(float(d.t) / float(d.life), 0.0, 1.0)
		var sz: float = d.sz
		# Brokstukken vlak voor de camera kleiner maken, anders vullen ze je beeld als grote blokken
		var cd := (d.p as Vector3).distance_to(cam_pos)
		if cd < 3.0 * s:
			sz *= maxf(0.1, cd / (3.0 * s))
		mm.set_instance_transform(n, Transform3D(Basis.from_euler(Vector3(d.t * 9.0, d.t * 7.0, 0)) * Basis.from_scale(Vector3.ONE * sz * (0.4 + 0.6 * k)), d.p))
		mm.set_instance_color(n, d.col)
		n += 1
	mm.visible_instance_count = n
	# Explosies (groeiende bollen die vervagen)
	mm = mm_fx.multimesh
	n = 0
	for f: Dictionary in fx:
		var k := float(f.t) / float(f.life)
		var r := lerpf(float(f.r0), float(f.r1), sqrt(k))
		var c: Color = f.col
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * r * 2.0), f.p))
		var inside := clampf((cam_pos.distance_to(f.p) - r * 0.6) / maxf(r * 0.4, 0.001), 0.15, 1.0)
		mm.set_instance_color(n, Color(c.r, c.g, c.b, c.a * (1.0 - k) * inside))
		n += 1
	mm.visible_instance_count = n
	# Bliksem
	_imesh.clear_surfaces()
	if not bolts.is_empty():
		# Dikke, gloeiende linten die naar de camera kijken: een brede, zachte gloed en een witte kern
		_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: Dictionary in bolts:
			var pts: PackedVector3Array = b.pts
			var bc: Color = b.get("col", Color(0.55, 0.45, 1.0))
			var jit: float = b.get("jit", 0.25)
			var wid: float = b.get("w", 0.05) * s
			var fade := clampf(float(b.t) / maxf(float(b.get("t0", b.t)), 0.001), 0.0, 1.0)
			var line := PackedVector3Array()
			for i in pts.size() - 1:
				var a := pts[i]
				var c := pts[i + 1]
				line.append(a)
				var nseg := clampi(int(a.distance_to(c) / (0.6 * s)), 3, 10)
				for j in range(1, nseg):
					line.append(a.lerp(c, float(j) / nseg) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jit * s)
			line.append(pts[pts.size() - 1])
			if bool(b.get("soft", false)):
				# Zachte straal (Sweep Laser): één doorzichtige baan, geen witte kern
				_ribbon(line, wid * 2.2, Color(bc.r, bc.g, bc.b) * 0.12)
				_ribbon(line, wid, Color(bc.r, bc.g, bc.b) * 0.28)
				continue
			_ribbon(line, wid * 4.0, Color(bc.r, bc.g, bc.b) * 0.35 * fade)
			_ribbon(line, wid * 1.6, Color(bc.r, bc.g, bc.b) * 0.8 * fade)
			_ribbon(line, wid * 0.55, Color(1.0, 1.0, 1.0) * fade)
		_imesh.surface_end()


## Lint langs een lijn, altijd met de platte kant naar de camera.
func _ribbon(line: PackedVector3Array, w: float, col: Color) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var c := line[i + 1]
		var side := (c - a).cross(cam_pos - a)
		if side.length() < 0.0001:
			continue
		side = side.normalized() * w * 0.5
		for v3: Vector3 in [a - side, a + side, c + side, a - side, c + side, c - side]:
			_imesh.surface_set_color(col)
			_imesh.surface_add_vertex(v3)


# ================================================================== geluid

func play_at(n: String, p: Vector3, pitch: float = 1.0, vol: float = 0.0) -> void:
	if not Sound._sfx.has(n):
		return
	var pl := _players[_pnext]
	_pnext = (_pnext + 1) % _players.size()
	pl.stream = Sound._sfx[n]
	pl.global_position = p
	pl.pitch_scale = pitch
	pl.volume_db = vol
	pl.play()


func _play2d(n: String, pitch: float, vol: float) -> void:
	Sound.play(n, pitch, vol)


# ================================================================== meshes / materialen

func _mm(parent: Node3D, mesh: Mesh, mat: Material, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	parent.add_child(mi)
	return mi


## Twee torusmeshes geven een zachte paarse buitenrand met een heldere dunne kern.
func _pulse_ring_mesh(inner: float) -> Mesh:
	var mesh := TorusMesh.new()
	mesh.outer_radius = 1.0
	mesh.inner_radius = inner
	mesh.rings = 48
	mesh.ring_segments = 8
	return mesh


func _pulse_ring_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _glow_mm_mat(transparent: bool) -> ShaderMaterial:
	var sh := Shader.new()
	if transparent:
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;\nvoid fragment() {\n\tfloat rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);\n\tALBEDO = COLOR.rgb * 1.2;\n\tALPHA = COLOR.a * (0.04 + 0.8 * rim) * smoothstep(0.4, 2.5, -VERTEX.z);\n}\n"
	else:
		sh.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid fragment() {\n\tALBEDO = COLOR.rgb * 1.7;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _deb_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = Color(0.1, 0.1, 0.1)
	return m


## Zaagschijf: oranje metaal, een gloeiende rand en zes tanden (straal ongeveer 1).
func _disc_mesh() -> Mesh:
	var b := SwarmMeshes.Builder.new()
	var T := SwarmMeshes.T
	# Twee scherpe vleugels, heldere snijranden en een donkere kern.
	for side: float in [-1.0, 1.0]:
		b.add("box", T.call(Vector3(side * 0.55, 0, -0.26), Vector3(1.25, 0.10, 0.40), Vector3(0, side * 33.0, 0)), Color(0.38, 0.27, 0.20))
		b.add("box", T.call(Vector3(side * 0.61, 0.045, -0.32), Vector3(1.2, 0.045, 0.14), Vector3(0, side * 33.0, 0)), Color(1.0, 0.69, 0.18), true, 3.5)
	b.add("box", T.call(Vector3(0, 0.02, 0.03), Vector3(0.48, 0.13, 0.44)), Color(1.0, 0.48, 0.12), true, 2.0)
	return b.mesh()

## Lokaasmijn: platte, zeshoekige pan in donker metaal met een lichtblauwe band,
## vier blokkige stekels en een drukknop bovenop (straal ongeveer 1, pixel-look).
func _mine_mesh() -> Mesh:
	var b := SwarmMeshes.Builder.new()
	var T := SwarmMeshes.T
	b.add("cyl", T.call(Vector3.ZERO, Vector3(1.7, 0.42, 1.7)), Color(0.16, 0.17, 0.2))
	b.add("cyl", T.call(Vector3(0, 0.24, 0), Vector3(1.25, 0.12, 1.25)), Color(0.28, 0.3, 0.34))
	b.add("cyl", T.call(Vector3(0, 0.02, 0), Vector3(1.78, 0.1, 1.78)), Color(0.45, 0.88, 1.0), true, 3.0)
	b.add("box", T.call(Vector3(0, 0.34, 0), Vector3(0.42, 0.16, 0.42)), Color(0.12, 0.12, 0.14))
	for k in 4:
		var a := k * TAU / 4.0 + TAU / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		b.add("box", T.call(d * 0.95 + Vector3(0, 0.12, 0), Vector3(0.22, 0.22, 0.22), Vector3(0, -rad_to_deg(a), 0)), Color(0.55, 0.57, 0.6))
		b.add("box", T.call(d * 1.12 + Vector3(0, 0.12, 0), Vector3(0.12, 0.12, 0.12), Vector3(0, -rad_to_deg(a), 0)), Color(1.0, 0.3, 0.25), true, 2.0)
	return b.mesh()


## Low-poly raket met spitse neus, metallic romp, roodgekleurde band en vier staartvinnen.
## +Y is de vliegrichting; de uitlaat zit aan -Y.
func _rocket_mesh() -> Mesh:
	var b := SwarmMeshes.Builder.new()
	var T := SwarmMeshes.T
	b.add("cyl", T.call(Vector3(0, 0.0, 0), Vector3(0.72, 1.75, 0.72)), Color(0.79, 0.84, 0.88))
	b.add("cone", T.call(Vector3(0, 1.16, 0), Vector3(0.72, 0.67, 0.72)), Color(0.92, 0.19, 0.10))
	b.add("cyl", T.call(Vector3(0, -0.65, 0), Vector3(0.76, 0.22, 0.76)), Color(0.95, 0.30, 0.12))
	b.add("cyl", T.call(Vector3(0, -1.02, 0), Vector3(0.60, 0.35, 0.60)), Color(0.16, 0.18, 0.23))
	b.add("cyl", T.call(Vector3(0, -1.20, 0), Vector3(0.40, 0.10, 0.40)), Color(1.0, 0.55, 0.10), true, 2.2)
	for k in 4:
		var a := k * PI * 0.5
		var edge := Vector3(cos(a), 0, sin(a))
		b.add("box", T.call(edge * 0.46 + Vector3(0, -0.73, 0), Vector3(0.35, 0.61, 0.09), Vector3(0, -rad_to_deg(a), 0)), Color(0.28, 0.31, 0.36))
	return b.mesh()


func _rocket_flame_mesh() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.5
	m.bottom_radius = 0.0
	m.height = 1.0
	m.radial_segments = 8
	return m


func _proj_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 8
	m.rings = 4
	return m


func _orb_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 6
	m.rings = 3
	return m


func _deb_mesh() -> Mesh:
	return BoxMesh.new()


func _fx_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 20
	m.rings = 10
	return m


## Zuurbel: zwelt op aan de plas, drijft wiebelend omhoog en plooft op 4-12 m hoogte.
## Raak je hem (ook tussen frames), dan explodeert hij direct met schade en zuur.
func _spawn_bubble(p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = _tell_mat(Color(0.45, 1.0, 0.2), 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.get_parent().add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * 0.05 * s
	acid_bubbles.append({node = mi, p = p, grow = 0.0, h = rng.randf_range(4.0, 12.0) * s, y = 0.0,
		r = rng.randf_range(0.45, 0.75) * s, ph = rng.randf() * TAU})


func _update_bubbles(dt: float) -> void:
	var prev_drone := dpos if _bubble_prev_dpos == Vector3.INF else _bubble_prev_dpos
	_bubble_prev_dpos = dpos
	var keep: Array = []
	for b: Dictionary in acid_bubbles:
		var mi := b.node as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		var up := up_at(b.p)
		var r := float(b.r)
		var pop := false
		if float(b.grow) < 1.0:
			# Eerst langzaam opzwellen op de plas
			b.grow = minf(1.0, float(b.grow) + dt / 1.2)
		else:
			b.y = float(b.y) + dt * 2.2 * s
			if float(b.y) >= float(b.h):
				pop = true
		var wob := Vector3(sin(time * 2.0 + float(b.ph)), 0, cos(time * 1.7 + float(b.ph))) * 0.25 * s * minf(1.0, float(b.y) / (2.0 * s))
		var pos: Vector3 = (b.p as Vector3) + up * (r * float(b.grow) + float(b.y)) + wob
		var sq := 1.0 + 0.06 * sin(time * 9.0 + float(b.ph))
		var old_pos := mi.global_position
		var visible_r := r * maxf(0.05, float(b.grow))
		mi.global_position = pos
		mi.scale = Vector3(sq, 2.0 - sq, sq) * visible_r
		# Sweep de relatieve beweging van drone én bel; ook bij hoge FPV-snelheid.
		var closest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, prev_drone - old_pos, dpos - pos)
		var contact := float(b.grow) >= 0.15 and closest.length() <= visible_r + 0.35 * s
		if pop or contact:
			_pop_bubble(pos, visible_r, contact)
			mi.queue_free()
			continue
		keep.append(b)
	acid_bubbles = keep


func _pop_bubble(p: Vector3, r: float, contact := false) -> void:
	add_fx(p, r * 0.15, r * 2.6, 0.30, Color(0.6, 1.0, 0.12, 0.95))
	for k in 5:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		add_fx(p + d * r * 0.6, 0.08 * s, r * 1.4, 0.42, Color(0.4, 0.95, 0.12, 0.65))
	for k in mini(24, maxi(0, 470 - debris.size())):
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.45, 1), rng.randf_range(-1, 1)).normalized()
		var life := rng.randf_range(0.3, 0.7)
		debris.append({p = p, v = dir * rng.randf_range(3.0, 8.0) * s, t = life, life = life, col = Color(0.65, 1.0, 0.12) if k % 3 == 0 else Color(0.15, 0.72, 0.08), sz = rng.randf_range(0.07, 0.15) * s, g = 4.0})
	play_at("boom", p, 1.7, -7.0)
	if (contact or dpos.distance_to(p) < maxf(r * 2.6, 0.5 * s)) and not over:
		if acid_t <= 0.0:
			hud.add_feed("Poison bubble! It burns")
			_acid_tick = 0.0
		acid_t = maxf(acid_t, 2.5)
		hurt(8.0 if contact else 4.0, "poison bubble")
		add_shake(0.23)
