class_name ScoreBoard
extends Control
## Scorebord: per level je beste 5 runs (score, tijd, crashes, drone, datum),
## plus totalen bovenaan.

signal back


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color("0d0e14")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	UI.backdrop(self, UI.YELLOW).modulate.a = 0.75
	move_child(bg, 0)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 48
	root.offset_right = -48
	root.offset_top = 32
	root.offset_bottom = -24
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	var head := UI.hbox(24)
	head.add_child(UI.neon_label("🏆 SCOREBOARD", 44, UI.YELLOW))
	var total := 0
	var runs := 0
	for id in GameState.best_scores:
		total += int(GameState.best_scores[id])
	for id in GameState.score_history:
		runs += (GameState.score_history[id] as Array).size()
	var info := VBoxContainer.new()
	info.add_child(UI.label("total of your best scores: %d" % total, 18, UI.TEXT))
	info.add_child(UI.label("%d runs saved  ·  %d goals reached  ·  %d spot challenges" % [
		runs, GameState.goals_reached.size(), GameState.spots_done.size()], 15, UI.DIM))
	head.add_child(info)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	head.add_child(UI.button("← BACK", func() -> void: back.emit(), 20))
	root.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)

	var levels: Array = []
	for l in LevelDefs.LEVELS:
		if GameState.level_unlocked(l):
			levels.append(l)
	for l in LevelDefs.FREE_MAPS:
		if not l.get("hidden", false):
			levels.append(l)
	for l in levels:
		grid.add_child(_card(l))


func _card(l: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	var free: bool = l.get("free", false)
	sb.border_color = Color("c25bff") if free else (UI.GOOD if GameState.goals_reached.has(l.id) else Color(UI.BLUE, 0.5))
	sb.border_width_left = 4
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	var title := UI.label(l.name, 17, UI.TEXT)
	title.clip_text = true
	vb.add_child(title)
	vb.add_child(UI.label(("free flight" if free else "tier %d  ·  goal %d" % [int(l.tier), int(l.goal)]), 13, UI.DIM))
	var list: Array = GameState.score_history.get(l.id, [])
	if list.is_empty():
		var best: int = GameState.best_scores.get(l.id, 0)
		vb.add_child(UI.label(("best: %d" % best) if best > 0 else "no runs yet", 14, UI.DIM))
		return pc
	for i in mini(5, list.size()):
		var e: Dictionary = list[i]
		var row := UI.hbox(8)
		var medal: String = ["🥇", "🥈", "🥉", "4.", "5."][i]
		row.add_child(UI.label(medal, 15, UI.YELLOW))
		var sc := UI.label("%d" % int(e.score), 16, UI.YELLOW if i == 0 else UI.TEXT)
		sc.custom_minimum_size = Vector2(70, 0)
		row.add_child(sc)
		var t: float = e.get("time", 0.0)
		row.add_child(UI.label("%s · %d× crash · %s" % [UI.format_time(t) if t > 0.0 else "-", int(e.get("crashes", 0)), e.get("date", "")], 12, UI.DIM))
		vb.add_child(row)
	return pc
