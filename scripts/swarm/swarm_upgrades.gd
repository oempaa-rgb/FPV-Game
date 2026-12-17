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
		info = "Aims by itself at enemies inside the yellow circle and shoots them.",
		lv = ["", "+30% fire rate", "bigger aim circle", "+2 damage", "2 targets at once, even bigger circle"]},
	"bombs": {name = "Bombs", color = Color(1.0, 0.45, 0.15), cap = 5,
		info = "Drops a bomb every few seconds. Great against anything on the ground.",
		lv = ["", "more frequent bombs", "bigger explosion", "+60% damage", "2 bombs at once"]},
	"tractor": {name = "Magnet Clamp", color = Color(0.35, 0.75, 1.0), cap = 5,
		info = "Grabs the 2 enemies closest to your crosshair and smashes them together. Boom!",
		lv = ["", "more often", "bigger explosion", "+60% damage", "2 pairs at once"]},
	"missiles": {name = "Missiles", color = Color(1.0, 0.3, 0.3), cap = 5,
		info = "Homing missiles that pick their own target, even behind you.",
		lv = ["", "+1 missile", "+50% damage", "more often", "+2 missiles"]},
	"blades": {name = "Rotor Blades", color = Color(0.6, 1.0, 0.4), cap = 5,
		info = "Glowing blades that spin around your drone. Fly right through the swarm!",
		lv = ["", "+1 blade", "wider orbit", "+60% damage", "+2 blades, faster"]},
	"tesla": {name = "Tesla Coil", color = Color(0.65, 0.55, 1.0), cap = 5,
		info = "Lightning jumps to the nearest enemy and from there to the next.",
		lv = ["", "+2 jumps", "+50% damage", "more often", "+3 jumps, longer reach"]},
	"overload": {name = "Overload", color = Color(1.0, 0.8, 0.25), cap = 5,
		info = "Every 10 seconds a HUGE discharge around your drone. Clears the swarm when it gets too much.",
		lv = ["", "every 8 seconds", "much bigger", "+60% damage", "every 6 s, gigantic and stronger"]},
	"nova": {name = "Shockwave", color = Color(1.0, 0.5, 0.9), cap = 5,
		info = "A shockwave around your drone that pushes everything away.",
		lv = ["", "bigger", "+50% damage", "more often", "much bigger and stronger"]},
}

const PASSIVES := {
	"power": {name = "Power Cell", info = "+15% damage for all weapons", cap = 5},
	"cooling": {name = "Turbo Cooling", info = "+12% fire rate for all weapons", cap = 5},
	"magnet": {name = "Magnet", info = "+40% energy pickup range", cap = 4},
	"armor": {name = "Armor", info = "+25 max HP (and instantly repaired)", cap = 5},
	"nano": {name = "Nanobots", info = "+0.7 HP regen per second", cap = 4},
	"optics": {name = "Optics", info = "+20% projectile speed and more aim assist", cap = 4},
	"crit": {name = "Critical", info = "+7% critical hit chance and +35% critical damage", cap = 5},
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
				cone = 24.0 + (10.0 if lv >= 3 else 0.0) + (12.0 if lv >= 5 else 0.0),
				targets = 2 if lv >= 5 else 1, speed = 60.0, reach = 50.0}
		"bombs":
			return {interval = 2.6 * (0.7 if lv >= 2 else 1.0), radius = 3.5 * (1.45 if lv >= 3 else 1.0),
				dmg = 10.0 * (1.6 if lv >= 4 else 1.0), count = 2 if lv >= 5 else 1}
		"tractor":
			return {interval = 3.4 * (0.7 if lv >= 2 else 1.0), radius = 3.0 * (1.4 if lv >= 3 else 1.0),
				dmg = 16.0 * (1.6 if lv >= 4 else 1.0), pairs = 2 if lv >= 5 else 1, cone = 22.0, reach = 60.0, pull = 18.0}
		"missiles":
			return {count = 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0), dmg = 7.0 * (1.5 if lv >= 3 else 1.0),
				interval = 3.2 * (0.7 if lv >= 4 else 1.0), radius = 1.8, speed = 22.0}
		"blades":
			return {count = 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0), radius = 1.5 * (1.4 if lv >= 3 else 1.0),
				dmg = 3.0 * (1.6 if lv >= 4 else 1.0), spin = 4.5 * (1.4 if lv >= 5 else 1.0)}
		"tesla":
			return {jumps = 2 + (2 if lv >= 2 else 0) + (3 if lv >= 5 else 0), dmg = 9.0 * (1.5 if lv >= 3 else 1.0),
				interval = 1.7 * (0.7 if lv >= 4 else 1.0), reach = 15.0 * (1.3 if lv >= 5 else 1.0), hop = 7.0}
		"overload":
			return {interval = 10.0 * (0.8 if lv >= 2 else 1.0) * (0.75 if lv >= 5 else 1.0),
				radius = 13.0 * (1.35 if lv >= 3 else 1.0) * (1.3 if lv >= 5 else 1.0),
				dmg = 28.0 * (1.6 if lv >= 4 else 1.0) * (1.4 if lv >= 5 else 1.0)}
		"nova":
			return {radius = 7.0 * (1.3 if lv >= 2 else 1.0) * (1.4 if lv >= 5 else 1.0),
				dmg = 10.0 * (1.5 if lv >= 3 else 1.0) * (1.5 if lv >= 5 else 1.0), interval = 4.5 * (0.7 if lv >= 4 else 1.0)}
	return {}


## Drie keuzes voor een level-up.
## exclude: wapens die in deze spelvorm niet passen (bommen in de ruimte, de magneet op de grond).
static func choices(weapons: Dictionary, passives: Dictionary, rng: RandomNumberGenerator, exclude: Array = []) -> Array:
	var pool: Array = []
	for id: String in WEAPONS:
		if id in exclude:
			continue
		var lv: int = weapons.get(id, 0)
		if lv == 0 and weapons.size() >= MAX_WEAPONS:
			continue
		if lv < int(WEAPONS[id].cap):
			# Nieuwe wapens wat vaker aanbieden zolang je er weinig hebt
			var w := 3.0 if lv == 0 and weapons.size() < 3 else (1.6 if lv > 0 else 1.0)
			pool.append({kind = "weapon", id = id, lv = lv + 1, w = w})
	for id: String in PASSIVES:
		var lv: int = passives.get(id, 0)
		if lv == 0 and passives.size() >= MAX_PASSIVES:
			continue
		if lv < int(PASSIVES[id].cap):
			pool.append({kind = "passive", id = id, lv = lv + 1, w = 1.0})
	var out: Array = []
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


static func title(c: Dictionary) -> String:
	match String(c.kind):
		"weapon":
			return WEAPONS[c.id].name
		"passive":
			return PASSIVES[c.id].name
		"heal":
			return "Repair"
	return "Bonus points"


static func describe(c: Dictionary) -> String:
	match String(c.kind):
		"weapon":
			var w: Dictionary = WEAPONS[c.id]
			return w.info if int(c.lv) == 1 else w.lv[int(c.lv) - 1]
		"passive":
			return PASSIVES[c.id].info
		"heal":
			return "+50 HP"
	return "+2500 points"


static func color(c: Dictionary) -> Color:
	if String(c.kind) == "weapon":
		return WEAPONS[c.id].color
	if String(c.kind) == "passive":
		return Color(0.6, 0.85, 1.0)
	return Color(0.5, 1.0, 0.6)
