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
	# Leaderboard: de 10 beste runs (op afstand) blijven bewaard, met datum.
	var runs: Array = cur.get("runs", [])
	if dist >= 5.0:
		runs.append({dist = snappedf(dist, 0.1), score = score, date = Time.get_date_string_from_system(), tries = int(cur.get("tries", 0)) + 1})
		runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) > float(b.dist))
		runs.resize(mini(runs.size(), 10))
	cur.runs = runs
	cur.tries = int(cur.get("tries", 0)) + 1
	training[course] = cur
	save()
	return rec


static func course_unlocked(i: int) -> bool:
	ensure()
	if i <= 0:
		return true
	if i >= SBStory.COURSES.size():
		return false
	if best_dist(SBStory.COURSES[i - 1].id) >= PASS_DIST:
		return true
	# Oude saves: een module die je al eens gevlogen hebt (of een latere) blijft open,
	# ook al zijn er nieuwe modules tussen gekomen.
	for k in range(i, SBStory.COURSES.size()):
		if best_dist(SBStory.COURSES[k].id) > 0.0:
			return true
	return false


## Je eigen runs van een module (beste eerst), elk {dist, score, date, tries}.
static func runs(course: String) -> Array:
	ensure()
	return (training.get(course, {}) as Dictionary).get("runs", [])


static func tries(course: String) -> int:
	ensure()
	return int((training.get(course, {}) as Dictionary).get("tries", 0))


## Leaderboard van een module: rivalen plus jouw 5 beste runs, gesorteerd op afstand.
## Elk item: {name, dist, you, date}.
static func leaderboard(course: String) -> Array:
	var f: float = SBStory.RIVAL_F.get(course, 1.0)
	var out: Array = []
	for r: Array in SBStory.RIVALS:
		out.append({name = r[0], dist = float(r[1]) * f, you = false, date = ""})
	var mine := runs(course)
	if mine.is_empty() and best_dist(course) > 0.0:
		mine = [{dist = best_dist(course), date = ""}]
	for k in mini(mine.size(), 5):
		out.append({name = "YOU", dist = float(mine[k].dist), you = true, date = String(mine[k].get("date", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) > float(b.dist))
	return out


## Plek van je beste run op het leaderboard (1 = bovenaan), 0 als je nog niet gevlogen hebt.
static func rank(course: String) -> int:
	var lb := leaderboard(course)
	for k in lb.size():
		if lb[k].you:
			return k + 1
	return 0


## Eerstvolgende rivaal boven je beste run: {name, dist} of leeg.
static func next_rival(course: String) -> Dictionary:
	var best := best_dist(course)
	var f: float = SBStory.RIVAL_F.get(course, 1.0)
	var nxt := {}
	for r: Array in SBStory.RIVALS:
		var d := float(r[1]) * f
		if d > best and (nxt.is_empty() or d < float(nxt.dist)):
			nxt = {name = r[0], dist = d}
	return nxt


## Hoogste medaille (index in SBStory.MEDALS) voor een afstand, -1 = geen.
static func medal_for(dist: float) -> int:
	var m := -1
	for k in SBStory.MEDALS.size():
		if dist >= float(SBStory.MEDALS[k][0]):
			m = k
	return m


## Totaal aantal medailles (brons+zilver+goud telt als 3) over alle modules.
static func medal_count() -> int:
	var n := 0
	for c: Dictionary in SBStory.COURSES:
		n += medal_for(best_dist(c.id)) + 1
	return n


## Missies gaan open als Full Acro gehaald is.
static func missions_unlocked() -> bool:
	ensure()
	return best_dist("combined") >= PASS_DIST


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
