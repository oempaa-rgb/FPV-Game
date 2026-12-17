class_name SBVoice
extends CanvasLayer
## Radiogesprekken met stem (text-to-speech van het besturingssysteem) en ondertitels.
## Elk personage (zie SBStory.CAST) heeft een eigen kleur, portret, stemhoogte en, als je
## computer meerdere Engelse stemmen heeft, een eigen stem.
##
## say([["reyes", "tekst"], ...]) zet regels in de wachtrij; skip() slaat de huidige regel over.

signal line_started(who: String)
signal queue_finished

var _queue: Array = []
var _cur: Dictionary = {}
var _shown := 0.0
var _hold := 0.0
var _tts := false
var _voices: PackedStringArray = []
var _panel: PanelContainer
var _who: Label
var _text: Label
var _portrait: Portrait
var _time := 0.0
## Groot (briefing-scherm) of klein (tijdens het vliegen).
var big := false
var muted := false
## Horizontale plek van het ondertitelpaneel (0..1 van de schermbreedte).
var anchor_x := 0.5


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.06, 0.82)
	sb.border_color = Color(1, 1, 1)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := 820.0 if big else 640.0
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.anchor_left = anchor_x
	_panel.anchor_right = anchor_x
	_panel.offset_left = -w * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_top = -(210.0 if big else 250.0)
	_panel.offset_bottom = -(70.0 if big else 128.0)
	root.add_child(_panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	_panel.add_child(hb)
	_portrait = Portrait.new()
	_portrait.custom_minimum_size = Vector2(96, 96) if big else Vector2(74, 74)
	hb.add_child(_portrait)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	_who = UI.label("", 18 if big else 15, Color.WHITE, 3)
	vb.add_child(_who)
	_text = UI.label("", 22 if big else 18, UI.TEXT, 4)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_text)
	_panel.modulate.a = 0.0
	_setup_tts()


func _setup_tts() -> void:
	if muted or not GameState.lore_voice or DisplayServer.get_name() == "headless":
		return
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return
	_voices = DisplayServer.tts_get_voices_for_language("en")
	_tts = not _voices.is_empty()


func say(lines: Array) -> void:
	for ln: Array in lines:
		_queue.append({who = String(ln[0]), text = String(ln[1])})


## Wachtrij leeg maken en meteen deze regels zeggen.
func say_now(lines: Array) -> void:
	clear()
	say(lines)


func clear() -> void:
	_queue.clear()
	_cur = {}
	if _tts:
		DisplayServer.tts_stop()


func busy() -> bool:
	return not _cur.is_empty() or not _queue.is_empty()


func skip() -> void:
	if _cur.is_empty():
		return
	if _tts:
		DisplayServer.tts_stop()
	if _shown < String(_cur.text).length():
		_shown = 9999.0
	else:
		_cur = {}


func _process(delta: float) -> void:
	_time += delta
	if _cur.is_empty():
		if _queue.is_empty():
			_panel.modulate.a = maxf(0.0, _panel.modulate.a - delta * 3.0)
			return
		_start(_queue.pop_front())
	_panel.modulate.a = minf(1.0, _panel.modulate.a + delta * 5.0)
	var total: int = String(_cur.text).length()
	_shown += delta * 48.0
	_text.visible_characters = int(_shown)
	var speaking := _tts and DisplayServer.tts_is_speaking()
	_portrait.talk = speaking or int(_shown) < total
	if int(_shown) >= total:
		_hold += delta
		var need := maxf(1.6, total * 0.03)
		if _hold > need and not speaking:
			_cur = {}
			if _queue.is_empty():
				queue_finished.emit()


func _start(c: Dictionary) -> void:
	_cur = c
	_shown = 0.0
	_hold = 0.0
	var who: Dictionary = SBStory.CAST.get(c.who, SBStory.CAST.reyes)
	_who.text = String(who.name)
	_who.add_theme_color_override("font_color", who.col)
	(_panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(who.col, 0.9)
	_text.text = c.text
	_text.visible_characters = 0
	_portrait.who = String(c.who)
	_portrait.queue_redraw()
	Sound.play("radio", 1.0, -10.0)
	line_started.emit(String(c.who))
	if _tts:
		var v := _voices[int(who.voice) % _voices.size()]
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(c.text, v, int(GameState.vol_master * 85.0), float(who.pitch), float(who.rate), 0, false)


func _exit_tree() -> void:
	if _tts:
		DisplayServer.tts_stop()


## Portret: getekend hologram met initiaal, ring en een geluidsbalkje als iemand praat.
class Portrait:
	extends Control
	var who := "reyes"
	var talk := false
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var c: Dictionary = SBStory.CAST.get(who, SBStory.CAST.reyes)
		var col: Color = c.col
		var sz := size
		var ctr := sz * 0.5
		var r := minf(sz.x, sz.y) * 0.46
		draw_rect(Rect2(Vector2.ZERO, sz), Color(col, 0.08))
		# Scanlijnen
		var y := fmod(_t * 14.0, 4.0)
		while y < sz.y:
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(col, 0.07), 1.0)
			y += 4.0
		draw_arc(ctr, r, 0, TAU, 48, Color(col, 0.8), 2.0)
		draw_arc(ctr, r * 0.86, _t * 0.8, _t * 0.8 + PI * 1.2, 24, Color(col, 0.45), 2.0)
		# Silhouet: hoofd en schouders
		var head := ctr + Vector2(0, -r * 0.18)
		draw_circle(head, r * 0.3, Color(col, 0.35))
		var sh := PackedVector2Array()
		for k in 17:
			var a := PI + PI * k / 16.0
			sh.append(ctr + Vector2(cos(a) * r * 0.62, r * 0.78 + sin(a) * r * 0.5))
		draw_colored_polygon(sh, Color(col, 0.28))
		var f := ThemeDB.fallback_font
		var fs := int(r * 0.7)
		var ini := String(c.initials)
		var tw := f.get_string_size(ini, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(f, head + Vector2(-tw * 0.5, fs * 0.36), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lightened(0.4), 0.95))
		if talk:
			for k in 7:
				var hgt := (0.25 + 0.75 * absf(sin(_t * (9.0 + k * 1.7) + k))) * r * 0.32
				var x := ctr.x - r * 0.55 + k * r * 0.18
				draw_rect(Rect2(x, sz.y - 6.0 - hgt, r * 0.1, hgt), Color(col, 0.9))
