class_name StickDemo
extends Control
## Laat een trick zien: twee animerende sticks (Mode 2) en een draaiend drone-modelletje
## dat precies doet wat de sticks zeggen.
##
## sequence: [[duur_s, gas, yaw, pitch, roll], ...] (zie TrickLessons)

const RATE_DEG := 400.0  # draaisnelheid bij volle stick in de demo
const PAUSE := 0.8

var sequence: Array = []
var _t: float = 0.0
var _basis := Basis.IDENTITY
var _sticks := {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
var _shown := {"throttle": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
var _font: Font


func _ready() -> void:
	custom_minimum_size = Vector2(560, 230)
	_font = ThemeDB.fallback_font


func set_sequence(seq: Array) -> void:
	sequence = seq
	_t = 0.0
	_basis = Basis.IDENTITY


func _total() -> float:
	var t := 0.0
	for seg in sequence:
		t += float(seg[0])
	return t + PAUSE


func _process(delta: float) -> void:
	if sequence.is_empty():
		return
	_t += delta
	if _t >= _total():
		_t = 0.0
		_basis = Basis.IDENTITY
	# Huidig segment
	var acc := 0.0
	var cur: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	for seg in sequence:
		if _t < acc + float(seg[0]):
			cur = seg
			break
		acc += float(seg[0])
	_sticks.throttle = float(cur[1])
	_sticks.yaw = float(cur[2])
	_sticks.pitch = float(cur[3])
	_sticks.roll = float(cur[4])
	for k in _shown:
		_shown[k] = lerpf(_shown[k], _sticks[k], 1.0 - exp(-delta * 18.0))
	# Zelfde conventie als de drone: pitch + = neus omlaag, roll + = rechts omlaag.
	var r := deg_to_rad(RATE_DEG)
	var w := Vector3(-_shown.pitch, -_shown.yaw, -_shown.roll) * r
	if w.length() > 0.0001:
		_basis = (_basis * Basis(w.normalized(), w.length() * delta)).orthonormalized()
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var gs := minf(h - 50.0, 160.0)
	var y0 := (h - gs) * 0.5 - 8.0
	_gimbal(Vector2(10, y0), gs, _shown.yaw, _shown.throttle * 2.0 - 1.0, "GAS / YAW", "links")
	_gimbal(Vector2(20 + gs, y0), gs, _shown.roll, _shown.pitch, "PITCH / ROLL", "rechts")
	var dc := Vector2(30 + gs * 2.0 + (size.x - 30 - gs * 2.0) * 0.5, h * 0.48)
	_drone(dc, minf(h * 0.32, (size.x - 40 - gs * 2.0) * 0.32))


func _gimbal(pos: Vector2, s: float, x: float, y: float, title: String, side: String) -> void:
	var rect := Rect2(pos, Vector2(s, s))
	draw_rect(rect, Color(0.03, 0.035, 0.06, 0.95))
	draw_rect(rect, Color(0.25, 0.28, 0.4), false, 2.0)
	var c := rect.get_center()
	draw_line(Vector2(c.x, pos.y + 8), Vector2(c.x, pos.y + s - 8), Color(1, 1, 1, 0.12), 1.0)
	draw_line(Vector2(pos.x + 8, c.y), Vector2(pos.x + s - 8, c.y), Color(1, 1, 1, 0.12), 1.0)
	var r := s * 0.5 - 14.0
	var p := c + Vector2(x, -y) * r
	draw_line(c, p, Color(1, 1, 1, 0.35), 3.0)
	draw_circle(p, 11.0, UI.ACCENT)
	draw_circle(p, 5.0, Color(1, 0.9, 0.8))
	draw_string(_font, Vector2(pos.x, pos.y + s + 18), title, HORIZONTAL_ALIGNMENT_CENTER, s, 13, UI.DIM)
	draw_string(_font, Vector2(pos.x + 6, pos.y + 16), side, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.3))


func _project(view: Basis, p: Vector3, c: Vector2, sc: float) -> Vector2:
	var q := view * (_basis * p)
	return c + Vector2(q.x, -q.y) * sc


func _drone(c: Vector2, sc: float) -> void:
	# Schuin van achteren-boven bekeken.
	var view := Basis.from_euler(Vector3(-0.5, 0.6, 0)).inverse()
	# Grondschaduw / horizonlijn
	var g0 := c + Vector2(-sc * 1.6, sc * 1.25)
	draw_line(g0, g0 + Vector2(sc * 3.2, 0), Color(0.3, 0.5, 1.0, 0.35), 2.0)
	var motors := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]
	# Armen
	for m: Vector3 in motors:
		draw_line(_project(view, Vector3.ZERO, c, sc), _project(view, m * 0.7, c, sc), Color(0.6, 0.62, 0.7), 4.0)
	# Body
	var body := [Vector3(-0.22, 0, -0.35), Vector3(0.22, 0, -0.35), Vector3(0.22, 0, 0.35), Vector3(-0.22, 0, 0.35)]
	var pts := PackedVector2Array()
	for b: Vector3 in body:
		pts.append(_project(view, b, c, sc))
	draw_colored_polygon(pts, Color(0.18, 0.18, 0.24))
	# Bovenkant (zodat je ziet wanneer hij op z'n kop hangt): stip op de 'up'-as
	var up_tip := _project(view, Vector3(0, 0.35, 0), c, sc)
	draw_line(_project(view, Vector3.ZERO, c, sc), up_tip, Color(0.3, 1.0, 0.5, 0.8), 2.0)
	draw_circle(up_tip, 4.0, Color(0.3, 1.0, 0.5))
	# Props
	for i in motors.size():
		var m: Vector3 = motors[i] * 0.7
		var col := UI.ACCENT if m.z < 0 else UI.BLUE
		var ring := PackedVector2Array()
		for k in 21:
			var a := k * TAU / 20.0
			ring.append(_project(view, m + Vector3(cos(a), 0.03, sin(a)) * 0.33, c, sc))
		draw_polyline(ring, col, 2.0)
		draw_circle(_project(view, m, c, sc), 4.0, col)
	# Camera / neus
	var nose := _project(view, Vector3(0, 0.05, -0.55), c, sc)
	draw_line(_project(view, Vector3(0, 0.05, -0.3), c, sc), nose, UI.YELLOW, 4.0)
	draw_circle(nose, 5.0, UI.YELLOW)
	draw_string(_font, Vector2(c.x - sc * 1.6, c.y + sc * 1.25 + 18), "geel = voorkant · groen = bovenkant",
		HORIZONTAL_ALIGNMENT_CENTER, sc * 3.2, 12, UI.DIM)
