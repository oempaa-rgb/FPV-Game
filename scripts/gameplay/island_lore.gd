class_name IslandLore
extends CanvasLayer
## Het verhaal van het Verloren Eiland tijdens het vliegen.
##
## - Bij de start praat Dr. Mara Vos (vanaf het schip Kestrel) je via de radio bij.
## - Kom je bij een locatie (fabriek, ziekenhuis, bunker…), dan vertelt ze wat ze ziet.
## - Overal liggen bandrecorders met een lichtzuil: vlieg erlangs en je hoort een logboek.
## - Tekst verschijnt letter voor letter in een radio-paneel. Als je pc een Nederlandse
##   stem heeft (Windows: Instellingen > Tijd en taal > Spraak), wordt alles ook voorgelezen.
##
## Gevonden locaties en logboeken worden bewaard (GameState.spots_done, met "lore_"-id's).

const VOS := "DR. MARA VOS  ·  KESTREL"
const VOS_COLOR := Color("ffb347")
const LOG_COLOR := Color("7dff9a")
const SYS_COLOR := Color("9ad7ff")

var map: IslandMap
var drone: Drone
var hud: HUD
var combo: ComboSystem
var s: float = 1.0

var _queue: Array = []  # {who, text, color, pitch}
var _cur: Dictionary = {}
var _shown: float = 0.0
var _hold: float = 0.0
var _check_t: float = 0.0
var _time: float = 0.0
var _intro_done := false
var _heard: Dictionary = {}  # deze sessie al verteld
var _all_done_told := false
var _voice := ""
var _tts := false

var _panel: PanelContainer
var _who: Label
var _text: Label
var _counter: Label
var _hint: Label


func setup(the_map: IslandMap, the_drone: Drone, the_hud: HUD, the_combo: ComboSystem, scale: float) -> void:
	map = the_map
	drone = the_drone
	hud = the_hud
	combo = the_combo
	s = scale


func _ready() -> void:
	layer = 11
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.05, 0.82)
	sb.border_color = VOS_COLOR
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.position = Vector2(-400, 64)
	_panel.custom_minimum_size = Vector2(800, 0)
	_panel.size = Vector2(800, 90)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	root.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)
	_who = UI.label("", 15, VOS_COLOR, 0)
	vb.add_child(_who)
	_text = UI.label("", 21, UI.TEXT, 4)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(770, 0)
	vb.add_child(_text)
	_counter = UI.label("", 15, SYS_COLOR, 6)
	_counter.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_counter.position = Vector2(-330, 70)
	_counter.size = Vector2(300, 60)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_counter)
	_hint = UI.label("", 14, UI.DIM, 4)
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.position = Vector2(-330, 112)
	_hint.size = Vector2(300, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_hint)
	_setup_voice()
	_update_counter()
	# Logboeken die al eerder gevonden zijn: lichtzuil uit (je kunt ze wel opnieuw beluisteren)
	for lg: Dictionary in map.logs:
		if GameState.spots_done.has("lore_" + String(lg.id)):
			_beam_off(lg)


func _setup_voice() -> void:
	if not GameState.lore_voice or DisplayServer.get_name() == "headless":
		return
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	var voices := DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		return
	_voice = voices[0]
	_tts = true


func say(who: String, lines: Array, color: Color, pitch: float = 1.0, kind: String = "") -> void:
	# Vlieg je snel langs meerdere locaties, dan vervalt de nog niet gestarte uitleg van de vorige.
	if kind == "loc":
		_queue = _queue.filter(func(q: Dictionary) -> bool: return q.kind != "loc")
	for ln: String in lines:
		_queue.append({who = who, text = ln, color = color, pitch = pitch, kind = kind})


func _process(delta: float) -> void:
	if map == null or drone == null:
		return
	_time += delta
	if not _intro_done and _time > 2.0:
		_intro_done = true
		Sound.play("radio")
		say(VOS, [
			"Dr. Vos here, from the Kestrel. Can you hear me? Good.",
			"Ten years ago the research station on this island suddenly went dark. No distress call. Just a radio signal that has said the same thing every night since.",
			"Fly around, look everywhere, and find the tape recorders they left behind. You'll spot them by the pillar of light.",
			"We need to know what happened here."], VOS_COLOR)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.2
		_check_triggers()
	_update_panel(delta)
	# Ledjes van de recorders laten knipperen
	var on := fmod(_time, 1.0) < 0.5
	for lg: Dictionary in map.logs:
		var n: Node3D = lg.node
		if is_instance_valid(n):
			var led := n.get_node_or_null("Led") as Node3D
			if led != null:
				led.visible = on


func _check_triggers() -> void:
	var p := drone.global_position / s
	for lp: Dictionary in map.lore_points:
		if _heard.has(lp.id):
			continue
		var c: Vector3 = lp.pos
		if Vector2(p.x, p.z).distance_to(Vector2(c.x, c.z)) < float(lp.radius) and p.y > float(lp.y_min) and p.y < float(lp.y_max):
			_heard[lp.id] = true
			var first := not GameState.spots_done.has("lore_" + String(lp.id))
			if first:
				GameState.complete_spot("lore_" + String(lp.id), 50)
				combo.add_bonus(1000)
			hud.show_message("LOCATION DISCOVERED: %s" % String(lp.name).to_upper() if first else String(lp.name).to_upper(), VOS_COLOR, 2.5)
			Sound.play("radio")
			say(VOS, lp.lines, VOS_COLOR, 1.0, "loc")
			_update_counter()
	for lg: Dictionary in map.logs:
		if _heard.has(lg.id):
			continue
		var c: Vector3 = lg.pos
		if p.distance_to(c) < 3.2:
			_heard[lg.id] = true
			var first := not GameState.spots_done.has("lore_" + String(lg.id))
			if first:
				GameState.complete_spot("lore_" + String(lg.id), 150)
				combo.add_bonus(2500)
			_beam_off(lg)
			var n := _count_logs()
			hud.show_message("LOGBOOK %d/%d FOUND" % [n, map.logs.size()], LOG_COLOR, 2.5)
			Sound.play("ding")
			var who := "LOGBOOK  ·  " + String(lg.who).to_upper()
			var pitch := 0.85 if String(lg.who).contains("Halden") or String(lg.who).contains("Doran") or String(lg.who).contains("Okafor") or String(lg.who).contains("Varga") else 1.12
			if String(lg.who).contains("Lotte"):
				pitch = 1.35
			say(who, lg.lines, LOG_COLOR, pitch)
			_update_counter()
			if n == map.logs.size() and not _all_done_told:
				_all_done_told = true
				say(VOS, [
					"That was the last one. Now we know the whole story.",
					"They had an antidote, and they stayed anyway. Maybe they're still alive, somewhere high up in those trees.",
					"Come on back to the boat, pilot. Some islands are better left alone. But... feel free to fly another lap."], VOS_COLOR)


func _count_logs() -> int:
	var n := 0
	for lg: Dictionary in map.logs:
		if GameState.spots_done.has("lore_" + String(lg.id)):
			n += 1
	return n


func _count_places() -> int:
	var n := 0
	for lp: Dictionary in map.lore_points:
		if GameState.spots_done.has("lore_" + String(lp.id)):
			n += 1
	return n


func _update_counter() -> void:
	_counter.text = "LOCATIONS  %d/%d\nLOGBOOKS  %d/%d" % [_count_places(), map.lore_points.size(), _count_logs(), map.logs.size()]
	_hint.text = "" if _count_logs() == map.logs.size() else "follow the pillars of light"


func _beam_off(lg: Dictionary) -> void:
	var n: Node3D = lg.node
	if not is_instance_valid(n):
		return
	for nm in ["Beam", "Glow"]:
		var b := n.get_node_or_null(nm) as Node3D
		if b != null:
			b.visible = false


func _update_panel(delta: float) -> void:
	if _cur.is_empty():
		if _queue.is_empty():
			_panel.modulate.a = maxf(0.0, _panel.modulate.a - delta * 2.0)
			return
		_cur = _queue.pop_front()
		_shown = 0.0
		_hold = 0.0
		_who.text = _cur.who
		_who.add_theme_color_override("font_color", _cur.color)
		(_panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = _cur.color
		_text.text = _cur.text
		_text.visible_characters = 0
		if _tts:
			DisplayServer.tts_speak(_cur.text, _voice, int(GameState.vol_master * 80.0), float(_cur.pitch), 1.05, 0, false)
	_panel.modulate.a = minf(1.0, _panel.modulate.a + delta * 4.0)
	var total: int = String(_cur.text).length()
	_shown += delta * 42.0
	_text.visible_characters = int(_shown)
	if int(_shown) >= total:
		_hold += delta
		var need := maxf(2.2, total * 0.035)
		var speaking := _tts and DisplayServer.tts_is_speaking()
		if _hold > need and not speaking:
			_cur = {}


func _exit_tree() -> void:
	if _tts:
		DisplayServer.tts_stop()
