extends Node
## Schakelt tussen schermen: menu, garage, calibratie, vliegen, resultaat.
##
## Start met `-- --smoke` (na de Godot-argumenten) voor een automatische testvlucht,
## of `-- --shot=<map>` voor screenshots van een paar levels.

var _current: Node
var _last_race: bool = false
var _last_level: String = ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--smoke" in args:
		_smoke_test.call_deferred()
		return
	if "--tricktest" in args:
		_trick_test.call_deferred()
		return
	if "--circuit-retry-test" in args:
		_circuit_retry_test.call_deferred()
		return
	if "--armytest" in args:
		_army_test.call_deferred()
		return
	if "--burrow-test" in args:
		_burrow_animation_test.call_deferred()
		return
	if "--town-test" in args:
		_town_test.call_deferred()
		return
	if "--town-launch-test" in args:
		_town_launch_test.call_deferred()
		return
	if "--sb-module-click-test" in args:
		_sb_module_click_test.call_deferred()
		return
	if "--dojo-race-test" in args:
		_dojo_race_test.call_deferred()
		return
	if "--dojo-level-select-test" in args:
		_dojo_level_select_test.call_deferred()
		return
	if "--dojo-exit-test" in args:
		_dojo_exit_test.call_deferred()
		return
	for a in args:
		if a.begins_with("--jungletest="):
			_jungle_test.call_deferred(a.trim_prefix("--jungletest="))
			return
		if a == "--ghosttest":
			_ghost_test.call_deferred()
		if a == "--day":
			GameState.day_mode = true
		if a.begins_with("--shotosd="):
			_osd_shots.call_deferred(a.trim_prefix("--shotosd="))
		if a.begins_with("--numtest="):
			_num_test.call_deferred(a.trim_prefix("--numtest="))
		if a.begins_with("--spacetour="):
			_space_tour.call_deferred(a.trim_prefix("--spacetour="))
		if a.begins_with("--spacezoo="):
			_space_zoo.call_deferred(a.trim_prefix("--spacezoo="))
		if a.begins_with("--swarmzoo="):
			_swarm_zoo.call_deferred(a.trim_prefix("--swarmzoo="))
		if a.begins_with("--swarmbeasts="):
			_swarm_beasts.call_deferred(a.trim_prefix("--swarmbeasts="))
		if a.begins_with("--dojotest="):
			_dojo_test.call_deferred(a.trim_prefix("--dojotest="))
			return
		if a.begins_with("--sbtrain="):
			_sb_train_test.call_deferred(a.trim_prefix("--sbtrain="))
			return
		# --sbdiff=0..3: Starbreaker-moeilijkheid voor deze test (zet hem vóór --sbmission/--sbtrain)
		if a.begins_with("--sbdiff="):
			SBSave.difficulty = clampi(int(a.trim_prefix("--sbdiff=")), 0, 3)
		if a.begins_with("--sbmission="):
			_sb_mission_test.call_deferred(a.trim_prefix("--sbmission="))
			return
		if a.begins_with("--pathtest="):
			_path_test.call_deferred(a.trim_prefix("--pathtest="))
			return
		if a.begins_with("--coachtest="):
			_coach_test.call_deferred(a.trim_prefix("--coachtest="))
			return
		if a == "--drifttest":
			_drift_test.call_deferred()
			return
		if a == "--modeswitch":
			_mode_switch_test.call_deferred()
			return
		if a.begins_with("--sbmenu="):
			_sb_menu_test.call_deferred(a.trim_prefix("--sbmenu="))
			return
		if a.begins_with("--swarmtest="):
			_swarm_test.call_deferred(a.trim_prefix("--swarmtest="))
		if a.begins_with("--mptest="):
			_mp_test.call_deferred(a.trim_prefix("--mptest="))
			return
		if a.begins_with("--shotmap="):
			var mp := a.trim_prefix("--shotmap=").split(":")
			_map_shots.call_deferred(mp[0], mp[1], mp.size() > 2)
		if a.begins_with("--shotbando="):
			_bando_shots.call_deferred(a.trim_prefix("--shotbando="))
			return
		if a.begins_with("--shotui="):
			_ui_screenshot_test.call_deferred(a.trim_prefix("--shotui="))
			return
		if a.begins_with("--shot="):
			_screenshot_test.call_deferred(a.trim_prefix("--shot="))
			return
	if GameState.skip_mode_select or not args.is_empty():
		GameState.skip_mode_select = false
		var tgt := GameState.start_target
		GameState.start_target = 3
		if not args.is_empty():
			tgt = 3
		match tgt:
			-1:
				show_mode_select()
			1:
				show_survival()
			2:
				show_dojo()
			4:
				show_multiplayer()
			_:
				show_menu()
	elif GameState.intro_enabled:
		show_intro()
	else:
		show_mode_select()


## Test: startscherm tonen en na 3 s Starbreaker kiezen, precies zoals de speler.
func _mode_switch_test() -> void:
	show_mode_select()
	await get_tree().create_timer(3.0).timeout
	print("modeswitch: kies Starbreaker")
	(_current as ModeSelect).starbreaker.emit()


## Startscherm: Starbreaker, Survival of Freestyle naast elkaar, met bovenin Multiplayer.
func show_mode_select() -> void:
	GameState.crumb("startscherm")
	Sound.play_music_for("menu")
	var ms := ModeSelect.new()
	ms.trick_run.connect(show_menu)
	ms.dojo.connect(show_dojo)
	ms.survival.connect(show_survival)
	ms.open_multiplayer.connect(show_multiplayer)
	ms.starbreaker.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/starbreaker.tscn"))
	_swap(ms)


## Intro-film bij het opstarten; na afloop (of na een druk op een knop) het startscherm.
func show_intro() -> void:
	GameState.crumb("intro")
	var r := IntroReel.new()
	r.finished.connect(show_mode_select)
	_swap(r)


func _swap(node: Node) -> void:
	# Vangnet: een upgrade-keuze kan het spel gepauzeerd achterlaten
	get_tree().paused = false
	if _current != null:
		_current.queue_free()
	_current = node
	add_child(node)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_menu() -> void:
	GameState.crumb("hoofdmenu")
	Sound.play_music_for("menu")
	var m := MainMenu.new()
	m.level_selected.connect(start_level)
	m.open_garage.connect(show_garage)
	m.open_calibration.connect(show_calibration)
	m.open_school.connect(show_school)
	m.open_settings.connect(show_settings)
	m.open_bando.connect(func() -> void: start_level("bando"))
	m.open_free.connect(show_free)
	m.open_survival.connect(show_survival)
	m.open_scores.connect(show_scores)
	m.open_multiplayer.connect(show_multiplayer)
	m.just_fly.connect(just_fly)
	m.open_dojo.connect(show_dojo)
	m.open_starbreaker.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/starbreaker.tscn"))
	_swap(m)


func show_multiplayer() -> void:
	GameState.crumb("multiplayer")
	Sound.play_music_for("menu")
	var mps := MultiplayerScreen.new()
	mps.start_match.connect(start_mp)
	mps.back.connect(show_mode_select)
	_swap(mps)
	mps.add_child(ModeSelect.tabs(4, go_mode))


## De Dojo als eigen spelmodus: verder met de levels of los oefenen.
func show_dojo() -> void:
	GameState.crumb("dojo-scherm")
	Sound.play_music_for("dojo")
	var d := DojoScreen.new()
	d.play_level.connect(func(lv: int) -> void: start_dojo(lv))
	d.practice.connect(func(mode: String) -> void: start_dojo(1, mode))
	d.open_garage.connect(func() -> void: show_garage(show_dojo))
	d.back.connect(show_mode_select)
	d.go_tab.connect(go_mode)
	_swap(d)


## Tabbladen bovenin: naar een andere spelmodus (0 Starbreaker, 1 Survival, 2 Dojo, 3 Races, 4 Multiplayer).
func go_mode(i: int) -> void:
	if _current is MultiplayerScreen:
		Net.leave()
	match i:
		0:
			get_tree().change_scene_to_file("res://scenes/starbreaker.tscn")
		1:
			show_survival()
		2:
			show_dojo()
		3:
			show_menu()
		4:
			show_multiplayer()


## Just Fly: een willekeurige map uit de tiers die je hebt vrijgespeeld, met een drone uit je
## eigen onderdelen die bij die tier past. Lukt dat voor geen enkele map, dan een map die bij je
## huidige drone past.
func just_fly() -> void:
	var maps: Array = []
	for tier in range(1, GameState.unlocked_tier + 1):
		for l: Dictionary in LevelDefs.for_tier(tier):
			if not l.get("bonus", false):
				maps.append(l)
	if maps.is_empty():
		return
	maps.shuffle()
	for l: Dictionary in maps:
		var b := _fitting_build(int(l.get("tier", 1)))
		if b != null:
			GameState.crumb("just fly %s" % l.id)
			_fly_build = b
			start_level(String(l.id), false, true)
			return
	# Geen passende drone te bouwen: een map die bij je huidige drone past
	var bt := GameState.current_build().tier()
	for l: Dictionary in maps:
		if bt in TIER_FITS.get(int(l.get("tier", 1)), [int(l.get("tier", 1))]):
			start_level(String(l.id), false, true)
			return
	start_level(String(maps[0].id), false, true)


## Willekeurige vrijgespeelde race (niet dezelfde als net), met een passende drone.
func random_race(race: bool, not_id: String = "") -> void:
	var maps: Array = []
	for tier in range(1, GameState.unlocked_tier + 1):
		for l: Dictionary in LevelDefs.for_tier(tier):
			if not l.get("bonus", false) and String(l.id) != not_id and GameState.level_unlocked(l):
				maps.append(l)
	maps.shuffle()
	for l: Dictionary in maps:
		var b := _fitting_build(int(l.get("tier", 1)))
		if b != null:
			GameState.crumb("random race %s" % l.id)
			_fly_build = b
			start_level(String(l.id), race, true)
			return
	if not maps.is_empty():
		start_level(String(maps[0].id), race)


## Beste drone uit je eigen onderdelen voor een level-tier (of null als dat niet lukt).
## Je huidige build telt eerst: past die al, dan vlieg je gewoon met je eigen drone.
func _fitting_build(level_tier: int) -> DroneBuild:
	var fits: Array = TIER_FITS.get(level_tier, [level_tier])
	var cur := GameState.current_build()
	if cur.is_valid() and cur.tier() in fits:
		return cur
	for ft: int in fits:
		for fr: DronePart in PartsCatalog.for_slot("frame"):
			if fr.tier != ft or not GameState.owned.has(fr.id):
				continue
			var ids := {frame = fr.id}
			for slot: String in DronePart.SLOTS:
				if slot == "frame":
					continue
				var best: DronePart = null
				for p: DronePart in PartsCatalog.for_slot(slot):
					if not GameState.owned.has(p.id):
						continue
					if p.size_class != "" and fr.size_class != "" and p.size_class != fr.size_class:
						continue
					if best == null or absi(p.tier - ft) < absi(best.tier - ft) or (absi(p.tier - ft) == absi(best.tier - ft) and p.tier > best.tier):
						best = p
				if best != null:
					ids[slot] = best.id
			var b := DroneBuild.from_ids(ids)
			if b.is_valid():
				return b
	return null


## Multiplayer-potje starten. mp = {mode: "dogfight"|"race", map, host, scale}
func start_mp(mp: Dictionary) -> void:
	GameState.crumb("mp %s %s" % [mp.get("mode", ""), mp.get("map", "")])
	var build := GameState.current_build()
	if not build.is_valid():
		show_garage()
		return
	var id := String(mp.map)
	Sound.play_music_for(id)
	var def := LevelDefs.get_level(id).duplicate()
	def.scale = float(mp.get("scale", 1.0))
	def.race = String(mp.mode) == "race"
	def.mp = mp
	var session := FlightSession.new()
	session.setup(def, build)
	session.run_finished.connect(func(_r: Dictionary) -> void: show_multiplayer())
	session.quit_requested.connect(func() -> void:
		Net.leave()
		show_multiplayer())
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func show_free() -> void:
	var f := FreeFlyScreen.new()
	f.start_map.connect(func(id: String, race: bool) -> void: start_level(id, race))
	f.back.connect(show_menu)
	_swap(f)


## Survival als eigen spelmodus (Swarm en Star Fortress), los van vrij vliegen.
func show_survival() -> void:
	GameState.crumb("survival-menu")
	var f := FreeFlyScreen.new()
	f.survival_only = true
	f.start_map.connect(_start_survival_map)
	f.back.connect(show_mode_select)
	_swap(f)
	f.add_child(ModeSelect.tabs(1, go_mode))


func _start_survival_map(id: String, race: bool) -> void:
	if id != "defend_town":
		start_level(id, race)
		return
	# Do not create the town's new 3D viewport in the button callback while
	# the animated survival menu and its viewports are being destroyed.
	var loading := ColorRect.new()
	loading.color = Color("#101913")
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := Label.new()
	message.text = "LOADING..."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(message)
	_swap(loading)
	GameState.crumb("town: loading transition")
	await get_tree().process_frame
	await get_tree().process_frame
	if _current == loading:
		start_level(id, race)


func show_scores() -> void:
	var sb := ScoreBoard.new()
	sb.back.connect(show_menu)
	_swap(sb)


func show_school() -> void:
	var t := TrickSchool.new()
	t.start_lesson.connect(start_lesson)
	t.free_practice.connect(start_lesson.bind(""))
	t.back.connect(show_menu)
	_swap(t)


func show_settings(back_to: Callable = show_menu) -> void:
	var st := SettingsScreen.new()
	st.back.connect(back_to)
	_swap(st)


## Opties-knop rechtsboven (onder MUSIC): alleen in de menu's, niet tijdens een vlucht.
func option_allowed() -> bool:
	return _current != null and not (_current is FlightSession) and not (_current is IntroReel)


func open_option(kind: String) -> void:
	if not option_allowed():
		return
	var back := _back_for_current()
	match kind:
		"radio":
			show_calibration(back)
		"settings":
			show_settings(back)
		"day":
			# Schermen met een 3D-drone tonen meteen dag/nacht
			if _current is MainMenu:
				show_menu()


## Waar "terug" heen moet vanaf het huidige scherm.
func _back_for_current() -> Callable:
	if _current is CalibrationScreen or _current is SettingsScreen:
		return _last_back if _last_back.is_valid() else Callable(self, "show_mode_select")
	if _current is ModeSelect:
		_last_back = show_mode_select
	elif _current is DojoScreen:
		_last_back = show_dojo
	elif _current is MultiplayerScreen:
		_last_back = show_multiplayer
	elif _current is MainMenu:
		_last_back = show_menu
	elif _current is FreeFlyScreen:
		_last_back = show_survival if (_current as FreeFlyScreen).survival_only else show_free
	else:
		_last_back = show_mode_select
	return _last_back


var _last_back: Callable


## Trick School: oefenen in de arena. Leeg id = vrij vliegen.
func start_lesson(lesson_id: String) -> void:
	var build := GameState.current_build()
	if not build.is_valid():
		show_garage()
		return
	var session := FlightSession.new()
	session.setup(TrickLessons.arena_def(build), build, TrickLessons.get_lesson(lesson_id) if lesson_id != "" else {})
	session.quit_requested.connect(show_school)
	session.next_lesson_requested.connect(func(id: String) -> void: start_lesson.call_deferred(id))
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Garage. Met `on_back` ga je daarna ergens anders heen (bijv. meteen terug de lucht in).
func show_garage(on_back: Callable = Callable()) -> void:
	GameState.crumb("garage")
	Sound.play_music_for("menu")
	var g := Garage.new()
	g.back.connect(on_back if on_back.is_valid() else show_menu)
	_swap(g)


func show_calibration(back_to: Callable = show_menu) -> void:
	var c := CalibrationScreen.new()
	c.back.connect(back_to)
	_swap(c)


var _fly_build: DroneBuild
var _last_build: DroneBuild


func start_level(level_id: String, race: bool = false, force: bool = false) -> void:
	GameState.crumb("level " + level_id + " start")
	Sound.play_music_for(level_id)
	var build := GameState.current_build()
	# Just Fly: eenmalig een passende drone uit je onderdelen
	if _fly_build != null:
		build = _fly_build
		_fly_build = null
	if not build.is_valid():
		show_garage()
		return
	if not force and _tier_warning(level_id, race, build):
		return
	_last_level = level_id
	_last_build = build
	var def := LevelDefs.get_level(level_id).duplicate()
	if def.get("scale_by_build", false):
		def.scale = TrickLessons.TIER_SCALE.get(build.tier(), 1.0)
	def.race = race
	_last_race = race
	var session := FlightSession.new()
	session.setup(def, build)
	session.run_finished.connect(show_results)
	session.quit_requested.connect(show_survival if def.get("survival", false) else show_free if def.get("free", false) else show_menu)
	# Garage vanuit het pauzemenu: na het kiezen meteen verder vliegen op dezelfde map
	session.garage_requested.connect(func() -> void:
		show_garage(func() -> void: start_level(level_id, race, true)))
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Welke drone-klassen (frame-tier) passen bij een level-tier. De jungle is voor whoops en toothpicks.
const TIER_FITS := {1: [1], 2: [2], 3: [3], 4: [4], 5: [2, 3], 6: [1]}


## De Dojo: groot vierkant trainingsveld met 100 levels bewegingstraining (zie DojoTraining).
static func dojo_def(lv: int, practice: String = "") -> Dictionary:
	return {id = "dojo", name = "Dojo", icon = "🥋", color = Color("ff5a3d"), tier = 1, seed = 51, segments = 0,
		scale = 1.0, indoor = false, theme = "park", goal = 999999, par = 0.0, map = "dojo", open = true,
		fog_density = 0.003, moon = 0.6, bonus = true, free = true, link_range = 100000.0,
		dojo = true, dojo_level = lv, dojo_practice = practice}


func start_dojo(lv: int, practice: String = "") -> void:
	GameState.crumb("dojo %d %s" % [lv, practice])
	Sound.play_music_for("dojo")
	var build := GameState.current_build()
	if not build.is_valid():
		show_garage()
		return
	var def := dojo_def(lv, practice)
	def.scale = TrickLessons.TIER_SCALE.get(build.tier(), 1.0)
	var session := FlightSession.new()
	session.setup(def, build)
	# Dojo owns its progress; it is not a registered trick-run level.
	session.run_finished.connect(func(_result: Dictionary) -> void: show_dojo())
	session.quit_requested.connect(show_dojo)
	session.garage_requested.connect(func() -> void:
		# Capture state before the session is freed by the garage screen.
		var resume_lv := session.dojo.lv if session.dojo != null and practice == "" else lv
		if session.dojo != null:
			session.dojo.save_practice_record()
		show_garage(func() -> void: start_dojo(resume_lv, practice)))
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Exam victory must not be undone by the flight controls between lessons.
func _dojo_level_select_test() -> void:
	if ProjectSettings.get_setting("application/config/name") != "FPV Trick Run Dojo Regression":
		push_error("Run --dojo-level-select-test only on the isolated Dojo regression project.")
		get_tree().quit(2)
		return
	GameState.lore_voice = false
	GameState.dojo_cleared = 29
	var failures: Array[String] = []
	start_dojo(30)
	var sess := _current as FlightSession
	var tr := sess.dojo
	tr.set_physics_process(false)
	tr._begin()
	tr._win()
	tr._physics_process(tr.wait_t + 0.1)
	if tr.lv != 31 or GameState.dojo_cleared != 30 or tr.started:
		failures.append("exam 30 did not unlock and load level 31")
	var lesson_root := tr._root
	# Celebrate outside the red mark with full stick rolls, keyboard roll arrows,
	# UI navigation actions, a crash and a brief disarm.
	tr.drone.global_position = Vector3(15, 4, 10) * tr.s
	if tr.in_mark():
		failures.append("test drone must be outside the start circle")
	for armed: bool in [true, false, true]:
		tr.drone.armed = armed
		for dir in [-1, 0, 1, 0, -1]:
			tr.drone.sticks.roll = float(dir)
			var action := "ui_left" if dir < 0 else "ui_right"
			if dir != 0:
				Input.action_press(action)
			tr._physics_process(0.016)
			Input.action_release(action)
			if not armed:
				tr.drone.crashed.emit(15.0)
			if tr.lv != 31 or tr.started or tr.over or tr._root != lesson_root:
				failures.append("flight/roll or crash changed the waiting lesson")
	if GameState.dojo_cleared != 30:
		failures.append("celebration modified saved progress")
	# The only manual selector lives behind pause and requires confirmation.
	sess._open_pause()
	var pause := sess._pause
	if pause.dojo_level != 31 or pause.dojo_max_level != 31:
		failures.append("pause picker did not expose all unlocked lessons")
	pause._open_dojo_picker()
	if not is_instance_valid(pause._dojo_options) or pause._dojo_options.item_count != 31:
		failures.append("Dojo level options missing")
	else:
		pause._dojo_options.select(26)
		if tr.lv != 31 or not get_tree().paused:
			failures.append("highlighting a level changed the active lesson before confirmation")
		pause._close_dojo_picker()
		if tr.lv != 31:
			failures.append("cancelling picker changed the lesson")
		pause._open_dojo_picker()
		pause._dojo_options.select(26)
		pause._confirm_dojo_level()
		if tr.lv != 27 or tr.started or tr.over or get_tree().paused:
			failures.append("confirming level 27 did not switch and resume")
	if GameState.dojo_cleared != 30 or tr.unlocked() != 31:
		failures.append("intentional replay lowered saved progress")
	if tr.select_level(32) or tr.lv != 27:
		failures.append("locked level was accessible")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if tr.drone.global_position.distance_to(sess.level.spawn_transform.origin) > 0.35 * tr.s:
		failures.append("explicit level change did not reset to launch pad")
	# Selecting the next unlocked lesson is possible straight from the menu.
	if not tr.select_level(31) or tr.lv != 31:
		failures.append("could not return to unlocked level 31")
	sess._quit_session()
	await get_tree().process_frame
	if not (_current is MainMenu) or GameState.dojo_cleared != 30:
		failures.append("return to menu lost exam progress")
	start_dojo(1, "gates")
	sess = _current as FlightSession
	sess._open_pause()
	if sess._pause.dojo_max_level != 0 or sess.dojo.select_level(2):
		failures.append("campaign selector leaked into Endless Gates")
	sess._pause._leave(sess._pause.quit)
	await get_tree().process_frame
	print("DOJO LEVEL SELECT TEST PASS" if failures.is_empty() else "DOJO LEVEL SELECT TEST FAIL: %s" % str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)


## Exiting a scored Dojo session must never enter the normal level-results flow.
func _dojo_exit_test() -> void:
	# This test changes progress and saves records. Never run on a player's save.
	if ProjectSettings.get_setting("application/config/name") != "FPV Trick Run Dojo Regression":
		push_error("Run --dojo-exit-test only on an isolated project copy named FPV Trick Run Dojo Regression.")
		get_tree().quit(2)
		return
	GameState.lore_voice = false
	GameState.dojo_cleared = 7
	GameState.dojo_best = {}
	var saved_credits := GameState.credits
	var failures: Array[String] = []
	for item: Array in [[8, ""], [1, "dodge"], [3, "gates"], [3, "laser"]]:
		for score in [0, 25]:
			start_dojo(int(item[0]), String(item[1]))
			var session := _current as FlightSession
			await get_tree().process_frame
			session.combo.score = score
			if score > 0:
				session.dojo._begin()
				session.dojo.run_t = 12.5
			session._open_pause()
			session._pause._leave(session._pause.quit)
			await get_tree().process_frame
			if not (_current is DojoScreen):
				# Wait for the old generic finish path to expose the regression.
				await get_tree().create_timer(1.7).timeout
				failures.append("%s score=%d: did not return directly to menu" % [item, score])
			if is_instance_valid(session):
				failures.append("%s score=%d: session not freed" % [item, score])
			if get_tree().paused:
				failures.append("%s score=%d: tree stayed paused" % [item, score])
			print("Dojo exit %s score=%d: %s" % [item, score, _current is DojoScreen])
	# Garage's callback must not read the original (already freed) FlightSession.
	start_dojo(8)
	var before_garage := _current as FlightSession
	before_garage.dojo._load_level(9)
	before_garage._open_pause()
	before_garage._pause._leave(before_garage._pause.edit_drone)
	await get_tree().process_frame
	if not (_current is Garage) or is_instance_valid(before_garage):
		failures.append("Did not leave Dojo for garage")
	else:
		(_current as Garage).back.emit()
		await get_tree().process_frame
		if not (_current is FlightSession) or (_current as FlightSession).dojo.lv != 9:
			failures.append("Garage return did not preserve current Dojo level")
		else:
			(_current as FlightSession)._quit_session()
			await get_tree().process_frame
	var guard := GameState.record_result("dojo", 100, true)
	if guard.get("credits", -1) != 0:
		failures.append("Unregistered training result was not ignored")
	if GameState.dojo_cleared != 7 or GameState.credits != saved_credits:
		failures.append("Regular level progress or credits changed")
	if float(GameState.dojo_best.get("dodge", 0.0)) < 12.5 or float(GameState.dojo_best.get("gates", 0.0)) < 2.0 or float(GameState.dojo_best.get("laser", 0.0)) < 2.0:
		failures.append("Practice records not preserved on exit")
	print("DOJO EXIT TEST PASS" if failures.is_empty() else "DOJO EXIT TEST FAIL: %s" % str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)


## Scripted gate sweeps with real scene transforms. Run on an isolated save only.
func _dojo_race_pass(tr: DojoTraining, index: int, reverse := false, offset := 0.0) -> void:
	var xf := (tr.gates[index].node as Node3D).global_transform
	var z := -1.0 if reverse else 1.0
	tr._prev_p = xf * Vector3(offset * tr.s, 0, z * tr.s)
	tr.drone.global_position = xf * Vector3(offset * tr.s, 0, -z * tr.s)
	tr._gates_tick()


func _dojo_race_test() -> void:
	if ProjectSettings.get_setting("application/config/name") != "FPV Trick Run Dojo Regression":
		push_error("Run --dojo-race-test only on the isolated Dojo regression project.")
		get_tree().quit(2)
		return
	GameState.lore_voice = false
	GameState.dojo_best = {}
	start_dojo(1, "gates")
	var sess := _current as FlightSession
	var tr := sess.dojo
	tr.set_physics_process(false)
	var failures: Array[String] = []
	var count := tr.gates.size()
	var support_count := tr.race_supports.size()
	if count != DojoTraining.RACE_COUNT or tr.race_length < 90.0 or tr.race_length > 260.0:
		failures.append("circuit geometry/count incorrect")
	var linked_n := 0
	for g: Dictionary in tr.gates:
		linked_n += 1 if g.race_linked else 0
	if linked_n < 1:
		failures.append("opening has no linked gates")
	var transforms: Array[Transform3D] = []
	var root := tr._root
	var left := 0
	var right := 0
	var tilted := 0
	for i in count:
		var g: Dictionary = tr.gates[i]
		var xf := (g.node as Node3D).global_transform
		transforms.append(xf)
		var prev := (tr.gates[(i + count - 1) % count].node as Node3D).global_position
		var p := xf.origin
		var next := (tr.gates[(i + 1) % count].node as Node3D).global_position
		var in_dir := (p - prev).normalized()
		var out_dir := (next - p).normalized()
		var turn := in_dir.cross(out_dir).y
		left += 1 if turn > 0.05 else 0
		right += 1 if turn < -0.05 else 0
		tilted += 1 if absf(xf.basis.z.y) > 0.05 else 0
		var linked: bool = g.race_linked
		var next_linked: bool = tr.gates[(i + 1) % count].race_linked
		if p.distance_to(prev) < (1.9 if linked else 4.4) * tr.s:
			failures.append("too short gate transition %d" % i)
		if not linked and -xf.basis.z.dot(in_dir) < 0.3:
			failures.append("gate faces away from the designed line %d" % i)
		if linked:
			# Gekoppeld: deelt precies één balk met de vorige gate
			var other: Dictionary = tr.gates[(i + count - 1) % count]
			var hinge_ok := false
			for a: Dictionary in g.pieces:
				for b: Dictionary in other.pieces:
					if (xf * (a.c as Vector3)).distance_to((other.node as Node3D).global_transform * (b.c as Vector3)) < 0.02 * tr.s:
						hinge_ok = true
			if not hinge_ok:
				failures.append("linked gate %d does not share an edge" % i)
		if absf(p.x) > 19.0 * tr.s or absf(p.z) > 19.0 * tr.s or p.y > 20.0 * tr.s:
			failures.append("gate too close to the arena boundary")
		if not String(g.trick).is_empty() or not (g.node as Node3D).visible:
			failures.append("race gates require tricks or are hidden")
		if linked:
			continue
		for support in tr.race_supports:
			if tr._race_segment_box(prev, p, support.c, support.h):
				failures.append("racing line crosses a physical gate support on leg %d" % i)
		for other: Dictionary in tr.gates:
			var inv := (other.node as Node3D).global_transform.affine_inverse()
			for bar: Dictionary in other.pieces:
				if tr._race_segment_box(inv * prev, inv * p, bar.c, bar.h):
					failures.append("racing line crosses a gate frame on leg %d" % i)
					break
	if left < 2 or right < 2:
		failures.append("course missing varied turns")
	var original_limit := tr.time_limit
	tr._begin()
	tr.run_t = tr.time_limit + 5.0
	tr._physics_process(0.01)
	if tr.over or not tr.race_waiting_line:
		failures.append("lap timer starts before timing gate")
	_dojo_race_pass(tr, count - 1, true)
	if not tr.race_waiting_line:
		failures.append("backwards start crossing counted")
	_dojo_race_pass(tr, count - 1)
	if tr.race_waiting_line or tr.run_t != 0.0 or tr.gate_i != 0:
		failures.append("start/finish did not start timed lap")
	_dojo_race_pass(tr, 1)
	if tr.gate_i != 0:
		failures.append("skipped a numbered gate")
	_dojo_race_pass(tr, 0, true)
	if tr.gate_i != 0:
		failures.append("backwards crossing counted")
	_dojo_race_pass(tr, 0, false, DojoTraining.RACE_GATE_SIZE * 0.5 - 0.03)
	if tr.gate_i != 0 or tr.run_t - float(tr.gates[0].touch_t) > 0.01:
		failures.append("clipped frame counted or missed swept collision")
	tr.run_t += 0.7
	var finish := tr.gates.back().node as Node3D
	var finish_xf := finish.global_transform
	var lap_count := 30
	var unique_routes := {}
	var original_children := root.get_child_count()
	for lap in lap_count:
		var n := tr.gates.size()
		# Alle gates van deze ronde halen: ze verdwijnen, er komt niets bij tot de finish
		for i in n - 1:
			var passed := tr.gates.front().node as Node3D
			var decor := tr.gates.front().race_decor as Node3D
			tr.run_t += 1.2
			_dojo_race_pass(tr, 0)
			if passed.is_inside_tree() or decor.is_inside_tree() or tr.gates.size() != n - 1 - i:
				failures.append("pass did not remove exactly one gate")
			if tr.gates.front().has("race_shared_bar") and not (tr.gates.front().pieces[int(tr.gates.front().race_shared_bar)].mi as MeshInstance3D).visible:
				failures.append("remaining linked gate lost its shared frame edge")
			if not finish.global_transform.is_equal_approx(finish_xf):
				failures.append("timing gate moved")
		if tr.gates.size() != 1 or tr.gates.front().node != finish:
			failures.append("finish is not active after last gate")
		tr.run_t += 1.2
		_dojo_race_pass(tr, 0)
		if tr.lv != lap + 2 or tr.gate_i != 0 or tr.over or tr.run_t != 0.0 or tr._root != root:
			failures.append("lap did not advance seamlessly: %d" % lap)
		if tr.gates.size() != DojoTraining.RACE_COUNT or tr.gates.back().node != finish:
			failures.append("new lap not built completely in front of the finish")
		if not tr._plan_clear(tr.race_next_plan, true):
			failures.append("generated course has unsafe turns or intersecting legs, lap %d" % lap)
		# Eerste gate recht voor de finish
		var to_first := (tr.gates.front().node as Node3D).global_position - finish.global_position
		var fwd := -finish.global_basis.z
		if Vector2(to_first.x, to_first.z).normalized().dot(Vector2(fwd.x, fwd.z).normalized()) < 0.97:
			failures.append("first gate not straight ahead of the finish, lap %d" % lap)
		var sig := []
		for e: Dictionary in tr.race_next_plan:
			sig.append((e.p as Vector3).round())
		unique_routes[str(sig)] = true
		if root.get_child_count() != original_children:
			failures.append("retired gate visuals accumulated")
		await get_tree().process_frame
	if unique_routes.size() < 10:
		failures.append("routes repeat too frequently")
	if tr.time_limit >= original_limit or tr._gate_total != lap_count * count or tr.race_last_lap <= 0.0:
		failures.append("lap progression/timing/total incorrect")
	# A fast diagonal sweep through both halves of an L (corner or dive) must count each once.
	var sweeps := 0
	for advance in count * 6:
		if sweeps >= 2:
			break
		if tr.gates.size() < 2 or not (tr.gates[1].race_kind in ["corner", "dive"]) or int(tr.gates.front().race_number) == 1:
			tr.run_t += 0.3
			_dojo_race_pass(tr, 0)
			continue
		sweeps += 1
		var total := tr._gate_total
		var retired := tr.gates.front().node as Node3D
		var second := tr.gates[1].node as Node3D
		var start := retired.global_position
		var end := second.global_position
		var dir := (end - start).normalized()
		tr._prev_p = start - dir * tr.s * 0.5
		tr.drone.global_position = end + dir * tr.s * 0.5
		tr._gates_tick()
		if tr._gate_total != total + 2 or retired.is_inside_tree() or second.is_inside_tree():
			failures.append("high-speed linked crossing did not count both gates in order")
	# The previous record exit path still counts completed laps, then quick retry resets
	# to the original start, without using the final gate as a random generation seed.
	tr.run_t = tr.time_limit + 0.01
	tr._physics_process(0.01)
	if not tr.over or tr.wait_t > 0.81 or tr.best() < float(lap_count):
		failures.append("timeout did not save laps and queue quick retry")
	tr._physics_process(0.85)
	if tr.lv != 1 or tr.over or tr.started or not tr.race_waiting_line:
		failures.append("retry did not reset to timing line")
	for i in count:
		if not (tr.gates[i].node as Node3D).global_transform.is_equal_approx(transforms[i]):
			failures.append("retry rebuilt a different route")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if tr.drone.global_position.distance_to(sess.level.spawn_transform.origin) > 0.25 * tr.s:
		failures.append("retry did not return to start platform")
	print("DOJO RACE: %.1f-unit opening line, %d gates, %d left / %d right corners, %d tilted, first limit %.0fs; %d unique new racing lines, fallbacks %d tries %d" % [tr.race_length, count, left, right, tilted, original_limit, unique_routes.size(), tr.race_fallbacks, tr.race_tries])
	start_dojo(2)
	var campaign := (_current as FlightSession).dojo
	if campaign.practice != "" or campaign.gates.size() == count or campaign.race_supports.size() != 0:
		failures.append("campaign Trick Gates changed")
	await get_tree().process_frame
	print("DOJO RACE TEST PASS" if failures.is_empty() else "DOJO RACE TEST FAIL: %s" % str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)


## Dojo-test: per level een paar seconden "spelen" (zonder falen) en een screenshot.
func _dojo_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for item: Array in [[1, ""], [2, ""], [35, ""], [70, ""], [1, "dodge"], [5, "laser"], [1, "gates"]]:
		var lv := int(item[0])
		var session := FlightSession.new()
		var def := dojo_def(lv, String(item[1]))
		session.setup(def, GameState.current_build())
		_swap(session)
		await get_tree().physics_frame
		var tr := session.dojo
		tr.god = true
		if lv == 1:
			for k in 30:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/dojo_%03d_wait.png" % [dir, lv])
		tr._begin()
		var t := 0.0
		var dur := (25.0 if tr.practice == "dodge" else 12.0) if tr.kind == "dodge" else 3.0
		while t < dur:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/dojo_%03d_%s%s.png" % [dir, lv, tr.kind, tr.practice])
		if tr.kind == "gates" or (lv <= 3 and tr.practice == ""):
			# Ook een blik van boven op het veld
			session.drone.reset_to(Transform3D(Basis.from_euler(Vector3(deg_to_rad(-42), 0, 0)), Vector3(0, 17, DojoMap.HALF + 3.0) * session.level.s))
			await get_tree().physics_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/dojo_%03d_high.png" % [dir, lv])
		print("dojo %s lv %d %s: gates %d beams %d projs %d launchers %d limit %.0f" % [tr.practice, lv, tr.kind, tr.gates.size(), tr.beams.size(), tr.projs.size(), tr.launchers.size(), tr.time_limit])
	get_tree().quit()


## Waarschuwing als je drone te snel of te traag is voor de tier van dit level, met advies.
## Geeft true als er een venster geopend is (dan start het level pas na "Fly anyway").
func _tier_warning(level_id: String, race: bool, build: DroneBuild) -> bool:
	if not OS.get_cmdline_user_args().is_empty():
		return false  # automatische tests: nooit vragen
	var def := LevelDefs.get_level(level_id)
	if def.is_empty() or def.get("free", false) or def.get("scale_by_build", false) or def.has("sb"):
		return false
	var lt := int(def.get("tier", 1))
	var fits: Array = TIER_FITS.get(lt, [lt])
	var bt := build.tier()
	if bt in fits:
		return false
	var too_fast := bt > int(fits.max())
	var want := " or ".join(fits.map(func(t: int) -> String: return LevelDefs.TIER_NAMES.get(t, "tier %d" % t)))
	var msg := ""
	if too_fast:
		msg = "Your %s is too FAST and too big for %s (tier %d).\nThe gaps are tight: you will crash a lot and miss the tricks." % [
			LevelDefs.TIER_NAMES.get(bt, "drone"), def.name, lt]
	else:
		msg = "Your %s is too SLOW and too small for %s (tier %d).\nThe track is huge for it: it will feel like crawling and you won't make the par time." % [
			LevelDefs.TIER_NAMES.get(bt, "drone"), def.name, lt]
	msg += "\n\nAdvice: build a %s in the garage." % want
	var dlg := ConfirmationDialog.new()
	dlg.title = "Drone doesn't fit this tier"
	dlg.dialog_text = msg
	dlg.ok_button_text = "Fly anyway"
	dlg.cancel_button_text = "Garage"
	dlg.theme = UI.theme()
	dlg.confirmed.connect(func() -> void:
		dlg.queue_free()
		start_level(level_id, race, true))
	dlg.canceled.connect(func() -> void:
		dlg.queue_free()
		show_garage())
	add_child(dlg)
	dlg.popup_centered(Vector2i(620, 0))
	Sound.play("click", 0.7)
	return true


func show_results(result: Dictionary) -> void:
	var reward := GameState.record_result(result.level_id, result.score, result.finished,
		{"time": result.get("time", 0.0), "crashes": result.get("crashes", 0)})
	var r := ResultsScreen.new()
	r.setup(result, reward)
	r.retry.connect(func() -> void:
		_fly_build = _last_build
		start_level(_last_level, _last_race, true))
	r.back_to_menu.connect(show_survival if LevelDefs.get_level(_last_level).get("survival", false) else show_menu)
	r.open_garage.connect(show_garage)
	# Volgende level: met de gewone drone-check (past je drone niet bij de nieuwe tier, dan zie je de waarschuwing)
	r.play_next.connect(func(id: String) -> void:
		# Met een drone die past (uit je eigen onderdelen); lukt dat niet, dan de gewone check
		_fly_build = _fitting_build(int(LevelDefs.get_level(id).get("tier", 1)))
		start_level(id, _last_race, _fly_build != null))
	r.play_random.connect(func() -> void: random_race(_last_race, _last_level))
	_swap(r)


## Automatische testvlucht: armen, opstijgen, een back flip en een roll.
func _smoke_test() -> void:
	var build := GameState.current_build()
	print("Build: %.1f g, TWR %.2f, vliegtijd %.0f s, geldig: %s" % [
		build.mass_kg() * 1000.0, build.twr(), build.est_flight_time_s(), build.validate()])
	start_level(LevelDefs.LEVELS[0].id)
	var session := _current as FlightSession
	var tree := get_tree()
	var phases := [
		[0.3, {"throttle": 0.0}],
		[0.8, {"throttle": 0.62}],
		[0.3, {"throttle": 0.48}],
		[0.6, {"throttle": 0.05, "pitch": -1.0}],
		[0.35, {"throttle": 0.75}],
		[0.6, {"throttle": 0.05, "roll": 1.0}],
		[0.35, {"throttle": 0.75}],
		[3.0, {"throttle": 0.45}],
	]
	for ph in phases:
		Calibration.override_sticks = ph[1]
		await tree.create_timer(ph[0]).timeout
		var d := session.drone
		print("sticks=%s pos=%s speed=%.1f m/s armed=%s score=%d combo=%s" % [
			ph[1], d.global_position.snapped(Vector3.ONE * 0.01), d.speed(), d.armed,
			session.combo.score, session.combo.entries])
	# --pausetest: pauzescherm openen en een screenshot maken
	if "--pausetest" in OS.get_cmdline_user_args():
		session._open_pause()
		for k in 20:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/172044280143/scratchpad/pause.png")
		session._pause._close()
		session.apply_live_settings()
		print("pauzetest ok")
	# --battest: accu bijna leeg zetten en kijken of LOW → LAND NOW → leeg volgt
	if "--battest" in OS.get_cmdline_user_args():
		print("race-accu: actief %s, budget %.0f s, over %.1f s" % [session.race_battery, session.batt_budget, session.batt_left])
		session.batt_left = 2.5
		var shots := 0
		for k in 80:
			await tree.create_timer(0.25).timeout
			if k % 8 == 0:
				print("  t+%.1f  accu %.1f s  alert %d  land_t %.1f  dood %s  klaar %s" % [k * 0.25, session.batt_left, session.hud.batt_alert, session.land_t, session.batt_dead, session.done])
			if (session.hud.batt_alert == 1 and shots == 0) or (session.hud.batt_alert == 2 and shots == 1):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/172044280143/scratchpad/bat_%d.png" % shots)
				shots += 1
			if session.done:
				break
		print("battest: dood %s, score %d" % [session.batt_dead, session.combo.score])
	session.combo.land()
	print("Eindscore: %d, crashes: %d" % [session.combo.score, session.crashes])
	Calibration.override_sticks = {}
	tree.quit()


## Test voor de samengestelde tricks in de arena (voor ontwikkeling).
func _trick_test() -> void:
	start_lesson("split_s")
	var session := _current as FlightSession
	var tree := get_tree()
	var seen: Array[String] = []
	session.combo.trick_performed.connect(func(n: String, _p: int) -> void: seen.append(n))
	await tree.create_timer(0.3).timeout
	var tests := {
		"Juicy Flick": [[0.6, {"throttle": 0.7}], [0.25, {"throttle": 0.3, "roll": 1.0}], [0.25, {"throttle": 0.3, "roll": -1.0}], [0.5, {"throttle": 0.5}]],
		"Split-S": [[0.8, {"throttle": 0.75}], [0.4, {"throttle": 0.6, "pitch": 0.6}], [0.25, {"throttle": 0.3, "roll": 1.0}], [0.08, {"throttle": 0.2}], [0.3, {"throttle": 0.1, "pitch": -1.0}], [0.6, {"throttle": 0.7}]],
		"Rubik's Cube": [[0.8, {"throttle": 0.7}], [0.12, {"throttle": 0.4, "roll": 1.0}], [0.1, {"throttle": 0.4}], [0.12, {"throttle": 0.4, "pitch": 1.0}], [0.1, {"throttle": 0.4}], [0.12, {"throttle": 0.4, "yaw": 1.0}], [0.5, {"throttle": 0.5}]],
		"Trippy Spin": [[1.0, {"throttle": 0.8}], [0.25, {"throttle": 0.2, "roll": 1.0}], [0.6, {"throttle": 0.0, "yaw": 1.0}], [0.25, {"throttle": 0.2, "roll": 1.0}], [0.6, {"throttle": 0.8}]],
		"Matty Flip": [[0.6, {"throttle": 0.8}], [0.08, {"throttle": 0.8, "pitch": 0.6}], [0.7, {"throttle": 0.8}], [0.24, {"throttle": 0.0, "pitch": -1.0}], [0.6, {"throttle": 1.0}], [0.3, {"throttle": 0.4}]],
		"Dive": [[1.2, {"throttle": 1.0}], [0.9, {"throttle": 0.3}], [0.11, {"throttle": 0.0, "pitch": 1.0}], [0.9, {"throttle": 0.0}], [0.1, {"throttle": 0.6, "pitch": -1.0}], [0.6, {"throttle": 1.0}]],
	}
	for trick: String in tests:
		session.drone.reset_to(session.level.spawn_transform)
		session.tricks.reset()
		Calibration.override_sticks = {"throttle": 0.0}
		await tree.create_timer(0.3).timeout
		seen.clear()
		for ph in tests[trick]:
			Calibration.override_sticks = ph[1]
			await tree.create_timer(ph[0]).timeout
			if OS.is_debug_build() and "--trickdebug" in OS.get_cmdline_user_args():
				var d := session.drone
				print("   %s pos=%s v=%s fwd=%s" % [ph[1], d.global_position.snapped(Vector3.ONE * 0.01),
					d.linear_velocity.snapped(Vector3.ONE * 0.01), (-d.global_basis.z).snapped(Vector3.ONE * 0.01)])
		print("%-14s -> %s %s" % [trick, "OK " if trick in seen else "MIS", seen])
	print("lessen: %d, arena-nodes: %d" % [session.lesson_reps, session.level.get_child_count()])
	Calibration.override_sticks = {}
	tree.quit()


## Drift-test: dezelfde drone met de sticks in het midden (alleen gas) in de arena en in de zwerm.
## Rolt hij vanzelf weg, dan zie je de rolhoek oplopen.
func _drift_test() -> void:
	var tree := get_tree()
	for which in ["arena", "swarm", "station"]:
		if which == "arena":
			start_lesson("")
		else:
			start_level(which)
		var session := _current as FlightSession
		var d := session.drone
		Calibration.override_sticks = {"throttle": 0.0}
		await tree.create_timer(1.0).timeout
		Calibration.override_sticks = {"throttle": 0.75}
		await tree.create_timer(0.6).timeout
		var line := ""
		for k in 12:
			# eerst zweven, dan vooruit (neus omlaag), dan weer sticks los
			Calibration.override_sticks = {"throttle": 0.5, "pitch": 0.25 if k >= 4 and k < 8 else 0.0}
			await tree.create_timer(0.5).timeout
			var lw := d.global_basis.inverse() * d.angular_velocity
			var up := d.global_basis.y
			var ref := d.ref_up
			var roll := rad_to_deg(asin(clampf(d.global_basis.x.dot(ref), -1.0, 1.0)))
			line += " %+.0f°(%+.2f)" % [roll, lw.z]
		print("drift %-6s armed=%s %s  sticks=%s" % [which, d.armed, line, d.sticks])
		if which == "swarm":
			session._toggle_diag()
			await tree.create_timer(0.3).timeout
			print("diag: ", session._diag.text.replace("\n", " | "))
	Calibration.override_sticks = {}
	tree.quit()


## Coach-test: doet alsof je een paar keer de les-trick landt, en kijkt of de uitdagingen lopen.
func _coach_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	GameState.coach_done.clear()
	start_lesson("juicy_flick")
	var session := _current as FlightSession
	var c := session.coach
	session.drone.freeze = true
	session.drone.armed = true
	var cr0 := GameState.credits
	await tree.create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/coach_intro.png")
	for k in 3:
		session.combo.add_trick("Juicy Flick", 100)
		await tree.create_timer(1.0).timeout
	print("coach: reps %d, uitdaging '%s', wacht %.1f" % [c._reps, c._chal.get("id", ""), c._chal_wait])
	await tree.create_timer(4.5).timeout
	print("coach: uitdaging nu '%s'" % c._chal.get("id", ""))
	await tree.create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/coach_challenge.png")
	# Gate-lijn-uitdaging: doe alsof het pad perfect is gevlogen
	if c._chal.get("id", "") == "line":
		c._on_path_done(10, 10, 10)
	await tree.create_timer(6.0).timeout
	print("coach: na lijn -> '%s'" % c._chal.get("id", ""))
	session.combo.add_trick("Juicy Flick", 100)
	await tree.create_timer(1.0).timeout
	session.combo.add_trick("Juicy Flick", 100)
	await tree.create_timer(6.0).timeout
	print("coach: na b2b -> '%s'" % c._chal.get("id", ""))
	for k in 3:
		session.combo.add_trick("Juicy Flick", 100)
		await tree.create_timer(0.5).timeout
	await tree.create_timer(6.0).timeout
	print("coach: na combo3 -> '%s'" % c._chal.get("id", ""))
	for k in 3:
		session.combo.add_trick("Juicy Flick", 100)
		await tree.create_timer(0.5).timeout
	await tree.create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(dir + "/coach_done.png")
	print("coach: klaar, uitdagingen over %d, beloond %s, credits +%d" % [c._chals.size(), GameState.coach_done.keys(), GameState.credits - cr0])
	tree.quit()


## Trick School gate-paden: per les het pad perfect "uitvliegen" (drone precies door elke gate, in de
## houding van de spookdrone), tellen of alles klopt en screenshots maken (overzicht + vanuit de drone).
## --pathid=split_s,roll  voor alleen die lessen.
func _path_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var ids: Array = TrickPath.PATHS.keys()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pathid="):
			ids = Array(arg.trim_prefix("--pathid=").split(","))
	for id: String in ids:
		start_lesson(id)
		var session := _current as FlightSession
		var tp := session.trick_path
		var sc := session.level.s
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for g in tp.gates:
			var o: Vector3 = (g.xf as Transform3D).origin / sc
			lo = lo.min(o)
			hi = hi.max(o)
		session.drone.freeze = true
		var res := {hit = 0, ok = 0, miss = 0, done = ""}
		tp.gate_hit.connect(func(_i: int, ok: bool) -> void:
			res.hit += 1
			if ok:
				res.ok += 1)
		tp.gate_missed.connect(func(_i: int) -> void: res.miss += 1)
		tp.path_done.connect(func(h: int, m: int, t: int) -> void: res.done = "%d/%d (%d)" % [h, t, m])
		await tree.create_timer(0.6).timeout
		# Overzicht: camera schuin van opzij
		var mid := (lo + hi) * 0.5 * sc
		var cam := Camera3D.new()
		session.world.add_child(cam)
		cam.fov = 60.0
		cam.global_position = mid + Vector3(16, 5, 6) * sc
		cam.look_at(mid)
		cam.current = true
		await tree.create_timer(0.4).timeout
		get_viewport().get_texture().get_image().save_png("%s/path_%s.png" % [dir, id])
		cam.current = false
		session.drone.camera.current = true
		# Perfect uitvliegen: van achter gate 0 door alle gates heen
		var first: Transform3D = tp.gates[0].xf
		var pts: Array[Transform3D] = [Transform3D(tp.gates[0].att, first.origin + first.basis.z * 2.0 * sc)]
		for g in tp.gates:
			pts.append(Transform3D(g.att, (g.xf as Transform3D).origin))
		var lastg: Transform3D = tp.gates[-1].xf
		pts.append(Transform3D(tp.gates[-1].att, lastg.origin - lastg.basis.z * 1.5 * sc))
		var shot_at := 3
		for k in range(pts.size() - 1):
			for f in 6:
				var u := float(f + 1) / 6.0
				var a0: Transform3D = pts[k]
				var a1: Transform3D = pts[k + 1]
				session.drone.global_transform = a0.interpolate_with(a1, u)
				await tree.physics_frame
				if k == shot_at and f == 3:
					for w in 3:
						await tree.process_frame
					get_viewport().get_texture().get_image().save_png("%s/pov_%s.png" % [dir, id])
		print("pad %-12s gates %2d  hit %2d ok %2d mis %d  klaar %s  x %.1f..%.1f  y %.1f..%.1f  z %.1f..%.1f" % [id,
			tp.gates.size(), res.hit, res.ok, res.miss, res.done, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	tree.quit()


## Ghost-test: vlieg kort, rond af (wordt opgeslagen), start opnieuw en kijk of de ghost er is.
func _ghost_test() -> void:
	var tree := get_tree()
	var id: String = LevelDefs.LEVELS[2].id
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ghost_%s.dat" % id))
	start_level(id)
	var session := _current as FlightSession
	Calibration.override_sticks = {"throttle": 0.0}
	await tree.create_timer(0.3).timeout
	Calibration.override_sticks = {"throttle": 0.6, "pitch": 0.2}
	await tree.create_timer(1.5).timeout
	session.combo.add_bonus(100)
	session._on_finished()
	print("opgenomen frames: %d" % session.extras._rec_pos.size())
	await tree.create_timer(0.2).timeout
	start_level(id)
	session = _current as FlightSession
	print("ghost geladen: %s, frames: %d" % [session.extras._ghost != null, session.extras._ghost_pos.size()])
	Calibration.override_sticks = {}
	tree.quit()


## Screenshots van de OSD-stijlen en videoverbindingen (voor ontwikkeling).
func _osd_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var combos := [["betaflight", "hd", 0.0], ["dji", "hd", 0.0], ["dji", "hd", 0.7], ["race", "analog", 0.0],
		["betaflight", "analog", 0.55], ["minimal", "analog", 0.9]]
	var old_osd := GameState.osd_preset
	var old_link := GameState.video_link
	for c in combos:
		GameState.osd_preset = c[0]
		GameState.video_link = c[1]
		start_level(LevelDefs.LEVELS[0].id)
		var session := _current as FlightSession
		Calibration.override_sticks = {"throttle": 0.0}
		await tree.create_timer(0.3).timeout
		Calibration.override_sticks = {"throttle": 0.55, "roll": 0.25}
		await tree.create_timer(0.5).timeout
		Calibration.override_sticks = {"throttle": 0.5}
		session.extras._crash_burst = c[2]
		session.extras._obstructed = 0.0
		await tree.create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [dir, c[0], c[1], int(c[2] * 10)])
	GameState.osd_preset = old_osd
	GameState.video_link = old_link
	Calibration.override_sticks = {}
	tree.quit()


## Screenshots van een vrije map (school/living/utopia). race = met race-gates.
func _map_shots(id: String, dir: String, race: bool) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level(id, race)
	var session := _current as FlightSession
	session.drone.freeze = true
	var s := session.level.s
	var views: Array = {
		"school": [
			["overview", Vector3(0, 25, 30), 0.0, -25.0], ["front", Vector3(-10, 5, -8), 20.0, 5.0],
			["hall", Vector3(-33, 2, -33.5), -90.0, 0.0], ["class", Vector3(-15, 1.6, -27), 150.0, -5.0],
			["gym", Vector3(46, 5, -12), 0.0, -10.0], ["tower", Vector3(-30, 8, -2), 30.0, 10.0],
			["playground", Vector3(8, 5, 16), 20.0, -15.0],
			["bus", Vector3(-52, 2.2, -16), 180.0, 0.0], ["bus_in", Vector3(-52, 2.0, -8), 180.0, 0.0],
			["roof", Vector3(0, 17, -14), 0.0, -25.0], ["xmas", Vector3(20, 6, 2), -135.0, 5.0],
			["snowman", Vector3(-22, 4, 0), 53.0, 0.0],
		],
		"living": [
			["start", Vector3(0.00, 0.84, 12.32), 0.0, -5.0], ["couch", Vector3(0.84, 0.70, 5.88), 150.0, 0.0],
			["lamp", Vector3(2.10, 1.96, 6.72), 155.0, 10.0], ["hoops", Vector3(0.84, 2.66, 7.28), 165.0, 15.0],
			["window", Vector3(1.68, 1.96, 9.10), 10.0, -5.0], ["bluehoop", Vector3(-1.33, 2.24, 5.60), 0.0, 10.0],
			["desk", Vector3(0.42, 1.68, 5.04), 30.0, -10.0], ["bar", Vector3(0.98, 2.10, 2.80), 0.0, -5.0],
			["kitchen", Vector3(2.38, 1.96, -0.70), 0.0, -10.0], ["unit", Vector3(-1.12, 1.82, 7.00), -120.0, -5.0],
			["hallway", Vector3(4.06, 1.82, 4.06), 180.0, -5.0], ["bedroom", Vector3(1.96, 2.10, 13.72), 135.0, -5.0],
			["plants", Vector3(0.42, 1.82, 7.00), 53.0, -15.0], ["cat", Vector3(1.47, 0.42, 5.53), 0.0, -18.0],
			["door", Vector3(0.6, 1.4, 5.35), -90.0, 0.0], ["kitchen2", Vector3(1.3, 1.9, 0.9), 0.0, -18.0],
		],
		"utopia": [
			["start", Vector3(0, 3, 10), 0.0, 0.0], ["arch", Vector3(-14, 5, -45), 0.0, 0.0],
			["temple", Vector3(20, 6, -100), 30.0, -5.0], ["lake", Vector3(0, 8, -130), 0.0, -10.0],
			["falls", Vector3(0, 10, -235), 0.0, 5.0], ["behind", Vector3(-10, 4, -270), -90.0, 0.0],
			["plateau", Vector3(0, 40, -290), 20.0, -10.0], ["tree", Vector3(-30, 33, -325), 0.0, 0.0],
			["high", Vector3(0, 60, 0), 0.0, -15.0],
			["aqueduct", Vector3(-6, 8, -12), 0.0, 5.0], ["lighthouse", Vector3(-4, 12, -150), 150.0, 0.0],
			["village", Vector3(60, 9, -138), 0.0, -12.0],
		],
	}.get(id, [])
	for vw in views:
		var b := Basis.from_euler(Vector3(deg_to_rad(vw[3]), deg_to_rad(vw[2]), 0))
		session.drone.global_transform = Transform3D(b, vw[1] * s)
		await tree.create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, vw[0]])
	if session.level.bando is IslandMap:
		await _island_shots(session, dir)
	if session.level.bando.flocks.size() > 0:
		for fi in range(0, session.level.bando.flocks.size(), 3):
			var fl: BirdFlock = session.level.bando.flocks[fi]
			var bd: Dictionary = fl.birds[0]
			var bp: Vector3 = bd.pos
			var bv: Vector3 = bd.vel
			bv = bv.normalized() if bv.length() > 0.01 else Vector3.FORWARD
			var cam := bp - bv * 2.5 * s * fl.bird_size / s + Vector3(0.6, 0.5, 0) * s * fl.bird_size / s
			session.drone.global_transform = Transform3D(Basis.looking_at(bp - cam, Vector3.UP), cam)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/bird_%s_%d.png" % [dir, fl.kind, fi])
	print("%s: nodes %d, race gates %d, flocks %d, s %.2f" % [id, session.level.get_child_count(), session.level.race_gates.size(), session.level.bando.flocks.size(), s])
	tree.quit()


## Eiland: een shot vanaf de start, per verhaal-locatie en per logboek (camera kijkt ernaar).
## Extra standpunten kunnen via --isles=naam:x,y,z:lx,ly,lz;... (whoop-eenheden).
func _island_shots(session: FlightSession, dir: String) -> void:
	var im := session.level.bando as IslandMap
	var s := session.level.s
	var tree := get_tree()
	var shots: Array = []
	var sp := im.start_pos
	shots.append(["start", sp + Vector3(0, 1.5, 4), sp + Vector3(0, 1, -30)])
	shots.append(["overview", Vector3(0, 260, 200), Vector3(0, 0, -330)])
	shots.append(["overview2", Vector3(-300, 160, -700), Vector3(0, 0, -330)])
	for lp: Dictionary in im.lore_points:
		print("lore %s %s r%.0f" % [lp.id, lp.pos, lp.radius])
	for lp: Dictionary in im.lore_points:
		var c: Vector3 = lp.pos
		var r: float = lp.radius
		var dir2 := Vector3(c.x - 0.0, 0, c.z + 320.0)
		dir2 = dir2.normalized() if dir2.length() > 1.0 else Vector3.BACK
		var cam := c + dir2 * r * 0.9 + Vector3(0, r * 0.35, 0)
		if r < 16.0:
			cam = c + Vector3(r * 0.3, 1.0, r * 0.35)
		shots.append(["lore_" + String(lp.id), cam, c])
	for lg: Dictionary in im.logs:
		var c: Vector3 = lg.pos
		shots.append(["log_" + String(lg.id), c + Vector3(2.5, 1.6, 2.5), c])
	shots.append(["spawn", sp + Vector3(0, 0.02, 0), sp + Vector3(0, -1.0, -20)])
	for sk: Dictionary in im.skeletons:
		var c: Vector3 = sk.pos
		shots.append(["skel_" + String(sk.id), c + Vector3(1.8, 1.5, 1.8), c])
	var only := false
	for a in OS.get_cmdline_user_args():
		if a == "--isles-only":
			only = true
	if only:
		shots = shots.filter(func(sh: Array) -> bool: return String(sh[0]).begins_with("skel_") or sh[0] == "spawn")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--isles="):
			for e in a.trim_prefix("--isles=").split(";"):
				var parts := e.split(":")
				var p1 := parts[1].split_floats(",")
				var p2 := parts[2].split_floats(",")
				shots.append([parts[0], Vector3(p1[0], p1[1], p1[2]), Vector3(p2[0], p2[1], p2[2])])
	for sh in shots:
		var cam: Vector3 = sh[1]
		var tgt: Vector3 = sh[2]
		session.drone.global_transform = Transform3D(Basis.looking_at((tgt - cam).normalized(), Vector3.UP), cam * s)
		await tree.create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, sh[0]])
	# --isletest: drone in zee en boven de lava zetten; moet kapot gaan
	if OS.get_cmdline_user_args().has("--isletest"):
		var fx: IslandFx = null
		for c in session.get_children():
			if c is IslandFx:
				fx = c
		for spot: Array in [["sea", sp + Vector3(0, -2.0, 40)], ["lava", Vector3(im.lava_pools[0].x, im.lava_pools[0].y + 1.5, im.lava_pools[0].z)]]:
			session.drone.freeze = false
			session.drone.armed = true
			session.drone.input_enabled = true
			var pp: Vector3 = spot[1]
			if spot[0] == "sea":
				pp.y = -0.3
			session.drone.global_transform = Transform3D(Basis.IDENTITY, pp * s)
			for k in 120:
				await tree.process_frame
				session.drone.global_transform = Transform3D(Basis.IDENTITY, pp * s)
				session.drone.linear_velocity = Vector3.ZERO
				if fx._dead_t > 0.0:
					break
			print("isletest %s: vernietigd %s heat %.2f" % [spot[0], fx._dead_t > 0.0, fx.heat])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/test_%s.png" % [dir, spot[0]])
			fx._dead_t = 0.0


## Screenshots van de bando-map vanaf een paar standpunten (voor ontwikkeling).
func _bando_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("bando")
	var session := _current as FlightSession
	session.drone.freeze = true
	var s := session.level.s
	var views := [
		["overview", Vector3(0, 30, 20), -10.0, -20.0],
		["factory", Vector3(-40, 8, -40), 25.0, -5.0],
		["factory_in", Vector3(-62, 6, -60), -10.0, 5.0],
		["chimney", Vector3(-45, 20, -85), 20.0, 15.0],
		["chimney_in", Vector3(-55, 3, -106), 0.0, 85.0],
		["bridge", Vector3(-20, 4, -14), -30.0, 5.0],
		["mall", Vector3(55, 4, -38), 0.0, 3.0],
		["mall_in", Vector3(48, 8, -68), -20.0, -10.0],
		["skylight", Vector3(55, 22, -70), 0.0, -60.0],
		["plane", Vector3(6, 3, -55), 0.0, 0.0],
		["junkyard", Vector3(-20, 6, -125), -110.0, -8.0],
		["cooling", Vector3(-10, 25, -120), 30.0, 0.0],
		["birds", Vector3(20, 12, -20), 0.0, 5.0],
		["crane", Vector3(10, 20, -175), 30.0, 10.0], ["graffiti", Vector3(-8, 3, -240), 0.0, 0.0],
		["billboard", Vector3(2, 15, -280), 0.0, 5.0],
	]
	for vw in views:
		var b := Basis.from_euler(Vector3(deg_to_rad(vw[3]), deg_to_rad(vw[2]), 0))
		session.drone.global_transform = Transform3D(b, vw[1] * s)
		await tree.create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, vw[0]])
	for fi in [0, 2]:
		var fl: BirdFlock = session.level.bando.flocks[fi]
		var bd: Dictionary = fl.birds[1]
		var bp: Vector3 = bd.pos
		var bv: Vector3 = (bd.vel as Vector3).normalized()
		var cam := bp - bv * 2.5 * s + Vector3(0.6, 0.5, 0) * s
		session.drone.global_transform = Transform3D(Basis.looking_at(bp - cam, Vector3.UP), cam)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/birds_close_%d.png" % [dir, fi])
	# De grote zwerm in beeld.
	var mur: Murmuration = session.level.bando.murmuration
	for k in 2:
		var mc := mur.center()
		var cam2 := mc + Vector3(30, -8 + k * 14, 34) * s
		session.drone.global_transform = Transform3D(Basis.looking_at(mc - cam2, Vector3.UP), cam2)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/murmuration_%d.png" % [dir, k])
		await tree.create_timer(2.0).timeout
	var mf := session.level.bando.murmuration_factor(mur.center(), mur._center_vel)
	print("murmuration midden in wolk: %.2f, hoogte %.1f" % [mf, mur.center().y / s])
	# Controle: vliegen vogels door muren? 12 s lang elke frame de verplaatsing testen.
	session.drone.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 100, 60) * s)
	var space := session.level.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	var prevs := {}
	var through := 0
	var moves := 0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 12000:
		await tree.physics_frame
		for fl: BirdFlock in session.level.bando.flocks:
			for bd: Dictionary in fl.birds:
				var key: int = bd.node.get_instance_id()
				var p: Vector3 = bd.pos
				if prevs.has(key):
					q.from = prevs[key]
					q.to = p
					moves += 1
					if prevs[key].distance_to(p) > 0.0001 and not space.intersect_ray(q).is_empty():
						through += 1
				prevs[key] = p
	print("vogels door muur: %d van %d bewegingen" % [through, moves])
	# Controle: naast een vogel meevliegen moet punten geven.
	var f: BirdFlock = session.level.bando.flocks[2]
	var b: Dictionary = f.birds[0]
	var fac := session.level.bando.bird_factor(b.pos + Vector3(0.5, 0, 0) * s, b.vel)
	var away := session.level.bando.bird_factor(b.pos + Vector3(0, 30, 0) * s, b.vel)
	print("bird buddy naast vogel: %.2f, ver weg: %.2f, vogelsnelheid %.1f" % [fac, away, (b.vel as Vector3).length()])
	print("bando shots klaar, nodes: %d" % session.level.get_child_count())
	tree.quit()


## Screenshots van menu en garage (voor ontwikkeling).
func _ui_screenshot_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var save := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	show_mode_select()
	await tree.create_timer(1.5).timeout
	await save.call("mode_select")
	show_multiplayer()
	await tree.create_timer(1.0).timeout
	await save.call("multiplayer")
	(_current as MultiplayerScreen)._open_garage()
	await tree.create_timer(2.0).timeout
	await save.call("multiplayer_garage")
	show_menu()
	await tree.create_timer(1.5).timeout
	await save.call("menu")
	# Eindscherm (zonder iets op te slaan)
	var rs := ResultsScreen.new()
	rs.setup({level_id = "t1_living", score = 6420, finished = true, time = 52.0, crashes = 0, gaps = 9, best_combo = 1850,
		time_bonus = 800, clean_bonus = 500}, {credits = 320, new_best = true, goal_reached = true, tier_unlocked = 0})
	_swap(rs)
	await tree.create_timer(2.5).timeout
	await save.call("results")
	var rs2 := ResultsScreen.new()
	rs2.setup({level_id = "swarm", score = 18400, finished = true, time = 300.0, crashes = 2, gaps = 0, best_combo = 900,
		survival = true, wave = 9, kills = 2020, crits = 773, survived = 661.0, lvl = 22, difficulty = "Easy", abilities_fired = 12, bosses = 8,
		swarm_record = true, coins = 407, coin_credits = 2038, chests = 5, dmg_taken = 260.0, tricks = 31,
		kills_by = {disc = 612, cryo = 388, blades = 401, gust = 230, flip_blast = 190, punch = 77, spin_storm = 99, other = 3}},
		{credits = 120, new_best = false, goal_reached = false, tier_unlocked = 0})
	_swap(rs2)
	await tree.create_timer(2.5).timeout
	await save.call("results_survival")
	show_garage()
	await tree.create_timer(4.0).timeout
	await save.call("garage")
	# Een paar builds in de showroom
	var g := _current as Garage
	var demo := {
		"75": {frame = "frame_75", motors = "mot_1103", props = "prop_40_4b", battery = "bat_2s_450", camera = "cam_micro"},
		"3in": {frame = "frame_3in", motors = "mot_1404", props = "prop_3in_bi", battery = "bat_4s_650", camera = "cam_hd"},
		"5in": {frame = "frame_5in", motors = "mot_2306", props = "prop_5in_tri", battery = "bat_6s_1300", camera = "cam_hd"},
		"race": {frame = "frame_5in_race", motors = "mot_2207", props = "prop_5in_hp", battery = "bat_6s_1100", camera = "cam_micro"},
	}
	for k: String in demo:
		g.showroom.set_build(DroneBuild.from_ids(demo[k]))
		await tree.create_timer(1.0).timeout
		await save.call("show_" + k)
	show_school()
	await tree.create_timer(1.3).timeout
	await save.call("school")
	(_current as TrickSchool)._select("matty_flip")
	await tree.create_timer(1.1).timeout
	await save.call("school_matty")
	show_settings()
	await tree.create_timer(0.5).timeout
	await save.call("settings")
	show_free()
	await tree.create_timer(0.8).timeout
	await save.call("free")
	show_survival()
	await tree.create_timer(0.8).timeout
	await save.call("survival")
	show_scores()
	await tree.create_timer(0.5).timeout
	await save.call("scores")
	start_lesson("power_loop")
	var session := _current as FlightSession
	session.drone.freeze = true
	session.drone.global_transform = Transform3D(Basis.from_euler(Vector3(0.1, 0, 0)), Vector3(0, 1.8, -1.5) * session.level.s)
	await tree.create_timer(1.0).timeout
	await save.call("arena")
	session.drone.global_transform = Transform3D(Basis.from_euler(Vector3(-0.35, 0.9, 0)), Vector3(8, 6.0, -4) * session.level.s)
	await tree.create_timer(0.8).timeout
	await save.call("arena2")
	var t0 := Time.get_ticks_msec()
	while Sound._synth == null and Time.get_ticks_msec() - t0 < 30000:
		await tree.process_frame
	if Sound._synth != null:
		Sound._synth.save_to_wav(dir + "/muziek.wav")
		for n in ["trick", "land", "crash", "gap", "fanfare", "bail"]:
			(Sound._sfx[n] as AudioStreamWAV).save_to_wav("%s/sfx_%s.wav" % [dir, n])
	print("ui screenshots klaar, thumbs: %d, muziek klaar na %d ms" % [PartThumbs.cache.size(), Time.get_ticks_msec()])
	tree.quit()


## Zet de drone op een paar plekken in een paar levels en slaat screenshots op (voor ontwikkeling).
func _screenshot_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var shots := [["t1_living", [0.5, 2.5, 5.5]], ["t1_garage", [3.5, 8.5]], ["t3_park", [2.5]]]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shotlevel="):
			# --shotlevel=t1_fever:1,2,3  (segmentnummers)
			var parts := arg.trim_prefix("--shotlevel=").split(":")
			var segs := []
			for n in parts[1].split(","):
				segs.append(float(n))
			shots = [[parts[0], segs]]
	for shot in shots:
		start_level(shot[0])
		var session := _current as FlightSession
		session.drone.freeze = true
		if "--pathshots" in OS.get_cmdline_user_args():
			# Langs de route vliegen (ook door de bochten) en om de zoveel meter een plaatje.
			var lv2 := session.level
			var mind := INF
			for i1 in lv2._path.size():
				for i2 in range(i1 + 1, lv2._path.size()):
					if lv2._path_d[i2] - lv2._path_d[i1] > 30.0 * lv2.s:
						var p1 := lv2._path[i1]
						var p2 := lv2._path[i2]
						mind = minf(mind, Vector2(p1.x - p2.x, p1.z - p2.z).length())
			print("%s: bochten %d, route %.0f m, kleinste afstand tussen verre stukken %.1f m" % [shot[0], lv2.corners, lv2._path_len / lv2.s, mind / lv2.s])
			var n_sh: int = int(shot[1][0])
			for j in n_sh:
				var k := clampi(int(float(j + 1) / (n_sh + 1) * lv2._path.size()), 1, lv2._path.size() - 3)
				var a := lv2._path[k] + Vector3(0, lv2.base_height * 0.4, 0)
				var b := lv2._path[k + 2] + Vector3(0, lv2.base_height * 0.4, 0)
				session.drone.global_transform = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), a)
				await tree.create_timer(0.5).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_p%02d.png" % [dir, shot[0], j])
			continue
		for seg: float in shot[1]:
			var lv := session.level
			var z := -8.0 * lv.s - seg * lv.seg_len
			session.drone.global_transform = lv.straight_to_world(Vector3(0, lv.base_height * 0.35, z))
			await tree.create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%d.png" % [dir, shot[0], int(seg * 10)])
		print("screenshots %s" % shot[0])
	tree.quit()


## Jungle-test: slang van dichtbij/zij, en apen die stenen gooien naar een (stilhangende) drone.
func _jungle_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("jungle_all")
	var session := _current as FlightSession
	var lv := session.level
	var s := lv.s
	session.drone.freeze = true
	var seg_z := func(i: int) -> float: return -8.0 * s - i * lv.seg_len
	var views := [
		["snake_front", Vector3(0, 2.1, seg_z.call(3) + 2.0 * s), 0.0, -5.0],
		["snake_side", Vector3(2.2 * s, 3.4 * s, seg_z.call(3) - 7.5 * s), 60.0, -20.0],
		["snake_inside", Vector3(0, 0, 0), 0.0, 0.0],
		["monkeys", Vector3(0, 1.8 * s, seg_z.call(4) + 1.0 * s), 0.0, 8.0],
	]
	for vw in views:
		var pos: Vector3 = vw[1]
		if vw[0] == "snake_front":
			pos = Vector3(0, lv.height * 0.5, seg_z.call(3) + 0.5 * s)
		if vw[0] == "snake_inside":
			# Net in de bek: midden van de buis, iets na het begin.
			pos = Vector3(0, lv.height * 0.5, seg_z.call(3) - lv.seg_len * 0.55 + 3.6 * s)
		var b := Basis.from_euler(Vector3(deg_to_rad(vw[3]), deg_to_rad(vw[2]), 0))
		session.drone.global_transform = lv.straight_to_world(pos) * Transform3D(b, Vector3.ZERO)
		await tree.create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, vw[0]])
	# Apen: drone hangt stil voor de apen, armed. Er moeten stenen komen en raken.
	session.drone.armed = true
	session.drone.global_transform = Transform3D(Basis.from_euler(Vector3(0.25, 0, 0)), Vector3(0, lv.height * 0.4, seg_z.call(4) - 0.5 * s))
	var monkeys := 0
	for c in lv.get_children():
		if c is Monkey:
			monkeys += 1
	var stones_seen := 0
	var shot_taken := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000:
		await tree.process_frame
		var n := 0
		for c in lv.get_children():
			if c is Monkey.Stone:
				n += 1
		stones_seen = maxi(stones_seen, n)
		if n > 0 and not shot_taken and Time.get_ticks_msec() - t0 > 1500:
			shot_taken = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/stone.png" % dir)
	print("apen: %d, max stenen tegelijk: %d, crashes door stenen: %d" % [monkeys, stones_seen, session.crashes])
	tree.quit()


## Zwerm-dierentuin: close-ups van de beestjes (looppas), webben, kisten en rupsen.
## Schadegetallen en kritieke treffers (test): beestjes vlak voor de camera die geraakt worden.
## --numtest=<map> [--swarmmap=station]
func _num_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var map_id := "swarm"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swarmmap="):
			map_id = a.trim_prefix("--swarmmap=")
	start_level(map_id)
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	var dr := session.drone
	dr.freeze = true
	dr.armed = true
	await tree.create_timer(1.0).timeout
	g.over = true
	g.started = true
	g.passives["crit"] = 3
	var h := 1.2 if map_id == "swarm" else 7.0
	dr.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, h, 6) * s)
	await tree.process_frame
	var cam := dr.camera
	var kinds := ["ant", "wasp", "spitter", "jumper"] if map_id == "swarm" else ["fighter", "turret", "bomber", "fighter"]
	var es: Array = []
	for i in kinds.size():
		var p := cam.global_position - cam.global_basis.z * (5.0 + i * 1.5) * s + cam.global_basis.x * (i - 1.5) * 2.2 * s - cam.global_basis.y * 0.5 * s
		var e: SwarmEnemy = g.spawn_enemy(kinds[i], p)
		e.position = p
		e.hp = 9999.0
		e.max_hp = 9999.0
		es.append(e)
	var shot := 0
	for f in 150:
		await tree.process_frame
		if f % 9 == 0:
			for e: SwarmEnemy in es:
				if g.rng.randf() < 0.6:
					g.damage(e, g.rng.randf_range(1.5, 9.0), g.dpos)
		if f in [40, 75, 110, 145]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/num_%d.png" % [dir, shot])
			shot += 1
	print("NUMTEST crits %d, getallen %d" % [g.crits, g.dmg_nums.size()])
	tree.quit()


## Rondleiding langs de details van het Sterrenfort (test): één screenshot per soort + overzichten.
func _space_tour(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("station")
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	var sm := session.level.bando as SpaceMap
	var dr := session.drone
	dr.freeze = true
	dr.armed = true
	g.over = true
	var decor := sm.L.find_child("Decor", false, false) as SpaceDecor
	await tree.create_timer(1.0).timeout
	var tilt := deg_to_rad(float(dr.camera.rotation_degrees.x))
	var views: Array = []
	for pp: Array in decor.poi:
		views.append(pp)
	# Overzichten vanaf de start
	views.append(["start_noord", Vector3(0, 0, -30) * s, Vector3.UP])
	views.append(["start_west", Vector3(-30, 0, 0) * s, Vector3.UP])
	for v: Array in views:
		var name: String = v[0]
		var at: Vector3 = v[1]
		var u: Vector3 = v[2]
		var side := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD).normalized()
		var cam := at + u * 9.0 * s + side * 22.0 * s
		if name.begins_with("start"):
			cam = Vector3(0, 4.0, 0) * s
		var xf := Transform3D(Basis.IDENTITY, cam).looking_at(at + u * 5.0 * s, sm.up_at(cam))
		dr.global_transform = Transform3D(xf.basis * Basis(Vector3.RIGHT, -tilt), cam)
		for i in 8:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	tree.quit()


## Close-ups van de ruimteschepen en de koepel (test): elk model voor de camera, stilstaand.
func _space_zoo(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("station")
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	var sm := session.level.bando as SpaceMap
	var dr := session.drone
	dr.freeze = true
	dr.armed = true
	g.over = true
	await tree.create_timer(1.0).timeout
	var u := Vector3.UP
	var shots := [["fighter", 3.5, 1.4], ["bomber", 4.5, 1.6], ["ace", 5.0, 1.8], ["cruiser", 42.0, 12.0], ["carrier", 46.0, 14.0], ["turret", 8.0, 6.0]]
	for sh: Array in shots:
		var k: String = sh[0]
		var d: float = sh[1]
		var at := Vector3(0, 5.0, -20.0) * s if k != "turret" else Vector3(2.0, 0, -12.0) * s
		var e := g.spawn_space(k, at)
		e.position = at if k != "turret" else g.ground_point(at)
		(e as SpaceEnemy)._fwd = Vector3(1, 0, 0.4).normalized()
		for i in 90:
			await tree.process_frame
			e.update(get_process_delta_time(), g)
			if k != "turret":
				e.position = at
		var cam := e.position + Vector3(-0.6, 0.35, 0.8).normalized() * d * s + u * float(sh[2]) * 0.2 * s
		var xf := Transform3D(Basis.IDENTITY, cam).looking_at(e.position, u)
		var tilt := deg_to_rad(float(dr.camera.rotation_degrees.x))
		dr.global_transform = Transform3D(xf.basis * Basis(Vector3.RIGHT, -tilt), cam)
		for i in 4:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, k])
		g.enemies.erase(e)
		e.queue_free()
	# Overzicht: de bol van ver weg
	var far := sm.C + Vector3(0.5, 0.6, 0.62).normalized() * sm.R * 2.6
	var fx := Transform3D(Basis.IDENTITY, far).looking_at(sm.C, Vector3.UP)
	dr.global_transform = Transform3D(fx.basis * Basis(Vector3.RIGHT, -deg_to_rad(float(dr.camera.rotation_degrees.x))), far)
	for i in 6:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/overview.png" % dir)
	tree.quit()


## --swarmbeasts=<map>: plaatjes van de krekel en de drie reuzenknaagdieren (met zwakke plek).
func _swarm_beasts(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("swarm")
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	var dr := session.drone
	dr.freeze = true
	dr.armed = true
	g.over = true
	var O := Vector3(40, 0, 40) * s
	var cam_at := func(pos: Vector3, look: Vector3) -> void:
		var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
		var tilt := deg_to_rad(float(dr.camera.rotation_degrees.x))
		dr.global_transform = Transform3D(xf.basis * Basis(Vector3.RIGHT, -tilt), pos)
	await tree.create_timer(1.0).timeout
	var shots := [["cricket", 0], ["rat", 10], ["mouse", 20], ["squirrel", 30], ["rat_rear", 10]]
	for sh: Array in shots:
		var k := String(sh[0])
		var e: SwarmEnemy
		if k == "cricket":
			var pd := g.map.perch_near(O, 0.0, 300.0 * s, g.rng, [])
			e = g.spawn_enemy("cricket", pd.p)
			e.perch = pd.p
			e.perch_n = pd.n
			e.perch_t = pd.t
			var side := (pd.n as Vector3).cross(pd.t as Vector3).normalized()
			var eye: Vector3 = pd.p + (pd.n as Vector3) * 2.2 * s + side * 1.0 * s + Vector3(0, 0.3, 0) * s
			cam_at.call(eye, pd.p)
			O = Vector3(pd.p.x, 0, pd.p.z + 14 * s)
		else:
			var v := SwarmBosses.for_wave(int(sh[1]))
			e = g.spawn_enemy(String(v.base), O + Vector3(0, 0, -14) * s)
			e.make_boss(v)
			g._add_weakspot(e)
			cam_at.call(O + Vector3(9, 4.5, 2) * s, O + Vector3(0, 2.5, -14) * s)
			g.dpos = O + Vector3(40, 1.0, -14) * s
			if k == "rat_rear":
				e.state = 1
				e.timer = 9.0
				e.timer2 = 9.0
				e.dir = Vector3(0.6, 0, 0.8).normalized()
			else:
				e.timer2 = 99.0
		g.cam_pos = dr.camera.global_position
		var t := 0.0
		while t < 1.4:
			await tree.process_frame
			var dt := get_process_delta_time()
			t += dt
			e.update(dt, g)
			if e.weak != null:
				e.weak.update(dt, g)
			if k != "cricket":
				e.position = Vector3(O.x, e.position.y, O.z - 14 * s)
			else:
				g.dpos = dr.global_position
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, k])
		if e.weak != null:
			g.enemies.erase(e.weak)
			e.weak.queue_free()
		g.enemies.erase(e)
		e.queue_free()
	tree.quit()


func _swarm_zoo(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	start_level("swarm")
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	var dr := session.drone
	dr.freeze = true
	dr.armed = true
	g.over = true  # spel staat stil; wij bewegen de beestjes zelf
	var O := Vector3(40, 0, 40) * s
	var save := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	var cam_at := func(pos: Vector3, look: Vector3) -> void:
		var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
		# De camera kijkt iets omhoog (uptilt): compenseer zodat we echt naar het doel kijken
		var tilt := deg_to_rad(float(dr.camera.rotation_degrees.x))
		dr.global_transform = Transform3D(xf.basis * Basis(Vector3.RIGHT, -tilt), pos)
	await tree.create_timer(1.0).timeout
	# 1) Looppas: een rij beestjes loopt van links naar rechts door beeld
	var kinds := ["ant", "spitter", "jumper", "weaver"]
	var row: Array[SwarmEnemy] = []
	for i in kinds.size():
		var e := g.spawn_enemy(kinds[i], (O + Vector3(-4.0 - i * 2.2, 0, -3.2 - i * 1.4) * s))
		row.append(e)
	cam_at.call((O + Vector3(0, 0.7, 1.5) * s), (O + Vector3(-4.0, 0.3, -5.0) * s))
	var t := 0.0
	var shot := 0
	while t < 3.2:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.dpos = (O + Vector3(60, 0, -4) * s)
		g.cam_pos = dr.camera.global_position
		for e in row:
			e.update(dt, g)
		if t > 1.2 and shot < 6 and t > 1.2 + shot * 0.12:
			await save.call("walk_%d" % shot)
			shot += 1
	for e in row:
		g.enemies.erase(e)
		e.queue_free()
	# 2) Close-up mier (frames van de pas)
	var ant := g.spawn_enemy("ant", (O + Vector3(-1.4, 0, -1.6) * s))
	cam_at.call((O + Vector3(-1.1, 0.3, -0.25) * s), (O + Vector3(-1.0, 0.12, -1.6) * s))
	t = 0.0
	shot = 0
	while t < 1.6:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.dpos = (O + Vector3(30, 0, -1.6) * s)
		g.cam_pos = dr.camera.global_position
		ant.update(dt, g)
		ant.position = (O + Vector3(-1.0, 0, -1.6) * s)  # op de plek houden (loopband)
		if t > 0.6 and shot < 4 and t > 0.6 + shot * 0.06:
			await save.call("ant_%d" % shot)
			shot += 1
	g.enemies.erase(ant)
	ant.queue_free()
	# 3) Springspin die inzakt en springt
	var sp := g.spawn_enemy("jumper", (O + Vector3(0, 0, -7) * s))
	sp.timer = 0.0
	cam_at.call((O + Vector3(1.5, 0.8, 0) * s), (O + Vector3(0, 0.3, -6) * s))
	t = 0.0
	shot = 0
	while t < 2.0:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.dpos = (O + Vector3(0, 1.2, 0) * s)
		g.dvel = Vector3.ZERO
		g.cam_pos = dr.camera.global_position
		sp.update(dt, g)
		if shot < 6 and t > 0.25 + shot * 0.22:
			await save.call("jump_%d" % shot)
			shot += 1
	g.enemies.erase(sp)
	sp.queue_free()
	# 4) Webben, kist en rupsen
	g.dpos = (O + Vector3(0, 1.5, 0) * s)
	g.dvel = Vector3(0, 0, -8) * s
	g.cam_fwd = Vector3(0, 0, -1)
	g.webs.shoot((O + Vector3(4, 0.8, -6) * s))
	g.dpos = (O + Vector3(-3, 2.0, 0) * s)
	g.webs.shoot((O + Vector3(-6, 0.8, -6) * s))
	g.loot.spawn_chest((O + Vector3(1.5, 0, -6) * s), false)
	g.loot.spawn_chest((O + Vector3(-2.5, 0, -9) * s), true)
	cam_at.call((O + Vector3(0.5, 1.4, 4) * s), (O + Vector3(0, 1.0, -6) * s))
	t = 0.0
	while t < 1.5:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.dpos = (O + Vector3(0.5, 1.4, 4) * s)
		g.webs.update(dt)
		g.loot.update(dt)
	await save.call("webs")
	# Kist openschieten
	g.loot._open(g.loot.chests[0])
	t = 0.0
	while t < 0.9:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.webs.update(dt)
		g.loot.update(dt)
	await save.call("chest_open")
	# Rupsen dichtbij
	for c: Dictionary in g.loot.cats:
		(c.node as Node3D).position = Vector3(randf_range(-0.6, 0.6), 0, -1.5 + randf_range(-0.3, 0.3)) * s
	cam_at.call((O + Vector3(0.3, 0.9, -0.3) * s), (O + Vector3(0.2, 0.1, -1.4) * s))
	g.loot._spawn_cat((O + Vector3(0.4, 0, -1.2) * s))
	t = 0.0
	while t < 1.0:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		g.dpos = (O + Vector3(30, 1.4, 30) * s)
		g.loot.update(dt)
	await save.call("cats")
	# Vast in het web (HUD) + keuzescherm met pictogrammen
	g.started = true
	g.over = false
	g.stuck = 1.0
	g.weapons = {"blaster": 3, "smart": 2, "cryo": 1, "missiles": 4, "tesla": 2}
	g.passives = {"magnet": 2, "armor": 1, "nano": 1, "optics": 3}
	g.loot.collected = 37
	cam_at.call((O + Vector3(0.5, 1.4, 4) * s), (O + Vector3(0, 1.0, -6) * s))
	await tree.create_timer(0.3).timeout
	await save.call("stuck_hud")
	g.stuck = 0.0
	g.ui.show_choices([{kind = "passive", id = "magnet", lv = 3}, {kind = "weapon", id = "blades", lv = 1}, {kind = "weapon", id = "nova", lv = 2}])
	await tree.create_timer(0.3).timeout
	await save.call("choices1")
	g.ui.show_choices([{kind = "passive", id = "cooling", lv = 1}, {kind = "passive", id = "power", lv = 2}, {kind = "heal", id = "heal", lv = 0}])
	await tree.create_timer(0.3).timeout
	await save.call("choices2")
	print("ZOO KLAAR")
	tree.quit()


## Zwerm-test: drone hangt stil en draait rond, upgrades worden automatisch gekozen.
## --swarmtest=<map> [--swarmmap=station] [--gravtest] [--swarmtime=60] [--swarmdiff=1] [--swarmboss] [--swarmweap=smart,bombs,...] [--swarmpick] [--swarmkinds=jumper,weaver] [--swarmchest] [--swarmcrit] [--swarmperks=all]
func _swarm_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var dur := 60.0
	var shots := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swarmtime="):
			dur = float(a.trim_prefix("--swarmtime="))
		if a.begins_with("--swarmdiff="):
			GameState.swarm_difficulty = int(a.trim_prefix("--swarmdiff="))
		if a == "--noshots":
			shots = false
	var map_id := "swarm"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--swarmmap="):
			map_id = a.trim_prefix("--swarmmap=")
	start_level(map_id)
	var session := _current as FlightSession
	var g := session.swarm
	var s := session.level.s
	if OS.get_cmdline_user_args().has("--gravtest") and session.level.bando is SpaceMap:
		# Zwaartekracht-check: drone opzij van de bol loslaten; hij moet naar het midden vallen.
		var sm := session.level.bando as SpaceMap
		var dirv := Vector3(1, 0.2, 0).normalized()
		session.drone.global_position = sm.C + dirv * (sm.R + 12.0 * s)
		session.drone.linear_velocity = Vector3.ZERO
		var a0 := sm.alt(session.drone.global_position)
		for i in 60:
			await tree.physics_frame
		var a1 := sm.alt(session.drone.global_position)
		print("GRAVTEST hoogte %.2f -> %.2f (moet dalen), zwaartekracht %s, frozen %s" % [a0 / s, a1 / s, session.drone.get_gravity(), session.drone.freeze])
		tree.quit()
		return
	var pick_shots := OS.get_cmdline_user_args().has("--swarmpick")
	g.auto_pick = not pick_shots
	for a in OS.get_cmdline_user_args():
		if a == "--swarmboss":
			g.wave_time = 55.0
		# --swarmbossid=N: meteen eindbaas nummer N (1..50) uit SwarmBosses
		if a.begins_with("--swarmbossid="):
			g.wave = int(a.trim_prefix("--swarmbossid="))
			g.wave_time = 55.0
		if a.begins_with("--swarmkinds="):
			for k in a.trim_prefix("--swarmkinds=").split(","):
				g.force_kinds[k] = 1.0
		if a == "--swarmcrit":
			g.passives["crit"] = 5
		# --swarmmedic: weinig HP en een larve op 25 m, om Medic Wing te testen
		if a == "--swarmmedic":
			g.hp = g.max_hp * 0.3
			g.loot._spawn_cat(g.dpos + Vector3(18, 0, -14) * g.s)
		if a == "--swarmchest":
			g.loot._next_chest = 2.0
		# --swarmacid: een zuurplas vlak voor de drone (bellen die opstijgen en ploffen)
		if a == "--swarmacid":
			g.add_pool(g.dpos + Vector3(0, 0, -5) * g.s, 2.5 * g.s, 30.0)
		# --swarmday=0.9: dagdeel vastzetten (0 = ochtend, 1 = nacht)
		if a.begins_with("--swarmday="):
			g.day_force = float(a.trim_prefix("--swarmday="))
		# --swarmxpshield=60: schild uit XP geven (boven 100 = Shield Overload)
		if a.begins_with("--swarmxpshield="):
			g._xp_shield.call_deferred(float(a.trim_prefix("--swarmxpshield=")))
		# --swarmshield: Flip Shield meteen aan (om de schild-HUD te bekijken)
		if a == "--swarmshield":
			g.shield_t = 9999.0
			g.shield_max = 9999.0
			g.shield_pool = g.SHIELD_CAP
		if a.begins_with("--swarmweap="):
			for w in a.trim_prefix("--swarmweap=").split(","):
				g.weapons[w] = 5
		# --swarmperks=web_cutter,gust_boom,...: perks aan voor deze test (alle = "all")
		if a.begins_with("--swarmperks="):
			var lst := a.trim_prefix("--swarmperks=")
			for id: String in (SwarmPerks.PERKS.keys() if lst == "all" else Array(lst.split(","))):
				g.perks[id] = true
			g.passives["nano"] = 2
	# --swarmabil: alle trick-abilities op lv 3; om de 5 s doet de test een trick (een strakke flip:
	# de drone staat stil, dus hij vliegt "recht door"), plus één keer een dubbele flip die moet mislukken.
	var abil := OS.get_cmdline_user_args().has("--swarmabil")
	# --swarmweb: na 3 s zit je vast in een web (screenshots van het pixel-web en het loskomen)
	var web_shots := [3.3, 4.3] if OS.get_cmdline_user_args().has("--swarmweb") else []
	var abil_tricks := [[3.0, "Front Flip"], [6.0, "Trippy Spin"], [9.0, "Back Flip"], [12.0, "Barrel Roll"], [15.0, "Front Flip"], [15.2, "Front Flip"]]
	if abil:
		for id: String in SwarmUpgrades.ABILITIES:
			if SwarmUpgrades.ability_available(id, g.insect_army_enabled()):
				g.abilities[id] = 3
	session.drone.freeze = true
	session.drone.armed = true
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	var next_print := 0.0
	var next_shot := 4.0
	var frames := 0
	var hp_min := 100.0
	while t < dur and not g.over:
		await tree.process_frame
		if pick_shots and tree.paused:
			for i in 20:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/swarm_pick_lv%d.png" % [dir, g.lvl])
			g.ui._pick(0)
			continue
		var dt := get_process_delta_time()
		t += dt
		frames += 1
		if abil and not abil_tricks.is_empty() and t >= float(abil_tricks[0][0]):
			var tr: String = abil_tricks.pop_front()[1]
			g.ab_cd.clear()
			g._on_trick(tr, 100)
			print("t=%.1f trick %s -> wacht %s, schild %.1f, storm %.1f, boost %.1f" % [t, tr, g._ab_pending, g.shield_t, g.storm_t, g.boost_t])
		if not web_shots.is_empty():
			if t >= 3.0 and g.stuck <= 0.0 and float(web_shots[0]) < 4.0:
				g.stuck = 1.3
			if t >= float(web_shots[0]):
				web_shots.pop_front()
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/web_%d.png" % [dir, int(t * 10)])
		var yaw := t * 0.6
		var ht := 2.5 if map_id == "swarm" else 7.0
		# --opsfly: Star Fortress-operaties; de testpiloot vliegt naar test_point() en (--opskill) sloopt de doelen
		var ops_tp: Variant = g.test_point() if g is SBMission and OS.get_cmdline_user_args().has("--opsfly") else null
		if ops_tp != null:
			var op_p: Vector3 = ops_tp
			var op_o := session.drone.global_position.move_toward(op_p, dt * 30.0 * s)
			var op_d := op_p - op_o
			var op_b := session.drone.global_basis
			if op_d.length() > 1.0 * s:
				op_b = Basis.looking_at(op_d.normalized(), g.up_at(op_o))
			session.drone.global_transform = Transform3D(op_b, op_o)
			if OS.get_cmdline_user_args().has("--opskill") and op_d.length() < 3.0 * s and fmod(t, 2.0) < dt:
				for o in (g as SBMission).objectives:
					if is_instance_valid(o) and (o as SwarmEnemy).hp > 0.0:
						g.damage(o, (o as SwarmEnemy).hp + 10.0, (o as Node3D).global_position)
						break
		elif g is SBMission:
			pass
		else:
			session.drone.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-8.0), yaw, 0)), Vector3(sin(t * 0.2) * 6.0, ht + sin(t * 0.5), cos(t * 0.2) * 6.0) * s)
		if g is SBMission and t >= next_print:
			print("    OP %d fase %d %s  doelen %d/%d  %s" % [(g as SBMission).wave, (g as SBMission).phase_i, (g as SBMission).phase.get("type", "-"), (g as SBMission)._alive_objectives(), (g as SBMission).obj_total, (g as SBMission).custom_line()])
		hp_min = minf(hp_min, g.hp)
		# --swarmvac: op 10 s een barrel roll; liggen alle bolletjes daarna bij je?
		if OS.get_cmdline_user_args().has("--swarmvac"):
			if t >= 10.0 and t - dt < 10.0:
				print("vacuum: %d bolletjes liggen er, roll!" % g.orbs.size())
				g._on_trick("Barrel Roll", 100)
			if t >= 12.6 and t - dt < 12.6:
				print("vacuum: na 2,6 s nog %d bolletjes over" % g.orbs.size())
		# --swarmpunch: gas vol, rustig los (door het midden), weer vol: telt de boosts
		if OS.get_cmdline_user_args().has("--swarmpunch") and t > 3.0:
			var ph := fmod(t - 3.0, 3.0)
			var thr := 1.0
			if ph < 0.6:
				thr = 1.0
			elif ph < 0.9:
				thr = lerpf(1.0, 0.05, (ph - 0.6) / 0.3)
			elif ph < 1.05:
				thr = 0.05
			elif ph < 1.35:
				thr = lerpf(0.05, 1.0, (ph - 1.05) / 0.3)
			session.drone.stick_override = {throttle = thr, yaw = 0.0, pitch = 0.0, roll = 0.0}
			session.drone.sticks = session.drone.stick_override.duplicate()
			if t >= dur - 0.05 and t - dt < dur - 0.05:
				print("punch: %d boosts in %d pogingen" % [g.punches, int((t - 3.0) / 3.0)])
		# --swarmbosskill: de eindbaas na 6 s meteen verslaan (test wat er daarna gebeurt)
		if OS.get_cmdline_user_args().has("--swarmbosskill") and t > 6.0 and not g.tells.is_empty() and g.boss != null and is_instance_valid(g.boss) and g.boss.hp > 0.0:
			print("baas verslaan: %s (aanvallen onderweg: %d)" % [g.boss.display_name(), g.tells.size()])
			g.damage(g.boss, g.boss.hp + 10.0, g.boss.position)
		if t >= next_print:
			next_print += 5.0
			if g.boss != null:
				print("    baas %s hp %.0f/%.0f trucs %s tells %d plassen %d zuur %.1f" % [g.boss.display_name(), g.boss.hp, g.boss.max_hp, g.boss.traits, g.tells.size(), g.pools.size(), g.acid_t])
			print("t=%4.0f golf %d  hp %3.0f  lv %d  kills %d  vijanden %d  proj %d  orbs %d  fps %d  wapens %s" % [t, g.wave, g.hp, g.lvl, g.kills, g.enemies.size(), g.proj.size(), g.orbs.size(), Engine.get_frames_per_second(), g.weapons])
			if not g.perks.is_empty():
				print("      perks: burning targets %d  overschild %.0f  windstoten %d  kills %s" % [g.burns.size(), g.oshield, g._gusts, g.kills_by])
				var ncr := 0
				for e in g.enemies:
					if e.kind == "cricket":
						ncr += 1
				print("      krekels %d  raketten %d  zitplekken %d  larven %d  ophalen %s  neus-treffers %d" % [ncr,
					g.eproj.filter(func(p: Dictionary) -> bool: return String(p.get("kind", "")) == "rocket").size(),
					g.map.perches.size() if g.map != null else 0, g.loot.cats.size(), not g._fetch.is_empty(), g.weak_hits])
		if shots and t >= next_shot:
			next_shot += float(_sb_arg("swarmshotevery", "8"))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/swarm_%03d.png" % [dir, int(t)])
	print("KLAAR: t=%.0f golf %d kills %d lv %d hp %.0f (min %.0f) over=%s, gem. fps %.0f" % [t, g.wave, g.kills, g.lvl, g.hp, hp_min, g.over, frames / maxf(t, 0.01)])
	tree.quit()


## Real menu-to-level launch and several seconds of active rendering and physics.
func _town_launch_test() -> void:
	Sound.play_music_for("menu")
	show_survival()
	await get_tree().create_timer(2.0).timeout
	var button: Button = null
	for candidate in _current.find_children("*", "Button", true, false):
		if candidate.get_meta("survival_map", "") == "defend_town" and candidate.get_meta("survival_diff", -1) == 1:
			button = candidate
			break
	if button == null:
		push_error("TOWN LAUNCH TEST FAIL: Normal town button missing")
		get_tree().quit(1)
		return
	print("TOWN LAUNCH: pressing Normal")
	button.pressed.emit()
	print("TOWN LAUNCH: menu callback returned")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var sess := _current as FlightSession
	if sess == null or not sess.swarm is TownGame or sess.swarm.diff != 1:
		push_error("TOWN LAUNCH TEST FAIL: wrong session")
		get_tree().quit(1)
		return
	var hill := sess.swarm as TownGame
	if not hill.shop.root.visible or not hill.shop.starter or not get_tree().paused:
		push_error("HILL LAUNCH TEST FAIL: free starter choice not visible")
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.7,true).timeout
	var starter_button:Button=hill.shop.cards[0]
	var starter_pos:=starter_button.get_global_rect().get_center()
	var starter_motion:=InputEventMouseMotion.new()
	starter_motion.position=starter_pos
	get_viewport().push_input(starter_motion,true)
	for down in [true,false]:
		var starter_click:=InputEventMouseButton.new()
		starter_click.button_index=MOUSE_BUTTON_LEFT
		starter_click.position=starter_pos
		starter_click.pressed=down
		get_viewport().push_input(starter_click,true)
		await get_tree().process_frame
	if get_tree().paused or hill.start_defense!="rocket" or hill.defenses.size()!=1 or hill.wallet!=0:
		push_error("HILL LAUNCH TEST FAIL: starter rocket click did not build free defense")
		get_tree().quit(1)
		return
	await get_tree().create_timer(2.0).timeout
	print("TOWN LAUNCH: first rendered frames complete")
	sess.swarm.auto_pick = true
	sess.drone.armed = true
	await get_tree().create_timer(12.0).timeout
	if not sess.swarm.started or sess.swarm.enemies.is_empty():
		push_error("TOWN LAUNCH TEST FAIL: no active wave")
		get_tree().quit(1)
		return
	hill.dpos=hill.town.depot
	hill.collect_empire_coins(24)
	hill.open_shop()
	if not hill.shop.root.visible or not get_tree().paused:
		push_error("HILL LAUNCH TEST FAIL: merchant did not open")
		get_tree().quit(1)
		return
	await get_tree().create_timer(0.7,true).timeout
	var old_rank:=hill.empire_rank
	var old_wallet:=hill.wallet
	var shop_button:Button=null
	for card:Button in hill.shop.cards:
		if not card.disabled:
			shop_button=card
			break
	if shop_button==null:
		push_error("HILL LAUNCH TEST FAIL: no affordable card")
		get_tree().quit(1)
		return
	var motion:=InputEventMouseMotion.new()
	motion.position=shop_button.get_global_rect().get_center()
	get_viewport().push_input(motion,true)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=motion.position
		click.pressed=down
		get_viewport().push_input(click,true)
		await get_tree().process_frame
	if get_tree().paused or hill.empire_rank!=old_rank+1 or hill.wallet>=old_wallet:
		push_error("HILL LAUNCH TEST FAIL: merchant click did not complete purchase")
		get_tree().quit(1)
		return
	await get_tree().create_timer(1.0).timeout
	print("HILL LAUNCH TEST PASS: Normal menu, free starter rocket clicked, active rendering, wave started and merchant clicked")
	get_tree().quit(0)


## --town-test: verify King of the Hill economy, growth, terrain and real defense combat.
func _town_test() -> void:
	GameState.swarm_difficulty=1
	start_level("defend_town")
	var sess := _current as FlightSession
	var g := sess.swarm as TownGame
	if g==null:
		push_error("HILL TEST FAIL: mode missing")
		get_tree().quit(1)
		return
	g.set_process(false)
	g.started=true
	g.auto_pick=true
	g.rng.seed=42
	var failures:Array[String]=[]
	if not g.choose_start_defense("turret") or g.choose_start_defense("rocket") or g.wallet!=0 or g.defenses.size()!=1 or g.empire_rank!=1:
		failures.append("free starter defense must be a one-time choice")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var map:=g.town
	if map.empire_buildings!=0 or not is_instance_valid(map.key_root) or map.ground_y(Vector3.ZERO)<12*g.s:
		failures.append("start must be a lone key house on a hill")
	for stage in 5:
		map.show_integrity(1.0-float(stage)*0.20-0.01)
		if int(map.structures[map.key_structure].stage)!=stage:
			failures.append("key house missing damage stage %d"%stage)
	map.show_integrity(1.0)
	for sample:Vector2 in [Vector2(-45,0),Vector2(0,84),Vector2(map.river_x(4),4)]:
		var hit:=g.world_block(map.at(sample.x,sample.y,5),map.at(sample.x,sample.y,-4))
		if hit.is_empty() or absf(float(hit.position.y)-map.ground_y(hit.position))>1.0*g.s:
			failures.append("hill or river collider mismatch")
	var ant:=g.spawn_enemy("ant",map.at(14,-14))
	g.dmg_src="blaster"
	g._kill(ant)
	if g.loot.coins.is_empty() or g.orbs.is_empty():
		failures.append("enemy must drop XP and gold")
	else:
		g.dpos=g.loot.coins[0].p
		g.loot._update_coins(0.01)
		if g.wallet!=1: failures.append("gold pickup did not credit wallet")
	g.collect_empire_coins(23)
	if g.shop_offers.size()!=3: failures.append("24 gold did not unlock merchant")
	var old:=g.wallet
	var expensive: int=-1
	for i in g.shop_offers.size():
		if int(g.shop_offers[i].cost)>g.wallet: expensive=i
	if expensive<0 or g.resolve_shop(expensive): failures.append("unaffordable offer not blocked")
	if not g.resolve_shop(-1) or g.wallet!=old or g.empire_rank!=1:
		failures.append("skip did not preserve gold and size")
	g.collect_empire_coins(24)
	var affordable:int=-1
	for i in g.shop_offers.size():
		if int(g.shop_offers[i].cost)<=g.wallet:
			affordable=i
			break
	if affordable<0: failures.append("no affordable offer after saving")
	else:
		var cost:=int(g.shop_offers[affordable].cost)
		if not g.resolve_shop(affordable) or g.wallet!=48-cost or g.empire_rank!=2 or map.empire_buildings!=1:
			failures.append("purchase did not consume wallet and expand kingdom")
	var old_size:=g.perimeter()
	var old_threat:=g.threat()
	for id:String in ["rocket","turret","harpoon","cannon","mine"]:
		g._buy(id)
	if g.defenses.size()<5 or g.perimeter()<=old_size or g.threat()<=old_threat:
		failures.append("five weapon types or escalating footprint missing")
	for i in map.structures.size():
		if i==map.key_structure: continue
		var hp:=float(map.structures[i].max_hp)
		for stage in range(1,5):
			map.damage_structure(i,hp*0.201)
			if int(map.structures[i].stage)!=stage:
				failures.append("structure %d missing stage %d"%[i,stage])
		if map.structure_operational(i): failures.append("ruined structure remained operational")
	map.repair_structures(1.0)
	for bld:Dictionary in map.structures:
		if int(bld.stage)!=0: failures.append("repair did not restore structure")
	# A real friendly turret projectile must kill the enemy, produce gold, and count its source.
	var turret:Dictionary={}
	for d:Dictionary in g.defenses:
		if d.kind=="turret": turret=d; break
	if not turret.is_empty():
		var victim:=g.spawn_enemy("ant",g.ground_point((turret.position as Vector3)+Vector3.FORWARD*5*g.s))
		victim.hp=1; victim.entry_t=0; victim.visible=true
		g._fire_defense(turret,victim,20)
		g._update_defense_shots(2.0)
		if victim.hp>0 or int(g.kills_by.get("hill_turret",0))<1:
			failures.append("friendly turret did not deal actual damage")
	var flyer:=g.spawn_enemy("fly",map.at(50,0,4))
	flyer.hp=500; flyer.entry_t=0; flyer.visible=true
	var old_y:=flyer.position.y
	g._defense_blast(flyer.position,5*g.s,10,"rocket",4)
	if flyer.stun_t<=0 or flyer.hp>=500 or (flyer.air and flyer.position.y>=old_y): failures.append("rocket EMP effect failed")
	var victim2:=g.spawn_enemy("ant",map.at(52,0))
	victim2.hp=500; victim2.entry_t=0; victim2.visible=true
	var center:=map.at(50,0)
	var distance:=victim2.position.distance_to(center)
	g._defense_blast(center,7*g.s,10,"mine",4)
	if victim2.stun_t<=0 or victim2.position.distance_to(center)>=distance: failures.append("vortex mine failed to pull and stun")
	var b:=g.spawn_enemy("queen",map.at(0,-95))
	g.boss=b; g.boss_spawned=true
	var before:=g.empire_rank
	g._kill(b)
	if g.empire_rank!=before+1 or g.repair_t!=TownGame.REST_SECONDS or g.wave!=2:
		failures.append("boss did not expand empire and start rest")
	g.repair_t=0
	g.dpos=map.at(0,70,30)
	g.inv=0.0; g.hp=g.max_hp
	var mass:=g.drone.mass
	g.siege_bolt(g.dpos+Vector3.FORWARD*4*g.s,Vector3.BACK,5.0,true)
	g._update_eproj(0.16)
	if not is_equal_approx(g.drone.mass,mass*1.65): failures.append("enemy harpoon no longer changes weight")
	g._tick_siege_weight(5.1)
	if not is_equal_approx(g.drone.mass,mass): failures.append("harpoon reset failed")
	await get_tree().process_frame
	if failures.is_empty():
		print("HILL TEST PASS: free starter defense, five damage stages and repairs, terrain, coins, merchant, five defenses, turret damage, rocket EMP, vortex mine, empire growth, boss rest, harpoon weight")
		get_tree().quit(0)
	else:
		for f:String in failures: push_error("HILL TEST FAIL: "+f)
		get_tree().quit(1)

## --armytest: korte, deterministische mechaniek-test voor de insectenlegermodus.
## Independent regression test for animation and streamed nest spawns.
func _burrow_animation_test() -> void:
	start_level("swarm")
	var sess := _current as FlightSession
	var g := sess.swarm
	g.set_process(false)
	g.rng.seed = 827
	g.dpos = Vector3(0, 3, 0) * g.s
	g.cam_fwd = Vector3.FORWARD
	var failures: Array[String] = []
	var map := g.map
	var total := 0
	for ck: Vector2i in map.burrows:
		if not map.chunks.has(ck):
			failures.append("orphaned nest chunk")
		total += (map.burrows[ck] as Array).size()
	if total < 70:
		failures.append("too few visible burrows: %d" % total)
	var mouth := g._wave_burrow(Vector3(0, 0, -35) * g.s)
	if mouth == Vector3.INF:
		failures.append("no selectable nest near player")
	for kind: String in ["ant", "jumper", "fly", "brood_carrier", "baby_beetle", "flying_ant"]:
		var count := g.enemies.size()
		g._spawn_wave_enemy(kind, Vector3(0, 0, -35) * g.s)
		if g.enemies.size() != count + 1:
			failures.append("missing wave spawn: " + kind)
			continue
		var e: SwarmEnemy = g.enemies.back()
		if e.emergence_t <= 0.0 or e.visible or e.position.y >= 0.0 or e._emergence_mouth != mouth:
			failures.append("not emerging from visible nest: " + kind)
		g._rebuild_grid()
		if e in g.query(e.position, 4.0 * g.s):
			failures.append("buried insect in contact grid: " + kind)
		for i in 60:
			if e.emergence_t <= 0.0:
				break
			e.update(1.0 / 60.0, g)
		if e.emergence_t > 0.0 or not e.visible or (e.air and e.position.y < g.s) or (not e.air and absf(e.position.y) > 0.001):
			failures.append("incomplete ground exit: " + kind)
		if kind in ["ant", "jumper"]:
			e.state = 1
			e.vel = Vector3(0, 5, -4) * g.s
			var gait_before := e.gait
			for i in 12:
				e._animate(1.0 / 60.0)
			if e._jump_pose < 0.99 or e.gait != gait_before:
				failures.append("jump still walking: " + kind)
			for i in e.legs.size():
				if e.legs[i].mesh != e.leg_info[i].jump_meshes.back():
					failures.append("leg did not extend: " + kind)
			e.state = 0
			for i in 12:
				e._animate(1.0 / 60.0)
			if e.legs[0].mesh != e.leg_info[0].mesh:
				failures.append("did not return to walking: " + kind)
		if kind in ["brood_carrier", "baby_beetle", "flying_ant"]:
			var gait_before := e.gait
			e.anim = 0.0
			e._animate(1.0 / 60.0)
			var wing_before := e.wings[0].rotation.z
			e.anim = 0.02
			e._animate(1.0 / 60.0)
			if e.gait != gait_before or absf(e.wings[0].rotation.z - wing_before) < 0.2:
				failures.append("flight pose or wingbeat missing: " + kind)
			for i in e.legs.size():
				if e.legs[i].mesh != e.leg_info[i].flight_mesh:
					failures.append("leg did not tuck in flight: " + kind)
	# Stream well outside the original garden and recreate the original chunk.
	var first: Array = (map.burrows[Vector2i.ZERO] as Array).duplicate()
	map.update(Vector3(650, 0, 650) * g.s)
	if map.burrows.has(Vector2i.ZERO):
		failures.append("unloaded burrows were not removed")
	map.update(Vector3.ZERO)
	map._build_chunk(Vector2i.ZERO)
	if map.burrows[Vector2i.ZERO] != first:
		failures.append("burrow placement changed after streaming")
	print("BURROW TEST: %d visible nest mouths, six spawn/pose cases" % total)
	if failures.is_empty():
		print("BURROW TEST PASS")
	else:
		push_error("BURROW TEST FAIL: " + str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)


func _army_test() -> void:
	start_level("swarm")
	var sess := _current as FlightSession
	var g := sess.swarm
	g.set_process(false)
	g.started = true
	g.auto_pick = true
	g.rng.seed = 1907
	g.diff = 1
	g.wave = 2
	g.time = 80.0
	g.dpos = Vector3(0, 3, 0) * g.s
	g.cam_fwd = Vector3.FORWARD
	var failures: Array[String] = []
	if not g.insect_army_enabled():
		failures.append("garden army mode disabled")
	# Survival's combat text stays silent while the general HUD retains essential prompts.
	g.hud.show_message("FLIP BLAST!", Color.ORANGE, 0.8)
	g.hud.add_feed("STATIC ZAP")
	if not g.hud.minimal_combat_text or g.hud.message.text != "" or g.hud.feed.get_child_count() != 0:
		failures.append("insect survival still displays transient combat text")
	g.hud.show_message("Throttle down to arm", Color.WHITE, 0.0)
	if g.hud.message.text == "":
		failures.append("essential arming prompt suppressed")
	g.hud.show_message("WAVE 1", Color.WHITE, 1.0)
	if g.hud.message.text != "":
		failures.append("arming prompt persists into survival combat")

	# Echte omgeving: oude GI-setting kan geen dure GI/AO-passes meer activeren.
	var world_envs := sess.level.get_parent().find_children("*", "WorldEnvironment", true, false)
	if world_envs.is_empty():
		failures.append("world environment missing from GI regression test")
	for we: Node in world_envs:
		var environment: Environment = (we as WorldEnvironment).environment
		if environment != null and (environment.sdfgi_enabled or environment.ssil_enabled or environment.ssao_enabled):
			failures.append("GI or linked AO still enabled")
	var normal_cap := g._enemy_cap()
	var normal_rate := g._enemy_rate()
	var normal_hp := g._enemy_health_mult()
	var normal_damage := g._enemy_damage_mult()
	g.diff = 0
	if g._enemy_cap() >= normal_cap or g._enemy_rate() >= normal_rate or g._enemy_health_mult() >= normal_hp or g._enemy_damage_mult() >= normal_damage:
		failures.append("Easy survival difficulty is not gentler")
	g.diff = 1
	g.bosses_killed = 4
	if g._sniper_unlocked():
		failures.append("sniper unlocked before five boss kills")
	g.bosses_killed = 5
	if not g._sniper_unlocked():
		failures.append("sniper not unlocked after five boss kills")
	g.bosses_killed = 0
	# Echte physics-test: gekanteld en snel naar y=0, zonder gas en zonder reset.
	if not g.drone.garden_ground_bounce or sess.tricks.allow_trippy_spin:
		failures.append("garden ground-bounce or Trippy Spin restriction missing")
	g.drone.stick_override = {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
	g.drone.armed = true
	g.drone.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(100.0)), Vector3(0, 0.22, 0) * g.s)
	g.drone.linear_velocity = Vector3(2, -8, 0) * g.s
	var bounced := false
	var camera_clear := true
	for k in 9:
		await get_tree().physics_frame
		if g.drone.linear_velocity.y > 0.5 * g.s:
			bounced = true
		if g.drone.camera.global_position.y < 0.0:
			camera_clear = false
	if not bounced or not camera_clear or g.drone.global_position.y <= 0.0:
		failures.append("ground collision did not bounce above the camera plane")
	await get_tree().process_frame
	g.drone.global_transform = sess.level.spawn_transform
	g.drone.linear_velocity = Vector3.ZERO
	g.drone.angular_velocity = Vector3.ZERO
	g.drone.recovering = 0.0
	g.drone.armed = false
	g.drone.stick_override.clear()
	g.hp = g.max_hp
	g.inv = 0.0
	g.dpos = Vector3(0, 3, 0) * g.s
	# Geen oude Spin Storm-trigger of trick-event meer in de tuin; andere modi behouden het.
	g.abilities["spin_storm"] = 1
	var old_tricks := g.tricks_done
	g._on_trick("Trippy Spin", 0)
	g._fire_ability("spin_storm")
	var old_entries := sess.combo.entries.size()
	sess.tricks._give("Trippy Spin")
	if g.storm_t > 0.0 or g.tricks_done != old_tricks or sess.combo.entries.size() != old_entries or SwarmUpgrades.ability_available("spin_storm", true) or not SwarmUpgrades.ability_available("spin_storm", false):
		failures.append("Trippy Spin still activates in insect Survival")
	g.abilities.erase("spin_storm")
	# Mierentoren: dezelfde eenheid en zweepaanval, zichtbaar laag voor laag opgebouwd.
	var tower := g.spawn_enemy("ant_tower", Vector3.ZERO) as SwarmWorm
	if tower == null or tower.kind != "ant_tower" or tower.display_name() != "Ant Tower":
		failures.append("ant tower spawn or label incorrect")
	else:
		tower.visible = true
		tower.state = 1
		tower.timer = 1.2
		tower.rise = 0.5
		tower._pose()
		var count := 0
		for ant: MeshInstance3D in tower.segs:
			if ant.visible:
				count += 1
		if tower.segs.size() != SwarmWorm.SEG or count != SwarmWorm.SEG / 2 or tower.segs[0].mesh.get_surface_count() < 1:
			failures.append("ant tower did not assemble from individual ant meshes")
		tower.rise = 1.0
		tower.bend = 1.0
		tower._pose()
		var tower_pts := tower._seg_points()
		if not tower.segs.back().visible or tower.segs.back().position.distance_to(tower_pts.back() - tower.position) > 0.01 * g.s:
			failures.append("ant tower pose did not follow original whip")
		var hp_before_tower := g.hp
		var dmg_before_tower := g.dmg_taken
		var old_dpos := g.dpos
		g.drone.linear_velocity = Vector3.ZERO
		g.dpos = tower_pts[SwarmWorm.SEG - 2]
		tower._check_hit(g)
		if not tower._hit_done or not is_equal_approx(hp_before_tower - g.hp, tower.dmg) or g.drone.linear_velocity.y >= -2.0 * g.s:
			failures.append("ant tower did not preserve whip damage and downward knockback")
		g.hp = hp_before_tower
		g.dmg_taken = dmg_before_tower
		g.inv = 0.0
		g.hurt_flash = 0.0
		g.dpos = old_dpos
		g.drone.linear_velocity = Vector3.ZERO
		tower.state = 3
		tower.timer = 0.001
		tower.update(0.01, g)
		var fallen := g.enemies.filter(func(e: SwarmEnemy) -> bool: return e.kind == "ant" and e.state == 1)
		if not tower.is_queued_for_deletion() or fallen.size() != SwarmWorm.SEG:
			failures.append("ant tower did not fall apart into actual ants")
		for ant: SwarmEnemy in fallen:
			# Prevent a new attack jump during the landing assertion.
			ant.timer = 5.0
			for j in 35:
				ant.update(0.05, g)
			if ant.state != 0 or ant.position.y > 0.2 * g.s:
				failures.append("disassembled ant failed to land and resume AI")
			g.enemies.erase(ant)
			ant.queue_free()
	g.wave = 3
	g._spawn_army_squad(190)
	g._spawn_army_squad(190)
	var elite: SwarmEnemy = null
	var air_count := 0
	for e: SwarmEnemy in g.enemies:
		if e.kind == "rocket_beetle":
			elite = e
		if e.air and e.formation_active:
			air_count += 1
	if g._army_squads.size() != 2 or air_count < 4:
		failures.append("missing infantry/air formations")
	if elite == null or elite.boss or elite.max_hp < 25.0:
		failures.append("elite must be a tough ordinary unit")
	else:
		# Laat werkelijk gespawnde leden lopen en aanvallen; zet de formatie niet handmatig uit.
		var old := elite.position
		var initial: Dictionary = {}
		var rocket_while_marching := false
		var ranged_while_marching := false
		for e: SwarmEnemy in g.enemies:
			initial[e] = e.position
			e.timer = 0.1
		for frame in 420:
			var dt := 1.0 / 60.0
			g._update_army_squads(dt)
			for e: SwarmEnemy in g.enemies.duplicate():
				var count := g.eproj.size()
				e.update(dt, g)
				if e.formation_active and g.eproj.size() > count:
					if e.kind == "rocket_beetle":
						rocket_while_marching = true
					elif e.kind == "spitter":
						ranged_while_marching = true
			if frame == 179:
				for e: SwarmEnemy in initial:
					if e.position.distance_to(initial[e]) < 0.8 * g.s:
						failures.append("stationary squad member: " + e.kind)
		if elite.position.distance_to(old) < 2.0 * g.s:
			failures.append("elite did not move")
		if not rocket_while_marching or g.eproj.filter(func(p: Dictionary) -> bool: return p.get("what", "") == "elite beetle rocket").size() < 2:
			failures.append("elite did not fire a salvo while marching")
		if not ranged_while_marching:
			failures.append("ranged escorts did not fire while marching")
		if not g._army_squads.is_empty() or elite.formation_active:
			failures.append("formation did not release to attacking AI")
	g._spawn_aa_site()
	if g._aa_sites.is_empty():
		failures.append("no AA construction")
	else:
		var entry: Dictionary = g._aa_sites[0]
		var site: SwarmEnemy = entry.site
		if site.construction_progress >= 1.0 or not site.anchored or site.boss:
			failures.append("AA must begin unfinished and non-boss")
		for worker: Dictionary in entry.workers:
			var e: SwarmEnemy = worker.e
			e.position = e.formation_target
		for i in 6:
			g._update_aa_sites(1.0)
		if site.construction_progress < 1.0 or not g._aa_sites.is_empty():
			failures.append("workers did not finish cannon")
		else:
			site.timer = 0.0
			site.update(0.05, g)
			site.update(0.8, g)
			if not g.eproj.any(func(p: Dictionary) -> bool: return p.get("what", "") == "twig AA cannon"):
				failures.append("finished AA did not fire")
	g.dpos.x += 60.0 * g.s
	g._spawn_aa_site()
	if g._aa_sites.is_empty():
		failures.append("second AA construction missing")
	else:
		var entry: Dictionary = g._aa_sites[0]
		var unfinished: SwarmEnemy = entry.site
		for worker: Dictionary in entry.workers:
			var e: SwarmEnemy = worker.e
			g.damage_direct(e, e.hp + 1.0, g.dpos)
		g._update_aa_sites(0.1)
		if not unfinished.is_queued_for_deletion():
			failures.append("killing all engineers did not stop construction")
	g.dpos = Vector3(0, 3, 0) * g.s
	g._on_trick("Barrel Roll", 0)
	g.gain_xp(1)
	if g.shield_pool > 0.0 or g._roll_xp_t > 0.0 or g.vacuum_t <= 0.0:
		failures.append("roll without talent should only vacuum XP")
	g.abilities["roll_shield"] = 1
	g._on_trick("Barrel Roll", 0)
	g.gain_xp(2)
	if g.shield_pool < 13.0:
		failures.append("Roll Shield talent or XP charging failed")
	g.shield_t = 0.0
	g.shield_pool = 0.0
	g._roll_xp_t = 0.0
	# Ook een oud of direct geïnjecteerd talent mag bij een backflip geen schild geven.
	g.abilities["flip_shield"] = 1
	g._fire_ability("flip_shield")
	g._ability_trick("Back Flip")
	if g.shield_pool > 0.0 or g.shield_t > 0.0 or not g._ab_pending.is_empty():
		failures.append("legacy backflip shield can still activate in insects")
	for lv: int in range(1, 4):
		if float(SwarmUpgrades.ability_stats("backdraft", lv).dmg) != [35.0, 65.0, 105.0][lv - 1]:
			failures.append("Static damage progression incorrect")
	if SwarmUpgrades.src_name("backdraft") != "Static" or SwarmUpgrades.src_name("roll_shield") != "Roll Shield Burst":
		failures.append("Static and Roll Shield Burst statistics labels incorrect")
	g.abilities["backdraft"] = 1
	var target := g.spawn_enemy("rocket_beetle", Vector3(6, 0, -3) * g.s)
	target.hp = 500.0
	target.max_hp = 500.0
	var nearby := g.spawn_enemy("ant", Vector3(1, 0, -1) * g.s)
	var nearby_hp := nearby.hp
	var target_hp := target.hp
	var far := g.spawn_enemy("queen", Vector3(40, 0, 0) * g.s)
	far.hp = 1500.0
	far.max_hp = far.hp
	g.drone.angular_velocity = Vector3.ZERO
	var static_dmg_before := float(g.dmg_by.get("backdraft", 0.0))
	var roll_dmg_before := float(g.dmg_by.get("roll_shield", 0.0))
	g._ability_trick("Back Flip")
	g._update_abilities(0.31)
	if float(g.dmg_by.get("backdraft", 0.0)) <= static_dmg_before or float(g.dmg_by.get("roll_shield", 0.0)) != roll_dmg_before:
		failures.append("Static damage credited to incorrect source")
	g.abilities.erase("flip_shield")
	if target.hp >= target_hp or target.stun_t <= 0.0 or nearby.hp != nearby_hp or far.hp != 1500.0 or g.shield_pool != 0.0 or g.static_charge_t > 0.0:
		failures.append("Static did not zap/stun strongest nearby enemy only, or granted shield")
	g.damage_direct(target, target.hp + 1.0, g.dpos)
	if g.blood_marks.is_empty() or not g.debris.any(func(d: Dictionary) -> bool: return bool(d.get("blood", false))):
		failures.append("green blood FX missing")
	if SwarmUpgrades.ability_available("flip_shield", true) or not SwarmUpgrades.ability_available("roll_shield", true) or SwarmUpgrades.ability_available("backdraft", false):
		failures.append("ability pools are mixed across modes")
	# Een backflip zonder doel bewaart kort lading, en ontlaadt precies één keer.
	for e: SwarmEnemy in g.enemies:
		e.queue_free()
	g.enemies.clear()
	g._fire_ability("backdraft")
	if g.static_charge_t <= 0.0:
		failures.append("Static did not hold charge without a target")
	var late := g.spawn_enemy("fly", g.dpos + Vector3(2, 0, 0) * g.s)
	late.hp = 200.0
	late.max_hp = 200.0
	g._update_static(0.2)
	var late_hp := late.hp
	g._update_static(0.2)
	if late_hp >= 200.0 or late.hp != late_hp or g.static_charge_t > 0.0:
		failures.append("Static held charge did not zap exactly once")
	late.queue_free()
	g.enemies.clear()
	# De echte Pulslaser: groot doelcentrum net buiten het vierkant mag niet locken.
	g.cam_pos = Vector3(0, 5, 0) * g.s
	g.cam_fwd = Vector3.FORWARD
	g.drone.camera.global_transform = Transform3D(Basis.IDENTITY, g.cam_pos)
	var half := deg_to_rad(g.aim_box_deg())
	var edge := tan(half) * 12.0 * g.s
	var aim_bug := g.spawn_enemy("fly", g.cam_pos + Vector3(0, 0, -12.0 * g.s))
	aim_bug.radius = 2.0 * g.s # zelfs grote insecten vergroten de lock-zone niet
	aim_bug.position = g.cam_pos + Vector3(edge * 1.08, -aim_bug.radius * 0.3, -12.0 * g.s)
	g.weapons = {"blaster": 1}
	g.cds.clear()
	g.proj.clear()
	g._weapons(0.2)
	if g.aim_target != null or g.proj.is_empty() or (g.proj[0].v as Vector3).normalized().dot(Vector3.FORWARD) < 0.999:
		failures.append("blaster locked outside horizontal reticle")
	aim_bug.position = g.cam_pos + Vector3(0, edge * 1.08 - aim_bug.radius * 0.3, -12.0 * g.s)
	if g.find_target_box(g.cam_pos, Basis.IDENTITY, half, 40.0 * g.s) != null:
		failures.append("blaster locked outside vertical reticle")
	aim_bug.position = g.cam_pos + Vector3(edge * 0.90, -aim_bug.radius * 0.3, -12.0 * g.s)
	aim_bug.vel = Vector3.RIGHT * 18.0 * g.s
	g.cds.clear()
	g.proj.clear()
	g._weapons(0.2)
	if g.aim_target != aim_bug or g.proj.is_empty():
		failures.append("blaster did not lock inside reticle")
	else:
		var shot: Vector3 = g.proj[0].v
		if absf(shot.x / -shot.z) > tan(half) + 0.001:
			failures.append("lead exceeded lock box")
	# Central-only boss lock, actual laser hit and exactly 50% burn.
	for e: SwarmEnemy in g.enemies:
		e.queue_free()
	g.enemies.clear()
	g.proj.clear()
	g.dpos = Vector3(0, 5, 0) * g.s
	g.cam_pos = g.dpos
	g.cam_fwd = Vector3.FORWARD
	var boss_test := g.spawn_enemy("queen", Vector3(0, 0, 18) * g.s)
	g.boss = boss_test
	boss_test.hp = 5000.0
	boss_test.max_hp = boss_test.hp
	g.perks["burning_beam"] = true
	g.weapons = {"beam": 1}
	var aim_deg := float(SwarmUpgrades.stats("beam", 1).aim)
	if g._beam_pick(32.0 * g.s, aim_deg) != null or g._beam_holds(boss_test, 32.0 * g.s, aim_deg):
		failures.append("Sweep Laser locked boss behind camera")
	boss_test.position = g.cam_pos + Vector3(8, 0, -18) * g.s - Vector3.UP * boss_test.radius * 0.4
	if g._beam_pick(32.0 * g.s, aim_deg) != null:
		failures.append("Sweep Laser locked boss outside central circle")
	g.beam_target = boss_test
	g.beam_t = 0.5
	g._sweep_beam(0.1, SwarmUpgrades.stats("beam", 1), Vector3.UP)
	if g.beam_t != 0.0 or g.beam_target != null:
		failures.append("Sweep Laser kept firing outside the central circle")
	boss_test.position = g.cam_pos + Vector3(0, 0, -18) * g.s - Vector3.UP * boss_test.radius * 0.4
	if g._beam_pick(32.0 * g.s, aim_deg) != boss_test or not g._beam_holds(boss_test, 32.0 * g.s, aim_deg):
		failures.append("Sweep Laser did not prioritize boss inside central circle")
	g.beam_target = boss_test
	g.beam_t = 1.0
	g._beam_tick = 0.0
	g.dmg_src = "beam"
	var hp0 := boss_test.hp
	g._sweep_beam(0.1, SwarmUpgrades.stats("beam", 1), Vector3.UP)
	var dealt := hp0 - boss_test.hp
	if dealt < 9.5 or g.burns.size() != 1 or boss_test.weapon_heat <= 0.0:
		failures.append("boss laser damage/heat/burn missing")
	for k in 12:
		g._update_burns(0.25)
	if absf((hp0 - boss_test.hp) - dealt * 1.5) > 0.02 or not g.burns.is_empty():
		failures.append("Scorched Earth not exact 50% of actual laser damage")
	# Lv 3 heeft dezelfde directe DPS; voegt 50% van de werkelijke hit pas daarna toe.
	var beam1 := SwarmUpgrades.stats("beam", 1)
	var beam3 := SwarmUpgrades.stats("beam", 3)
	if beam3.dps != beam1.dps or beam3.burn != 0.5:
		failures.append("Sweep Laser rank 3 still boosts direct damage")
	g.weapons = {"beam": 3}
	g.perks.erase("burning_beam")
	var rankhp := boss_test.hp
	g.damage_direct(boss_test, 10.0, g.dpos)
	var rankhit := rankhp - boss_test.hp
	for k in 12:
		g._update_burns(0.25)
	if absf((rankhp - boss_test.hp) - rankhit * 1.5) > 0.02:
		failures.append("rank 3 laser is not 50% extra DOT without perk")
	g.perks["burning_beam"] = true
	rankhp = boss_test.hp
	g.damage_direct(boss_test, 10.0, g.dpos)
	rankhit = rankhp - boss_test.hp
	for k in 12:
		g._update_burns(0.25)
	if absf((rankhp - boss_test.hp) - rankhit * 2.0) > 0.02:
		failures.append("rank 3 burn and Scorched Earth do not stack")
	g.weapons = {"beam": 1}
	boss_test.position = Vector3(0, 0, 18) * g.s
	# De actieve straal schakelt na een kill over op een vijand bij de oorspronkelijke lock,
	# niet op een sterkere vijand die verder weg is of op een baas buiten die groep.
	var anchor := Vector3(0, 5, -12) * g.s
	var first := g.spawn_enemy("fly", anchor)
	var near := g.spawn_enemy("fly", anchor + Vector3(1.7, 0, 0) * g.s)
	var off_center := g.spawn_enemy("fly", anchor + Vector3(4, 0, 0) * g.s)
	var cluster_far := g.spawn_enemy("fly", anchor + Vector3(0, 0, -15) * g.s)
	near.hp = 100.0
	near.max_hp = 100.0
	cluster_far.hp = 1000.0
	cluster_far.max_hp = 1000.0
	g.beam_target = first
	g.beam_cluster_anchor = anchor
	g.beam_point = anchor
	g.beam_trace_point = anchor
	g.beam_sweep_from = Vector3.INF
	g.beam_t = 0.8
	g.enemies.erase(first)
	first.queue_free()
	g._beam_tick = 0.0
	g._sweep_beam(0.1, SwarmUpgrades.stats("beam", 1), Vector3.UP)
	var aim_after_step := g.beam_point
	if g.beam_target != near or aim_after_step.distance_to(anchor) < 0.1 * g.s or aim_after_step.distance_to(near.position) < 0.1 * g.s or cluster_far.hp != 1000.0 or g.beam_cluster_anchor != anchor:
		failures.append("Sweep Laser snapped or did not sweep toward local target")
	for k in 4:
		g._sweep_beam(0.06, SwarmUpgrades.stats("beam", 1), Vector3.UP)
	if near.hp >= 100.0 or g.beam_point.distance_to(near.position) > near.radius or cluster_far.hp != 1000.0:
		failures.append("Sweep Laser did not finish stroke / damage cluster")
	var visual_count := g.bolts.filter(func(b: Dictionary) -> bool: return bool(b.get("sweep_visual", false))).size()
	if visual_count != 1:
		failures.append("Sweep Laser created multiple stale visual beams")
	g.enemies.erase(near)
	near.queue_free()
	g.burns.clear()
	g._sweep_beam(0.1, SwarmUpgrades.stats("beam", 1), Vector3.UP)
	if g.beam_t != 0.0 or g.beam_target != null:
		failures.append("Sweep Laser jumped outside original enemy cluster")
	g.enemies.erase(cluster_far)
	cluster_far.queue_free()
	g.enemies.erase(off_center)
	off_center.queue_free()
	# Echte homing-projectielen moeten beide dezelfde baas raken en verdoven.
	g.weapons = {"missiles": 1}
	g.proj.clear()
	g.dmg_src = "missiles"
	g._launch_salvo(SwarmUpgrades.stats("missiles", 1))
	if g.proj.size() != 2 or g.proj[0].target != boss_test or g.proj[1].target != boss_test:
		failures.append("missiles did not auto-target boss")
	# Maak de bestaande all-hit/stun-test deterministisch ondanks de nieuwe miskans.
	for missile: Dictionary in g.proj:
		missile.will_miss = false
	g._render()
	if g.mm_rocket.multimesh.visible_instance_count < 2 or g.mm_rocket_flame.multimesh.visible_instance_count < 2:
		failures.append("missile models or flame instances missing")
	var cold := g._missile_damage({dmg = 8.0, heat = 0.0}, null)
	var hot := g._missile_damage({dmg = 8.0, heat = 1.0}, null)
	if hot < cold * 1.59:
		failures.append("heat did not boost missile damage")
	var missiles_hp0 := boss_test.hp
	g._rebuild_grid()
	for k in 360:
		g._update_proj(1.0 / 60.0)
		if g.proj.is_empty():
			break
	if boss_test.stun_t < 2.0 or boss_test.hp >= missiles_hp0 or not g.missile_salvos.is_empty():
		failures.append("real full missile salvo did not hit/stun")
	boss_test.stun_t = 0.0
	boss_test.missile_stun_lockout = 0.0
	# Werkelijk afbuigende raketten met 1 misser: geen stun, zelfs niet bij goede overige treffer.
	g._launch_salvo(SwarmUpgrades.stats("missiles", 1))
	g.proj[0].will_miss = false
	g.proj[1].will_miss = true
	var miss_hp := boss_test.hp
	var miss_point: Vector3 = g.proj[1].miss_point
	if miss_point.distance_to(boss_test.position) <= boss_test.radius + float(g.proj[1].blast):
		failures.append("missile miss path still aims within boss blast radius")
	for k in 540:
		g._update_proj(1.0 / 60.0)
		if g.proj.is_empty():
			break
	if boss_test.stun_t > 0.0 or boss_test.hp >= miss_hp or not g.missile_salvos.is_empty():
		failures.append("one diverted missile did not fail the full salvo")
	g.proj.clear()
	# Zelfs een geforceerde impact van een misser kan geen schade op de baas achterlaten.
	g._launch_salvo(SwarmUpgrades.stats("missiles", 1))
	miss_hp = boss_test.hp
	for missile: Dictionary in g.proj:
		missile.will_miss = true
		g._missile_impact(missile, boss_test.position, boss_test)
	if boss_test.hp != miss_hp or boss_test.stun_t > 0.0 or not g.missile_salvos.is_empty():
		failures.append("diverted missiles caused damage or stun")
	g.proj.clear()
	# Seeded sample van daadwerkelijk gelanceerde raketten, niet van een losse kansfunctie.
	var old_rng := g.rng.state
	g.rng.seed = 43021
	var missed_count := 0
	for k in 40:
		g._launch_salvo(SwarmUpgrades.stats("missiles", 5))
		for missile: Dictionary in g.proj:
			if bool(missile.will_miss):
				missed_count += 1
		g.proj.clear()
		g.missile_salvos.clear()
	g.rng.state = old_rng
	if not is_equal_approx(g.MISSILE_MISS_CHANCE, 0.20) or missed_count < 22 or missed_count > 58:
		failures.append("20% missile miss roll not reflected in actual salvos: %d/200" % missed_count)
	# Een max-level heet salvo, zelfs met power en crits, mag een volle baas niet one-shotten.
	boss_test.hp = 200.0
	boss_test.max_hp = 200.0
	g.perks["heat_seekers"] = true
	var saved_passives := g.passives.duplicate()
	g.passives["power"] = 5
	g.passives["crit"] = 5
	g._launch_salvo(SwarmUpgrades.stats("missiles", 5))
	for missile: Dictionary in g.proj:
		missile.heat = 1.0
		missile.will_miss = false
		g._missile_impact(missile, boss_test.position, boss_test)
	if absf(boss_test.hp - 120.0) > 0.01 or boss_test.stun_t <= 0.0 or not g.missile_salvos.is_empty():
		failures.append("max-level missile salvo damage cap/stun failed")
	g.passives = saved_passives
	g.perks.erase("heat_seekers")
	g.proj.clear()
	g.enemies.erase(boss_test)
	boss_test.queue_free()
	g.boss = null
	# Het schild laadt uitsluitend uit echte kills en ontlaadt op exact breken.
	g.weapons = {"blades": 1}
	g.dmg_src = "blaster"
	g.pulse_rings.clear()
	for k in 16:
		var bug := g.spawn_enemy("ant", Vector3(3, 0, 0) * g.s)
		g.damage_direct(bug, 100.0, g.dpos)
	if g.overcharge_pool != 10.0 or g.overcharge_kills != 0 or not is_equal_approx(g.overcharge_t, 5.0) or SwarmUpgrades.WEAPONS.has("overload"):
		failures.append("Overcharge kill threshold, shield, 5s timer or replacement failed")
	if g.pulse_rings.size() != 2 or g.overcharge_souls.size() != 16:
		failures.append("Overcharge shield charge animation or souls missing")
	g._render()
	if g.mm_souls.multimesh.visible_instance_count != 16:
		failures.append("Overcharge souls not rendered")
	g._update_fx(0.8)
	if not g.pulse_rings.is_empty():
		failures.append("Overcharge charge rings did not expire")
	for k in 5:
		g.spawn_enemy("ant", Vector3(k - 2, 0, -3) * g.s)
	var old_kills := g.kills
	g.inv = 0.0
	g.shield_pool = 0.0
	g.shield_t = 0.0
	g.oshield = 0.0
	g.hurt(10.0, "test")
	if g.overcharge_pool != 0.0 or g.kills - old_kills < 5 or g.overcharge_kills != 0:
		failures.append("Overcharge shield break/chain/recharge failed")
	# Eén korte impactring plus vijf explosieringen.
	if g.pulse_rings.size() != 6 or g.overcharge_t != 0.0 or g.overcharge_burst_t <= 0.0:
		failures.append("Overcharge shield break shockwaves/timer missing")
	else:
		var outer: Dictionary = g.pulse_rings[1]
		var col: Color = outer.col
		if col.b <= col.r or col.r <= col.g or not is_equal_approx(float(outer.r1), float(g.overcharge_stats().reach) * g.s * 1.12):
			failures.append("Overcharge ring is not purple or does not expand to its reach")
		g._update_fx(0.15)
		g._render()
		if g.mm_pulse_core.multimesh.visible_instance_count < 2:
			failures.append("Overcharge ring and delayed echo not rendered")
		g._update_fx(1.0)
		if not g.pulse_rings.is_empty():
			failures.append("Overcharge discharge animation never expired")
	# Schild dat nooit geraakt wordt moet na precies 5 actieve seconden eenmalig ontladen.
	g.overcharge_kills = 0
	g.overcharge_pool = 0.0
	g.dmg_src = "blaster"
	for k in 16:
		var bug := g.spawn_enemy("ant", Vector3(3, 0, 0) * g.s)
		g.damage_direct(bug, 100.0, g.dpos)
	var timeout_target := g.spawn_enemy("fly", g.dpos + Vector3(2, 0, 0) * g.s)
	timeout_target.hp = 150.0
	timeout_target.max_hp = 150.0
	g._update_overcharge(2.4)
	if g.overcharge_warning():
		failures.append("Overcharge warning started before half of shield time")
	g._update_overcharge(0.11)
	if not g.overcharge_warning():
		failures.append("Overcharge warning not active at half shield time")
	g._update_overcharge(2.39)
	if g.overcharge_pool <= 0.0 or g.overcharge_t <= 0.0 or timeout_target.hp != 150.0:
		failures.append("Overcharge shield expired too early")
	g._update_overcharge(0.11)
	var timeout_hp := timeout_target.hp
	if g.overcharge_pool != 0.0 or g.overcharge_t != 0.0 or timeout_hp >= 150.0 or g.overcharge_burst_t <= 0.0:
		failures.append("Overcharge timeout did not discharge")
	g._update_overcharge(0.1)
	if timeout_target.hp != timeout_hp:
		failures.append("Overcharge timeout discharged more than once")
	g.enemies.erase(timeout_target)
	timeout_target.queue_free()
	g._update_fx(1.0)
	if not is_equal_approx(float(SwarmUpgrades.stats("cryo", 1).lure), 4.5):
		failures.append("mine pull radius is not half")
	# Permanente boemerangbaan en echte raakschade.
	g.weapons = {"disc": 1}
	g.dmg_src = "disc"
	g._disc_angle = 0.0
	g._disc_orbit(0.0, SwarmUpgrades.stats("disc", 1))
	var minor := (g.orbit_discs[0].p as Vector3).distance_to(g.dpos)
	g._disc_angle = PI * 0.5
	g._disc_orbit(0.0, SwarmUpgrades.stats("disc", 1))
	var major := (g.orbit_discs[0].p as Vector3).distance_to(g.dpos)
	if g.orbit_discs.size() != 2 or minor < 4.0 * g.s or major < 8.0 * g.s or major < minor * 1.8:
		failures.append("boomerangs do not follow the extended elliptical orbit")
	var orbit_target := g.spawn_enemy("fly", g.orbit_discs[0].p)
	orbit_target.hp = 100.0
	orbit_target.max_hp = 100.0
	g._rebuild_grid()
	g.time += 1.0 / 60.0
	g._disc_orbit(1.0 / 60.0, SwarmUpgrades.stats("disc", 1))
	if orbit_target.hp > 80.01:
		failures.append("orbit boomerang hit too weak or missing")
	g._disc_orbit(1.0 / 60.0, SwarmUpgrades.stats("disc", 5))
	if g.orbit_discs.size() != 6:
		failures.append("max rank does not create six boomerangs")
	# De Shockwave-indicator volgt de echte cooldown en flitst bij elke daadwerkelijke pulse.
	g.weapons = {"nova": 1}
	g.cds.clear()
	g._weapons(0.001)
	if g.pulse_rings.size() != 3 or g.nova_burst_t <= 0.0:
		failures.append("Shockwave did not create its purple circular pulse")
	var pulse_sfx := Sound.stream("shockwave") as AudioStreamWAV
	var sfx_played := Sound._players.any(func(player: AudioStreamPlayer) -> bool: return player.stream == pulse_sfx)
	if pulse_sfx == null or pulse_sfx.get_length() < 0.19 or pulse_sfx.get_length() > 0.26 or not sfx_played:
		failures.append("Shockwave short pulse sound not generated/played")
	var interval := float(SwarmUpgrades.stats("nova", 1).interval)
	if g.nova_flash_t <= 0.0 or g.shockwave_charge() > 0.01:
		failures.append("Shockwave did not fire/reset on full charge")
	g.nova_flash_t = 0.0
	g._weapons(interval * 0.5 / g._mult_rate())
	if absf(g.shockwave_charge() - 0.5) > 0.01 or g.nova_flash_t > 0.0:
		failures.append("Shockwave charge does not match cooldown")
	g._weapons(interval * 0.51 / g._mult_rate())
	if g.nova_flash_t <= 0.0 or g.shockwave_charge() > 0.02:
		failures.append("Shockwave did not flash/fire when charge filled")
	# Seeker locks onto an incoming bolt, fires a real projectile, and destroys it without damage to the drone.
	g.weapons = {"smart": 1}
	g.cds.clear()
	g.proj.clear()
	g.eproj.clear()
	g.dvel = Vector3.ZERO
	var from := g.cam_pos + g.cam_fwd * 8.0 * g.s
	g.enemy_shot(from, -g.cam_fwd * 10.0 * g.s, 10.0, 0.2 * g.s)
	g._weapons(0.001)
	if g.smart_projectile_targets.size() != 1 or g.proj.is_empty() or not g.proj.back().has("intercept"):
		failures.append("Seeker did not prioritize the incoming projectile")
	for k in 16:
		g._update_proj(1.0 / 60.0)
		g._update_eproj(1.0 / 60.0)
		if g.eproj.is_empty():
			break
	if not g.eproj.is_empty():
		failures.append("Seeker shot did not intercept the incoming projectile")
	g.eproj.clear()
	# Een snelle vlucht dwars door een gifbel moet raken, ook als beide eindpunten erbuiten liggen.
	g.shield_t = 0.0
	g.shield_pool = 0.0
	g.oshield = 0.0
	g.overcharge_pool = 0.0
	g.inv = 0.0
	g.hp = g.max_hp
	g.acid_t = 0.0
	g._bubble_prev_dpos = Vector3.INF
	var bubble_base := Vector3(0, 3, 0) * g.s
	g._spawn_bubble(bubble_base)
	var bubble: Dictionary = g.acid_bubbles.back()
	bubble.grow = 1.0
	bubble.y = 2.0 * g.s
	bubble.r = 0.65 * g.s
	bubble.h = 10.0 * g.s
	g.dpos = bubble_base + Vector3(-5, 2.65, 0) * g.s
	g._update_bubbles(0.0)
	g.dpos = bubble_base + Vector3(5, 2.65, 0) * g.s
	var bubble_hp := g.hp
	g._update_bubbles(0.016)
	if g.acid_bubbles.has(bubble) or absf(g.hp - (bubble_hp - 8.0)) > 0.01 or g.acid_t <= 0.0:
		failures.append("fast poison bubble collision did not explode/damage")
	g._update_pools(0.5)
	if g.hp >= bubble_hp - 8.0:
		failures.append("poison bubble did not apply damage over time")
	# Nieuwe legerconstructies, elites en evoluties testen met geïsoleerde doelen.
	for e: SwarmEnemy in g.enemies:
		e.queue_free()
	g.enemies.clear()
	g._army_squads.clear()
	g._aa_sites.clear()
	g._shield_guards.clear()
	g.passives.clear()
	g.specials.clear()
	g.burns.clear()
	g.proj.clear()
	g.eproj.clear()
	g.wave = 3
	g.dpos = Vector3(0, 0.6, 0) * g.s
	var guard := g.spawn_enemy("shield_ant", Vector3(0, 0, -2) * g.s)
	var protected := g.spawn_enemy("ant", Vector3(0, 0, -4) * g.s)
	if guard.leaf_shield == null or g._shield_wall_factor(protected, g.dpos, "blaster") != 0.25:
		failures.append("Shield Wall did not protect troops behind leaf")
	guard.stun_t = 1.0
	if g._shield_wall_factor(protected, g.dpos, "blaster") != 1.0:
		failures.append("stunned shield guard still blocks")
	g._spawn_aa_site("ant_catapult")
	var cat := g._aa_sites.back().site as SwarmEnemy
	cat.state = 1
	cat.timer2 = 0.0
	cat._catapult(0.1, g, g.dpos, 15.0 * g.s)
	if cat.kind != "ant_catapult" or cat.cannon_pivot == null or g.eproj.size() != 0:
		failures.append("catapult construction fired early or missing model")
	cat.set_construction_progress(1.0)
	cat._catapult(0.1, g, g.dpos, 15.0 * g.s)
	if not g.eproj.any(func(a: Dictionary) -> bool: return a.get("kind") == "seed"):
		failures.append("catapult did not lob explosive seed")
	var brood_carrier := g.spawn_enemy("brood_carrier", Vector3(0, 6, -18) * g.s)
	brood_carrier.state = 1
	brood_carrier.timer2 = 0.0
	brood_carrier._brood_attack(g, 18.0 * g.s)
	var babies := 0
	for e: SwarmEnemy in g.enemies:
		if e.kind == "baby_beetle" and e.formation_active and e.air:
			babies += 1
	if babies != 5 or brood_carrier.boss or brood_carrier.wings.size() != 2:
		failures.append("Brood Carrier did not deploy flying V formation")
	var sniper := g._spawn_perched("sniper_spider", {p = Vector3(7, 5, -12) * g.s, n = Vector3.RIGHT, t = Vector3.UP})
	sniper.timer = 0.0
	sniper._sniper_spider(g, g.dpos, 15.0 * g.s)
	var sniper_aim := sniper.dir
	sniper.timer2 = 0.0
	sniper._sniper_spider(g, g.dpos, 15.0 * g.s)
	if sniper.boss or not sniper.legs.is_empty() or sniper.cannon_pivot == null or sniper.dir != sniper_aim or not g.eproj.any(func(a: Dictionary) -> bool: return (a.v as Vector3).length() > 60.0 * g.s):
		failures.append("sniper hut did not telegraph and fire")
	var spider_a := g._spawn_perched("trap_spider", {p = Vector3(-3, 5, 0) * g.s, n = Vector3.RIGHT, t = Vector3.UP})
	var spider_b := g._spawn_perched("trap_spider", {p = Vector3(3, 5, 0) * g.s, n = Vector3.LEFT, t = Vector3.UP})
	g._grass_trap_pairs = [{a = spider_a, b = spider_b, timer = 0.0, web = {}}]
	g._update_spider_traps(0.1)
	var trap: Dictionary = g._grass_trap_pairs[0].web
	if trap.is_empty():
		failures.append("cooperative grass web missing")
	else:
		trap.grow = 1.0
		var debris_before := g.debris.size()
		if not g.webs.drone_check(trap.c, true) or g.webs.webs.has(trap) or g.debris.size() - debris_before != 100:
			failures.append("boomerangs did not shred trap into 100 pieces")
	for e: SwarmEnemy in g.enemies:
		e.queue_free()
	g.enemies.clear()
	g._shield_guards.clear()
	g._grass_trap_pairs.clear()
	g._army_squads.clear()
	g._aa_sites.clear()
	g.eproj.clear()
	g.passives = {"momentum": 2}
	if SwarmUpgrades.PASSIVES.has("afterimage") or not SwarmUpgrades.ability_available("afterimage", true) or SwarmUpgrades.ability_available("afterimage", false):
		failures.append("Afterimage must be an insect-only trick")
	g.abilities["afterimage"] = 1
	g.dvel = Vector3(8, 0, 0) * g.s
	g._update_expansion_buffs(10.0)
	if not is_equal_approx(g._mult_dmg(), 1.30) or g.momentum_flash_t <= 0.0:
		failures.append("Momentum damage ramp wrong")
	g.dvel = Vector3.ZERO
	g._update_expansion_buffs(1.0)
	if not is_equal_approx(g.momentum_charge, 0.65):
		failures.append("Momentum did not drain on slowdown")
	g.inv = 1.0
	g._on_crash(1.0)
	if g.momentum_charge != 0.0 or g.momentum_flash_t != 0.0:
		failures.append("Momentum did not reset after crash")
	g.punch_charges = 1
	g.punch_cd = 0.0
	g._throttle_punch()
	if g.punch_charges != 0 or g.punch_cd <= 0.0:
		failures.append("Afterimage should use normal dash charges")
	var aerial := g.spawn_enemy("fly", g.dpos + Vector3(3, 5, 0) * g.s)
	g.dpos += Vector3(10, 0, 0) * g.s
	if g.afterimage_t <= 0.0 or g.enemy_aim_point(aerial) != g.afterimage_pos:
		failures.append("afterimage failed to distract")
	var image_start := g.afterimage_pos
	for k in 5:
		g._update_expansion_buffs(0.2)
	var image_delta := g.afterimage_pos - image_start
	var image_shots := g.proj.filter(func(a: Dictionary) -> bool: return a.get("src") == "afterimage").size()
	if image_delta.length() < 4.5 * g.s or image_shots != 4:
		failures.append("Afterimage did not sidestep or fire four shots")
	g._update_expansion_buffs(2.1)
	if g.afterimage_t > 0.0 or g.enemy_aim_point(aerial) != g.dpos:
		failures.append("afterimage failed to expire")
	g.passives.clear()
	g.dpos = Vector3(0, 4, 0) * g.s
	var recipes := {
		"solar_flare": [{"smart": 5, "beam": 5}, {}],
		"emp_salvo": [{"missiles": 5}, {"backdraft": 3}],
		"implosion": [{"cryo": 5, "nova": 5}, {}],
		"thunderstorm": [{"tesla": 5, "blades": 5}, {}]}
	for id: String in recipes:
		var early_cards := SwarmUpgrades.choices(recipes[id][0], {}, g.rng, [], recipes[id][1], {}, true, 9)
		var cards := SwarmUpgrades.choices(recipes[id][0], {}, g.rng, [], recipes[id][1], {}, true, 10)
		if early_cards.any(func(c: Dictionary) -> bool: return c.id == id) or not cards.any(func(c: Dictionary) -> bool: return c.id == id) or SwarmUpgrades.evolution_ready(id, {}, {}):
			failures.append("evolution recipe/card not gated: " + id)

	# Wave 10 first evolution, wave 15 second: even all recipes cannot bypass the gate.
	var combined := {"blaster": 5, "smart": 5, "beam": 5, "tesla": 5, "blades": 5}
	for w: int in [10, 14, 15]:
		var cards := SwarmUpgrades.choices(combined, {}, g.rng, [], {}, {"solar_flare": true}, true, w)
		var has_second := cards.any(func(c: Dictionary) -> bool: return c.id == "thunderstorm")
		if has_second != (w == 15):
			failures.append("second evolution unlocked at wrong wave: %d" % w)
	if SwarmUpgrades.rank_unlocked("weapon", 5, 8, {}) or not SwarmUpgrades.rank_unlocked("weapon", 5, 9, {}) or SwarmUpgrades.rank_unlocked("weapon", 5, 9, {"blaster": 5}) or not SwarmUpgrades.rank_unlocked("weapon", 5, 13, {"smart": 5, "beam": 5, "tesla": 5, "blades": 5}):
		failures.append("staggered weapon rank 5 slots wrong")
	if SwarmUpgrades.rank_unlocked("passive", 5, 10, {}) or not SwarmUpgrades.rank_unlocked("passive", 5, 11, {}) or SwarmUpgrades.rank_unlocked("ability", 3, 6, {}) or not SwarmUpgrades.rank_unlocked("ability", 3, 7, {}):
		failures.append("gear/trick rank pacing wrong")
	var late_taken := {}
	for w in range(15, 21):
		# Ready evolutions can take priority; use completed evolutions for the late-only check.
		var completed := late_taken.duplicate()
		completed["solar_flare"] = true
		completed["thunderstorm"] = true
		var cards := SwarmUpgrades.choices(combined, {}, g.rng, [], {}, completed, true, w)
		var module_cards := cards.filter(func(c: Dictionary) -> bool: return c.kind == "special" and SwarmUpgrades.SPECIALS[c.id].get("late", false))
		if w == 15 and not module_cards.is_empty():
			failures.append("endgame modules offered before defeating boss 15")
		if w > 15:
			if module_cards.is_empty():
				failures.append("missing mycelium module on wave %d" % w)
			else:
				late_taken[module_cards[0].id] = true
				if SwarmUpgrades.late_unlocked(w, late_taken):
					failures.append("more than one module unlocked per boss")
	if late_taken.size() != 5:
		failures.append("five late modules not available by wave 20")
	# Difficulty pressure grows late, with a much gentler multiplier on Easy.
	var balance_saved_wave := g.wave
	var balance_saved_diff := g.diff
	for d in range(3):
		g.diff = d
		g.wave = 10
		var base_health := g._enemy_health_mult()
		var base_damage := g._enemy_damage_mult()
		g.wave = 20
		if g._enemy_health_mult() <= base_health or g._enemy_damage_mult() <= base_damage:
			failures.append("late difficulty did not scale on difficulty %d" % d)
		g.diff = balance_saved_diff
	g.wave = balance_saved_wave
	# Functional multiplier, repair and vacuum checks (restore fixture afterwards).
	var balance_old_wave := g.wave
	var balance_old_hp := g.hp
	var balance_old_max_hp := g.max_hp
	var balance_old_specials := g.specials.duplicate()
	g.specials.clear()
	var balance_damage_before := g._mult_dmg()
	var balance_rate_before := g._mult_rate()
	var balance_vacuum_before := g.vacuum_cd_max()
	g.wave = 20
	for id: String in late_taken:
		g._apply_choice({kind = "special", id = id, lv = 1})
	if not is_equal_approx(g._mult_dmg(), balance_damage_before * 1.15) or not is_equal_approx(g._mult_rate(), balance_rate_before * 1.12) or not is_equal_approx(g.vacuum_cd_max(), balance_vacuum_before * 0.75) or not is_equal_approx(g.max_hp, balance_old_max_hp + 35.0) or not g.specials.has("myco_regen"):
		failures.append("endgame module effects missing")
	g.wave = balance_old_wave
	g.hp = balance_old_hp
	g.max_hp = balance_old_max_hp
	g.specials = balance_old_specials
	g.specials = {"solar_flare": true, "emp_salvo": true, "implosion": true, "thunderstorm": true}
	g.weapons = {"smart": 5, "beam": 5, "nova": 5, "blades": 5}
	aerial.hp = 300.0
	aerial.max_hp = 300.0
	aerial.position = g.dpos + Vector3(1, 3, 0) * g.s
	g.dmg_src = "smart"
	g.damage_direct(aerial, 10.0, g.dpos)
	var shot_damage := 300.0 - aerial.hp
	if not g.burns.has(aerial.get_instance_id()):
		failures.append("Solar Flare normal shots failed to ignite")
	else:
		g._update_burns(3.0)
		if not is_equal_approx(300.0 - aerial.hp, shot_damage * 1.5):
			failures.append("Solar Flare burn not 50% actual damage")
	var at := aerial.position
	g.dmg_src = "missiles"
	g._missile_impact({blast = 2.0 * g.s, dmg = 1.0, will_miss = true}, at)
	if aerial.emp_fall_t > 0.0:
		failures.append("missed EMP rocket still stunned")
	g._missile_impact({blast = 2.0 * g.s, dmg = 1.0, will_miss = false}, at)
	aerial.update(0.2, g)
	if aerial.emp_fall_t <= 0.0 or aerial.position.y >= at.y:
		failures.append("EMP did not stun and drop flying enemy")
	var hp_before_implosion := aerial.hp
	g._implosion_wave(aerial.position - Vector3.RIGHT * g.s)
	if aerial.hp >= hp_before_implosion:
		failures.append("mine evolution shockwave missing damage")
	aerial.hp = 800.0
	aerial.max_hp = 800.0
	g._discharge_overcharge()
	var storm_hp := aerial.hp
	g._update_expansion_buffs(0.56)
	if g.storm_clouds.is_empty() or aerial.hp >= storm_hp:
		failures.append("Thunderstorm cloud failed to strike")
	g._update_expansion_buffs(5.1)
	if not g.storm_clouds.is_empty():
		failures.append("Thunderstorm cloud failed to expire")
	# Boss 10: castle, gated 16-second siege construction, metamorphosis and collapse.
	for e: SwarmEnemy in g.enemies:
		e.queue_free()
	g.enemies.clear()
	g._aa_sites.clear()
	g._shield_guards.clear()
	g._army_squads.clear()
	for warning: Dictionary in g.tells:
		if is_instance_valid(warning.node):
			warning.node.queue_free()
	g.tells.clear()
	g.boss = null
	g.weapons.clear()
	g.passives.clear()
	g.specials.clear()
	g.dpos = Vector3(0, 5, 0) * g.s
	g.cam_pos = g.dpos
	g.cam_fwd = Vector3.FORWARD
	g.wave = 9
	g.bosses_killed = 8
	g.boss_spawned = true
	g._spawn_aa_site("siege_laser")
	if g._siege_unlocked() or not g._aa_sites.is_empty():
		failures.append("siege laser unlocked before boss ten")
	g.wave = 10
	g.bosses_killed = 9
	g.boss_spawned = false
	if g._siege_unlocked():
		failures.append("siege laser unlocked before boss ten arrived")
	g._spawn_boss()
	if not is_instance_valid(g.boss) or g.boss.kind != "queen_larva" or not g.boss.anchored or not is_instance_valid(g._castle_root) or g._castle_turrets.size() != 4:
		failures.append("boss ten missing castle, queen or four turrets")
	else:
		var castle_turret := g._castle_turrets[0]
		var turret_pos := castle_turret.position
		g.dpos = turret_pos + Vector3(0, 3, -15) * g.s
		g.eproj.clear()
		castle_turret.timer = 0.0
		castle_turret.update(0.05, g)
		castle_turret.update(0.8, g)
		if g.eproj.is_empty() or castle_turret.position != turret_pos:
			failures.append("castle turret did not fire from fixed tower")
	var inside := g.spawn_enemy("ant", g._castle_center + Vector3.RIGHT * 10.0 * g.s)
	var outside := g.spawn_enemy("ant", g._castle_center + Vector3.RIGHT * 25.0 * g.s)
	var old_hp := inside.hp
	g._update_castle(0.3)
	if inside.kind != "flying_ant" or not inside.air or inside.wings.size() != 2 or inside.hp != old_hp or outside.kind != "ant":
		failures.append("queen did not transform nearby ants in place")
	if g._aa_sites.is_empty():
		failures.append("boss ten missing siege construction")
	else:
		var siege_entry: Dictionary = g._aa_sites[0]
		var siege: SwarmEnemy = siege_entry.site
		for item: Dictionary in siege_entry.workers:
			item.e.position = item.e.formation_target
		g._update_aa_sites(15.0)
		siege.timer = 0.0
		siege._siege_laser(g)
		if siege.kind != "siege_laser" or siege.construction_progress >= 1.0 or siege.state != 0 or not g.tells.is_empty() or not g.siege_lock_warning().is_empty():
			failures.append("siege laser became operational before 16 seconds")
		g._update_aa_sites(1.05)
		if siege.construction_progress < 1.0 or not g._aa_sites.is_empty():
			failures.append("siege laser did not complete after 16 seconds")
		g.dpos = siege.position + Vector3(0, 6, -24) * g.s
		siege.timer = 0.0
		siege._siege_laser(g)
		if siege.state != 1 or g.tells.is_empty():
			failures.append("siege laser did not telegraph its shot")
		else:
			var lock := g.siege_lock_warning()
			if lock.is_empty() or not bool(lock.danger) or not is_equal_approx(float(lock.remaining), 2.4):
				failures.append("siege laser lock HUD did not begin with real cannon charge")
			g._update_tells(1.2)
			var half_lock := g.siege_lock_warning()
			if half_lock.is_empty() or not is_equal_approx(float(half_lock.charge), 0.5):
				failures.append("siege lock HUD not synchronized with cannon")
			var last_bolts := g.bolts.size()
			g.dpos += Vector3.RIGHT * 8.0 * g.s
			var safe_lock := g.siege_lock_warning()
			if safe_lock.is_empty() or bool(safe_lock.danger):
				failures.append("siege lock failed to recognize that drone moved out of beam")
			var before_dodge := g.dmg_taken
			g._update_tells(1.3)
			if g.bolts.size() <= last_bolts or g.dmg_taken != before_dodge or not g.siege_lock_warning().is_empty():
				failures.append("siege laser did not fire or punished evasive flight")
			g.inv = 0.0
			g.hp = g.max_hp
			g.shield_t = 0.0
			g.shield_pool = 0.0
			g.overcharge_pool = 0.0
			g.oshield = 0.0
			var before_hit := g.hp
			g.siege_laser_fire(g.dpos - Vector3.FORWARD * 5.0 * g.s, g.dpos + Vector3.FORWARD * 5.0 * g.s, 10.0)
			if g.hp >= before_hit:
				failures.append("siege laser did not damage drone on beam")
			siege.timer = 0.0
			siege._siege_laser(g)
			if g.siege_lock_warning().is_empty():
				failures.append("second siege lock warning missing")
			g.enemies.erase(siege)
			siege.queue_free()
			var cancelled_bolts := g.bolts.size()
			g._update_tells(2.5)
			if not g.siege_lock_warning().is_empty() or g.bolts.size() != cancelled_bolts:
				failures.append("destroyed siege laser left phantom target lock or fired")
	if is_instance_valid(g.boss):
		var queen := g.boss
		g.dpos = queen.position + Vector3(0, 7, -25) * g.s
		g.dvel = Vector3.ZERO
		g.eproj.clear()
		queen.timer = 0.0
		queen.update(0.05, g)
		if g.eproj.size() != 3 or queen.timer > 1.3:
			failures.append("queen acid volley missing or too slow")
		# A lethal hit and subsequent damage cannot skip the 75% shield gate.
		g.damage_direct(queen, queen.hp + 1.0, g.dpos, true)
		if not queen.shielded or queen.queen_phase != 1 or not is_equal_approx(queen.hp, queen.max_hp * 0.75):
			failures.append("queen skipped 75% gate")
		g._update_castle(0.05)
		if g._queen_generators.size() != 3:
			failures.append("normal queen has %d instead of 3 grass generators" % g._queen_generators.size())
		var generators := g._queen_generators.duplicate()
		var elite_count := 0
		for e: SwarmEnemy in g.enemies:
			if e.kind == "elite_wasp" and is_instance_valid(e.queen_guard_home):
				elite_count += 1
				var previous := e.position
				e.update(0.1, g)
				if previous.is_equal_approx(e.position):
					failures.append("elite generator wasp does not patrol")
		if elite_count != 6:
			failures.append("wrong elite wasp guard count: %d" % elite_count)
		g.damage_direct(queen, queen.max_hp * 10.0, g.dpos, true)
		if not is_equal_approx(queen.hp, queen.max_hp * 0.75):
			failures.append("shielded queen took DoT damage")
		for gen: SwarmEnemy in generators:
			if not gen.anchored or gen.perch == Vector3.INF or not is_instance_valid(gen.queen_link) or g.should_relocate(gen):
				failures.append("generator not anchored to grass with energy link")
			g.damage_direct(gen, gen.hp + 1.0, g.dpos, true)
			if gen != generators.back() and not queen.shielded:
				failures.append("queen shield fell before the last generator")
		if queen.shielded or queen.queen_phase != 2 or not g.map.queen_perch_chunks.is_empty():
			failures.append("last generator did not remove queen shield and chunk pins")
		g.damage_direct(queen, queen.hp + 1.0, g.dpos, true)
		if queen.queen_phase != 3 or not queen.air or queen.anchored or queen.wings.size() != 2 or not is_equal_approx(queen.hp, queen.max_hp * 0.5):
			failures.append("queen skipped 50% airborne transformation")
		var pos_before := queen.position
		queen.update(1.4, g)
		if queen.queen_rage_t > 0.0 or queen.position.y <= pos_before.y or queen.wings[0].scale.x < 0.99:
			failures.append("queen did not take off or grow wings")
		# Telegraph -> charge -> evade: charge direction is fixed, not a homing instant death.
		queen.position = Vector3(0, 12, 0) * g.s
		g.dpos = queen.position + Vector3(0, 2.0, -25.0) * g.s
		queen.state = 0
		queen.timer = 0.0
		queen.update(0.05, g)
		if queen.state != 1:
			failures.append("queen did not wind up")
		var locked := queen.dir
		g.dpos += Vector3.RIGHT * 18.0 * g.s
		queen.update(0.85, g)
		if queen.state != 2 or not queen.dir.is_equal_approx(locked):
			failures.append("queen charge did not lock after telegraph")
		queen.update(0.10, g)
		if g.over:
			failures.append("queen swallowed an evading drone")
		g.damage_direct(queen, queen.hp + 1.0, g.dpos, true)
		if g.boss != null or is_instance_valid(g._castle_root) or not g._castle_turrets.is_empty() or g.wave != 11:
			failures.append("defeating the queen did not collapse castle and advance wave")
		# Independent fatal mouth collision: even full shields and i-frames cannot prevent a bite.
		var bite := g.spawn_enemy("queen_larva", Vector3.ZERO)
		bite.position = Vector3(0, 12, 0) * g.s
		bite.queen_enrage(g)
		bite.queen_rage_t = 0.0
		bite.state = 2
		bite.timer = 1.0
		bite.dir = Vector3.FORWARD
		bite._orient(1.0)
		g.dpos = bite.queen_mouth() + Vector3.FORWARD * 2.5 * g.s
		g.hp = g.max_hp
		g.inv = 9.0
		g.shield_t = 9.0
		g.shield_pool = 100.0
		g.overcharge_pool = 100.0
		g.oshield = 100.0
		bite.update(0.16, g)
		if not g.over or g.hp != 0.0:
			failures.append("queen charge mouth collision not fatal through shields")
	# Laat queue_free en de deferred HUD/audio-updates eerst afhandelen.
	await get_tree().process_frame
	await get_tree().process_frame
	if failures.is_empty():
		print("ARMY TEST PASS: wave-gated ranks and evolutions, five mycelium modules, late difficulty, minimal combat text, boss ten castle, queen 75% generator gate and guarded perches, 50% rage flight and lethal charge, 16s siege cannon/evadable laser, ant tower disassembly, GI disabled, difficulty gates, moving firing afterimage, continuous beam stroke, Shield Wall, catapult, Brood Carrier, sniper, grass trap/100 shards, Momentum, Afterimage, all 4 evolutions, ant tower assembly/whip, floor bounce/camera, Trippy Spin removed, squads, elites, AA, shield, Static target selection, blood, blaster, central boss beam/rank 3 DOT/center-only cluster retarget, heated salvo/models/20% miss/stun/damage cap, Overcharge souls/5s timer/ring/chain, mine radius, elliptical boomerangs, Shockwave ring/charge, Seeker interception, poison bubble collision")
		get_tree().quit(0)
	else:
		for f: String in failures:
			push_error("ARMY TEST FAIL: " + f)
		get_tree().quit(1)


# ================================================================== Starbreaker-tests

func _sb_arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.trim_prefix("--%s=" % name)
	return def


## --sbtrain=<dir> [--sbcourse=throttle] [--sbtime=40]: testpiloot vliegt een oefenparcours.
func _sb_train_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var cid := _sb_arg("sbcourse", "throttle")
	var dur := float(_sb_arg("sbtime", "40"))
	var session := FlightSession.new()
	session.setup(SBStory.level_def("training", cid), SBStory.interceptor())
	_swap(session)
	var tr := session.sb_training
	tr.persist_retries = false
	tr.voice.muted = true
	var drone := session.drone
	drone.stick_override = {throttle = 0.0, yaw = 0.0, pitch = 0.0, roll = 0.0}
	var t := 0.0
	var shot := 0.0
	while t < dur and not tr.over:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if t < 0.3:
			continue
		drone.stick_override = _sb_bot(tr, drone)
		if OS.get_cmdline_user_args().has("--sbdebug") and Engine.get_physics_frames() % 15 == 0:
			print("t %.2f p %s v %s thr %.2f tgt %s" % [t, drone.global_position, drone.linear_velocity, drone.stick_override.throttle, _sb_last_target])
		if t >= shot:
			shot += 2.5
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/train_%s_%03d.png" % [dir, cid, int(t * 10)])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/train_%s_end.png" % [dir, cid])
	print("SB training %s: dist %.0f m, score %d, rows %d, close %d, crashed %s (%s)" % [cid, tr.dist, tr.score, tr.rows_passed, tr.close_calls, tr.over, tr.crash_reason])
	get_tree().quit()


var _sb_last_target := Vector3.ZERO


## Testpiloot: zoekt in de eerstvolgende rij het vrijste punt en stuurt daarheen.
func _sb_bot(tr: SBTraining, drone: Drone) -> Dictionary:
	var s := tr.s
	var p := drone.global_position
	var v := drone.linear_velocity
	var target := Vector3(0, 3.0 * s, p.z - 10.0 * s)
	# Dichtstbijzijnde obstakelvlak vóór de drone
	var z0 := -INF
	var all: Array = []
	for row: Dictionary in tr.rows:
		for pc: Dictionary in row.pieces:
			var back := (pc.c as Vector3).z - (pc.h as Vector3).z
			if back < p.z + 0.2 * s:
				all.append(pc)
				z0 = maxf(z0, (pc.c as Vector3).z)
	if z0 > -INF:
		var plane: Array = all.filter(func(pc: Dictionary) -> bool: return absf((pc.c as Vector3).z - z0) < 1.0 * s or ((pc.c as Vector3).z + (pc.h as Vector3).z > z0 - 0.5 * s and (pc.c as Vector3).z - (pc.h as Vector3).z < z0 + 0.5 * s))
		var best := -INF
		for ix in 21:
			for iy in 17:
				var q := Vector3((ix / 20.0 - 0.5) * (tr.W - 2.6) * s, (0.8 + iy / 16.0 * (tr.H - 1.6)) * s, z0)
				var c := INF
				for pc: Dictionary in plane:
					c = minf(c, tr._sdf_box(Vector3(q.x, q.y, (pc.c as Vector3).z), pc.c, pc.h))
				var sc := c - 0.05 * Vector2(q.x - p.x, q.y - p.y).length()
				if sc > best:
					best = sc
					target = q
	_sb_last_target = target
	var st := {throttle = 0.0, yaw = 0.0, pitch = 0.0, roll = 0.0}
	if not drone.armed:
		return st
	if tr.course.assist == "":
		return _sb_acro_bot(tr, drone, target)
	var ey := target.y - p.y
	var thr := 0.42 + clampf(ey * 0.35 - v.y * 0.18, -0.4, 0.55)
	if tr.course.assist == "angle":
		thr = 0.5 + clampf(ey * 0.35 - v.y * 0.18, -0.45, 0.5)
		st.pitch = 0.55
	st.throttle = clampf(thr, 0.0, 1.0) if tr.started or tr.course.assist == "" else 0.0
	if tr.course.assist == "yaw" or tr.course.assist == "angle":
		var sp := maxf(absf(v.z), 1.0 * s)
		var ex := target.x - p.x
		var vx_des := clampf(ex * 1.6, -sp * 0.9, sp * 0.9)
		var h_des := -asin(clampf(vx_des / sp, -0.95, 0.95))
		st.yaw = clampf((drone.assist_heading - h_des) * 2.5, -1.0, 1.0)
		if tr.course.assist == "yaw":
			# Acro-roll: gewenste kanteling uit de zijwaartse fout, dan terugsturen op de kanteling
			var bank_des := clampf((vx_des - v.x) * 9.0, -35.0, 35.0)
			st.roll = _sb_rate_stick(clampf((bank_des - drone.assist_bank) * 5.0, -500.0, 500.0))
		else:
			st.roll = clampf((vx_des - v.x) * 0.35, -1.0, 1.0)
	return st


var _sb_thr_i := 0.0
var _sb_gate_go := false


## Stickwaarde die (met jouw rates) ongeveer deze draaisnelheid in graden/s geeft.
func _sb_rate_stick(rate_deg: float) -> float:
	var r: Dictionary = GameState.rates
	var lo := 0.0
	var hi := 1.0
	var want := absf(rate_deg)
	for i in 14:
		var mid := (lo + hi) * 0.5
		if DroneBuild.actual_rate(mid, r["center"], r["max"], r["expo"]) < want:
			lo = mid
		else:
			hi = mid
	return signf(rate_deg) * (lo + hi) * 0.5


## Testpiloot in volledige acro: gewenste versnelling -> gewenste stuwrichting -> draaisnelheden.
func _sb_acro_bot(tr: SBTraining, drone: Drone, target: Vector3) -> Dictionary:
	var s := tr.s
	var p := drone.global_position
	var v := drone.linear_velocity
	var b := drone.global_basis
	var gl := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var st := {throttle = 0.0, yaw = 0.0, pitch = 0.0, roll = 0.0}
	if not tr.started:
		st.throttle = 0.5
		return st
	var ax := clampf((target.x - p.x) * 2.0 - v.x * 1.6, -6.0, 6.0)
	var vz_des := -5.0 * s
	var az := clampf((vz_des - v.z) * 1.2, -5.0, 5.0)
	var des_up := Vector3(ax, gl, az).normalized()
	var up := b.y
	# Draaien om de stuwrichting goed te zetten + neus vooruit houden
	var w := up.cross(des_up) * 7.0
	var fwd := -b.z
	fwd.y = 0.0
	if fwd.length() > 0.1:
		w += Vector3.UP * fwd.normalized().cross(Vector3.FORWARD).y * 3.0
	var lw := b.inverse() * w
	# Drone: local_w = (-pitch, -yaw, -roll) in rad/s
	st.pitch = _sb_rate_stick(rad_to_deg(-lw.x))
	st.yaw = _sb_rate_stick(rad_to_deg(-lw.y))
	st.roll = _sb_rate_stick(rad_to_deg(-lw.z))
	var ey := target.y - p.y
	_sb_thr_i = clampf(_sb_thr_i + ey * 0.03 * get_physics_process_delta_time(), -0.2, 0.3)
	var tilt_k := 1.0 / maxf(up.dot(Vector3.UP), 0.5)
	st.throttle = clampf((0.3 + _sb_thr_i + ey * 0.12 - v.y * 0.1) * tilt_k, 0.05, 1.0)
	return st


## --sbmission=<dir> [--sbid=m1] [--sbtime=120] [--sbkill]: testpiloot zweeft bij het
## eerstvolgende missiedoel (onkwetsbaar) en maakt screenshots. Met --sbkill worden de doelen
## om de paar seconden vernietigd zodat alle fasen doorlopen worden.
func _sb_mission_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var mid := _sb_arg("sbid", "m1")
	var dur := float(_sb_arg("sbtime", "120"))
	var kill := OS.get_cmdline_user_args().has("--sbkill")
	# --sbmortal: de drone is gewoon kwetsbaar; het eindscherm volgt zoals in het echt
	var mortal := OS.get_cmdline_user_args().has("--sbmortal")
	var session := FlightSession.new()
	session.setup(SBStory.level_def("mission", mid), SBStory.interceptor())
	_swap(session)
	var g := session.swarm as SBMission
	g.voice.muted = true
	session.run_finished.connect(func(r: Dictionary) -> void: print("run_finished: success %s kills %s chests %s" % [r.get("success"), r.get("kills"), r.get("chests")]))

	# --sbuipick: upgrades kiezen via het echte keuzemenu (spel gepauzeerd), zoals een speler
	var ui_pick := OS.get_cmdline_user_args().has("--sbuipick")
	g.auto_pick = not ui_pick
	var drone := session.drone
	# --sbweapons: alle wapens meteen op het hoogste niveau
	if OS.get_cmdline_user_args().has("--sbweapons"):
		for w in SwarmUpgrades.WEAPONS:
			if not w in g.excluded_weapons():
				g.weapons[w] = 5
	# Startbeeld vanaf het platform (vóór het opstijgen)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/start_view.png" % dir)
	drone.freeze = true
	drone.armed = true
	var s := g.s
	var t := 0.0
	var shot := 0.8
	var next_kill := 6.0
	var next_print := 0.0
	var last_phase := -2
	var hold := drone.global_transform
	var climb := 0.0
	var in_wall := 0
	var checks := 0
	var frost_shots := 0
	while t < dur and not session.is_queued_for_deletion() and is_instance_valid(g):
		await get_tree().process_frame
		if not is_instance_valid(g):
			break
		if ui_pick and get_tree().paused and g.choosing:
			for i in 10:
				await get_tree().process_frame
			if g.rerolls > 0:
				g.reroll_choice()
				print("t=%5.1f reroll (nog %d)" % [t, g.rerolls])
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/reroll_%d.png" % [dir, g.rerolls])
				continue
			print("t=%5.1f upgrade gekozen via menu (lv %d)" % [t, g.lvl])
			g.ui._pick(0)
			continue
		var dt := get_process_delta_time()
		t += dt
		# --sbfreeze: na 4 s een ijsbol in je gezicht (test van het ijs-effect)
		if OS.get_cmdline_user_args().has("--sbfreeze") and t > 4.0 and frost_shots == 0 and g.frozen <= 0.0:
			g.freeze(2.4, g.dpos + Vector3.UP)
		# Bevroren door een vries-turret: één screenshot van het ijs
		if g.frozen > 1.7 and frost_shots < 1:
			frost_shots += 1
			print("t=%5.1f BEVROREN door ijsbol" % t)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/frozen.png" % dir)
		if not g.success and not g.failed and not mortal:
			g.inv = 1.0
			if g is SBGround:
				(g as SBGround).alarm = minf((g as SBGround).alarm, 0.6)
		if g.phase_i != last_phase:
			last_phase = g.phase_i
			print("t=%5.1f fase %d %s  doelen %d" % [t, g.phase_i, g.phase.get("type", "-"), g.obj_total])
			next_kill = t + 6.0
		# Zweef bij het eerste levende doel
		var target: SwarmEnemy = null
		for o in g.objectives:
			if is_instance_valid(o) and (o as SwarmEnemy).hp > 0.0:
				target = o
				break
		var tpv: Variant = g.test_point()
		if tpv != null and t >= 1.5:
			# Campagne 2: naar het verkenningspunt, de antenne of de landingsplaats vliegen
			var tpp: Vector3 = tpv
			var tdir := tpp - hold.origin
			hold.origin = hold.origin.move_toward(tpp, dt * 22.0 * s)
			var lookv: Variant = g.test_look()
			if lookv != null and tdir.length() < 3.0 * s:
				var lk: Vector3 = lookv
				hold.basis = Basis.looking_at((lk - hold.origin).normalized(), Vector3.UP)
			elif tdir.length() > 1.0 * s:
				var flat := Vector3(tdir.x, 0, tdir.z)
				if flat.length() > 0.1 * s:
					hold.basis = Basis.looking_at(flat.normalized(), Vector3.UP)
		elif String(g.phase.get("type", "")) == "gate" and g.gate != null:
			# Recht door de stargate vliegen
			var gz := g.gate.global_basis.z
			var sd := signf((g.gate.global_transform.affine_inverse() * hold.origin).z)
			if sd == 0.0:
				sd = 1.0
			var want_g := g.gate.global_position + gz * sd * 10.0 * s
			if hold.origin.distance_to(want_g) < 2.0 * s or _sb_gate_go:
				_sb_gate_go = true
				hold.origin += -gz * sd * dt * 6.0 * s
			else:
				hold.origin = hold.origin.move_toward(want_g, dt * 25.0 * s)
			hold.basis = Basis.looking_at(-gz * sd, g.up_at(hold.origin))
		elif String(g.phase.get("type", "")) == "escape" and g.escape_t > 0.0:
			climb += dt * 4.0 * s
			var up := g.up_at(hold.origin)
			hold.origin += up * dt * 4.0 * s
		elif t < 1.5:
			pass  # eerst even stil op het startpunt (screenshot van het startbeeld)
		elif target != null:
			var tp := target.global_position
			var up := g.up_at(tp)
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
			var d := target.radius * 1.6 + 5.0 * s
			var want := tp + up * d * 0.55 + side * d
			hold.origin = hold.origin.lerp(want, minf(1.0, dt * 2.0))
			hold.basis = Basis.looking_at(tp - hold.origin, up)
			if kill and t >= next_kill and g.started:
				next_kill = t + 3.0
				var st := target as SBTarget
				if st != null:
					st.shielded = false
				g.damage(target, target.hp + 1.0, hold.origin)
		# Missie verplaatst de drone (naar de tunnels): daar verder
		if drone.global_position.distance_to(hold.origin) > 60.0 * s:
			hold = drone.global_transform
		drone.global_transform = hold
		# Vliegende vijanden die in een muur/object zitten (moet 0 blijven)
		if Engine.get_process_frames() % 10 == 0:
			for e: SwarmEnemy in g.enemies:
				if not e.anchored and not e.objective and e.kind != "turret" and not g.clear_spot(e.position, e.radius * 0.35):
					in_wall += 1
			checks += 1
		if t >= next_print:
			next_print += 5.0
			print("t=%5.0f fase %d  hp %3.0f  doelen %d/%d  vijanden %d  schepen %d  fail_t %.0f  in-muur %d/%d  fps %d  proc %.0f ms  fysica %.0f ms" % [t, g.phase_i, g.hp, g._alive_objectives(), g.obj_total, g.enemies.size(), g.ships.size(), g.fail_t, in_wall, checks, Engine.get_frames_per_second(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		if t >= shot:
			shot += 4.0
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/mission_%s_%03d.png" % [dir, mid, int(t)])
	print("SB missie %s: succes %s, mislukt %s, fase %d, tijd %.0f, kills %d" % [mid, g.success if is_instance_valid(g) else "?", g.failed if is_instance_valid(g) else "?", g.phase_i if is_instance_valid(g) else -1, t, g.kills if is_instance_valid(g) else 0])
	get_tree().quit()


## --sbmenu=<dir>: screenshots van alle Starbreaker-schermen (zonder op te slaan).
## Verify actual pointer hit testing, not just emitting a button's signal.
func _sb_module_click_test() -> void:
	SBSave._loaded = true
	SBSave.training = {}
	for course: Dictionary in SBStory.COURSES:
		SBSave.training[course.id] = {dist = 400.0, score = 1000}
	var m := SBMain.new()
	m.test_mode = true
	add_child(m)
	for id: String in ["yaw", "combined"]:
		m.show_training()
		await get_tree().process_frame
		await get_tree().process_frame
		var target: Button = null
		for button in m._current.find_children("*", "Button", true, false):
			if button.get_meta("sim_course", "") == id:
				target = button
				break
		if target == null:
			push_error("MODULE CLICK TEST FAIL: unlocked course button missing " + id)
			get_tree().quit(1)
			return
		var pos := target.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = pos
		motion.global_position = pos
		get_viewport().push_input(motion, true)
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = pos
			click.global_position = pos
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			get_viewport().push_input(click, true)
		await get_tree().process_frame
		if m._last_id != id or not m._current is FlightSession:
			push_error("MODULE CLICK TEST FAIL: pointer blocked on " + id)
			get_tree().quit(1)
			return
		print("MODULE CLICK PASS: " + id)
	print("MODULE CLICK TEST PASS: middle courses start with real mouse input")
	get_tree().quit(0)


func _sb_menu_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	SBSave._loaded = true
	SBSave.training = {throttle = {dist = 412.0, score = 9120}, yaw = {dist = 268.0, score = 5400}, combined = {dist = 131.0, score = 2210}}
	SBSave.missions = {}
	SBSave.seen_intro = false
	var m := SBMain.new()
	m.test_mode = true
	add_child(m)
	var shots := [
		["portraits", func() -> void:
			var root := m._screen(Color("ff4a3d"), false)
			var keys := ["thomas", "reyes", "brannock", "kit", "vorn"]
			for i in keys.size():
				for row in 2:
					var b := SBBust.new()
					b.who = keys[i]
					b.talk = row == 1
					b.position = Vector2(30 + i * 248, 40 + row * 330)
					b.size = Vector2(230, 230)
					root.add_child(b)
					var l := UI.label(keys[i] + (" (talking)" if row == 1 else ""), 18, Color.WHITE)
					l.position = b.position + Vector2(0, 240)
					root.add_child(l)
			],
		# Ontwerpen voor pixel-art koppen: per rij een andere stijl (0 = huidige gladde 3D)
		["pixel_designs", func() -> void:
			var root := m._screen(Color("3fd7ff"), false)
			var keys := ["thomas", "reyes", "brannock", "kit", "vorn"]
			var styles := [["NU (3D)", 0, 5.0, false], ["A: fijn 72 px", 72, 5.0, false], ["B: grof 48 px", 48, 3.0, false], ["C: 60 px + dither", 60, 4.0, true]]
			for row in styles.size():
				var l := UI.label(String(styles[row][0]), 20, Color.WHITE)
				l.position = Vector2(24, 95 + row * 210)
				root.add_child(l)
				for i in keys.size():
					var b := SBBust.new()
					b.who = keys[i]
					b.pixel_res = int(styles[row][1])
					b.pixel_levels = float(styles[row][2])
					b.pixel_dither = bool(styles[row][3])
					b.talk = i == 1
					b.position = Vector2(250 + i * 205, 20 + row * 210)
					b.size = Vector2(195, 195)
					root.add_child(b)
			],
		["title", func() -> void: m.show_title()],
		["training", func() -> void: m.show_training()],
		["missions_locked", func() -> void: m.show_title(false)],
		["missions", func() -> void:
			SBSave.training.combined = {dist = 300.0, score = 6100}
			SBSave.missions = {m1 = {time = 140.0, kills = 31}, m2 = {time = 260.0, kills = 55}}
			m.show_missions()],
		["briefing_m3", func() -> void: m.show_briefing("m3")],
		["briefing_m5", func() -> void: m.show_briefing("m5")],
		["result_train", func() -> void: m.show_training_result({sb = "training", course = "combined", dist = 300.0, sb_score = 6100, crashed = true, reason = "HIT A WALL", rows = 31, close_calls = 7, record = true, unlocked_missions = true})],
		["result_win", func() -> void: m.show_mission_result({sb = "mission", mission = "m2", success = true, sb_time = 260.0, kills = 55, score = 48200,
			chests = 3, coins = 72, tricks = 18, dmg_taken = 20.0, crits = 6, bosses = 1, lvl = 5})],
		["result_fail", func() -> void: m.show_mission_result({sb = "mission", mission = "m4", success = false, sb_time = 211.0, kills = 40, score = 30100})],
		# Campagne 2 (Ground War): tabblad, briefings met de tactische kaart en de nieuwe portretten
		["campaign2", func() -> void:
			SBSave.training.combined = {dist = 300.0, score = 6100}
			SBSave.missions = {m1 = {}, m2 = {}, m3 = {}, m4 = {}, m5 = {}, m6 = {time = 300.0, kills = 60}, g1 = {time = 190.0, kills = 0}}
			m.show_missions(2)],
		["briefing_g1", func() -> void: m.show_briefing("g1")],
		["briefing_g2", func() -> void: m.show_briefing("g2")],
		["portraits2", func() -> void:
			var root := m._screen(Color("ffb347"), false)
			var keys := ["spark", "bolt", "dom", "brannock"]
			for i in keys.size():
				var b := SBBust.new()
				b.who = keys[i]
				b.position = Vector2(60 + i * 300, 120)
				b.size = Vector2(260, 260)
				root.add_child(b)
				var l := UI.label(keys[i], 20, Color.WHITE)
				l.position = b.position + Vector2(0, 270)
				root.add_child(l)
			],
	]
	# --sbonly=naam: alleen dat ene scherm
	var only := _sb_arg("sbonly", "")
	if only != "":
		shots = shots.filter(func(x: Array) -> bool: return String(x[0]) == only)
	for sh: Array in shots:
		(sh[1] as Callable).call()
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sb_%s.png" % [dir, sh[0]])
	print("SB menu: %d screenshots" % shots.size())
	get_tree().quit()



## Multiplayer-test met twee instanties en een lokale server:
## --mptest=<map> --mprole=host|join --mpurl=ws://localhost:8080 [--mpmode=dogfight|race] [--mptime=25]
## De host schrijft de code naar <map>/code.txt, de gast leest hem daar. In de dogfight draait de
## host zich naar de gast toe en blijft stil hangen: zijn laser moet raken tot de gast neergaat.
func _mp_test(dir: String) -> void:
	var tree := get_tree()
	var role := _sb_arg("mprole", "host")
	var mode := _sb_arg("mpmode", "dogfight")
	var dur := float(_sb_arg("mptime", "25"))
	Net.url = _sb_arg("mpurl", "ws://localhost:8080")
	show_multiplayer()
	var mps := _current as MultiplayerScreen
	mps._set_mode(mode)
	var code_file := dir + "/code.txt"
	if role == "host":
		DirAccess.remove_absolute(code_file)
		mps._host()
		var wait := 0.0
		while Net.code == "" and wait < 20.0:
			await tree.process_frame
			wait += get_process_delta_time()
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(Net.code)
		f.close()
		print("MP host code ", Net.code)
	else:
		var wait := 0.0
		while not FileAccess.file_exists(code_file) and wait < 30.0:
			await tree.create_timer(0.2).timeout
			wait += 0.2
		var c := FileAccess.get_file_as_string(code_file).strip_edges()
		print("MP join code ", c)
		mps._code_edit.text = c
		mps._join()
	# Wachten tot het potje loopt
	var w := 0.0
	while not (_current is FlightSession) and w < 30.0:
		await tree.process_frame
		w += get_process_delta_time()
	if not (_current is FlightSession):
		print("MP %s: geen potje gestart" % role)
		tree.quit()
		return
	var session := _current as FlightSession
	while session.mp == null:
		await tree.process_frame
	var mp := session.mp
	var t := 0.0
	var shot := 0
	var hold := Transform3D()
	var holding := false
	while t < dur and is_instance_valid(session):
		await tree.process_frame
		t += get_process_delta_time()
		if mp.started and role == "host" and mode == "dogfight" and mp._opp_age < 0.5:
			if not holding:
				holding = true
				var to := mp.proxy.global_position
				var from := to + (session.drone.global_position - to).normalized() * 3.0 * session.level.s
				# Richten met de camera (die staat schuin omhoog op de drone)
				var cam_local := session.drone.global_basis.inverse() * session.drone.camera.global_basis
				hold = Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP) * cam_local.inverse(), from)
			session.drone.global_transform = hold
			session.drone.linear_velocity = Vector3.ZERO
		if mp.started and role == "join":
			Calibration.override_sticks = {"throttle": 0.0}
		if t > 6.0 + shot * 6.0 and shot < 3:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, role, shot])
			shot += 1
		if int(t * 2.0) != int((t - get_process_delta_time()) * 2.0) and int(t) % 3 == 0:
			print("MP %s t=%4.1f started %s count %.1f hp %d kills %d deaths %d opp_age %.2f proxy-dist %.2f over %s" % [role, t, mp.started, mp.count_t, int(mp.hp), mp.kills, mp.deaths, mp._opp_age,
				mp.proxy.global_position.distance_to(session.drone.global_position), mp.over])
	print("MP %s einde: kills %d deaths %d over %s" % [role, mp.kills, mp.deaths, mp.over])
	tree.quit()


## Regression: check an actual training retry plus all three circuit laps and directional gates.
func _circuit_retry_test() -> void:
	var failures: Array[String] = []
	var training := FlightSession.new()
	training.setup(SBStory.level_def("training", "throttle"), SBStory.interceptor())
	_swap(training)
	await get_tree().physics_frame
	var tr := training.sb_training
	tr.persist_retries = false
	tr.voice.muted = true
	tr.drone.stick_override = {throttle = 0.0, yaw = 0.0, pitch = 0.0, roll = 0.0}
	tr.started = true
	tr.dist = 42.0
	tr._check_crash(Vector3(tr.W * tr.s, 2.0 * tr.s, -20.0 * tr.s))
	if not tr.over:
		failures.append("training wall failed to trigger crash")
	for i in int(Engine.physics_ticks_per_second * 0.9):
		await get_tree().physics_frame
	if tr.over or tr.retries != 1 or tr.dist > 1.0 or tr.rows.size() < 14:
		failures.append("training did not cleanly restart within one second")
	if not tr.drone.input_enabled or tr.drone.global_position.distance_to(training.level.spawn_transform.origin) > 1.0:
		failures.append("training drone not ready at spawn")
	var c := FlightSession.new()
	var def := LevelDefs.get_level("circuit").duplicate()
	def.race = true
	c.setup(def, SBStory.interceptor())
	_swap(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var n := c.level.race_gates.size()
	if n != CircuitMap.TRACK.size() or c.race_total() != 1 + 3 * n:
		failures.append("circuit gate count or lap count missing")
	c.drone.stick_override = {throttle = 0.0, yaw = 0.0, pitch = 0.0, roll = 0.0}
	c.drone.armed = true
	c.set_physics_process(false)
	var space := c.level.get_world_3d().direct_space_state
	for k in n:
		var g: RaceGate = c.level.race_gates[k]
		var nxt: RaceGate = c.level.race_gates[(k + 1) % n]
		var q := PhysicsRayQueryParameters3D.create(g.global_position, nxt.global_position)
		q.exclude = [c.drone.get_rid()]
		q.collide_with_areas = false
		if not space.intersect_ray(q).is_empty():
			failures.append("circuit route obstructed between gates %d and %d" % [k, (k + 1) % n])
	var start: RaceGate = c.level.race_gates[0]
	# Wrong direction and outside the opening must never count.
	c._race_prev_pos = start.to_global(Vector3(0, 0, -3))
	c._check_circuit_segment(start.to_global(Vector3(0, 0, 3)))
	c._race_prev_pos = start.to_global(Vector3(start.size.x, 0, 3))
	c._check_circuit_segment(start.to_global(Vector3(start.size.x, 0, -3)))
	if c.race_next != 0:
		failures.append("wrong-way or out-of-gate crossing counted")
	c._on_race_gate(c.level.race_gates[1])
	if c.race_next != 0:
		failures.append("out-of-order gate counted")
	# Test all three laps, starting and ending at gate 0.
	for k in c.race_total() - 1:
		var g: RaceGate = c.level.race_gates[k % n]
		c._race_prev_pos = g.to_global(Vector3(0, 0, 3))
		c._check_circuit_segment(g.to_global(Vector3(0, 0, -3)))
		if c.race_next != k + 1 or c.done:
			failures.append("circuit failed to advance at gate count %d" % k)
			break
	if c.race_lap(c.race_next) != 3 or c._expected_gate() != 0:
		failures.append("final lap/finish gate incorrect")
	# Finish the third lap without leaving a fake PB or ghost in the player's save.
	var old_times := GameState.race_times.duplicate()
	GameState.race_times["circuit"] = 0.01
	c.race_time = 100.0
	c.extras._rec_pos.clear()
	c._race_prev_pos = start.to_global(Vector3(0, 0, 3))
	c._check_circuit_segment(start.to_global(Vector3(0, 0, -3)))
	if not c.done or c.race_next != c.race_total():
		failures.append("last lap did not finish on the shared start/finish gate")
	GameState.race_times = old_times
	# Host evaluates a two-person occupancy puzzle, then waits for both to pass.
	var coop := FlightSession.new()
	var cd := LevelDefs.get_level("coop_relay").duplicate()
	cd.mp = {mode = "coop", map = "coop_relay", host = true}
	coop.setup(cd, SBStory.interceptor())
	_swap(coop)
	await get_tree().physics_frame
	var m := coop.mp
	var relay := coop.level.bando as CoopRelayMap
	m.set_process(false)
	m.set_physics_process(false)
	coop.drone.set_physics_process(false)
	for i in relay.stages.size():
		var pair: Array = relay.stages[i].points
		coop.drone.global_position = pair[0]
		m.opp_p = pair[0]
		m._opp_age = 0.01
		m._update_coop(0.6)
		if m.coop_open:
			failures.append("one pilot opened a co-op shutter")
		m.opp_p = pair[1]
		m._opp_age = 0.01
		m._update_coop(0.2)
		if m.coop_open:
			failures.append("co-op shutter opened before hold elapsed")
		m._update_coop(0.4)
		if not m.coop_open:
			failures.append("both pilots failed to open co-op shutter")
		var beyond := Vector3(0, 3 * relay.s, float(relay.stages[i].gate_z) - 2 * relay.s)
		coop.drone.global_position = beyond
		m._update_coop(0.1)
		if m.coop_stage != i:
			failures.append("one pilot advanced co-op stage")
		m.opp_p = beyond
		m._update_coop(0.1)
		if m.coop_stage != i + 1:
			failures.append("both pilots failed to advance co-op stage")
	if not m.over:
		failures.append("co-op did not finish together")
	m.coop_stage = 0
	m.coop_open = false
	m._apply_coop_snapshot({stage = 1, opened = true, blue = true, gold = true})
	m._apply_coop_snapshot({stage = 0, opened = false})
	if m.coop_stage != 1 or not m.coop_open:
		failures.append("stale co-op state rolled back an open shutter")
	if failures.is_empty():
		print("CIRCUIT RETRY PASS: quick training restart, clear route, 3 laps, swept directional gates, lap counters, two-pilot relay, synced progression")
	else:
		for f in failures:
			push_error(f)
	get_tree().quit(0 if failures.is_empty() else 1)
