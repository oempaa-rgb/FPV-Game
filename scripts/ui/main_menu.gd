class_name MainMenu
extends Control
## Hoofdmenu met levelkeuze per tier.

signal level_selected(level_id: String)
signal open_garage
signal open_calibration


func _ready() -> void:
	var vb := UI.screen(self, 760.0)
	vb.add_child(UI.label("FPV TRICK RUN", 54, UI.ACCENT))
	var build := GameState.current_build()
	var info := UI.label("Credits: %d    ·    Drone: %s    ·    %s" % [
		GameState.credits, build.part("frame").display_name, Calibration.source_label()], 18, UI.DIM)
	vb.add_child(info)
	var err := build.validate()
	if err != "":
		vb.add_child(UI.label("⚠ " + err + " Ga naar de garage.", 18, UI.BAD))

	var row := UI.hbox()
	row.add_child(UI.button("Garage", func() -> void: open_garage.emit()))
	row.add_child(UI.button("Zender kalibreren", func() -> void: open_calibration.emit()))
	row.add_child(UI.button("Afsluiten", func() -> void: get_tree().quit()))
	vb.add_child(row)

	vb.add_child(HSeparator.new())
	vb.add_child(UI.label("Levels", 28))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	for tier in range(1, LevelDefs.max_tier() + 1):
		var unlocked := tier <= GameState.unlocked_tier
		var title := "Tier %d – %s" % [tier, LevelDefs.TIER_NAMES.get(tier, "")]
		if not unlocked:
			title += "   🔒 haal alle doelen van tier %d" % (tier - 1)
		list.add_child(UI.label(title, 22, UI.TEXT if unlocked else UI.DIM))
		for l in LevelDefs.for_tier(tier):
			var r := UI.hbox()
			var best: int = GameState.best_scores.get(l.id, 0)
			var reached: bool = GameState.goals_reached.has(l.id)
			var b := UI.button(l.name, func() -> void: level_selected.emit(l.id), 20)
			b.custom_minimum_size.x = 260
			b.disabled = not unlocked
			r.add_child(b)
			var status := "%s  doel %d  ·  beste %d" % ["★" if reached else "☆", l.goal, best]
			r.add_child(UI.label(status, 18, UI.GOOD if reached else UI.DIM))
			list.add_child(r)

	vb.add_child(UI.label("Toetsenbord: W/S gas · A/D yaw · pijlen pitch/roll · R reset · Backspace herstart · F2 pixelgrootte · Esc menu", 15, UI.DIM))
