class_name SBTunnels
extends RefCounted
## Tunnelcomplex onder Calder's World (mijn van Kessel, de diepte onder Iron Root).
##
## Gebouwd als raster van cellen van C meter: de route en de kamers worden "uitgegraven",
## en elke uitgegraven cel krijgt een wand, vloer of plafond waar de buurcel dicht is.
## Zo kloppen bochten, schachten en kamers vanzelf. De route (van ingang tot het diepste
## punt) gebruikt de missie voor de race tegen de explosie.

const C := 8.0
const T := 1.2

var pm: SBPlanetMap
var root: Node3D
var style := "mine"
var cells := {}
## Middelpunten van de cellen op de route, in wereldcoördinaten (ingang eerst).
var route: Array = []
## Afstand langs de route tot elk routepunt.
var route_s: Array = []
var _rng := RandomNumberGenerator.new()
var s := 1.0


func _init(map: SBPlanetMap, origin: Vector3, st: String) -> void:
	pm = map
	style = st
	s = map.s
	_rng.seed = 4242 if st == "mine" else 777
	root = Node3D.new()
	root.position = origin
	map.L.add_child(root)


func world(c: Vector3i) -> Vector3:
	return root.position + Vector3(c) * C * s


## Graaf een rechte lijn per as (eerst x, dan y, dan z) langs de waypoints; de cellen komen op de route.
func carve_route(wps: Array) -> void:
	var cur: Vector3i = wps[0]
	_add_route(cur)
	for i in range(1, wps.size()):
		var to: Vector3i = wps[i]
		for ax in 3:
			while cur[ax] != to[ax]:
				cur[ax] += signi(to[ax] - cur[ax])
				_add_route(cur)
	var acc := 0.0
	route_s = [0.0]
	for i in range(1, route.size()):
		acc += (route[i] as Vector3).distance_to(route[i - 1])
		route_s.append(acc)


func _add_route(c: Vector3i) -> void:
	cells[c] = true
	route.append(world(c))


func carve_room(lo: Vector3i, hi: Vector3i) -> void:
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				cells[Vector3i(x, y, z)] = true


func length() -> float:
	return float(route_s[-1]) if not route_s.is_empty() else 0.0


## Punt op de route op afstand d vanaf de ingang.
func point_at(d: float) -> Vector3:
	if route.size() < 2:
		return route[0] if not route.is_empty() else root.position
	d = clampf(d, 0.0, length())
	for i in range(1, route.size()):
		if float(route_s[i]) >= d:
			var a: Vector3 = route[i - 1]
			var b: Vector3 = route[i]
			var seg := float(route_s[i]) - float(route_s[i - 1])
			return a.lerp(b, (d - float(route_s[i - 1])) / maxf(seg, 0.001))
	return route[-1]


## Hoe ver langs de route zit p (dichtstbijzijnde stuk).
func progress(p: Vector3) -> float:
	var best := 1e20
	var out := 0.0
	for i in range(1, route.size()):
		var a: Vector3 = route[i - 1]
		var b: Vector3 = route[i]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q := a + ab * t
		var d := q.distance_squared_to(p)
		if d < best:
			best = d
			out = float(route_s[i - 1]) + ab.length() * t
	return out


## Zit p in een uitgegraven cel?
func inside(p: Vector3) -> bool:
	return cells.has(_cell_of(p))


func _cell_of(p: Vector3) -> Vector3i:
	var l := (p - root.position) / (C * s)
	return Vector3i(roundi(l.x), roundi(l.y), roundi(l.z))


## Vloerhoogte van de cel waar p in zit (of de onderste cel van die kolom).
func floor_at(p: Vector3) -> float:
	var c := _cell_of(p)
	if cells.has(c):
		return world(c).y - C * 0.5 * s
	for dy in range(0, 12):
		for sg: int in [-1, 1]:
			var k := Vector3i(c.x, c.y + dy * sg, c.z)
			if cells.has(k):
				return world(k).y - C * 0.5 * s
	return root.position.y - 40.0 * C * s


# ================================================================== bouwen

func build() -> void:
	var rock := Color(0.36, 0.3, 0.25) if style == "mine" else Color(0.3, 0.31, 0.34)
	var floor_c := Color(0.3, 0.24, 0.18) if style == "mine" else Color(0.22, 0.22, 0.25)
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for c: Vector3i in cells:
		var m := Vector3(c) * C
		for d: Vector3i in dirs:
			if cells.has(c + d):
				continue
			var dv := Vector3(d)
			var size := Vector3(C + T * 2.0, C + T * 2.0, C + T * 2.0)
			size[_axis(d)] = T
			var col := rock.lerp(Color(0.32, 0.27, 0.22) if style == "mine" else Color(0.28, 0.29, 0.32), _rng.randf() * 0.5)
			if d.y == -1:
				col = floor_c
			pm._bx(root, m + dv * (C * 0.5 + T * 0.5), size, col)
	_decor()


func _axis(d: Vector3i) -> int:
	return 0 if d.x != 0 else (1 if d.y != 0 else 2)


func _decor() -> void:
	var lamp_c := Color(1.0, 0.7, 0.3) if style == "mine" else Color(1.0, 0.25, 0.15)
	var beam_c := Color(0.42, 0.28, 0.15) if style == "mine" else Color(0.35, 0.36, 0.4)
	for i in route.size():
		var p: Vector3 = route[i]
		var prev: Vector3 = route[maxi(i - 1, 0)]
		var nxt: Vector3 = route[mini(i + 1, route.size() - 1)]
		var dir := (nxt - prev)
		dir.y = 0.0
		if dir.length() < 0.01:
			continue
		dir = dir.normalized()
		var side := dir.cross(Vector3.UP)
		var lp := (p - root.position) / s
		var half := C * 0.5 - 0.3
		# Stutten (mijn) of stalen ribben (basis) om de cel
		if i % 2 == 0:
			for sg: float in [-1.0, 1.0]:
				_part(lp + side * half * sg, Vector3(0.5, C, 0.5), beam_c, side)
			_part(lp + Vector3.UP * (C * 0.5 - 0.35), Vector3(0.5, 0.5, C), beam_c, side)
		# Lampjes en af en toe een echt licht
		if i % 3 == 0:
			pm._lamp(root, lp + Vector3.UP * (C * 0.5 - 0.9) + side * (half - 0.4), lamp_c, 0.22, style != "mine")
		if i % 2 == 0:
			var ol := OmniLight3D.new()
			ol.light_color = lamp_c
			ol.light_energy = 2.6
			ol.omni_range = 17.0 * s
			ol.position = (lp + Vector3.UP * 1.5) * s
			root.add_child(ol)
		# Rails of buizen langs de vloer
		if style == "mine":
			for sg: float in [-0.7, 0.7]:
				_part(lp + Vector3(0, -C * 0.5 + 0.1, 0) + side * sg, Vector3(0.12, 0.15, C), Color(0.4, 0.38, 0.36), side, false)
		else:
			for sg: float in [-1.0, 1.0]:
				_part(lp + Vector3(0, -C * 0.5 + 0.6, 0) + side * (half - 0.4) * sg, Vector3(0.5, 0.5, C), Color(0.3, 0.32, 0.35), side, false)
		# Obstakels: een balk dwars door de tunnel (erover of eronder door), soms een kar
		if i > 3 and i < route.size() - 4 and i % 5 == 2:
			var hy: float = -1.6 if _rng.randi() % 2 == 0 else 1.4
			_part(lp + Vector3.UP * hy, Vector3(C, 0.7, 0.7), beam_c.darkened(0.2), side)
		if style == "mine" and i % 7 == 4:
			_part(lp + Vector3(0, -C * 0.5 + 0.9, 0), Vector3(1.6, 1.4, 2.4), Color(0.3, 0.26, 0.22), side)
			_part(lp + Vector3(0, -C * 0.5 + 1.75, 0), Vector3(1.4, 0.5, 2.2), Color(0.12, 0.1, 0.09), side, false)


## Blok in de lokale ruimte van de tunnel, met z langs de tunnel (side = zijwaarts).
func _part(pos: Vector3, size: Vector3, col: Color, side: Vector3, solid := true) -> void:
	var yaw := atan2(side.x, side.z) + PI * 0.5
	pm._bx(root, pos, size, col, yaw, solid)


## Extra cellen zonder ze aan de route toe te voegen (zijgangen, verbinding met een schacht).
func carve_route_extra(list: Array) -> void:
	for c: Vector3i in list:
		cells[c] = true
