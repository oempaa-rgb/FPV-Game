class_name LevelDefs
extends RefCounted
## Alle levels. Elk level wordt procedureel opgebouwd uit "seed" + instellingen,
## dus nieuwe levels toevoegen = een regel hier bijzetten.
##
## scale:    hoe groot alles is (1.0 = woonkamer voor een 65mm whoop)
## segments: aantal obstakel-segmenten (lengte van het level)
## goal:     score die je moet halen; alle doelen van een tier halen = volgende tier open
## par:      richttijd in seconden (sneller = tijdbonus)

const TIER_NAMES := {
	1: "Tinywhoop 65mm",
	2: "Whoop 75mm",
	3: "Toothpick 3\"",
	4: "Freestyle 5\"",
}

const LEVELS: Array[Dictionary] = [
	{id = "t1_living", name = "Woonkamer Run", tier = 1, seed = 11, segments = 12,
		scale = 1.0, indoor = true, theme = "home", goal = 4000, par = 40.0},
	{id = "t1_fever", name = "Koortsdroom (alle 60 gekke obstakels)", tier = 1, seed = 666, segments = 61,
		scale = 1.0, indoor = true, theme = "home", goal = 40000, par = 180.0, all_sick = true, sick_order = true, bonus = true},
	{id = "bando", name = "BANDO: Verlaten Fabriek (vrij vliegen, 3 min)", tier = 1, seed = 13, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "bando", goal = 15000, par = 0.0,
		bando = true, open = true, time_limit = 180.0, fog_density = 0.012, moon = 0.55, bonus = true},
	{id = "t1_garage", name = "Rommelige Garage", tier = 1, seed = 23, segments = 16,
		scale = 1.0, indoor = true, theme = "garage", goal = 7000, par = 55.0},
	{id = "t2_gym", name = "Gymzaal", tier = 2, seed = 37, segments = 14,
		scale = 1.6, indoor = true, theme = "gym", goal = 9000, par = 45.0},
	{id = "t2_warehouse", name = "Lege Loods", tier = 2, seed = 41, segments = 18,
		scale = 1.8, indoor = true, theme = "garage", goal = 13000, par = 55.0},
	{id = "t3_parking", name = "Parkeergarage", tier = 3, seed = 53, segments = 16,
		scale = 3.0, indoor = true, theme = "concrete", goal = 16000, par = 45.0},
	{id = "t3_park", name = "Skatepark", tier = 3, seed = 67, segments = 18,
		scale = 3.5, indoor = false, theme = "park", goal = 20000, par = 50.0},
	{id = "t4_bando", name = "Bando", tier = 4, seed = 79, segments = 18,
		scale = 6.0, indoor = false, theme = "concrete", goal = 26000, par = 45.0},
	{id = "t4_quarry", name = "Groeve", tier = 4, seed = 97, segments = 22,
		scale = 7.0, indoor = false, theme = "quarry", goal = 34000, par = 55.0},
]


static func get_level(id: String) -> Dictionary:
	for l in LEVELS:
		if l.id == id:
			return l
	return {}


static func for_tier(tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in LEVELS:
		if l.tier == tier:
			out.append(l)
	return out


static func max_tier() -> int:
	var t := 1
	for l in LEVELS:
		t = maxi(t, l.tier)
	return t
