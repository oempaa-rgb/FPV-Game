class_name ResultsScreen
extends Control
## Resultaat na een run, in dezelfde stijl als het hoofdmenu: je drone draait in beeld,
## links een neon-paneel met de score (telt op) en sterren, rechts de opbouw van de punten.

signal retry
signal back_to_menu
signal open_garage
## Meteen het volgende level (of de volgende tier) spelen.
signal play_next(level_id: String)
## Willekeurige race (LB), met een drone die bij die race past.
signal play_random

var _next_id := ""
var _can_random := false
## Knoppen pas tellen als ze eerst losgelaten zijn (je kunt nog vasthouden van de vlucht)
var _lb_latch := true
var _rb_latch := true

var result: Dictionary
var reward: Dictionary
var _score_label: Label


func setup(r: Dictionary, rw: Dictionary) -> void:
	result = r
	reward = rw


func _ready() -> void:
	add_to_group("own_pad")  # eigen stick/bumper-besturing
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

	# Survival: geen trickscore (tricks tellen daar niet mee)
	var sc_lbl := UI.label("SCORE", 14, UI.DIM)
	left.add_child(sc_lbl)
	_score_label = UI.neon_label("0", 64, UI.YELLOW)
	left.add_child(_score_label)
	sc_lbl.visible = not survival
	_score_label.visible = not survival
	if reward.get("new_best", false) and not survival:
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
		# Kills per wapen, meeste bovenaan (max 8 regels)
		var rows := SwarmUpgrades.kill_rows(result.get("kills_by", {}))
		if not rows.is_empty():
			left.add_child(UI.label("KILLS / DAMAGE PER WEAPON", 12, UI.DIM))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 18)
			grid.add_theme_constant_override("v_separation", 0)
			grid.columns = 3
			var dmg_by: Dictionary = result.get("dmg_by", {})
			var tot := 0.0
			for k: String in dmg_by:
				tot += float(dmg_by[k])
			# Schade per wapen (procent), opgezocht via de weergavenaam
			var dmg_named := {}
			for row: Array in SwarmUpgrades.dmg_rows(dmg_by):
				dmg_named[String(row[0])] = float(row[1])
			for row: Array in rows.slice(0, 8):
				grid.add_child(UI.label(String(row[0]), 13, UI.TEXT))
				var n := UI.label(str(int(row[1])), 13, UI.YELLOW)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				grid.add_child(n)
				var pc := float(dmg_named.get(String(row[0]), 0.0)) / maxf(tot, 1.0) * 100.0
				var dl := UI.label("%d%% dmg" % int(round(pc)), 13, UI.DIM)
				dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				grid.add_child(dl)
			left.add_child(grid)
		if result.get("swarm_record", false):
			left.add_child(_badge("★ NEW RECORD", UI.YELLOW))
		for pid: String in result.get("perks_new", []):
			if SwarmPerks.PERKS.has(pid):
				left.add_child(_badge("✦ PERK UNLOCKED: " + String(SwarmPerks.PERKS[pid].name).to_upper(), SwarmPerks.PERKS[pid].color))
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
		_next_id = nid
		next_btn = UI.button(txt + "   [RB]", func() -> void: play_next.emit(nid), 22)
		MainMenu._accent_button(next_btn, UI.YELLOW if new_tier else UI.GOOD)
		next_btn.tooltip_text = "Tier %d: %s" % [int(nxt.tier), LevelDefs.TIER_NAMES.get(int(nxt.tier), "")]
		left.add_child(next_btn)
	if not survival and not free:
		_can_random = true
		var rnd := UI.button("🎲  RANDOM RACE   [LB]", func() -> void: play_random.emit(), 20)
		MainMenu._accent_button(rnd, UI.BLUE)
		rnd.tooltip_text = "A random unlocked race, with a drone from your parts that fits it."
		left.add_child(rnd)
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
		if result.has("empire_rank"):
			right.add_child(UI.stat_bar("Empire",str(result.empire_rank),minf(float(result.empire_rank)/25.0,1.0),UI.ACCENT))
			right.add_child(UI.stat_bar("Gold spent",str(result.gold_spent),minf(float(result.gold_spent)/maxf(1.0,float(result.coins)),1.0),UI.YELLOW))
			right.add_child(UI.stat_bar("Gold left",str(result.gold_remaining),minf(float(result.gold_remaining)/100.0,1.0),UI.YELLOW))
		else:
			right.add_child(UI.stat_bar("Coins", "%d  (+%d credits)" % [int(result.get("coins", 0)), int(result.get("coin_credits", 0))], minf(float(result.get("coins", 0)) / 100.0, 1.0), UI.YELLOW))
	else:
		var par: float = maxf(float(level.get("par", 0.0)), 1.0)
		right.add_child(UI.stat_bar("Time", UI.format_time(result.time) + ("" if free else "  (par %s)" % UI.format_time(par)),
			clampf(par / maxf(float(result.time), 0.1), 0.0, 1.0), UI.BLUE))
		if int(result.get("gates", -1)) >= 0:
			var tot := maxi(int(result.gates_total), 1)
			right.add_child(UI.stat_bar("Gates", "%d / %d" % [int(result.gates), tot], float(result.gates) / tot, UI.YELLOW))
			if result.get("gate_record", false):
				right.add_child(_badge("★ NEW BEST: MOST GATES, THEN FASTEST", UI.YELLOW))
			else:
				var rg: Dictionary = GameState.race_gates.get(result.level_id, {})
				if not rg.is_empty():
					right.add_child(UI.label("best %d/%d gates  ·  %s" % [int(rg.gates), int(rg.total), UI.format_time(float(rg.time))], 15, UI.DIM))
		else:
			right.add_child(UI.stat_bar("Gaps", str(result.gaps), minf(float(result.gaps) / 20.0, 1.0), UI.YELLOW))
		if not free:
			right.add_child(_line("Time bonus", "+%d" % int(result.get("time_bonus", 0)), UI.GOOD))
			right.add_child(_line("No-crash bonus", "+%d" % int(result.get("clean_bonus", 0)), UI.GOOD))
	if not survival:
		right.add_child(_line("Best combo", str(result.best_combo), UI.ACCENT))
	right.add_child(_line("Crashes", str(result.crashes), UI.BAD if int(result.crashes) > 0 else UI.GOOD))
	if survival:
		_survival_badges(right)
	if not survival and not free and not race:
		right.add_child(_spacer(6))
		right.add_child(UI.label("goal %d: %s" % [int(level.goal), "reached ★" if reached else "not reached"], 17, UI.GOOD if reached else UI.BAD))

	# Score optellen
	var target := int(result.score)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _score_label.text = _fmt(int(v)), 0.0, float(target), 1.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func() -> void: Sound.play("fanfare" if reward.get("new_best", false) else "ding", 1.0, -4.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Badges na een survival-run: brons, zilver of goud per prestatie (zelfde medailles als bij
## Starbreaker). Muis erover of roll/pitch met de sticks: onderaan staat wat hij betekent en
## hoeveel je nog nodig hebt voor de volgende rang.
func _process(_d: float) -> void:
	# LB = willekeurige race, RB (of de RESET-schakelaar op je zender) = volgende race
	var lb := Calibration.bumper_pressed(true)
	var rb := Calibration.reset_switch_pressed()
	if lb and not _lb_latch and _can_random:
		set_process(false)
		play_random.emit()
	elif rb and not _rb_latch and _next_id != "":
		set_process(false)
		play_next.emit(_next_id)
	_lb_latch = lb
	_rb_latch = rb


func _survival_badges(right: Control) -> void:
	var r := result
	var secs := float(r.get("survived", 0.0))
	var mins := maxf(secs / 60.0, 0.01)
	var dpm := float(r.get("dmg_taken", 0.0)) / mins
	# icoon, naam, waarde, eenheid, [brons, zilver, goud], uitleg, minder = beter
	var defs := [
		["kills", "EXTERMINATOR", int(r.get("kills", 0)), "kills", [150, 600, 1500], "Squash bugs. Lots of bugs.", false],
		["clock", "SURVIVOR", int(secs), "sec", [180, 480, 900], "Stay alive as long as you can (Bronze 3 min, Silver 8, Gold 15).", false],
		["wave", "WAVE RIDER", int(r.get("wave", 1)), "wave", [3, 6, 10], "Reach later waves. Every wave ends with a boss.", false],
		["boss", "GIANT SLAYER", int(r.get("bosses", 0)), "bosses", [1, 3, 7], "Defeat the end bosses.", false],
		["crit", "SHARPSHOOTER", int(r.get("crits", 0)), "crits", [30, 150, 500], "Land critical hits (the big gold numbers).", false],
		["chest", "TREASURE HUNTER", int(r.get("chests", 0)), "chests", [1, 4, 8], "Open the chests that crash down from the sky.", false],
		["coin", "GOLD DIGGER", int(r.get("coins", 0)), "coins", [25, 120, 350], "Collect coins from chests. Each coin is garage credits.", false],
		["trick", "SHOWBOAT", int(r.get("tricks", 0)), "tricks", [10, 40, 120], "Do tricks while you fight: flips, rolls, spins.", false],
		["flip_blast", "TRICK MAGIC", int(r.get("abilities_fired", 0)), "abilities", [3, 15, 40], "Fire your trick abilities (Flip Blast, Spin Storm, Flip Shield).", false],
		["power", "EVOLVED", int(r.get("lvl", 1)), "level", [6, 14, 24], "Level up your drone by sucking up energy.", false],
		["combo", "COMBO KING", int(r.get("best_combo", 0)), "combo", [3000, 10000, 25000], "Chain kills and tricks into one big combo.", false],
		["armor", "TANK", int(dpm), "dmg/min", [45, 25, 10], "Take as little damage per minute as possible (survive at least 2 minutes).", true],
	]
	right.add_child(_spacer(4))
	var head := UI.hbox(10)
	head.add_child(UI.neon_label("BADGES", 24, Color("ffd23f")))
	var got_l := UI.label("", 13, UI.DIM)
	got_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(got_l)
	right.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	right.add_child(grid)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(0, 92)
	info.add_theme_font_size_override("normal_font_size", 15)
	info.add_theme_font_size_override("bold_font_size", 15)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(info)
	var medals: Array = []
	var texts: Array[String] = []
	var delay := 1.4
	var got := 0
	var names := ["BRONZE", "SILVER", "GOLD"]
	var cols := ["d08a4a", "d9e4ee", "ffd23f"]
	for b: Array in defs:
		var v: int = b[2]
		var steps: Array = b[4]
		var lower: bool = b[6]
		var tier := 0
		for k in steps.size():
			if (v <= int(steps[k]) if lower else v >= int(steps[k])):
				tier = k + 1
		if lower and secs < 120.0:
			tier = 0
		if tier > 0:
			got += 1
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", -2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_STOP
		var m := SBMain.Badge.new()
		m.icon = String(b[0])
		m.tier = tier
		m.custom_minimum_size = Vector2(0, 58)
		m.delay = delay
		if tier > 0:
			delay += 0.15
		vb.add_child(m)
		var t := UI.label(String(b[1]), 10, SBMain.Badge.TIER_COL[tier] if tier > 0 else UI.DIM)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.clip_text = true
		vb.add_child(t)
		var shown := UI.format_time(secs).get_slice(".", 0) if b[0] == "clock" else "%d %s" % [v, b[3]]
		var val := UI.label(shown, 10, UI.TEXT if tier > 0 else Color(UI.DIM, 0.7))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(val)
		grid.add_child(vb)
		medals.append(m)
		var rank := "[color=#%s]%s[/color]" % [cols[tier - 1], names[tier - 1]] if tier > 0 else "[color=#8890a0]not earned[/color]"
		var nxt := ""
		if tier >= 3:
			nxt = "[color=#ffd23f]Maxed out. Gold![/color]"
		elif lower:
			nxt = "Next: [color=#%s]%s[/color] at %d %s or less." % [cols[tier], names[tier], int(steps[tier]), b[3]]
		elif b[0] == "clock":
			nxt = "Next: [color=#%s]%s[/color] at %s ([b]%s more[/b])." % [cols[tier], names[tier], UI.format_time(float(steps[tier])).get_slice(".", 0), UI.format_time(float(int(steps[tier]) - v)).get_slice(".", 0)]
		else:
			nxt = "Next: [color=#%s]%s[/color] at %d %s ([b]%d more[/b])." % [cols[tier], names[tier], int(steps[tier]), b[3], int(steps[tier]) - v]
		texts.append("[b]%s[/b]  %s\n%s\n%s" % [b[1], rank, b[5], nxt])
		var idx := texts.size() - 1
		vb.mouse_entered.connect(func() -> void: _pick_badge(idx, medals, texts, info))
	got_l.text = "%d / %d earned" % [got, defs.size()]
	_pick_badge(0, medals, texts, info)
	var nav := SBMain.BadgeNav.new()
	nav.count = medals.size()
	nav.on_move = func(i: int) -> void: _pick_badge(i, medals, texts, info)
	add_child(nav)


func _pick_badge(i: int, medals: Array, texts: Array[String], info: RichTextLabel) -> void:
	if not is_instance_valid(info):
		return
	for k in medals.size():
		medals[k].selected = k == i
	info.text = texts[i]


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
