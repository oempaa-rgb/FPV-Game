class_name ResultsScreen
extends Control
## Resultaat na een run, in dezelfde stijl als het hoofdmenu: je drone draait in beeld,
## links een neon-paneel met de score (telt op) en sterren, rechts de opbouw van de punten.

signal retry
signal back_to_menu
signal open_garage
## Meteen het volgende level (of de volgende tier) spelen.
signal play_next(level_id: String)

var result: Dictionary
var reward: Dictionary
var _score_label: Label


func setup(r: Dictionary, rw: Dictionary) -> void:
	result = r
	reward = rw


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var showroom := DroneShowroom.new()
	showroom.view_offset = 0.05
	showroom.day = GameState.day_mode
	add_child(showroom)
	showroom.set_build(GameState.current_build())
	_vignette()

	var level := LevelDefs.get_level(result.level_id)
	var survival: bool = result.get("survival", false)
	var race: bool = result.get("race", false)
	var free: bool = result.get("free", false)
	var reached: bool = reward.get("goal_reached", false)
	var finished: bool = result.get("finished", true)

	# ---------- Links: uitslag ----------
	var left := UI.side_panel(self, true, 440.0)
	left.add_theme_constant_override("separation", 10)
	var head := "RUN COMPLETE" if finished else "RUN OVER"
	if survival:
		head = "SURVIVAL OVER"
	elif race:
		head = "RACE FINISHED"
	var dead: bool = result.get("battery_dead", false)
	if dead:
		head = "BATTERY DEAD"
	left.add_child(UI.neon_label(head, 40, UI.BAD if dead or not finished else UI.ACCENT))
	if dead:
		left.add_child(UI.label("You didn't make it to the finish: no points banked.", 16, UI.DIM))
	var ln := UI.label(String(level.get("name", "")), 20, UI.BLUE)
	ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(ln)
	left.add_child(_spacer(6))

	left.add_child(UI.label("SCORE", 14, UI.DIM))
	_score_label = UI.neon_label("0", 64, UI.YELLOW)
	left.add_child(_score_label)
	if reward.get("new_best", false):
		left.add_child(_badge("★ NEW RECORD", UI.YELLOW))

	if race:
		left.add_child(UI.label("RACE TIME", 14, UI.DIM))
		left.add_child(UI.neon_label(UI.format_time(result.race_time), 34, UI.BLUE))
		var best: float = GameState.race_times.get(result.level_id, 0.0)
		if result.get("race_record", false):
			left.add_child(_badge("★ NEW RACE RECORD", UI.YELLOW))
		else:
			left.add_child(UI.label("record %s" % UI.format_time(best), 15, UI.DIM))
	elif survival:
		left.add_child(UI.neon_label("WAVE %d" % int(result.wave), 34, Color("ff7a5a")))
		left.add_child(UI.label("%d kills  ·  %d critical hits" % [int(result.kills), int(result.get("crits", 0))], 17, UI.TEXT))
		if result.get("swarm_record", false):
			left.add_child(_badge("★ NEW RECORD", UI.YELLOW))
	elif not free:
		# Sterren: doel gehaald, onder par, zonder crash
		var stars := [reached, float(result.time) <= float(level.get("par", 0.0)) and finished, int(result.crashes) == 0 and finished]
		var srow := UI.hbox(10)
		for k in 3:
			var st := UI.label("★" if stars[k] else "☆", 44, UI.YELLOW if stars[k] else Color(1, 1, 1, 0.2))
			st.pivot_offset = Vector2(20, 26)
			srow.add_child(st)
			if stars[k]:
				st.scale = Vector2.ZERO
				var tw := st.create_tween()
				tw.tween_interval(0.9 + k * 0.25)
				tw.tween_callback(func() -> void: Sound.play("ding", 1.0 + k * 0.12))
				tw.tween_property(st, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		left.add_child(srow)
		left.add_child(UI.label("goal %d  ·  par %s  ·  no crash" % [int(level.goal), UI.format_time(level.par)], 13, UI.DIM))

	left.add_child(_spacer(4))
	var cr := UI.hbox(8)
	cr.add_child(UI.label("◆", 22, UI.YELLOW))
	cr.add_child(UI.label("+%d credits" % int(reward.credits), 22, UI.GOOD))
	cr.add_child(UI.label("(total %d)" % GameState.credits, 15, UI.DIM))
	left.add_child(cr)
	if int(reward.get("tier_unlocked", 0)) > 0:
		var tl := UI.label("🔓 Tier %d unlocked: %s! New parts in the garage." % [
			reward.tier_unlocked, LevelDefs.TIER_NAMES.get(int(reward.tier_unlocked), "")], 17, UI.YELLOW)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(tl)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	# Volgende level / volgende tier, als die open is
	var nxt := {} if survival or free else LevelDefs.next_level(String(result.level_id))
	var next_btn: Button = null
	if not nxt.is_empty() and GameState.level_unlocked(nxt):
		var new_tier: bool = int(nxt.tier) != int(level.get("tier", 0))
		var txt := ("NEXT TIER  ▶  %s" if new_tier else "NEXT  ▶  %s") % String(nxt.name).get_slice(" (", 0)
		var nid := String(nxt.id)
		next_btn = UI.button(txt, func() -> void: play_next.emit(nid), 22)
		MainMenu._accent_button(next_btn, UI.YELLOW if new_tier else UI.GOOD)
		next_btn.tooltip_text = "Tier %d: %s" % [int(nxt.tier), LevelDefs.TIER_NAMES.get(int(nxt.tier), "")]
		left.add_child(next_btn)
	var again := UI.button("↺  RETRY", func() -> void: retry.emit(), 26 if next_btn == null else 20)
	MainMenu._accent_button(again, UI.ACCENT)
	left.add_child(again)
	var row := UI.hbox(8)
	var gar := UI.button("GARAGE", func() -> void: open_garage.emit(), 18)
	gar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gar)
	var men := UI.button("MENU", func() -> void: back_to_menu.emit(), 18)
	men.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(men)
	left.add_child(row)
	if next_btn != null:
		next_btn.grab_focus()
	else:
		again.grab_focus()

	# ---------- Rechts: opbouw ----------
	var right := UI.side_panel(self, false, 400.0)
	right.add_child(UI.neon_label("BREAKDOWN", 28, UI.BLUE))
	if survival:
		right.add_child(UI.stat_bar("Survived", "%s  (%s)" % [UI.format_time(result.survived), result.difficulty], minf(float(result.survived) / 600.0, 1.0), Color("ff7a5a")))
		right.add_child(UI.stat_bar("Drone level", str(result.lvl), minf(float(result.lvl) / 30.0, 1.0), UI.BLUE))
		right.add_child(UI.stat_bar("Coins", "%d  (+%d credits)" % [int(result.get("coins", 0)), int(result.get("coin_credits", 0))], minf(float(result.get("coins", 0)) / 100.0, 1.0), UI.YELLOW))
	else:
		var par: float = maxf(float(level.get("par", 0.0)), 1.0)
		right.add_child(UI.stat_bar("Time", UI.format_time(result.time) + ("" if free else "  (par %s)" % UI.format_time(par)),
			clampf(par / maxf(float(result.time), 0.1), 0.0, 1.0), UI.BLUE))
		right.add_child(UI.stat_bar("Gaps", str(result.gaps), minf(float(result.gaps) / 20.0, 1.0), UI.YELLOW))
		if not free:
			right.add_child(_line("Time bonus", "+%d" % int(result.get("time_bonus", 0)), UI.GOOD))
			right.add_child(_line("No-crash bonus", "+%d" % int(result.get("clean_bonus", 0)), UI.GOOD))
	right.add_child(_line("Best combo", str(result.best_combo), UI.ACCENT))
	right.add_child(_line("Crashes", str(result.crashes), UI.BAD if int(result.crashes) > 0 else UI.GOOD))
	if not survival and not free and not race:
		right.add_child(_spacer(6))
		right.add_child(UI.label("goal %d: %s" % [int(level.goal), "reached ★" if reached else "not reached"], 17, UI.GOOD if reached else UI.BAD))

	# Score optellen
	var target := int(result.score)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _score_label.text = _fmt(int(v)), 0.0, float(target), 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func() -> void: Sound.play("fanfare" if reward.get("new_best", false) else "ding", 1.0, -4.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func _fmt(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "." + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out


func _line(name: String, value: String, col: Color) -> Control:
	var row := UI.hbox(8)
	var n := UI.label(name, 16, UI.DIM)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(UI.label(value, 18, col))
	return row


func _badge(text: String, col: Color) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.18)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(UI.label(text, 17, col))
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return pc


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _vignette() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
