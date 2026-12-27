class_name FlightSession
extends Node
## Eén run door een level: bouwt level + drone + HUD en regelt crash/reset/finish.
##
## De 3D-wereld wordt in een SubViewport op lage resolutie gerenderd en daarna
## scherp uitvergroot (pixel-look), met een posterize/dither-shader erover.
## De HUD blijft op volle resolutie.

signal run_finished(result: Dictionary)
signal quit_requested
signal garage_requested
signal next_lesson_requested(id: String)

const PIXEL_SHADER := preload("res://shaders/pixel_post.gdshader")
const FIREFLY_SHADER := preload("res://shaders/firefly.gdshader")

## Vuurvliegjes/stof: 60% blauw, 30% oranje, 10% fel geel.
const DUST_COLORS := [
	[0.0, Color(0.25, 0.55, 1.0)],
	[0.6, Color(1.0, 0.45, 0.12)],
	[0.9, Color(1.0, 0.92, 0.25)],
]

var level_def: Dictionary
var build: DroneBuild
## Trick School: de les die je oefent (leeg = gewone run of vrij vliegen).
var lesson: Dictionary = {}
var lesson_reps: int = 0
var lesson_done: bool = false
## Trick School: gate-pad voor de les en de coach (null buiten de Trick School).
var trick_path: TrickPath
var coach: TrickCoach
var arena: bool = false
var motor_sound: MotorSound
var level: Level
var drone: Drone
var hud: HUD
var combo: ComboSystem
var tricks: TrickDetector
## Vrij vliegen (geen timer, accu loopt niet leeg) en race-modus (gates in volgorde).
var free_mode: bool = false
var race_mode: bool = false
var race_next: int = 0
var race_started: bool = false
var race_time: float = 0.0
var _race_prev_pos := Vector3.INF
var object_tricks: ObjectTricks
var extras: FlightExtras

var world: Node3D
var view_container: SubViewportContainer
var viewport: SubViewport
var dust: GPUParticles3D
var environment: Environment
var is_day: bool = false
var sun_light: DirectionalLight3D
var day_sky: ShaderMaterial

var run_time: float = 0.0
var timer_running: bool = false
var crashes: int = 0
var gaps_cleared: int = 0
## Gehaalde gate-plekken langs de baan (zie Level.gate_slot); elke plek telt één keer.
var gate_hits: Dictionary = {}
var done: bool = false
## Race-batterij: in races is je accu een tijdslimiet. Hoe harder je vliegt, hoe sneller hij
## leeg is. Eerst LOW BATTERY, dan LAND NOW (nog ~10 s om te finishen), dan valt de drone uit
## en krijg je geen punten: punten tel je pas bij de finish.
var race_battery := false
var _dive_t := -99.0
var dash: PunchDash
var batt_budget := 0.0
var batt_left := 0.0
var land_t := -1.0
var batt_dead := false
const LAND_TIME := 10.0

## Trip-effect: tijd die nog over is (s). Tijdens een trip tellen punten dubbel.
var trip_time: float = 0.0
const TRIP_DURATION := 6.0
var _reset_held: bool = false
var _hard_reset_held: bool = false
var _r_last: int = -10000
var _pause: PauseMenu
## Zwerm-survival (alleen op de zwerm-map) en extra velden voor de uitslag.
var swarm: SwarmGame
## Starbreaker-simulator (oefenparcoursen).
var sb_training: SBTraining
var dojo: DojoTraining
## Multiplayer-potje (1v1), of null.
var mp: MpMatch
var extra_result: Dictionary = {}


func setup(def: Dictionary, b: DroneBuild, the_lesson: Dictionary = {}) -> void:
	level_def = def
	build = b
	lesson = the_lesson
	arena = def.get("arena", false) or def.get("open", false)
	free_mode = def.get("free", false)
	race_mode = free_mode and def.get("race", false)


func _ready() -> void:
	_build_viewport()
	_build_environment()

	level = Level.new()
	world.add_child(level)
	level.build(level_def)
	if level_def.get("town_defense", false):
		GameState.crumb("town: level built")
	level.finished.connect(_on_finished)
	level.gap_cleared.connect(_on_gap)
	level.gate_slot_cleared.connect(_on_gate_slot)
	level.checkpoint_reached.connect(func(_i: int) -> void:
		hud.add_feed("Checkpoint")
		Sound.play("checkpoint"))

	drone = Drone.new()
	# Keep the original controls for shared multiplayer and space physics.
	drone.realistic_physics = GameState.flight_physics == "realistic" and not level_def.get("space", false) and not level_def.has("mp")
	drone.setup(build)
	world.add_child(drone)
	drone.global_transform = level.spawn_transform
	drone.crashed.connect(_on_crash)
	# Races (en race-levels): stuiteren tegen muren
	drone.wall_bounce = not level_def.get("survival", false) and not level_def.has("sb") and not level_def.get("space", false) \
		and (race_mode or not free_mode)
	drone.recovered.connect(func(_k: String) -> void: hud.add_feed("Turtle mode"))
	drone.armed_changed.connect(_on_armed_changed)
	drone.camera.current = true
	drone.infinite_battery = free_mode
	race_battery = not free_mode and lesson.is_empty() and not level_def.has("sb") and not level_def.get("survival", false) \
		and not level_def.has("time_limit") and not arena
	if race_battery:
		# Ongeveer 2,5× de par-tijd bij normaal vliegen: genoeg voor een goede run, niet voor eindeloos rondjes
		batt_budget = maxf(60.0, float(level_def.get("par", 60.0)) * 2.5)
		batt_left = batt_budget
		drone.infinite_battery = true

	_build_dust()

	combo = ComboSystem.new()
	add_child(combo)
	tricks = TrickDetector.new()
	add_child(tricks)
	tricks.setup(drone, combo)

	hud = HUD.new()
	add_child(hud)
	if race_battery:
		hud.batt_alert = 0
	combo.combo_changed.connect(hud.set_combo)
	combo.trick_performed.connect(_on_trick)
	combo.combo_landed.connect(_on_combo_landed)
	combo.combo_bailed.connect(_on_combo_bailed)

	object_tricks = ObjectTricks.new()
	add_child(object_tricks)
	object_tricks.setup(level, combo, drone, hud)

	extras = FlightExtras.new()
	add_child(extras)
	extras.setup(self)

	motor_sound = MotorSound.new()
	motor_sound.setup(drone)
	add_child(motor_sound)

	if arena:
		hud.set_progress_visible(false)
		hud.set_time_visible(level_def.has("time_limit"))
	if not lesson.is_empty():
		hud.show_lesson(lesson.title, lesson.steps, lesson.reps)
	# Trick School: gate-pad dat de trick voordoet, en Coach Mika
	if level_def.get("id", "") == "arena":
		if not lesson.is_empty() and TrickPath.has_path(String(lesson.id)):
			trick_path = TrickPath.new()
			world.add_child(trick_path)
			trick_path.setup(String(lesson.id), level.s, drone)
			# Start recht voor de eerste (linker) gate van het pad, niet voor de loop-poort
			if not trick_path.gates.is_empty():
				var g0: Transform3D = trick_path.gates[0].xf
				var fwd := -g0.basis.z
				fwd.y = 0.0
				if fwd.length() > 0.1:
					fwd = fwd.normalized()
					var sp := g0.origin - fwd * 7.0 * level.s
					sp.y = 0.15 * level.s
					level.spawn_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), sp)
					if not level.checkpoints.is_empty():
						level.checkpoints[0] = level.spawn_transform
					drone.global_transform = level.spawn_transform
			# Eerst de trick voordoen (korte vlucht door de arena)
			var tp0 := trick_path
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				if is_instance_valid(tp0):
					tp0.preview(false))
		coach = TrickCoach.new()
		coach.setup(self, trick_path)
		add_child(coach)
	if free_mode:
		hud.set_time_visible(race_mode)
		if race_mode:
			for g in level.race_gates:
				if not is_circuit():
					(g as RaceGate).passed.connect(_on_race_gate)
			_update_race_gates()
			hud.add_feed("RACE: %d gates in order" % level.race_gates.size())
		else:
			if level_def.get("dojo", false):
				dojo = DojoTraining.new()
				dojo.setup(self)
				add_child(dojo)
			elif level_def.get("sb", "") == "training":
				sb_training = SBTraining.new()
				sb_training.setup(self)
				add_child(sb_training)
			elif level_def.get("sb", "") == "mission":
				swarm = SBGround.new() if level_def.get("map", "") == "planet" else SBMission.new()
				swarm.setup(self)
				add_child(swarm)
			elif level_def.get("survival", false):
				# Star Fortress: eindeloze geregisseerde operaties (FortressOps)
				swarm = FortressOps.new() if level_def.get("space", false) else (TownGame.new() if level_def.get("town_defense", false) else SwarmGame.new())
				swarm.setup(self)
				add_child(swarm)
				if swarm is TownGame:
					GameState.crumb("town: survival ready")
			else:
				hud.add_feed("Free flight: no timer, battery never runs out")
			if level.bando is IslandMap:
				var lore := IslandLore.new()
				lore.setup(level.bando as IslandMap, drone, hud, combo, level.s)
				add_child(lore)
				var ifx := IslandFx.new()
				ifx.setup(self, level.bando as IslandMap)
				add_child(ifx)
			var spots := SpotChallenges.for_map(level_def.id) if not level_def.has("sb") else []
			var open_spots := spots.filter(func(sp: Dictionary) -> bool: return not GameState.spots_done.has(sp.id))
			if not open_spots.is_empty():
				hud.add_feed("Spots: %d/%d left to find (see README)" % [open_spots.size(), spots.size()])

	hud.show_message("Throttle down to arm", UI.TEXT, 0.0)
	# Geen dash in de races (pure vliegskill); PunchDash blijft bestaan voor andere modi.
	if level_def.has("mp"):
		mp = MpMatch.new()
		mp.setup(self)
		add_child(mp)
	if not build.is_valid():
		hud.show_message(build.validate(), UI.BAD, 0.0)


func _physics_process(delta: float) -> void:
	if race_mode and is_circuit() and not done:
		_check_circuit_segment(drone.global_position)
	if race_battery and not done and drone.armed:
		_drain_battery(delta)
	if timer_running and not done:
		run_time += delta
		if level_def.has("time_limit") and run_time >= float(level_def.time_limit):
			run_time = float(level_def.time_limit)
			_on_finished()


## F3: meetvenster met de ruwe sticks, de draaisnelheid van de drone en de FPS.
## Om te zien of een drone die "vanzelf" draait iets van de zender binnenkrijgt.
var _diag: Label


func _toggle_diag() -> void:
	if _diag == null:
		_diag = UI.label("", 16, UI.YELLOW, 4)
		_diag.position = Vector2(30, 260)
		_diag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(_diag)
		_diag.visible = false
	_diag.visible = not _diag.visible


func _update_diag() -> void:
	if _diag == null or not _diag.visible:
		return
	var st := drone.sticks
	var w := drone.global_basis.inverse() * drone.angular_velocity
	var src := Calibration.source_label() + "  (%d pads)" % Input.get_connected_joypads().size()
	_diag.text = "STICKS  T %.2f  Y %+.2f  P %+.2f  R %+.2f\nSPIN  roll %+4.0f°/s  pitch %+4.0f°/s  yaw %+4.0f°/s\nFPS %d   physics %d/s   %s" % [
		float(st.throttle), float(st.yaw), float(st.pitch), float(st.roll),
		rad_to_deg(-w.z), rad_to_deg(-w.x), rad_to_deg(-w.y),
		Engine.get_frames_per_second(), Engine.physics_ticks_per_second, src]
	_diag.text += "\n" + Calibration.button_diagnostics()


var _off_center_t := 0.0


var _lb_was := true


func _process(_delta: float) -> void:
	_update_diag()
	# Linker bumper (of de ingeleerde MENU CLICK-knop) opent tijdens het vliegen het menu.
	# Alleen op het moment van indrukken, zodat dezelfde druk die het menu sluit het niet meteen heropent.
	var lb := Calibration.menu_click_pressed()
	if lb and not _lb_was and _pause == null and not done:
		_open_pause()
	_lb_was = lb
	# Stick staat niet in het midden terwijl het gas dicht is (bijv. zender na een Windows/Godot-
	# update met andere as-nummers): duidelijk melden in plaats van stilletjes te tollen.
	var st := drone.sticks
	if drone.armed and float(st.get("throttle", 0.0)) < 0.05 and maxf(absf(float(st.get("yaw", 0.0))), maxf(absf(float(st.get("roll", 0.0))), absf(float(st.get("pitch", 0.0))))) > 0.3:
		_off_center_t += _delta
		if _off_center_t > 1.5:
			_off_center_t = -3.0
			hud.show_message("STICK NOT CENTERED  ·  Y %+.1f  P %+.1f  R %+.1f\nRecalibrate in RADIO · F3 shows live sticks" % [float(st.yaw), float(st.pitch), float(st.roll)], UI.BAD, 2.5)
	elif _off_center_t > 0.0:
		_off_center_t = 0.0
	if _quiet_tricks():
		if hud.trick_score:
			hud.trick_score = false
	else:
		hud.set_score(combo.score)
	if level_def.has("time_limit"):
		hud.set_time(maxf(0.0, float(level_def.time_limit) - run_time))
	else:
		hud.set_time(run_time)
	hud.set_osd(drone)
	hud.set_progress(float(race_next) / maxf(float(race_total()), 1.0) if race_mode and is_circuit() else level.progress(drone.global_position))

	# Mee vliegen met de vogels (bando-map).
	if level.bando != null and drone.armed and not done:
		var bf := level.bando.bird_factor(drone.global_position, drone.linear_velocity)
		if bf > 0.0:
			combo.add_continuous("Bird Buddy", (150.0 + 350.0 * bf) * _delta)
		var mf := level.bando.murmuration_factor(drone.global_position, drone.linear_velocity)
		if mf > 0.0:
			combo.add_continuous("Murmuration", (300.0 + 700.0 * mf) * _delta)
			_check_spots("Murmuration", false)
		if bf > 0.0:
			_check_spots("Bird Buddy", false)
	if race_mode:
		if race_started and not done:
			race_time += _delta
		hud.set_time(race_time)

	# Trip-effect laten uitdoven.
	if trip_time > 0.0:
		trip_time = maxf(0.0, trip_time - _delta)
		if trip_time == 0.0:
			combo.point_mult = 1.0
			hud.add_feed("Trip over")
	var trip_amount := clampf(trip_time / 1.5, 0.0, 1.0)
	(view_container.material as ShaderMaterial).set_shader_parameter("trip", trip_amount)

	# Stofwolk beweegt mee met de drone (deeltjes zelf blijven in de wereld hangen).
	dust.global_position = drone.global_position + drone.linear_velocity * 0.6
	if insects != null:
		insects.global_position = drone.global_position + Vector3(0, 0, -10.0 * level.s)

	# RB = reset, behalve in Defend the Town (daar gebruiken winkel/handelaar LB en RB)
	var reset := Calibration.reset_pressed(not level_def.get("town_defense", false))
	if reset and not _reset_held and not done:
		# 1x R: rechtzetten waar je bent (turtle). 2x snel R: terug naar het begin van het level.
		var now := Time.get_ticks_msec()
		if now - _r_last < 450 and not level_def.has("sb") and mp == null:
			_r_last = -10000
			_restart()
			hud.show_message("RESTART", UI.YELLOW, 1.0)
		elif trick_path != null:
			# Trick School: R zet je altijd terug bij de start en reset de gates
			_r_last = now
			_restart()
		else:
			_r_last = now
			drone.flip_upright()
	_reset_held = reset
	# RESET-schakelaar / RB: in één keer terug naar het begin
	var hard: bool = Calibration.reset_switch_pressed(not level_def.get("town_defense", false))
	if hard and not _hard_reset_held and not done:
		if level_def.has("sb") or mp != null:
			drone.flip_upright()
		else:
			_restart()
			hud.show_message("RESET", UI.YELLOW, 0.8)
	_hard_reset_held = hard
	# Geen arm-knop: de drone armt vanzelf zodra het gas dicht is.

	var below := drone.global_position.y < -5.0 * level.s
	if level.bando is SpaceMap:
		below = (level.bando as SpaceMap).alt(drone.global_position) < -3.0 * level.s
	if below and not done and sb_training == null:
		_reset_to_checkpoint()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_toggle_diag()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _pause == null and not done:
			_open_pause()
		elif done:
			_quit_session()
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_BACKSPACE:
				if not level_def.has("sb"):
					_restart()
			KEY_F2:
				GameState.pixel_size = GameState.pixel_size % 5 + 1
				GameState.save_game()
				_apply_pixel_size()
				hud.add_feed("Pixel size: %d" % GameState.pixel_size)
			KEY_PAGEUP, KEY_BRACKETRIGHT, KEY_KP_ADD, KEY_EQUAL:
				_change_camera_angle(5)
			KEY_PAGEDOWN, KEY_BRACKETLEFT, KEY_KP_SUBTRACT, KEY_MINUS:
				_change_camera_angle(-5)



## Volgende les in de lijst van de Trick School ("" als dit de laatste is of geen les).
func _next_lesson_id() -> String:
	if lesson.is_empty():
		return ""
	var ls := TrickLessons.LESSONS
	for i in ls.size():
		if ls[i].id == lesson.id and i + 1 < ls.size():
			return String(ls[i + 1].id)
	return ""


## Pauzescherm: het spel staat stil tot je verder gaat of iets kiest.
func _open_pause() -> void:
	_pause = PauseMenu.new()
	var sb := level_def.has("sb")
	_pause.can_restart = not sb and not level_def.get("arena", false) and mp == null
	_pause.can_edit = not sb and mp == null
	_pause.quit_text = "ABORT MISSION" if sb else "MAIN MENU"
	if dojo != null and dojo.practice == "":
		_pause.dojo_level = dojo.lv
		_pause.dojo_max_level = dojo.unlocked()
		_pause.dojo_level_selected.connect(dojo.select_level)
	# Thema van het pauzescherm
	_pause.subtitle = String(level_def.get("name", ""))
	if sb:
		_pause.style = "space"
		_pause.accent = Color(1.0, 0.7, 0.25)
	elif level_def.get("survival", false):
		_pause.style = "survival"
		_pause.accent = Color(0.85, 1.0, 0.3)
	if swarm != null:
		_pause.loadout = _swarm_loadout()
	elif level.bando is IslandMap:
		_pause.style = "island"
		_pause.accent = Color("2fd18a")
	else:
		_pause.style = "race"
		_pause.accent = level_def.get("color", UI.ACCENT)
	_pause.resume.connect(apply_live_settings)
	_pause.settings_closed.connect(apply_live_settings)
	_pause.restart.connect(func() -> void:
		_restart()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN)
	_pause.edit_drone.connect(garage_requested.emit)
	# Trick School: de trick nog eens bekijken (ook in slow motion)
	if trick_path != null:
		var tpw := trick_path
		_pause.options.append({text = "🎬  WATCH TRICK", close = true, cb = func() -> String:
			tpw.preview(false)
			return ""})
		_pause.options.append({text = "🐢  WATCH IN SLOW-MO", close = true, cb = func() -> String:
			tpw.preview(true)
			return ""})
	# Barrel roll: richting en snelheid van het gate-pad kiezen
	if trick_path != null and trick_path.lesson_id == "barrel_roll":
		var tp := trick_path
		var dir_text := func() -> String: return "⇄  DIRECTION: " + tp.br_dir.to_upper()
		var spd_text := func() -> String: return "»  SPEED: " + String(TrickPath.BR_SPEEDS[tp.br_speed][0])
		_pause.options += [
			{text = dir_text.call(), cb = func() -> String:
				tp.br_dir = {"both": "right", "right": "left", "left": "both"}[tp.br_dir]
				tp.rebuild()
				return dir_text.call()},
			{text = spd_text.call(), cb = func() -> String:
				tp.br_speed = (tp.br_speed + 1) % TrickPath.BR_SPEEDS.size()
				tp.rebuild()
				return spd_text.call()}]
	# Trick School: meteen de volgende trick uit de lijst proberen
	var nxt := _next_lesson_id()
	if nxt != "":
		_pause.next_text = "⏭  NEXT TRICK: " + String(TrickLessons.get_lesson(nxt).title).to_upper()
		_pause.next.connect(func() -> void: next_lesson_requested.emit(nxt))
	_pause.quit.connect(_quit_session)
	_pause.tree_exited.connect(func() -> void: _pause = null)
	add_child(_pause)


## Je gekozen Survival-upgrades voor het pauzescherm.
func _swarm_loadout() -> Array:
	var out: Array = []
	for pair: Array in [["weapon", swarm.weapons, SwarmUpgrades.WEAPONS], ["ability", swarm.abilities, SwarmUpgrades.ABILITIES],
			["passive", swarm.passives, SwarmUpgrades.PASSIVES], ["special", swarm.specials, SwarmUpgrades.SPECIALS]]:
		var have: Dictionary = pair[1]
		var defs: Dictionary = pair[2]
		for id: String in have:
			if not defs.has(id):
				continue
			var d: Dictionary = defs[id]
			out.append({kind = pair[0], id = String(d.get("icon", id)), name = String(d.get("name", id)),
				lv = int(have[id]) if have[id] is int or have[id] is float else 1, cap = int(d.get("cap", 1)),
				col = d.get("color", Color(0.85, 1.0, 0.3))})
	return out


func _quit_session() -> void:
	if dojo != null:
		# Dojo progress/records are independent of normal trick-run scores.
		dojo.save_practice_record()
		done = true
		quit_requested.emit()
	elif mp != null:
		quit_requested.emit()
	elif level_def.has("sb"):
		quit_requested.emit()  # Starbreaker regelt zelf de uitslag
	elif free_mode and not race_mode and combo.score + combo.combo_value() > 0 and not done:
		_on_finished()  # sessie afsluiten: score bewaren
	else:
		quit_requested.emit()


## Camerahoek (uptilt) aanpassen tijdens het vliegen; wordt bewaard.
func _change_camera_angle(step: int) -> void:
	var cur := int(round(GameState.camera_angle_for(build)))
	GameState.camera_angle = clampi(cur + step, GameState.CAMERA_ANGLE_MIN, GameState.CAMERA_ANGLE_MAX)
	GameState.save_game()
	drone.set_camera_angle(GameState.camera_angle)
	hud.show_message("Camera angle %d°" % GameState.camera_angle, UI.BLUE, 0.8)
	Sound.play("click", 1.0 + step * 0.03)


## Gate-combo's: draai-tricks die tellen voor "trick door een gate" en "trick tussen twee gates".
const GATE_SPINS := ["Front Flip", "Back Flip", "Power Loop", "Roll", "Barrel Roll", "Split-S", "Reverse Split-S",
	"Matty Flip", "Juicy Flick", "Trippy Spin", "360 Yaw", "Corkscrew"]
var _last_gap_t := -99.0
var _last_spin_t := -99.0
var _last_spin := ""
var _spin_since_gap := ""
var _gate_chain := 0
var _through_done := false


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Survival en Starbreaker: trickpunten tellen niet en worden niet getoond of genoemd.
func _quiet_tricks() -> bool:
	return swarm != null or sb_training != null or dojo != null or (mp != null and mp.mode == "coop")


func _on_trick(n: String, p: int) -> void:
	if _quiet_tricks():
		if hud.trick_score:
			hud.trick_score = false
		# In de Dojo helemaal geen trick-geluiden (pure bewegingstraining)
		if not n.begins_with("Gap") and dojo == null:
			Sound.play("trick", 1.0, -8.0)
		return
	hud.add_feed("%s  +%d" % [n, p])
	if n in GATE_SPINS:
		var t := _now()
		_last_spin_t = t
		_last_spin = n
		_spin_since_gap = n
		# Trick vlak NA de gate afgemaakt (je was er middenin doorheen gevlogen)
		if t - _last_gap_t < 0.45 and not _through_done:
			_through_done = true
			_gate_trick_bonus(n, p)
	if not n.begins_with("Gap: "):
		_check_spots(n, false)
	if n.begins_with("Gap: "):
		Sound.play("gap")
	else:
		Sound.play("trick", 1.0 + 0.07 * mini(combo.entries.size(), 10))
	if lesson.is_empty() or lesson_done:
		return
	if n in lesson.tricks:
		lesson_reps += 1
		hud.set_lesson_progress(lesson_reps, lesson.reps)
		if lesson_reps >= int(lesson.reps):
			lesson_done = true
			var reward := GameState.complete_lesson(lesson.id, int(lesson.reward))
			Sound.play("fanfare")
			var msg := "%s LEARNED!" % lesson.title.to_upper()
			if reward > 0:
				msg += "  +%d credits" % reward
			hud.show_message(msg, UI.GOOD, 3.0)
			hud.lesson_complete()
		else:
			Sound.play("ding", 1.0 + lesson_reps * 0.05)
			hud.show_message("%s!  %d / %d" % [lesson.title, lesson_reps, lesson.reps], UI.YELLOW, 1.2)


func _on_armed_changed(is_armed: bool) -> void:
	if is_armed:
		hud.show_message("GO!", UI.GOOD, 0.8)
		timer_running = true
		Sound.play("arm")


func _on_crash(impact: float) -> void:
	if done:
		return
	crashes += 1
	combo.bail()
	Sound.play("crash", randf_range(0.9, 1.1))
	if drone.last_hit != "":
		hud.show_message("HIT: " + drone.last_hit + "!", UI.BAD, 1.2)
		drone.last_hit = ""
	else:
		hud.show_message("CRASH!  (%.0f km/h)" % (impact * 3.6), UI.BAD, 0.9)


func _drain_battery(delta: float) -> void:
	if batt_dead:
		return
	# Gas kost het meest; hoge snelheid (luchtweerstand) kost extra
	var sp := drone.linear_velocity.length() / maxf(level.s, 0.001)
	var drain := 0.55 + 0.9 * pow(drone.motor_output, 1.5) + clampf(sp * 0.025, 0.0, 0.8)
	batt_left = maxf(0.0, batt_left - drain * delta)
	drone.used_mah = (1.0 - batt_left / batt_budget) * drone.build.battery_mah()
	var charge := batt_left / batt_budget
	if batt_left <= 0.0:
		if land_t < 0.0:
			land_t = LAND_TIME
			Sound.play("arm", 0.6)
			hud.add_feed("Battery empty: cross the finish to bank your points!")
		land_t -= delta
		hud.batt_alert = 2
		hud.batt_land_t = land_t
		if land_t <= 0.0:
			_battery_dead()
	elif charge < 0.25:
		if hud.batt_alert < 1:
			Sound.play("arm", 0.8, -4.0)
		hud.batt_alert = 1
	else:
		hud.batt_alert = 0


## Accu op: motoren vallen uit, de drone stort neer, geen punten.
func _battery_dead() -> void:
	batt_dead = true
	hud.batt_alert = 0
	drone.input_enabled = false
	drone.motor_output = 0.0
	Sound.play("crash", 0.8)
	hud.show_message("BATTERY DEAD — NO POINTS", UI.BAD, 0.0)
	combo.bail()
	combo.score = 0
	extra_result["battery_dead"] = true
	await get_tree().create_timer(2.5).timeout
	if not done:
		combo.score = 0
		_on_finished()


func _reset_to_checkpoint() -> void:
	combo.bail()
	tricks.reset()
	# Trick School: ook het gate-pad terug naar het begin (geen half gehaalde gates meer)
	if trick_path != null:
		trick_path.restart("reset")
	drone.reset_to(level.respawn_transform())
	_race_prev_pos = Vector3.INF
	drone.input_enabled = true
	hud.show_message("Throttle down to arm", UI.TEXT, 2.0)


func _restart() -> void:
	if mp != null:
		# Resetting a network match would desync the two lap counters.
		return
	if is_circuit() and race_mode:
		race_next = 0
		race_started = false
		race_time = 0.0
		race_record = false
		_update_race_gates()
	level.last_checkpoint = 0
	if extras != null:
		extras.restart_run()
	combo.bail()
	combo.score = 0
	run_time = 0.0
	timer_running = false
	crashes = 0
	gaps_cleared = 0
	gate_hits.clear()
	drone.used_mah = 0.0
	batt_left = batt_budget
	land_t = -1.0
	batt_dead = false
	if race_battery:
		hud.batt_alert = 0
	_reset_to_checkpoint()


## Telt deze sessie als race met gates (de gewone race-levels, geen vrije vlucht of missie)?
func _gate_race() -> bool:
	return not free_mode and not race_mode and lesson.is_empty() and swarm == null and sb_training == null \
		and dojo == null and mp == null and level != null and not level.gate_slots.is_empty()


func _on_gate_slot(slot: int) -> void:
	if done or gate_hits.has(slot):
		return
	gate_hits[slot] = true
	if _gate_race():
		hud.add_feed("Gate %d/%d" % [gate_hits.size(), level.gate_slots.size()])


func _on_gap(gap_name: String, points: int) -> void:
	_check_spots(gap_name, true)
	if gap_name == "Stone Dodge":
		combo.add_trick("Stone Dodge", points)
		return
	gaps_cleared += 1
	if extras != null:
		extras.tight_bonus(points)
	# In races word je alleen nog high door een slang heen te vliegen (slangen-trip);
	# op de vrije maps blijven de oude trip-gaten (regenboog-trip).
	var tripping := level.trip_gaps.has(gap_name)
	var snake := gap_name.contains("Snake")
	if not free_mode:
		tripping = snake
	if tripping:
		(view_container.material as ShaderMaterial).set_shader_parameter("trip_style", 1 if snake else 0)
		if trip_time <= 0.0:
			if snake:
				hud.show_message("SSSNAKE TRIP!  2× points", Color(0.6, 1.0, 0.3), 1.5)
			else:
				hud.show_message("TRIPPING!  2× points", Color(1.0, 0.4, 0.9), 1.5)
			Sound.play("trip")
		trip_time = TRIP_DURATION
		combo.point_mult = 2.0
	combo.add_trick("Gap: " + gap_name, points)
	# Duik: eerst de hoge gate, binnen 3 s de lage = DIVE BOMB-bonus
	if gap_name == "Dive Drop":
		_dive_t = _now()
	elif gap_name == "Dive Bomb" and _now() - _dive_t < 3.0:
		_dive_t = -99.0
		combo.add_trick("DIVE BOMB", 1500)
		hud.show_message("DIVE BOMB!  +1500", Color(1.0, 0.7, 0.2), 1.4)
		Sound.play("fanfare", 1.4, -6.0)
	_gate_combo()


func _gate_combo() -> void:
	var t := _now()
	# 1. Trick tijdens het doorvliegen (net ervoor afgemaakt)
	_through_done = false
	if t - _last_spin_t < 0.45:
		_through_done = true
		_gate_trick_bonus(_last_spin, int(TrickDetector.POINTS.get(_last_spin, 250)))
	# 2. Twee gates vlak na elkaar: Gate Link, en met een trick ertussen: Trick Transfer
	if t - _last_gap_t < 2.0:
		_gate_chain += 1
		if _spin_since_gap != "" and not _through_done:
			var pts := 400 + int(TrickDetector.POINTS.get(_spin_since_gap, 250))
			combo.add_trick("%s Transfer" % _spin_since_gap, pts)
			hud.show_message("%s TRANSFER!  +%d" % [_spin_since_gap.to_upper(), pts], UI.YELLOW, 1.2)
			Sound.play("fanfare", 1.4, -8.0)
		else:
			combo.add_trick("Gate Link ×%d" % (_gate_chain + 1), 150 * _gate_chain)
	else:
		_gate_chain = 0
	_last_gap_t = t
	_spin_since_gap = ""


## Trick dwars door een gate: de punten van de trick nog een keer, plus een bonus.
func _gate_trick_bonus(n: String, p: int) -> void:
	var pts := p + 250
	combo.add_trick("%s Through the Gate" % n, pts)
	hud.show_message("%s THROUGH THE GATE!  +%d" % [n.to_upper(), pts], UI.YELLOW, 1.2)
	Sound.play("gap", 1.3)


func _on_combo_landed(points: int, entries: PackedStringArray) -> void:
	if _quiet_tricks():
		return
	if entries.size() >= 2:
		Sound.play("land", 1.0 if entries.size() < 5 else 1.12)
	if entries.size() >= 3:
		hud.show_message("%d-trick combo!  +%d" % [entries.size(), points], Color("ffd23f"), 1.2)


func _on_combo_bailed(lost: int) -> void:
	if lost > 0 and not _quiet_tricks():
		hud.add_feed("Combo lost (-%d)" % lost)
		Sound.play("bail")


## Voor de zwerm-survival: sessie meteen afronden (na game over).
func finish_now() -> void:
	_on_finished()


func _on_finished() -> void:
	if done:
		return
	if dojo != null:
		_quit_session()
		return
	done = true
	if mp != null:
		# Multiplayer: het potje regelt zelf het einde (wie won, terug naar het lobby-scherm)
		mp.local_finished(race_time)
		return
	combo.land()
	var lost := (swarm != null and swarm.over) or (sb_training != null and sb_training.over)
	Sound.play("done_soft" if lost else "done")
	var par: float = level_def.get("par", 60.0)
	var time_bonus := int(maxf(0.0, par - run_time) * 100.0)
	var clean_bonus := 1500 if crashes == 0 and not free_mode else 0
	if free_mode:
		time_bonus = 0
	if batt_dead:
		time_bonus = 0
		clean_bonus = 0
	combo.add_bonus(time_bonus + clean_bonus)
	if batt_dead:
		combo.score = 0
	# Survival/Starbreaker: trickpunten tellen niet mee (ook geen credits via de score)
	if swarm != null:
		combo.score = 0
	# Survival en de Starbreaker-simulator hebben een eigen eindpaneel: geen tekst eroverheen
	if not race_mode and swarm == null and sb_training == null:
		hud.show_message("SESSION DONE" if free_mode else ("TIME'S UP!" if level_def.has("time_limit") else "FINISH!"), UI.GOOD, 0.0)
	drone.input_enabled = false
	# Race-levels: gates en tijd vastleggen (alleen als je de race gehaald hebt)
	var gate_rec := false
	var tracked := _gate_race()
	if tracked and not batt_dead and not lost:
		gate_rec = GameState.record_gates(level_def.id, gate_hits.size(), level.gate_slots.size(), run_time)
	var result := {
		"level_id": level_def.id,
		"gates": gate_hits.size() if tracked else -1,
		"gates_total": level.gate_slots.size(),
		"gate_record": gate_rec,
		"score": combo.score,
		"time": run_time,
		"time_bonus": time_bonus,
		"clean_bonus": clean_bonus,
		"crashes": crashes,
		"gaps": gaps_cleared,
		"best_combo": combo.best_combo,
		"finished": true,
		"race": race_mode,
		"race_time": race_time,
		"race_record": race_record,
		"free": free_mode,
		"race_done": race_mode and race_next >= race_total(),
	}
	if swarm != null and extra_result.is_empty():
		extra_result = swarm.make_result()
	result.merge(extra_result, true)
	extras.finish_run(result)
	await get_tree().create_timer(0.1 if sb_training != null else 1.5).timeout
	run_finished.emit(result)


# ------------------------------------------------------------------ opbouw

func _build_viewport() -> void:
	view_container = SubViewportContainer.new()
	view_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_container.stretch = true
	view_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = PIXEL_SHADER
	view_container.material = mat
	add_child(view_container)

	viewport = SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.use_hdr_2d = false
	viewport.positional_shadow_atlas_size = 1024
	view_container.add_child(viewport)

	world = Node3D.new()
	viewport.add_child(world)
	_apply_pixel_size()


## Instellingen uit het pauzemenu meteen toepassen op de drone en het beeld.
func apply_live_settings() -> void:
	drone.camera.rotation_degrees.x = GameState.camera_angle_for(build)
	drone.camera.fov = GameState.fisheye_fov(build.camera_fov())
	_apply_pixel_size()
	if hud.osd_preset != "space":
		hud.set_preset(GameState.osd_preset)
	if extras != null:
		extras.apply_link_setting()


func _apply_pixel_size() -> void:
	var px := clampi(GameState.pixel_size, 1, 6)
	view_container.stretch_shrink = px
	var mat := view_container.material as ShaderMaterial
	mat.set_shader_parameter("pixel_size", float(px))
	mat.set_shader_parameter("dither_strength", 0.0 if px == 1 else 0.55)
	mat.set_shader_parameter("color_levels", 64.0 if px == 1 else 20.0)
	mat.set_shader_parameter("fisheye", GameState.fisheye_k())


func _build_environment() -> void:
	var th: Dictionary = Level.THEMES.get(level_def.get("theme", "home"), Level.THEMES["home"])
	var s: float = level_def.get("scale", 1.0)
	# Dag/nacht: keuze van de speler, tenzij de map zelf een vaste tijd heeft (bijv. zonsopgang).
	var tod: String = level_def.get("time_of_day", "day" if GameState.day_mode else "night")
	is_day = tod != "night" and tod != "evening"
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# Neon-gloed
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.6
	# Wat warmer licht: een vleugje oranje door het omgevingslicht.
	var warm := Color(1.0, 0.72, 0.5)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0 * s
	if not is_day:
		sky_mat.sky_top_color = th.sky_top
		sky_mat.sky_horizon_color = th.sky_horizon
		sky_mat.ground_horizon_color = th.sky_horizon
		sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
		sky_mat.sun_angle_max = 0.0
		sky_mat.sky_energy_multiplier = 0.6
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = (th.ambient as Color).lerp(warm * 0.35, 0.22)
		env.ambient_light_energy = 1.9
		env.tonemap_exposure = 1.2
		env.glow_hdr_threshold = 0.85
		env.fog_light_color = (th.fog as Color).lerp(Color(0.12, 0.07, 0.05), 0.2)
		env.fog_light_energy = 1.0
		env.fog_density = float(level_def.get("fog_density", 0.045)) / s
		# Maanlicht: zwak en blauw.
		sun.rotation_degrees = Vector3(-50.0, 25.0, 0.0)
		sun.light_color = Color(0.6, 0.68, 1.0)
		sun.light_energy = float(level_def.get("moon", 0.25))
		if tod == "evening":
			# Altijd avond: diepblauwe schemerlucht, warm gedimd omgevingslicht.
			sky_mat.sky_top_color = Color(0.05, 0.06, 0.16)
			sky_mat.sky_horizon_color = Color(0.32, 0.16, 0.2)
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
			env.ambient_light_color = Color(0.42, 0.28, 0.18)
			env.ambient_light_energy = 1.5
			env.fog_light_color = Color(0.2, 0.12, 0.08)
			sun.light_color = Color(1.0, 0.6, 0.4)
	else:
		var sunrise := tod == "sunrise"
		sky_mat.sky_top_color = Color(0.22, 0.38, 0.72) if not sunrise else Color(0.25, 0.3, 0.62)
		sky_mat.sky_horizon_color = Color(0.72, 0.8, 0.88) if not sunrise else Color(1.0, 0.62, 0.42)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
		sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.2)
		sky_mat.sun_angle_max = 30.0
		sky_mat.sky_energy_multiplier = 1.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.7
		env.ambient_light_color = Color(0.85, 0.82, 0.75)
		env.ambient_light_energy = 1.3 if level_def.get("indoor", false) else 0.9
		env.tonemap_exposure = 1.0
		env.glow_hdr_threshold = 1.2
		env.fog_light_color = sky_mat.sky_horizon_color
		env.fog_light_energy = 0.8
		env.fog_density = float(level_def.get("fog_density", 0.045)) * 0.25 / s
		sun.rotation_degrees = Vector3(-8.0, 160.0, 0.0) if sunrise else Vector3(-55.0, 35.0, 0.0)
		sun.light_color = Color(1.0, 0.7, 0.45) if sunrise else Color(1.0, 0.95, 0.85)
		sun.light_energy = 1.5 if sunrise else 1.7
		sun.directional_shadow_max_distance = 80.0 * s
		if level_def.get("day_style", "") == "tropical":
			# Tropisch eiland: diepblauwe lucht, warme lage zon, lange schaduwen.
			sky_mat.sky_top_color = Color(0.15, 0.4, 0.85)
			sky_mat.sky_horizon_color = Color(0.7, 0.86, 0.95)
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
			sky_mat.ground_bottom_color = Color(0.1, 0.25, 0.35)
			env.fog_light_color = Color(0.68, 0.82, 0.92)
			sun.rotation_degrees = Vector3(-42.0, 210.0, 0.0)
			sun.light_color = Color(1.0, 0.93, 0.8)
			sun.light_energy = 1.9
			sun.directional_shadow_max_distance = 140.0 * s
	if level_def.get("town_defense", false):
		_apply_hill_lighting(env, sky_mat, sun, s)
	if tod == "space":
		# Ruimte: zwart met sterren, nevel en een planeet; harde witte zon, geen mist.
		var ssm := ShaderMaterial.new()
		ssm.shader = load("res://shaders/space_sky.gdshader")
		sky.sky_material = ssm
		env.fog_enabled = false
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.45, 0.52, 0.7)
		env.ambient_light_energy = 0.75
		env.tonemap_exposure = 1.1
		env.glow_hdr_threshold = 0.9
		sun.rotation_degrees = Vector3(-35.0, 140.0, 0.0)
		sun.light_color = Color(1.0, 0.97, 0.92)
		sun.light_energy = 1.7
		sun.directional_shadow_max_distance = 160.0 * s
	if tod == "planet" or tod == "planet_night":
		# Calder's World (campagne 2): warme schemering, of nacht met een blauwe maan.
		sky.sky_material = sky_mat
		env.fog_enabled = true
		if tod == "planet":
			sky_mat.sky_top_color = Color(0.18, 0.3, 0.55)
			sky_mat.sky_horizon_color = Color(0.95, 0.62, 0.45)
			sky_mat.ground_horizon_color = Color(0.7, 0.5, 0.4)
			sky_mat.ground_bottom_color = Color(0.15, 0.14, 0.12)
			sky_mat.sun_angle_max = 25.0
			sky_mat.sky_energy_multiplier = 1.0
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.75
			env.ambient_light_energy = 0.95
			env.tonemap_exposure = 1.0
			env.glow_hdr_threshold = 1.1
			env.fog_light_color = Color(0.85, 0.62, 0.5)
			env.fog_light_energy = 0.9
			env.fog_density = 0.0018 / s
			sun.rotation_degrees = Vector3(-24.0, 205.0, 0.0)
			sun.light_color = Color(1.0, 0.8, 0.62)
			sun.light_energy = 1.7
		else:
			sky_mat.sky_top_color = Color(0.01, 0.015, 0.05)
			sky_mat.sky_horizon_color = Color(0.06, 0.08, 0.17)
			sky_mat.ground_horizon_color = Color(0.04, 0.05, 0.1)
			sky_mat.ground_bottom_color = Color(0.0, 0.0, 0.01)
			sky_mat.sun_angle_max = 0.0
			sky_mat.sky_energy_multiplier = 0.8
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.2, 0.24, 0.4)
			env.ambient_light_energy = 0.75
			env.tonemap_exposure = 1.25
			env.glow_hdr_threshold = 0.8
			env.fog_light_color = Color(0.03, 0.04, 0.09)
			env.fog_light_energy = 1.0
			env.fog_density = 0.005 / s
			sun.rotation_degrees = Vector3(-38.0, 60.0, 0.0)
			sun.light_color = Color(0.55, 0.65, 1.0)
			sun.light_energy = 0.45
		sun.directional_shadow_max_distance = 140.0 * s
	# Dynamic global illumination is disabled on every map for GPU/driver stability.
	# Also remove the expensive AO pass previously coupled to the GI toggle.
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	env.ssao_enabled = false
	# Survival: lucht met dagverloop (de SwarmGame zet de kleuren elke paar tellen bij)
	if level_def.get("daycycle", false):
		day_sky = ShaderMaterial.new()
		day_sky.shader = load("res://shaders/survival_sky.gdshader")
		sky.sky_material = day_sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	world.add_child(sun)
	sun_light = sun
	environment = env


## The kingdom is a soft, cloudy afternoon rather than the harsh arcade daylight.
## Keep enough fill light for spotting insects; only true emissive effects bloom.
func _apply_hill_lighting(env: Environment, sky_mat: ProceduralSkyMaterial, sun: DirectionalLight3D, s: float) -> void:
	sky_mat.sky_top_color = Color("#758b9b")
	sky_mat.sky_horizon_color = Color("#a1aaa5")
	sky_mat.ground_horizon_color = Color("#8d9c8b")
	sky_mat.ground_bottom_color = Color("#424b40")
	sky_mat.sky_energy_multiplier = 0.65
	sky_mat.sun_angle_max = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c6cdd1")
	env.ambient_light_energy = 0.65
	env.tonemap_exposure = 0.85
	env.glow_intensity = 0.25
	env.glow_strength = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.5
	env.fog_light_color = Color("#879990")
	env.fog_light_energy = 0.65
	env.fog_density = 0.0015 / s
	env.fog_sky_affect = 0.25
	sun.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	sun.light_color = Color("#fff1d9")
	sun.light_energy = 0.65
	sun.directional_shadow_max_distance = 100.0 * s
	sun.light_angular_distance = 1.5


func _build_dust() -> void:
	var s: float = level.s
	dust = GPUParticles3D.new()
	dust.amount = 120 if is_day else 450
	dust.lifetime = 5.0
	dust.preprocess = 5.0
	dust.local_coords = false
	dust.fixed_fps = 30
	dust.visibility_aabb = AABB(Vector3(-12, -6, -16) * s, Vector3(24, 12, 32) * s)

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(level.width * 0.6, level.height * 0.5, 8.0 * s)
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02 * s
	pm.initial_velocity_max = 0.12 * s
	pm.gravity = Vector3(0, 0.04 * s, 0)  # stof stijgt langzaam op, als vonken
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.0
	pm.turbulence_noise_scale = 2.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.08
	pm.scale_min = 0.6
	pm.scale_max = 1.4

	# Kleurverdeling: constant gradient = willekeurige keuze per deeltje.
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([DUST_COLORS[0][0], DUST_COLORS[1][0], DUST_COLORS[2][0]])
	g.colors = PackedColorArray([DUST_COLORS[0][1], DUST_COLORS[1][1], DUST_COLORS[2][1]])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt

	# Fade in/uit + lichte flikkering.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.4, 0.5, 0.6, 0.85, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8),
		Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	dust.process_material = pm

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.022 * s
	var mat := ShaderMaterial.new()
	mat.shader = FIREFLY_SHADER
	quad.material = mat
	dust.draw_pass_1 = quad
	if level_def.get("theme", "") == "jungle":
		_jungle_insects(pm, quad)
	world.add_child(dust)
	dust.global_position = drone.global_position


## Jungle: de "stof" wordt een stroom insecten die allemaal richting de uitgang (-Z) vliegt,
## plus een tweede zwerm grotere libellen/motten die je voorbij zoeven.
var insects: GPUParticles3D


func _jungle_insects(pm: ParticleProcessMaterial, quad: QuadMesh) -> void:
	var s: float = level.s
	pm.direction = Vector3(0, 0.05, -1)
	pm.spread = 14.0
	pm.initial_velocity_min = 1.2 * s
	pm.initial_velocity_max = 3.5 * s
	pm.gravity = Vector3.ZERO
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.emission_box_extents = Vector3(level.width * 0.55, level.height * 0.45, 12.0 * s)
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	# 60% groen, 30% oranje, 10% blauw
	g.offsets = PackedFloat32Array([0.0, 0.6, 0.9])
	g.colors = PackedColorArray([Color(0.4, 1.0, 0.3), Color(1.0, 0.5, 0.12), Color(0.25, 0.6, 1.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_initial_ramp = gt
	quad.size = Vector2.ONE * 0.028 * s
	dust.amount = 700

	# Libellen: klein meshje (lijfje + vleugels) dat met z'n lijf in de vliegrichting staat.
	insects = GPUParticles3D.new()
	insects.amount = 70
	insects.lifetime = 6.0
	insects.preprocess = 6.0
	insects.local_coords = false
	insects.visibility_aabb = AABB(Vector3(-14, -8, -30) * s, Vector3(28, 16, 50) * s)
	var ip := ParticleProcessMaterial.new()
	ip.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ip.emission_box_extents = Vector3(level.width * 0.5, level.height * 0.4, 14.0 * s)
	ip.direction = Vector3(0, 0, -1)
	ip.spread = 10.0
	ip.initial_velocity_min = 3.0 * s
	ip.initial_velocity_max = 6.0 * s
	ip.gravity = Vector3.ZERO
	ip.particle_flag_align_y = true
	ip.turbulence_enabled = true
	ip.turbulence_noise_strength = 2.0
	ip.turbulence_noise_scale = 1.5
	ip.turbulence_influence_min = 0.05
	ip.turbulence_influence_max = 0.12
	ip.scale_min = 0.7
	ip.scale_max = 1.3
	var ig := Gradient.new()
	ig.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ig.offsets = PackedFloat32Array([0.0, 0.6, 0.9])
	ig.colors = PackedColorArray([Color(0.4, 1.0, 0.3), Color(1.0, 0.5, 0.12), Color(0.25, 0.6, 1.0)])
	var igt := GradientTexture1D.new()
	igt.gradient = ig
	ip.color_initial_ramp = igt
	insects.process_material = ip
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0.09 * s
	# Lijf langs Y (wordt uitgelijnd op de snelheid), vleugels dwars.
	var tris := [
		Vector3(0, 0.6, 0), Vector3(-0.06, -0.6, 0), Vector3(0.06, -0.6, 0),
		Vector3(0, 0.25, 0), Vector3(-0.7, 0.35, 0.02), Vector3(-0.65, 0.1, 0.02),
		Vector3(0, 0.25, 0), Vector3(0.65, 0.1, 0.02), Vector3(0.7, 0.35, 0.02),
		Vector3(0, 0.05, 0), Vector3(-0.6, 0.0, 0.02), Vector3(-0.55, -0.2, 0.02),
		Vector3(0, 0.05, 0), Vector3(0.55, -0.2, 0.02), Vector3(0.6, 0.0, 0.02),
	]
	for p: Vector3 in tris:
		st.add_vertex(p * k)
	var im := st.commit()
	var imat := StandardMaterial3D.new()
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	imat.vertex_color_use_as_albedo = true
	imat.cull_mode = BaseMaterial3D.CULL_DISABLED
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	im.surface_set_material(0, imat)
	insects.draw_pass_1 = im
	world.add_child(insects)


# ------------------------------------------------------------------ vrij vliegen: spots en race

func _check_spots(name: String, is_gap: bool) -> void:
	if not free_mode or race_mode:
		return
	for sp in SpotChallenges.check(level_def.id, name, is_gap, drone.global_position, level.s):
		var reward := GameState.complete_spot(sp.id, int(sp.reward))
		hud.show_message("SPOT CLEARED: %s  +%d credits" % [sp.title, reward], UI.GOOD, 2.5)
		Sound.play("fanfare")


func is_circuit() -> bool:
	return int(level_def.get("circuit_laps", 0)) > 0


func race_total() -> int:
	var n := level.race_gates.size()
	return n * int(level_def.circuit_laps) + 1 if is_circuit() and n > 0 else n


func race_lap(passed: int) -> int:
	return mini(int(level_def.get("circuit_laps", 1)), 1 + maxi(passed - 1, 0) / maxi(level.race_gates.size(), 1))


func _expected_gate() -> int:
	if level.race_gates.is_empty():
		return -1
	return race_next % level.race_gates.size() if is_circuit() else race_next


## Continuous, one-direction gate crossing: at FPV speeds a thin Area3D can be skipped
## between ticks. Only the next gate can advance the race, including on subsequent laps.
func _check_circuit_segment(cur: Vector3) -> void:
	var prev := _race_prev_pos
	_race_prev_pos = cur
	if prev == Vector3.INF or not drone.armed or (mp != null and not mp.started):
		return
	var idx := _expected_gate()
	if idx < 0 or race_next >= race_total():
		return
	var gate: RaceGate = level.race_gates[idx]
	var a := gate.to_local(prev)
	var b := gate.to_local(cur)
	if a.z <= 0.0 or b.z > 0.0 or is_equal_approx(a.z, b.z):
		return
	var hit := a.lerp(b, a.z / (a.z - b.z))
	if absf(hit.x) <= gate.size.x * 0.5 and absf(hit.y) <= gate.size.y * 0.5:
		_on_race_gate(gate)


## Position within a lap sector, unlike the usual map's linear Z progress.
func circuit_sector_progress(p: Vector3, passed: int) -> float:
	var n := level.race_gates.size()
	if n == 0:
		return 0.0
	var a := level.spawn_transform.origin if passed == 0 else (level.race_gates[(passed - 1) % n] as RaceGate).global_position
	var b := (level.race_gates[passed % n] as RaceGate).global_position
	return clampf((p - a).dot(b - a) / maxf(a.distance_squared_to(b), 0.001), 0.0, 1.0)


func _on_race_gate(g: RaceGate) -> void:
	if done or race_next >= race_total() or g.index != _expected_gate() or (mp != null and not mp.started):
		return
	if race_next == 0:
		race_started = true
		hud.show_message("GO!", UI.GOOD, 0.8)
	race_next += 1
	if mp != null:
		mp.on_gate(race_next)
	Sound.play("checkpoint", 1.0 + minf(float(race_next), 25.0) * 0.02)
	var total := race_total()
	if race_next >= total:
		var record := GameState.record_race(level_def.id, race_time) if mp == null else false
		hud.show_message("FINISH  %s%s" % [UI.format_time(race_time), "  NEW RECORD!" if record else ""], UI.GOOD, 0.0)
		race_record = record
		_on_finished()
	elif is_circuit():
		if g.index == 0 and race_next > 1:
			Sound.play("fanfare", 1.25, -8.0)
		if g.index == 0:
			hud.add_feed("Lap %d/%d" % [race_lap(race_next), int(level_def.circuit_laps)])
	else:
		hud.add_feed("Gate %d/%d  %s" % [race_next, total, UI.format_time(race_time)])
	_update_race_gates()


var race_record: bool = false


func _update_race_gates() -> void:
	for g in level.race_gates:
		var rg := g as RaceGate
		if is_circuit():
			var idx := _expected_gate()
			if race_next >= race_total():
				rg.set_state("done")
			elif rg.index == idx:
				rg.set_state("next")
			elif rg.index == (idx + 1) % level.race_gates.size():
				rg.set_state("after")
			else:
				rg.set_state("later")
		elif rg.index < race_next:
			rg.set_state("done")
		elif rg.index == race_next:
			rg.set_state("next")
		elif rg.index == race_next + 1:
			rg.set_state("after")
		else:
			rg.set_state("later")
