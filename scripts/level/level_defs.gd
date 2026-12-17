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
	5: "Jungle 🌴",
}

const LEVELS: Array[Dictionary] = [
	{id = "t1_living", name = "Woonkamer Run", tier = 1, seed = 11, segments = 12,
		scale = 1.0, indoor = true, theme = "home", goal = 4000, par = 40.0},
	{id = "t1_fever", name = "Koortsdroom (alle 60 gekke obstakels)", tier = 1, seed = 666, segments = 61,
		scale = 1.0, indoor = true, theme = "home", goal = 40000, par = 180.0, all_sick = true, sick_order = true, bonus = true},
	{id = "t1_garage", name = "Rommelige Garage", tier = 1, seed = 23, segments = 16,
		scale = 1.0, indoor = true, theme = "garage", goal = 7000, par = 55.0},
	{id = "t2_gym", name = "Gymzaal", tier = 2, seed = 37, segments = 14,
		scale = 1.6, indoor = true, theme = "gym", goal = 9000, par = 45.0},
	{id = "t2_warehouse", name = "Lege Loods", tier = 2, seed = 41, segments = 18,
		scale = 1.8, indoor = true, theme = "garage", dress = "warehouse", goal = 13000, par = 55.0},
	{id = "t3_parking", name = "Parkeergarage", tier = 3, seed = 53, segments = 16,
		scale = 3.0, indoor = true, theme = "concrete", goal = 16000, par = 45.0},
	{id = "t3_park", name = "Skatepark", tier = 3, seed = 67, segments = 18,
		scale = 3.5, indoor = false, theme = "park", goal = 20000, par = 50.0},
	{id = "t4_bando", name = "Sloopterrein", tier = 4, seed = 79, segments = 18,
		scale = 6.0, indoor = false, theme = "concrete", goal = 26000, par = 45.0},
	{id = "t4_quarry", name = "Groeve", tier = 4, seed = 97, segments = 22,
		scale = 7.0, indoor = false, theme = "quarry", goal = 34000, par = 55.0},
	# --- Tier 5: Jungle. Opent zodra alle 5"-levels gehaald zijn. Schaalt mee met je drone. ---
	{id = "t5_canopy", name = "Jungle Tunnel", tier = 5, seed = 101, segments = 14,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 30000, par = 50.0,
		focus = ["branches", "vine_curtain", "hollow_log"]},
	{id = "t5_snakes", name = "Slangenkuil", tier = 5, seed = 113, segments = 16,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 34000, par = 55.0,
		focus = ["snake", "snake", "spider_web"]},
	{id = "t5_temple", name = "Apentempel", tier = 5, seed = 127, segments = 18,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 38000, par = 60.0,
		focus = ["monkeys", "temple_gate", "monkeys"]},
]

## Losse vlieg-maps (eigen knop in het menu, tellen niet mee voor tiers).
const FREE_MAPS: Array[Dictionary] = [
	{id = "bando", name = "Bando: Verlaten Fabriek", icon = "🏭", color = Color("c25bff"), tier = 1, seed = 13, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "bando", goal = 15000, par = 0.0,
		bando = true, open = true, fog_density = 0.010, moon = 0.55, bonus = true, free = true,
		blurb = "Enorm fabrieksterrein: schoorstenen, mall, ingestorte brug, vliegtuigwrak, kantoortoren met 10 ramen boven elkaar, spoorwegemplacement en parkeergarage. Vogels en een grote zwerm."},
	{id = "swarm", name = "Zwerm (survival)", icon = "🪲", color = Color("ff5a3d"), tier = 1, seed = 31, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 999999, par = 0.0,
		map = "swarm", open = true, fog_density = 0.03, moon = 0.6, bonus = true, free = true, survival = true,
		time_of_day = "sunrise", link_range = 100000.0,
		blurb = "Overleef de zwerm! Je bent piepklein in een eindeloze micro-wereld vol insect-aliens die op je afkomen, over de grond en door de lucht. Je wapens schieten vanzelf: jij vliegt en mikt. Zuig energie op, kies upgrades en versla aan het eind van elke golf de baas."},
	{id = "station", name = "Sterrenfort (survival)", icon = "🛰", color = Color("ff7a2a"), tier = 1, seed = 37, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 999999, par = 0.0,
		map = "station", open = true, fog_density = 0.0, moon = 0.6, bonus = true, free = true, survival = true, space = true,
		time_of_day = "space", link_range = 100000.0,
		blurb = "Vecht rond een gigantisch, bolvormig ruimtestation. Geschutskoepels duiken op uit de romp, jagers vallen in eskaders aan en aan het eind van elke golf komt de Schaduw-ace of een Kruiser. De zwaartekracht trekt naar het midden van de bol: vlieg eromheen, door de sleuf, langs de krater."},
	{id = "island", name = "Het Verloren Eiland", icon = "🏝", color = Color("2fd18a"), tier = 1, seed = 29, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 20000, par = 0.0,
		map = "island", open = true, fog_density = 0.003, moon = 0.6, bonus = true, free = true, day_style = "tropical",
		link_range = 700.0,
		blurb = "Een enorm overwoekerd eiland waar tien jaar geleden iets misging. Scheepswrak, vliegtuigwrak, dorp, fabriek, ziekenhuis, lab, reuzenbomen, een waterval met een geheime grot en een bunker diep in de berg. Zoek de 12 logboeken en ontdek het verhaal."},
	{id = "school", name = "School", icon = "🏫", color = Color("3fa9ff"), tier = 1, seed = 17, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "concrete", goal = 12000, par = 0.0,
		map = "school", open = true, fog_density = 0.008, moon = 0.5, bonus = true, free = true,
		blurb = "Schoolgebouw met lange gangen, klaslokalen, trappenhuis, gymzaal met basketbalring, aula en schoolplein met vlaggenmast. Op de gevel: een ramen-ladder."},
	{id = "living", name = "Huiskamer", icon = "🛋", color = Color("ff7a3d"), tier = 1, seed = 19, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "home", goal = 8000, par = 0.0,
		map = "living", open = true, fog_density = 0.01, moon = 0.2, bonus = true, free = true,
		blurb = "Je eigen woonkamer en keuken vol race-gates: onder de bank, door de boekenkast, rond de lamp en door het kattenluik. Perfect voor een tinywhoop."},
	{id = "utopia", name = "Utopia", icon = "🌅", color = Color("ffd23f"), tier = 1, seed = 23, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 15000, par = 0.0,
		map = "utopia", open = true, fog_density = 0.004, moon = 0.5, bonus = true, free = true, time_of_day = "sunrise",
		blurb = "Een lange vallei bij zonsopgang: meer, watervallen, rotsbogen, reuzenbomen en heel veel verschillende vogels: zwanen, papegaaien, adelaars, zwaluwen en flamingo's."},
]

## Alleen voor testen/screenshots (staan nergens in het menu).
const DEBUG_LEVELS: Array[Dictionary] = [
	{id = "jungle_all", name = "Jungle: alle obstakels", tier = 5, seed = 7, segments = 11,
		scale = 1.0, indoor = true, theme = "jungle", goal = 1, par = 60.0, jungle_order = true, bonus = true},
]


static func get_level(id: String) -> Dictionary:
	for l in LEVELS:
		if l.id == id:
			return l
	for l in FREE_MAPS + DEBUG_LEVELS:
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
