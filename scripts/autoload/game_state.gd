extends Node
## Voortgang van de speler: credits, onderdelen, huidige build, scores, instellingen.

const SAVE_PATH := "user://save.cfg"

var credits: int = 0
var unlocked_tier: int = 1
var owned: Array[String] = []
var build_ids: Dictionary = {}  # slot -> part id
var best_scores: Dictionary = {}  # level id -> int
var goals_reached: Dictionary = {}  # level id -> true
## Betaflight "Actual rates" (graden/s), gelijk voor roll/pitch/yaw.
const DEFAULT_RATES := {"center": 240.0, "max": 950.0, "expo": 0.4}
const OLD_DEFAULT_RATES := {"center": 180.0, "max": 670.0, "expo": 0.5}
var rates: Dictionary = DEFAULT_RATES.duplicate()
## Grootte van de beeldpixels (1 = scherp, 3-4 = retro pixel-look).
var pixel_size: int = 3
## Camerahoek (uptilt) in graden. CAMERA_ANGLE_AUTO = volgens het camera-onderdeel.
var camera_angle: int = -99
## Volumes 0..1
var vol_master: float = 0.8
var vol_music: float = 0.55
var vol_sfx: float = 0.8
var vol_motor: float = 0.6
## Trick School: les-id -> true als geleerd.
var lessons_done: Dictionary = {}

const CAMERA_ANGLE_AUTO := -99
const CAMERA_ANGLE_MIN := -10
const CAMERA_ANGLE_MAX := 60


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	save_game()


func current_build() -> DroneBuild:
	return DroneBuild.from_ids(build_ids)


## Camerahoek die echt gebruikt wordt voor deze build.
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
func record_result(level_id: String, score: int, finished: bool) -> Dictionary:
	var level := LevelDefs.get_level(level_id)
	var result := {
		"credits": 0, "new_best": false, "goal_reached": false,
		"first_goal": false, "tier_unlocked": 0,
	}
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
	cfg.set_value("player", "best_scores", best_scores)
	cfg.set_value("player", "goals_reached", goals_reached)
	cfg.set_value("settings", "rates", rates)
	cfg.set_value("settings", "pixel_size", pixel_size)
	cfg.set_value("settings", "camera_angle", camera_angle)
	cfg.set_value("settings", "vol_master", vol_master)
	cfg.set_value("settings", "vol_music", vol_music)
	cfg.set_value("settings", "vol_sfx", vol_sfx)
	cfg.set_value("settings", "vol_motor", vol_motor)
	cfg.set_value("player", "lessons_done", lessons_done)
	cfg.save(SAVE_PATH)


func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	credits = cfg.get_value("player", "credits", 0)
	unlocked_tier = cfg.get_value("player", "unlocked_tier", 1)
	owned.assign(cfg.get_value("player", "owned", PartsCatalog.STARTER_PARTS))
	build_ids = cfg.get_value("player", "build", {})
	best_scores = cfg.get_value("player", "best_scores", {})
	goals_reached = cfg.get_value("player", "goals_reached", {})
	rates = cfg.get_value("settings", "rates", rates)
	if rates == OLD_DEFAULT_RATES:
		rates = DEFAULT_RATES.duplicate()  # oude, tragere standaard-rates bijwerken
	pixel_size = cfg.get_value("settings", "pixel_size", pixel_size)
	camera_angle = cfg.get_value("settings", "camera_angle", camera_angle)
	vol_master = cfg.get_value("settings", "vol_master", vol_master)
	vol_music = cfg.get_value("settings", "vol_music", vol_music)
	vol_sfx = cfg.get_value("settings", "vol_sfx", vol_sfx)
	vol_motor = cfg.get_value("settings", "vol_motor", vol_motor)
	lessons_done = cfg.get_value("player", "lessons_done", {})
	# Onderdelen die niet meer bestaan opruimen.
	owned.assign(owned.filter(func(id: String) -> bool: return PartsCatalog.get_part(id) != null))
	if not current_build().is_valid():
		for id in PartsCatalog.STARTER_PARTS:
			if not owns(id):
				owned.append(id)
			build_ids[PartsCatalog.get_part(id).slot] = id
	return true
