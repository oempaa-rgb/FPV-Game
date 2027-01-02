class_name SBMain
extends Node
## STARBREAKER: een losse game in hetzelfde project (eigen scène: scenes/starbreaker.tscn).
##
## Schermen: titel → simulator (4 oefenparcoursen) of missies → briefing → vliegen → uitslag.
## Thomas wordt eerst opgeleid in de simulator (Sgt. Brannock); als de eerste drie parcoursen
## gehaald zijn (250 m elk) gaan de missies rond het Sterrenfort open (Cmdr. Reyes).
## Voortgang staat apart in user://starbreaker.cfg (zie SBSave).

const MAIN_SCENE := "res://scenes/main.tscn"

var _current: Node
var _ui: Control
var _voice: SBVoice
var _bg: Backdrop
var _last_kind := ""
var _last_id := ""
## In de test: niets opslaan en geen stem.
var test_mode := false


func _ready() -> void:
	SBSave.ensure()
	if get_parent() == get_tree().root:
		show_title()


func _swap(node: Node) -> void:
	# Vangnet: een upgrade-keuze kan het spel gepauzeerd achterlaten
	get_tree().paused = false
	if _voice != null:
		_voice.clear()
		_voice.queue_free()
		_voice = null
	if _current != null:
		_current.queue_free()
	_current = node
	add_child(node)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Nieuw menuscherm: sterrenhemel met het Sterrenfort, plus een grote radio voor dialogen.
func _screen(accent: Color, fort := true, voice_x := 0.5, voice_lift := 0.0, voice_box := Rect2()) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UI.theme()
	var bg := Backdrop.new()
	bg.accent = accent
	bg.show_fort = fort
	_bg = bg
	root.add_child(UI.pixelate(bg))
	_swap(root)
	_voice = SBVoice.new()
	_voice.big = true
	_voice.anchor_x = voice_x
	_voice.lift = voice_lift
	_voice.box = voice_box
	_voice.muted = test_mode
	add_child(_voice)
	_ui = root
	return root


func _panel(parent: Control, left: float, top: float, right: float, bottom: float, col: Color) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.06, 0.78)
	sb.border_color = Color(col, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(20)
	sb.shadow_color = Color(col, 0.18)
	sb.shadow_size = 16
	p.add_theme_stylebox_override("panel", sb)
	p.anchor_left = left
	p.anchor_top = top
	p.anchor_right = right
	p.anchor_bottom = bottom
	parent.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	return vb


func _btn(text: String, col: Color, cb: Callable, size := 22, strong := false) -> Button:
	var b := UI.button(text, cb, size)
	MainMenu._accent_button(b, col, strong)
	return b


func _fill() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


func _wrap(text: String, size: int, col: Color) -> Label:
	var l := UI.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ================================================================== titel

func show_title(play_intro := true) -> void:
	GameState.crumb("Starbreaker: titelscherm")
	Sound.play_music_for("starbreaker")
	# De radio iets hoger, zodat hij niet over de moeilijkheidskeuze rechtsonder valt
	var root := _screen(Color("ff4a3d"), true, 0.68, 34.0)
	# Fort kleiner en tussen de personages (boven) en de radio (onder), niet erachter
	_bg.fort_pos = Vector2(0.69, 0.51)
	_bg.fort_r = 0.165
	root.add_child(ModeSelect.tabs(0, func(i: int) -> void:
		GameState.start_target = i
		back_to_fpv()))
	var left := _panel(root, 0.04, 0.08, 0.36, 0.92, Color("5ad1ff"))
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", -14)
	t.add_child(UI.neon_label("STAR", 64, Color("5ad1ff")))
	t.add_child(UI.neon_label("BREAKER", 64, Color("ff4a3d")))
	left.add_child(t)
	left.add_child(UI.label("The Thomas Files · a drone against a fortress", 16, UI.DIM))
	left.add_child(UI.label(_progress_text(), 15, Color("ffd23f")))
	left.add_child(_wrap("Calder's World. The Dominion's Star Fortress hangs above twelve colonies, and no warship can get close. " +
		"But a drone the size of your hand can. Its pilot: Thomas. First the simulator, then the fortress.", 15, UI.TEXT))
	left.add_child(_fill())
	left.add_child(_btn("▶  SIMULATOR TRAINING", Color("3fd7ff"), show_training, 24, true))
	var unlocked := SBSave.missions_unlocked()
	var mb := _btn("🚀  MISSIONS" if unlocked else "🔒  MISSIONS", Color("ff4a3d"), show_missions, 24, unlocked)
	mb.disabled = not unlocked
	left.add_child(mb)
	if not unlocked:
		left.add_child(_wrap("Pass the first three simulator courses (%d m each) to unlock the missions." % int(SBSave.PASS_DIST), 14, UI.DIM))
	left.add_child(_btn("📻  REPLAY INTRO", Color("b48cff"), func() -> void: _voice.say(SBStory.INTRO), 18))
	var row := UI.hbox(8)
	var back := _btn("◀ START SCREEN", UI.ACCENT, func() -> void:
		GameState.start_target = -1
		back_to_fpv(), 16)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.tooltip_text = "Back to the start screen (Starbreaker, Survival, Freestyle, Multiplayer)"
	row.add_child(back)
	var q := _btn("QUIT", UI.DIM, func() -> void: get_tree().quit(), 16)
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(q)
	left.add_child(row)
	left.add_child(UI.label("🎮 " + Calibration.source_label(), 13, UI.DIM))
	_diff_picker(root)
	# Personages rechtsonder
	var cast := CastStrip.new()
	cast.anchor_left = 0.42
	cast.anchor_right = 0.96
	# Onder de tabbladen [FPV TRICK RUN | STARBREAKER] (44 px hoog), met wat lucht ertussen
	cast.anchor_top = 0.0
	cast.anchor_bottom = 0.29
	cast.offset_top = 64
	root.add_child(cast)
	if play_intro and not SBSave.seen_intro:
		_voice.say(SBStory.INTRO)
		if not test_mode:
			SBSave.seen_intro = true
			SBSave.save()


## Moeilijkheid kiezen, rechtsonder: geldt voor de simulator en de missies.
const DIFF_COLS := [Color("5ce08a"), Color("3fd7ff"), Color("ffb03f"), Color("ff3d6e")]
const DIFF_INFO := ["Slower simulator, gentle enemies.", "The way it's meant to be flown.",
	"Faster courses, tougher enemies that shoot more.", "No mercy. Fast walls, brutal enemies."]


func _diff_picker(root: Control) -> void:
	var p := _panel(root, 0.56, 0.885, 0.96, 0.955, DIFF_COLS[SBSave.difficulty])
	((p.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(8)
	var cur := SBSave.difficulty
	var row := UI.hbox(6)
	var lab := UI.label("DIFFICULTY", 13, DIFF_COLS[cur])
	lab.tooltip_text = DIFF_INFO[cur]
	row.add_child(lab)
	for i in 4:
		var idx := i
		var b := _btn(SBSave.DIFF_NAMES[i], DIFF_COLS[i], func() -> void:
			SBSave.difficulty = idx
			SBSave.save()
			Sound.play("click")
			show_title(false), 15, i == cur)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = DIFF_INFO[i]
		row.add_child(b)
	p.add_child(row)


func _progress_text() -> String:
	var c := 0
	for i in SBStory.COURSES.size():
		if SBSave.best_dist(SBStory.COURSES[i].id) >= SBSave.PASS_DIST:
			c += 1
	var m := 0
	for ms: Dictionary in SBStory.MISSIONS:
		if SBSave.mission_done(ms.id):
			m += 1
	var txt := "Simulator %d/%d   ·   Missions %d/%d" % [c, SBStory.COURSES.size(), m, SBStory.MISSIONS.size()]
	if SBSave.campaign_unlocked(2):
		var m2 := 0
		for ms: Dictionary in SBStory.MISSIONS2:
			if SBSave.mission_done(ms.id):
				m2 += 1
		txt += "   ·   Ground War %d/%d" % [m2, SBStory.MISSIONS2.size() + SBStory.SOON2.size()]
	return txt


func back_to_fpv() -> void:
	if test_mode:
		return
	GameState.skip_mode_select = true
	get_tree().change_scene_to_file(MAIN_SCENE)


# ================================================================== simulator

func show_training() -> void:
	var root := _screen(Color("3fd7ff"), false)
	var top := _panel(root, 0.04, 0.05, 0.96, 0.2, Color("3fd7ff"))
	var h := UI.hbox(18)
	h.add_child(UI.neon_label("SIMULATOR", 44, Color("3fd7ff")))
	h.add_child(_wrap("Sgt. Brannock's flight school. Each module is endless: fly as far as you can. Reach %d m to unlock the next one. Earn medals (250 / 500 / 1000 m) and climb the leaderboard past your squadmates.   🏅 %d / %d" % [int(SBSave.PASS_DIST), SBSave.medal_count(), SBStory.COURSES.size() * 3], 16, UI.TEXT))
	h.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 16)
	grid.anchor_left = 0.04
	grid.anchor_right = 0.96
	grid.anchor_top = 0.24
	grid.anchor_bottom = 0.86
	root.add_child(grid)
	for i in SBStory.COURSES.size():
		grid.add_child(_course_card(i))
	var back := _btn("◀  BACK", UI.DIM, func() -> void: show_title(false), 20)
	back.anchor_left = 0.04
	back.anchor_top = 0.89
	back.anchor_right = 0.2
	back.anchor_bottom = 0.96
	root.add_child(back)


func _course_card(i: int) -> Control:
	var c: Dictionary = SBStory.COURSES[i]
	var col: Color = c.col
	var open := SBSave.course_unlocked(i)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.06, 0.82)
	sb.border_color = Color(col, 0.8 if open else 0.25)
	sb.set_border_width_all(2)
	sb.border_width_top = 6
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)
	vb.add_child(UI.label("MODULE %d" % (i + 1), 14, Color(col, 0.8)))
	vb.add_child(UI.neon_label(String(c.name), 24, col if open else UI.DIM))
	var sticks := StickIcon.new()
	sticks.active = c.sticks
	sticks.col = col if open else UI.DIM
	sticks.custom_minimum_size = Vector2(0, 70)
	vb.add_child(sticks)
	vb.add_child(_wrap(String(c.get("tag", c.desc)), 13, UI.TEXT if open else UI.DIM))
	vb.add_child(_fill())
	var best := SBSave.best_dist(c.id)
	if best > 0.0:
		vb.add_child(UI.label("BEST  %d m" % int(best), 20, Color("ffd23f")))
		var medals := UI.hbox(4)
		var mi := SBSave.medal_for(best)
		for k in SBStory.MEDALS.size():
			medals.add_child(UI.label("●", 18, Color(SBStory.MEDALS[k][2]) if k <= mi else Color(1, 1, 1, 0.15)))
		medals.add_child(UI.label("  RANK #%d" % SBSave.rank(c.id), 14, Color(1.0, 0.55, 0.85)))
		vb.add_child(medals)
		var nr := SBSave.next_rival(c.id)
		if not nr.is_empty():
			vb.add_child(_wrap("Next: %s  %d m" % [String(nr.name), int(nr.dist)], 12, UI.DIM))
		vb.add_child(UI.label("score %d  ·  %d runs" % [SBSave.best_score(c.id), SBSave.tries(c.id)], 12, UI.DIM))
		var bar := ProgressBar.new()
		bar.max_value = SBSave.PASS_DIST
		bar.value = minf(best, SBSave.PASS_DIST)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 8
		vb.add_child(bar)
		if best >= SBSave.PASS_DIST:
			vb.add_child(UI.label("✔ PASSED", 15, UI.GOOD))
	else:
		vb.add_child(UI.label("no runs yet", 15, UI.DIM))
	if open:
		var fly := _btn("▶  FLY", col, func() -> void: start_training(String(c.id)), 22, true)
		fly.set_meta("sim_course", String(c.id))
		vb.add_child(fly)
	else:
		vb.add_child(_wrap("🔒 Reach %d m in %s" % [int(SBSave.PASS_DIST), String(SBStory.COURSES[i - 1].name)], 14, UI.DIM))
	return p


func start_training(id: String) -> void:
	_last_kind = "training"
	_last_id = id
	Sound.play_music_for("sb_training")
	_fly(SBStory.level_def("training", id))


# ================================================================== missies

## Welke campagne-tab open staat (1 = Sterrenfort, 2 = Ground War).
var _camp := 1


func show_missions(camp := 0) -> void:
	if camp > 0:
		_camp = camp
	if _camp == 2 and not SBSave.campaign_unlocked(2):
		_camp = 1
	var accent := Color("ff4a3d") if _camp == 1 else Color("ffb347")
	# Praatbox rechtsonder naast het menu (anders valt hij over de Back-knop)
	var root := _screen(accent, true, 0.5, 0.0, Rect2(0.55, 0.95, 0.96, 0.0))
	var left := _panel(root, 0.04, 0.05, 0.52, 0.95, accent)
	# Tabbladen
	var tabs := UI.hbox(8)
	for c in [1, 2]:
		var open := SBSave.campaign_unlocked(c)
		var tb := Button.new()
		tb.text = ("CAMPAIGN %d" % c) if open else "🔒 CAMPAIGN %d" % c
		tb.custom_minimum_size = Vector2(0, 42)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 18)
		tb.disabled = not open
		if not open:
			tb.tooltip_text = "Finish all missions of campaign 1 to unlock Ground War."
		MainMenu._accent_button(tb, Color("ff4a3d") if c == 1 else Color("ffb347"), c == _camp)
		tb.pressed.connect(func() -> void:
			Sound.play("click")
			show_missions(c))
		tabs.add_child(tb)
	left.add_child(tabs)
	if _camp == 1:
		left.add_child(UI.neon_label("MISSIONS", 40, accent))
		left.add_child(UI.label("Operation Starbreaker · Ember Six (Thomas)", 15, UI.DIM))
	else:
		left.add_child(UI.neon_label("GROUND WAR", 40, accent))
		left.add_child(UI.label("Calder's World · Thomas and the Night Owls", 15, UI.DIM))
	var list := SBStory.list(_camp)
	for i in list.size():
		left.add_child(_mission_row(i, _camp))
	if _camp == 2:
		for k in SBStory.SOON2.size():
			var sn: Dictionary = SBStory.SOON2[k]
			var b := Button.new()
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 40)
			b.add_theme_font_size_override("font_size", 16)
			b.text = "  %d   🔒 %s   ·   %s   (coming soon)" % [list.size() + k + 1, sn.title, sn.sub]
			b.disabled = true
			MainMenu._accent_button(b, UI.DIM, false)
			left.add_child(b)
	left.add_child(_fill())
	left.add_child(_btn("◀  BACK", UI.DIM, func() -> void: show_title(false), 20))
	if _camp == 2 and not SBSave.mission_done("g1"):
		_voice.say([["reyes", "The fortress is gone, Thomas. But some of them got away, down to Calder's World."]])


func _mission_row(i: int, camp := 1) -> Control:
	var m: Dictionary = SBStory.list(camp)[i]
	var col: Color = m.col
	var open := SBSave.mission_unlocked(i, camp)
	var done := SBSave.mission_done(m.id)
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 56 if camp == 2 else 60)
	b.add_theme_font_size_override("font_size", 20)
	var tick := "✔ " if done else ("" if open else "🔒 ")
	b.text = "  %d   %s%s   ·   %s" % [i + 1, tick, m.title, m.sub]
	b.disabled = not open
	if done:
		var r: Dictionary = SBSave.missions[m.id]
		b.tooltip_text = "Best time %s · %d kills" % [UI.format_time(float(r.get("time", 0.0))), int(r.get("kills", 0))]
	MainMenu._accent_button(b, col, false)
	b.pressed.connect(func() -> void:
		Sound.play("click")
		show_briefing(String(m.id)))
	return b


func show_briefing(id: String) -> void:
	GameState.crumb("Starbreaker: briefing " + id)
	var m := SBStory.mission(id)
	var col: Color = m.col
	var root := _screen(col, false)
	var p := _panel(root, 0.04, 0.05, 0.5, 0.7, col)
	var c2 := SBStory.campaign_of(id) == 2
	p.add_child(UI.label(("GROUND WAR · " if c2 else "") + "MISSION %d  ·  BRIEFING" % (SBStory.mission_index(id) + 1), 16, Color(col, 0.85)))
	p.add_child(UI.neon_label(String(m.title), 46, col))
	p.add_child(UI.label(String(m.sub), 20, UI.TEXT))
	p.add_child(_wrap("OBJECTIVE\n" + String(m.goal), 18, Color("ffd23f")))
	var labels: Array = []
	for ph: Dictionary in m.phases:
		labels.append(String(ph.get("label", ph.type)))
	p.add_child(_wrap("  →  ".join(labels), 14, UI.DIM))
	if bool(m.get("spy", false)):
		p.add_child(_wrap("Spy drone: no weapons. Searchlights fill the ALARM meter; trees and hills block their beams.", 14, UI.DIM))
	elif bool(m.get("squad", false)):
		p.add_child(_wrap("Squad orders: Q / Tab or a free button on your radio (ATTACK, COVER ME, REGROUP). LOCK WARNING: break hard before the missile comes.", 14, UI.DIM))
	else:
		p.add_child(_wrap("Weapons fire on their own: keep targets inside the aiming square. Turrets and fighters drop energy. Level-ups give upgrades.", 14, UI.DIM))
	p.add_child(_fill())
	var row := UI.hbox(10)
	var go := _btn("🚀  LAUNCH", col, func() -> void: start_mission(id), 26, true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	var sk := _btn("SKIP TALK", UI.DIM, func() -> void: _voice.skip(), 16)
	row.add_child(sk)
	p.add_child(row)
	p.add_child(_btn("◀  MISSIONS", UI.DIM, show_missions, 18))
	var holo := TargetHolo.new()
	holo.mission = m
	holo.anchor_left = 0.55
	holo.anchor_right = 0.96
	holo.anchor_top = 0.06
	holo.anchor_bottom = 0.66
	root.add_child(holo)
	_voice.say(m.briefing)


func start_mission(id: String) -> void:
	GameState.crumb("Starbreaker: missie " + id + " start")
	Sound.play_music_for("starbreaker")
	_last_kind = "mission"
	_last_id = id
	_fly(SBStory.level_def("mission", id))


# ================================================================== vliegen en uitslag

func _fly(def: Dictionary) -> void:
	var session := FlightSession.new()
	session.setup(def, SBStory.interceptor())
	session.run_finished.connect(_on_result)
	session.quit_requested.connect(_on_quit.bind(session))
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _on_quit(session: FlightSession) -> void:
	# Esc tijdens de training: de afgelegde afstand telt nog wel.
	if session.sb_training != null and session.sb_training.dist > 1.0:
		var r := session.sb_training.make_result()
		r.aborted = true
		_on_result(r)
		return
	if _last_kind == "mission":
		show_briefing(_last_id)
	else:
		show_training()


func _on_result(r: Dictionary) -> void:
	if String(r.get("sb", "")) == "training":
		var was_open := SBSave.missions_unlocked()
		var i := SBStory.course_index(String(r.course))
		var next_was := SBSave.course_unlocked(i + 1)
		r.record = SBSave.record_training(String(r.course), float(r.dist), int(r.sb_score)) if not test_mode else bool(r.get("record", false))
		r.unlocked_next = i + 1 < SBStory.COURSES.size() and not next_was and SBSave.course_unlocked(i + 1)
		r.unlocked_missions = not was_open and SBSave.missions_unlocked()
		show_training_result(r)
	elif String(r.get("sb", "")) == "mission":
		show_mission_result(r)
	else:
		show_title(false)


func show_training_result(r: Dictionary) -> void:
	var c := SBStory.course(String(r.course))
	var col: Color = c.col
	var root := _screen(col, false)
	var p := _panel(root, 0.3, 0.04, 0.7, 0.96, col)
	p.add_child(UI.label("SIMULATOR · " + String(c.name), 16, Color(col, 0.85)))
	var crashed := bool(r.get("crashed", false))
	p.add_child(UI.neon_label("NEW RECORD!" if r.get("record", false) else ("SIM OVER" if crashed else "RUN ENDED"), 44, Color("ffd23f") if r.get("record", false) else col))
	if crashed and String(r.get("reason", "")) != "":
		p.add_child(UI.label(String(r.reason), 18, UI.BAD))
	var h := UI.hbox(30)
	h.add_child(_stat("DISTANCE", "%d m" % int(r.dist), Color.WHITE))
	h.add_child(_stat("SCORE", str(int(r.sb_score)), Color("ffd23f")))
	h.add_child(_stat("ROWS", str(int(r.get("rows", 0))), UI.TEXT))
	h.add_child(_stat("CLOSE CALLS", str(int(r.get("close_calls", 0))), Color("ff5a8a")))
	p.add_child(h)
	p.add_child(UI.label("Best: %d m  ·  %d" % [int(SBSave.best_dist(String(r.course))), SBSave.best_score(String(r.course))], 16, UI.DIM))
	var passed: Array = r.get("passed", [])
	if not passed.is_empty():
		p.add_child(UI.label("▲ Passed: " + ", ".join(PackedStringArray(passed)), 15, Color(1.0, 0.55, 0.85)))
	var mi := SBSave.medal_for(float(r.dist))
	if mi >= 0:
		p.add_child(UI.label("🏅 %s MEDAL RUN" % String(SBStory.MEDALS[mi][1]), 16, Color(SBStory.MEDALS[mi][2])))
	p.add_child(_leaderboard(String(r.course), float(r.dist)))
	var i := SBStory.course_index(String(r.course))
	if r.get("unlocked_missions", false):
		p.add_child(UI.neon_label("🚀 MISSIONS UNLOCKED!", 26, Color("ff4a3d")))
		_voice.say([["brannock", "That's it, Thomas. You're ready. Commander Reyes is waiting for you."],
			["reyes", "Welcome to Operation Starbreaker, pilot."]])
	elif r.get("unlocked_next", false):
		p.add_child(UI.neon_label("🔓 %s UNLOCKED" % String(SBStory.COURSES[i + 1].name), 24, Color(SBStory.COURSES[i + 1].col)))
		_voice.say([["brannock", "Good flying. Next module is open."]])
	elif float(r.dist) < SBSave.PASS_DIST:
		p.add_child(UI.label("%d m more to pass this module." % int(SBSave.PASS_DIST - maxf(float(r.dist), SBSave.best_dist(String(r.course)))), 16, UI.DIM))
	p.add_child(_fill())
	var row := UI.hbox(10)
	var again := _btn("↻  AGAIN", col, func() -> void: start_training(String(r.course)), 22, true)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(again)
	if i + 1 < SBStory.COURSES.size() and SBSave.course_unlocked(i + 1):
		var nx := _btn("NEXT ▶", Color(SBStory.COURSES[i + 1].col), func() -> void: start_training(String(SBStory.COURSES[i + 1].id)), 22)
		nx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nx)
	p.add_child(row)
	var row2 := UI.hbox(10)
	var cs := _btn("COURSES", UI.DIM, show_training, 18)
	cs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(cs)
	if SBSave.missions_unlocked():
		var ms := _btn("MISSIONS", Color("ff4a3d"), show_missions, 18)
		ms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(ms)
	p.add_child(row2)


## Leaderboard van een module: een venster van 7 regels rond jouw beste plek; de run van nu licht op.
func _leaderboard(course: String, this_run: float) -> Control:
	var lb := SBSave.leaderboard(course)
	var mine := -1
	for k in lb.size():
		if lb[k].you and (mine < 0 or absf(float(lb[k].dist) - this_run) < 0.05):
			mine = k
	var a := clampi(mine - 3, 0, maxi(lb.size() - 7, 0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(UI.label("🏆 LEADERBOARD", 15, Color("ffd23f")))
	for k in range(a, mini(a + 7, lb.size())):
		var e: Dictionary = lb[k]
		var now: bool = e.you and absf(float(e.dist) - this_run) < 0.05
		var col := Color("ffd23f") if now else (Color(0.5, 0.9, 1.0) if e.you else UI.TEXT)
		var row := UI.hbox(8)
		var l1 := UI.label("#%d" % (k + 1), 14, col)
		l1.custom_minimum_size.x = 40
		row.add_child(l1)
		var l2 := UI.label(("▶ " if now else "") + String(e.name) + ("  " + String(e.date) if e.you and String(e.date) != "" else ""), 14, col)
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l2)
		row.add_child(UI.label("%d m" % int(e.dist), 14, col))
		box.add_child(row)
	return box


func show_mission_result(r: Dictionary) -> void:
	var m := SBStory.mission(String(r.mission))
	var col: Color = m.col
	var ok := bool(r.get("success", false))
	var root := _screen(col if ok else Color("ff4a3d"), not ok)
	var p := _panel(root, 0.04, 0.08, 0.5, 0.7, col)
	var camp := SBStory.campaign_of(String(m.id))
	var mlist := SBStory.list(camp)
	p.add_child(UI.label(("GROUND WAR · " if camp == 2 else "") + "MISSION %d  ·  %s" % [SBStory.mission_index(String(m.id)) + 1, m.title], 16, Color(col, 0.85)))
	p.add_child(UI.neon_label("MISSION COMPLETE" if ok else "MISSION FAILED", 44, UI.GOOD if ok else UI.BAD))
	var h := UI.hbox(30)
	h.add_child(_stat("TIME", UI.format_time(float(r.get("sb_time", r.get("time", 0.0)))), Color.WHITE))
	h.add_child(_stat("KILLS", str(int(r.get("kills", 0))), Color("ffd23f")))
	h.add_child(_stat("SCORE", str(int(r.get("score", 0))), UI.TEXT))
	p.add_child(h)
	var i := SBStory.mission_index(String(m.id))
	var last := i + 1 >= mlist.size()
	if ok:
		if last and camp == 1:
			p.add_child(UI.neon_label("★ THE STAR FORTRESS IS GONE ★", 24, Color("ff5aff")))
			p.add_child(_wrap("You finished Operation Starbreaker. Replay any mission to beat your time.", 15, UI.DIM))
			if SBSave.campaign_unlocked(2):
				p.add_child(UI.neon_label("🔓 CAMPAIGN 2: GROUND WAR", 22, Color("ffb347")))
		elif last:
			p.add_child(UI.neon_label("★ GROUND WAR: TO BE CONTINUED ★", 22, Color("ffb347")))
			p.add_child(_wrap("More Ground War missions are on their way. Replay any mission to beat your time.", 15, UI.DIM))
		else:
			p.add_child(UI.neon_label("🔓 NEXT: %s" % String(mlist[i + 1].title), 22, Color(mlist[i + 1].col)))
		_voice.say(m.debrief)
	else:
		p.add_child(_wrap("Upgrades and level-ups reset each sortie. Keep moving, and collect energy." if camp == 1 else "Use the trees and hills. Order your squad. Break hard when a bandit locks on.", 15, UI.DIM))
		_voice.say([["reyes", "Shake it off, Thomas. We go again."]])
	p.add_child(_fill())
	var row := UI.hbox(10)
	if ok and not last:
		var nx := _btn("NEXT BRIEFING ▶", Color(mlist[i + 1].col), func() -> void: show_briefing(String(mlist[i + 1].id)), 22, true)
		nx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nx)
	elif ok and last and camp == 1 and SBSave.campaign_unlocked(2):
		var nx2 := _btn("GROUND WAR ▶", Color("ffb347"), func() -> void: show_missions(2), 22, true)
		nx2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nx2)
	var again := _btn("↻  RETRY" if not ok else "↻  REPLAY", col, func() -> void: start_mission(String(m.id)), 22, not ok)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(again)
	p.add_child(row)
	p.add_child(_btn("MISSIONS", UI.DIM, show_missions, 18))
	_badges(root, r, col)


## Badges rechts naast de uitslag: brons, zilver of goud per prestatie, met een tekeningetje.
## Met de muis of de sticks (roll links/rechts, pitch omhoog/omlaag) kies je een badge; onderaan
## staat dan wat hij betekent en hoeveel je nog nodig hebt voor de volgende rang.
func _badges(root: Control, r: Dictionary, col: Color) -> void:
	var ok := bool(r.get("success", false))
	var dmg := float(r.get("dmg_taken", 999.0))
	# icoon, naam, waarde, eenheid, rangen (brons/zilver/goud), uitleg, minder = beter
	var defs := [
		["kills", "ACE PILOT", int(r.get("kills", 0)), "kills", [10, 25, 50], "Destroy enemies during the mission.", false],
		["chest", "TREASURE HUNTER", int(r.get("chests", 0)), "chests", [1, 2, 4], "Open supply pods (fly into them or shoot them).", false],
		["coin", "SCAVENGER", int(r.get("coins", 0)), "coins", [20, 60, 120], "Collect coins from supply pods.", false],
		["trick", "SHOWBOAT", int(r.get("tricks", 0)), "tricks", [5, 15, 30], "Do tricks while you fight: flips, rolls, spins.", false],
		["armor", "IRON HULL", int(dmg), "damage", [60, 25, 0], "Finish the mission while taking as little damage as possible.", true],
		["crit", "SHARPSHOOTER", int(r.get("crits", 0)), "crits", [5, 15, 40], "Land critical hits (the big gold numbers).", false],
		["boss", "GIANT SLAYER", int(r.get("bosses", 0)), "bosses", [1, 2, 3], "Defeat bosses.", false],
		["power", "OVERCLOCKED", int(r.get("lvl", 1)), "level", [3, 6, 9], "Level up your interceptor by collecting energy.", false],
	]
	var p := _panel(root, 0.53, 0.08, 0.96, 0.7, col)
	var head := UI.hbox(12)
	head.add_child(UI.neon_label("BADGES", 30, Color("ffd23f")))
	var got_l := UI.label("", 16, UI.DIM)
	head.add_child(got_l)
	p.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	p.add_child(grid)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("normal_font_size", 15)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(info)
	var medals: Array[Badge] = []
	var texts: Array[String] = []
	var delay := 0.35
	var got := 0
	for b: Array in defs:
		var v: int = b[2]
		var steps: Array = b[4]
		var lower: bool = b[6]
		var tier := 0
		for k in steps.size():
			if (v <= int(steps[k]) if lower else v >= int(steps[k])):
				tier = k + 1
		if lower and not ok:
			tier = 0
		if tier > 0:
			got += 1
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_STOP
		var m := Badge.new()
		m.icon = String(b[0])
		m.tier = tier
		m.custom_minimum_size = Vector2(0, 84)
		m.delay = delay
		if tier > 0:
			delay += 0.18
		vb.add_child(m)
		var t := UI.label(String(b[1]), 13, Badge.TIER_COL[tier] if tier > 0 else UI.DIM)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(t)
		var val := UI.label("%d %s" % [v, b[3]], 12, UI.TEXT if tier > 0 else Color(UI.DIM, 0.7))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(val)
		grid.add_child(vb)
		medals.append(m)
		# Uitleg + wat je nog moet doen voor de volgende rang
		var names := ["BRONZE", "SILVER", "GOLD"]
		var cols := ["d08a4a", "d9e4ee", "ffd23f"]
		var rank := "[color=#%s]%s[/color]" % [cols[tier - 1], names[tier - 1]] if tier > 0 else "[color=#8890a0]not earned[/color]"
		var nxt := ""
		if tier >= 3:
			nxt = "[color=#ffd23f]Maxed out. Gold![/color]"
		elif lower:
			nxt = "Next: [color=#%s]%s[/color] at %d damage or less%s." % [cols[tier], names[tier], int(steps[tier]), "" if ok else " (and complete the mission)"]
		else:
			nxt = "Next: [color=#%s]%s[/color] at %d %s ([b]%d more[/b])." % [cols[tier], names[tier], int(steps[tier]), b[3], int(steps[tier]) - v]
		var ranks := "Bronze %d · Silver %d · Gold %d" % [steps[0], steps[1], steps[2]]
		texts.append("[b]%s[/b]  %s\n%s\n%s\n[color=#8890a0]%s %s[/color]" % [b[1], rank, b[5], nxt, ranks, b[3] if not lower else "damage or less"])
		var idx := texts.size() - 1
		vb.mouse_entered.connect(func() -> void: _badge_pick(idx, medals, texts, info))
	got_l.text = "%d / %d earned  ·  hover or roll to inspect" % [got, defs.size()]
	_badge_pick(0, medals, texts, info)
	# Sticks: roll = links/rechts, pitch = rij omhoog/omlaag
	var nav := BadgeNav.new()
	nav.add_to_group("own_pad")
	nav.count = medals.size()
	nav.on_move = func(i: int) -> void: _badge_pick(i, medals, texts, info)
	root.add_child(nav)


func _badge_pick(i: int, medals: Array[Badge], texts: Array[String], info: RichTextLabel) -> void:
	if not is_instance_valid(info):
		return
	for k in medals.size():
		medals[k].selected = k == i
	info.text = texts[i]


func _tier(v: int, steps: Array) -> int:
	var t := 0
	for i in steps.size():
		if v >= int(steps[i]):
			t = i + 1
	return t


func _stat(title: String, value: String, col: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UI.label(title, 13, UI.DIM))
	v.add_child(UI.label(value, 30, col))
	return v


# ================================================================== tekenwerk

## Sterrenhemel met het Sterrenfort als draadmodel dat langzaam draait.
class Backdrop:
	extends Control
	var accent := Color("ff4a3d")
	var show_fort := true
	## Plek van het fort (fractie van het scherm) en straal (fractie van de hoogte)
	var fort_pos := Vector2(0.7, 0.5)
	var fort_r := 0.3
	var _t := 0.0
	var _stars: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 260:
			_stars.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.2, 1.0)))

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var sz := size
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.012, 0.03))
		# Nevel
		for k in 3:
			var c := Vector2(sz.x * (0.3 + 0.25 * k), sz.y * (0.35 + 0.2 * sin(k * 2.0)))
			for r in 8:
				draw_circle(c, sz.y * (0.5 - r * 0.05), Color(Color("3a1d6e") if k != 1 else Color("12305a"), 0.035))
		for s: Vector3 in _stars:
			var x := fposmod(s.x * sz.x - _t * 6.0 * s.z, sz.x)
			var tw := 0.6 + 0.4 * sin(_t * 2.0 + s.x * 40.0)
			draw_circle(Vector2(x, s.y * sz.y), 0.6 + s.z * 1.3, Color(1, 1, 1, s.z * tw))
		if not show_fort:
			_draw_grid(sz)
			return
		# Planeet
		var pc := Vector2(sz.x * 0.86, sz.y * 1.1)
		draw_circle(pc, sz.y * 0.45, Color("0d1a2e"))
		draw_arc(pc, sz.y * 0.45, PI, TAU, 96, Color(0.35, 0.6, 1.0, 0.5), 3.0, true)
		# Fort
		var c := Vector2(sz.x * fort_pos.x, sz.y * fort_pos.y)
		var R := sz.y * fort_r
		draw_circle(c, R, Color(0.05, 0.055, 0.07))
		var rot := _t * 0.12
		var tilt := 0.35
		var line := Color(0.55, 0.6, 0.7, 0.35)
		for i in range(1, 12):
			# breedtecirkels
			var lat := -PI / 2 + PI * i / 12.0
			var pts := PackedVector2Array()
			for j in 49:
				var lon := TAU * j / 48.0
				pts.append(_proj(c, R, lat, lon, rot, tilt))
			_draw_front(pts, c, R, lat, rot, tilt, line, i == 6)
		for j in 16:
			var lon := TAU * j / 16.0 + rot
			var pts2 := PackedVector2Array()
			for i in 33:
				var lat := -PI / 2 + PI * i / 32.0
				pts2.append(_proj(c, R, lat, lon - rot, rot, tilt))
			draw_polyline(pts2, Color(line, 0.18), 1.0, true)
		# Krater (superlaser)
		var cp := c + Vector2(-0.38, -0.32) * R
		draw_circle(cp, R * 0.2, Color(0.03, 0.035, 0.05))
		draw_arc(cp, R * 0.2, 0, TAU, 48, Color(accent, 0.8), 2.0, true)
		draw_circle(cp, R * (0.04 + 0.015 * sin(_t * 3.0)), Color(accent, 0.9))
		draw_arc(c, R, 0, TAU, 128, Color(accent, 0.35), 2.0, true)
		# Knipperlichtjes
		for k in 14:
			var a := k * 1.7 + rot
			var p := _proj(c, R, sin(k * 3.1) * 1.2, a * 1.3, rot, tilt)
			if fmod(_t * 1.5 + k * 0.37, 1.0) < 0.5:
				draw_circle(p, 2.0, Color(1.0, 0.3, 0.2) if k % 3 else Color(0.4, 0.9, 1.0))
		_draw_grid(sz)

	func _proj(c: Vector2, R: float, lat: float, lon: float, rot: float, tilt: float) -> Vector2:
		var x := cos(lat) * sin(lon + rot)
		var y := sin(lat)
		var z := cos(lat) * cos(lon + rot)
		var y2 := y * cos(tilt) - z * sin(tilt)
		return c + Vector2(x, -y2) * R

	func _draw_front(pts: PackedVector2Array, _c: Vector2, _R: float, lat: float, _rot: float, _tilt: float, col: Color, trench: bool) -> void:
		if trench:
			draw_polyline(pts, Color(accent, 0.55), 3.0, true)
		else:
			draw_polyline(pts, Color(col, 0.25 + 0.1 * cos(lat)), 1.0, true)

	func _draw_grid(sz: Vector2) -> void:
		# Scanlijnen over het hele scherm
		var y := fmod(_t * 40.0, 6.0)
		while y < sz.y:
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0, 0, 0, 0.12))
			y += 6.0


## De vijf personages als 3D-koppen (SBBust), met hun naam eronder. Om de beurt "praat" er een.
class CastStrip:
	extends Control
	var _t := 0.0
	var _busts: Array[SBBust] = []
	const KEYS := ["thomas", "reyes", "brannock", "kit", "vorn"]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in KEYS:
			var b := SBBust.new()
			b.who = k
			add_child(b)
			_busts.append(b)
		resized.connect(_layout)
		_layout()

	func _layout() -> void:
		var w := size.x / KEYS.size()
		var side := minf(size.y * 0.78, w * 0.86)
		for i in _busts.size():
			_busts[i].position = Vector2(w * (i + 0.5) - side * 0.5, 0)
			_busts[i].size = Vector2(side, side)

	func _process(d: float) -> void:
		_t += d
		for i in _busts.size():
			_busts[i].talk = fmod(_t + i * 2.0, 10.0) < 1.2
		queue_redraw()

	func _draw() -> void:
		var f := ThemeDB.fallback_font
		var w := size.x / KEYS.size()
		for i in KEYS.size():
			var c: Dictionary = SBStory.CAST[KEYS[i]]
			draw_string(f, Vector2(w * i, size.y * 0.97), String(c.name), HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(c.col, 0.95))


## Kleine stickjes: welke assen je in dit parcours gebruikt.
class StickIcon:
	extends Control
	var active: Dictionary = {}
	var col := Color.WHITE

	func _draw() -> void:
		var h := size.y
		var r := h * 0.42
		var f := ThemeDB.fallback_font
		for k in 2:
			var c := Vector2(r + 6.0 + k * (r * 2.0 + 18.0), h * 0.5)
			draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color(1, 1, 1, 0.05))
			draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color(col, 0.3), false, 1.0)
			var vert := "throttle" if k == 0 else "pitch"
			var hor := "yaw" if k == 0 else "roll"
			var vc := col if active.get(vert, false) else Color(1, 1, 1, 0.12)
			var hc := col if active.get(hor, false) else Color(1, 1, 1, 0.12)
			draw_line(c + Vector2(0, -r * 0.85), c + Vector2(0, r * 0.85), vc, 3.0)
			draw_line(c + Vector2(-r * 0.85, 0), c + Vector2(r * 0.85, 0), hc, 3.0)
			draw_circle(c, 4.0, col)
		var names: Array = []
		for a in ["throttle", "yaw", "pitch", "roll"]:
			if active.get(a, false):
				names.append(String(a).to_upper())
		draw_string(f, Vector2(r * 4.0 + 34.0, h * 0.55), " + ".join(names), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)


## Hologram van het missiedoel op het briefingscherm.
class TargetHolo:
	extends Control
	var mission: Dictionary
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		if int(mission.get("campaign", 1)) == 2:
			_draw_planet()
			return
		var col: Color = mission.col
		var sz := size
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, sz), Color(col, 0.05))
		draw_rect(Rect2(Vector2.ZERO, sz), Color(col, 0.5), false, 2.0)
		# Hoekjes
		for cx in [0.0, sz.x]:
			for cy in [0.0, sz.y]:
				var dx := 24.0 if cx == 0.0 else -24.0
				var dy := 24.0 if cy == 0.0 else -24.0
				draw_line(Vector2(cx, cy), Vector2(cx + dx, cy), col, 4.0)
				draw_line(Vector2(cx, cy), Vector2(cx, cy + dy), col, 4.0)
		var c := sz * 0.5 + Vector2(0, 10)
		var R := minf(sz.x, sz.y) * 0.32
		# Bol van het fort, met de doelen als knipperende punten
		draw_arc(c, R, 0, TAU, 96, Color(col, 0.6), 2.0, true)
		for i in range(1, 8):
			var y := -R + 2.0 * R * i / 8.0
			var w := sqrt(maxf(R * R - y * y, 0.0))
			draw_line(c + Vector2(-w, y), c + Vector2(w, y), Color(col, 0.18), 1.0)
		for j in 8:
			var a := TAU * j / 8.0 + _t * 0.4
			var pts := PackedVector2Array()
			for i in 33:
				var lat := -PI / 2 + PI * i / 32.0
				pts.append(c + Vector2(cos(lat) * sin(a) * R, sin(lat) * R))
			if cos(a) > 0.0:
				draw_polyline(pts, Color(col, 0.22), 1.0, true)
		# Loopgraaf en krater
		draw_line(c + Vector2(-R, 0), c + Vector2(R, 0), Color(col, 0.9), 3.0)
		var cp := c + Vector2(-0.4, -0.38) * R
		draw_arc(cp, R * 0.2, 0, TAU, 40, Color(col, 0.9), 2.0, true)
		var ph: Dictionary = (mission.phases as Array)[0]
		var spots: Array = []
		match String(ph.type):
			"targets":
				var n := int(ph.count)
				for k in n:
					match String(ph.kind):
						"pylon":
							spots.append(cp + Vector2(cos(TAU * k / n), sin(TAU * k / n)) * R * 0.24)
						"vent":
							spots.append(c + Vector2((k - 1) * R * 0.45, 0))
						_:
							spots.append(c + Vector2(cos(k * 2.3 + 0.6), sin(k * 2.3 + 0.6) * 0.8) * R * 0.6)
			"convoy", "capital":
				var n2 := 3 if String(ph.type) == "convoy" else 1
				for k in n2:
					var a := _t * 0.3 + k * 0.5
					var p := c + Vector2(cos(a), sin(a) * 0.35) * R * 1.3
					spots.append(p)
					draw_rect(Rect2(p - Vector2(14, 5) * (1.0 + float(n2 == 1)), Vector2(28, 10) * (1.0 + float(n2 == 1))), Color(col, 0.8), false, 2.0)
				draw_arc(c, R * 1.3, 0, TAU, 96, Color(col, 0.25), 1.0, true)
			"boss":
				spots.append(c)
			"sat":
				# Drie satellieten in een baan, en het moederschip buiten het fort
				draw_arc(c, R * 1.3, 0, TAU, 96, Color(col, 0.25), 1.0, true)
				for k in 3:
					var a := -PI * 0.5 + TAU * k / 3.0 + _t * 0.15
					var sp := c + Vector2(cos(a), sin(a)) * R * 1.3
					spots.append(sp)
					draw_line(sp - Vector2(16, 0), sp + Vector2(16, 0), Color(col, 0.9), 3.0)
				var cp2 := c + Vector2(-R * 1.25, -R * 1.05)
				draw_rect(Rect2(cp2 - Vector2(22, 6), Vector2(44, 12)), Color(0.4, 0.85, 1.0, 0.9), false, 2.0)
				draw_string(ThemeDB.fallback_font, cp2 + Vector2(-30, -12), "RESOLUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 0.85, 1.0))
				var gp := c + Vector2(R * 1.35, R * 0.95)
				draw_arc(gp, 12.0, 0, TAU, 24, Color(0.4, 0.85, 1.0, 0.9), 3.0, true)
				draw_string(ThemeDB.fallback_font, gp + Vector2(-30, 28), "STARGATE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.4, 0.85, 1.0))
		for p: Vector2 in spots:
			var k := 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(p, 5.0, Color(1.0, 0.85, 0.3))
			draw_arc(p, 9.0 + 5.0 * k, 0, TAU, 24, Color(1.0, 0.85, 0.3, 1.0 - k), 2.0, true)
		draw_string(f, Vector2(16, 30), "TACTICAL · STAR FORTRESS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		draw_string(f, Vector2(16, sz.y - 16), "TARGET: %s" % String(ph.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.85, 0.3))
		var scan := fmod(_t * 0.4, 1.0) * sz.y
		draw_line(Vector2(0, scan), Vector2(sz.x, scan), Color(col, 0.25), 2.0)


	## Campagne 2: een tactische kaart van Calder's World (bovenaanzicht) met de kloof, de
	## basissen, onze landingsplaats en de doelen van deze missie.
	func _draw_planet() -> void:
		var col: Color = mission.col
		var sz := size
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, sz), Color(col, 0.05))
		draw_rect(Rect2(Vector2.ZERO, sz), Color(col, 0.5), false, 2.0)
		var half := 440.0
		var k := minf(sz.x, sz.y - 70.0) / (half * 2.0)
		var c := Vector2(sz.x * 0.5, (sz.y + 30.0) * 0.5)
		var to := func(x: float, z: float) -> Vector2: return c + Vector2(x, z) * k
		# Hoogtelijnen (rondjes ruis) en raster
		for i in 9:
			var gx := -half + i * half * 2.0 / 8.0
			draw_line(to.call(gx, -half), to.call(gx, half), Color(col, 0.1), 1.0)
			draw_line(to.call(-half, gx), to.call(half, gx), Color(col, 0.1), 1.0)
		for i in 7:
			var r := 40.0 + i * 26.0
			draw_arc(to.call(-120.0 + i * 12.0, 180.0), r * k, 0, TAU, 40, Color(col, 0.08), 1.0)
		# Bos rond de afluisterpost
		draw_circle(to.call(-215.0, -120.0), 150.0 * k, Color(0.2, 0.6, 0.3, 0.12))
		# Kloof
		var pts := PackedVector2Array()
		for p: Vector2 in SBPlanetMap.CANYON:
			pts.append(to.call(clampf(p.x, -half, half), p.y))
		draw_polyline(pts, Color(0.75, 0.5, 0.3, 0.55), 14.0 * k * 3.0, true)
		draw_polyline(pts, Color(0.95, 0.75, 0.5, 0.8), 2.0, true)
		# Basissen
		var names := {"post": "LISTENING POST", "halo": "RADAR HALO", "kessel": "DEPOT KESSEL", "camp": "COLONY", "iron_root": "IRON ROOT", "lz": "LZ"}
		for key: String in SBPlanetMap.SITES:
			var sp: Vector2 = SBPlanetMap.SITES[key][0]
			var p: Vector2 = to.call(sp.x, sp.y)
			var ours := key == "lz"
			var bc := Color(0.4, 0.85, 1.0) if ours else Color(1.0, 0.35, 0.25)
			draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), Color(bc, 0.9), false, 2.0)
			draw_string(f, p + Vector2(-60, 22), String(names.get(key, key)), HORIZONTAL_ALIGNMENT_CENTER, 120, 11, bc)
		# Doelen van de eerste fase(n)
		var spots: Array = []
		for ph: Dictionary in mission.phases:
			match String(ph.type):
				"reach":
					var pp: Vector3 = SBPlanetMap.POINTS.get(String(ph.point), Vector3.ZERO)
					spots.append(to.call(pp.x, pp.z))
				"listen":
					var sp2: Vector2 = SBPlanetMap.SITES.post[0]
					spots.append(to.call(sp2.x, sp2.y))
				"recon":
					for kk: String in ph.points:
						if SBPlanetMap.POINTS.has(kk):
							var pp2: Vector3 = SBPlanetMap.POINTS[kk]
							spots.append(to.call(pp2.x, pp2.z))
				"sabotage":
					if SBPlanetMap.POINTS.has(String(ph.point)):
						var pp3: Vector3 = SBPlanetMap.POINTS[String(ph.point)]
						spots.append(to.call(pp3.x, pp3.z))
		var lzp: Vector2 = SBPlanetMap.SITES.lz[0]
		var prev: Vector2 = to.call(lzp.x, lzp.y)
		for i in spots.size():
			var p: Vector2 = spots[i]
			draw_dashed_line(prev, p, Color(1.0, 0.85, 0.3, 0.6), 2.0, 8.0)
			prev = p
		for p: Vector2 in spots:
			var kk := 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(p, 5.0, Color(1.0, 0.85, 0.3))
			draw_arc(p, 9.0 + 5.0 * kk, 0, TAU, 24, Color(1.0, 0.85, 0.3, 1.0 - kk), 2.0, true)
		draw_string(f, Vector2(16, 30), "TACTICAL · CALDER'S WORLD", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		var first: Dictionary = (mission.phases as Array)[0]
		draw_string(f, Vector2(16, sz.y - 16), "OBJECTIVE: %s" % String(first.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.85, 0.3))
		var scan := fmod(_t * 0.4, 1.0) * sz.y
		draw_line(Vector2(0, scan), Vector2(sz.x, scan), Color(col, 0.25), 2.0)


## Een medaille met lint: kleur per niveau (brons, zilver, goud) en een getekend icoontje.
## Verdiende badges ploppen een voor een op en krijgen een glimmende veeg.
class Badge:
	extends Control
	const TIER_COL := [Color(0.35, 0.38, 0.45), Color("d08a4a"), Color("d9e4ee"), Color("ffd23f")]
	var icon := ""
	var tier := 0
	var delay := 0.0
	var selected := false
	var _t := 0.0
	var _pop := 0.0
	var _played := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		_t += d
		if tier > 0 and _t > delay:
			_pop = minf(1.0, _pop + d * 4.0)
			if not _played:
				_played = true
				Sound.play("ding", 0.8 + tier * 0.15, -6.0)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.46)
		var R := minf(size.x, size.y) * 0.36
		var col: Color = TIER_COL[tier]
		var k := 1.0
		if tier > 0:
			# Plop: even groter dan normaal en dan terugveren
			k = 0.0 if _pop <= 0.0 else 1.0 + sin(_pop * PI) * 0.25
			if _pop <= 0.0:
				_draw_medal(c, R, TIER_COL[0], 0.35)
				return
		_draw_medal(c, R * k, col, 1.0 if tier > 0 else 0.35)

	func _draw_medal(c: Vector2, R: float, col: Color, a: float) -> void:
		if selected:
			draw_arc(c, R * 1.42, 0, TAU, 40, Color(1, 1, 1, 0.55 + 0.3 * sin(_t * 5.0)), 2.0)
		# Lint
		var rib := Color(col.darkened(0.35), a)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-R * 0.55, R * 0.4), c + Vector2(-R * 0.1, R * 0.55),
			c + Vector2(-R * 0.35, R * 1.25), c + Vector2(-R * 0.55, R * 1.05), c + Vector2(-R * 0.8, R * 1.2)]), rib)
		draw_colored_polygon(PackedVector2Array([c + Vector2(R * 0.55, R * 0.4), c + Vector2(R * 0.1, R * 0.55),
			c + Vector2(R * 0.35, R * 1.25), c + Vector2(R * 0.55, R * 1.05), c + Vector2(R * 0.8, R * 1.2)]), rib)
		# Achthoekige plaat met rand
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 8:
			var ang := TAU * (i + 0.5) / 8.0
			outer.append(c + Vector2(cos(ang), sin(ang)) * R)
			inner.append(c + Vector2(cos(ang), sin(ang)) * R * 0.8)
		if tier > 0:
			draw_circle(c, R * 1.25, Color(col, 0.10 + 0.05 * sin(_t * 3.0)))
		draw_colored_polygon(outer, Color(col, a))
		draw_colored_polygon(inner, Color(0.05, 0.06, 0.1, 0.95))
		# Glimmende veeg over de plaat
		if tier > 0:
			var sw := fmod(_t * 0.6 + delay, 2.0) - 0.5
			if sw < 1.0:
				var x := c.x + (sw * 2.0 - 1.0) * R * 0.5
				draw_line(Vector2(x - R * 0.2, c.y + R * 0.45), Vector2(x + R * 0.2, c.y - R * 0.45), Color(1, 1, 1, 0.16), R * 0.16)
		var ic := Color(col, a) if tier > 0 else Color(0.5, 0.55, 0.62, 0.5)
		_draw_icon(c, R * 0.5, ic)
		# Sterretjes voor het niveau
		for i in tier:
			var sx := c.x + (i - (tier - 1) * 0.5) * R * 0.42
			SwarmIcons._star(self, Vector2(sx, c.y - R * 1.02), R * 0.16, 5, Color("ffd23f"))

	func _draw_icon(c: Vector2, r: float, col: Color) -> void:
		match icon:
			"kills":
				# Vizier met een vijandelijk jachtvliegtuigje
				draw_arc(c, r, 0, TAU, 24, col, 2.0)
				for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c + d * r * 0.7, c + d * r * 1.25, col, 2.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.45), c + Vector2(r * 0.45, r * 0.3),
					c + Vector2(0, r * 0.12), c + Vector2(-r * 0.45, r * 0.3)]), col)
			"trick":
				# Drone die een flip maakt: cirkelpijl om een droneje
				draw_arc(c, r * 0.95, -PI * 0.15, PI * 1.45, 24, col, 2.5)
				var tip := c + Vector2(cos(-PI * 0.15), sin(-PI * 0.15)) * r * 0.95
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.3, -r * 0.1), tip + Vector2(r * 0.2, -r * 0.3), tip + Vector2(r * 0.1, r * 0.25)]), col)
				draw_line(c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), col, 2.5)
				draw_circle(c + Vector2(-r * 0.45, 0), r * 0.16, col)
				draw_circle(c + Vector2(r * 0.45, 0), r * 0.16, col)
			"boss":
				# Kroon
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(-r, -r * 0.4), c + Vector2(-r * 0.5, r * 0.05),
					c + Vector2(0, -r * 0.7), c + Vector2(r * 0.5, r * 0.05), c + Vector2(r, -r * 0.4), c + Vector2(r, r * 0.5)]), col)
				draw_circle(c + Vector2(0, -r * 0.8), r * 0.14, col)
			_:
				SwarmIcons.draw(self, icon, c, r, col)


## Badges doorlopen met de sticks.
class BadgeNav:
	extends Node
	var count := 8
	var on_move: Callable
	var _i := 0
	var _roll_latch := true
	var _pitch_latch := true

	func _process(d: float) -> void:
		var st := Calibration.get_sticks(d)
		var roll: float = st.get("roll", 0.0)
		var pitch: float = st.get("pitch", 0.0)
		var n := _i
		if absf(roll) > 0.6:
			if not _roll_latch:
				_roll_latch = true
				n = (_i + (1 if roll > 0.0 else -1) + count) % count
		elif absf(roll) < 0.3:
			_roll_latch = false
		if absf(pitch) > 0.6:
			if not _pitch_latch:
				_pitch_latch = true
				n = (_i + 4) % count
		elif absf(pitch) < 0.3:
			_pitch_latch = false
		if n != _i:
			_i = n
			Sound.play("click", 1.2, -6.0)
			if on_move.is_valid():
				on_move.call(_i)
