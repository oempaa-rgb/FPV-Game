class_name FreeFlyScreen
extends Control
## Vrij vliegen: kies een open map. Geen tijdslimiet, de accu raakt niet leeg.
## Per map kun je ook een race starten (gates in volgorde, op tijd) of spot-challenges doen.

signal start_map(map_id: String, race: bool)
signal back

## true = het Survival-scherm (alleen de survival-maps), false = vrij vliegen (de rest)
var survival_only := false
var _perks_box: VBoxContainer


## Perks: vrijgespeeld door survival te spelen; zet er maximaal SwarmPerks.MAX_ON aan voor je volgende run.
func _build_perks(focus_id := "") -> void:
	for c in _perks_box.get_children():
		c.queue_free()
	var head := UI.hbox(14)
	head.add_child(UI.neon_label("PERKS", 30, UI.YELLOW))
	var n_un := 0
	for id: String in SwarmPerks.PERKS:
		if SwarmPerks.unlocked(id):
			n_un += 1
	head.add_child(UI.label("%d / %d unlocked  ·  %d / %d active  ·  unlock perks by playing survival, then switch on up to %d for your next run" % [
		n_un, SwarmPerks.PERKS.size(), GameState.perks_on.size(), SwarmPerks.MAX_ON, SwarmPerks.MAX_ON], 14, UI.DIM))
	_perks_box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_perks_box.add_child(grid)
	var focus_btn: Button = null
	for id: String in SwarmPerks.PERKS:
		var b := _perk_card(id)
		grid.add_child(b)
		if id == focus_id:
			focus_btn = b
	if focus_btn != null:
		focus_btn.grab_focus.call_deferred()


func _perk_card(id: String) -> Button:
	var d: Dictionary = SwarmPerks.PERKS[id]
	var col: Color = d.color
	var un := SwarmPerks.unlocked(id)
	var on := SwarmPerks.is_on(id)
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 118)
	b.disabled = not un
	for st_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95) if on else Color(0.05, 0.055, 0.08, 0.95)
		sb.border_color = col if (on or st_name == "hover") else Color(col, 0.35 if un else 0.15)
		sb.set_border_width_all(3 if on else 1)
		sb.border_width_left = 6 if on else 3
		sb.set_corner_radius_all(0)
		if st_name == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color(UI.BLUE, 0.8)
		b.add_theme_stylebox_override(st_name, sb)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14
	vb.offset_right = -10
	vb.offset_top = 8
	vb.offset_bottom = -6
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vb)
	var top := UI.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UI.label(("✓ " if on else ("" if un else "🔒 ")) + String(d.name), 18, col if un else UI.DIM)
	top.add_child(nm)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fill)
	top.add_child(UI.label("ON" if on else ("OFF" if un else ""), 14, UI.GOOD if on else UI.DIM))
	vb.add_child(top)
	vb.add_child(UI.label(String(d.weapon), 12, UI.DIM))
	var info := UI.label(String(d.info) if un else SwarmPerks.goal_text(id), 13, UI.TEXT if un else UI.DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(info)
	for c in vb.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.tooltip_text = String(d.info) + ("" if un else "\n" + SwarmPerks.goal_text(id))
	b.pressed.connect(func() -> void:
		if not SwarmPerks.toggle(id):
			Sound.play("click", 0.6, -4.0)
			return
		Sound.play("click", 1.2 if SwarmPerks.is_on(id) else 0.9)
		_build_perks(id))
	return b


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
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	content.add_child(grid)
	if survival_only:
		# Records van vroeger kunnen perks al vrijspelen (bv. golf 10 gehaald)
		SwarmPerks.commit_run({}, 0.0)
		_perks_box = VBoxContainer.new()
		_perks_box.add_theme_constant_override("separation", 10)
		content.add_child(_perks_box)
		_build_perks()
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
