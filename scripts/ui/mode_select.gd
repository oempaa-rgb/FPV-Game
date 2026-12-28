class_name ModeSelect
extends Control
## Startscherm: kies je spel in vier grote vakken naast elkaar: Starbreaker (sterrenhemel met
## het Sterrenfort), Survival (een zwerm insecten rond een drone met schild), Dojo (trainingsveld
## met torii en lasers) en Races (een neon racebaan bij nacht: races, tricks, vrij vliegen, garage).
## Bovenin een tabblad MULTIPLAYER. Kiezen met de muis, de pijltjestoetsen + Enter (↑ = multiplayer),
## of met je sticks: roll links/rechts om te kiezen, pitch naar achteren voor multiplayer,
## gas- of pitch-stick naar voren houden om te starten.

signal starbreaker
signal survival
signal trick_run
signal dojo
signal open_multiplayer

const FPV_COL := Color("ff7a3d")
const SB_COL := Color("ff4a3d")
const SV_COL := Color("9dff3d")
const MP_COL := Color("3dc8ff")
const DJ_COL := Color("ff5a3d")
## Volgorde van de vakken op het scherm: 0 Starbreaker, 1 Survival, 2 Dojo, 3 Races; 4 = Multiplayer-tab
const PANELS := 4
const MP := 4

var _sel := 3
var _hover := [0.0, 0.0, 0.0, 0.0, 0.0]
var _halves: Array[Control] = []
var _mp_btn: Button
var _hold := 0.0
var _roll_latch := true
var _thr_armed := false
var _pitch_latch := true
var _t := 0.0
var _chosen := false


static func col_of(i: int) -> Color:
	return [SB_COL, SV_COL, DJ_COL, FPV_COL, MP_COL][i]


var _lb_latch := true


func _ready() -> void:
	# Eigen stick-besturing (roll kiest, LB start), niet die van MenuPad
	add_to_group("own_pad")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	for i in PANELS:
		var half := Control.new()
		half.clip_contents = true
		half.anchor_left = float(i) / PANELS
		half.anchor_right = float(i + 1) / PANELS
		half.anchor_bottom = 1.0
		half.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(half)
		_halves.append(half)
		match i:
			0:
				var sb := SBMain.Backdrop.new()
				sb.accent = SB_COL
				sb.fort_pos = Vector2(0.5, 0.56)
				sb.fort_r = 0.2
				half.add_child(UI.pixelate(sb))
			1:
				# De echte Survival-tuin met het mierenkasteel en de Queen Larva (golf 10)
				var sv := MapView.new()
				sv.mode = "swarm"
				half.add_child(sv)
				_top_dim(half)
			2:
				# De echte dojo in 3D (zelfde zaal als in het spel)
				half.add_child(DojoScreen.View.new())
				var dim := ColorRect.new()
				dim.color = Color(0.02, 0.01, 0.03, 0.45)
				dim.anchor_right = 1.0
				dim.anchor_bottom = 0.36
				dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
				half.add_child(dim)
			3:
				half.add_child(UI.pixelate(TrackArt.new()))
		_logo(half, i)
		var idx := i
		half.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_choose(idx)
			elif ev is InputEventMouseMotion and _sel != idx:
				_select(idx))
	# Tabblad MULTIPLAYER bovenin het midden
	_mp_btn = Button.new()
	_mp_btn.text = "MULTIPLAYER  1v1"
	_mp_btn.focus_mode = Control.FOCUS_NONE
	_mp_btn.add_theme_font_size_override("font_size", 18)
	_mp_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_mp_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mp_btn.offset_left = -150
	_mp_btn.offset_right = 150
	_mp_btn.offset_top = 0
	_mp_btn.offset_bottom = 44
	_mp_btn.pressed.connect(func() -> void: _choose(MP))
	_mp_btn.mouse_entered.connect(func() -> void: _select(MP))
	add_child(_mp_btn)
	_style_mp(false)
	# Uitleg onderaan
	var hint := UI.label("Roll ← → to choose, pitch back for multiplayer, hold throttle or pitch forward to start  ·  or click  ·  ← → ↑ + Enter", 15, UI.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(-560, -34)
	hint.size = Vector2(1120, 24)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	# Vorige keer gecrasht? Laat zien wat het spel als laatste deed (handig om door te geven).
	if GameState.last_crash != "":
		var cr := UI.label("Last session ended unexpectedly during: " + GameState.last_crash, 14, Color(1.0, 0.45, 0.4))
		cr.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cr.position = Vector2(-500, 48)
		cr.size = Vector2(1000, 22)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cr)
		# Survival-run die niet werd afgemaakt: laat de kills per wapen zien
		if FileAccess.file_exists(SwarmUpgrades.KILL_LOG):
			var klog := FileAccess.get_file_as_string(SwarmUpgrades.KILL_LOG).strip_edges().split("\n")
			if klog.size() > 0 and klog[0].begins_with("RUNNING"):
				var parts: PackedStringArray = []
				for i in range(1, mini(klog.size(), 9)):
					parts.append(klog[i].replace("\t", " "))
				var kl := UI.label("Last survival run: " + klog[0].trim_prefix("RUNNING").strip_edges() + ("  ·  " + ", ".join(parts) if not parts.is_empty() else ""), 13, Color(1.0, 0.7, 0.55))
				kl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
				kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				kl.position = Vector2(-560, 70)
				kl.size = Vector2(1120, 40)
				kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(kl)
	var fg := Frame.new()
	fg.ms = self
	fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fg)
	move_child(_mp_btn, -1)


## Donkere band bovenin zodat het logo leesbaar blijft op een 3D-achtergrond.
func _top_dim(half: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.45)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 0.36
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.add_child(dim)


func _style_mp(on: bool) -> void:
	for st_name: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		var lit := on or st_name != "normal"
		sb.bg_color = Color(MP_COL.r * 0.25, MP_COL.g * 0.25, MP_COL.b * 0.25, 0.95) if lit else Color(0.03, 0.035, 0.06, 0.92)
		sb.border_color = MP_COL if lit else Color(MP_COL, 0.45)
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 3 if lit else 2
		if lit:
			sb.shadow_color = Color(MP_COL, 0.35)
			sb.shadow_size = 10
		_mp_btn.add_theme_stylebox_override(st_name, sb)
	_mp_btn.add_theme_color_override("font_color", Color.WHITE if on else Color(MP_COL, 0.85))
	_mp_btn.add_theme_color_override("font_hover_color", Color.WHITE)


func _select(n: int) -> void:
	if n == _sel:
		return
	_sel = n
	_hold = 0.0
	Sound.play("click", 0.85 + 0.12 * n, -6.0)
	_style_mp(n == MP)


func _logo(half: Control, i: int) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 0.1
	box.anchor_bottom = 0.5
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", -12)
	half.add_child(box)
	var labels: Array = []
	var sub_text := ""
	match i:
		0:
			labels = [UI.neon_label("STAR", 58, SB_COL), UI.neon_label("BREAKER", 42, Color("ffd23f"))]
			sub_text = "Campaign: Thomas' missions\nagainst the Star Fortress"
		1:
			labels = [UI.neon_label("SURVIVAL", 44, SV_COL), UI.neon_label(" ", 42, SV_COL)]
			sub_text = "Endless: the insect swarm\nor Star Fortress operations"
		2:
			labels = [UI.neon_label("DOJO", 64, DJ_COL), UI.neon_label(" ", 42, DJ_COL)]
			sub_text = "100 movement levels\nlasers · gates · parkour"
		3:
			labels = [UI.neon_label("RACES", 58, FPV_COL), UI.neon_label(" ", 42, UI.BLUE)]
			sub_text = "Races · tricks · free flight\ntrick school · garage"
	for l: Label in labels:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	var sub := UI.label(sub_text, 15, UI.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UI.label(" ", 14, UI.DIM))
	box.add_child(sub)
	# "Druk om te spelen" onderaan het vak
	var play := UI.neon_label("▶  PLAY", 30, col_of(i))
	play.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.anchor_left = 0.0
	play.anchor_right = 1.0
	play.anchor_top = 0.8
	play.anchor_bottom = 0.87
	play.name = "Play"
	half.add_child(play)


func _process(delta: float) -> void:
	_t += delta
	for i in PANELS + 1:
		_hover[i] = move_toward(_hover[i], 1.0 if i == _sel else 0.0, delta * 5.0)
	for i in PANELS:
		var h: float = _hover[i]
		_halves[i].modulate = Color(1, 1, 1).lerp(Color(0.45, 0.45, 0.5), 1.0 - h)
		var play := _halves[i].get_node_or_null("Play") as Control
		if play != null:
			play.modulate.a = 0.25 + 0.75 * h * (0.75 + 0.25 * sin(_t * 4.0))
	if not _chosen:
		_stick_input(delta)


func _stick_input(delta: float) -> void:
	var st := Calibration.get_sticks(delta)
	var roll: float = st.get("roll", 0.0)
	var pitch: float = st.get("pitch", 0.0)
	var thr: float = st.get("throttle", 0.0)
	if thr < 0.55:
		_thr_armed = true
	# Linker bumper = kiezen
	var lb := Calibration.menu_click_pressed()
	if lb and not _lb_latch:
		_choose(_sel)
	_lb_latch = lb
	if absf(roll) > 0.6:
		if not _roll_latch:
			_roll_latch = true
			var cur := 2 if _sel == MP else _sel
			_select(clampi(cur + (-1 if roll < 0.0 else 1), 0, PANELS - 1))
	elif absf(roll) < 0.3:
		_roll_latch = false
	if absf(pitch) < 0.3:
		_pitch_latch = false
	# Pitch naar achteren: naar het multiplayer-tabblad
	if pitch < -0.7 and not _pitch_latch and _sel != MP:
		_pitch_latch = true
		_select(MP)
	if (pitch > 0.7 and not _pitch_latch) or (_thr_armed and thr > 0.85):
		_hold += delta
		if _hold > 0.6:
			_choose(_sel)
	else:
		_hold = 0.0


func hold_progress() -> float:
	return clampf(_hold / 0.6, 0.0, 1.0)


func selected() -> int:
	return _sel


func hover(i: int) -> float:
	return _hover[i]


func _unhandled_input(event: InputEvent) -> void:
	if _chosen or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_LEFT, KEY_A:
			_select(0 if _sel == MP else maxi(_sel - 1, 0))
		KEY_RIGHT, KEY_D:
			_select(PANELS - 1 if _sel == MP else mini(_sel + 1, PANELS - 1))
		KEY_UP, KEY_W, KEY_M:
			_select(MP)
		KEY_DOWN, KEY_S:
			if _sel == MP:
				_select(2)
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			_choose(_sel)
		KEY_1:
			_choose(0)
		KEY_2:
			_choose(1)
		KEY_3:
			_choose(2)
		KEY_4:
			_choose(3)


func _choose(i: int) -> void:
	if _chosen:
		return
	_chosen = true
	_sel = i
	Sound.play("launch", 1.2, -4.0)
	var tw := create_tween().set_parallel(true)
	for k in PANELS:
		if k != i:
			tw.tween_property(_halves[k], "modulate", Color(0.1, 0.1, 0.12), 0.3)
	tw.chain().tween_callback(func() -> void:
		if i == 0:
			starbreaker.emit()
		elif i == 1:
			survival.emit()
		elif i == 2:
			dojo.emit()
		elif i == 3:
			trick_run.emit()
		else:
			open_multiplayer.emit())


## Tabbladen bovenin het midden: [STARBREAKER | SURVIVAL | DOJO | RACES | MULTIPLAYER], in dezelfde
## volgorde als de vakken op het startscherm. Het actieve tabblad is fel; een klik op een ander
## roept go(i) aan (0 = Starbreaker, 1 = Survival, 2 = Dojo, 3 = Races, 4 = Multiplayer).
const TAB_NAMES := ["🚀 STARBREAKER", "🪲 SURVIVAL", "🥋 DOJO", "🏁 RACES", "⚔ MULTIPLAYER"]


static func tabs(active: int, go: Callable) -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_left = -390
	bar.offset_right = 390
	bar.offset_top = 0
	bar.offset_bottom = 44
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in TAB_NAMES.size():
		var on := i == active
		var col := col_of(i)
		var b := Button.new()
		b.text = TAB_NAMES[i]
		b.custom_minimum_size = Vector2(156, 42)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		for st_name: String in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			var hov: bool = st_name == "hover" and not on
			sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95) if on else Color(0.03, 0.035, 0.06, 0.9 if not hov else 0.97)
			sb.border_color = col if on or hov else Color(col, 0.35)
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 3 if on else 2
			sb.border_width_top = 0
			if on:
				sb.shadow_color = Color(col, 0.35)
				sb.shadow_size = 10
			b.add_theme_stylebox_override(st_name, sb)
		b.add_theme_color_override("font_color", Color.WHITE if on else Color(col, 0.75))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		if not on:
			var idx := i
			b.pressed.connect(func() -> void:
				Sound.play("click")
				go.call(idx))
			b.tooltip_text = "Switch to " + String(TAB_NAMES[i]).substr(2).strip_edges().capitalize()
		else:
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		bar.add_child(b)
	return bar


## Neon-rand om de gekozen helft, en de "vasthouden"-balk van de sticks.
class Frame:
	extends Control
	var ms: ModeSelect

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var w := sz.x / ModeSelect.PANELS
		# Scheidslijnen
		for k in range(1, ModeSelect.PANELS):
			draw_line(Vector2(w * k, 0), Vector2(w * k, sz.y), Color(0, 0, 0, 0.9), 6.0)
			draw_line(Vector2(w * k, 0), Vector2(w * k, sz.y), Color(1, 1, 1, 0.12), 1.0)
		for i in ModeSelect.PANELS:
			var h := ms.hover(i)
			if h <= 0.01:
				continue
			var col := ModeSelect.col_of(i)
			var r := Rect2(Vector2(w * i + 8, 8), Vector2(w - 16, sz.y - 16))
			for k in 4:
				draw_rect(r.grow(k * 3.0), Color(col, h * (0.6 - k * 0.14)), false, 2.0)
			var p := ms.hold_progress() if ms.selected() == i else 0.0
			if p > 0.0:
				var br := Rect2(r.position + Vector2(r.size.x * 0.15, r.size.y * 0.9), Vector2(r.size.x * 0.7, 8))
				draw_rect(br, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(br.position, Vector2(br.size.x * p, br.size.y)), col)
		# Vasthoud-balk onder het multiplayer-tabblad
		if ms.selected() == ModeSelect.MP and ms.hold_progress() > 0.0:
			var br := Rect2(Vector2(sz.x * 0.5 - 140, 48), Vector2(280, 6))
			draw_rect(br, Color(0, 0, 0, 0.6))
			draw_rect(Rect2(br.position, Vector2(br.size.x * ms.hold_progress(), br.size.y)), ModeSelect.MP_COL)


class TrackArt:
	extends Control
	var _t := 0.0
	var _stars: Array = []
	var _city: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 120:
			_stars.append(Vector3(rng.randf(), rng.randf() * 0.5, rng.randf_range(0.3, 1.0)))
		var x := 0.0
		while x < 1.0:
			var w := rng.randf_range(0.03, 0.08)
			_city.append([x, w, rng.randf_range(0.04, 0.2), rng.randi()])
			x += w + rng.randf_range(0.0, 0.01)

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	## Middenlijn van de baan op diepte z (0 = horizon, 1 = vooraan), in pixels.
	func _center(z: float, sz: Vector2) -> Vector2:
		var hy := sz.y * 0.52
		var y := hy + (sz.y - hy) * pow(z, 1.6)
		var bend := sin(_t * 0.4) * 0.07 + 0.05
		var x := sz.x * 0.5 + sz.x * bend * pow(1.0 - z, 3.0)
		return Vector2(x, y)

	func _half_w(z: float, sz: Vector2) -> float:
		return sz.x * (0.015 + 0.6 * pow(z, 1.8))

	func _draw() -> void:
		var sz := size
		var hy := sz.y * 0.52
		# Lucht: diep paars naar oranje gloed aan de horizon
		var n := 24
		for i in n:
			var a := float(i) / n
			var col := Color(0.03, 0.02, 0.08).lerp(Color(0.45, 0.12, 0.28), pow(a, 2.2))
			draw_rect(Rect2(0, hy * a, sz.x, hy / n + 1), col)
		for s: Vector3 in _stars:
			var tw := 0.5 + 0.5 * sin(_t * 2.0 + s.x * 30.0)
			draw_circle(Vector2(s.x * sz.x, s.y * hy), 0.5 + s.z, Color(1, 1, 1, s.z * tw * 0.8))
		# Maan
		draw_circle(Vector2(sz.x * 0.2, sz.y * 0.16), sz.y * 0.05, Color(1.0, 0.85, 0.7, 0.9))
		draw_circle(Vector2(sz.x * 0.2, sz.y * 0.16), sz.y * 0.08, Color(1.0, 0.6, 0.5, 0.12))
		# Skyline met verlichte ramen
		for b: Array in _city:
			var bx := float(b[0]) * sz.x
			var bw := float(b[1]) * sz.x
			var bh := float(b[2]) * sz.y
			draw_rect(Rect2(bx, hy - bh, bw, bh), Color(0.05, 0.03, 0.09))
			var seed_i: int = b[3]
			for wy in int(bh / 9.0):
				for wx in int(bw / 8.0):
					if ((seed_i >> ((wx * 3 + wy) % 24)) & 3) == 0:
						draw_rect(Rect2(bx + 2 + wx * 8, hy - bh + 4 + wy * 9, 3, 4), Color(1.0, 0.75, 0.35, 0.55))
		# Grond
		draw_rect(Rect2(0, hy, sz.x, sz.y - hy), Color(0.02, 0.015, 0.04))
		# Rasterlijnen die naar je toe scrollen
		for k in 14:
			var z := fposmod(float(k) / 14.0 + _t * 0.12, 1.0)
			var y := hy + (sz.y - hy) * pow(z, 1.6)
			draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.6, 0.2, 0.8, 0.08 + 0.25 * z), 1.0)
		# Baan: wegdek en neonranden
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var steps := 40
		for i in steps + 1:
			var z := float(i) / steps
			var c := _center(z, sz)
			var w := _half_w(z, sz)
			left.append(c - Vector2(w, 0))
			right.append(c + Vector2(w, 0))
		var road := PackedVector2Array(left)
		for i in range(right.size() - 1, -1, -1):
			road.append(right[i])
		draw_colored_polygon(road, Color(0.06, 0.04, 0.1))
		for glow in 3:
			var a := 0.9 - glow * 0.3
			draw_polyline(left, Color(1.0, 0.45, 0.2, a), 2.0 + glow * 4.0, true)
			draw_polyline(right, Color(0.3, 0.8, 1.0, a), 2.0 + glow * 4.0, true)
		# Middenstrepen die naar je toe komen
		for k in 10:
			var z0 := fposmod(float(k) / 10.0 + _t * 0.25, 1.0)
			var z1 := minf(1.0, z0 + 0.03)
			draw_line(_center(z0, sz), _center(z1, sz), Color(1, 1, 1, 0.15 + 0.5 * z0), 1.0 + 4.0 * z0)
		# Zwevende ring-gates boven de baan
		for k in 4:
			var z := fposmod(float(k) / 4.0 + _t * 0.08, 1.0)
			if z > 0.75:
				continue
			var c := _center(z, sz)
			var r := _half_w(z, sz) * 0.45
			var gc := Color(1.0, 0.85, 0.3) if k % 2 == 0 else Color(1.0, 0.3, 0.8)
			var at := c - Vector2(0, r * 1.25)
			var fade := clampf(z * 4.0, 0.0, 1.0) * clampf((0.75 - z) * 6.0, 0.0, 1.0)
			for glow in 3:
				draw_arc(at, r, 0, TAU, 48, Color(gc, fade * (0.9 - glow * 0.3)), 2.0 + glow * 3.0 * (0.4 + z), true)
		# Drone die een front flip maakt, voor de baan
		var dc := Vector2(sz.x * 0.5, sz.y * 0.66) + Vector2(sin(_t * 0.7) * sz.x * 0.08, sin(_t * 1.3) * 10.0)
		var ang := fposmod(_t * 0.9, 3.0)
		var flip := 0.0 if ang > 1.0 else ease(ang, -2.0) * TAU
		var arm := sz.x * 0.09
		var depth := cos(flip)
		var body := Color(0.12, 0.12, 0.16)
		var pts := [Vector2(-arm, -arm * 0.35 * depth), Vector2(arm, -arm * 0.35 * depth), Vector2(-arm, arm * 0.35 * depth), Vector2(arm, arm * 0.35 * depth)]
		var rot := sin(flip) * 0.0
		for p: Vector2 in pts:
			var q := dc + p.rotated(rot) * Vector2(1.0, 1.0)
			draw_line(dc, q, body, 6.0)
		for p: Vector2 in pts:
			var q := dc + p.rotated(rot)
			draw_circle(q, arm * 0.42, Color(0.6, 0.9, 1.0, 0.12))
			draw_arc(q, arm * 0.42, 0, TAU, 24, Color(0.7, 0.95, 1.0, 0.5), 2.0)
			draw_line(q - Vector2(arm * 0.4, 0).rotated(_t * 40.0), q + Vector2(arm * 0.4, 0).rotated(_t * 40.0), Color(1, 1, 1, 0.35), 2.0)
		draw_rect(Rect2(dc - Vector2(arm * 0.3, arm * 0.18 * absf(depth) + 3), Vector2(arm * 0.6, arm * 0.36 * absf(depth) + 6)), body)
		# Kleine camera-led
		draw_circle(dc + Vector2(0, -arm * 0.18 * depth), 3.0, Color(1.0, 0.3, 0.2))
		# Vonkenspoor achter de drone
		for k in 12:
			var tt := fposmod(_t * 2.0 + k * 0.17, 2.0)
			var sp := dc + Vector2(-k * 6.0 - tt * 20.0, 10.0 + sin(k + _t * 3.0) * 6.0)
			draw_circle(sp, 2.0 * (1.0 - k / 12.0), Color(1.0, 0.6, 0.2, 0.6 * (1.0 - k / 12.0)))


## Survival: een zwerm pixel-insecten die rond een drone met een zeshoekig schild cirkelt,
## boven een donker veld met een rode avondlucht en een kever-baas aan de horizon.
class SwarmArt:
	extends Control
	var _t := 0.0
	var _bugs: Array = []
	var _grass: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		for i in 70:
			# baan-straal, hoek, snelheid, hoogte-wiebel, soort (0 vlieg, 1 mier, 2 vuurvlieg)
			_bugs.append([rng.randf_range(0.16, 0.62), rng.randf() * TAU, rng.randf_range(0.4, 1.1) * (1.0 if rng.randf() < 0.7 else -1.0), rng.randf() * TAU, rng.randi() % 3])
		for i in 90:
			_grass.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.5, 1.0)))

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var unit := minf(sz.x, sz.y * 1.3)
		var hy := sz.y * 0.6
		var n := 22
		for i in n:
			var a := float(i) / n
			draw_rect(Rect2(0, hy * a, sz.x, hy / n + 1), Color(0.05, 0.02, 0.04).lerp(Color(0.5, 0.16, 0.08), pow(a, 2.0)))
		# Grote rode zon
		var sun := Vector2(sz.x * 0.5, hy - sz.y * 0.04)
		draw_circle(sun, sz.y * 0.13, Color(1.0, 0.35, 0.15, 0.25))
		draw_circle(sun, sz.y * 0.09, Color(1.0, 0.5, 0.2, 0.85))
		# Kever-baas als silhouet aan de horizon, met gloeiende ogen
		var bx := sz.x * (0.5 + 0.12 * sin(_t * 0.25))
		var by := hy - sz.y * 0.02
		var bw := unit * 0.22
		draw_colored_polygon(PackedVector2Array([Vector2(bx - bw, by), Vector2(bx - bw * 0.8, by - bw * 0.5), Vector2(bx - bw * 0.2, by - bw * 0.72), Vector2(bx + bw * 0.5, by - bw * 0.6), Vector2(bx + bw, by - bw * 0.15), Vector2(bx + bw, by)]), Color(0.06, 0.02, 0.03))
		for k in 3:
			var lx := bx - bw * 0.7 + k * bw * 0.55
			draw_line(Vector2(lx, by - 2), Vector2(lx - bw * 0.15, by + bw * 0.12), Color(0.06, 0.02, 0.03), 4.0)
		var blink := 0.6 + 0.4 * sin(_t * 3.0)
		for e in 2:
			var ep := Vector2(bx + bw * (0.72 + e * 0.12), by - bw * 0.32)
			draw_circle(ep, 4.0, Color(1.0, 0.15, 0.1, blink))
			draw_circle(ep, 9.0, Color(1.0, 0.2, 0.1, 0.2 * blink))
		# Grond met grassprieten
		draw_rect(Rect2(0, hy, sz.x, sz.y - hy), Color(0.03, 0.04, 0.02))
		for g: Vector3 in _grass:
			var gy := hy + (sz.y - hy) * pow(g.y, 1.4)
			var gx := g.x * sz.x
			var gl := 4.0 + 12.0 * g.y * g.z
			draw_line(Vector2(gx, gy), Vector2(gx + sin(_t * 1.5 + g.x * 9.0) * 3.0, gy - gl), Color(0.12, 0.3, 0.08, 0.5 + 0.5 * g.y), 2.0)
		# Drone in het midden met schild
		var dc := Vector2(sz.x * 0.5, sz.y * 0.62) + Vector2(sin(_t * 0.8) * 12.0, sin(_t * 1.4) * 8.0)
		var arm := unit * 0.08
		var body := Color(0.12, 0.12, 0.16)
		for p: Vector2 in [Vector2(-arm, -arm * 0.3), Vector2(arm, -arm * 0.3), Vector2(-arm, arm * 0.3), Vector2(arm, arm * 0.3)]:
			draw_line(dc, dc + p, body, 5.0)
			draw_arc(dc + p, arm * 0.4, 0, TAU, 20, Color(0.7, 0.95, 1.0, 0.5), 2.0)
		draw_rect(Rect2(dc - Vector2(arm * 0.3, arm * 0.15), Vector2(arm * 0.6, arm * 0.3)), body)
		draw_circle(dc, 3.0, Color(1.0, 0.3, 0.2))
		# Zeshoekig schild dat pulseert
		var sr := arm * 2.0 * (1.0 + 0.04 * sin(_t * 3.0))
		var hex := PackedVector2Array()
		for k in 7:
			hex.append(dc + Vector2(sr, 0).rotated(TAU * k / 6.0 + _t * 0.3))
		for glow in 3:
			draw_polyline(hex, Color(0.4, 0.85, 1.0, 0.5 - glow * 0.15), 2.0 + glow * 3.0)
		# Zwerm
		for b: Array in _bugs:
			var ang: float = float(b[1]) + _t * float(b[2]) * 0.6
			var rr: float = float(b[0]) * maxf(unit * 0.9, sz.x * 0.75)
			var p := dc + Vector2(cos(ang) * rr, sin(ang) * rr * 0.45 + sin(_t * 2.0 + float(b[3])) * 10.0)
			match int(b[4]):
				0:
					draw_rect(Rect2(p - Vector2(3, 2), Vector2(6, 4)), Color(0.1, 0.08, 0.06))
					var wf := 2.0 + 2.0 * absf(sin(_t * 30.0 + float(b[3])))
					draw_rect(Rect2(p + Vector2(-4, -2 - wf), Vector2(3, wf)), Color(0.8, 0.9, 1.0, 0.35))
					draw_rect(Rect2(p + Vector2(1, -2 - wf), Vector2(3, wf)), Color(0.8, 0.9, 1.0, 0.35))
					draw_rect(Rect2(p + Vector2(2, -1), Vector2(1, 1)), Color(1.0, 0.2, 0.15))
				1:
					var fx := 1.0 if cos(ang) * signf(float(b[2])) < 0.0 else -1.0
					for k in 3:
						draw_rect(Rect2(p + Vector2(fx * (k * 4.0 - 4.0) - 2, -2), Vector2(4, 4)), Color(0.35, 0.08, 0.05))
					draw_rect(Rect2(p + Vector2(fx * 6.0 - 1, -3), Vector2(2, 2)), Color(1.0, 0.85, 0.2))
				_:
					var gl := 0.5 + 0.5 * sin(_t * 5.0 + float(b[3]))
					draw_circle(p, 5.0, Color(1.0, 0.95, 0.3, 0.18 * gl))
					draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.95, 0.4, 0.5 + 0.5 * gl))


## Dojo-vak: schemerlucht, een rode torii, een geblokte trainingsvloer met de rode startmarkering,
## zwevende gates en een laserstraal die heen en weer zwiept.
class DojoArt:
	extends Control
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var sz := size
		var hz := sz.y * 0.55
		# Lucht: van diep paars naar warm oranje bij de horizon
		var bands := 24
		for k in bands:
			var f := float(k) / bands
			draw_rect(Rect2(0, hz * f, sz.x, hz / bands + 1.0), Color("1a0f2e").lerp(Color("ff7a4a"), pow(f, 1.6)))
		draw_circle(Vector2(sz.x * 0.5, hz - sz.y * 0.02), sz.x * 0.16, Color(1.0, 0.55, 0.3, 0.55))
		# Bergen
		var pts := PackedVector2Array([Vector2(0, hz)])
		for k in 9:
			pts.append(Vector2(sz.x * k / 8.0, hz - sz.y * (0.05 + 0.04 * sin(k * 1.7))))
		pts.append(Vector2(sz.x, hz))
		draw_colored_polygon(pts, Color("2a1830"))
		# Vloer: geblokt in perspectief
		draw_rect(Rect2(0, hz, sz.x, sz.y - hz), Color("3b4a2a"))
		var rows := 10
		for r in rows:
			var z0 := float(r) / rows
			var z1 := float(r + 1) / rows
			var y0 := hz + (sz.y - hz) * z0 * z0
			var y1 := hz + (sz.y - hz) * z1 * z1
			var cols := 8
			for c in cols:
				if (r + c) % 2 == 0:
					continue
				var x0a := sz.x * 0.5 + (float(c) / cols - 0.5) * sz.x * (0.6 + 2.2 * z0)
				var x1a := sz.x * 0.5 + (float(c + 1) / cols - 0.5) * sz.x * (0.6 + 2.2 * z0)
				var x0b := sz.x * 0.5 + (float(c) / cols - 0.5) * sz.x * (0.6 + 2.2 * z1)
				var x1b := sz.x * 0.5 + (float(c + 1) / cols - 0.5) * sz.x * (0.6 + 2.2 * z1)
				draw_colored_polygon(PackedVector2Array([Vector2(x0a, y0), Vector2(x1a, y0), Vector2(x1b, y1), Vector2(x0b, y1)]), Color("4d5e36"))
		# Torii
		var tx := sz.x * 0.5
		var tw := sz.x * 0.34
		var top := hz - sz.y * 0.2
		var red := Color("d83a2a")
		draw_rect(Rect2(tx - tw * 0.38, top + 10, 8, hz - top + 6), red)
		draw_rect(Rect2(tx + tw * 0.38 - 8, top + 10, 8, hz - top + 6), red)
		draw_rect(Rect2(tx - tw * 0.55, top - 4, tw * 1.1, 10), Color("2a1a1a"))
		draw_rect(Rect2(tx - tw * 0.5, top + 6, tw, 8), red)
		draw_rect(Rect2(tx - tw * 0.44, top + 24, tw * 0.88, 6), red)
		# Rode startmarkering
		var mk := Vector2(tx, sz.y * 0.86)
		draw_set_transform(mk, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, sz.x * 0.09, Color(1.0, 0.25, 0.2, 0.85))
		draw_arc(Vector2.ZERO, sz.x * 0.13, 0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Zwevende gates in de kleurtaal (groen, geel, oranje)
		var gc := [Color(0.36, 1.0, 0.5), Color(1.0, 0.86, 0.2), Color(1.0, 0.5, 0.22)]
		for k in 3:
			var gp := Vector2(sz.x * (0.3 + 0.2 * k), hz + sz.y * (0.12 - 0.04 * k) + sin(_t * 1.5 + k) * 4.0)
			var gs := sz.x * (0.12 - 0.025 * k)
			draw_rect(Rect2(gp - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), gc[k], false, 3.0)
		# Laser die heen en weer zwiept
		var lx := sz.x * (0.5 + 0.4 * sin(_t * 0.9))
		draw_line(Vector2(lx - sz.x * 0.3, hz + sz.y * 0.05), Vector2(lx + sz.x * 0.3, hz + sz.y * 0.2), Color(1.0, 0.15, 0.2, 0.9), 3.0)
		draw_line(Vector2(lx - sz.x * 0.3, hz + sz.y * 0.05), Vector2(lx + sz.x * 0.3, hz + sz.y * 0.2), Color(1.0, 0.4, 0.4, 0.3), 9.0)
		# Drone
		var dc := Vector2(sz.x * 0.5 + sin(_t * 0.7) * sz.x * 0.1, hz + sz.y * 0.08 + cos(_t * 1.1) * 6.0)
		var arm := sz.x * 0.05
		draw_line(dc - Vector2(arm, arm * 0.3), dc + Vector2(arm, arm * 0.3), Color(0.1, 0.1, 0.12), 3.0)
		draw_line(dc - Vector2(arm, -arm * 0.3), dc + Vector2(arm, -arm * 0.3), Color(0.1, 0.1, 0.12), 3.0)
		draw_circle(dc, 3.0, Color(1.0, 0.3, 0.2))


## 3D-achtergrond van een paneel: een echte map uit het spel met een rustige camera.
## "swarm": de Survival-tuin met het mierenkasteel en de Queen Larva in haar nest.
## "race": een racemap in vogelvlucht, de camera draait langzaam rond en volgt licht een drone.
class MapView:
	extends SubViewportContainer
	var mode := "swarm"
	var race_level := "island"
	var _cam: Camera3D
	var _t := 0.0
	var _level: Level
	var _larva: Node3D
	var _drone: Node3D
	var _path: Array[Vector3] = []

	func _ready() -> void:
		stretch = true
		stretch_shrink = 2
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := SubViewport.new()
		vp.own_world_3d = true
		add_child(vp)
		# Lucht en zon: Survival in gouden avondlicht, de racebaan bij helder daglicht
		var env := Environment.new()
		var sky_mat := ProceduralSkyMaterial.new()
		if mode == "swarm":
			sky_mat.sky_top_color = Color(0.25, 0.3, 0.6)
			sky_mat.sky_horizon_color = Color(1.0, 0.62, 0.4)
			sky_mat.ground_horizon_color = Color(0.6, 0.4, 0.3)
		else:
			sky_mat.sky_top_color = Color(0.25, 0.48, 0.85)
			sky_mat.sky_horizon_color = Color(0.85, 0.82, 0.75)
			sky_mat.ground_horizon_color = Color(0.6, 0.55, 0.45)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.0
		env.glow_enabled = true
		env.glow_intensity = 0.6
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.78, 0.55) if mode == "swarm" else Color(1.0, 0.95, 0.85)
		sun.light_energy = 1.4
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 200.0
		sun.rotation_degrees = Vector3(-30 if mode == "swarm" else -50, 40, 0)
		vp.add_child(sun)
		_level = Level.new()
		vp.add_child(_level)
		var def := LevelDefs.get_level("swarm" if mode == "swarm" else race_level).duplicate()
		_level.build(def)
		_cam = Camera3D.new()
		_cam.fov = 68.0
		_cam.far = 2000.0
		vp.add_child(_cam)
		_cam.current = true
		var s := _level.s
		if mode == "swarm":
			var castle := MeshInstance3D.new()
			castle.mesh = SwarmMeshes.ant_castle()
			castle.scale = Vector3.ONE * s
			_level.add_child(castle)
			_larva = Node3D.new()
			_larva.position = Vector3(0, 1.4, 0) * s
			_larva.scale = Vector3.ONE * 7.6 * s
			_level.add_child(_larva)
			var parts := SwarmMeshes.parts("queen_larva")
			for k in ["body", "jaws"]:
				if parts.get(k) is Mesh:
					var mi := MeshInstance3D.new()
					mi.mesh = parts[k]
					_larva.add_child(mi)
			if _level.bando is SwarmMap:
				(_level.bando as SwarmMap).update(Vector3.ZERO)
		else:
			# Rondje langs de gates van de baan (of een cirkel als die er niet zijn)
			for g in _level.find_children("*", "Area3D", true, false):
				_path.append((g as Node3D).global_position)
			if _path.size() < 3:
				for i in 12:
					var a := float(i) / 12.0 * TAU
					_path.append(Vector3(cos(a) * 30.0, 4.0, sin(a) * 30.0) * s)
			_drone = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 0.15, 0.5) * s
			(_drone as MeshInstance3D).mesh = bm
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.4, 0.8)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.3, 0.7)
			m.emission_energy_multiplier = 3.0
			(_drone as MeshInstance3D).material_override = m
			_level.add_child(_drone)
		_place()

	func _place() -> void:
		var s := _level.s
		if mode == "swarm":
			var a := _t * 0.08 + 0.6
			_cam.position = Vector3(sin(a) * 52.0, 22.0 + sin(_t * 0.25) * 2.0, cos(a) * 52.0) * s
			_cam.look_at(Vector3(0, 2.0, 0) * s, Vector3.UP)
			if _larva:
				_larva.rotation.y = sin(_t * 0.6) * 0.5
				_larva.scale = Vector3.ONE * 7.6 * s * (1.0 + 0.03 * sin(_t * 3.0))
		else:
			var n := _path.size()
			var f := fmod(_t * 0.35, float(n))
			var i := int(f)
			var p := _path[i].lerp(_path[(i + 1) % n], f - float(i))
			var ahead := _path[(i + 1) % n].lerp(_path[(i + 2) % n], f - float(i))
			_drone.position = p
			# Luchtbeeld: langzaam om de hele baan heen draaien, licht volgend op de drone
			var c := Vector3.ZERO
			var r := 0.0
			for q in _path:
				c += q
			c /= float(n)
			for q in _path:
				r = maxf(r, Vector2(q.x - c.x, q.z - c.z).length())
			var a := _t * 0.05
			_cam.position = c + Vector3(sin(a) * r * 0.8, r * 0.42, cos(a) * r * 0.8)
			_cam.look_at(c.lerp(p, 0.3), Vector3.UP)

	func _process(delta: float) -> void:
		_t += delta
		_place()
