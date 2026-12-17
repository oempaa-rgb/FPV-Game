class_name ResultsScreen
extends Control
## Resultaat na een run.

signal retry
signal back_to_menu
signal open_garage

var result: Dictionary
var reward: Dictionary


func setup(r: Dictionary, rw: Dictionary) -> void:
	result = r
	reward = rw


func _ready() -> void:
	var vb := UI.screen(self, 560.0)
	var level := LevelDefs.get_level(result.level_id)
	vb.add_child(UI.label(level.name, 40, UI.ACCENT))
	vb.add_child(UI.label("Score: %d" % result.score, 34))
	if reward.new_best:
		vb.add_child(UI.label("Nieuw record!", 22, Color("ffe066")))
	var reached: bool = reward.goal_reached
	if result.get("race", false):
		vb.add_child(UI.label("Race-tijd: %s" % UI.format_time(result.race_time), 30, UI.YELLOW))
		var best: float = GameState.race_times.get(result.level_id, 0.0)
		vb.add_child(UI.label("NIEUW RACE-RECORD!" if result.get("race_record", false) else "record: %s" % UI.format_time(best), 22,
			Color("ffe066") if result.get("race_record", false) else UI.DIM))
	elif result.get("survival", false):
		vb.add_child(UI.label("Golf %d gehaald  ·  %d kills  ·  %d kritieke treffers" % [result.wave, result.kills, int(result.get("crits", 0))], 30, Color("ff7a5a")))
		var sb: Dictionary = GameState.space_best if result.get("space", false) else GameState.swarm_best
		vb.add_child(UI.label(("NIEUW STATION-RECORD!" if result.get("space", false) else "NIEUW ZWERM-RECORD!") if result.get("swarm_record", false) else "record: golf %d (%s)" % [
			int(sb.get("wave", 0)), UI.format_time(float(sb.get("time", 0.0)))], 22,
			Color("ffe066") if result.get("swarm_record", false) else UI.DIM))
	elif not result.get("free", false):
		vb.add_child(UI.label("Doel %d: %s" % [level.goal, "gehaald ★" if reached else "niet gehaald"], 22,
			UI.GOOD if reached else UI.BAD))
	vb.add_child(HSeparator.new())
	var lines := [
		"Tijd: %s" % UI.format_time(result.time) + ("" if result.get("free", false) else "  (par %s)" % UI.format_time(level.par)),
		"Crashes: %d" % result.crashes,
		"Gaps: %d" % result.gaps,
		"Beste combo: %d" % result.best_combo,
	]
	if result.get("survival", false):
		lines = [
			"Overleefd: %s  (%s)" % [UI.format_time(result.survived), result.difficulty],
			"Drone-level: %d" % result.lvl,
			"Munten uit kisten: %d  (+%d credits)" % [int(result.get("coins", 0)), int(result.get("coin_credits", 0))],
			"Crashes: %d" % result.crashes,
			"Beste trick-combo: %d" % result.best_combo,
		]
	elif not result.get("free", false):
		lines.insert(1, "Tijdbonus: +%d" % result.time_bonus)
		lines.insert(2, "Zonder crash: +%d" % result.clean_bonus)
	for line: String in lines:
		vb.add_child(UI.label(line, 20, UI.DIM))
	vb.add_child(HSeparator.new())
	vb.add_child(UI.label("+%d credits  (totaal %d)" % [reward.credits, GameState.credits], 24, UI.GOOD))
	if int(reward.tier_unlocked) > 0:
		vb.add_child(UI.label("Tier %d ontgrendeld: %s! Nieuwe onderdelen in de garage." % [
			reward.tier_unlocked, LevelDefs.TIER_NAMES.get(int(reward.tier_unlocked), "")], 22, Color("ffe066")))
	var row := UI.hbox()
	row.add_child(UI.button("Opnieuw", func() -> void: retry.emit()))
	row.add_child(UI.button("Garage", func() -> void: open_garage.emit()))
	row.add_child(UI.button("Menu", func() -> void: back_to_menu.emit()))
	vb.add_child(row)
