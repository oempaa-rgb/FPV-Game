class_name ModeSelect
extends Control
## Startscherm: kies je spel. Links een grote knop voor FPV Trick Run (een neon racebaan bij nacht
## met zwevende gates en een drone die een flip maakt), rechts Starbreaker (sterrenhemel met het
## Sterrenfort). Kiezen met de muis, de pijltjestoetsen + Enter, of met je sticks:
## roll links/rechts om te kiezen, gas- of pitch-stick naar voren houden om te starten.

signal trick_run
signal starbreaker

const FPV_COL := Color("ff7a3d")
const SB_COL := Color("ff4a3d")

var _sel := 0
var _hover := [0.0, 0.0]
var _halves: Array[Control] = []
var _hold := 0.0
var _roll_latch := true
var _pitch_latch := true
var _t := 0.0
var _chosen := false


func _ready() -> void:
	add_to_group("stick_ui")  # eigen stick-besturing (MenuNav doet hier niets)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	for i in 2:
		var half := Control.new()
		half.clip_contents = true
		half.anchor_left = 0.0 if i == 0 else 0.5
		half.anchor_right = 0.5 if i == 0 else 1.0
		half.anchor_bottom = 1.0
		half.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(half)
		_halves.append(half)
		if i == 0:
			half.add_child(UI.pixelate(TrackArt.new()))
		else:
			var sb := SBMain.Backdrop.new()
			sb.accent = SB_COL
			half.add_child(UI.pixelate(sb))
		_logo(half, i)
		var idx := i
		half.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_choose(idx)
			elif ev is InputEventMouseMotion and _sel != idx:
				_sel = idx
				Sound.play("click", 0.9 if idx == 0 else 1.1, -6.0))
	# Middenlijn en uitleg onderaan
	var hint := UI.label("Left stick ← → to choose  ·  push the right stick forward to start  ·  or click  ·  ← → + Enter", 15, UI.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(-400, -34)
	hint.size = Vector2(800, 24)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	# Vorige keer gecrasht? Laat zien wat het spel als laatste deed (handig om door te geven).
	if GameState.last_crash != "":
		var cr := UI.label("Last session ended unexpectedly during: " + GameState.last_crash, 14, Color(1.0, 0.45, 0.4))
		cr.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cr.position = Vector2(-500, 8)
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
				kl.position = Vector2(-560, 30)
				kl.size = Vector2(1120, 40)
				kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(kl)
	var fg := Frame.new()
	fg.ms = self
	fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fg)


func _logo(half: Control, i: int) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 0.08
	box.anchor_bottom = 0.5
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", -16)
	half.add_child(box)
	var labels: Array = []
	if i == 0:
		labels = [UI.neon_label("FPV", 110, FPV_COL), UI.neon_label("TRICK RUN", 56, UI.BLUE)]
	else:
		labels = [UI.neon_label("STAR", 96, SB_COL), UI.neon_label("BREAKER", 76, Color("ffd23f"))]
	for l: Label in labels:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	var sub := UI.label("races · tricks · survival · free flight" if i == 0 else "Thomas' missions against the Star Fortress", 18, UI.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UI.label(" ", 14, UI.DIM))
	box.add_child(sub)
	# "Druk om te spelen" onderaan de helft
	var play := UI.neon_label("▶  PLAY", 40, FPV_COL if i == 0 else SB_COL)
	play.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.anchor_left = 0.0
	play.anchor_right = 1.0
	play.anchor_top = 0.78
	play.anchor_bottom = 0.86
	play.name = "Play"
	half.add_child(play)


func _process(delta: float) -> void:
	_t += delta
	for i in 2:
		_hover[i] = move_toward(_hover[i], 1.0 if i == _sel else 0.0, delta * 5.0)
		var h: float = _hover[i]
		_halves[i].modulate = Color(1, 1, 1).lerp(Color(0.45, 0.45, 0.5), 1.0 - h)
		var play := _halves[i].get_node_or_null("Play") as Control
		if play != null:
			play.modulate.a = 0.25 + 0.75 * h * (0.75 + 0.25 * sin(_t * 4.0))
	if not _chosen:
		_stick_input(delta)


func _stick_input(delta: float) -> void:
	# Zelfde als alle menu's (MenuNav): linker stick (yaw) kiest, rechter stick naar voren opent
	var st := Calibration.get_sticks(delta)
	var roll: float = st.get("yaw", 0.0)
	var pitch: float = st.get("pitch", 0.0)
	if absf(roll) > 0.6:
		if not _roll_latch:
			_roll_latch = true
			_hold = 0.0
			var n := 0 if roll < 0.0 else 1
			if n != _sel:
				_sel = n
				Sound.play("click", 0.9 if n == 0 else 1.1)
	elif absf(roll) < 0.3:
		_roll_latch = false
	if absf(pitch) < 0.3:
		_pitch_latch = false
	if pitch > 0.7 and not _pitch_latch:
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
			_sel = 0
		KEY_RIGHT, KEY_D:
			_sel = 1
		KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
			_choose(_sel)
		KEY_1:
			_choose(0)
		KEY_2:
			_choose(1)


func _choose(i: int) -> void:
	if _chosen:
		return
	_chosen = true
	_sel = i
	Sound.play("launch", 1.2, -4.0)
	var tw := create_tween()
	tw.tween_property(_halves[1 - i], "modulate", Color(0.1, 0.1, 0.12), 0.3)
	tw.tween_callback(func() -> void:
		if i == 0:
			trick_run.emit()
		else:
			starbreaker.emit())


## Tabbladen bovenin het midden: [FPV TRICK RUN | STARBREAKER]. Het actieve tabblad is fel,
## het andere is een knop naar het andere spel.
static func tabs(active: int, on_other: Callable) -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.offset_left = -220
	bar.offset_right = 220
	bar.offset_top = 0
	bar.offset_bottom = 44
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 2:
		var on := i == active
		var col := FPV_COL if i == 0 else SB_COL
		var b := Button.new()
		b.text = "FPV TRICK RUN" if i == 0 else "🚀 STARBREAKER"
		b.custom_minimum_size = Vector2(220, 42)
		# Het andere tabblad is met de sticks te kiezen (MenuNav)
		b.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", 17)
		for st_name: String in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			var hov: bool = st_name == "hover" and not on
			sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.95) if on else Color(0.03, 0.035, 0.06, 0.9 if not hov else 0.97)
			sb.border_color = col if on or hov else Color(col, 0.35)
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 3 if on else 2
			sb.border_width_top = 0
			sb.corner_radius_bottom_left = 0 if i == 0 else 0
			sb.corner_radius_bottom_right = 0 if i == 1 else 0
			if on:
				sb.shadow_color = Color(col, 0.35)
				sb.shadow_size = 10
			b.add_theme_stylebox_override(st_name, sb)
		b.add_theme_color_override("font_color", Color.WHITE if on else Color(col, 0.75))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		if not on:
			b.pressed.connect(func() -> void:
				Sound.play("click")
				on_other.call())
			b.tooltip_text = "Switch to Starbreaker" if i == 1 else "Switch to FPV Trick Run"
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
		# Scheidslijn
		draw_line(Vector2(sz.x * 0.5, 0), Vector2(sz.x * 0.5, sz.y), Color(0, 0, 0, 0.9), 6.0)
		draw_line(Vector2(sz.x * 0.5, 0), Vector2(sz.x * 0.5, sz.y), Color(1, 1, 1, 0.12), 1.0)
		for i in 2:
			var h := ms.hover(i)
			if h <= 0.01:
				continue
			var col := ModeSelect.FPV_COL if i == 0 else ModeSelect.SB_COL
			var r := Rect2(Vector2(sz.x * 0.5 * i + 8, 8), Vector2(sz.x * 0.5 - 16, sz.y - 16))
			for k in 4:
				draw_rect(r.grow(k * 3.0), Color(col, h * (0.6 - k * 0.14)), false, 2.0)
			var p := ms.hold_progress() if ms.selected() == i else 0.0
			if p > 0.0:
				var br := Rect2(r.position + Vector2(r.size.x * 0.2, r.size.y * 0.88), Vector2(r.size.x * 0.6, 8))
				draw_rect(br, Color(0, 0, 0, 0.6))
				draw_rect(Rect2(br.position, Vector2(br.size.x * p, br.size.y)), col)


## Neon racebaan bij nacht: skyline, een bochtige baan met lichtranden die naar je toe
## scrollt, zwevende gates en een drone die een flip maakt.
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
