class_name SpotChallenges
extends RefCounted
## "Spots": vaste uitdagingen op een plek in een vrije map, zoals freestylers die een
## bekende bando-spot of lijn proberen te halen. Eenmalig credits als beloning.
##
## Een spot is gehaald bij:
##   gap   = deze gap doorvliegen
##   trick = deze trick doen, binnen `radius` van `near` (whoop-meters, × levelschaal)
##   either = lijst gap/trick-namen waarvan één genoeg is

const SPOTS: Array[Dictionary] = [
	# --- Bando ---
	{id = "b_chimney", map = "bando", title = "Chimney Sweep", desc = "Fly into the bottom of the hollow chimney and out the top.", gap = "Chimney Sweep", reward = 400},
	{id = "b_bridgeloop", map = "bando", title = "Power Loop over the bridge", desc = "Power Loop above the collapsed bridge.", trick = "Power Loop", near = Vector3(0, 12, -30), radius = 16.0, reward = 400},
	{id = "b_gap", map = "bando", title = "Mind The Gap", desc = "Through the missing piece of the bridge.", gap = "Mind The Gap", reward = 250},
	{id = "b_skylight", map = "bando", title = "Skylight Dive", desc = "Dive through the broken glass roof of the mall.", gap = "Skylight Dive", reward = 350},
	{id = "b_matty", map = "bando", title = "Matty by the chimney", desc = "Matty Flip right next to the big chimney.", trick = "Matty Flip", near = Vector3(-55, 30, -110), radius = 18.0, reward = 500},
	{id = "b_ladder", map = "bando", title = "Office tower: Ladder Master", desc = "Split-S down all 10 windows of the tower.", trick = "LADDER MASTER", reward = 1500},
	{id = "b_murmur", map = "bando", title = "One with the flock", desc = "Fly along inside the murmuration.", trick = "Murmuration", reward = 400},
	{id = "b_dive", map = "bando", title = "Tower Dive", desc = "Dive along the new office tower.", trick = "Dive", near = Vector3(85, 30, -150), radius = 25.0, reward = 400},
	{id = "b_crane", map = "bando", title = "Crane dive", desc = "Dive from the top down through the hollow mast of the tower crane.", gap = "Crane Mast Dive", reward = 800},
	{id = "b_billboard", map = "bando", title = "Behind the billboard", desc = "Sideways through the narrow slot behind the SEND IT sign.", gap = "Billboard Slot", reward = 600},
	{id = "b_graffiti", map = "bando", title = "Graffiti slalom", desc = "Through a hole in the graffiti walls.", gap = "Graffiti Hole", reward = 250},
	# --- School ---
	{id = "s_hall", map = "school", title = "Hallway race", desc = "Through the whole long hallway without touching anything.", gap = "Hallway Rush", reward = 250},
	{id = "s_hoop", map = "school", title = "Three-pointer", desc = "Through the basketball hoop in the gym.", gap = "Nothing But Net", reward = 400},
	{id = "s_stairs", map = "school", title = "Stairwell", desc = "Dive down through the stairwell from top to bottom.", gap = "Stairwell Drop", reward = 350},
	{id = "s_ladder", map = "school", title = "Window ladder", desc = "Split-S down the windows of the facade.", trick = "LADDER MASTER", reward = 800},
	{id = "s_flag", map = "school", title = "Flagpole", desc = "Barber Pole or Orbit around the flagpole.", either = ["Barber Pole ↑", "Barber Pole ↓", "Orbit", "Pole Spin"], near = Vector3(-6, 6, -4), radius = 6.0, reward = 400},
	{id = "s_bus", map = "school", title = "School bus", desc = "In the back of the school bus and out the front (or the other way round).", gap = "School Bus Run", reward = 600},
	{id = "s_xmas", map = "school", title = "Christmas tree on the square", desc = "Orbit or Barber Pole around the big Christmas tree.", either = ["Orbit", "Barber Pole ↑", "Barber Pole ↓"], near = Vector3(31, 5, 13), radius = 9.0, reward = 400},
	# --- Huiskamer ---
	{id = "l_couch", map = "living", title = "Under the couch", desc = "Fly under the grey corner couch.", gap = "Couch Dive", reward = 250},
	{id = "l_bar", map = "living", title = "Open bar", desc = "Through the open bar into the kitchen.", gap = "Bar Hatch", reward = 300},
	{id = "l_fan", map = "living", title = "Ceiling fan", desc = "Orbit around the bedroom ceiling fan.", trick = "Orbit", near = Vector3(-0.28, 2.52, 15.68), radius = 3.0, reward = 400},
	{id = "l_arc", map = "living", title = "Arc lamp lap", desc = "Orbit or Barber Pole around the big arc lamp.", either = ["Orbit", "Barber Pole ↑", "Barber Pole ↓"], near = Vector3(-2.59, 1.4, 12.67), radius = 2.8, reward = 400},
	{id = "l_orange", map = "living", title = "Orange hoop", desc = "Through the hoop hanging from the top of the arc lamp.", gap = "Orange Hoop", reward = 600},
	{id = "l_lamphoop", map = "living", title = "Lamp hoop", desc = "Through the hoop tied to the arc lamp.", gap = "Lamp Hoop", reward = 600},
	{id = "l_blue", map = "living", title = "Blue hoop", desc = "Through the blue hoop under the ceiling lamp.", gap = "Blue Hoop", reward = 600},
	{id = "l_slide", map = "living", title = "Sliding door", desc = "Through the sliding door into the bedroom.", gap = "Sliding Door", reward = 250},
	# --- Utopia ---
	{id = "u_aqueduct", map = "utopia", title = "Aqueduct", desc = "Through one of the small upper arches of the aqueduct.", gap = "Upper Arch", reward = 400},
	{id = "u_lighthouse", map = "utopia", title = "Lighthouse", desc = "Barber Pole or Orbit around the lighthouse in the lake.", either = ["Orbit", "Barber Pole ↑", "Barber Pole ↓"], near = Vector3(14, 8, -182), radius = 8.0, reward = 400},
	{id = "u_arch", map = "utopia", title = "Stone arch", desc = "Through the big natural rock arch.", gap = "Sky Arch", reward = 300},
	{id = "u_falls", map = "utopia", title = "Behind the waterfall", desc = "Fly behind the big waterfall.", gap = "Behind The Falls", reward = 500},
	{id = "u_tree", map = "utopia", title = "Through the old tree", desc = "Through the hole in the giant tree.", gap = "Hollow Giant", reward = 400},
	{id = "u_flock", map = "utopia", title = "Fly with the swans", desc = "Bird Buddy next to the birds.", trick = "Bird Buddy", reward = 300},
	# --- Het Verloren Eiland ---
	{id = "i_hull", map = "island", title = "Ship's hull", desc = "Through the hole in the hull of the Meridian Star.", gap = "Hull Breach", reward = 400},
	{id = "i_fuselage", map = "island", title = "Through the fuselage", desc = "Fly straight through the plane's broken fuselage.", gap = "Fuselage Run", reward = 400},
	{id = "i_bungalow", map = "island", title = "Bungalow Run", desc = "In the front door, out the back window, in the residential camp.", gap = "Bungalow Run", reward = 400},
	{id = "i_stack", map = "island", title = "The chimney", desc = "Dive through the factory's hollow chimney.", gap = "Verdant Stack", reward = 600},
	{id = "i_corridor", map = "island", title = "Hospital corridor", desc = "Through the whole hospital corridor.", gap = "Hospital Corridor", reward = 500},
	{id = "i_cave", map = "island", title = "Behind the waterfall", desc = "Fly through the waterfall into the secret cave.", gap = "Secret Cave", reward = 600},
	{id = "i_hatch", map = "island", title = "The hatch", desc = "Climb out of the bunker through the shaft.", gap = "Hatch Climb", reward = 800},
	{id = "i_mast", map = "island", title = "Radio mast", desc = "Orbit or Barber Pole around the radio mast.", either = ["Orbit", "Barber Pole ↑", "Barber Pole ↓"], near = Vector3(95, 110, -562), radius = 30.0, reward = 500},
	{id = "i_crater", map = "island", title = "Crater dive", desc = "Dive into the volcano's crater.", gap = "Crater Dive", reward = 600},
	{id = "u_sun", map = "utopia", title = "Power Loop into the sun", desc = "Power Loop above the lake, with the sun in view.", trick = "Power Loop", near = Vector3(0, 12, -160), radius = 40.0, reward = 400},
]


static func for_map(map_id: String) -> Array:
	return SPOTS.filter(func(sp: Dictionary) -> bool: return sp.map == map_id)


## Controleer of deze gap/trick een spot afmaakt. Geeft de gehaalde spots terug.
static func check(map_id: String, name: String, is_gap: bool, pos: Vector3, s: float) -> Array:
	var out: Array = []
	for sp in for_map(map_id):
		if GameState.spots_done.has(sp.id):
			continue
		var hit := false
		if is_gap and sp.has("gap") and sp.gap == name:
			hit = true
		elif not is_gap and sp.has("trick") and sp.trick == name:
			hit = true
		elif sp.has("either") and name in sp.either:
			hit = true
		if hit and sp.has("near") and pos.distance_to((sp.near as Vector3) * s) > float(sp.radius) * s:
			hit = false
		if hit:
			out.append(sp)
	return out
