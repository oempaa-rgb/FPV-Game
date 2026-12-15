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
	{id = "b_chimney", map = "bando", title = "Chimney Sweep", desc = "Vlieg onderin de holle schoorsteen in en er boven weer uit.", gap = "Chimney Sweep", reward = 400},
	{id = "b_bridgeloop", map = "bando", title = "Power Loop over de brug", desc = "Power Loop boven de ingestorte brug.", trick = "Power Loop", near = Vector3(0, 12, -30), radius = 16.0, reward = 400},
	{id = "b_gap", map = "bando", title = "Mind The Gap", desc = "Door het ontbrekende stuk van de brug.", gap = "Mind The Gap", reward = 250},
	{id = "b_skylight", map = "bando", title = "Skylight Dive", desc = "Duik door het kapotte glazen dak van de mall.", gap = "Skylight Dive", reward = 350},
	{id = "b_matty", map = "bando", title = "Matty langs de schoorsteen", desc = "Matty Flip vlak bij de grote schoorsteen.", trick = "Matty Flip", near = Vector3(-55, 30, -110), radius = 18.0, reward = 500},
	{id = "b_ladder", map = "bando", title = "Kantoortoren: Ladder Master", desc = "Alle 10 ramen van de toren met Split-S'en naar beneden.", trick = "LADDER MASTER", reward = 1500},
	{id = "b_murmur", map = "bando", title = "Eén met de zwerm", desc = "Vlieg mee in de murmuration.", trick = "Murmuration", reward = 400},
	{id = "b_dive", map = "bando", title = "Tower Dive", desc = "Dive langs de nieuwe kantoortoren.", trick = "Dive", near = Vector3(85, 30, -150), radius = 25.0, reward = 400},
	# --- School ---
	{id = "s_hall", map = "school", title = "Gangrace", desc = "Door de hele lange gang zonder iets te raken.", gap = "Hallway Rush", reward = 250},
	{id = "s_hoop", map = "school", title = "Driepunter", desc = "Door de basketbalring in de gymzaal.", gap = "Nothing But Net", reward = 400},
	{id = "s_stairs", map = "school", title = "Trappenhuis", desc = "Duik door het trappenhuis van boven naar beneden.", gap = "Stairwell Drop", reward = 350},
	{id = "s_ladder", map = "school", title = "Ramen-ladder", desc = "Split-S de ramen van de gevel af.", trick = "LADDER MASTER", reward = 800},
	{id = "s_flag", map = "school", title = "Vlaggenmast", desc = "Barber Pole of Orbit rond de vlaggenmast.", either = ["Barber Pole ↑", "Barber Pole ↓", "Orbit", "Pole Spin"], near = Vector3(-6, 6, -4), radius = 6.0, reward = 400},
	# --- Huiskamer ---
	{id = "l_couch", map = "living", title = "Onder de bank", desc = "Vlieg onder de bank door.", gap = "Couch Dive", reward = 250},
	{id = "l_shelf", map = "living", title = "Boekenkast", desc = "Door het gat in de boekenkast.", gap = "Bookshelf Slot", reward = 300},
	{id = "l_fan", map = "living", title = "Plafondventilator", desc = "Orbit rond de lamp/ventilator.", trick = "Orbit", near = Vector3(0.5, 1.8, 4.4), radius = 3.0, reward = 400},
	{id = "l_cat", map = "living", title = "Kattenluik", desc = "Door het kattenluik naar de keuken.", gap = "Cat Flap", reward = 500},
	# --- Utopia ---
	{id = "u_arch", map = "utopia", title = "Stenen boog", desc = "Door de grote natuurlijke rotsboog.", gap = "Sky Arch", reward = 300},
	{id = "u_falls", map = "utopia", title = "Achter de waterval", desc = "Vlieg achter de grote waterval langs.", gap = "Behind The Falls", reward = 500},
	{id = "u_tree", map = "utopia", title = "Door de oude boom", desc = "Door het gat in de reuzenboom.", gap = "Hollow Giant", reward = 400},
	{id = "u_flock", map = "utopia", title = "Vlieg met de zwanen", desc = "Bird Buddy naast de vogels.", trick = "Bird Buddy", reward = 300},
	{id = "u_sun", map = "utopia", title = "Power Loop in de zon", desc = "Power Loop boven het meer, met de zon in beeld.", trick = "Power Loop", near = Vector3(0, 12, -160), radius = 40.0, reward = 400},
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
