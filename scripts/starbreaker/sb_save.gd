class_name SBSave
extends RefCounted
## Voortgang van Starbreaker (los van de rest van het spel, eigen bestand).
## - training: beste afstand (meter) en score per oefenparcours
## - missions: welke missies gehaald zijn (+ beste tijd en aantal kills)

const PATH := "user://starbreaker.cfg"
## Afstand (meter) die je in een parcours moet halen om het volgende te ontgrendelen.
const PASS_DIST := 250.0

static var _loaded := false
static var training: Dictionary = {}  # course id -> {dist, score}
static var missions: Dictionary = {}  # mission id -> {time, kills}
static var seen_intro := false
## Moeilijkheid van Starbreaker: 0 Easy, 1 Medium, 2 Hard, 3 Insanity.
static var difficulty := 1
const DIFF_NAMES := ["EASY", "MEDIUM", "HARD", "INSANITY"]


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	training = cfg.get_value("sb", "training", {})
	missions = cfg.get_value("sb", "missions", {})
	seen_intro = cfg.get_value("sb", "seen_intro", false)
	difficulty = clampi(int(cfg.get_value("sb", "difficulty", 1)), 0, 3)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sb", "training", training)
	cfg.set_value("sb", "missions", missions)
	cfg.set_value("sb", "seen_intro", seen_intro)
	cfg.set_value("sb", "difficulty", difficulty)
	cfg.save(PATH)


static func best_dist(course: String) -> float:
	ensure()
	return float((training.get(course, {}) as Dictionary).get("dist", 0.0))


static func best_score(course: String) -> int:
	ensure()
	return int((training.get(course, {}) as Dictionary).get("score", 0))


## Bewaart een run; geeft true als het een nieuw record is (afstand).
static func record_training(course: String, dist: float, score: int) -> bool:
	ensure()
	var cur: Dictionary = training.get(course, {})
	var rec := dist > float(cur.get("dist", 0.0))
	if rec:
		cur.dist = dist
	if score > int(cur.get("score", 0)):
		cur.score = score
	training[course] = cur
	save()
	return rec


static func course_unlocked(i: int) -> bool:
	ensure()
	if i <= 0:
		return true
	return best_dist(SBStory.COURSES[i - 1].id) >= PASS_DIST


## Missies gaan open als de eerste drie oefenparcoursen gehaald zijn.
static func missions_unlocked() -> bool:
	return course_unlocked(3)


static func mission_done(id: String) -> bool:
	ensure()
	return missions.has(id)


## Missie i van campagne c (1 = Sterrenfort, 2 = Ground War) speelbaar?
static func mission_unlocked(i: int, c := 1) -> bool:
	if not campaign_unlocked(c):
		return false
	if i <= 0:
		return true
	return mission_done(SBStory.list(c)[i - 1].id)


## Campagne 2 gaat open als alle missies van campagne 1 gehaald zijn.
static func campaign_unlocked(c: int) -> bool:
	if c <= 1:
		return missions_unlocked()
	return missions_unlocked() and campaign_done(c - 1)


static func campaign_done(c: int) -> bool:
	for m: Dictionary in SBStory.list(c):
		if not mission_done(String(m.id)):
			return false
	return true


static func record_mission(id: String, t: float, kills: int) -> void:
	ensure()
	var cur: Dictionary = missions.get(id, {})
	if cur.is_empty() or t < float(cur.get("time", 1e9)):
		cur.time = t
	cur.kills = maxi(kills, int(cur.get("kills", 0)))
	missions[id] = cur
	save()


static func reset() -> void:
	training = {}
	missions = {}
	seen_intro = false
	_loaded = true
	save()
