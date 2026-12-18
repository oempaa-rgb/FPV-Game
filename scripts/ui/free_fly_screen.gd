class_name FreeFlyScreen
extends Control
## Vrij vliegen: kies een open map. Geen tijdslimiet, de accu raakt niet leeg.
## Per map kun je ook een race starten (gates in volgorde, op tijd) of spot-challenges doen.

signal start_map(map_id: String, race: bool)
signal back

## true = het Survival-scherm (alleen de survival-maps), false = vrij vliegen (de rest)
var survival_only := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color("0b0c12")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 48
	root.offset_right = -48
	root.offset_top = 32
	root.offset_bottom = -24
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var head := UI.hbox(20)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", -10)
	if survival_only:
		t.add_child(UI.neon_label("SURVIVAL", 50, Color("ff5a3d")))
		t.add_child(UI.neon_label("MODE", 36, UI.YELLOW))
	else:
		t.add_child(UI.neon_label("FREE", 50, Color("c25bff")))
		t.add_child(UI.neon_label("FLIGHT", 36, UI.BLUE))
	head.add_child(t)
	var sub := UI.label("Your weapons fire on their own. Fly, dodge, collect energy and pick upgrades.\nHow many waves do you survive?" if survival_only else
		"No timer, no empty battery: just fly, find tricks and lines.\nOr press RACE: fly the gates in order as fast as you can.", 16, UI.DIM)
	head.add_child(sub)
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
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)
	for m in LevelDefs.FREE_MAPS:
		if bool(m.get("survival", false)) == survival_only:
			grid.add_child(_card(m))


func _card(m: Dictionary) -> Control:
	var col: Color = m.get("color", Color("c25bff"))
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.12, col.g * 0.12, col.b * 0.12, 0.95)
	sb.border_color = col
	sb.border_width_left = 5
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_width_right = 1
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(16)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	vb.add_child(UI.neon_label(m.get("icon", "") + "  " + String(m.name).replace(" (survival)", ""), 26, col))
	var d := UI.label(m.get("blurb", ""), 15, UI.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(380, 0)
	vb.add_child(d)
	var spots: Array = SpotChallenges.for_map(m.id)
	var done := 0
	for sp in spots:
		if GameState.spots_done.has(sp.id):
			done += 1
	var best: int = GameState.best_scores.get(m.id, 0)
	var race_best: float = GameState.race_times.get(m.id, 0.0)
	vb.add_child(UI.label("best free session: %d  ·  race record: %s  ·  spots %d/%d" % [
		best, UI.format_time(race_best) if race_best > 0.0 else "-", done, spots.size()], 13, UI.DIM))
	if m.get("survival", false):
		return _survival_card(m, pc, vb)
	var row := UI.hbox(10)
	var fly := UI.button("▶  FREE FLIGHT", func() -> void: start_map.emit(m.id, false), 20)
	fly.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fly)
	var race := UI.button("🏁  START RACE", func() -> void: start_map.emit(m.id, true), 20)
	race.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(race)
	vb.add_child(row)
	return pc


## Zwerm-survival: kies je moeilijkheid en start.
func _survival_card(m: Dictionary, pc: Control, vb: VBoxContainer) -> Control:
	# De regel met spots/race-record past hier niet: vervangen door het zwerm-record.
	vb.get_child(vb.get_child_count() - 1).queue_free()
	var sb: Dictionary = GameState.space_best if m.get("space", false) else GameState.swarm_best
	vb.add_child(UI.label("record: wave %d · %s · %d kills" % [int(sb.get("wave", 0)), UI.format_time(float(sb.get("time", 0.0))),
		int(sb.get("kills", 0))] if not sb.is_empty() else "no record yet", 13, UI.DIM))
	var row := UI.hbox(10)
	for i in SwarmGame.DIFF.size():
		var idx := i
		var b := UI.button(("▶  " if i == GameState.swarm_difficulty else "") + String(SwarmGame.DIFF[i][0]).to_upper(), func() -> void:
			GameState.swarm_difficulty = idx
			GameState.save_game()
			start_map.emit(m.id, false), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	vb.add_child(row)
	return pc
