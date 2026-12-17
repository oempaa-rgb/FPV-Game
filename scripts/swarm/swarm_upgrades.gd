class_name SwarmUpgrades
extends RefCounted
## Alle wapens en upgrades van de zwerm-survival, met per level wat ze doen.
## Wapens vuren vanzelf; jij stuurt alleen de drone (de Pulslaser schiet waar je camera heen kijkt).

const MAX_WEAPONS := 5
const MAX_PASSIVES := 4

const WEAPONS := {
	"blaster": {name = "Pulslaser", color = Color(0.3, 0.9, 1.0), cap = 5,
		info = "Schiet recht vooruit, waar je camera kijkt. Een klein beetje richthulp.",
		lv = ["", "+1 schade", "2 lasers tegelijk", "+35% vuursnelheid", "3 lasers, schoten gaan door 1 vijand heen"]},
	"smart": {name = "Richtkop (auto-aim)", color = Color(1.0, 0.85, 0.2), cap = 5,
		info = "Richt zelf op vijanden binnen de gele cirkel en schiet ze af.",
		lv = ["", "+30% vuursnelheid", "grotere richtcirkel", "+2 schade", "2 doelen tegelijk, nog grotere cirkel"]},
	"bombs": {name = "Bommen", color = Color(1.0, 0.45, 0.15), cap = 5,
		info = "Laat elke paar seconden een bom vallen. Top tegen alles op de grond.",
		lv = ["", "vaker bommen", "grotere explosie", "+60% schade", "2 bommen tegelijk"]},
	"missiles": {name = "Raketten", color = Color(1.0, 0.3, 0.3), cap = 5,
		info = "Zoekraketten die zelf een doelwit kiezen, ook achter je.",
		lv = ["", "+1 raket", "+50% schade", "vaker", "+2 raketten"]},
	"blades": {name = "Rotormessen", color = Color(0.6, 1.0, 0.4), cap = 5,
		info = "Gloeiende messen die om je drone draaien. Vlieg door de zwerm heen!",
		lv = ["", "+1 mes", "groter rondje", "+60% schade", "+2 messen, sneller"]},
	"tesla": {name = "Bliksemspoel", color = Color(0.65, 0.55, 1.0), cap = 5,
		info = "Bliksem springt naar de dichtstbijzijnde vijand en van daar naar de volgende.",
		lv = ["", "+2 sprongen", "+50% schade", "vaker", "+3 sprongen, verder bereik"]},
	"nova": {name = "Schokgolf", color = Color(1.0, 0.5, 0.9), cap = 5,
		info = "Een schokgolf rond je drone die alles wegduwt.",
		lv = ["", "groter", "+50% schade", "vaker", "veel groter en harder"]},
}

const PASSIVES := {
	"power": {name = "Krachtcel", info = "+15% schade voor alle wapens", cap = 5},
	"cooling": {name = "Turbokoeling", info = "+12% vuursnelheid voor alle wapens", cap = 5},
	"magnet": {name = "Magneet", info = "+40% bereik om energie op te zuigen", cap = 4},
	"armor": {name = "Pantser", info = "+25 max HP (en meteen gerepareerd)", cap = 5},
	"nano": {name = "Nanobots", info = "+0,7 HP per seconde herstel", cap = 4},
	"optics": {name = "Optiek", info = "+20% kogelsnelheid en meer richthulp", cap = 4},
	"crit": {name = "Kritiek", info = "+7% kans op een kritieke treffer en +35% kritieke schade", cap = 5},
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
		"missiles":
			return {count = 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0), dmg = 7.0 * (1.5 if lv >= 3 else 1.0),
				interval = 3.2 * (0.7 if lv >= 4 else 1.0), radius = 1.8, speed = 22.0}
		"blades":
			return {count = 2 + (1 if lv >= 2 else 0) + (2 if lv >= 5 else 0), radius = 1.5 * (1.4 if lv >= 3 else 1.0),
				dmg = 3.0 * (1.6 if lv >= 4 else 1.0), spin = 4.5 * (1.4 if lv >= 5 else 1.0)}
		"tesla":
			return {jumps = 2 + (2 if lv >= 2 else 0) + (3 if lv >= 5 else 0), dmg = 6.0 * (1.5 if lv >= 3 else 1.0),
				interval = 1.9 * (0.7 if lv >= 4 else 1.0), reach = 15.0 * (1.3 if lv >= 5 else 1.0), hop = 7.0}
		"nova":
			return {radius = 5.5 * (1.3 if lv >= 2 else 1.0) * (1.4 if lv >= 5 else 1.0),
				dmg = 6.0 * (1.5 if lv >= 3 else 1.0) * (1.5 if lv >= 5 else 1.0), interval = 4.5 * (0.7 if lv >= 4 else 1.0)}
	return {}


## Drie keuzes voor een level-up.
static func choices(weapons: Dictionary, passives: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	for id: String in WEAPONS:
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
			return "Reparatie"
	return "Bonuspunten"


static func describe(c: Dictionary) -> String:
	match String(c.kind):
		"weapon":
			var w: Dictionary = WEAPONS[c.id]
			return w.info if int(c.lv) == 1 else w.lv[int(c.lv) - 1]
		"passive":
			return PASSIVES[c.id].info
		"heal":
			return "+50 HP"
	return "+2500 punten"


static func color(c: Dictionary) -> Color:
	if String(c.kind) == "weapon":
		return WEAPONS[c.id].color
	if String(c.kind) == "passive":
		return Color(0.6, 0.85, 1.0)
	return Color(0.5, 1.0, 0.6)
