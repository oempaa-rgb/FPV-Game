class_name TrickCoach
extends CanvasLayer
## Trick School: Coach Mika kijkt mee terwijl je oefent.
##
## - Tips: bij het begin, als je gas geeft terwijl je op je kop hangt, als je crasht, als je een gate
##   mist of de spookdrone niet volgt, en als je lang niets laat zien.
## - Complimenten: bij gelukte tricks, mooie stukken van het gate-pad en geslaagde lessen.
## - Uitdagingen: na je eerste gelukte trick krijg je er telkens één (met credits als beloning,
##   één keer per les per uitdaging; bijgehouden in GameState.coach_done).
##
## Alles alleen als tekst (geen voorleesstem), met een korte piep per paar letters.

const NAME := "COACH MIKA"
const COL := Color(0.35, 1.0, 0.75)

var session: FlightSession
var drone: Drone
var lesson: Dictionary = {}
var path: TrickPath

var _panel: PanelContainer
var _text: Label
var _chal_label: Label
var _face: Control
var _blip: AudioStreamPlayer
var _queue: Array[String] = []
var _cur := ""
var _shown := 0.0
var _hold := 0.0
var _talk := 0.0

var _cd: Dictionary = {}  # categorie -> tijdstip waarop die weer mag
var _t := 0.0
var _inv_hot := 0.0
var _last_rep_t := -999.0
var _reps := 0
var _rep_times: Array[float] = []
var _combo_reps := 0
var _ok_streak := 0
var _hint_i := 0
var _armed_t := 0.0

var _chals: Array[Dictionary] = []
var _chal: Dictionary = {}
var _chal_wait := -1.0

const PRAISE := [
	"Yes! That's the one!", "Clean! Really clean.", "Look at you go!", "Smooth as butter.",
	"That's how the pros do it.", "Beautiful. Again?", "Nailed it!", "Ooh, crispy!",
]
const CRASH_TIPS := [
	"Shake it off! Start with a bit more height next time.",
	"Crashes are part of learning. Same move, a little smoother.",
	"Almost! Catch it earlier with throttle when you come out of the move.",
	"No stress. Take off, breathe, try again.",
]


func setup(s: FlightSession, the_path: TrickPath) -> void:
	session = s
	drone = s.drone
	lesson = s.lesson
	path = the_path


func _ready() -> void:
	layer = 11
	_build_ui()
	session.combo.trick_performed.connect(_on_trick)
	session.combo.combo_landed.connect(func(_p: int, _e: PackedStringArray) -> void: _combo_reps = 0)
	session.combo.combo_bailed.connect(func(_l: int) -> void: _combo_reps = 0)
	drone.crashed.connect(_on_crash)
	if path != null:
		path.gate_hit.connect(_on_gate_hit)
		path.gate_missed.connect(_on_gate_missed)
		path.path_started.connect(func() -> void: _say_cd("start", 12.0, "Here we go! Follow the yellow gate."))
		path.path_done.connect(_on_path_done)
		path.path_reset.connect(_on_path_reset)
	if lesson.is_empty():
		say("Free practice! Try anything you like. I'll cheer you on.")
		return
	_make_challenges()
	say("Hi, I'm Coach Mika. Today we learn the %s!" % String(lesson.title))
	if path != null:
		say("The gates show the move step by step. Fly through them in order, starting at the yellow gate above the light pillar.")
		say("In every gate hangs a little ghost drone: orange nose = front, yellow fin = top. Match its angle!")
	say("Tip: " + String(lesson.tip))


# =================================================================== UI

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.05, 0.78)
	sb.border_color = Color(COL, 0.8)
	sb.border_width_left = 4
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.offset_left = 24
	_panel.offset_top = -340
	_panel.offset_right = 504
	_panel.offset_bottom = -200
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var hb := UI.hbox(10)
	_panel.add_child(hb)
	_face = CoachFace.new()
	_face.custom_minimum_size = Vector2(72, 72)
	_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(_face)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)
	vb.add_child(UI.label(NAME, 14, COL, 3))
	_text = UI.label("", 17, UI.TEXT, 3)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(370, 0)
	vb.add_child(_text)
	_chal_label = UI.label("", 15, UI.YELLOW, 3)
	_chal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chal_label.custom_minimum_size = Vector2(370, 0)
	_chal_label.visible = false
	vb.add_child(_chal_label)
	_panel.modulate.a = 0.0
	_blip = AudioStreamPlayer.new()
	_blip.bus = "SFX"
	_blip.stream = Sound.stream("blip")
	add_child(_blip)


func say(line: String) -> void:
	if _queue.size() < 4:
		_queue.append(line)


## Meteen zeggen (huidige zin afbreken), bv. bij een crash.
func say_now(line: String) -> void:
	_queue.clear()
	_cur = ""
	say(line)


func _say_cd(cat: String, cd: float, line: String, now := false) -> void:
	if _t < float(_cd.get(cat, -1.0)):
		return
	_cd[cat] = _t + cd
	if now:
		say_now(line)
	else:
		say(line)


func _process(delta: float) -> void:
	_t += delta
	_watch(delta)
	_update_challenge(delta)
	if _cur == "":
		if _queue.is_empty():
			_panel.modulate.a = maxf(0.25 if _chal_label.visible else 0.0, _panel.modulate.a - delta * 1.5)
			_talk = 0.0
			(_face as CoachFace).talk = 0.0
			return
		_cur = _queue.pop_front()
		_shown = 0.0
		_hold = 0.0
		_text.text = _cur
		_text.visible_characters = 0
	_panel.modulate.a = minf(1.0, _panel.modulate.a + delta * 5.0)
	var before := int(_shown)
	_shown += delta * 45.0
	_text.visible_characters = int(_shown)
	if int(_shown) > before and int(_shown) <= _cur.length() and int(_shown) % 3 == 0:
		_blip.pitch_scale = randf_range(1.25, 1.45)
		_blip.volume_db = -14.0
		_blip.play()
	_talk += delta
	(_face as CoachFace).talk = 1.0 if int(_shown) < _cur.length() else 0.0
	if int(_shown) >= _cur.length():
		_hold += delta
		if _hold > maxf(1.8, _cur.length() * 0.045):
			_cur = ""


# =================================================================== meekijken

func _watch(delta: float) -> void:
	if drone == null or not drone.armed:
		_armed_t = 0.0
		return
	_armed_t += delta
	# Gas geven terwijl je op je kop hangt
	var up := drone.global_transform.basis.y.normalized()
	if up.dot(Vector3.UP) < -0.5 and float(drone.sticks.get("throttle", 0.0)) > 0.65:
		_inv_hot += delta
		if _inv_hot > 0.35:
			_say_cd("inv", 12.0, "Throttle DOWN while you're upside down! Throttle pushes you toward the ground now.", true)
	else:
		_inv_hot = 0.0
	# Lang niets? Een stap uit de les als geheugensteuntje.
	if not lesson.is_empty() and _armed_t > 20.0 and _t - _last_rep_t > 25.0:
		var steps: Array = lesson.steps
		if not steps.is_empty():
			_say_cd("hint", 22.0, "Remember: " + String(steps[_hint_i % steps.size()]))
			_hint_i += 1


func _is_lesson_trick(n: String) -> bool:
	return not lesson.is_empty() and n in (lesson.tricks as Array)


func _on_trick(n: String, _p: int) -> void:
	if n.begins_with("Gap: "):
		return
	if lesson.is_empty():
		if randf() < 0.35:
			_say_cd("free", 6.0, "%s! %s" % [n, PRAISE.pick_random()])
		return
	if not _is_lesson_trick(n):
		return
	_reps += 1
	_combo_reps += 1
	_last_rep_t = _t
	_rep_times.append(_t)
	var need := int(lesson.reps)
	if _reps == need:
		say_now("You've got it! %s learned. Now let's make it look good." % String(lesson.title))
	elif _reps < need:
		say_now("%s  That's %d of %d." % [PRAISE.pick_random(), _reps, need])
	else:
		_say_cd("praise", 5.0, PRAISE.pick_random(), true)
	_check_trick_challenges()
	if _chal.is_empty() and _chal_wait < 0.0 and not _chals.is_empty():
		_chal_wait = 3.5


func _on_crash(_impact: float) -> void:
	_ok_streak = 0
	var line: String = CRASH_TIPS.pick_random()
	if path != null and path.next_idx > 0:
		line += " Back to the START gate."
	_say_cd("crash", 7.0, line, true)
	if path != null:
		path.restart("crash")


func _on_gate_hit(i: int, ok: bool) -> void:
	if ok:
		_ok_streak += 1
		if _ok_streak % 4 == 0:
			_say_cd("streak", 5.0, ["Nice line!", "Right on the ghost!", "Perfect angle, keep going!", "You're glued to the line!"].pick_random())
		return
	_ok_streak = 0
	var tip := "Line up with the ghost drone: same angle, same direction."
	match String(path.gates[i].axis):
		"z":
			tip = "Match the ghost: roll with the RIGHT stick sideways, a bit at a time."
		"x":
			tip = "Match the ghost: RIGHT stick forward or back for the flip. Throttle low!"
		"y":
			tip = "Match the ghost: LEFT stick sideways to yaw. Keep your throttle steady."
		"d":
			tip = "Match the ghost: push the RIGHT stick diagonally."
	_say_cd("att", 6.0, tip)


func _on_gate_missed(_i: int) -> void:
	_ok_streak = 0
	_say_cd("miss", 6.0, "Missed one! Small, calm corrections. The yellow gate is always your next target.")


func _on_path_done(hits: int, matched: int, total: int) -> void:
	var line: String
	if hits == total and matched >= total - 1:
		line = "PERFECT LINE! %d/%d gates, ghost matched. You're a natural!" % [hits, total]
	elif hits >= total - 2:
		line = "Great run! %d/%d gates, %d with the right angle. Again, a little smoother!" % [hits, total, matched]
	else:
		line = "%d/%d gates. Go slower: one gate at a time, then speed up." % [hits, total]
	say_now(line)
	if _chal.get("id", "") == "line" and hits >= total - 1 and matched >= int(ceil(total * 0.7)):
		_challenge_done()


func _on_path_reset(reason: String) -> void:
	if reason == "crash":
		return
	_say_cd("reset", 8.0, "Lost the line? No problem: start again at the yellow START gate (the light pillar).")


# =================================================================== uitdagingen

func _make_challenges() -> void:
	var t := String(lesson.title)
	if path != null:
		_chals.append({id = "line", text = "Fly the whole gate line and match the ghost in 70% of the gates.", reward = 100})
	_chals.append({id = "b2b", text = "Land the %s twice within 5 seconds." % t, reward = 100})
	_chals.append({id = "combo3", text = "Land the %s 3 times in ONE combo (don't let the combo drop)." % t, reward = 150})
	_chals.append({id = "speed", text = "Land the %s 3 times within 30 seconds. Go!" % t, reward = 150, time = 30.0})


func _key(c: Dictionary) -> String:
	return String(lesson.id) + ":" + String(c.id)


func _update_challenge(delta: float) -> void:
	if _chal_wait >= 0.0:
		_chal_wait -= delta
		if _chal_wait < 0.0:
			_next_challenge()
	if _chal.is_empty():
		return
	if _chal.has("time"):
		if not bool(_chal.paused):
			_chal.left = float(_chal.left) - delta
		_chal_label.text = "CHALLENGE: %s  (%d s)" % [_chal.text, int(ceil(maxf(0.0, float(_chal.left))))]
		if float(_chal.left) <= 0.0:
			say_now("Time's up! Again: the timer starts with your next one.")
			_chal.left = float(_chal.time)
			_chal.count = 0
			_chal.paused = true


func _next_challenge() -> void:
	if _chals.is_empty():
		return
	_chal = _chals.pop_front()
	_chal.count = 0
	_chal.start = _t
	_combo_reps = 0
	if _chal.has("time"):
		_chal.left = float(_chal.time)
		_chal.paused = true
	var done_before := GameState.coach_done.has(_key(_chal))
	var reward := "" if done_before else "  (+%d credits)" % int(_chal.reward)
	say_now("Challenge: %s%s" % [_chal.text, reward])
	_chal_label.text = "CHALLENGE: " + String(_chal.text)
	_chal_label.visible = true
	Sound.play("checkpoint", 1.1, -6.0)


func _check_trick_challenges() -> void:
	if _chal.is_empty():
		return
	match String(_chal.id):
		"b2b":
			if _rep_times.size() >= 2 and _rep_times[-2] >= float(_chal.start) and _rep_times[-1] - _rep_times[-2] <= 5.0:
				_challenge_done()
		"combo3":
			if _combo_reps >= 3:
				_challenge_done()
		"speed":
			_chal.paused = false
			_chal.count = int(_chal.count) + 1
			if int(_chal.count) >= 3:
				_challenge_done()


func _challenge_done() -> void:
	var k := _key(_chal)
	var reward := 0
	if not GameState.coach_done.has(k):
		reward = int(_chal.reward)
		GameState.coach_done[k] = true
		GameState.credits += reward
		GameState.save_game()
	Sound.play("fanfare")
	var line := "CHALLENGE COMPLETE!"
	if reward > 0:
		line += " +%d credits." % reward
	if _chals.is_empty():
		line += " That was my last one. You beat them all, legend!"
	else:
		line += " Ready for the next one?"
		_chal_wait = 5.0
	say_now(line)
	session.hud.show_message("CHALLENGE COMPLETE!" + ("  +%d" % reward if reward > 0 else ""), UI.GOOD, 2.0)
	_chal = {}
	_chal_label.visible = false


# =================================================================== gezichtje

## Pixel-gezicht van de coach: pet, zonnebril op de pet, fluitje. Mond gaat open bij praten.
class CoachFace:
	extends Control
	var talk := 0.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var px := size.x / 12.0
		var r := func(x: float, y: float, w: float, h: float, c: Color) -> void:
			draw_rect(Rect2(x * px, y * px, w * px, h * px), c)
		r.call(0, 0, 12, 12, Color(0.05, 0.12, 0.12))
		r.call(3, 4, 6, 6, Color(0.95, 0.72, 0.55))  # gezicht
		r.call(2, 6, 1, 2, Color(0.9, 0.66, 0.5))  # oren
		r.call(9, 6, 1, 2, Color(0.9, 0.66, 0.5))
		r.call(2, 2, 8, 2, TrickCoach.COL.darkened(0.25))  # pet
		r.call(5, 3, 6, 1, TrickCoach.COL.darkened(0.45))  # klep
		r.call(3, 3, 5, 1, Color(0.1, 0.1, 0.12))  # zonnebril op de pet
		var blink := fmod(_t, 3.3) < 0.12
		r.call(4, 6, 1, 1 if not blink else 0.3, Color(0.1, 0.1, 0.12))  # ogen
		r.call(7, 6, 1, 1 if not blink else 0.3, Color(0.1, 0.1, 0.12))
		var open := talk > 0.0 and fmod(_t, 0.24) < 0.12
		r.call(5, 8, 2, 1.0 if open else 0.4, Color(0.45, 0.12, 0.12))  # mond
		r.call(3, 10, 6, 2, Color(0.2, 0.3, 0.55))  # shirt
		r.call(7, 10, 1, 2, Color(0.85, 0.85, 0.9))  # koord van het fluitje
		r.call(7.5, 11, 1.5, 1, Color(0.95, 0.8, 0.2))  # fluitje
