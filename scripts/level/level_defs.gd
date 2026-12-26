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
	6: "Fever Dream 🌀 (65mm)",
}

const LEVELS: Array[Dictionary] = [
	{id = "t1_living", name = "Living Room Run", tier = 1, seed = 11, segments = 12,
		scale = 1.2, indoor = true, theme = "home", goal = 4000, par = 44.0},
	{id = "t1_garage", name = "Messy Garage", tier = 1, seed = 23, segments = 16,
		scale = 1.0, indoor = true, theme = "garage", goal = 7000, par = 55.0},
	{id = "t2_gym", name = "Gym", tier = 2, seed = 37, segments = 14,
		scale = 1.92, indoor = true, theme = "gym", goal = 9000, par = 50.0},
	{id = "t2_warehouse", name = "Empty Warehouse", tier = 2, seed = 41, segments = 18,
		scale = 1.8, indoor = true, theme = "garage", dress = "warehouse", goal = 13000, par = 55.0},
	{id = "t3_parking", name = "Parking Garage", tier = 3, seed = 53, segments = 16,
		scale = 3.0, indoor = true, theme = "concrete", goal = 16000, par = 45.0},
	{id = "t3_park", name = "Skatepark", tier = 3, seed = 67, segments = 18,
		scale = 2.2, indoor = false, theme = "park", goal = 20000, par = 42.0, time_of_day = "sunrise",
		sick_chance = 1.0, ladders = false, fog_density = 0.02},
	{id = "t4_bando", name = "Scrapyard", tier = 4, seed = 79, segments = 18,
		scale = 6.0, indoor = false, theme = "concrete", goal = 26000, par = 45.0},
	{id = "t4_quarry", name = "Quarry", tier = 4, seed = 97, segments = 22,
		scale = 7.0, indoor = false, theme = "quarry", goal = 34000, par = 55.0},
	# --- Tier 5: Jungle. Opent zodra alle 5"-levels gehaald zijn. Schaalt mee met je drone. ---
	{id = "t5_canopy", name = "Jungle Tunnel", tier = 5, seed = 101, segments = 14,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 30000, par = 50.0,
		focus = ["branches", "vine_curtain", "hollow_log"]},
	{id = "t5_snakes", name = "Snake Pit", tier = 5, seed = 113, segments = 16,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 34000, par = 55.0,
		focus = ["snake", "snake", "spider_web"]},
	{id = "t5_temple", name = "Monkey Temple", tier = 5, seed = 127, segments = 18,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "jungle", goal = 38000, par = 60.0,
		focus = ["monkeys", "temple_gate", "monkeys"]},
	# --- Tier 6: de Koortsdroom, als allerlaatste. Ruimer gebouwd voor een 65mm tinywhoop. ---
	{id = "t1_fever", name = "Fever Dream (all 60 crazy + 10 jungle obstacles)", tier = 6, seed = 666, segments = 71,
		scale = 1.45, indoor = true, theme = "home", goal = 45000, par = 200.0, all_sick = true, sick_order = true, jungle_mix = true, bonus = true},
]

## Losse vlieg-maps (eigen knop in het menu, tellen niet mee voor tiers).
const FREE_MAPS: Array[Dictionary] = [
	{id = "circuit", name = "Copperworks Circuit", icon = "🏁", color = Color("e9b766"), tier = 1, seed = 43, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "bando", goal = 0, par = 0.0,
		map = "circuit", open = true, free = true, circuit_laps = 3, fog_density = 0.002, time_of_day = "sunrise",
		link_range = 100000.0, blurb = "A closed three-lap FPV race. Climb between towers, dive into the warehouse, skim the viaduct and race back through the slalom yard. Practice solo or race a friend."},
	{id = "tt_whoop", name = "Time Trial: Whoop Room", icon = "⏱", color = Color("ff5fa2"), tier = 1, seed = 71, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "home", goal = 0, par = 0.0,
		map = "tt_whoop", open = true, free = true, circuit_laps = 3, fog_density = 0.0, time_of_day = "day",
		link_range = 100000.0, blurb = "A real-world whoop time-trial layout: take off from the chair, two gates side by side, an angled gate and two parallel gates at 45°. Three laps."},
	{id = "tt_prairie", name = "Time Trial: Prairie", icon = "⏱", color = Color("9be15d"), tier = 1, seed = 73, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 0, par = 0.0,
		map = "tt_prairie", open = true, free = true, circuit_laps = 3, fog_density = 0.0, time_of_day = "day",
		link_range = 100000.0, blurb = "A real-world outdoor time-trial layout, built to the official metre coordinates: five gates and five flags on an open field. Fly around the flags on the outside. Three laps."},
	{id = "tt_gym", name = "Time Trial: Gym Court", icon = "⏱", color = Color("ffb347"), tier = 1, seed = 79, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "home", goal = 0, par = 0.0,
		map = "tt_gym", open = true, free = true, circuit_laps = 3, fog_density = 0.0, time_of_day = "day",
		link_range = 100000.0, blurb = "A real-world school time-trial layout on a basketball court: five gates (two in a row with a loop) and three flags. Three laps."},
	{id = "bando", name = "Bando: Abandoned Factory", icon = "🏭", color = Color("c25bff"), tier = 1, seed = 13, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "bando", goal = 15000, par = 0.0,
		bando = true, open = true, fog_density = 0.010, moon = 0.55, bonus = true, free = true,
		blurb = "Huge factory grounds: chimneys, a mall, a collapsed bridge, a plane wreck, an office tower with 10 stacked windows, a rail yard and a parking garage. Birds and a big flock."},
	{id = "swarm", name = "Swarm (survival)", icon = "🪲", color = Color("ff5a3d"), tier = 1, seed = 31, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 999999, par = 0.0,
		map = "swarm", open = true, fog_density = 0.03, moon = 0.6, bonus = true, free = true, survival = true,
		time_of_day = "sunrise", link_range = 100000.0, daycycle = true,
		blurb = "Survive the swarm! You're tiny in an endless micro world full of insect aliens coming at you, on the ground and in the air. Your weapons fire on their own: you fly and aim. Vacuum up energy, pick upgrades and beat the boss at the end of every wave."},
	{id = "defend_town", name = "King of the Hill (survival)", icon = "♜", color = Color("7bc8a7"), tier = 1, seed = 41, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 999999, par = 0.0,
		map = "defend_town", open = true, fog_density = 0.0025, moon = 0.6, bonus = true, free = true, survival = true, town_defense = true,
		time_of_day = "day", link_range = 100000.0,
		blurb = "Protect the Key to the Universe in a tiny hilltop house. Collect gold and buy defenses at the merchant. Every expansion builds your empire and draws bigger armies."},
	{id = "station", name = "Star Fortress (survival)", icon = "🛰", color = Color("ff7a2a"), tier = 1, seed = 37, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 999999, par = 0.0,
		map = "station", open = true, fog_density = 0.0, moon = 0.6, bonus = true, free = true, survival = true, space = true,
		time_of_day = "space", link_range = 100000.0,
		blurb = "Fight around a gigantic spherical space station. Turrets pop up out of the hull, fighters attack in squadrons and every wave ends with the Shadow Ace or a Cruiser. Gravity pulls toward the centre of the sphere: fly around it, through the trench, past the crater."},
	{id = "island", name = "The Lost Island", icon = "🏝", color = Color("2fd18a"), tier = 1, seed = 29, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 20000, par = 0.0,
		map = "island", open = true, fog_density = 0.003, moon = 0.6, bonus = true, free = true, day_style = "tropical",
		link_range = 700.0,
		blurb = "A huge overgrown island where something went wrong ten years ago. Shipwreck, plane wreck, village, factory, hospital, lab, giant trees, a waterfall with a secret cave and a bunker deep in the mountain. Find the 12 logbooks and uncover the story."},
	{id = "school", name = "School", icon = "🏫", color = Color("3fa9ff"), tier = 1, seed = 17, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "concrete", goal = 12000, par = 0.0,
		map = "school", open = true, fog_density = 0.008, moon = 0.5, bonus = true, free = true,
		blurb = "School building with long hallways, classrooms, a stairwell, a gym with a basketball hoop, an auditorium and a playground with a flagpole. On the facade: a window ladder."},
	{id = "living", name = "Living Room", icon = "🛋", color = Color("ff7a3d"), tier = 1, seed = 19, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "home", goal = 8000, par = 0.0,
		map = "living", open = true, fog_density = 0.01, moon = 0.2, bonus = true, free = true, time_of_day = "evening",
		blurb = "A real home: the big arc lamp with its hoops, the blue hoop under the ceiling lamp, under the couch and the desk, through the open bar into the kitchen, down the hallway and into the bedroom. Perfect for a tinywhoop."},
	{id = "utopia", name = "Utopia", icon = "🌅", color = Color("ffd23f"), tier = 1, seed = 23, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = false, theme = "park", goal = 15000, par = 0.0,
		map = "utopia", open = true, fog_density = 0.004, moon = 0.5, bonus = true, free = true, time_of_day = "sunrise",
		blurb = "A long valley at sunrise: a lake, waterfalls, rock arches, giant trees and lots of different birds: swans, parrots, eagles, swallows and flamingos."},
]

## Alleen voor testen/screenshots (staan nergens in het menu).
const DEBUG_LEVELS: Array[Dictionary] = [
	{id = "coop_relay", name = "Relay Works", icon = "🔗", color = Color("58dcff"), tier = 1, seed = 41, segments = 0,
		scale = 1.0, scale_by_build = true, indoor = true, theme = "bando", goal = 0, par = 0.0,
		map = "coop_relay", open = true, free = true, link_range = 100000.0, fog_density = 0.0,
		blurb = "Two pilots, two energy nodes. Hold both at once to unlock the shutter. Navigate three cooperative chambers."},
	{id = "jungle_all", name = "Jungle: all obstacles", tier = 5, seed = 7, segments = 11,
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


## Het level dat na dit level komt (volgorde van de lijst, dus ook de eerste van de volgende
## tier). Leeg als er niets na komt of als het nog niet open is.
static func next_level(id: String) -> Dictionary:
	for i in LEVELS.size():
		if LEVELS[i].id == id and i + 1 < LEVELS.size():
			return LEVELS[i + 1]
	return {}


static func max_tier() -> int:
	var t := 1
	for l in LEVELS:
		t = maxi(t, l.tier)
	return t
