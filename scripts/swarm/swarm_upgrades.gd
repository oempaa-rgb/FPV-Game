class_name SwarmUpgrades
extends RefCounted
## Alle wapens en upgrades van de zwerm-survival, met per level wat ze doen.
## Wapens vuren vanzelf; jij stuurt alleen de drone (de Pulslaser schiet waar je camera heen kijkt).

const MAX_WEAPONS := 5
const MAX_PASSIVES := 4

const WEAPONS := {
	"blaster": {name = "Pulse Laser", color = Color(0.3, 0.9, 1.0), cap = 5,
		info = "Fires straight ahead, where your camera looks. A little aim assist.",
		lv = ["", "+1 damage", "2 lasers at once", "+35% fire rate", "3 lasers, shots pierce 1 enemy"]},
	"smart": {name = "Seeker (auto-aim)", color = Color(1.0, 0.85, 0.2), cap = 5,
		info = "Auto-aims inside the yellow circle. Incoming enemy projectiles take priority and can be shot down.",
		lv = ["", "+30% fire rate", "bigger aim circle", "+2 damage", "2 targets at once, even bigger circle"]},
	"tractor": {name = "Magnet Clamp", color = Color(0.35, 0.75, 1.0), cap = 5,
		info = "Every few seconds it grabs 2 enemies (preferably ones you can see) and smashes them together. Boom!",
		lv = ["", "more often", "bigger explosion", "+60% damage", "2 pairs at once"]},
	"missiles": {name = "Missiles", color = Color(1.0, 0.3, 0.3), cap = 5,
		info = "Heat-seeking rockets automatically focus bosses, even behind you. Hotter rockets/targets cause more damage. Each missile has a 20% chance to veer off and miss. A full salvo hitting the same boss stuns it. Each salvo deals up to 40% of a boss\'s maximum HP.",
		lv = ["", "+1 missile", "+50% damage", "more often", "+2 missiles"]},
	"blades": {name = "Overcharge", color = Color(0.55, 0.85, 1.0), cap = 5,
		info = "16 enemy souls charge a 10-point shield for 5 seconds. When it breaks or expires, purple shockwaves and huge branching chain lightning erupt. Its own lightning cannot recharge it.",
		lv = ["", "14 kills, 12 shield, more jumps", "12 kills, 15 shield, more damage", "10 kills, 17 shield, wider chain", "8 kills, 20 shield, massive chain lightning"]},
	"tesla": {name = "Tesla Coil", color = Color(0.65, 0.55, 1.0), cap = 5,
		info = "Locks onto bug clusters at the edge of your view (outside the middle circle). The lightning jumps through every locked target and arcs into all bugs close to them (up to 40 hits), stunning them for a moment.",
		lv = ["", "+1 lock target", "+50% damage", "+1 lock target, more often", "+1 lock target, bigger arcs"]},
	"nova": {name = "Shockwave", color = Color(1.0, 0.5, 0.9), cap = 5,
		info = "An expanding purple ring around your drone that damages and pushes nearby enemies away.",
		lv = ["", "bigger", "+50% damage", "more often", "much bigger and stronger"]},
	"gust": {name = "Prop Wash", color = Color(0.75, 0.95, 1.0), cap = 5,
		info = "Two huge wings slap down around your drone: hurts and blows away everything around you, and every slap gives you a bit of shield (up to 25).",
		lv = ["", "bigger reach, more shield", "+60% damage, more shield", "more often, more shield", "double push, most shield"]},
	"beam": {name = "Sweep Laser", color = Color(1.0, 0.25, 0.35), cap = 5,
		info = "Boss killer: prioritizes bosses inside the central red lock circle, deals 2.5x boss damage and heats its targets. After a kill it smoothly sweeps through nearby enemies from the original cluster, inside the circle. Leaving the circle ends the shot. Rank 3 adds a 50% burn over 3s.",
		lv = ["", "burns longer, wider auto-aim", "+50% damage as burn over 3s, wider auto-aim", "more often, wider auto-aim", "2 beams in a V, widest auto-aim"]},
	"cryo": {name = "Lure Mines", color = Color(0.45, 0.9, 1.0), cap = 5,
		info = "Lobs one mine ahead, just left of your aim. After 3 seconds it sucks every bug around it in, then explodes, on the ground or still in the air.",
		lv = ["", "stronger, wider pull", "bigger blast", "+60% damage", "more often, biggest pull and blast"]},
	"disc": {name = "Boomerangs", color = Color(1.0, 0.65, 0.2), cap = 5,
		info = "Two lethal boomerangs swing in a long, fast ellipse around your drone, reaching far ahead and behind. Every rank adds another boomerang. In insect Survival, instantly shreds webs that catch you.",
		lv = ["", "3 boomerangs", "4 boomerangs", "5 boomerangs", "6 boomerangs"]},
	"wingman": {name = "Wingman Drone", color = Color(0.55, 1.0, 0.6), cap = 5,
		info = "A tiny helper drone flies with you and shoots the nearest enemy by itself.",
		lv = ["", "shoots faster", "a second wingman", "+60% damage", "3 wingmen, shots pierce"]},
}

## Trick-abilities: gaan af als je een bepaalde trick strak vliegt (één flip en dan recht door).
## clean = je moet na de trick even rustig rechtdoor vliegen, anders telt hij niet.
const MAX_ABILITIES := 2
const ABILITIES := {
	"flip_blast": {name = "Flip Blast", trick = "Front Flip", clean = true, color = Color(1.0, 0.5, 0.15), cap = 3,
		info = "Do ONE clean front flip and fly on straight: a huge explosion around you.",
		lv = ["", "bigger, stronger, shorter cooldown", "gigantic, even shorter cooldown"]},
	"spin_storm": {name = "Spin Storm", trick = "Trippy Spin", clean = false, color = Color(0.6, 0.5, 1.0), cap = 3,
		info = "Trippy Spin: chain lightning shoots in all directions for a few seconds.",
		lv = ["", "longer, more bolts, shorter cooldown", "5 seconds, lightning everywhere, shortest cooldown"]},
	"flip_shield": {name = "Flip Shield", trick = "Back Flip", clean = true, color = Color(0.35, 0.8, 1.0), cap = 3,
		info = "Do ONE clean back flip and fly on straight: a shield that absorbs up to 25 damage.",
		lv = ["", "lasts longer, shorter cooldown", "lasts much longer, shortest cooldown"]},
	"roll_shield": {name = "Roll Shield", trick = "Barrel Roll", clean = false, color = Color(0.35, 0.8, 1.0), cap = 3,
		info = "Roll or barrel roll: gain 12 shield. When Vacuum is active, collected XP also charges it. Above 100 shield: overload!",
		lv = ["", "18 shield, longer duration", "25 shield, longest duration"]},
	"afterimage": {name = "Dash Afterimage", trick = "Throttle Punch", clean = false, color = Color(0.4, 1.0, 0.6), cap = 1,
		info = "Throttle Punch sends a green hologram left or right for 2s. It distracts nearby enemies and fires 4 short shots.", lv = [""]},
	"backdraft": {name = "Static", trick = "Back Flip", clean = true, color = Color(0.65, 0.75, 1.0), cap = 3,
		info = "One clean backflip builds static electricity: a powerful zap strikes the toughest nearby enemy and briefly stuns it. If no target is close, hold the charge for 1.5 s. No shield.",
		lv = ["", "+30 damage, wider reach, longer stun", "+40 damage, greater reach, shorter cooldown"]},
}


const KILL_LOG := "user://last_survival.txt"


## Leesbare naam van een schadebron (wapen, ability of iets anders).
static func src_name(id: String) -> String:
	if id == "roll_shield":
		return "Roll Shield Burst"
	if WEAPONS.has(id):
		return String(WEAPONS[id].name)
	if ABILITIES.has(id):
		return String(ABILITIES[id].name)
	match id:
		"hill_rocket":
			return "Kingdom Rockets"
		"hill_turret":
			return "Kingdom Turret"
		"hill_harpoon":
			return "Kingdom Harpoon"
		"hill_cannon":
			return "Kingdom Cannon"
		"hill_mine":
			return "Kingdom Mine"
		"punch":
			return "Throttle Punch"
		"afterimage":
			return "Dash Afterimage"
	return "Other"


## Kills per bron als [[naam, aantal], ...], meeste kills bovenaan.
static func kill_rows(kills_by: Dictionary) -> Array:
	var rows: Array = []
	for id: String in kills_by:
		rows.append([src_name(id), int(kills_by[id])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return rows


## Schade per bron als [[naam, schade], ...], meeste bovenaan.
static func dmg_rows(dmg_by: Dictionary) -> Array:
	var rows: Array = []
	for id: String in dmg_by:
		rows.append([src_name(id), float(dmg_by[id])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return rows


## Waarden van een trick-ability op een level.
static func ability_stats(id: String, lv: int) -> Dictionary:
	match id:
		"flip_blast":
			return {radius = [8.0, 11.0, 15.0][lv - 1], dmg = [30.0, 48.0, 75.0][lv - 1], cd = [7.0, 5.5, 4.0][lv - 1]}
		"spin_storm":
			return {time = [3.0, 4.0, 5.0][lv - 1], every = [0.3, 0.22, 0.15][lv - 1], dmg = [8.0, 10.0, 13.0][lv - 1],
				reach = [12.0, 14.0, 17.0][lv - 1], jumps = [2, 3, 4][lv - 1], cd = [10.0, 8.0, 6.0][lv - 1]}
		"flip_shield":
			return {time = [4.0, 6.0, 8.0][lv - 1], cd = [12.0, 10.0, 8.0][lv - 1]}
		"afterimage":
			return {cd = 2.5}
		"roll_shield":
			return {time = [4.0, 6.0, 8.0][lv - 1], shield = [12.0, 18.0, 25.0][lv - 1], cd = [12.0, 10.0, 8.0][lv - 1]}
		"backdraft":
			return {radius = [10.0, 13.0, 16.0][lv - 1], dmg = [35.0, 65.0, 105.0][lv - 1],
				stun = [1.0, 1.3, 1.6][lv - 1], hold = 1.5, cd = [11.0, 9.0, 7.0][lv - 1]}
	return {}


const PASSIVES := {
	"power": {name = "Power Cell", info = "+15% damage for all weapons", cap = 5},
	"cooling": {name = "Turbo Cooling", info = "+12% fire rate for all weapons", cap = 5},
	"magnet": {name = "Magnet", info = "+40% energy pickup range", cap = 4},
	"armor": {name = "Armor", info = "+25 max HP (and instantly repaired)", cap = 5},
	"nano": {name = "Nanobots", info = "+0.3 HP regen per second", cap = 4},
	"optics": {name = "Optics", info = "+20% projectile speed and more aim assist", cap = 4},
	"crit": {name = "Critical", info = "+7% critical hit chance and +35% critical damage", cap = 5},
	"momentum": {name = "Momentum", info = "Keep flying above 5 m/s without crashing. Builds up to +15% damage per rank over 10s; crashes reset it.", cap = 3},
}


## Waarden van een wapen op een level.
static func stats(id: String, lv: int) -> Dictionary:
	match id:
		"blaster":
			return {dmg = 2.0 + (1.0 if lv >= 2 else 0.0), rate = 5.0 * (1.35 if lv >= 4 else 1.0),
				count = 1 + (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0), speed = 55.0, reach = 70.0,
				pierce = 1 if lv >= 5 else 0, assist = 4.0}
		"smart":
			return {dmg = 3.0 + (2.0 if lv >= 4 else 0.0), rate = 2.2 * (1.3 if lv >= 2 else 1.0),
				cone = 15.0 + (5.0 if lv >= 3 else 0.0) + (7.0 if lv >= 5 else 0.0),
				targets = 2 if lv >= 5 else 1, speed = 60.0, reach = 50.0}
		"tractor":
			return {interval = 3.4 * (0.7 if lv >= 2 else 1.0), radius = 3.0 * (1.4 if lv >= 3 else 1.0),
				dmg = 16.0 * (1.6 if lv >= 4 else 1.0), pairs = 2 if lv >= 5 else 1, cone = 22.0, reach = 70.0, pull = 18.0}
		"missiles":
			return {count = 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0), dmg = 6.0 * (1.5 if lv >= 3 else 1.0),
				interval = 3.2 * (0.7 if lv >= 4 else 1.0), radius = 1.8, speed = 24.0}
		"blades":
			return {kills = [16, 14, 12, 10, 8][lv - 1], shield = [10.0, 12.0, 15.0, 17.0, 20.0][lv - 1],
				dmg = [14.0, 18.0, 24.0, 30.0, 40.0][lv - 1], reach = [12.0, 14.0, 16.0, 19.0, 22.0][lv - 1],
				hop = [7.0, 8.0, 9.0, 10.0, 12.0][lv - 1], hits = [12, 16, 20, 24, 32][lv - 1]}
		"tesla":
			return {locks = [2, 3, 3, 4, 5][lv - 1], dmg = 7.0 * (1.5 if lv >= 3 else 1.0),
				interval = 2.6 * (0.75 if lv >= 4 else 1.0), reach = 45.0 * (1.2 if lv >= 5 else 1.0),
				splash = 5.0 * (1.35 if lv >= 5 else 1.0), max_hits = 40, inner = 16.0,
				stun = 1.2 + 0.2 * (lv - 1)}
		"nova":
			return {radius = 7.0 * (1.3 if lv >= 2 else 1.0) * (1.4 if lv >= 5 else 1.0),
				dmg = 10.0 * (1.5 if lv >= 3 else 1.0) * (1.5 if lv >= 5 else 1.0), interval = 4.5 * (0.7 if lv >= 4 else 1.0)}
		"gust":
			return {reach = 6.0 * (1.35 if lv >= 2 else 1.0), dmg = 8.0 * (1.6 if lv >= 3 else 1.0),
				interval = 3.2 * (0.7 if lv >= 4 else 1.0), push = 14.0 * (2.0 if lv >= 5 else 1.0),
				shield = 5.0 + 1.0 * (lv - 1)}
		"beam":
			return {time = 1.2 * (1.6 if lv >= 2 else 1.0), dps = 32.0, burn = 0.5 if lv >= 3 else 0.0,
				interval = 5.5 * (0.7 if lv >= 4 else 1.0), beams = 2 if lv >= 5 else 1, reach = 32.0 + 3.0 * (lv - 1), width = 0.35,
				aim = 10.0 + 1.5 * (lv - 1), chain_range = 10.0 + 1.5 * (lv - 1)}
		"cryo":
			# Eén mijn: lont 3 s, de laatste 0,8 s zuigt hij alles naar zich toe, dan boem
			return {radius = 4.5 * (1.3 if lv >= 3 else 1.0) * (1.2 if lv >= 5 else 1.0),
				slow = 2.5 * (1.5 if lv >= 3 else 1.0), dmg = 30.0 * (1.6 if lv >= 4 else 1.0),
				interval = 4.5 * (0.75 if lv >= 5 else 1.0), fuse = 3.0, pull_t = 0.8,
				lure = 4.5 * (1.4 if lv >= 2 else 1.0) * (1.2 if lv >= 5 else 1.0), pull = 16.0 * (1.3 if lv >= 2 else 1.0)}
		"disc":
			return {count = lv + 1, dmg = 20.0, radius = 4.3, long_radius = 8.6, spin = 8.6, r = 0.75}
		"wingman":
			return {count = 1 + (1 if lv >= 3 else 0) + (1 if lv >= 5 else 0), rate = 2.0 * (1.5 if lv >= 2 else 1.0),
				dmg = 3.0 * (1.6 if lv >= 4 else 1.0), reach = 26.0, speed = 45.0, pierce = 1 if lv >= 5 else 0}
	return {}


## Drie keuzes voor een level-up.
## exclude: wapens die in deze spelvorm niet passen (bommen in de ruimte, de magneet op de grond).
## Speciale perks: komen pas als keuze bij een level-up zodra 3 wapens op het hoogste level staan.
const SPECIALS := {
	"solar_flare": {name = "Solar Flare", info = "Seeker + Sweep Laser max: ordinary Pulse Laser and Seeker shots apply +50% damage as burn over 3s.", icon = "beam", evolution = true},
	"emp_salvo": {name = "EMP Salvo", info = "Missiles max + Static max: successful rocket explosions stun nearby bugs and knock flying bugs out of the air.", icon = "missiles", evolution = true},
	"implosion": {name = "Implosion", info = "Lure Mines + Shockwave max: the mine pulls in bugs, explodes, then releases a local shockwave.", icon = "cryo", evolution = true},
	"thunderstorm": {name = "Thunderstorm", info = "Tesla Coil + Overcharge max: shield discharge leaves a lightning cloud for 5 seconds.", icon = "tesla", evolution = true},
	"double_dash": {name = "Double Dash", info = "Store a second Throttle Punch: the cooldown keeps running while you hold one dash.", icon = "split_boost"},
	"quick_roll": {name = "Quick Roll", info = "Barrel roll vacuum cooldown 20s → 10s.", icon = "spin_storm"},
	"myco_power": {name = "Spore Overdrive", info = "+15% weapon damage.", icon = "power", late = true},
	"myco_cooling": {name = "Mycelium Relay", info = "+12% weapon fire rate.", icon = "cooling", late = true},
	"myco_shell": {name = "Chitin Reactor", info = "+35 max HP and immediately repair 35 HP.", icon = "armor", late = true},
	"myco_regen": {name = "Living Circuit", info = "Regenerate 0.5 additional HP per second.", icon = "nano", late = true},
	"myco_flux": {name = "Spore Vacuum", info = "Barrel-roll vacuum recharges 25% faster.", icon = "magnet", late = true},
}


## Garden only: gradually open maximum ranks. The first evolution is possible
## on wave 10 and a second on wave 15; recipes and loadout slots still matter.
static func weapon_maxed(weapons: Dictionary) -> int:
	var count := 0
	for id: String in weapons:
		if WEAPONS.has(id) and int(weapons[id]) >= int(WEAPONS[id].cap):
			count += 1
	return count


static func rank_unlocked(kind: String, rank: int, wave: int, weapons: Dictionary) -> bool:
	match kind:
		"weapon":
			if rank >= 5:
				return weapon_maxed(weapons) < clampi(wave - 8, 0, MAX_WEAPONS)
			if rank >= 4:
				return wave >= 4
		"passive":
			if rank >= 5:
				return wave >= 11
			if rank >= 4:
				return wave >= 6
		"ability":
			if rank >= 3:
				return wave >= 7
	return true


static func special_count(specials: Dictionary, flag: String) -> int:
	var count := 0
	for id: String in specials:
		if SPECIALS.has(id) and bool(SPECIALS[id].get(flag, false)):
			count += 1
	return count


static func evolution_unlocked(wave: int, specials: Dictionary) -> bool:
	var limit := 2 if wave >= 15 else (1 if wave >= 10 else 0)
	return special_count(specials, "evolution") < limit


static func late_unlocked(wave: int, specials: Dictionary) -> bool:
	# Each boss from 15 through 19 unlocks one of five optional reactor modules.
	# A player who skips a module may take it later; no pending reward is lost.
	return special_count(specials, "late") < clampi(wave - 15, 0, 5)


static func choices(weapons: Dictionary, passives: Dictionary, rng: RandomNumberGenerator, exclude: Array = [], abilities: Dictionary = {}, specials: Dictionary = {}, insect_army := false, wave := 1) -> Array:
	var pool: Array = []
	var maxed := 0
	for id: String in weapons:
		if WEAPONS.has(id) and int(weapons[id]) >= int(WEAPONS[id].cap):
			maxed += 1
	if maxed >= 3:
		for id: String in SPECIALS:
			if not specials.has(id) and not bool(SPECIALS[id].get("evolution", false)) and not bool(SPECIALS[id].get("late", false)):
				pool.append({kind = "special", id = id, lv = 1, w = 4.0})
	for id: String in WEAPONS:
		if id in exclude:
			continue
		var lv: int = weapons.get(id, 0)
		if lv == 0 and weapons.size() >= MAX_WEAPONS:
			continue
		if lv < int(WEAPONS[id].cap) and (not insect_army or rank_unlocked("weapon", lv + 1, wave, weapons)):
			# Nieuwe wapens wat vaker aanbieden zolang je er weinig hebt
			var w := 3.0 if lv == 0 and weapons.size() < 3 else (1.6 if lv > 0 else 1.0)
			pool.append({kind = "weapon", id = id, lv = lv + 1, w = w})
	var valid_abilities := 0
	for acquired: String in abilities:
		if ability_available(acquired, insect_army):
			valid_abilities += 1
	for id: String in ABILITIES:
		if not ability_available(id, insect_army):
			continue
		var lv: int = abilities.get(id, 0)
		if lv == 0 and valid_abilities >= MAX_ABILITIES:
			continue
		if lv < int(ABILITIES[id].cap) and (not insect_army or rank_unlocked("ability", lv + 1, wave, weapons)):
			pool.append({kind = "ability", id = id, lv = lv + 1, w = 1.4 if lv == 0 else 1.2})
	for id: String in PASSIVES:
		if id == "momentum" and not insect_army:
			continue
		if id in exclude:  # bv. de oude Magnet-passive in Survival (daar zit nu de Magnet Clamp)
			continue
		var lv: int = passives.get(id, 0)
		if lv == 0 and passives.size() >= MAX_PASSIVES:
			continue
		if lv < int(PASSIVES[id].cap) and (not insect_army or rank_unlocked("passive", lv + 1, wave, weapons)):
			pool.append({kind = "passive", id = id, lv = lv + 1, w = 1.0})
	var out: Array = []
	# Evoluties zijn extra kaarten zonder wapenslot en krijgen voorrang zodra vrij.
	if insect_army and evolution_unlocked(wave, specials):
		for id: String in SPECIALS:
			if not specials.has(id) and evolution_ready(id, weapons, abilities) and out.size() < 3:
				out.append({kind = "special", id = id, lv = 1, w = 1.0})
	if insect_army and late_unlocked(wave, specials):
		var modules: Array[String] = []
		for id: String in SPECIALS:
			if bool(SPECIALS[id].get("late", false)) and not specials.has(id):
				modules.append(id)
		while out.size() < 3 and not modules.is_empty():
			var i := rng.randi_range(0, modules.size() - 1)
			out.append({kind = "special", id = modules[i], lv = 1, w = 1.0})
			modules.remove_at(i)
	while out.size() < 3 and not pool.is_empty():
		var total := 0.0
		for p: Dictionary in pool:
			total += float(p.w)
		var r := rng.randf() * total
		for i in pool.size():
			r -= float(pool[i].w)
			if r <= 0.0 or i == pool.size() - 1:
				out.append(pool[i])
				pool.remove_at(i)
				break
	while out.size() < 3:
		out.append({kind = "heal", id = "heal", lv = 0, w = 1.0} if out.size() % 2 == 0 else {kind = "score", id = "score", lv = 0, w = 1.0})
	return out


static func evolution_ready(id: String, weapons: Dictionary, abilities: Dictionary) -> bool:
	match id:
		"solar_flare":
			return int(weapons.get("smart", 0)) >= 5 and int(weapons.get("beam", 0)) >= 5
		"emp_salvo":
			return int(weapons.get("missiles", 0)) >= 5 and int(abilities.get("backdraft", 0)) >= 3
		"implosion":
			return int(weapons.get("cryo", 0)) >= 5 and int(weapons.get("nova", 0)) >= 5
		"thunderstorm":
			return int(weapons.get("tesla", 0)) >= 5 and int(weapons.get("blades", 0)) >= 5
	return false


## De tuin heeft Roll Shield, Static en Flip Blast; Spin Storm/Flip Shield blijven voor andere modi.
static func ability_available(id: String, insect_army: bool) -> bool:
	if id in ["flip_shield", "spin_storm"]:
		return not insect_army
	if id in ["roll_shield", "backdraft", "afterimage"]:
		return insect_army
	return ABILITIES.has(id)


static func title(c: Dictionary) -> String:
	match String(c.kind):
		"weapon":
			return WEAPONS[c.id].name
		"passive":
			return PASSIVES[c.id].name
		"ability":
			return "%s  (%s)" % [ABILITIES[c.id].name, ABILITIES[c.id].trick]
		"heal":
			return "Repair"
		"special":
			return SPECIALS[c.id].name
	return "Bonus points"


static func describe(c: Dictionary) -> String:
	match String(c.kind):
		"weapon":
			var w: Dictionary = WEAPONS[c.id]
			return w.info if int(c.lv) == 1 else w.lv[int(c.lv) - 1]
		"passive":
			return PASSIVES[c.id].info
		"ability":
			# Altijd de cooldown erbij, en bij een upgrade hoeveel korter hij wordt
			var a: Dictionary = ABILITIES[c.id]
			if String(c.id) == "afterimage":
				return "%s Uses your dash charges." % a.info
			var lv := int(c.lv)
			var cd := float(ability_stats(c.id, lv).cd)
			if lv == 1:
				return "%s  Cooldown %ss." % [a.info, _secs(cd)]
			var cd0 := float(ability_stats(c.id, lv - 1).cd)
			var txt := String(a.lv[lv - 1])
			return "%s.  Cooldown %ss → %ss." % [txt.left(1).to_upper() + txt.substr(1), _secs(cd0), _secs(cd)]
		"heal":
			return "+50 HP"
		"special":
			return "SPECIAL PERK  ·  " + String(SPECIALS[c.id].info)
	return "+2500 points"


static func _secs(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func color(c: Dictionary) -> Color:
	if String(c.kind) == "weapon":
		return WEAPONS[c.id].color
	if String(c.kind) == "passive":
		return Color(0.6, 0.85, 1.0)
	if String(c.kind) == "ability":
		return ABILITIES[c.id].color
	if String(c.kind) == "special":
		return Color(1.0, 0.85, 0.3)
	return Color(0.5, 1.0, 0.6)
