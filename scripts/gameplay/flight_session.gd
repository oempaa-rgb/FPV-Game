class_name FlightSession
extends Node3D
## Eén run door een level: bouwt level + drone + HUD en regelt crash/reset/finish.

signal run_finished(result: Dictionary)
signal quit_requested

const CRASH_RESET_DELAY := 1.2

var level_def: Dictionary
var build: DroneBuild
var level: Level
var drone: Drone
var hud: HUD
var combo: ComboSystem
var tricks: TrickDetector

var run_time: float = 0.0
var timer_running: bool = false
var crashes: int = 0
var gaps_cleared: int = 0
var done: bool = false
var _reset_held: bool = false


func setup(def: Dictionary, b: DroneBuild) -> void:
	level_def = def
	build = b


func _ready() -> void:
	_build_environment()

	level = Level.new()
	add_child(level)
	level.build(level_def)
	level.finished.connect(_on_finished)
	level.gap_cleared.connect(_on_gap)
	level.checkpoint_reached.connect(func(_i: int) -> void: hud.add_feed("Checkpoint"))

	drone = Drone.new()
	drone.setup(build)
	add_child(drone)
	drone.global_transform = level.spawn_transform
	drone.crashed.connect(_on_crash)
	drone.armed_changed.connect(_on_armed_changed)
	drone.camera.current = true

	combo = ComboSystem.new()
	add_child(combo)
	tricks = TrickDetector.new()
	add_child(tricks)
	tricks.setup(drone, combo)

	hud = HUD.new()
	add_child(hud)
	combo.combo_changed.connect(hud.set_combo)
	combo.trick_performed.connect(func(n: String, p: int) -> void: hud.add_feed("%s  +%d" % [n, p]))
	combo.combo_landed.connect(_on_combo_landed)
	combo.combo_bailed.connect(_on_combo_bailed)

	hud.show_message("Throttle omlaag om te armen", UI.TEXT, 0.0)
	if not build.is_valid():
		hud.show_message(build.validate(), UI.BAD, 0.0)


func _physics_process(delta: float) -> void:
	if timer_running and not done:
		run_time += delta


func _process(_delta: float) -> void:
	hud.set_score(combo.score)
	hud.set_time(run_time)
	hud.set_osd(drone)
	hud.set_progress(level.progress(drone.global_position.z))

	var reset := Calibration.reset_pressed()
	if reset and not _reset_held and not done:
		_reset_to_checkpoint()
	_reset_held = reset

	# Uit het level gevallen of ver weg geschoten: terug naar checkpoint.
	if drone.global_position.y < -5.0 * level.s and not done:
		_reset_to_checkpoint()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		quit_requested.emit()
	elif event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_BACKSPACE:
			_restart()


func _on_armed_changed(is_armed: bool) -> void:
	if is_armed:
		hud.show_message("GO!", UI.GOOD, 0.8)
		timer_running = true


func _on_crash(impact: float) -> void:
	if done:
		return
	crashes += 1
	combo.bail()
	hud.show_message("CRASH!  (%.0f km/h)" % (impact * 3.6), UI.BAD, CRASH_RESET_DELAY)
	drone.input_enabled = false
	await get_tree().create_timer(CRASH_RESET_DELAY).timeout
	if not done and is_inside_tree():
		_reset_to_checkpoint()


func _reset_to_checkpoint() -> void:
	combo.bail()
	tricks.reset()
	drone.reset_to(level.respawn_transform())
	drone.input_enabled = true
	hud.show_message("Throttle omlaag om te armen", UI.TEXT, 2.0)


func _restart() -> void:
	level.last_checkpoint = 0
	combo.bail()
	combo.score = 0
	run_time = 0.0
	timer_running = false
	crashes = 0
	gaps_cleared = 0
	drone.used_mah = 0.0
	_reset_to_checkpoint()


func _on_gap(gap_name: String, points: int) -> void:
	gaps_cleared += 1
	combo.add_trick("Gap: " + gap_name, points)


func _on_combo_landed(points: int, entries: PackedStringArray) -> void:
	if entries.size() >= 3:
		hud.show_message("%d-trick combo!  +%d" % [entries.size(), points], Color("ffe066"), 1.2)


func _on_combo_bailed(lost: int) -> void:
	if lost > 0:
		hud.add_feed("Combo kwijt (-%d)" % lost)


func _on_finished() -> void:
	if done:
		return
	done = true
	combo.land()
	var par: float = level_def.get("par", 60.0)
	var time_bonus := int(maxf(0.0, par - run_time) * 100.0)
	var clean_bonus := 1500 if crashes == 0 else 0
	combo.add_bonus(time_bonus + clean_bonus)
	hud.show_message("FINISH!", UI.GOOD, 0.0)
	drone.input_enabled = false
	var result := {
		"level_id": level_def.id,
		"score": combo.score,
		"time": run_time,
		"time_bonus": time_bonus,
		"clean_bonus": clean_bonus,
		"crashes": crashes,
		"gaps": gaps_cleared,
		"best_combo": combo.best_combo,
		"finished": true,
	}
	await get_tree().create_timer(1.5).timeout
	run_finished.emit(result)


func _build_environment() -> void:
	var th: Dictionary = Level.THEMES.get(level_def.get("theme", "home"), Level.THEMES["home"])
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = th.sky_top
	sky_mat.sky_horizon_color = th.sky_horizon
	sky_mat.ground_horizon_color = th.sky_horizon
	sky_mat.ground_bottom_color = Color(0.25, 0.25, 0.28)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1 if level_def.get("indoor", true) else 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0 * float(level_def.get("scale", 1.0))
	add_child(sun)
