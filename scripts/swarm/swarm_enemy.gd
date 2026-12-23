class_name SwarmEnemy
extends Node3D
## Eén insect-alien in de zwerm-survival. Het gedrag (AI) zit hier, het spel (SwarmGame) roept
## elke frame update() aan. Afstanden en snelheden zijn in whoop-eenheden × s.
##
## Grond:  mier (rent en springt naar je als je laag vliegt), spuwkever (houdt afstand en spuugt zuur)
## Spinnen: springspin (sluipt in schokjes, duikt in elkaar en springt je uit de lucht),
##          webspin (houdt afstand en schiet webben in je vliegroute: ontwijken of kapotschieten)
## Lucht:  vlieg (zwermt recht op je af), wesp (stopt even en duikt dan op je af), libel (cirkelt en scheert)
## Bazen:  koningin-mier, moederwesp, korftitaan

const STATS := {
	# size, radius, speed, hp, dmg, xp, punten, lucht
	"ant": [0.55, 0.3, 4.0, 3.0, 8.0, 1, 10, false],
	"flying_ant": [0.55, 0.3, 5.2, 3.0, 8.0, 1, 10, true],
	"shield_ant": [0.85, 0.55, 3.4, 12.0, 8.0, 3, 45, false],
	"ant_catapult": [1.9, 1.05, 0.0, 48.0, 12.0, 10, 250, false],
	"brood_carrier": [1.85, 0.9, 3.7, 50.0, 12.0, 10, 220, true],
	"baby_beetle": [0.50, 0.28, 5.5, 3.0, 9.0, 1, 15, true],
	"sniper_spider": [1.1, 0.65, 0.0, 28.0, 15.0, 7, 145, false],
	"trap_spider": [0.85, 0.44, 0.0, 10.0, 7.0, 3, 40, false],
	"spitter": [0.85, 0.42, 2.3, 9.0, 8.0, 2, 25, false],
	"rocket_beetle": [1.50, 0.80, 3.2, 34.0, 12.0, 9, 180, false],
	"twig_aa": [1.85, 1.05, 0.0, 45.0, 9.0, 10, 250, false],
	"crossbow": [2.05, 1.1, 0.0, 42.0, 9.0, 9, 240, false],
	"harpoon_launcher": [2.35, 1.25, 0.0, 64.0, 13.0, 12, 340, false],
	"siege_laser": [5.0, 4.1, 0.0, 110.0, 28.0, 22, 800, false],
	"castle_turret": [2.4, 1.3, 0.0, 48.0, 8.0, 10, 250, false],
	"queen_larva": [7.6, 5.8, 0.0, 320.0, 18.0, 90, 8000, false],
	"larva_generator": [2.4, 1.25, 0.0, 65.0, 0.0, 10, 300, false],
	"elite_wasp": [1.32, 0.63, 6.4, 35.0, 16.0, 8, 180, true],
	"fly": [0.42, 0.24, 4.8, 2.0, 6.0, 1, 10, true],
	# Vuurvliegje: door wormen opgeroepen, klein en snel, met een gloeiend achterlijf
	"firefly": [0.34, 0.22, 5.4, 1.5, 5.0, 1, 10, true],
	"wasp": [0.65, 0.32, 3.8, 6.0, 14.0, 2, 25, true],
	"dragonfly": [0.95, 0.36, 8.0, 5.0, 10.0, 3, 30, true],
	# Vlinder (alleen als baas): grote vleugels, fladdert om je heen en strooit gifstof
	"butterfly": [1.0, 0.4, 4.5, 6.0, 10.0, 3, 40, true],
	"jumper": [0.7, 0.34, 3.4, 7.0, 12.0, 2, 30, false],
	"weaver": [1.0, 0.5, 2.0, 12.0, 8.0, 3, 40, false],
	# Kleine ijsspin: snel, zwak, maar een beet maakt je drone traag
	"mite": [0.42, 0.24, 4.6, 2.5, 3.0, 1, 15, false],
	# Zuurspuwer: zijn lob laat een plas zuur achter waar je doorheen moet
	"acidspitter": [0.8, 0.4, 2.2, 8.0, 5.0, 2, 30, false],
	"queen": [3.2, 1.5, 3.2, 260.0, 22.0, 40, 3000, false],
	"mother": [2.8, 1.35, 4.6, 320.0, 22.0, 50, 4000, true],
	"titan": [4.4, 2.1, 2.2, 520.0, 28.0, 70, 6000, false],
	# Krekel: zit op een grasspriet en vuurt raketten die in de lucht ontploffen
	"cricket": [0.8, 0.4, 0.0, 8.0, 6.0, 3, 45, false],
	# Knaagdieren (elke 10e eindbaas): reusachtig, met een zwakke plek op de neus
	"rat": [1.0, 0.42, 3.6, 900.0, 26.0, 90, 8000, false],
	"mouse": [1.0, 0.42, 4.4, 800.0, 22.0, 90, 8000, false],
	"squirrel": [1.0, 0.42, 3.8, 950.0, 26.0, 90, 8000, false],
	# De zwakke plek zelf: volgt de neus, schade gaat ×2 naar het knaagdier
	"weakspot": [1.0, 0.1, 0.0, 1.0, 10.0, 0, 0, false],
}
const NAMES := {"queen": "QUEEN ANT", "mother": "MOTHER WASP", "titan": "HIVE TITAN",
	"rat": "GIANT RAT", "mouse": "GIANT MOUSE", "squirrel": "GIANT SQUIRREL", "weakspot": "WEAK SPOT"}
const DUTCH := {"ant": "ant", "spitter": "spitter beetle", "fly": "fly", "wasp": "wasp", "dragonfly": "dragonfly",
	"jumper": "jumping spider", "weaver": "web spider", "mite": "frost mite", "acidspitter": "acid spitter",
	"cricket": "rocket cricket", "firefly": "firefly", "rocket_beetle": "Rocket Beetle · ELITE", "twig_aa": "Twig AA Cannon"}
## Varianten gebruiken het model van een bestaande soort, met een eigen kleur
const MESH_OF := {"mite": "jumper", "acidspitter": "spitter", "firefly": "fly", "trap_spider": "weaver", "castle_turret": "twig_aa"}
const TINT_OF := {"mite": Color(0.55, 0.85, 1.0), "acidspitter": Color(0.55, 1.0, 0.2), "firefly": Color(0.35, 0.3, 0.12)}
## Pas-snelheid (stappen per seconde × 2π), zwaai en optillen van de poten per soort
const GAIT := {
	"ant": [17.0, 0.42, 0.45], "queen": [8.0, 0.35, 0.4], "spitter": [10.0, 0.32, 0.35], "titan": [6.0, 0.3, 0.3],
	"rocket_beetle": [8.0, 0.28, 0.3],
	"jumper": [15.0, 0.3, 0.4], "weaver": [7.0, 0.22, 0.3], "mite": [20.0, 0.4, 0.45], "acidspitter": [10.0, 0.32, 0.35],
	"rat": [9.0, 0.5, 0.4], "mouse": [12.0, 0.5, 0.4], "squirrel": [9.0, 0.55, 0.45],
}
const RODENTS := ["rat", "mouse", "squirrel"]
const G := 9.0

var kind: String
var air := false
var boss := false
var size := 1.0
var hp := 1.0
var max_hp := 1.0
var radius := 0.3
var speed := 3.0
var dmg := 8.0
var xp := 1
var points := 10
var s := 1.0

var vel := Vector3.ZERO
var state := 0
var timer := 0.0
var timer2 := 0.0
var dir := Vector3.FORWARD
var seed_f := 0.0
var anim := 0.0
var flash := 0.0
## Heat from weapon impacts (0..1) and a cooldown against repeated missile stuns.
var weapon_heat := 0.0
var missile_stun_lockout := 0.0
var emp_fall_t := 0.0
var leaf_shield: MeshInstance3D
var disc_hit_until: Dictionary = {}
var punch_hit_until := 0.0
## Bevroren door een cryo-mijn: zolang dit loopt beweegt en valt hij veel trager aan.
var slow_t := 0.0
var stun_t := 0.0   # verdoofd door de Tesla Coil: staat even stil
## Staat vast (geschutskoepel): wordt niet weggeduwd door andere vijanden
var anchored := false
## Legerformatie: een toegewezen slot, tot het peloton chargeert of wordt opgebroken.
var formation_active := false
var formation_target := Vector3.ZERO
var army_worker := false
var worker_bundle: MeshInstance3D
## Geschut dat nog door werkmieren gebouwd wordt (0..1).
var construction_progress := 1.0
var cannon_pivot: Node3D
var _cannon_base := Vector3.ZERO
var _aa_burst := 0
## Missiedoel (Starbreaker): eigen markering in de HUD, geen "BOSS"-pijltje.
var objective := false
## Afgeschermd (bv. missiedoel met schild): wapens richten er niet op.
var shielded := false
# Queen's ordered health gates: 0 = spit, 1 = generators, 2 = exposed, 3 = airborne rage.
var queen_phase := 0
var queen_rage_t := 0.0
var queen_guard_home: SwarmEnemy
## Fase-baas (golf 20, 30, ...): config, huidige fase en of het fase-schild op staat
var stage_cfg: Dictionary = {}
var stage := 0
var stage_lock := false
var queen_guard_slot := 0.0
var queen_link: MeshInstance3D
var queen_mouth_open := 0.0
var _yaw := 0.0
var _pitch := 0.0

var body: MeshInstance3D
var abdomen: MeshInstance3D
var legs: Array[MeshInstance3D] = []
var leg_info: Array = []
var gait := 0.0
var _jump_pose := 0.0
var _abd_base := Vector3.ZERO
var wings: Array[Node3D] = []

# ---- eindbaas-varianten (zie SwarmBosses)
var title := ""
var traits: Array = []
var minion := ""
var _tt := {}              # truc -> seconden tot de volgende keer
var _dash_t := 0.0
var _dash_v := Vector3.ZERO
var _hold := 0.0
## Knaagdier graaft zich in: onzichtbaar, kruipt onder je en springt dan omhoog.
var _burrow_t := 0.0
var _burrow_warned := false
## Klauwslag-animatie (rat): voorpoot omhoog (aankondiging), dan omlaag meppen.
var claw_anim := 0.0           # even stilstaan en trillen (aankondiging)
var _shield_t := 0.0
var _shield_node: MeshInstance3D
var _orbs: Array[MeshInstance3D] = []
var _orb_cd := 0.0
var _since_hit := 0.0
var _frenzy := false
var _tint_mat: StandardMaterial3D

# ---- knaagdier-baas en zwakke plek
## Waar de neus zit in modelruimte (INF = geen neus).
var nose_local := Vector3.INF
## De zwakke plek die bij dit beest hoort (alleen bij knaagdieren).
var weak: SwarmEnemy
## Bij een zwakke plek: het beest waar hij bij hoort.
var weak_of: SwarmEnemy
## Krekel: plek op de grasspriet waar hij zit, de kant van het blad (n) en omhoog langs het blad (t).
var perch := Vector3.INF
var perch_n := Vector3.ZERO
var perch_t := Vector3.UP
## Losse kaken (mieren, spinnen): wijd open bij een sprong, alsof ze je willen vangen.
var jaws: Array[MeshInstance3D] = []
var jaw_side: Array[float] = []
var _jaw_open := 0.0
var _ff_glow: MeshInstance3D
## Kever-baas: ogen met pupillen [oogwit, pupil, rustpositie]. Vlak voor hij schiet kijken ze je aan.
var eyes: Array = []
## Baas-entree: zolang > 0 klimt hij uit de grond (of duikt hij uit de lucht), onkwetsbaar.
var entry_t := 0.0
var _entry_dur := 1.0
var _entry_end := Vector3.ZERO
var _entry_off := Vector3.ZERO
## Ordinary insects crawl out of a visible ground opening before attacking.
var emergence_t := 0.0
var _emergence_duration := 0.60
var _emergence_mouth := Vector3.ZERO
var _emergence_dir := Vector3.FORWARD
var _emergence_depth := 0.0
## Baas: tijd tot hij weer brult en jongen oproept
var roar_t := 0.0


func setup(k: String, scale_s: float, hp_mult: float, speed_mult: float, dmg_mult: float) -> void:
	kind = k
	s = scale_s
	var st: Array = STATS[k]
	size = st[0]
	radius = float(st[1]) * s
	speed = float(st[2]) * s * speed_mult
	hp = float(st[3]) * hp_mult
	max_hp = hp
	dmg = float(st[4]) * dmg_mult
	xp = st[5]
	points = st[6]
	air = st[7]
	boss = NAMES.has(k)
	seed_f = randf() * 100.0
	timer = randf_range(0.5, 2.0)
	match k:
		"shield_ant": title = "Shield Wall Ant"
		"ant_catapult": title = "Ant Catapult"
		"brood_carrier": title = "Brood Carrier - ELITE"
		"baby_beetle": title = "Baby Beetle"
		"sniper_spider": title = "Sharpshooter Cocoon - ELITE"
		"trap_spider": title = "Trap Weaver"
		"flying_ant": title = "Flying Ant"
		"siege_laser": title = "Siege Laser"
		"crossbow": title = "Twig Crossbow"
		"harpoon_launcher": title = "Harpoon Launcher"
		"castle_turret": title = "Castle Turret"
		"queen_larva": title = "Queen Larva"
		"larva_generator": title = "Shield Generator"
		"elite_wasp": title = "Elite Wasp"
	var p := SwarmMeshes.parts(MESH_OF.get(k, k))
	body = MeshInstance3D.new()
	body.mesh = p.body
	add_child(body)
	if p.has("shield"):
		leaf_shield = MeshInstance3D.new()
		leaf_shield.mesh = p.shield
		add_child(leaf_shield)
	if p.has("hut"):
		var hut := MeshInstance3D.new()
		hut.mesh = p.hut
		add_child(hut)
	if p.has("cannon"):
		cannon_pivot = Node3D.new()
		_cannon_base = p.cannon_pivot
		cannon_pivot.position = _cannon_base
		var cannon := MeshInstance3D.new()
		cannon.mesh = p.cannon
		cannon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cannon_pivot.add_child(cannon)
		add_child(cannon_pivot)
	if p.has("abdomen"):
		abdomen = MeshInstance3D.new()
		abdomen.mesh = p.abdomen
		abdomen.position = p.abd_pivot
		_abd_base = p.abd_pivot
		add_child(abdomen)
	if p.has("legs"):
		for L: Dictionary in p.legs:
			var mi := MeshInstance3D.new()
			mi.mesh = L.mesh
			mi.position = L.pos
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not boss else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if not boss:
				# Ver weg zie je de pootjes toch niet: scheelt veel tekenwerk
				mi.visibility_range_end = 55.0 * s
			add_child(mi)
			legs.append(mi)
			leg_info.append(L)
	if k == "firefly":
		# Gloeiend achterlijf (knippert zacht in _animate)
		_ff_glow = MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.5
		gm.height = 1.0
		gm.radial_segments = 6
		gm.rings = 3
		_ff_glow.mesh = gm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.95, 0.35)
		_ff_glow.material_override = mat
		_ff_glow.position = Vector3(0, 0.25, 0.3)
		_ff_glow.scale = Vector3.ONE * 0.32
		_ff_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ff_glow)
	if p.has("jaws"):
		for J: Dictionary in p.jaws:
			var jm := MeshInstance3D.new()
			jm.mesh = J.mesh
			jm.position = J.pos
			jm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(jm)
			jaws.append(jm)
			jaw_side.append(float(J.side))
	if p.has("wing_l"):
		_attach_wings(p)
	if TINT_OF.has(k):
		_tint(TINT_OF[k])
	if p.has("nose"):
		nose_local = p.nose
	if k in ["cricket", "weakspot", "twig_aa", "ant_catapult", "crossbow", "harpoon_launcher", "sniper_spider", "trap_spider", "siege_laser", "castle_turret", "queen_larva", "larva_generator"]:
		anchored = true
	if k == "weakspot":
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _attach_wings(p: Dictionary) -> void:
	for key in ["wing_l", "wing_r"]:
		var piv := Node3D.new()
		piv.position = p.wing_pivot
		var mi := MeshInstance3D.new()
		mi.mesh = p[key]
		mi.material_override = SwarmMeshes.wing_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(mi)
		add_child(piv)
		wings.append(piv)


## Metamorphosis keeps the actual ant, health, points and existing combat references.
func become_flying_ant() -> void:
	if kind not in ["ant", "shield_ant"] or boss:
		return
	formation_active = false
	set_army_worker(false)
	if is_instance_valid(leaf_shield):
		leaf_shield.queue_free()
		leaf_shield = null
	kind = "flying_ant"
	title = "Flying Ant"
	air = true
	state = 0
	speed *= 1.35
	vel = Vector3.UP * 3.0 * s
	position.y = maxf(position.y, 0.4 * s)
	if wings.is_empty():
		_attach_wings(SwarmMeshes.parts("flying_ant"))


## Wereldpositie van de neus (knaagdier).
func nose_world() -> Vector3:
	return transform * (nose_local + body.position)


func display_name() -> String:
	if title != "":
		return title
	return NAMES.get(kind, DUTCH.get(kind, kind))


## AI + animatie. g = het spel (voor drone-positie, schieten, kinderen spawnen).
func update(dt: float, g: SwarmGame) -> void:
	if emergence_t > 0.0:
		_update_emergence(dt, g)
		return
	if weak_of != null:
		_follow_nose(dt)
		return
	if entry_t > 0.0:
		_entry(dt, g)
		return
	if boss and g.boss == self and kind != "queen_larva":
		roar_t -= dt
		if roar_t <= 0.0:
			roar_t = randf_range(9.0, 14.0)
			g.boss_roar(self, false)
	if emp_fall_t > 0.0:
		emp_fall_t = maxf(0.0, emp_fall_t - dt)
		stun_t = maxf(0.0, stun_t - dt)
		vel += g.grav_dir(position) * 18.0 * s * dt
		position = g.keep_above(position + vel * dt, 0.4 * s * size)
		_orient(dt)
		return
	if stun_t > 0.0:
		# Verdoofd: niets doen, alleen wat paarse vonkjes
		stun_t -= dt
		vel *= 0.8
		if randf() < 0.12:
			g.spark(position + Vector3(0, radius, 0), Color(0.75, 0.6, 1.0), 1)
		return
	if slow_t > 0.0:
		slow_t -= dt
		dt *= 0.35
		if randf() < 0.08:
			g.spark(position + Vector3(0, radius, 0), Color(0.7, 0.95, 1.0), 1)
	var dp := g.enemy_aim_point(self)
	var to := dp - position
	var dist := to.length()
	var flat := Vector3(to.x, 0, to.z)
	var fdist := flat.length()
	timer -= dt
	timer2 -= dt
	anim += dt
	if not traits.is_empty():
		_tick_traits(dt, g)
	var busy := false
	if _burrow_t > 0.0:
		_burrow(dt, g)
		return
	if _dash_t > 0.0:
		# Doorstormen langs de aangekondigde streep
		_dash_t -= dt
		position += _dash_v * dt
		vel = _dash_v
		if not air:
			position = g.ground_point(position)
		busy = true
	elif _hold > 0.0:
		_hold -= dt
		position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.04 * s * size
		busy = true
	if busy:
		pass
	elif formation_active:
		# Bewegingsslot en aanval zijn onafhankelijk: de achterhoede vuurt ook tijdens de mars.
		_march(dt, g)
		if not army_worker:
			match kind:
				"brood_carrier":
					_brood_attack(g, position.distance_to(g.dpos))
				"rocket_beetle":
					_rocket_attack(g, g.dpos - position, position.distance_to(g.dpos))
				"spitter", "acidspitter":
					_spitter_attack(g, dp, flat / maxf(fdist, 0.001), fdist, dist)
	else:
		_ai(dt, g, dp, to, dist, flat, fdist)
	if air:
		position = g.keep_above(position, 0.4 * s * size)
	_orient(dt)
	if position.distance_squared_to(g.cam_pos) < 3600.0 * s * s or boss:
		_animate(dt)
	if flash > 0.0:
		flash -= dt
		var fm: Material = SwarmMeshes.flash_mat() if flash > 0.0 else null
		body.material_override = fm
		if abdomen != null:
			abdomen.material_override = fm


func _ai(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float, flat: Vector3, fdist: float) -> void:
	match kind:
		"ant", "queen", "mite":
			_ground_chaser(dt, g, dp, flat, fdist)
		"shield_ant":
			# Leaf infantry blijft op de grond en houdt het blad naar de aanval gericht.
			dir = flat / maxf(fdist, 0.001)
			vel = vel.lerp(dir * speed * (0.25 if fdist < 3.0 * s else 1.0), 1.0 - exp(-dt * 6.0))
			position += vel * dt
			position = g.ground_point(position)
		"spitter", "titan", "acidspitter":
			_spitter(dt, g, dp, flat, fdist, dist)
		"rocket_beetle":
			_rocket_beetle(dt, g, to, dist, flat, fdist)
		"twig_aa", "castle_turret":
			_twig_aa(g, dp, dist)
		"crossbow", "harpoon_launcher":
			_siege_bow(g)
		"siege_laser":
			_siege_laser(g)
		"queen_larva":
			_queen_larva(dt, g)
		"larva_generator":
			vel = Vector3.ZERO
		"elite_wasp":
			_queen_wasp(dt, g, dp, to, dist)
		"ant_catapult":
			_catapult(dt, g, dp, dist)
		"brood_carrier":
			_brood_carrier(dt, g, dp, to, dist)
		"sniper_spider":
			_sniper_spider(g, dp, dist)
		"trap_spider":
			vel = Vector3.ZERO
			if perch != Vector3.INF:
				position = perch + perch_n * 0.03 * s
		"fly", "firefly", "flying_ant":
			var wob := Vector3(sin(anim * 3.1 + seed_f), sin(anim * 2.3 + seed_f * 2.0) * 0.6, cos(anim * 2.7 + seed_f)) * speed * 0.55
			var want := to / maxf(dist, 0.001) * speed + wob
			vel = vel.lerp(want, 1.0 - exp(-dt * 2.5))
			position += vel * dt
		"wasp", "baby_beetle":
			_wasp(dt, g, dp, to, dist)
		"dragonfly", "butterfly":
			_dragonfly(dt, dp, to, dist)
		"mother":
			_mother(dt, g, dp, to, dist)
		"jumper":
			_jumper(dt, g, dp, flat, fdist)
		"weaver":
			_weaver(dt, g, dp, flat, fdist)
		"cricket":
			_cricket(dt, g, dp, to, dist)
		"rat", "mouse", "squirrel":
			_rodent(dt, g, dp, flat, fdist)


## Alleen voor de insectenlegermodus. Een vaste plaats in een marcherende formatie.
func _march(dt: float, g: SwarmGame) -> void:
	var target := formation_target
	if army_worker:
		target += Vector3(sin(anim * 3.2 + seed_f), 0, cos(anim * 3.2 + seed_f)) * 0.15 * s
	var to := target - position
	if not air:
		to.y = 0.0
	var want := to.limit_length(speed * 0.85) * 2.2
	want = want.limit_length(speed * 1.35)
	vel = vel.lerp(want, 1.0 - exp(-dt * 7.0))
	position += vel * dt
	if not air:
		position = g.ground_point(position)


func set_army_worker(active: bool) -> void:
	army_worker = active
	if active and worker_bundle == null:
		worker_bundle = MeshInstance3D.new()
		worker_bundle.mesh = SwarmMeshes.worker_bundle()
		worker_bundle.position = Vector3(0, 0.55, 0.12)
		worker_bundle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(worker_bundle)
	if is_instance_valid(worker_bundle):
		worker_bundle.visible = active


func set_construction_progress(progress: float) -> void:
	construction_progress = clampf(progress, 0.0, 1.0)
	var h := lerpf(0.16, 1.0, construction_progress)
	body.scale = Vector3(1.0, h, 1.0)
	if is_instance_valid(cannon_pivot):
		cannon_pivot.visible = construction_progress >= 0.56
		cannon_pivot.position = Vector3(_cannon_base.x, _cannon_base.y * h, _cannon_base.z)


## The heavy gun cannot charge until every stage of construction is complete.
func _siege_laser(g: SwarmGame) -> void:
	vel = Vector3.ZERO
	if construction_progress < 1.0:
		return
	if state != 0:
		return
	var pivot := position + Vector3.UP * _cannon_base.y * size * s
	var to := g.dpos - pivot
	if to.length() > 84.0 * s or to.length() < 0.1 * s:
		return
	dir = to.normalized()
	if timer <= 0.0:
		state = 1
		var origin := pivot + dir * 1.15 * size * s
		var end := pivot + dir * 90.0 * s
		g.warn_line(origin, end, 2.2 * s, 2.4, Color(1.0, 0.23, 0.08), Callable(self, "_fire_siege_laser").bind(g, origin, end), "siege_laser")
		g.add_fx(origin, 0.3 * s, 2.2 * s, 2.3, Color(1.0, 0.36, 0.12, 0.7))
		g.play_at("zap", pivot, 0.55, -2.0)
		g.hud.add_feed("SIEGE LASER CHARGING - EVADE!")


func _fire_siege_laser(g: SwarmGame, origin: Vector3, end: Vector3) -> void:
	state = 0
	timer = 12.0 if g.diff == 0 else 9.0
	if hp <= 0.0 or is_queued_for_deletion() or stun_t > 0.0 or construction_progress < 1.0:
		return
	flash = 0.18
	g.siege_laser_fire(origin, end, dmg)


## Mobiele zware kever. Een duidelijke oplichtende salvo-aankondiging, daarna twee raketten.
func _rocket_beetle(dt: float, g: SwarmGame, _to: Vector3, _dist: float, flat: Vector3, fdist: float) -> void:
	var d := flat / maxf(fdist, 0.001)
	var want := Vector3.ZERO
	if fdist > 19.0 * s:
		want = d * speed
	elif fdist < 12.0 * s:
		want = -d * speed * 0.65
	else:
		# Ook binnen de gewenste schootsafstand blijft de elite zijwaarts bewegen.
		want = Vector3(-d.z, 0, d.x) * speed * 0.6 * signf(sin(seed_f + anim * 0.35))
	vel = vel.lerp(want, 1.0 - exp(-dt * 5.0))
	position += vel * dt
	position = g.ground_point(position)
	_rocket_attack(g, g.dpos - position, position.distance_to(g.dpos))


## Een salvo kan afgaan terwijl de kever marcheert, nadert of op afstand blijft.
func _rocket_attack(g: SwarmGame, to: Vector3, dist: float) -> void:
	dir = to / maxf(dist, 0.001)
	if state == 0:
		if timer <= 0.0 and dist < 46.0 * s and dist > 3.0 * s:
			state = 1
			timer2 = 0.9
			g.add_fx(position + Vector3.UP * 0.9 * s, 0.2 * s, 1.8 * s, 0.7, Color(1.0, 0.5, 0.12, 0.75))
			g.play_at("zap", position, 1.3, -3.0)
	elif timer2 <= 0.0:
		state = 0
		timer = randf_range(4.5, 6.0)
		if dist < 50.0 * s and dist > 2.0 * s:
			var side := dir.cross(Vector3.UP).normalized()
			if side.length_squared() < 0.1:
				side = Vector3.RIGHT
			for sign_x: float in [-1.0, 1.0]:
				var mouth := position + Vector3.UP * size * s * 0.8 + side * sign_x * size * s * 0.25
				var shot := (g.dpos - mouth).normalized()
				g.cricket_rocket(mouth, (shot + side * sign_x * 0.07).normalized(), dmg, "elite beetle rocket")
			flash = 0.12


## Het geschut heeft geen baas-status. Zolang de werkmieren nog bouwen kan het niet schieten.
func _twig_aa(g: SwarmGame, dp: Vector3, dist: float) -> void:
	vel = Vector3.ZERO
	var mouth := position + Vector3.UP * size * s * 0.9
	var aim := dp + g.dvel * 0.48 - mouth
	if aim.length_squared() > 0.001:
		dir = aim.normalized()
	if construction_progress < 1.0:
		state = 0
		_aa_burst = 0
		return
	if state == 0:
		if timer <= 0.0 and dist < 48.0 * s and dp.y > 1.0 * s:
			state = 1
			timer2 = 0.72
			_aa_burst = 3
			g.add_fx(mouth, 0.15 * s, 1.25 * s, 0.7, Color(1.0, 0.65, 0.15, 0.8))
			g.play_at("zap", mouth, 1.4, -4.0)
	elif timer2 <= 0.0:
		if dist < 55.0 * s and dp.y > 0.6 * s:
			g.army_seed_shot(mouth, dir, dmg)
			flash = 0.10
		_aa_burst -= 1
		timer2 = 0.19
		if _aa_burst <= 0:
			state = 0
			timer = randf_range(4.0, 6.0)


func _siege_bow(g: SwarmGame) -> void:
	vel = Vector3.ZERO
	if construction_progress < 1.0:
		state = 0
		return
	var harpoon := kind == "harpoon_launcher"
	var mouth := position+Vector3.UP*size*s*0.88
	var distance := mouth.distance_to(g.dpos)
	var projectile_speed := (31.0 if harpoon else 42.0)*s
	var predicted := g.dpos+g.dvel*clampf(distance/projectile_speed,0.0,0.8)
	if state == 0:
		dir = (predicted-mouth).normalized()
		if timer <= 0.0 and distance < 64.0*s and distance > 2.0*s:
			state = 1
			timer2 = 1.35 if harpoon else 0.7
			# Visible charge; aim freezes until launch, allowing an evasive dodge.
			g.add_fx(mouth,0.15*s,1.6*s,timer2,Color("#efaa63"))
			g.play_at("zap",mouth,0.7 if harpoon else 1.5,-5.0)
	elif timer2 <= 0.0:
		state = 0
		timer = 7.5 if harpoon else 4.5
		if distance < 72.0*s:
			g.siege_bolt(mouth,dir,dmg,harpoon)
			flash = 0.14


## Catapult: bouw eerst af, trek de werparm achteruit en werp een explosief zaad.
func _catapult(dt: float, g: SwarmGame, dp: Vector3, dist: float) -> void:
	vel = Vector3.ZERO
	if construction_progress < 1.0:
		return
	var to := dp - position
	dir = to.normalized()
	if state == 0:
		if timer <= 0.0 and dist < 55.0 * s:
			state = 1
			timer2 = 1.15
			g.add_fx(position + Vector3.UP * s, 0.2 * s, 1.8 * s, 1.0, Color(1.0, 0.65, 0.18, 0.75))
	elif timer2 <= 0.0:
		state = 0
		timer = 5.5
		var mouth := position + Vector3.UP * 1.5 * s
		g.catapult_seed(mouth, g.catapult_target(dp), dmg)


func _brood_carrier(dt: float, g: SwarmGame, _dp: Vector3, to: Vector3, dist: float) -> void:
	var direction := to / maxf(dist, 0.001)
	var want := direction * speed if dist > 18.0 * s else (direction.cross(Vector3.UP) * speed * 0.7 - direction * speed * 0.35)
	vel = vel.lerp(want, 1.0 - exp(-dt * 3.0))
	position += vel * dt
	_brood_attack(g, dist)


func _brood_attack(g: SwarmGame, dist: float) -> void:
	if state == 0 and timer <= 0.0 and dist < 42.0 * s:
		state = 1
		timer2 = 0.8
		g.add_fx(position, 0.4 * s, 2.6 * s, 0.75, Color(0.8, 1.0, 0.3, 0.65))
	elif state == 1 and timer2 <= 0.0:
		state = 0
		timer = 8.5
		g.spawn_brood_wedge(self)


func _sniper_spider(g: SwarmGame, dp: Vector3, dist: float) -> void:
	vel = Vector3.ZERO
	if perch != Vector3.INF:
		position = perch + perch_n * 0.03 * s
	var pivot := position + (perch_n if perch_n != Vector3.ZERO else Vector3.UP) * 1.08 * size * s
	if perch != Vector3.INF:
		pivot += perch_t.normalized() * 0.20 * size * s
	var mouth := pivot + dir * 0.83 * size * s
	if state == 0 and timer <= 0.0 and dist < 65.0 * s:
		state = 1
		timer2 = 1.1
		dir = (dp + g.dvel * 0.20 - pivot).normalized()
		mouth = pivot + dir * 0.83 * size * s
		g.warn_line(mouth, mouth + dir * 65.0 * s, 0.12 * s, 1.1, Color(1.0, 0.15, 0.10))
		g.play_at("zap", position, 1.4, -5.0)
	elif state == 1 and timer2 <= 0.0:
		state = 0
		timer = 5.5
		g.enemy_shot(mouth, dir * 66.0 * s, dmg, 0.13 * s)
		g.play_at("launch", mouth, 2.0, -5.0)


## Zwakke plek: plakt op de neus van zijn beest en pulseert zachtjes.
func _follow_nose(dt: float) -> void:
	anim += dt
	if not is_instance_valid(weak_of):
		return
	var nw := weak_of.nose_world()
	position = nw - Vector3(0, radius * 0.5, 0)
	transform.basis = weak_of.transform.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * size * s * (1.0 + 0.18 * sin(anim * 6.0)))
	if flash > 0.0:
		flash -= dt


## Krekel: zit stil op zijn spriet, draait mee met de drone en vuurt om de paar seconden een
## raket. Vlak voor het schieten tjirpt hij en trilt hij (aankondiging).
## state 0 zitten, 1 aanleggen
func _cricket(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	vel = Vector3.ZERO
	if perch != Vector3.INF:
		position = perch + perch_n * 0.03 * s
	dir = to / maxf(dist, 0.001)
	if state == 0:
		if timer <= 0.0 and dist < 48.0 * s and dist > 4.0 * s:
			state = 1
			timer2 = 0.7
			flash = 0.12
			g.play_at("zap", position, 2.2, -6.0)
	else:
		position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * s
		if timer2 <= 0.0:
			state = 0
			timer = randf_range(4.5, 6.5)
			# De raketbuis zit op zijn rug: die wijst van het blad af
			var back := perch_n if perch_n != Vector3.ZERO else Vector3.UP
			var mouth := position + back * 0.55 * size * s + dir * 0.2 * size * s
			g.cricket_rocket(mouth, dir, dmg)


## Reuzenknaagdier: rent op je af en blijft dichtbij. Om de zoveel tijd gaat hij op zijn
## achterpoten staan om te snuffelen (neus hoog = je kunt de zwakke plek goed raken) en
## stampt dan neer met een schokgolf (rode cirkel kondigt het aan).
## state 0 rennen, 1 opstaan/snuffelen
func _rodent(dt: float, g: SwarmGame, dp: Vector3, flat: Vector3, fdist: float) -> void:
	var d := flat / maxf(fdist, 0.001)
	if state == 0:
		var pref := 9.0 * s * size / 9.0
		var want := Vector3.ZERO
		if fdist > pref:
			want = d * speed
		else:
			want = Vector3(-d.z, 0, d.x) * speed * 0.5 * signf(sin(seed_f + anim * 0.25))
		vel = vel.lerp(want, 1.0 - exp(-dt * 3.0))
		vel.y = 0.0
		position += vel * dt
		position = g.ground_point(position)
		if timer2 <= 0.0 and fdist < 30.0 * s:
			state = 1
			timer = 2.4
			dir = d
			var r := radius * 2.4
			g.warn_circle(position, r, 2.4, SwarmBosses.TELL_COL.pulse, func() -> void: g.boss_blast(position, r, dmg * 0.7), self)
			g.play_at("boss", position, 1.6, -4.0)
			g.hud.add_feed("%s rears up: hit its nose!" % display_name())
	else:
		vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 6.0))
		dir = d
		if timer <= 0.0:
			state = 0
			timer2 = randf_range(7.0, 10.0)
	# Op de achterpoten: lijf kantelt, voorkant omhoog
	position = g.ground_point(position) + Vector3.UP*maxf(0.0, sin(_pitch))*0.45*size*s


func _ground_chaser(dt: float, g: SwarmGame, dp: Vector3, flat: Vector3, fdist: float) -> void:
	var small := kind == "ant" or kind == "mite"
	var reach := (3.2 if small else 9.0) * s
	var jump_h := (3.6 if small else 7.0) * s
	if state == 0:
		var d := flat / maxf(fdist, 0.001)
		# Beetje zigzaggen, dan lijkt het een echte mier
		var side := Vector3(-d.z, 0, d.x) * sin(anim * 4.0 + seed_f) * 0.35
		vel = vel.lerp((d + side) * speed, 1.0 - exp(-dt * 6.0))
		vel.y = 0.0
		position += vel * dt
		position = g.ground_point(position)
		if fdist < reach and g.alt(dp) < jump_h and timer <= 0.0:
			# Sprong naar de drone toe
			var h := maxf(dp.y - position.y + 0.4 * s, 0.6 * s)
			var vy := sqrt(2.0 * G * s * h)
			var t_up := vy / (G * s)
			vel = flat / maxf(t_up * 1.4, 0.1) + Vector3.UP * vy
			state = 1
			timer = 1.6 if small else 3.5
			if kind == "queen":
				g.play_at("launch", position, 0.6)
				# Waar hij neerkomt: een rode cirkel die volloopt tot de landing
				var land := position + Vector3(vel.x, 0, vel.z) * (2.0 * vy / (G * s))
				g.warn_circle(Vector3(land.x, 0.0, land.z), 6.0 * s, 2.0 * vy / (G * s), SwarmBosses.TELL_COL.jump)
	else:
		vel.y -= G * s * dt
		position += vel * dt
		if g.alt(position) <= 0.0:
			position = g.ground_point(position)
			state = 0
			if kind == "queen":
				g.shockwave(position, 6.0 * s, dmg * 0.6)
	if kind == "queen" and timer2 <= 0.0:
		timer2 = 6.0
		for k in 4:
			var a := randf() * TAU
			g.spawn_enemy("ant", position + Vector3(cos(a), 0, sin(a)) * 3.0 * s)


func _spitter(dt: float, g: SwarmGame, dp: Vector3, flat: Vector3, fdist: float, dist: float) -> void:
	var pref := (11.0 if kind != "titan" else 15.0) * s
	var d := flat / maxf(fdist, 0.001)
	var want := Vector3.ZERO
	if fdist > pref + 2.0 * s:
		want = d * speed
	elif fdist < pref - 2.0 * s:
		want = -d * speed * 0.8
	else:
		want = Vector3(-d.z, 0, d.x) * speed * 0.6 * signf(sin(seed_f + anim * 0.3))
	vel = vel.lerp(want, 1.0 - exp(-dt * 4.0))
	vel.y = 0.0
	position += vel * dt
	position = g.ground_point(position)
	if not eyes.is_empty():
		_look_eyes(g, dt)
	_spitter_attack(g, dp, d, fdist, dist)


func _spitter_attack(g: SwarmGame, dp: Vector3, d: Vector3, fdist: float, dist: float) -> void:
	if timer <= 0.0 and dist < 40.0 * s:
		var mouth := position + Vector3(0, 0.5 * size * s, 0) + d * 0.5 * size * s
		if kind == "spitter":
			timer = randf_range(2.2, 3.2)
			g.enemy_lob(mouth, dp + g.dvel * 0.9, 1.1, dmg + 4.0, 0.22 * s)
		elif kind == "acidspitter":
			# Zuurbal met aankondiging: waar de groene cirkel volloopt komt een plas zuur
			timer = randf_range(4.0, 5.5)
			var land := g.ground_point(dp + g.dvel * 1.1)
			g.enemy_lob(mouth, land, 1.1, dmg, 0.22 * s)
			g.warn_circle(land, 2.4 * s, 1.1, SwarmBosses.TELL_COL.acid, g.add_pool.bind(land, 2.4 * s, 6.0))
		else:
			timer = 3.0
			flash = 0.12
			for k in (9 if boss else 5):
				var off := Vector3(randf_range(-3, 3), randf_range(-1, 2), randf_range(-3, 3)) * s
				g.enemy_lob(mouth, dp + g.dvel * 1.0 + off, 1.3, dmg * 0.6, 0.4 * s)
			g.play_at("launch", position, 0.5)
		if kind == "titan" and fdist < 8.0 * s and timer2 <= 0.0:
			timer2 = 5.0
			g.shockwave(position, 10.0 * s, dmg * 0.7)


## Twee grote ogen met pupillen op de kop (kever-baas).
func _add_eyes() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 10
	sm.rings = 5
	for sx: float in [-1.0, 1.0]:
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.95, 0.92, 0.85)
		wm.emission_enabled = true
		wm.emission = Color(0.3, 0.28, 0.25)
		var white := MeshInstance3D.new()
		white.mesh = sm
		white.material_override = wm
		var base := Vector3(sx * 0.12, 0.43, -0.52)
		white.position = base
		white.scale = Vector3.ONE * 0.15
		add_child(white)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.02, 0.02, 0.02)
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var pupil := MeshInstance3D.new()
		pupil.mesh = sm
		pupil.material_override = pm
		pupil.scale = Vector3.ONE * 0.06
		add_child(pupil)
		eyes.append([white, pupil, base])


## Pupillen: rustig rondkijken; vlak voor een salvo (timer < 1 s) draaien ze naar de drone,
## worden groot en het oogwit kleurt rood. Dat is de waarschuwing.
func _look_eyes(g: SwarmGame, dt: float) -> void:
	var tell := timer < 1.0
	var target := global_transform.affine_inverse() * g.dpos
	for e: Array in eyes:
		var white: MeshInstance3D = e[0]
		var pupil: MeshInstance3D = e[1]
		var base: Vector3 = e[2]
		var dir: Vector3
		if tell:
			dir = (target - base).normalized()
		else:
			dir = Vector3(sin(anim * 0.9 + seed_f) * 0.6, sin(anim * 1.3) * 0.2, -1.0).normalized()
		var want := base + dir * 0.065
		pupil.position = pupil.position.lerp(want, 1.0 - exp(-dt * (16.0 if tell else 4.0)))
		var ps := 0.075 if tell else 0.055
		pupil.scale = pupil.scale.lerp(Vector3.ONE * ps, 1.0 - exp(-dt * 10.0))
		var wm := white.material_override as StandardMaterial3D
		var red := clampf((1.0 - timer) / 1.0, 0.0, 1.0) if tell else 0.0
		wm.albedo_color = Color(0.95, 0.92, 0.85).lerp(Color(1.0, 0.25, 0.15), red)
		wm.emission = Color(0.3, 0.28, 0.25).lerp(Color(1.0, 0.15, 0.05), red)


## Wasps circle the live generator; dive only when the drone enters their patrol.
func _queen_wasp(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	if not is_instance_valid(queen_guard_home) or queen_guard_home.hp <= 0.0:
		queen_guard_home = null
		_wasp(dt, g, dp, to, dist)
		return
	var home := queen_guard_home.position
	if position.distance_to(home) > 18.0 * s:
		state = 0
		timer = 0.7
	if state != 0:
		_wasp(dt, g, dp, to, dist)
		return
	var a := anim * 1.5 + queen_guard_slot
	var target := home + Vector3(cos(a) * 4.1, 1.5 + sin(a * 2.0) * 0.9, sin(a) * 4.1) * s
	var want := ((target - position) * 3.0).limit_length(speed * 1.6)
	vel = vel.lerp(want, 1.0 - exp(-dt * 5.0))
	position += vel * dt
	if timer <= 0.0 and dist < 8.5 * s and dp.distance_to(home) < 12.0 * s:
		state = 1
		timer = 0.48


func queen_shield(active: bool) -> void:
	shielded = active
	if not active:
		if is_instance_valid(_shield_node):
			_shield_node.queue_free()
			_shield_node = null
		return
	if is_instance_valid(_shield_node):
		return
	_shield_node = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	_shield_node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.12, 0.75, 1.0, 0.20)
	_shield_node.material_override = mat
	_shield_node.position = Vector3(0, 0.46, 0)
	_shield_node.scale = Vector3(1.75, 1.45, 2.45)
	_shield_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shield_node)


func queen_enrage(g: SwarmGame) -> void:
	queen_phase = 3
	queen_rage_t = 1.35
	anchored = false
	air = true
	state = 0
	timer = 0.0
	timer2 = 0.0
	vel = Vector3.ZERO
	stun_t = 0.0
	slow_t = 0.0
	emp_fall_t = 0.0
	_attach_wings(SwarmMeshes.parts(kind).rage_wings)
	for wing in wings:
		wing.scale = Vector3.ONE * 0.03
	_tint(Color(1.0, 0.38, 0.16))
	g.add_fx(position + Vector3.UP * radius * 0.5, 1.0 * s, radius * 2.6, 1.1, Color(1.0, 0.18, 0.06, 0.7))
	g.play_at("boss", position, 0.65)
	g.add_shake(0.3)


func queen_mouth() -> Vector3:
	return position + transform.basis * Vector3(0, 0.32, -1.15)


func _queen_larva(dt: float, g: SwarmGame) -> void:
	var target := g.dpos
	var center := position + Vector3.UP * radius * 0.45
	if queen_phase < 3:
		vel = Vector3.ZERO
		dir = (target - center).normalized()
		if timer <= 0.0 and center.distance_to(target) < 85.0 * s:
			timer = (2.05 if g.diff == 0 else 1.25) if queen_phase != 1 else (2.4 if g.diff == 0 else 1.6)
			_orient(1.0)
			var mouth := queen_mouth()
			var flight := clampf(mouth.distance_to(target) / (26.0 * s), 0.50, 1.7)
			var side := dir.cross(Vector3.UP).normalized()
			for i in (2 if g.diff == 0 else 3):
				var offset := side * float(i - 1) * 1.35 * s
				g.enemy_lob(mouth, target + g.dvel.limit_length(22.0 * s) * flight * 0.55 + offset, flight, dmg * 0.65, 0.46 * s)
			queen_mouth_open = 1.0
			g.play_at("launch", mouth, 0.74)
		return
	if queen_rage_t > 0.0:
		queen_rage_t = maxf(0.0, queen_rage_t - dt)
		position.y += dt * 5.5 * s
		for wing in wings:
			wing.scale = Vector3.ONE * maxf(0.03, 1.0 - queen_rage_t / 1.35)
		dir = (target - center).normalized()
		return
	match state:
		0:
			var to := target - center
			dir = to.normalized()
			vel = vel.lerp(dir * (9.0 if g.diff == 0 else 13.0) * s, 1.0 - exp(-dt * 3.0))
			position += vel * dt
			if timer <= 0.0 and to.length() < 36.0 * s:
				state = 1
				timer = 1.1 if g.diff == 0 else 0.78
				dir = (target + g.dvel.limit_length(20.0 * s) * 0.18 - center).normalized()
				g.add_fx(center, radius * 0.7, radius * 1.65, timer, Color(1.0, 0.16, 0.04, 0.7))
				_orient(1.0)
				g.play_at("boss", center, 0.86)
		1:
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 12.0))
			position += vel * dt
			if timer <= 0.0:
				state = 2
				timer = 1.15 if g.diff == 0 else 1.35
				_orient(1.0)
				g.play_at("launch", queen_mouth(), 0.45)
		2:
			var old_mouth := queen_mouth()
			vel = dir * (26.0 if g.diff == 0 else 35.0) * s
			position = g.keep_above(position + vel * dt, 0.4 * size * s)
			_orient(1.0)
			var new_mouth := queen_mouth()
			var relative_old := old_mouth - (g.dpos - g.dvel * dt)
			var relative_new := new_mouth - g.dpos
			if Geometry3D.get_closest_point_to_segment(Vector3.ZERO, relative_old, relative_new).length() < 2.15 * s:
				g.queen_devour()
				return
			if timer <= 0.0:
				state = 3
				timer = 1.8 if g.diff == 0 else 1.15
		3:
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 4.0))
			position += vel * dt
			if timer <= 0.0:
				state = 0
				timer = 0.5


func _wasp(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	match state:
		0:  # aanvliegen
			var want := to / maxf(dist, 0.001) * speed + Vector3(0, sin(anim * 2.0 + seed_f), 0) * speed * 0.3
			vel = vel.lerp(want, 1.0 - exp(-dt * 3.0))
			position += vel * dt
			if dist < 7.0 * s and timer <= 0.0:
				state = 1
				timer = 0.45
		1:  # even stil hangen en trillen: je ziet hem aankomen
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 8.0))
			position += vel * dt + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.02 * s
			dir = ((dp + g.dvel * 0.25) - position).normalized()
			if timer <= 0.0:
				state = 2
				timer = 0.7
				g.play_at("launch", position, 1.6)
		2:  # duiken
			vel = dir * speed * 3.6
			position += vel * dt
			if timer <= 0.0:
				state = 3
				timer = 1.4
		3:  # bijkomen
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 2.0))
			position += vel * dt
			if timer <= 0.0:
				state = 0
				timer = randf_range(0.5, 1.5)


func _dragonfly(dt: float, dp: Vector3, to: Vector3, dist: float) -> void:
	if state == 0:
		# Cirkelen rond de drone
		var a := anim * 1.3 + seed_f
		var target := dp + Vector3(cos(a), sin(anim * 0.8 + seed_f) * 0.35, sin(a)) * 6.0 * s
		var want := (target - position).normalized() * speed
		vel = vel.lerp(want, 1.0 - exp(-dt * 2.0))
		position += vel * dt
		if timer <= 0.0 and dist < 12.0 * s:
			state = 1
			timer = 0.9
			dir = to / maxf(dist, 0.001)
	else:
		vel = vel.lerp(dir * speed * 1.7, 1.0 - exp(-dt * 6.0))
		position += vel * dt
		if timer <= 0.0:
			state = 0
			timer = randf_range(2.5, 4.0)


func _mother(dt: float, g: SwarmGame, dp: Vector3, to: Vector3, dist: float) -> void:
	if state == 0:
		var a := anim * 0.4 + seed_f
		var target := dp + Vector3(cos(a) * 12.0, 4.0, sin(a) * 12.0) * s
		vel = vel.lerp((target - position).limit_length(speed * 1.5), 1.0 - exp(-dt * 1.5))
		position += vel * dt
		if timer <= 0.0:
			timer = 2.6
			# Waaier van angels
			var d := to / maxf(dist, 0.001)
			var right := d.cross(Vector3.UP).normalized()
			for k in 5:
				var dd := (d + right * (k - 2) * 0.12).normalized()
				g.enemy_shot(position + d * 1.4 * s, dd * 13.0 * s, dmg * 0.55, 0.18 * s)
			g.play_at("launch", position, 1.2)
		if timer2 <= 0.0:
			timer2 = 9.0
			state = 1
			dir = ((dp + g.dvel * 0.4) - position).normalized()
			timer = 2.0
			# Eerst even stil met een streep die laat zien waar hij heen duikt
			_hold = 0.8
			g.warn_line(position, position + dir * speed * 3.2 * 1.2, 1.4 * s, 0.8, SwarmBosses.TELL_COL.dash)
	else:
		vel = dir * speed * 3.2
		position += vel * dt
		if timer <= 0.0:
			state = 0
			timer = 1.5


## Springspin: sluipt in korte schokjes dichterbij (zijwaarts, zoals echte springspinnen),
## duikt dan even in elkaar (zo zie je hem aankomen) en springt naar waar de drone straks is.
## state 0 sluipen, 1 in de lucht, 2 inzakken, 3 bijkomen
func _jumper(dt: float, g: SwarmGame, dp: Vector3, flat: Vector3, fdist: float) -> void:
	var d := flat / maxf(fdist, 0.001)
	match state:
		0:
			# Schokjes: 0,35 s lopen, 0,25 s stilstaan en loeren
			var cyc := fmod(anim + seed_f, 0.6)
			var want := Vector3.ZERO
			if cyc < 0.35:
				var side := Vector3(-d.z, 0, d.x) * (0.9 if fmod(seed_f + floorf((anim + seed_f) / 1.8), 2.0) < 1.0 else -0.9)
				want = (d + side * (0.6 if fdist < 14.0 * s else 0.2)).normalized() * speed * 1.4
			vel = vel.lerp(want, 1.0 - exp(-dt * 14.0))
			vel.y = 0.0
			position += vel * dt
			position = g.ground_point(position)
			if fdist < 11.0 * s and g.alt(dp) < 12.0 * s and timer <= 0.0:
				state = 2
				timer = 0.5
				g.play_at("hit", position, 0.5, -4.0)
		2:
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 12.0))
			position += vel * dt
			dir = d
			if timer <= 0.0:
				# Ballistische sprong naar de voorspelde plek van de drone
				var t_air := clampf(fdist / (13.0 * s), 0.45, 1.0)
				var target := dp + g.dvel * t_air * 0.8 + Vector3(0, 0.1 * s, 0)
				vel = (target - position) / t_air + Vector3(0, 0.5 * G * s * t_air, 0)
				state = 1
				timer = 2.2
				g.play_at("launch", position, 1.8, -2.0)
		1:
			vel.y -= G * s * dt
			position += vel * dt
			if g.alt(position) <= 0.0 and vel.y < 0.0:
				position = g.ground_point(position)
				vel = Vector3(vel.x, 0, vel.z) * 0.3
				state = 3
				timer2 = 0.7
		3:
			vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 6.0))
			position += vel * dt
			if timer2 <= 0.0:
				state = 0
				timer = randf_range(1.2, 2.2)


## Webspin: blijft op afstand en schiet om de paar seconden een web dwars door je vliegroute.
## state 0 lopen, 1 opstaan en spinnen
func _weaver(dt: float, g: SwarmGame, dp: Vector3, flat: Vector3, fdist: float) -> void:
	var d := flat / maxf(fdist, 0.001)
	if state == 0:
		var pref := 15.0 * s
		var want := Vector3.ZERO
		if fdist > pref + 3.0 * s:
			want = d * speed
		elif fdist < pref - 3.0 * s:
			want = -d * speed
		else:
			want = Vector3(-d.z, 0, d.x) * speed * 0.5 * signf(sin(seed_f + anim * 0.2))
		vel = vel.lerp(want, 1.0 - exp(-dt * 3.0))
		vel.y = 0.0
		position += vel * dt
		position = g.ground_point(position)
		if timer <= 0.0 and fdist < 30.0 * s:
			state = 1
			timer2 = 0.8
			dir = d
	else:
		vel = vel.lerp(Vector3.ZERO, 1.0 - exp(-dt * 8.0))
		position += vel * dt
		if timer2 <= 0.0:
			state = 0
			timer = randf_range(10.0, 14.0)
			var butt := position + Vector3(0, 0.9 * size * s, 0) - d * 0.3 * size * s
			g.shoot_web(butt)


func _orient(dt: float) -> void:
	if kind in ["cricket", "sniper_spider", "trap_spider", "larva_generator"] and perch_n != Vector3.ZERO:
		# Hangt verticaal tegen de spriet: buik tegen het blad, kop omhoog langs de spriet
		var yax := perch_n
		var zax := -(perch_t - yax * perch_t.dot(yax)).normalized()
		var xax := yax.cross(zax).normalized()
		transform.basis = Basis(xax, yax, zax) * Basis.from_scale(Vector3.ONE * size * s)
		if kind == "sniper_spider" and is_instance_valid(cannon_pivot):
			var local_dir := (transform.basis.inverse() * dir).normalized()
			if local_dir.length_squared() > 0.01:
				var up := Vector3.RIGHT if absf(local_dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
				cannon_pivot.basis = Basis.looking_at(local_dir, up)
		return
	var v := vel
	if (kind in ["wasp", "elite_wasp"] and state == 1) or (kind == "jumper" and state == 2) or (kind == "weaver" and state == 1) \
			or kind in ["cricket", "rocket_beetle", "twig_aa", "ant_catapult", "crossbow", "harpoon_launcher", "castle_turret", "siege_laser", "queen_larva"] or (kind in RODENTS and state == 1):
		v = dir
	var hl := Vector2(v.x, v.z).length()
	if hl > 0.02 * s:
		var target_yaw := atan2(-v.x, -v.z)
		_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-dt * 8.0))
	var target_pitch := 0.0
	if air or (state == 1 and kind in ["ant", "queen", "mite", "jumper"]):
		target_pitch = clampf(atan2(v.y, maxf(hl, 0.001)), -0.7, 0.7)
	elif kind == "weaver" and state == 1:
		target_pitch = 0.35
	elif kind in RODENTS and state == 1:
		target_pitch = 0.6
	_pitch = lerpf(_pitch, target_pitch, 1.0 - exp(-dt * 6.0))
	transform.basis = Basis.from_euler(Vector3(_pitch, _yaw, 0)) * Basis.from_scale(Vector3.ONE * size * s)
	if is_instance_valid(cannon_pivot):
		if kind == "ant_catapult":
			cannon_pivot.rotation.x = lerpf(cannon_pivot.rotation.x, -0.85 if state == 1 else 0.65, 1.0 - exp(-dt * (4.0 if state == 1 else 16.0)))
		else:
			cannon_pivot.rotation.x = clampf(atan2(dir.y, maxf(Vector2(dir.x, dir.z).length(), 0.001)), -0.15, 1.25)


func _animate(dt: float) -> void:
	if kind == "queen_larva":
		var pulse := sin(anim * (15.0 if queen_phase == 3 else 2.2))
		body.scale = Vector3(1.0 + 0.035 * pulse, 1.0 + 0.05 * pulse, 1.0)
		queen_mouth_open = move_toward(queen_mouth_open, 1.0 if queen_phase == 3 and state in [1, 2] else 0.0, dt * 4.0)
		for j in jaws.size():
			jaws[j].rotation.y = -jaw_side[j] * queen_mouth_open * 0.95
		if is_instance_valid(_shield_node):
			_shield_node.scale = Vector3(1.75, 1.45, 2.45) * (1.0 + 0.025 * sin(anim * 10.0))
	if not legs.is_empty():
		_walk(dt)
	if _ff_glow != null:
		_ff_glow.scale = Vector3.ONE * (0.24 + 0.12 * (0.5 + 0.5 * sin(anim * 5.0 + seed_f)))
	if wings.size() == 2:
		var f := 55.0 if kind == "fly" or kind == "firefly" else (38.0 if kind != "mother" else 20.0)
		var amp := 0.9
		if kind == "butterfly":
			f = 7.0
			amp = 1.15
		elif kind == "queen_larva":
			f = 93.0
			amp = 1.18
		elif kind in ["brood_carrier", "baby_beetle", "flying_ant", "elite_wasp"]:
			f = 57.0 if kind == "brood_carrier" else 68.0
			amp = 1.18
		var w := sin(anim * f) * amp
		wings[0].rotation.z = w
		wings[1].rotation.z = -w
		if kind in ["brood_carrier", "baby_beetle", "flying_ant"]:
			var sweep := cos(anim * f) * 0.18
			wings[0].rotation.y = sweep
			wings[1].rotation.y = -sweep


## Looppas: de poten bewegen om-en-om in twee groepen (driepootgang bij insecten, vierpoot
## bij spinnen). Een poot zwaait naar voren terwijl hij omhoog komt, en duwt dan op de grond
## naar achteren. Lijf deint mee, het achterlijf zwiept.
func _walk(dt: float) -> void:
	claw_anim = maxf(0.0, claw_anim - dt)
	if air:
		# Wings provide lift; legs stay curled under the body instead of stepping.
		var flutter := sin(anim * 9.0 + seed_f) * 0.025
		for i in legs.size():
			var info: Dictionary = leg_info[i]
			if info.has("flight_mesh") and legs[i].mesh != info.flight_mesh:
				legs[i].mesh = info.flight_mesh
			legs[i].rotation = Vector3(flutter, 0.0, float(info.side) * 0.04)
		body.position.y = 0.0
		body.rotation = Vector3.ZERO
		if abdomen != null:
			abdomen.position = _abd_base
			abdomen.rotation = Vector3(-0.09 + flutter, 0.0, 0.0)
		return
	var gp: Array = GAIT.get(kind, [12.0, 0.35, 0.35])
	var hv := Vector2(vel.x, vel.z).length() / maxf(speed, 0.001)
	var airborne := state == 1 and (kind == "ant" or kind == "queen" or kind == "jumper" or kind == "mite")
	var moving := 0.0 if airborne else clampf(hv, 0.0, 1.6)
	gait += dt * float(gp[0]) * maxf(moving, 0.0)
	var swing := float(gp[1]) * clampf(moving * 1.4, 0.0, 1.0)
	var lift := float(gp[2]) * clampf(moving * 1.4, 0.0, 1.0)
	_jump_pose = move_toward(_jump_pose, 1.0 if airborne else 0.0, dt * (10.0 if airborne else 8.0))
	var crouch := kind == "jumper" and state == 2
	var rearing := kind == "weaver" and state == 1
	for i in legs.size():
		var L: Dictionary = leg_info[i]
		var side: float = L.side
		var k: int = L.k
		var r := Vector3.ZERO
		if L.has("jump_meshes"):
			var poses: Array = L.jump_meshes
			var pose := clampi(roundi(_jump_pose * float(poses.size() - 1)), 0, poses.size() - 1)
			if legs[i].mesh != poses[pose]:
				legs[i].mesh = poses[pose]
		if airborne:
			# Extended joint poses already point the front legs forward and rear legs back.
			# During descent rotate them slightly down to brace for landing.
			var landing := clampf(-vel.y / (5.0 * s), 0.0, 1.0)
			r = Vector3(0.10 * landing, 0.0, -side * 0.20 * landing)
		elif crouch:
			r = Vector3(0, 0, -side * 0.28 + sin(anim * 40.0 + i) * 0.03)
		elif claw_anim > 0.0 and k == 0 and side > 0.0:
			# Rechtervoorpoot: 0,55 s hoog opheffen, dan in 0,3 s omlaag meppen
			var up_k := clampf((0.85 - claw_anim) / 0.2, 0.0, 1.0) if claw_anim > 0.3 else clampf(claw_anim / 0.3, 0.0, 1.0)
			r = Vector3(1.7 * up_k, 0.0, 0.5 * up_k * side)
		elif rearing and k == 0:
			# Voorpoten omhoog terwijl hij spint
			r = Vector3(0, 0.4 * side, side * (0.9 + sin(anim * 9.0) * 0.15))
		else:
			var ph := gait + (PI if L.grp else 0.0)
			var f := cos(ph) * swing
			var up := maxf(0.0, -sin(ph)) * lift
			if moving < 0.05:
				# Stilstaan: af en toe een pootje bijtrekken
				up = maxf(0.0, sin(anim * 3.0 + i * 1.7 + seed_f) - 0.85) * 1.5
			r = Vector3(0, f * side, up * side)
		legs[i].rotation = legs[i].rotation.lerp(r, 1.0 - exp(-dt * 22.0)) if airborne or _jump_pose > 0.0 else r
	# Lijf deint mee met elke stap, en zwaait een beetje heen en weer
	var bob := absf(sin(gait)) * 0.025 * clampf(moving, 0.0, 1.0)
	var by := bob
	if crouch:
		by = -0.07
	elif airborne:
		by = 0.02
	body.position.y = by
	body.rotation = Vector3(-0.25 if rearing else 0.0, sin(gait * 0.5) * 0.05 * moving, sin(gait) * 0.03 * moving)
	if not jaws.is_empty():
		# Sprong (of aanloop/opsteigeren): kaken wijd open; anders rustig knabbelen
		var want := 1.0 if (airborne or crouch or rearing) else 0.12 + 0.1 * maxf(0.0, sin(anim * 7.0 + seed_f))
		_jaw_open = lerpf(_jaw_open, want, 1.0 - exp(-dt * (14.0 if want > _jaw_open else 6.0)))
		for j in jaws.size():
			var sd := jaw_side[j]
			jaws[j].rotation = Vector3(-0.35 * _jaw_open, -sd * (1.05 * _jaw_open - 0.1), 0.0)
	if abdomen != null:
		abdomen.position = _abd_base + Vector3(0, by, 0)
		var sway := sin(gait * 0.5 + 0.8) * 0.12 * clampf(moving, 0.0, 1.0)
		var pulse := sin(anim * (3.0 if kind != "weaver" else 1.5)) * 0.03
		abdomen.rotation = Vector3(pulse + (0.35 if rearing else 0.0) + (-0.2 if airborne else 0.0), sway, 0)


## The mouth is visual-only terrain; climb through it, then resume normal AI.
func begin_emergence(mouth: Vector3, outward: Vector3, delay: float = 0.0) -> void:
	_emergence_mouth = mouth
	_emergence_dir = Vector3(outward.x, 0, outward.z).normalized()
	if _emergence_dir.length_squared() < 0.01:
		_emergence_dir = Vector3.FORWARD
	_emergence_duration = 0.74 if air else 0.52
	_emergence_depth = maxf(0.45 * s, size * s * 0.75)
	emergence_t = _emergence_duration + maxf(0.0, delay)
	state = 0
	_jump_pose = 0.0
	visible = false
	position = mouth - Vector3.UP * _emergence_depth
	vel = _emergence_dir * speed
	_orient(1.0)


func _update_emergence(dt: float, g: SwarmGame) -> void:
	emergence_t = maxf(0.0, emergence_t - dt)
	if emergence_t > _emergence_duration:
		return
	if not visible:
		visible = true
		for i in 4:
			g.dirt(_emergence_mouth, 1.1 * s)
	var t := clampf(1.0 - emergence_t / _emergence_duration, 0.0, 1.0)
	var rise := smoothstep(0.0, 1.0, t)
	var out := smoothstep(0.30, 1.0, t)
	var height := maxf(1.45 * s, size * s * 0.85) if air else 0.0
	position = _emergence_mouth + _emergence_dir * (1.25 * s * out) + Vector3.UP * lerpf(-_emergence_depth, height, rise)
	anim += dt
	vel = _emergence_dir * maxf(speed, 1.0 * s) + Vector3.UP * (height / _emergence_duration if air else 0.0)
	_orient(dt)
	_animate(dt)
	if emergence_t <= 0.0 and not air:
		position = g.ground_point(position)


# ================================================================== eindbaas-varianten

## Maak van dit beest een eindbaas uit SwarmBosses: naam, kleur, grootte en trucs.
func make_boss(v: Dictionary) -> void:
	var hp_ratio := hp / float(STATS[kind][3])
	boss = true
	title = String(v.name)
	traits = (v.traits as Array).duplicate()
	minion = String(v.minion)
	var k := float(v.size)
	size *= k
	radius *= k
	hp = 320.0 * float(v.hp) * hp_ratio
	max_hp = hp
	speed *= float(v.spd)
	dmg = maxf(dmg, 18.0)
	xp = maxi(xp, 50)
	points = maxi(points, 4000)
	for L in legs:
		L.visibility_range_end = 0.0
		L.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if v.tint != null:
		_tint(v.tint)
	var first := 3.0
	for t: String in traits:
		_tt[t] = first + randf_range(0.0, 2.0)
		first += 1.5
	if kind == "titan":
		_add_eyes()
	if "orbit" in traits:
		for i in 3:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = (v.tint if v.tint != null else Color(1.0, 0.6, 0.3)).lightened(0.3)
			mi.material_override = m
			mi.top_level = true
			add_child(mi)
			_orbs.append(mi)


func _tint(col: Color) -> void:
	_tint_mat = SwarmMeshes.body_mat().duplicate() as StandardMaterial3D
	_tint_mat.albedo_color = col.lerp(Color.WHITE, 0.15) * 1.25
	for mi: MeshInstance3D in [body, abdomen]:
		if mi != null:
			mi.set_surface_override_material(0, _tint_mat)
	for L in legs:
		L.set_surface_override_material(0, _tint_mat)


## Baas-entree starten: grondbazen graven zich naar boven, vliegende bazen duiken uit de lucht.
func start_entry(g: SwarmGame, dur: float) -> void:
	entry_t = dur
	_entry_dur = dur
	_entry_end = position
	var up := g.up_at(position)
	_entry_off = up * (28.0 * s if air else -radius * 3.2)
	position = _entry_end + _entry_off
	if not air:
		g.warn_circle(g.ground_point(_entry_end), radius * 2.4, dur * 0.6, Color(1.0, 0.3, 0.2))


func _entry(dt: float, g: SwarmGame) -> void:
	entry_t -= dt
	anim += dt
	var k := clampf(1.0 - entry_t / _entry_dur, 0.0, 1.0)
	# Eerst rommelt de grond, dan schiet hij omhoog (of zakt hij met een klap neer)
	var e := k * k * (3.0 - 2.0 * k)
	if not air:
		e = clampf((k - 0.35) / 0.65, 0.0, 1.0)
		e = 1.0 - pow(1.0 - e, 3.0)
		if randf() < 0.9:
			g.dirt(g.ground_point(_entry_end), radius * 1.6)
		g.add_shake(0.06)
		_jaw_open = 1.0
	position = _entry_end + _entry_off * (1.0 - e)
	_animate(dt)
	if entry_t <= 0.0:
		entry_t = 0.0
		position = _entry_end
		g.boss_roar(self, true)


## Een treffer: voor regen (wacht even) en schild.
## Onder de grond naar de drone toe; na 1,6 s een waarschuwingscirkel, dan omhoog springen.
func _burrow(dt: float, g: SwarmGame) -> void:
	_burrow_t -= dt
	var target := g.ground_point(g.dpos)
	if _burrow_t > 1.0:
		var to := target - position
		to.y = 0.0
		position += to.limit_length(speed * 2.5 * dt)
		if randf() < 0.6:
			g.dirt(position, radius)
	elif not _burrow_warned:
		_burrow_warned = true
		g.warn_circle(position, radius * 2.2, 1.0, Color(1.0, 0.3, 0.2), func() -> void: g.burrow_up(self), self)
	if _burrow_t <= 0.0:
		_burrow_t = 0.0


func on_hit() -> void:
	_since_hit = 0.0


## Nieuwe truc erbij (fase-baas): eerste keer na 1,5-3,5 s.
func add_trait(t: String) -> void:
	if t in traits:
		return
	traits.append(t)
	_tt[t] = 1.5 + randf_range(0.0, 2.0)


## Woedefase: sneller, korte cooldowns, rood aangelopen.
func stage_rage(g: SwarmGame) -> void:
	if not _frenzy:
		_frenzy = true
		speed *= 1.45
	for t: String in _tt:
		_tt[t] = minf(float(_tt[t]), 1.5)
	if _tint_mat == null:
		_tint(Color(1.0, 0.3, 0.25))
	else:
		_tint_mat.albedo_color = _tint_mat.albedo_color.lerp(Color(1.6, 0.3, 0.25), 0.6)
	g.add_fx(position + Vector3.UP * radius * 0.5, 1.0 * s, radius * 3.0, 1.1, Color(1.0, 0.18, 0.06, 0.7))
	g.play_at("boss", position, 0.7)
	g.add_shake(0.35)


func _tick_traits(dt: float, g: SwarmGame) -> void:
	_since_hit += dt
	var dp := g.dpos
	# Doorlopende trucs
	if "regen" in traits and _since_hit > 3.0 and hp < max_hp:
		hp = minf(max_hp, hp + max_hp * 0.012 * dt)
		if fmod(anim, 0.5) < dt:
			g.add_fx(position + Vector3(0, radius, 0), 0.2 * s, radius * 1.2, 0.4, Color(0.4, 1.0, 0.5, 0.5))
	if "frenzy" in traits and not _frenzy and hp < max_hp * 0.4:
		_frenzy = true
		speed *= 1.6
		for t: String in _tt:
			_tt[t] = minf(float(_tt[t]), 1.5)
		if _tint_mat == null:
			_tint(Color(1.0, 0.3, 0.25))
		else:
			_tint_mat.albedo_color = _tint_mat.albedo_color.lerp(Color(1.6, 0.3, 0.25), 0.6)
		g.hud.add_feed("%s is enraged!" % display_name())
		g.play_at("boss", position, 1.4)
	if _shield_t > 0.0:
		_shield_t -= dt
		if _shield_node != null:
			_shield_node.scale = Vector3.ONE * (1.0 + 0.04 * sin(anim * 9.0))
		if _shield_t <= 0.0:
			shielded = false
			if _shield_node != null:
				_shield_node.queue_free()
				_shield_node = null
	if not _orbs.is_empty():
		_orb_cd -= dt
		var c := position + Vector3(0, radius * 0.8, 0)
		for i in _orbs.size():
			var a := anim * 1.6 + i * TAU / _orbs.size()
			var p := c + Vector3(cos(a), 0.25 * sin(a * 2.0), sin(a)) * radius * 2.6
			_orbs[i].global_position = p
			_orbs[i].scale = Vector3.ONE * 0.9 * s
			if _orb_cd <= 0.0 and p.distance_to(dp) < 0.9 * s:
				_orb_cd = 0.8
				g.hurt(dmg * 0.6, display_name().to_lower() + " orb", dp - p)
	# Trucs met een timer
	var mult := 0.7 if _frenzy else 1.0
	for t: String in _tt.keys():
		_tt[t] = float(_tt[t]) - dt
		if float(_tt[t]) > 0.0 or _dash_t > 0.0 or _hold > 0.0:
			continue
		_fire_trait(t, g)
		_tt[t] = float({"pulse": 7.0, "acid": 4.5, "dash": 6.0, "brood": 9.0, "nova": 5.5, "mines": 7.0, "teleport": 9.0,
			"shield": 12.0, "meteor": 8.0, "acorns": 6.0, "web": 6.0, "lightning": 6.5, "stingers": 6.0, "claw": 4.0, "scream": 14.0, "burrow": 16.0, "dust": 5.0}.get(t, 999.0)) * mult


func _fire_trait(t: String, g: SwarmGame) -> void:
	var dp := g.dpos
	var col: Color = SwarmBosses.TELL_COL.get(t, Color(1, 0.3, 0.3))
	match t:
		"pulse":
			var r := (5.0 + radius / s * 1.6) * s
			_hold = 1.3
			flash = 0.1
			g.warn_circle(position, r, 1.3, col, func() -> void: g.boss_blast(position, r, dmg), self)
		"acid":
			var target := g.ground_point(dp + g.dvel * 0.6)
			var from := position + Vector3(0, radius, 0)
			g.enemy_lob(from, target, 1.0, dmg * 0.4, 0.35 * s)
			g.warn_circle(target, 2.8 * s, 1.0, col, g.add_pool.bind(target, 2.8 * s, 7.0))
			g.play_at("launch", position, 0.8)
		"dust":
			_hold = 0.4
			g.boss_dust(self)
		"claw":
			# Klauwslag: alleen als je dichtbij genoeg bent; even opheffen (rood) en dan meppen
			if position.distance_to(dp) > radius * 3.2:
				return
			_hold = 0.55
			flash = 0.1
			claw_anim = 0.85
			g.claw_tell(self)
		"scream":
			_hold = 1.2
			flash = 0.2
			g.boss_scream(self)
		"burrow":
			_burrow_t = 2.6
			_burrow_warned = false
			g.burrow_down(self)
		"stingers":
			_hold = 0.5
			flash = 0.1
			g.boss_stingers(self)
		"dash":
			var d := dp - position
			if not air:
				d.y = 0.0
			var L := d.length() + 8.0 * s
			var dir_n := d.normalized()
			var start := position
			_hold = 0.9
			g.warn_line(start + Vector3(0, 0.1 * s, 0), start + dir_n * L, radius * 1.6, 0.9, col,
				func() -> void:
					_dash_t = 0.55
					_dash_v = dir_n * L / 0.55
					g.play_at("launch", position, 0.7))
		"brood":
			var kind_m := minion if minion != "" else ("fly" if air else "ant")
			for i in 3:
				var a := randf() * TAU
				g.spawn_enemy(kind_m, position + Vector3(cos(a), 0, sin(a)) * (radius + 1.5 * s))
			g.add_fx(position, 0.3 * s, radius * 2.0, 0.4, Color(0.8, 1.0, 0.5, 0.6))
		"nova":
			_hold = 0.6
			g.warn_circle(position, radius * 1.8, 0.6, col, func() -> void: g.boss_nova(self), self)
		"mines":
			for i in 3:
				var a := randf() * TAU
				var p := g.ground_point(dp) + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 6.0) * s
				g.warn_circle(p, 3.2 * s, 1.6 + i * 0.25, col, g.boss_blast.bind(p, 3.2 * s, dmg * 0.8))
		"teleport":
			var a := randf() * TAU
			var target := g.ground_point(dp) + Vector3(cos(a), 0, sin(a)) * 8.0 * s
			if air:
				target.y = position.y
			g.warn_circle(g.ground_point(target), radius * 1.8, 1.0, col, func() -> void:
				g.add_fx(position, 0.3 * s, radius * 2.0, 0.35, Color(0.75, 0.35, 1.0, 0.8))
				position = target
				g.add_fx(position, 0.3 * s, radius * 2.5, 0.45, Color(0.75, 0.35, 1.0, 0.8))
				g.play_at("zap", position, 0.5))
		"shield":
			_shield_t = 3.5
			shielded = true
			if _shield_node == null:
				_shield_node = MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.5
				sm.height = 1.0
				_shield_node.mesh = sm
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.albedo_color = Color(0.4, 0.8, 1.0, 0.3)
				_shield_node.material_override = m
				_shield_node.position = Vector3(0, 0.45, 0)
				add_child(_shield_node)
			g.play_at("levelup", position, 0.7)
		"meteor", "acorns":
			for i in 4:
				var p := g.ground_point(dp + g.dvel * 0.8) if i == 0 else g.ground_point(dp) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(3.0, 8.0) * s
				g.warn_circle(p, 2.6 * s, 1.4 + i * 0.2, col, g.boss_meteor.bind(p, 2.6 * s, dmg * 0.8))
		"web":
			g.shoot_web(position + Vector3(0, radius * 1.2, 0))
		"lightning":
			var from := position + Vector3(0, radius * 1.2, 0)
			var to := dp + g.dvel * 0.3
			var end := to + (to - from).normalized() * 6.0 * s
			_hold = 0.8
			g.warn_line(from, end, 1.2 * s, 0.8, col, g.boss_zap.bind(from, end, dmg * 0.8))
