class_name IslandLore
extends CanvasLayer
## Het verhaal van het Verloren Eiland tijdens het vliegen.
##
## - Bij de start praat Dr. Mara Vos (vanaf het schip Kestrel) je via de radio bij.
## - Kom je bij een locatie (fabriek, ziekenhuis, bunker…), dan vertelt ze wat ze ziet.
## - Overal liggen bandrecorders met een lichtzuil en skeletten van oude bewoners. Die "scan"
##   je: kom binnen ~12 m en houd ze een tijdje midden in je vizier (de camera stelt scherp).
## - Rechtsboven: tellers met pixel-icoontjes en een warm/koud-signaal naar het dichtstbijzijnde
##   nog niet gevonden logboek of skelet.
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

## Scannen: doel binnen SCAN_RANGE en binnen SCAN_CONE van het midden van je beeld
const SCAN_RANGE := 12.0
const SCAN_CONE := 0.12  # fractie van de schermhoogte rond het midden
const SCAN_TIME := 1.6
const SKEL_COLOR := Color("e8dcc0")
var scan_target: Dictionary = {}
var scan_kind := ""
var scan_p := 0.0
var scan_screen := Vector2.ZERO
var scan_near: Array = []  # [schermpositie, soort] voor doelen in bereik maar niet in het vizier
var hint_dist := -1.0
var hint_trend := 0  # 1 = warmer, -1 = kouder
var _hint_prev := -1.0
var _hint_t := 0.0
var _cam_attr: CameraAttributesPractical
var _cam_old: CameraAttributes
var _overlay: Control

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
	_counter.visible = false
	_hint.visible = false
	_overlay = Overlay.new()
	_overlay.lore = self
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_overlay)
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
			"Get close, about ten metres, and keep each one in the middle of your camera until the scan is done. Same for any remains you find.",
			"We need to know what happened here."], VOS_COLOR)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.2
		_check_triggers()
	_update_scan(delta)
	_update_hint(delta)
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


## Logboek gescand: verhaal afspelen en opslaan.
func _collect_log(lg: Dictionary) -> void:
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


## Skelet gescand: Dr. Vos vertelt wie het was.
func _collect_skel(sk: Dictionary) -> void:
	_heard[sk.id] = true
	var key := "lore_skel_" + String(sk.id)
	var first := not GameState.spots_done.has(key)
	if first:
		GameState.complete_spot(key, 120)
		combo.add_bonus(2000)
	var n := _count_skels()
	hud.show_message("REMAINS %d/%d: %s" % [n, map.skeletons.size(), String(sk.name).to_upper()], SKEL_COLOR, 2.8)
	Sound.play("ding", 0.7)
	Sound.play("radio")
	say(VOS, sk.lines, VOS_COLOR)
	if n == map.skeletons.size() and first:
		say(VOS, ["That's all of them. Every last soul of this station, found. Rest easy, all of you."], VOS_COLOR)


func _count_skels() -> int:
	var n := 0
	for sk: Dictionary in map.skeletons:
		if GameState.spots_done.has("lore_skel_" + String(sk.id)):
			n += 1
	return n


func _skel_done(sk: Dictionary) -> bool:
	return GameState.spots_done.has("lore_skel_" + String(sk.id))


func _log_done(lg: Dictionary) -> bool:
	return GameState.spots_done.has("lore_" + String(lg.id))


## Wat zit er in je vizier? Het doel dat het dichtst bij het midden staat wordt gescand.
func _update_scan(delta: float) -> void:
	var cam := drone.camera
	scan_near.clear()
	if cam == null or not is_instance_valid(cam):
		return
	var vp := cam.get_viewport()
	var vs := vp.get_visible_rect().size
	var mid := vs * 0.5
	# De 3D-wereld kan in een kleinere viewport draaien (pixel-modus): omrekenen naar het overlay
	var k := Vector2.ONE
	if _overlay != null and _overlay.size.x > 0.0:
		k = _overlay.size / vs
	var p := drone.global_position / s
	var best: Dictionary = {}
	var best_kind := ""
	var best_off := 1e9
	var best_sp := Vector2.ZERO
	var cands: Array = []
	for lg: Dictionary in map.logs:
		if not _heard.has(lg.id):
			cands.append([lg, "log"])
	for sk: Dictionary in map.skeletons:
		if not _heard.has(sk.id):
			cands.append([sk, "skel"])
	for cd: Array in cands:
		var d: Dictionary = cd[0]
		var c: Vector3 = d.pos
		if p.distance_to(c) > SCAN_RANGE:
			continue
		var wp: Vector3 = c * s
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var off := sp.distance_to(mid) / vs.y
		if off < SCAN_CONE and off < best_off:
			best = d
			best_kind = cd[1]
			best_off = off
			best_sp = sp * k
		elif sp.x > 0 and sp.y > 0 and sp.x < vs.x and sp.y < vs.y:
			scan_near.append([sp * k, cd[1]])
	if not best.is_empty() and (scan_target.is_empty() or scan_target.id == best.id):
		if scan_target.is_empty():
			Sound.play("blip", 1.4, -8.0)
		scan_target = best
		scan_kind = best_kind
		scan_screen = best_sp
		scan_p += delta / SCAN_TIME
		if scan_p >= 1.0:
			if scan_kind == "log":
				_collect_log(scan_target)
			else:
				_collect_skel(scan_target)
			scan_target = {}
			scan_p = 0.0
	else:
		scan_p = maxf(0.0, scan_p - delta * 1.5)
		if scan_p <= 0.0:
			scan_target = {}
	_focus(cam, p)


## Camera stelt scherp op wat je scant: de achtergrond vervaagt.
func _focus(cam: Camera3D, p: Vector3) -> void:
	if scan_target.is_empty() or scan_p <= 0.02:
		if _cam_attr != null and cam.attributes == _cam_attr:
			cam.attributes = _cam_old
		return
	if _cam_attr == null:
		_cam_attr = CameraAttributesPractical.new()
		_cam_attr.dof_blur_far_enabled = true
		_cam_attr.dof_blur_near_enabled = true
	if cam.attributes != _cam_attr:
		_cam_old = cam.attributes
		cam.attributes = _cam_attr
	var dist := p.distance_to(scan_target.pos as Vector3) * s
	_cam_attr.dof_blur_far_distance = dist + 1.5 * s
	_cam_attr.dof_blur_far_transition = 4.0 * s
	_cam_attr.dof_blur_near_distance = maxf(0.05, dist - 1.5 * s)
	_cam_attr.dof_blur_near_transition = 0.6 * s
	_cam_attr.dof_blur_amount = 0.12 * clampf(scan_p * 3.0, 0.0, 1.0)


## Warm/koud: afstand tot het dichtstbijzijnde nog niet gevonden logboek of skelet.
func _update_hint(delta: float) -> void:
	var p := drone.global_position / s
	var best := 1e9
	for lg: Dictionary in map.logs:
		if not _log_done(lg) and not _heard.has(lg.id):
			best = minf(best, p.distance_to(lg.pos as Vector3))
	for sk: Dictionary in map.skeletons:
		if not _skel_done(sk) and not _heard.has(sk.id):
			best = minf(best, p.distance_to(sk.pos as Vector3))
	hint_dist = best if best < 1e8 else -1.0
	_hint_t -= delta
	if _hint_t <= 0.0:
		_hint_t = 0.8
		if hint_dist >= 0.0 and _hint_prev >= 0.0:
			var dd := hint_dist - _hint_prev
			hint_trend = 1 if dd < -1.0 else (-1 if dd > 1.0 else 0)
		_hint_prev = hint_dist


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


## Tekent de verzamel-tellers (met pixel-icoontjes), het warm/koud-signaal en het scan-vizier.
class Overlay:
	extends Control
	var lore: IslandLore
	const ICONS := {
		# Kaartspeld (locaties)
		"pin": ["..####..", ".######.", "###..###", "###..###", ".######.", "..####..", "...##...", "...##..."],
		# Cassettebandje (logboeken)
		"tape": ["########", "#......#", "#.#..#.#", "#......#", "########", "#.####.#", "########", "........"],
		# Schedel (skeletten)
		"skull": [".######.", "########", "##.##.##", "#..##..#", "########", ".##..##.", ".#.##.#.", "........"],
	}

	func _process(_d: float) -> void:
		queue_redraw()

	func _icon(pos: Vector2, id: String, px: float, col: Color) -> void:
		var rows: Array = ICONS[id]
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == "#":
					draw_rect(Rect2(pos + Vector2(x, y) * px + Vector2(px, px) * 0.5, Vector2(px, px)), Color(0, 0, 0, 0.6))
					draw_rect(Rect2(pos + Vector2(x, y) * px, Vector2(px, px)), col)

	func _txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		var f := ThemeDB.fallback_font
		draw_string_outline(f, pos, s, align, w, size, 5, Color(0, 0, 0, 0.75))
		draw_string(f, pos, s, align, w, size, col)

	func _draw() -> void:
		if lore == null or lore.map == null:
			return
		var sz := size
		var m := lore.map
		var x := sz.x - 250.0
		var y := 72.0
		var rows := [
			["pin", "LOCATIONS", lore._count_places(), m.lore_points.size(), IslandLore.VOS_COLOR],
			["tape", "LOGBOOKS", lore._count_logs(), m.logs.size(), IslandLore.LOG_COLOR],
			["skull", "REMAINS", lore._count_skels(), m.skeletons.size(), IslandLore.SKEL_COLOR],
		]
		for r: Array in rows:
			var done: bool = int(r[2]) >= int(r[3])
			var col: Color = r[4] if not done else Color(1.0, 0.85, 0.3)
			_icon(Vector2(x, y - 15), r[0], 2.5, col)
			_txt(Vector2(x + 30, y), "%s  %d/%d" % [r[1], r[2], r[3]], 17, col)
			y += 26.0
		# Warm / koud: tien blokjes van blauw (ver) naar rood (dichtbij)
		if lore.hint_dist >= 0.0:
			var heat := clampf(1.0 - lore.hint_dist / 220.0, 0.0, 1.0)
			var bx := x
			_txt(Vector2(bx, y + 4), "SIGNAL", 14, UI.DIM)
			for k in 10:
				var on := float(k) < heat * 10.0 + 0.5
				var c := Color(0.25, 0.55, 1.0).lerp(Color(1.0, 0.25, 0.1), k / 9.0)
				var flick := 1.0
				if lore.hint_dist < 25.0:
					flick = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.02)
				draw_rect(Rect2(bx + 70 + k * 13, y - 9, 10, 12), Color(c, flick) if on else Color(0.15, 0.15, 0.18, 0.7))
			var word := ""
			var wc := UI.DIM
			if lore.hint_dist < 14.0:
				word = "RIGHT HERE!"
				wc = Color(1.0, 0.3, 0.15)
			elif lore.hint_trend > 0:
				word = "WARMER"
				wc = Color(1.0, 0.55, 0.2)
			elif lore.hint_trend < 0:
				word = "COLDER"
				wc = Color(0.4, 0.75, 1.0)
			if word != "":
				_txt(Vector2(bx, y + 24), word, 16, wc)
		# Scan-vizier
		var mid := sz * 0.5
		for n: Array in lore.scan_near:
			var sp: Vector2 = n[0]
			_brackets(sp, 18.0, Color(1, 1, 1, 0.45), 2.0)
		if not lore.scan_target.is_empty():
			var col := IslandLore.LOG_COLOR if lore.scan_kind == "log" else IslandLore.SKEL_COLOR
			var r := 34.0 - 10.0 * lore.scan_p
			_brackets(lore.scan_screen, r, col, 3.0)
			# Pixel-voortgangsbalk onder het vizier
			var cells := 12
			var w := cells * 9.0
			var by := mid.y + 64.0
			for k in cells:
				var on := float(k) < lore.scan_p * cells
				draw_rect(Rect2(mid.x - w * 0.5 + k * 9.0, by, 7, 9), col if on else Color(0.1, 0.1, 0.12, 0.75))
			var label := "SCANNING LOGBOOK" if lore.scan_kind == "log" else "SCANNING REMAINS"
			_txt(Vector2(mid.x - 150, by - 8), label, 16, col, HORIZONTAL_ALIGNMENT_CENTER, 300.0)
		elif not lore.scan_near.is_empty():
			_txt(Vector2(mid.x - 200, mid.y + 70), "CENTER IT IN YOUR CAMERA TO SCAN", 15, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 400.0)

	func _brackets(c: Vector2, r: float, col: Color, w: float) -> void:
		var l := r * 0.45
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner := c + Vector2(sx * r, sy * r)
				draw_line(corner, corner - Vector2(sx * l, 0), col, w)
				draw_line(corner, corner - Vector2(0, sy * l), col, w)
