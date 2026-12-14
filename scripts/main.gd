extends Node
## Schakelt tussen schermen: menu, garage, calibratie, vliegen, resultaat.
##
## Start met `-- --smoke` (na de Godot-argumenten) voor een automatische testvlucht,
## of `-- --shot=<map>` voor screenshots van een paar levels.

var _current: Node
var _last_level: String = ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--smoke" in args:
		_smoke_test.call_deferred()
		return
	for a in args:
		if a.begins_with("--shotui="):
			_ui_screenshot_test.call_deferred(a.trim_prefix("--shotui="))
			return
		if a.begins_with("--shot="):
			_screenshot_test.call_deferred(a.trim_prefix("--shot="))
			return
	show_menu()


func _swap(node: Node) -> void:
	if _current != null:
		_current.queue_free()
	_current = node
	add_child(node)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_menu() -> void:
	var m := MainMenu.new()
	m.level_selected.connect(start_level)
	m.open_garage.connect(show_garage)
	m.open_calibration.connect(show_calibration)
	_swap(m)


func show_garage() -> void:
	var g := Garage.new()
	g.back.connect(show_menu)
	_swap(g)


func show_calibration() -> void:
	var c := CalibrationScreen.new()
	c.back.connect(show_menu)
	_swap(c)


func start_level(level_id: String) -> void:
	var build := GameState.current_build()
	if not build.is_valid():
		show_garage()
		return
	_last_level = level_id
	var session := FlightSession.new()
	session.setup(LevelDefs.get_level(level_id), build)
	session.run_finished.connect(show_results)
	session.quit_requested.connect(show_menu)
	_swap(session)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func show_results(result: Dictionary) -> void:
	var reward := GameState.record_result(result.level_id, result.score, result.finished)
	var r := ResultsScreen.new()
	r.setup(result, reward)
	r.retry.connect(func() -> void: start_level(_last_level))
	r.back_to_menu.connect(show_menu)
	r.open_garage.connect(show_garage)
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
	session.combo.land()
	print("Eindscore: %d, crashes: %d" % [session.combo.score, session.crashes])
	Calibration.override_sticks = {}
	tree.quit()


## Screenshots van menu en garage (voor ontwikkeling).
func _ui_screenshot_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var tree := get_tree()
	var save := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	show_menu()
	await tree.create_timer(1.5).timeout
	await save.call("menu")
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
	print("ui screenshots klaar, thumbs: %d" % PartThumbs.cache.size())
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
		for seg: float in shot[1]:
			var lv := session.level
			var z := -8.0 * lv.s - seg * lv.seg_len
			session.drone.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, lv.base_height * 0.35, z))
			await tree.create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%d.png" % [dir, shot[0], int(seg * 10)])
		print("screenshots %s" % shot[0])
	tree.quit()
