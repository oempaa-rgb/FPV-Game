extends Node
## Voortgang van de speler: credits, onderdelen, huidige build, scores, instellingen.

const SAVE_PATH := "user://save.cfg"

var credits: int = 0
# Terug uit Starbreaker naar FPV Trick Run: meteen het FPV-menu, niet het keuzescherm
var skip_mode_select := false
## Waar je na Starbreaker heen gaat: -1 = startscherm, 1 = Survival, 2 = Freestyle, 3 = Multiplayer
var start_target := 3
var unlocked_tier: int = 1
var owned: Array[String] = []
var build_ids: Dictionary = {}  # slot -> part id
## Opgeslagen builds met een eigen naam: naam -> build_ids (laden in de garage of multiplayer-lobby)
var saved_builds: Dictionary = {}
## Lak en LEDs van je drone (garage): frame/props/motors/led -> html-kleur. Ontbreekt = standaardkleur.
var livery: Dictionary = {}
var best_scores: Dictionary = {}  # level id -> int
var goals_reached: Dictionary = {}  # level id -> true
## Betaflight "Actual rates" (graden/s), gelijk voor roll/pitch/yaw.
const DEFAULT_RATES := {"center": 240.0, "max": 950.0, "expo": 0.4}
const OLD_DEFAULT_RATES := {"center": 180.0, "max": 670.0, "expo": 0.5}
var rates: Dictionary = DEFAULT_RATES.duplicate()
## Per as eigen rates (zoals de rates-tabel in Betaflight). Begint gelijk aan `rates`.
const AXES := ["roll", "pitch", "yaw"]
var axis_rates: Dictionary = {}


## Rates van één as: {center, max, expo}.
func rate_for(axis: String) -> Dictionary:
	if not axis_rates.has(axis):
		axis_rates[axis] = rates.duplicate()
	return axis_rates[axis]


## Eén waarde van één as aanpassen.
func set_rate(axis: String, key: String, v: float) -> void:
	rate_for(axis)[key] = v


## Een waarde voor alle assen tegelijk (de oude, gedeelde instelling).
func set_all_rates(key: String, v: float) -> void:
	rates[key] = v
	for a: String in AXES:
		rate_for(a)[key] = v


func reset_rates() -> void:
	rates = DEFAULT_RATES.duplicate()
	axis_rates.clear()
	for a: String in AXES:
		axis_rates[a] = DEFAULT_RATES.duplicate()
## Grootte van de beeldpixels (1 = scherp, 3-4 = retro pixel-look).
var pixel_size: int = 3
## Camerahoek (uptilt) in graden. CAMERA_ANGLE_AUTO = volgens het camera-onderdeel.
var camera_angle: int = -99
## Experimental branch only: selectable flight model, applied when starting a flight.
var flight_physics: String = "realistic"
## Volumes 0..1
var vol_master: float = 0.8
var vol_music: float = 0.55
## Muziek aan/uit (knop rechtsboven in elk menu, of M)
var music_on: bool = true
var vol_sfx: float = 0.8
var vol_motor: float = 0.6
## Trick School: les-id -> true als geleerd.
var lessons_done: Dictionary = {}
## Trick School-uitdagingen van de coach die al beloond zijn ("les:uitdaging" -> true).
var coach_done: Dictionary = {}
## Dag of nacht (keuze in het hoofdmenu).
var day_mode: bool = false
var lore_voice: bool = true
## Zwerm-survival: gekozen moeilijkheid (0 makkelijk, 1 normaal, 2 zwaar) en beste run.
var swarm_difficulty: int = 1
var swarm_best: Dictionary = {}
var town_best: Dictionary = {}
var hill_best: Dictionary = {}
## Ruimtestation-survival: beste run.
var space_best: Dictionary = {}
## Survival-perks (SwarmPerks): totalen over alle runs (kills per wapen-id, "_time" in seconden),
## welke perks vrijgespeeld zijn en welke aan staan voor de volgende run.
var perk_stats: Dictionary = {}
var perks_unlocked: Array = []
var perks_on: Array = []
## OSD-stijl in beeld: "betaflight", "minimal", "dji", "race".
var osd_preset: String = "betaflight"
## Fisheye-lens zoals echte FPV-camera's: "off", "light" of "strong".
var fisheye: String = "light"
## Videoverbinding: "hd" (digitaal, strak beeld) of "analog" (ruis en breakup bij slecht signaal).
var video_link: String = "hd"
var ghost_enabled: bool = true
## Intro-film bij het opstarten
var intro_enabled: bool = true
## Scorebord: level-id -> lijst van {score, date, time, crashes, drone} (top 10).
var score_history: Dictionary = {}
## Spot-challenges die je gehaald hebt (id -> true).
var spots_done: Dictionary = {}
## Dojo: hoogste level dat je gehaald hebt (0..100).
var dojo_cleared: int = 0
## Dojo-oefenmodus: beste resultaat per onderdeel (Laser Survival: seconden, de rest: rondes).
var dojo_best: Dictionary = {}
## Snelste race-tijd per vrije map (seconden).
var race_times: Dictionary = {}
## Beste race per level: {gates, total, time}. Meer gates wint; bij gelijk aantal de snelste tijd.
var race_gates: Dictionary = {}

const CAMERA_ANGLE_AUTO := -99
const CAMERA_ANGLE_MIN := -10
const CAMERA_ANGLE_MAX := 60


## Broodkruimels: de laatste stappen van het spel, na elke stap meteen naar schijf geschreven.
## Crasht het spel zonder log (bv. in de grafische driver of de Windows-spraak), dan staat
## bij de volgende start nog in user://crumbs.txt wat het als laatste deed.
const CRUMB_FILE := "user://crumbs.txt"
const CRUMB_CLEAN := "== netjes afgesloten =="
var _crumbs: PackedStringArray = []
## Wat er bij de vorige keer als laatste gebeurde, als die niet netjes werd afgesloten ("" = wel netjes).
var last_crash := ""


func crumb(step: String) -> void:
	var line := "%7.1f s  %s" % [Time.get_ticks_msec() / 1000.0, step]
	_crumbs.append(line)
	if _crumbs.size() > 25:
		_crumbs.remove_at(0)
	var f := FileAccess.open(CRUMB_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_crumbs) + "\n")
		f.flush()


func _read_old_crumbs() -> void:
	if not FileAccess.file_exists(CRUMB_FILE):
		return
	var old := FileAccess.get_file_as_string(CRUMB_FILE).strip_edges()
	if old == "" or old.ends_with(CRUMB_CLEAN):
		return
	var lines := old.split("\n")
	last_crash = lines[lines.size() - 1].substr(10).strip_edges()
	print("VORIGE SESSIE NIET NETJES AFGESLOTEN (crash of stop-knop). Laatste stappen:")
	for l in lines:
		print("   ", l)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		crumb(CRUMB_CLEAN)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_read_old_crumbs()
	crumb("spel gestart")
	UI.use_pixel_font()
	if not load_game():
		new_game()


func new_game() -> void:
	credits = 0
	unlocked_tier = 1
	owned = PartsCatalog.STARTER_PARTS.duplicate()
	build_ids = {}
	for id in owned:
		var p := PartsCatalog.get_part(id)
		build_ids[p.slot] = id
	best_scores = {}
	goals_reached = {}
	lessons_done = {}
	coach_done = {}
	perk_stats = {}
	perks_unlocked = []
	perks_on = []
	score_history = {}
	spots_done = {}
	dojo_cleared = 0
	dojo_best = {}
	race_times = {}
	race_gates = {}
	save_game()


func current_build() -> DroneBuild:
	var b := DroneBuild.from_ids(build_ids)
	b.livery = livery.duplicate()
	if b.part("camera") != null:
		b.livery["cam_tilt"] = camera_angle_for(b)
	return b


## Kleur kiezen voor een deel van de drone ("" = terug naar de standaardkleur).
func set_livery(key: String, html: String) -> void:
	if html == "":
		livery.erase(key)
	else:
		livery[key] = html
	save_game()


## Huidige build onder een naam bewaren (zelfde naam = overschrijven).
func save_build_as(name: String) -> void:
	name = name.strip_edges().left(20)
	if name == "":
		return
	saved_builds[name] = build_ids.duplicate()
	save_game()


## Opgeslagen build weer gebruiken. Onderdelen die je niet (meer) hebt worden overgeslagen.
func load_saved_build(name: String) -> bool:
	if not saved_builds.has(name):
		return false
	var ids: Dictionary = (saved_builds[name] as Dictionary).duplicate()
	for slot: Variant in ids.keys():
		if not owned.has(ids[slot]):
			ids.erase(slot)
	build_ids.merge(ids, true)
	save_game()
	return true


func delete_saved_build(name: String) -> void:
	saved_builds.erase(name)
	save_game()


## Camerahoek die echt gebruikt wordt voor deze build.
## Sterkte van de fisheye-vervorming (post-shader) en hoeveel breder de camera dan kijkt.
## De lens vergroot het midden, dus de camera kijkt breder: midden blijft even groot,
## aan de randen zie je veel meer (net als een echte FPV-lens).
func fisheye_k() -> float:
	return {"off": 0.0, "light": 0.3, "strong": 0.45}.get(fisheye, 0.3)


func fisheye_fov(cam_fov: float) -> float:
	match fisheye:
		"off":
			return clampf(cam_fov * 0.85, 70.0, 125.0)
		"strong":
			return clampf(cam_fov * 1.12, 95.0, 150.0)
	return clampf(cam_fov * 1.0, 85.0, 138.0)


## Waar een punt van het (onvervormde) camerabeeld na de fisheye op het scherm komt.
## p en size in schermpixels. Omgekeerde van de vervorming in pixel_post.gdshader.
func fisheye_point(p: Vector2, size: Vector2) -> Vector2:
	var k := fisheye_k()
	if k <= 0.001 or size.y <= 0.0:
		return p
	var asp := size.x / size.y
	var src := (p / size - Vector2(0.5, 0.5)) * Vector2(asp, 1.0)
	var rc2 := 0.25 * (asp * asp + 1.0)
	var rs := src.length()
	if rs < 0.00001:
		return p
	# r * ((1 - k) + k * r^2 / rc2) = rs  (Newton)
	var r := rs
	for i in 6:
		var f := r * ((1.0 - k) + k * r * r / rc2) - rs
		var df := (1.0 - k) + 3.0 * k * r * r / rc2
		r -= f / df
	var dst := src / rs * r
	return (dst / Vector2(asp, 1.0) + Vector2(0.5, 0.5)) * size


func camera_angle_for(b: DroneBuild) -> float:
	if camera_angle < CAMERA_ANGLE_MIN:
		return b.camera_tilt()
	return float(camera_angle)


## Les afronden. Geeft de beloning terug (0 als je hem al eerder haalde).
func complete_lesson(id: String, reward: int) -> int:
	if lessons_done.has(id):
		return 0
	lessons_done[id] = true
	credits += reward
	save_game()
	return reward


func owns(id: String) -> bool:
	return id in owned


func can_buy(id: String) -> bool:
	var p := PartsCatalog.get_part(id)
	return p != null and not owns(id) and p.tier <= unlocked_tier and credits >= p.price


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	credits -= PartsCatalog.get_part(id).price
	owned.append(id)
	save_game()
	return true


## Zet een onderdeel op de drone. Bij een ander frame worden passende
## motoren/props die je al hebt automatisch gekozen.
func equip(id: String) -> void:
	var p := PartsCatalog.get_part(id)
	if p == null or not owns(id):
		return
	build_ids[p.slot] = id
	if p.slot == "frame":
		for slot in ["motors", "props"]:
			var cur := PartsCatalog.get_part(build_ids.get(slot, ""))
			if cur != null and cur.size_class == p.size_class:
				continue
			for cand in PartsCatalog.for_slot(slot):
				if owns(cand.id) and cand.size_class == p.size_class:
					build_ids[slot] = cand.id
					break
		var bat := PartsCatalog.get_part(build_ids.get("battery", ""))
		var mot := PartsCatalog.get_part(build_ids.get("motors", ""))
		if bat != null and mot != null and (bat.cells > mot.max_cells or bat.cells < mot.rated_cells):
			for cand in PartsCatalog.for_slot("battery"):
				if owns(cand.id) and cand.cells == mot.rated_cells:
					build_ids["battery"] = cand.id
					break
	save_game()


func level_unlocked(level: Dictionary) -> bool:
	return int(level.tier) <= unlocked_tier


## Verwerkt een gevlogen run. Geeft info terug voor het resultatenscherm.
func record_result(level_id: String, score: int, finished: bool, extra: Dictionary = {}) -> Dictionary:
	var level := LevelDefs.get_level(level_id)
	var result := {
		"credits": 0, "new_best": false, "goal_reached": false,
		"first_goal": false, "tier_unlocked": 0,
	}
	# Dynamic training modes have their own results and no registered score goal.
	if not level.has("goal") or not level.has("tier"):
		return result
	_add_history(level_id, score, extra)
	var earned := int(score / 10.0)
	if not finished:
		earned = int(earned * 0.5)
	if score > int(best_scores.get(level_id, 0)):
		best_scores[level_id] = score
		result.new_best = true
	if finished and score >= int(level.goal):
		result.goal_reached = true
		if not goals_reached.has(level_id):
			goals_reached[level_id] = true
			result.first_goal = true
			earned += 500 * int(level.tier)
	credits += earned
	result.credits = earned
	# Volgende tier open als alle doelen van de huidige tier gehaald zijn.
	while unlocked_tier < LevelDefs.max_tier() and _tier_complete(unlocked_tier):
		unlocked_tier += 1
		result.tier_unlocked = unlocked_tier
	save_game()
	return result


func _add_history(level_id: String, score: int, extra: Dictionary) -> void:
	if score <= 0:
		return
	var frame := current_build().part("frame")
	var entry := {
		"score": score,
		"date": Time.get_date_string_from_system(),
		"time": float(extra.get("time", 0.0)),
		"crashes": int(extra.get("crashes", 0)),
		"drone": frame.display_name if frame != null else "",
	}
	var list: Array = score_history.get(level_id, [])
	list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.score) > int(b.score))
	if list.size() > 10:
		list.resize(10)
	score_history[level_id] = list


## Race-tijd opslaan; geeft true bij een nieuw record.
func record_race(map_id: String, t: float) -> bool:
	var best: float = race_times.get(map_id, 0.0)
	if best <= 0.0 or t < best:
		race_times[map_id] = t
		save_game()
		return true
	return false


## Gates + tijd van een gehaalde race opslaan; true bij een nieuw record.
## Eerst telt het aantal gates (meer = beter), pas bij gelijk aantal de snelste tijd.
func record_gates(level_id: String, gates: int, total: int, t: float) -> bool:
	var old: Dictionary = race_gates.get(level_id, {})
	var better := old.is_empty() or gates > int(old.get("gates", 0)) \
		or (gates == int(old.get("gates", 0)) and t < float(old.get("time", INF)))
	if better:
		race_gates[level_id] = {gates = gates, total = total, time = t}
		save_game()
	return better


func complete_spot(id: String, reward: int) -> int:
	if spots_done.has(id):
		return 0
	spots_done[id] = true
	credits += reward
	save_game()
	return reward


func _tier_complete(tier: int) -> bool:
	for l in LevelDefs.for_tier(tier):
		if l.get("bonus", false):
			continue  # bonuslevels tellen niet mee voor het ontgrendelen
		if not goals_reached.has(l.id):
			return false
	return true


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "credits", credits)
	cfg.set_value("player", "unlocked_tier", unlocked_tier)
	cfg.set_value("player", "owned", owned)
	cfg.set_value("player", "build", build_ids)
	cfg.set_value("player", "saved_builds", saved_builds)
	cfg.set_value("player", "livery", livery)
	cfg.set_value("player", "best_scores", best_scores)
	cfg.set_value("player", "goals_reached", goals_reached)
	cfg.set_value("settings", "rates", rates)
	cfg.set_value("settings", "axis_rates", axis_rates)
	cfg.set_value("settings", "pixel_size", pixel_size)
	cfg.set_value("settings", "camera_angle", camera_angle)
	cfg.set_value("settings", "flight_physics", flight_physics)
	cfg.set_value("settings", "vol_master", vol_master)
	cfg.set_value("settings", "vol_music", vol_music)
	cfg.set_value("settings", "music_on", music_on)
	cfg.set_value("settings", "vol_sfx", vol_sfx)
	cfg.set_value("settings", "vol_motor", vol_motor)
	cfg.set_value("player", "lessons_done", lessons_done)
	cfg.set_value("player", "coach_done", coach_done)
	cfg.set_value("player", "perk_stats", perk_stats)
	cfg.set_value("player", "perks_unlocked", perks_unlocked)
	cfg.set_value("player", "perks_on", perks_on)
	cfg.set_value("player", "score_history", score_history)
	cfg.set_value("player", "spots_done", spots_done)
	cfg.set_value("player", "dojo_cleared", dojo_cleared)
	cfg.set_value("player", "dojo_best", dojo_best)
	cfg.set_value("player", "race_times", race_times)
	cfg.set_value("player", "race_gates", race_gates)
	cfg.set_value("settings", "day_mode", day_mode)
	cfg.set_value("settings", "lore_voice", lore_voice)
	cfg.set_value("settings", "swarm_difficulty", swarm_difficulty)
	cfg.set_value("progress", "swarm_best", swarm_best)
	cfg.set_value("progress", "town_best", town_best)
	cfg.set_value("progress", "hill_best", hill_best)
	cfg.set_value("progress", "space_best", space_best)
	cfg.set_value("settings", "osd_preset", osd_preset)
	cfg.set_value("settings", "fisheye", fisheye)
	cfg.set_value("settings", "video_link", video_link)
	cfg.set_value("settings", "ghost_enabled", ghost_enabled)
	cfg.set_value("settings", "intro_enabled", intro_enabled)
	cfg.save(SAVE_PATH)


func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	credits = cfg.get_value("player", "credits", 0)
	unlocked_tier = cfg.get_value("player", "unlocked_tier", 1)
	owned.assign(cfg.get_value("player", "owned", PartsCatalog.STARTER_PARTS))
	build_ids = cfg.get_value("player", "build", {})
	saved_builds = cfg.get_value("player", "saved_builds", {})
	var lv: Variant = cfg.get_value("player", "livery", {})
	livery = lv if lv is Dictionary else {}
	best_scores = cfg.get_value("player", "best_scores", {})
	goals_reached = cfg.get_value("player", "goals_reached", {})
	rates = cfg.get_value("settings", "rates", rates)
	if rates == OLD_DEFAULT_RATES:
		rates = DEFAULT_RATES.duplicate()  # oude, tragere standaard-rates bijwerken
	axis_rates = cfg.get_value("settings", "axis_rates", {})
	pixel_size = cfg.get_value("settings", "pixel_size", pixel_size)
	camera_angle = cfg.get_value("settings", "camera_angle", camera_angle)
	flight_physics = cfg.get_value("settings", "flight_physics", "realistic")
	if flight_physics != "realistic" and flight_physics != "arcade":
		flight_physics = "realistic"
	vol_master = cfg.get_value("settings", "vol_master", vol_master)
	vol_music = cfg.get_value("settings", "vol_music", vol_music)
	music_on = cfg.get_value("settings", "music_on", true)
	vol_sfx = cfg.get_value("settings", "vol_sfx", vol_sfx)
	vol_motor = cfg.get_value("settings", "vol_motor", vol_motor)
	lessons_done = cfg.get_value("player", "lessons_done", {})
	coach_done = cfg.get_value("player", "coach_done", {})
	perk_stats = cfg.get_value("player", "perk_stats", {})
	perks_unlocked = cfg.get_value("player", "perks_unlocked", [])
	perks_on = cfg.get_value("player", "perks_on", [])
	score_history = cfg.get_value("player", "score_history", {})
	spots_done = cfg.get_value("player", "spots_done", {})
	dojo_cleared = int(cfg.get_value("player", "dojo_cleared", 0))
	dojo_best = cfg.get_value("player", "dojo_best", {})
	race_times = cfg.get_value("player", "race_times", {})
	race_gates = cfg.get_value("player", "race_gates", {})
	day_mode = cfg.get_value("settings", "day_mode", false)
	lore_voice = cfg.get_value("settings", "lore_voice", true)
	swarm_difficulty = cfg.get_value("settings", "swarm_difficulty", 1)
	swarm_best = cfg.get_value("progress", "swarm_best", {})
	town_best = cfg.get_value("progress", "town_best", {})
	hill_best = cfg.get_value("progress", "hill_best", {})
	space_best = cfg.get_value("progress", "space_best", {})
	osd_preset = cfg.get_value("settings", "osd_preset", "betaflight")
	fisheye = cfg.get_value("settings", "fisheye", "light")
	video_link = cfg.get_value("settings", "video_link", "hd")
	ghost_enabled = cfg.get_value("settings", "ghost_enabled", true)
	intro_enabled = cfg.get_value("settings", "intro_enabled", true)
	# Onderdelen die niet meer bestaan opruimen.
	owned.assign(owned.filter(func(id: String) -> bool: return PartsCatalog.get_part(id) != null))
	if not current_build().is_valid():
		for id in PartsCatalog.STARTER_PARTS:
			if not owns(id):
				owned.append(id)
			build_ids[PartsCatalog.get_part(id).slot] = id
	return true
