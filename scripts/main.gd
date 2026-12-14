extends Node
## Schakelt tussen schermen: menu, garage, calibratie, vliegen, resultaat.
##
## Start met `-- --smoke` (na de Godot-argumenten) voor een automatische testvlucht.

var _current: Node
var _last_level: String = ""


func _ready() -> void:
	if "--smoke" in OS.get_cmdline_user_args():
		_smoke_test.call_deferred()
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
