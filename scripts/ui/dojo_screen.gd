class_name DojoScreen
extends Control
## Eigen scherm voor de Dojo (losse spelmodus op het startscherm): verder met de 100 levels,
## of los oefenen (Laser Survival, Endless Gates, Parkour Run). Bovenin de tabbladen.

signal play_level(lv: int)
signal practice(mode: String)
signal open_garage
signal back
signal go_tab(i: int)

const COL := Color("ff5a3d")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	_build_backdrop()
	add_child(ModeSelect.tabs(2, func(i: int) -> void: go_tab.emit(i)))
	var build := GameState.current_build()
	var err := build.validate()
	var left := UI.side_panel(self, true, 460.0)
	left.add_theme_constant_override("separation", 12)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", -16)
	title.add_child(UI.neon_label("DOJO", 84, COL))
	title.add_child(UI.neon_label("TRAINING", 46, Color("ffd23f")))
	left.add_child(title)
	left.add_child(UI.label("Pure movement training · no guns, no upgrades", 16, UI.DIM))
	var cleared := GameState.dojo_cleared
	left.add_child(UI.label("Levels cleared: %d / %d" % [cleared, DojoTraining.MAX_LEVEL], 18, Color("ffd23f")))
	var next := mini(cleared + 1, DojoTraining.MAX_LEVEL)
	var cont := UI.button("▶  %s  ·  LEVEL %d" % ["START" if cleared == 0 else "CONTINUE", next], func() -> void: play_level.emit(next), 26)
	cont.disabled = err != ""
	left.add_child(cont)
	left.add_child(UI.label("Dodge, gates and laser parkour, level after level.\nPick any unlocked level from the pause menu.", 14, UI.DIM))
	left.add_child(UI.label(" ", 6))
	left.add_child(UI.neon_label("PRACTICE", 28, Color("5ad1ff")))
	for pm: Array in [["LASER SURVIVAL", "dodge", "Dodge the lasers as long as you can"],
			["ENDLESS GATES", "gates", "A new circuit every lap"],
			["PARKOUR RUN", "laser", "Laser course after laser course"]]:
		var mode := String(pm[1])
		var bst := float(GameState.dojo_best.get(mode, 0.0))
		var best := ("best %.1f s" % bst if mode == "dodge" else "best %d rounds" % int(bst)) if bst > 0.0 else "no record yet"
		var b := UI.button("%s   ·   %s" % [pm[0], best], func() -> void: practice.emit(mode), 18)
		b.tooltip_text = String(pm[2])
		b.disabled = err != ""
		left.add_child(b)
	if err != "":
		var el := UI.label("⚠ " + err + " Go to the garage.", 16, UI.BAD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(el)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(fill)
	var row := UI.hbox(8)
	var g := UI.button("GARAGE", func() -> void: open_garage.emit(), 18)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(g)
	var bk := UI.button("◀ START SCREEN", func() -> void: back.emit(), 18)
	bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bk)
	left.add_child(row)
	cont.grab_focus.call_deferred()


var _cam: Camera3D
var _t := 0.0


## Achtergrond: de echte dojo (zelfde map als in het spel).
func _build_backdrop() -> void:
	add_child(View.new())
	# Iets donkerder, zodat de knoppen goed leesbaar blijven
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.18)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)


## De dojo in 3D met een camera die langzaam door de zaal draait. Ook gebruikt in het
## Dojo-vak van het startscherm.
class View:
	extends SubViewportContainer
	var _cam: Camera3D
	var _t := 0.0
	var radius := 13.0

	func _ready() -> void:
		stretch = true
		stretch_shrink = 2
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.own_world_3d = true
		add_child(vp)
		var env := Environment.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.32, 0.5, 0.78)
		sky_mat.sky_horizon_color = Color(0.85, 0.78, 0.7)
		sky_mat.ground_horizon_color = Color(0.85, 0.78, 0.7)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.9
		env.glow_enabled = true
		env.glow_intensity = 0.5
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.88, 0.72)
		sun.light_energy = 1.3
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 80.0
		sun.rotation_degrees = Vector3(-42, 35, 0)
		vp.add_child(sun)
		var level := Level.new()
		vp.add_child(level)
		level.build(load("res://scripts/main.gd").dojo_def(1))
		_cam = Camera3D.new()
		_cam.fov = 70.0
		vp.add_child(_cam)
		_cam.current = true
		_place()

	func _place() -> void:
		# Rustige rondgang door de zaal, op ooghoogte van een drone die net is opgestegen
		var a := _t * 0.06 + 0.4
		_cam.position = Vector3(sin(a) * radius, 3.2 + sin(_t * 0.2) * 0.6, cos(a) * radius)
		_cam.look_at(Vector3(-sin(a) * 4.0, 2.2, -cos(a) * 4.0), Vector3.UP)

	func _process(delta: float) -> void:
		_t += delta
		_place()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back.emit()
