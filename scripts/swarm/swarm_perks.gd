class_name SwarmPerks
extends RefCounted
## Perks voor Survival: je speelt ze vrij door survival te spelen (kills met een wapen, golven, tijd)
## en zet er vóór een nieuwe run maximaal MAX_ON aan. Ze maken een wapen of ability sterker of anders.
##
## unlock: {src = wapen-id (of lijst), kills = n}  → totaal aantal kills met dat wapen over alle runs
##         {wave = n}                               → één keer golf n halen
##         {time = s}                               → in totaal s seconden survival gespeeld

const MAX_ON := 3

const PERKS := {
	"web_cutter": {name = "Web Cutter", weapon = "Boomerang Disc / Overcharge", color = Color(0.6, 1.0, 0.4),
		info = "With the Boomerang Disc or Overcharge, webs that catch you are cut or zapped at once: no sticking, no damage.",
		unlock = {src = ["disc", "blades"], kills = 300}},
	"disc_harvest": {name = "Harvester", weapon = "Boomerangs", color = Color(1.0, 0.65, 0.2),
		info = "Your orbiting Boomerangs collect energy orbs they swing past and deliver them to you.",
		unlock = {src = ["disc"], kills = 400}},
	"heat_seekers": {name = "Heat Seekers", weapon = "Missiles", color = Color(1.0, 0.3, 0.3),
		info = "Your heat-seeking missiles turn harder and fly faster. Up to +100% heat damage instead of +60%; bosses are always the first target. The 20% chance to miss still applies.",
		unlock = {src = ["missiles"], kills = 300}},
	# (id blijft "bomb_lure" zodat opgeslagen perks blijven werken)
	"bomb_lure": {name = "Cluster Mines", weapon = "Lure Mines", color = Color(0.45, 0.9, 1.0),
		info = "When a Lure Mine blows, it throws out 3 small mines that suck the swarm in again and blow. Chain reaction!",
		unlock = {src = ["cryo", "bombs"], kills = 300}},
	"regen_shield": {name = "Nanoshield", weapon = "Nanobots", color = Color(0.4, 1.0, 0.7),
		info = "With Nanobots: when your HP is full, the repair goes into a blue overshield that takes hits first.",
		unlock = {time = 1200.0}},
	"flip_combo": {name = "Blast Shield", weapon = "Flip Blast", color = Color(1.0, 0.6, 0.2),
		info = "Your Flip Blast also gives you a shield for 3 seconds.",
		unlock = {src = ["flip_blast"], kills = 100}},
	"web_dash": {name = "Web Breaker", weapon = "Throttle Punch", color = Color(0.85, 0.95, 1.0),
		info = "Your throttle-punch dash tears through spider webs: dash while stuck to break free, and during a dash webs can't catch you.",
		unlock = {src = ["punch"], kills = 60}},
	"lasting_shield": {name = "Iron Bubble", weapon = "Roll / Flip Shield", color = Color(0.35, 0.8, 1.0),
		info = "Roll Shield (insects) or Flip Shield (space) does not fade: it stays until the shield points are used up.",
		unlock = {wave = 10}},
	"burning_beam": {name = "Scorched Earth", weapon = "Sweep Laser", color = Color(1.0, 0.25, 0.35),
		info = "Enemies hit by Sweep Laser burn for an extra 50% of the actual damage dealt over 3 seconds. Stacks with the rank 3 burn (+100% total) and heats up targets for missiles.",
		unlock = {src = ["beam"], kills = 300}},
	"wingman_hunter": {name = "Monster Hunter", weapon = "Wingman Drone", color = Color(0.55, 1.0, 0.6),
		info = "Wingmen hunt spiders and bosses first, see twice as far and fly out on their own to chase them.",
		unlock = {src = ["wingman"], kills = 300}},
	"gust_boom": {name = "Hurricane", weapon = "Prop Wash", color = Color(0.75, 0.95, 1.0),
		info = "Every 3rd Prop Wash bursts into a massive shockwave all around you with 10x the reach.",
		unlock = {src = ["gust"], kills = 300}},
	"big_magnet": {name = "Mega Magnet", weapon = "Magnet Clamp", color = Color(0.35, 0.75, 1.0),
		info = "Magnet Clamp is twice as big: grabs from twice as far, pulls harder and the crash blast is twice as big.",
		unlock = {src = ["tractor"], kills = 200}},
	"larva_medic": {name = "Medic Wing", weapon = "Wingman Drone", color = Color(0.4, 1.0, 0.35),
		info = "When your HP is low, a wingman flies off to the nearest larva, picks it up and brings it to you (+20 HP).",
		unlock = {src = ["wingman"], kills = 150}},
}


## Hoe ver je bent met vrijspelen: [huidig, doel].
static func progress(id: String) -> Array:
	var u: Dictionary = PERKS[id].unlock
	var tot: Dictionary = GameState.perk_stats
	if u.has("kills"):
		var n := 0
		for src: String in u.src:
			n += int(tot.get(src, 0))
		return [n, int(u.kills)]
	if u.has("wave"):
		var w := maxi(int(GameState.swarm_best.get("wave", 0)), int(GameState.space_best.get("wave", 0)))
		return [w, int(u.wave)]
	return [int(float(tot.get("_time", 0.0)) / 60.0), int(float(u.time) / 60.0)]


## Tekst bij een perk die nog op slot zit.
static func goal_text(id: String) -> String:
	var u: Dictionary = PERKS[id].unlock
	var pr := progress(id)
	if u.has("kills"):
		return "Unlock: %d kills with %s (%d/%d)" % [pr[1], String(PERKS[id].weapon), mini(pr[0], pr[1]), pr[1]]
	if u.has("wave"):
		return "Unlock: reach wave %d (best %d)" % [pr[1], pr[0]]
	return "Unlock: play %d minutes of survival (%d/%d)" % [pr[1], mini(pr[0], pr[1]), pr[1]]


static func unlocked(id: String) -> bool:
	return id in GameState.perks_unlocked


static func is_on(id: String) -> bool:
	return id in GameState.perks_on and unlocked(id)


## Na een run: kills, tijd en golf optellen en kijken welke perks nu vrij zijn. Geeft de nieuwe ids.
static func commit_run(kills_by: Dictionary, seconds: float) -> Array:
	var tot: Dictionary = GameState.perk_stats
	for src: String in kills_by:
		tot[src] = int(tot.get(src, 0)) + int(kills_by[src])
	tot["_time"] = float(tot.get("_time", 0.0)) + seconds
	GameState.perk_stats = tot
	var fresh: Array = []
	for id: String in PERKS:
		if unlocked(id):
			continue
		var pr := progress(id)
		if pr[0] >= pr[1]:
			GameState.perks_unlocked.append(id)
			fresh.append(id)
	GameState.save_game()
	return fresh


## Perk aan/uit zetten. Geeft false als er al MAX_ON aan staan.
static func toggle(id: String) -> bool:
	if id in GameState.perks_on:
		GameState.perks_on.erase(id)
	else:
		if GameState.perks_on.size() >= MAX_ON or not unlocked(id):
			return false
		GameState.perks_on.append(id)
	GameState.save_game()
	return true
