class_name ThemeObstacles
extends SickObstacles
## Obstakels die bij het thema van een race passen (de huiskamer krijgt voetballen en een
## dekenfort, het magazijn stellingen en een heftruck, de sloperij een kraan met een magneet ...).
## Gebruikt alle helpers van SickObstacles (part, grp, gap, ...), dus ook dezelfde maten:
## whoop-meters, W/H = breedte/hoogte van de gang, z = midden van het obstakel.
##
## Per thema: eigen obstakels (THEMED) plus de obstakels uit de grote bibliotheek die erbij passen
## (FITS). In de races met een thema komen ze in plaats van willekeurige gekke obstakels.

const THEMED := {
	"home": ["football_match", "sofa_fort", "bookcase_wall", "ceiling_fan", "lego_tower"],
	"garage": ["tool_wall", "hanging_bikes", "roll_door", "workbench"],
	"gym": ["basket_hoop", "soccer_goals", "climb_ropes", "uneven_bars", "football_match"],
	"warehouse": ["pallet_racks", "forklift_lift", "conveyor", "crate_maze", "chain_hooks"],
	"parking": ["boom_gates", "parked_rows", "hazard_pillars"],
	"bando": ["crushed_stack", "crane_magnet", "tire_wall", "barrel_roll", "scrap_pipes"],
	"quarry": ["rolling_boulders", "dump_truck", "rock_arches", "excavator", "quarry_conveyor"],
	"skatepark": ["sk_light_truss", "sk_banner_wall", "sk_containers", "sk_billboards", "sk_full_pipe",
		"sk_halfpipe", "sk_quarter_pipes", "sk_kicker_gap", "sk_skaters"],
}

const FITS := {
	"home": ["rubber_duck", "pizza", "donut", "vinyl", "boombox", "chess", "dominoes", "spinning_tops",
		"bowling", "tv_wall", "lava_lamps", "pinata"],
	"garage": ["car_wreck", "tire_fire", "cone_zone", "monster_tires", "crusher", "pendulums", "boombox", "dominoes"],
	"gym": ["bowling", "hamster_wheel", "pendulums", "spinning_tops", "bubbles", "laser_grid", "chess"],
	"warehouse": ["cart_pile", "crusher", "laser_grid", "elevator_doors", "guillotine", "dominoes", "pendulums"],
	"parking": ["car_wreck", "car_pileup", "traffic_jam", "bus_lane", "cone_zone", "burning_car", "elevator_doors",
		"graffiti_arches", "tire_fire"],
	"bando": ["car_wreck", "car_pileup", "burning_car", "tire_fire", "monster_tires", "crusher", "guillotine", "cart_pile"],
	"quarry": ["stalactites", "sandworm", "crusher", "cone_zone", "monster_tires", "cactus"],
	"skatepark": ["graffiti_arches", "sk_funbox", "sk_bowl", "sk_stair_set", "sk_rail_garden", "boombox", "spinning_tops"],
}


## De stapel waaruit de race zijn obstakels trekt: alle eigen obstakels twee keer, plus de passende.
static func pool(style: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in THEMED.get(style, []):
		out.append(k)
		out.append(k)
	for k: String in FITS.get(style, []):
		out.append(k)
	return out


# ================================================================== kleine bouwstenen

func _wood(c := Color(0.55, 0.38, 0.22)) -> StandardMaterial3D:
	return mat(c, 0.8)


## Hangende ketting/touw van de bovenkant naar beneden (alleen visueel).
func _rope(parent: Node3D, top: Vector3, length: float, c := Color(0.55, 0.45, 0.3), thick := 0.05) -> void:
	part(parent, "cyl", top + v(0, -length * 0.5, 0), v(thick, length, 0), mat(c, 0.9), Vector3.ZERO, false)


## Doos/krat met tape (karton) of houten latten.
func _crate(parent: Node3D, pos: Vector3, size: Vector3, wooden := false, rot := Vector3.ZERO) -> void:
	if wooden:
		part(parent, "box", pos, size, _wood(Color(0.62, 0.45, 0.26)), rot)
		for k in 3:
			part(parent, "box", pos + v(0, (k - 1) * size.y * 0.33, size.z * 0.5 + 0.01), v(size.x * 1.01, size.y * 0.08, 0.02),
				_wood(Color(0.45, 0.3, 0.16)), rot, false)
	else:
		part(parent, "box", pos, size, skin_mat("cardboard"), rot)


func _tire(parent: Node3D, pos: Vector3, d: float, rot := Vector3.ZERO, collide := true) -> void:
	part(parent, "torus", pos, v(d, 0, d * 0.34), mat(Color(0.06, 0.06, 0.06), 0.95), rot, collide)


func _barrel(parent: Node3D, pos: Vector3, d: float, h: float, rot := Vector3.ZERO, c := Color(-1, 0, 0)) -> void:
	var m: Material = skin_mat("rust") if c.r < 0.0 else mat(c, 0.5)
	part(parent, "cyl", pos, v(d, h, 0), m, rot)
	for k in 2:
		part(parent, "torus", pos + (Basis.from_euler(rot * (PI / 180.0)) * v(0, (k - 0.5) * h * 0.55, 0)), v(d * 1.04, 0, 0.04),
			mat(Color(0.18, 0.1, 0.06), 0.6), rot, false)


## Stalen staander met gele/zwarte strepen.
func _hazard_post(pos: Vector3, h: float, t := 0.3) -> void:
	part(L, "box", pos + v(0, h * 0.5, 0), v(t, h, t), skin_mat("hazard"))


# ================================================================== HUISKAMER

func _o_football_match(z: float) -> void:
	# Klein doel met een net; voetballen rollen en stuiteren dwars door de kamer
	var gw := minf(2.4, W * 0.55)
	var gh := minf(1.3, H * 0.5)
	var gx := free_x(gw * 0.5 + 0.2)
	var white := mat(WHITE, 0.3)
	for sx: float in [-1.0, 1.0]:
		part(L, "cyl", v(gx + sx * gw * 0.5, gh * 0.5, z), v(0.1, gh, 0), white)
	part(L, "cyl", v(gx, gh, z), v(0.1, gw + 0.1, 0), white, v(0, 0, 90))
	# net (doorzichtig) schuin naar achteren
	part(L, "box", v(gx, gh * 0.5, z - 0.6), v(gw, gh, 0.03), glass(WHITE, 0.15), v(-25, 0, 0), false)
	gap("Top Corner", 500, v(gx, gh * 0.5, z), v(gw * 0.9, gh * 0.9, 0.4))
	for i in 4:
		var y := 0.35 if i % 2 == 0 else rng.randf_range(0.8, minf(H - 0.5, 1.8))
		var g := grp(v(0, y, z + (2.6 if i < 2 else -2.6) + (i % 2) * 0.7), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.38, "speed": rng.randf_range(1.0, 1.8), "phase": i * 1.7})
		part(g, "sphere", Vector3.ZERO, v(0.6, 0.6, 0), skin_mat("football"))


func _o_sofa_fort(z: float) -> void:
	# Twee banken met een deken ertussen: vlieg door het dekenfort
	var fabric := mat(Color(0.32, 0.22, 0.45), 0.9)
	var gap_w := minf(1.6, W * 0.4)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (gap_w * 0.5 + 0.55)
		part(L, "box", v(x, 0.3, z), v(1.1, 0.6, 3.0), fabric)
		part(L, "box", v(x + sx * 0.45, 0.85, z), v(0.25, 0.6, 3.0), fabric)
		part(L, "box", v(x, 0.65, z - 1.6), v(1.1, 0.4, 0.25), fabric)
		for k in 3:
			part(L, "box", v(x - sx * 0.1, 0.72, z - 1.0 + k), v(0.6, 0.18, 0.8), skin_mat("toy"), v(0, 0, sx * 12))
	var blanket := mat(Color(0.85, 0.35, 0.3), 0.95)
	part(L, "box", v(0, 1.18, z), v(gap_w + 1.6, 0.05, 3.2), blanket, v(0, 0, 0))
	part(L, "box", v(0, 1.18, z + 1.6), v(gap_w + 1.6, 0.05, 0.05), mat(Color(1, 0.9, 0.5), 0.5), Vector3.ZERO, false)
	gap("Blanket Fort", 450, v(0, 0.55, z), v(gap_w * 0.8, 0.8, 3.0))


func _o_bookcase_wall(z: float) -> void:
	# Boekenkast over de hele breedte; een paar vakken zijn leeg
	var cols := maxi(3, int(W / 1.0))
	var rows := maxi(2, int(H / 0.85))
	var cw := W / cols
	var rh := H / rows
	var wood := _wood()
	var holes := {}
	holes[Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, mini(1, rows - 1)))] = true
	holes[Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(1, rows - 1))] = true
	holes[Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))] = true
	for c in cols + 1:
		part(L, "box", v(-W * 0.5 + c * cw, H * 0.5, z), v(0.08, H, 0.5), wood)
	for r in rows + 1:
		part(L, "box", v(0, r * rh, z), v(W, 0.06, 0.5), wood)
	for c in cols:
		for r in rows:
			var cx := -W * 0.5 + (c + 0.5) * cw
			var cy := (r + 0.5) * rh
			if holes.has(Vector2i(c, r)):
				gap("Bookworm", 400, v(cx, cy, z), v(cw * 0.8, rh * 0.8, 0.5))
				continue
			# rij boeken in allerlei kleuren (één botsblok voor het hele vak)
			part(L, "box", v(cx, cy - rh * 0.1, z), v(cw - 0.1, rh * 0.75, 0.42), mat(Color(0.2, 0.15, 0.12)), Vector3.ZERO, true)
			var x := cx - cw * 0.5 + 0.1
			while x < cx + cw * 0.5 - 0.12:
				var bw := rng.randf_range(0.06, 0.12)
				var bh := rh * rng.randf_range(0.6, 0.85)
				part(L, "box", v(x + bw * 0.5, r * rh + 0.03 + bh * 0.5, z + 0.03), v(bw, bh, 0.44),
					mat(Color.from_hsv(rng.randf(), 0.6, rng.randf_range(0.4, 0.8))), Vector3.ZERO, false)
				x += bw + 0.01


func _o_ceiling_fan(z: float) -> void:
	# Plafondventilator op halve hoogte en twee hanglampen die slingeren
	var y := minf(H * 0.62, H - 0.6)
	_rope(L, v(0, H, z), H - y, Color(0.3, 0.3, 0.32), 0.06)
	var fan := grp(v(0, y, z), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 2.2})
	part(fan, "cyl", Vector3.ZERO, v(0.4, 0.2, 0), mat(Color(0.75, 0.7, 0.6), 0.4))
	var bl := minf(W * 0.42, 2.0)
	for k in 4:
		var a := TAU * k / 4.0
		part(fan, "box", v(cos(a) * bl * 0.5, 0, sin(a) * bl * 0.5), v(bl, 0.04, 0.35), _wood(Color(0.45, 0.3, 0.18)), v(0, -rad_to_deg(a), 0))
	gap("Fan Club", 400, v(0, y * 0.45, z), v(W * 0.6, y * 0.6, 1.5))
	for i in 2:
		var lz := z + (i - 0.5) * 5.0
		var lamp := grp(v(free_x(0.6), H, lz), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 0.45, "speed": 1.4, "phase": i * 2.0})
		_rope(lamp, Vector3.ZERO, 1.0, Color(0.1, 0.1, 0.1), 0.03)
		part(lamp, "hemi", v(0, -1.15, 0), v(0.6, 0.5, 0), mat(Color(0.9, 0.55, 0.2), 0.4), v(180, 0, 0))
		part(lamp, "sphere", v(0, -1.2, 0), v(0.18, 0.18, 0), neon(Color(1.0, 0.85, 0.5), 3.0), Vector3.ZERO, false)


func _o_lego_tower(z: float) -> void:
	# Gigantische speelgoedblokken: twee torens met een brug, en losse stenen op de vloer
	var bw := 0.8
	var gw := minf(1.8, W * 0.4)
	var top := minf(H - 0.5, 2.2)
	var x0 := free_x(gw * 0.5 + bw + 0.1)
	for sx: float in [-1.0, 1.0]:
		var y := 0.0
		var k := 0
		while y < top:
			_brick(L, v(x0 + sx * (gw * 0.5 + bw * 0.5), y + 0.2, z), v(bw, 0.4, 0.8))
			y += 0.4
			k += 1
	_brick(L, v(x0, top + 0.2, z), v(gw + bw * 2.0, 0.4, 0.8))
	gap("Brick Bridge", 400, v(x0, top * 0.5, z), v(gw * 0.85, top * 0.85, 0.8))
	for i in 5:
		_brick(L, v(free_x(0.5), 0.2, z + rng.randf_range(-3.5, 3.5)), v(0.8, 0.4, 0.4), v(0, rng.randf_range(0, 90), 0))


func _brick(parent: Node3D, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var m := skin_mat("toy")
	part(parent, "box", pos, size, m, rot)
	var b := Basis.from_euler(rot * (PI / 180.0))
	var nx := maxi(1, int(round(size.x / 0.4)))
	var nz := maxi(1, int(round(size.z / 0.4)))
	for i in nx:
		for j in nz:
			var o := v((i + 0.5) * size.x / nx - size.x * 0.5, size.y * 0.5 + 0.05, (j + 0.5) * size.z / nz - size.z * 0.5)
			part(parent, "cyl", pos + b * o, v(0.22, 0.1, 0), m, rot, false)


# ================================================================== GARAGE

func _o_tool_wall(z: float) -> void:
	var pb := mat(Color(0.6, 0.48, 0.32), 0.8)
	var hw := minf(1.6, W * 0.35)
	var hh := minf(1.3, H * 0.4)
	var c := Vector2(free_x(hw * 0.5 + 0.3), rng.randf_range(hh * 0.5 + 0.3, H - hh * 0.5 - 0.3))
	wall_hole(z, c, Vector2(hw, hh), pb, 0.1)
	# gaatjes in het gaatjesbord (stipjes) en gereedschap dat ervoor slingert
	for i in 10:
		var tool := grp(v(free_x(0.3), rng.randf_range(1.0, H - 0.2), z + 0.15), Vector3.ZERO,
			{"mode": "swing", "axis": Vector3.BACK, "amount": 0.35, "speed": rng.randf_range(1.5, 2.5), "phase": rng.randf() * 6.0}, false)
		match i % 3:
			0:  # moersleutel
				part(tool, "box", v(0, -0.3, 0), v(0.08, 0.6, 0.03), chrome(), Vector3.ZERO, false)
				part(tool, "torus", v(0, -0.62, 0), v(0.18, 0, 0.05), chrome(), v(90, 0, 0), false)
			1:  # hamer
				part(tool, "box", v(0, -0.25, 0), v(0.06, 0.5, 0.04), _wood(), Vector3.ZERO, false)
				part(tool, "box", v(0, -0.52, 0), v(0.25, 0.1, 0.08), mat(Color(0.2, 0.2, 0.22), 0.4), Vector3.ZERO, false)
			2:  # schroevendraaier
				part(tool, "cyl", v(0, -0.12, 0), v(0.08, 0.24, 0), mat(Color(0.9, 0.2, 0.15), 0.3), Vector3.ZERO, false)
				part(tool, "cyl", v(0, -0.4, 0), v(0.025, 0.32, 0), chrome(), Vector3.ZERO, false)
	gap("Toolbox", 450, v(c.x, c.y, z), v(hw * 0.85, hh * 0.85, 0.3))


func _o_hanging_bikes(z: float) -> void:
	for i in 3:
		var x := (i - 1) * W * 0.3
		var bike := grp(v(x, H - 0.05, z + (i - 1) * 2.2), v(0, 90, 0), {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.25, "speed": 1.1, "phase": i * 1.3})
		var fr := mat(Color.from_hsv(rng.randf(), 0.7, 0.8), 0.3)
		_rope(bike, Vector3.ZERO, 0.5, Color(0.2, 0.2, 0.2), 0.03)
		for k: float in [-0.55, 0.55]:
			part(bike, "torus", v(k, -1.05, 0), v(0.9, 0, 0.07), mat(Color(0.06, 0.06, 0.06), 0.9), v(90, 0, 0))
		part(bike, "box", v(0, -0.85, 0), v(1.1, 0.06, 0.06), fr, v(0, 0, -15))
		part(bike, "box", v(0.1, -0.95, 0), v(0.06, 0.55, 0.06), fr, v(0, 0, 20))
		part(bike, "box", v(-0.35, -0.95, 0), v(0.06, 0.55, 0.06), fr, v(0, 0, -25))
		part(bike, "box", v(0.5, -0.6, 0), v(0.06, 0.06, 0.5), chrome())
	gap("Bike Shed", 400, v(0, H * 0.35, z), v(W * 0.8, H * 0.5, 6.0))


func _o_roll_door(z: float) -> void:
	# Garagedeur die op en neer rolt; door de kier eronder schieten
	var frame := mat(Color(0.3, 0.3, 0.33), 0.5)
	for sx: float in [-1.0, 1.0]:
		part(L, "box", v(sx * (W * 0.5 - 0.1), H * 0.5, z), v(0.2, H, 0.3), frame)
	var door := grp(v(0, H * 0.5, z), Vector3.ZERO, {"mode": "slam", "axis": Vector3.UP, "amount": H * 0.62, "speed": 0.9})
	var dm := mat(Color(0.75, 0.75, 0.72), 0.5)
	part(door, "box", v(0, 0.1, 0), v(W - 0.4, H - 0.2, 0.08), dm)
	for k in 8:
		part(door, "box", v(0, -H * 0.5 + 0.2 + k * (H - 0.4) / 8.0, 0.05), v(W - 0.45, 0.04, 0.03), mat(Color(0.55, 0.55, 0.52)), Vector3.ZERO, false)
	part(door, "box", v(0, -H * 0.5 + 0.15, 0.06), v(W - 0.4, 0.1, 0.05), skin_mat("hazard"), Vector3.ZERO, false)
	gap("Closing Time", 600, v(0, 0.4, z), v(W * 0.7, 0.6, 0.6), true)


func _o_workbench(z: float) -> void:
	var top := minf(1.0, H * 0.35)
	var bw := W * 0.8
	var wood := _wood(Color(0.5, 0.35, 0.2))
	part(L, "box", v(0, top, z), v(bw, 0.12, 1.6), wood)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			part(L, "box", v(sx * bw * 0.46, top * 0.5, z + sz * 0.7), v(0.12, top, 0.12), mat(Color(0.2, 0.22, 0.25), 0.4))
	# bankschroef, verfblikken, een boormachine
	part(L, "box", v(-bw * 0.35, top + 0.18, z), v(0.3, 0.25, 0.4), mat(Color(0.2, 0.35, 0.6), 0.4))
	for i in 4:
		part(L, "cyl", v(rng.randf_range(-bw * 0.2, bw * 0.4), top + 0.18, z + rng.randf_range(-0.6, 0.6)), v(0.3, 0.3, 0),
			mat(Color.from_hsv(rng.randf(), 0.7, 0.9), 0.3))
	gap("Under the Bench", 400, v(0, top * 0.45, z), v(bw * 0.8, top * 0.6, 1.6))
	# zaagbokken met een plank er schuin overheen
	part(L, "box", v(free_x(0.8), 0.6, z - 3.0), v(1.6, 0.06, 0.4), wood, v(0, 20, 8))


# ================================================================== GYM

func _o_basket_hoop(z: float) -> void:
	var y := minf(H * 0.62, H - 0.8)
	var x := free_x(0.9)
	part(L, "box", v(x, y + 0.45, z - 0.35), v(1.6, 1.1, 0.06), glass(WHITE, 0.35))
	part(L, "box", v(x, y + 0.3, z - 0.31), v(0.55, 0.42, 0.01), neon(Color(1.0, 0.4, 0.15), 1.2), Vector3.ZERO, false)
	part(L, "torus", v(x, y, z), v(1.0, 0, 0.06), mat(Color(1.0, 0.35, 0.1), 0.3), v(90, 0, 0))
	part(L, "torus", v(x, y - 0.25, z + 0.05), v(0.85, 0, 0.02), glass(WHITE, 0.3), v(90, 0, 0), false)
	gap("Swish", 650, v(x, y, z), v(0.6, 0.6, 0.4))
	for i in 4:
		var b := grp(v(free_x(0.5), 0.4, z + rng.randf_range(-3.5, 3.5)), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.UP, "amount": rng.randf_range(0.4, minf(1.4, H * 0.35)), "speed": rng.randf_range(2.5, 4.0), "phase": rng.randf() * 6.0})
		part(b, "sphere", v(0, 0.3, 0), v(0.5, 0.5, 0), skin_mat("basketball"))


func _o_soccer_goals(z: float) -> void:
	_o_football_match(z + 2.0)
	var gw := minf(2.0, W * 0.45)
	var gh := minf(1.1, H * 0.45)
	var gx := free_x(gw * 0.5 + 0.2)
	var white := mat(WHITE, 0.3)
	for sx: float in [-1.0, 1.0]:
		part(L, "cyl", v(gx + sx * gw * 0.5, gh * 0.5, z - 2.5), v(0.1, gh, 0), white)
	part(L, "cyl", v(gx, gh, z - 2.5), v(0.1, gw + 0.1, 0), white, v(0, 0, 90))
	gap("Golazo", 500, v(gx, gh * 0.5, z - 2.5), v(gw * 0.9, gh * 0.9, 0.4))


func _o_climb_ropes(z: float) -> void:
	for i in 7:
		var x := -W * 0.42 + i * W * 0.84 / 6.0
		var rz := z + rng.randf_range(-2.5, 2.5)
		var r := grp(v(x, H, rz), Vector3.ZERO, {"mode": "swing", "axis": pick([Vector3.RIGHT, Vector3.BACK]), "amount": 0.35, "speed": rng.randf_range(1.0, 1.6), "phase": rng.randf() * 6.0})
		var ln := H - rng.randf_range(0.3, 0.8)
		part(r, "cyl", v(0, -ln * 0.5, 0), v(0.1, ln, 0), mat(Color(0.75, 0.62, 0.4), 0.95))
		for k in 4:
			part(r, "sphere", v(0, -ln * (0.25 + k * 0.2), 0), v(0.16, 0.12, 0), mat(Color(0.65, 0.52, 0.32), 0.95), Vector3.ZERO, false)
	gap("Rope Climb", 450, v(0, H * 0.5, z), v(W * 0.8, H * 0.7, 5.0))


func _o_uneven_bars(z: float) -> void:
	var chromed := chrome()
	var y1 := minf(0.9, H * 0.3)
	var y2 := minf(y1 + 1.1, H - 0.5)
	for i in 2:
		var bz := z + (i - 0.5) * 1.6
		var by := y1 if i == 0 else y2
		part(L, "cyl", v(0, by, bz), v(0.07, W - 0.3, 0), chromed, v(0, 0, 90))
		for sx: float in [-1.0, 1.0]:
			part(L, "cyl", v(sx * (W * 0.5 - 0.2), by * 0.5, bz), v(0.1, by, 0), mat(Color(0.2, 0.3, 0.7), 0.4))
	# springkast en matten
	part(L, "box", v(free_x(0.8), 0.45, z + 3.0), v(1.2, 0.9, 0.7), _wood(Color(0.7, 0.55, 0.35)))
	part(L, "box", v(0, 0.05, z - 3.0), v(W * 0.7, 0.1, 1.6), skin_mat("mat"))
	gap("Giant Swing", 450, v(0, (y1 + y2) * 0.5, z), v(W * 0.8, (y2 - y1) * 0.7, 1.6))


# ================================================================== MAGAZIJN

func _o_pallet_racks(z: float) -> void:
	# Stelling over de hele breedte: staanders, liggers en pallets met dozen. Twee vakken leeg.
	var bays := maxi(2, int(W / 1.7))
	var bw := W / bays
	var levels := maxi(2, int(H / 1.1))
	var lh := H / levels
	var steel := mat(Color(0.15, 0.35, 0.75), 0.4)
	var beam := mat(Color(1.0, 0.5, 0.1), 0.4)
	var empty := {}
	empty[Vector2i(rng.randi_range(0, bays - 1), 0)] = true
	empty[Vector2i(rng.randi_range(0, bays - 1), rng.randi_range(1, levels - 1))] = true
	for b in bays + 1:
		part(L, "box", v(-W * 0.5 + b * bw, H * 0.5, z), v(0.1, H, 1.0), steel)
	for l in range(1, levels):
		part(L, "box", v(0, l * lh, z + 0.45), v(W, 0.1, 0.08), beam)
		part(L, "box", v(0, l * lh, z - 0.45), v(W, 0.1, 0.08), beam)
	for b in bays:
		for l in levels:
			var cx := -W * 0.5 + (b + 0.5) * bw
			var y0 := l * lh + 0.05
			if empty.has(Vector2i(b, l)):
				gap("Rack Attack", 450, v(cx, y0 + lh * 0.45, z), v(bw * 0.7, lh * 0.7, 1.0))
				continue
			part(L, "box", v(cx, y0 + 0.06, z), v(bw - 0.2, 0.12, 0.9), _wood(Color(0.6, 0.45, 0.28)))
			var ch := minf(lh - 0.3, 0.8)
			_crate(L, v(cx, y0 + 0.12 + ch * 0.5, z), v(bw - 0.35, ch, 0.8), rng.randf() < 0.3)


func _o_forklift_lift(z: float) -> void:
	var side := float(pick([-1.0, 1.0]))
	var fx := side * (W * 0.5 - 0.9)
	var yel := mat(Color(1.0, 0.72, 0.1), 0.4)
	part(L, "box", v(fx, 0.55, z + 0.6), v(1.2, 0.8, 1.6), yel)
	part(L, "box", v(fx, 1.35, z + 0.9), v(1.1, 0.06, 1.0), mat(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	for k: float in [-0.5, 0.5]:
		part(L, "box", v(fx + k, 1.0, z + 1.3), v(0.06, 0.8, 0.06), mat(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	for wz: float in [0.0, 1.2]:
		for sx: float in [-0.6, 0.6]:
			part(L, "cyl", v(fx + sx, 0.25, z + wz), v(0.5, 0.2, 0), mat(Color(0.06, 0.06, 0.06), 0.9), v(0, 0, 90), false)
	# mast + vorken met een pallet die op en neer gaat, uitstekend over het pad
	part(L, "box", v(fx, H * 0.5, z - 0.3), v(0.9, H, 0.12), mat(Color(0.2, 0.2, 0.22), 0.4))
	var lift := grp(v(fx - side * 1.0, 0.5, z - 0.4), Vector3.ZERO, {"mode": "bob", "axis": Vector3.UP, "amount": minf(H * 0.3, 1.2), "speed": 0.8})
	part(lift, "box", v(side * 0.4, 0.0, 0), v(2.2, 0.08, 0.9), _wood(Color(0.6, 0.45, 0.28)))
	_crate(lift, v(0, 0.4, 0), v(1.2, 0.7, 0.8))
	gap("Forklift Dodge", 400, v(-fx * 0.4, H * 0.5, z), v(W * 0.4, H * 0.6, 2.0))


func _o_conveyor(z: float) -> void:
	_belt(z, false)


func _o_quarry_conveyor(z: float) -> void:
	_belt(z, true)


## Lopende band dwars over de gang, met dozen (of stenen) die eroverheen schuiven.
func _belt(z: float, rocks: bool) -> void:
	var y := minf(H * 0.48, 1.6)
	var frame := mat(Color(0.25, 0.27, 0.3), 0.5)
	part(L, "box", v(0, y, z), v(W, 0.12, 1.0), mat(Color(0.08, 0.08, 0.08), 0.9))
	for sx: float in [-0.3, 0.3]:
		part(L, "box", v(sx * W, y * 0.5, z), v(0.15, y, 0.9), frame)
	for k in 7:
		part(L, "cyl", v(-W * 0.45 + k * W * 0.15, y - 0.08, z), v(0.14, 1.0, 0), chrome(), v(90, 0, 0), false)
	for i in 3:
		var item := grp(v(0, y + 0.35, z), Vector3.ZERO, {"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.42, "speed": 0.7, "phase": i * 2.1})
		if rocks:
			part(item, "sphere", Vector3.ZERO, v(0.65, 0.6, 0), skin_mat("rock"))
		else:
			_crate(item, Vector3.ZERO, v(0.6, 0.55, 0.6), i == 1)
	gap("Under the Belt", 400, v(0, y * 0.45, z), v(W * 0.6, y * 0.6, 1.0))
	gap("Over the Belt", 300, v(0, (y + H) * 0.5 + 0.2, z), v(W * 0.6, maxf(0.4, (H - y) * 0.4), 1.0))


func _o_crate_maze(z: float) -> void:
	for i in 2:
		var wz := z + (i - 0.5) * 4.0
		var hole := free_x(0.9)
		var x := -W * 0.5 + 0.4
		while x < W * 0.5 - 0.3:
			var cw := rng.randf_range(0.7, 1.0)
			if absf(x + cw * 0.5 - hole) > 0.85:
				var y := 0.0
				while y < H - 0.5:
					var ch := rng.randf_range(0.55, 0.8)
					_crate(L, v(x + cw * 0.5, y + ch * 0.5, wz), v(cw - 0.05, ch - 0.02, 0.8), rng.randf() < 0.35, v(0, rng.randf_range(-6, 6), 0))
					y += ch
			x += cw
		gap("Crate Escape", 400, v(hole, H * 0.45, wz), v(1.2, H * 0.6, 0.8))


func _o_chain_hooks(z: float) -> void:
	for i in 4:
		var hook := grp(v(free_x(0.8), H, z + (i - 1.5) * 1.8), Vector3.ZERO,
			{"mode": "swing", "axis": Vector3.RIGHT if i % 2 == 0 else Vector3.BACK, "amount": 0.5, "speed": 1.3, "phase": i * 1.4})
		var ln := rng.randf_range(H * 0.35, H * 0.55)
		for k in int(ln / 0.18):
			part(hook, "torus", v(0, -0.09 - k * 0.18, 0), v(0.14, 0, 0.03), chrome(), v(0, (k % 2) * 90, 90), false)
		part(hook, "torus", v(0, -ln - 0.1, 0), v(0.3, 0, 0.06), mat(Color(1.0, 0.7, 0.1), 0.4), v(90, 0, 0), false)
		_crate(hook, v(0, -ln - 0.6, 0), v(0.8, 0.7, 0.8), i % 2 == 1)
	gap("Hook Line", 400, v(0, H * 0.3, z), v(W * 0.8, H * 0.4, 6.0))


# ================================================================== PARKEERGARAGE

func _o_boom_gates(z: float) -> void:
	# Twee slagbomen naast elkaar; ze gaan om de beurt open en dicht
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var bx := sx * (W * 0.5 - 0.35)
		part(L, "box", v(bx, 0.5, z), v(0.5, 1.0, 0.5), mat(Color(0.85, 0.85, 0.85), 0.4))
		part(L, "box", v(bx, 1.02, z), v(0.3, 0.06, 0.3), neon(Color(1.0, 0.2, 0.1) if i == 0 else Color(0.3, 1.0, 0.3), 2.0), Vector3.ZERO, false)
		var arm := grp(v(bx, 0.85, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 0.75, "speed": 1.2, "phase": i * PI})
		var al := W * 0.5 - 0.3
		part(arm, "box", v(-sx * al * 0.5, 0, 0), v(al, 0.12, 0.1), skin_mat("hazard"))
	gap("Boom!", 500, v(0, 0.45, z), v(W * 0.5, 0.4, 0.5), true)
	_hazard_post(v(0, 0, z + 2.5), minf(H, 2.6), 0.35)


func _o_parked_rows(z: float) -> void:
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		car(v(sx * (W * 0.5 - 0.8), 0, z - 3.0 + i * 2.0), v(0, sx * 70.0, 0), pick(CAR_COLORS), false, false)
	# één auto rijdt achteruit de baan op
	var moving := grp(v(0, 0, z), Vector3.ZERO, {"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.25, "speed": 0.6})
	part(moving, "box", v(0, 0.45, 0), v(1.0, 0.5, 2.0), mat(pick(CAR_COLORS), 0.3))
	part(moving, "box", v(0, 0.85, 0.1), v(0.9, 0.35, 1.1), glass(Color(0.3, 0.4, 0.5), 0.6))
	for wx: float in [-0.5, 0.5]:
		for wz: float in [-0.65, 0.65]:
			part(moving, "cyl", v(wx, 0.2, wz), v(0.4, 0.15, 0), mat(Color(0.05, 0.05, 0.05), 0.9), v(0, 0, 90), false)
	part(moving, "box", v(0, 0.55, 1.01), v(0.8, 0.08, 0.02), neon(Color(1.0, 1.0, 0.95), 3.0), Vector3.ZERO, false)
	gap("Reverse Parking", 350, v(0, 1.6, z), v(W * 0.8, 0.8, 2.0))


func _o_hazard_pillars(z: float) -> void:
	for i in 6:
		var px := free_x(0.4)
		_hazard_post(v(px, 0, z + (i - 2.5) * 1.3), H, 0.45)
	# lage leidingen tegen het plafond
	for k in 2:
		part(L, "cyl", v(0, H - 0.25 - k * 0.3, z + (k - 0.5) * 2.0), v(0.25, W, 0), mat(Color(0.6, 0.6, 0.62), 0.4), v(0, 0, 90))
	gap("Pillar Weave", 400, v(0, H * 0.4, z), v(W * 0.8, H * 0.5, 7.0))


# ================================================================== SLOPERIJ

func _crushed_car(parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> void:
	var c: Color = pick(CAR_COLORS)
	part(parent, "box", pos, v(1.0, 0.42, 1.9), mat(c.darkened(0.35), 0.8), rot)
	part(parent, "box", pos + v(0, 0.05, 0), v(1.02, 0.18, 1.92), skin_mat("rust"), rot, false)


func _o_crushed_stack(z: float) -> void:
	var gw := minf(1.8, W * 0.38)
	var x0 := free_x(gw * 0.5 + 1.0)
	var top := minf(H - 0.6, 2.6)
	for sx: float in [-1.0, 1.0]:
		var y := 0.21
		while y < top:
			_crushed_car(L, v(x0 + sx * (gw * 0.5 + 0.55), y, z), v(0, 90 + rng.randf_range(-8, 8), rng.randf_range(-3, 3)))
			y += 0.43
	_crushed_car(L, v(x0, top + 0.21, z), v(0, 90, 0))
	gap("Car Sandwich", 450, v(x0, top * 0.5, z), v(gw * 0.85, top * 0.85, 1.0))
	for i in 3:
		_crushed_car(L, v(free_x(0.8), 0.21, z + rng.randf_range(2.0, 3.5) * pick([-1.0, 1.0])), v(0, rng.randf_range(0, 180), 0))


func _o_crane_magnet(z: float) -> void:
	var side := float(pick([-1.0, 1.0]))
	var mx := side * (W * 0.5 - 0.3)
	var yel := skin_mat("hazard")
	part(L, "box", v(mx, H * 0.5, z), v(0.35, H, 0.35), yel)
	part(L, "box", v(mx - side * W * 0.35, H - 0.25, z), v(W * 0.7, 0.3, 0.35), yel)
	var mag := grp(v(0, H - 0.4, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.BACK, "amount": 0.7, "speed": 0.9})
	var ln := H * 0.45
	for k in int(ln / 0.2):
		part(mag, "torus", v(0, -0.1 - k * 0.2, 0), v(0.15, 0, 0.03), chrome(), v(0, (k % 2) * 90, 90), false)
	part(mag, "cyl", v(0, -ln - 0.1, 0), v(1.2, 0.3, 0), mat(Color(0.2, 0.2, 0.22), 0.4))
	part(mag, "cyl", v(0, -ln - 0.27, 0), v(1.1, 0.04, 0), neon(Color(1.0, 0.5, 0.15), 1.5), Vector3.ZERO, false)
	_crushed_car(mag, v(0, -ln - 0.55, 0), v(0, 30, 0))
	gap("Magnetic", 500, v(0, H * 0.25, z), v(W * 0.7, H * 0.35, 1.2))


func _o_tire_wall(z: float) -> void:
	var d := 0.9
	var hole := free_x(1.0)
	var hy := rng.randf_range(0.9, H - 0.9)
	var cols := int(W / d)
	var rows := int(H / (d * 0.36))
	for c in cols:
		var x := -W * 0.5 + (c + 0.5) * W / cols
		for r in rows:
			var y := (r + 0.5) * H / rows
			if Vector2(x - hole, y - hy).length() < 0.75:
				continue
			_tire(L, v(x, y, z), d, Vector3.ZERO, true)
	# ring van banden rond het gat
	_tire(L, v(hole, hy, z + 0.4), 1.5, v(90, 0, 0), false)
	gap("Tire Tunnel", 500, v(hole, hy, z), v(0.8, 0.8, 0.8))


func _o_barrel_roll(z: float) -> void:
	for i in 4:
		var b := grp(v(0, 0.4, z + (i - 1.5) * 1.8), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.38, "speed": rng.randf_range(0.9, 1.5), "phase": i * 1.6})
		_barrel(b, Vector3.ZERO, 0.75, 1.0, v(90, 0, 0), Color(-1, 0, 0) if i % 2 == 0 else Color(0.15, 0.3, 0.55))
	# piramide van tonnen aan de kant
	var sx := float(pick([-1.0, 1.0]))
	for r in 3:
		for k in 3 - r:
			_barrel(L, v(sx * (W * 0.5 - 0.5 - k * 0.8 - r * 0.4), 0.5 + r * 1.0, z + 3.2), 0.75, 1.0)
	gap("Barrel Roll", 450, v(0, 1.4, z), v(W * 0.8, 0.8, 6.0))


func _o_scrap_pipes(z: float) -> void:
	# Grote roestige pijp: vlieg er dwars doorheen. Eromheen schroot.
	var r := minf(H * 0.32, 1.1)
	var px := free_x(r + 0.2)
	var length := 4.0
	var n := 12
	for k in n:
		var a := TAU * k / n
		var seg := 2.0 * r * sin(PI / n) + 0.05
		part(L, "box", v(px + cos(a) * r, r + 0.1 + sin(a) * r, z), v(0.15, seg, length), skin_mat("rust"), v(0, 0, rad_to_deg(a)))
	_tire(L, v(px, r + 0.1, z + length * 0.5), r * 2.3, v(90, 0, 0), false)
	gap("Down the Pipe", 550, v(px, r + 0.1, z), v(r, r, length))
	for i in 5:
		part(L, "box", v(free_x(0.5), 0.15, z + rng.randf_range(-3.5, 3.5)), v(rng.randf_range(0.5, 1.2), 0.08, rng.randf_range(0.4, 1.0)),
			skin_mat("rust"), v(rng.randf_range(-15, 15), rng.randf_range(0, 180), rng.randf_range(-15, 15)))
	# oude koelkast
	part(L, "box", v(-px * 0.5 + pick([-1.0, 1.0]) * 0.4, 0.9, z - 3.0), v(0.8, 1.8, 0.7), mat(Color(0.85, 0.85, 0.8), 0.5), v(0, 20, 6))


# ================================================================== GROEVE

func _o_rolling_boulders(z: float) -> void:
	for i in 4:
		var d := rng.randf_range(0.9, minf(1.6, H * 0.4))
		var b := grp(v(0, d * 0.5, z + (i - 1.5) * 1.9), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.5 - d * 0.5, "speed": rng.randf_range(0.6, 1.2), "phase": i * 1.9})
		part(b, "sphere", Vector3.ZERO, v(d, d, 0), skin_mat())
	gap("Indiana Drone", 500, v(0, 2.0, z), v(W * 0.8, 1.0, 7.0))


func _o_dump_truck(z: float) -> void:
	var yel := mat(Color(0.95, 0.7, 0.1), 0.45)
	var tw := minf(W * 0.75, 3.4)
	var bed_h := minf(1.5, H * 0.35)
	# wielen aan de zijkanten (je vliegt tussen de assen door onder de laadbak)
	for sx: float in [-1.0, 1.0]:
		for wz: float in [-1.4, 0.0, 1.6]:
			_tire(L, v(sx * tw * 0.5, 0.65, z + wz), 1.3, v(0, 0, 90), true)
	part(L, "box", v(0, bed_h, z + 1.9), v(tw * 0.8, 0.9, 1.3), yel)
	part(L, "box", v(0, bed_h + 0.75, z + 2.0), v(tw * 0.55, 0.6, 0.9), glass(Color(0.3, 0.4, 0.5), 0.6))
	var bed := grp(v(0, bed_h + 0.15, z + 1.2), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": 0.35, "speed": 0.5})
	part(bed, "box", v(0, 0.3, -1.8), v(tw, 0.12, 3.6), yel)
	for sx: float in [-1.0, 1.0]:
		part(bed, "box", v(sx * tw * 0.5, 0.75, -1.8), v(0.1, 0.9, 3.6), yel)
	for i in 4:
		part(bed, "sphere", v(rng.randf_range(-tw * 0.3, tw * 0.3), 0.7, -1.0 - i * 0.6), v(0.6, 0.5, 0), skin_mat("rock"), Vector3.ZERO, false)
	gap("Under the Dumper", 550, v(0, bed_h * 0.5, z - 0.5), v(tw * 0.5, bed_h * 0.6, 3.0))


func _o_rock_arches(z: float) -> void:
	for i in 2:
		var az := z + (i - 0.5) * 4.0
		var aw := rng.randf_range(1.4, minf(2.4, W * 0.5))
		var ah := rng.randf_range(1.4, minf(H - 0.8, 3.0))
		var ax := free_x(aw * 0.5 + 0.8)
		var rock := skin_mat("rock")
		for sx: float in [-1.0, 1.0]:
			var y := 0.0
			while y < ah:
				var d := rng.randf_range(0.8, 1.1)
				part(L, "sphere", v(ax + sx * (aw * 0.5 + 0.4) + rng.randf_range(-0.1, 0.1), y + d * 0.4, az), v(d, d * 0.85, 0), rock)
				y += d * 0.7
		for k in 4:
			var t := (k + 0.5) / 4.0
			part(L, "sphere", v(ax - aw * 0.5 - 0.2 + t * (aw + 0.4), ah + 0.35 + sin(t * PI) * 0.25, az), v(0.95, 0.8, 0), rock)
		gap("Rock Arch", 400, v(ax, ah * 0.5, az), v(aw * 0.8, ah * 0.8, 0.8))


func _o_excavator(z: float) -> void:
	var side := float(pick([-1.0, 1.0]))
	var ex := side * (W * 0.5 - 1.0)
	var yel := mat(Color(0.95, 0.65, 0.1), 0.45)
	# rupsbanden + cabine
	for k: float in [-0.6, 0.6]:
		part(L, "box", v(ex, 0.3, z + k), v(1.8, 0.6, 0.45), mat(Color(0.12, 0.12, 0.12), 0.9))
	part(L, "box", v(ex, 1.0, z), v(1.4, 0.8, 1.3), yel)
	part(L, "box", v(ex + side * 0.2, 1.55, z), v(0.8, 0.5, 1.0), glass(Color(0.3, 0.4, 0.5), 0.6))
	# arm die heen en weer zwaait over de baan, met een bak
	var arm := grp(v(ex, 1.4, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.UP, "amount": 0.6, "speed": 0.7})
	var reach := W * 0.65
	part(arm, "box", v(-side * reach * 0.5, 0.5, 0), v(reach, 0.25, 0.3), yel, v(0, 0, side * 18))
	part(arm, "box", v(-side * reach, -0.1, 0), v(0.25, 1.2, 0.3), yel)
	part(arm, "box", v(-side * reach, -0.85, 0), v(0.7, 0.5, 0.7), mat(Color(0.25, 0.25, 0.27), 0.5))
	for k in 4:
		part(arm, "cone", v(-side * reach + (k - 1.5) * 0.15, -1.15, 0.2), v(0.08, 0.18, 0), chrome(), v(180, 0, 0), false)
	gap("Dig Deep", 450, v(0, H * 0.6, z), v(W * 0.6, H * 0.4, 1.2))


# ================================================================== SKATEPARK
# Echte skatepark-elementen op realistische maat (het level heeft schaal 2.2: 1 whoop-meter is
# 2.2 m, een skater is ±0.85 = 1.9 m). Overal rijden skaters die tricks doen.

const CONCRETE := Color(0.66, 0.65, 0.6)
const SHIRTS := [Color(0.9, 0.2, 0.2), Color(0.15, 0.45, 0.9), Color(1.0, 0.8, 0.15), Color(0.95, 0.95, 0.92),
	Color(0.1, 0.1, 0.12), Color(0.3, 0.75, 0.35), Color(1.0, 0.45, 0.65)]
const PANTS := [Color(0.18, 0.25, 0.42), Color(0.08, 0.08, 0.1), Color(0.6, 0.52, 0.38), Color(0.3, 0.32, 0.3)]
const SKINS := [Color(0.95, 0.78, 0.65), Color(0.78, 0.56, 0.4), Color(0.5, 0.33, 0.22), Color(0.88, 0.68, 0.5)]


func _conc() -> StandardMaterial3D:
	return mat(CONCRETE, 0.9)


## Een node die (alleen visueel) beweegt binnen een andere groep.
func _anim(parent: Node3D, pos: Vector3, anim: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.set_script(MOVER)
	for k in anim:
		var val: Variant = anim[k]
		if k == "amount" and anim.get("mode", "") in ["bob", "slam"]:
			val = float(val) * s
		n.set(k, val)
	n.position = pos * s
	parent.add_child(n)
	return n


## Botsdoos aan een bewegende groep (zodat je een skater kan raken).
func _hitbox(g: Node3D, pos: Vector3, size: Vector3) -> void:
	if not g is CollisionObject3D:
		return
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size * s
	cs.shape = b
	cs.position = pos * s
	g.add_child(cs)


## Low-poly skater op een board. Het board ligt langs lokale x; de skater staat dwars (kijkt +z).
## flip: het board draait rond (kickflip). hop > 0: hij springt op en neer (ollies).
func _skater(parent: Node3D, pos: Vector3, rot := Vector3.ZERO, flip := false, hop := 0.0) -> Node3D:
	var k := 0.75
	var root := Node3D.new()
	root.position = pos * s
	root.rotation_degrees = rot
	parent.add_child(root)
	var body: Node3D = root
	if hop > 0.0:
		body = _anim(root, v(0, hop * 0.5, 0), {"mode": "bob", "axis": Vector3.UP, "amount": hop * 0.5, "speed": 4.0, "phase": rng.randf() * 6.0})
	var shirt := mat(pick(SHIRTS), 0.8)
	var pants := mat(pick(PANTS), 0.9)
	var skin_m := mat(pick(SKINS), 0.7)
	var board: Node3D = body
	if flip:
		board = _anim(body, v(0, 0.1 * k, 0), {"mode": "spin", "axis": Vector3.RIGHT, "speed": 4.0})
	var by := 0.0 if flip else 0.1 * k
	part(board, "box", v(0, by, 0), v(0.8, 0.035, 0.21) * k, mat(Color(0.12, 0.1, 0.1), 0.6), Vector3.ZERO, false)
	part(board, "box", v(0, by - 0.02 * k, 0), v(0.78, 0.01, 0.2) * k, mat(pick(SHIRTS), 0.5), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(board, "box", v(sx * 0.44 * k, by + 0.03 * k, 0), v(0.12, 0.03, 0.2) * k, mat(Color(0.12, 0.1, 0.1), 0.6), v(0, 0, sx * 20), false)
		part(board, "box", v(sx * 0.27 * k, by - 0.04 * k, 0), v(0.06, 0.04, 0.18) * k, chrome(), Vector3.ZERO, false)
		for sz: float in [-1.0, 1.0]:
			part(board, "cyl", v(sx * 0.27 * k, by - 0.07 * k, sz * 0.09 * k), v(0.07, 0.05, 0) * k, mat(Color(0.95, 0.9, 0.75), 0.4), v(90, 0, 0), false)
	var b := body
	for sx: float in [-1.0, 1.0]:
		part(b, "box", v(sx * 0.2, 0.15, 0) * k, v(0.12, 0.07, 0.2) * k, mat(Color(0.95, 0.95, 0.95), 0.6), Vector3.ZERO, false)
		part(b, "box", v(sx * 0.17, 0.42, 0) * k, v(0.13, 0.5, 0.14) * k, pants, v(0, 0, sx * 10), false)
		part(b, "box", v(sx * 0.33, 0.92, 0) * k, v(0.36, 0.09, 0.1) * k, shirt, v(0, 0, -sx * 22), false)
		part(b, "sphere", v(sx * 0.51, 0.84, 0) * k, v(0.09, 0.09, 0) * k, skin_m, Vector3.ZERO, false)
	part(b, "box", v(0, 0.86, 0) * k, v(0.36, 0.42, 0.22) * k, shirt, v(0, 0, 6), false)
	part(b, "sphere", v(0.02, 1.18, 0) * k, v(0.24, 0.26, 0) * k, skin_m, Vector3.ZERO, false)
	var hat := mat(pick(SHIRTS), 0.8)
	if rng.randf() < 0.5:
		part(b, "hemi", v(0.02, 1.24, 0) * k, v(0.27, 0.27, 0) * k, hat, Vector3.ZERO, false)
		part(b, "box", v(0.02, 1.24, 0.15) * k, v(0.2, 0.02, 0.14) * k, hat, Vector3.ZERO, false)
	else:
		part(b, "sphere", v(0.02, 1.27, 0) * k, v(0.26, 0.2, 0) * k, hat, Vector3.ZERO, false)
	return root


## Quarter pipe tegen de kant `side` (±1): gebogen betonnen schaal van de vloer tot verticaal,
## met een deck erboven en een stalen coping op de rand. Geeft het middelpunt van de boog terug.
func _qp(side: float, z: float, length: float, R: float) -> Vector3:
	var lip := side * (W * 0.5 - 0.55)
	var c := v(lip - side * R, R, z)
	var n := 9
	for k in n:
		var a := (k + 0.5) * (PI * 0.5) / n
		var seg := 2.0 * R * sin(PI * 0.25 / n) + 0.03
		var p := c + v(side * (R - 0.05) * sin(a), -(R - 0.05) * cos(a), 0)
		part(L, "box", p, v(seg, 0.1, length), _conc(), v(0, 0, rad_to_deg(side * a)))
	part(L, "box", v(lip + side * 0.27, R * 0.5, z), v(0.55, R, length), _conc())
	part(L, "cyl", v(lip, R + 0.02, z), v(0.09, length, 0), chrome(), v(90, 0, 0))
	return c


## Rijdende skater op een boog rond `center` (straal R), hangend als een slinger.
func _ramp_rider(center: Vector3, R: float, base_deg: float, amount: float, speed: float, flip := false) -> void:
	var g := grp(center, v(0, 0, base_deg), {"mode": "swing", "axis": Vector3.BACK, "amount": amount, "speed": speed, "phase": rng.randf() * 6.0})
	_skater(g, v(0, -R + 0.08, 0), Vector3.ZERO, flip)
	_hitbox(g, v(0, -R + 0.5, 0), v(0.6, 0.8, 0.4))


func _o_sk_quarter_pipes(z: float) -> void:
	var R := minf(1.6, H * 0.3)
	for side: float in [-1.0, 1.0]:
		var c := _qp(side, z, 6.0, R)
		_ramp_rider(c + v(0, 0, (side) * 1.5), R, side * 45.0, 0.75, 1.6, side > 0)
		gap("Carve", 350, v(side * (W * 0.5 - 0.55 - R * 0.35), R * 0.35, z), v(R * 0.45, R * 0.45, 5.0))
	gap("Transfer", 450, v(0, R + 0.8, z), v(W * 0.5, 0.8, 3.0))


func _o_sk_halfpipe(z: float) -> void:
	var Ru := minf(W * 0.5 - 0.7, H * 0.5)
	var c := v(0, Ru, z)
	var n := 18
	var amax := deg_to_rad(80.0)
	for k in n:
		var a := -amax + (k + 0.5) * 2.0 * amax / n
		var seg := 2.0 * Ru * sin(amax / n) + 0.03
		part(L, "box", c + v((Ru - 0.05) * sin(a), -(Ru - 0.05) * cos(a), 0), v(seg, 0.1, 7.0), _conc(), v(0, 0, rad_to_deg(a)))
	var top := Ru * (1.0 - cos(amax))
	for side: float in [-1.0, 1.0]:
		var lx := side * Ru * sin(amax)
		part(L, "cyl", v(lx, top + 0.03, z), v(0.09, 7.0, 0), chrome(), v(90, 0, 0))
		var dw := W * 0.5 - absf(lx)
		if dw > 0.05:
			part(L, "box", v(side * (absf(lx) + dw * 0.5), top * 0.5, z), v(dw, top, 7.0), _conc())
		gap("Lip Trick", 450, v(side * (absf(lx) - 0.3), top + 0.4, z), v(0.6, 0.6, 6.0))
	_ramp_rider(c + v(0, 0, 1.5), Ru, 0.0, 1.2, 1.3, true)
	_ramp_rider(c + v(0, 0, -1.8), Ru, 0.0, 1.0, 1.1)
	gap("Vert", 500, v(0, 0.6, z), v(Ru * 0.8, 0.8, 6.5))


func _o_sk_stair_set(z: float) -> void:
	var ph := minf(1.1, H * 0.22)
	var bw := W - 1.2
	var n := 6
	var run := 3.2
	var d := run / n
	part(L, "box", v(0, ph * 0.5, z + run * 0.5 + 1.3), v(bw, ph, 2.6), _conc())
	for k in n:
		var hk := ph * float(n - k) / float(n + 1)
		part(L, "box", v(0, hk * 0.5, z + run * 0.5 - (k + 0.5) * d), v(bw, hk, d + 0.01), _conc())
		part(L, "box", v(0, hk + 0.005, z + run * 0.5 - k * d - 0.04), v(bw, 0.01, 0.08), mat(Color(0.95, 0.8, 0.2), 0.6), Vector3.ZERO, false)
	# Leuning in het midden, van boven naar beneden
	var hr := 0.55
	var y0 := ph + hr
	var y1 := ph / float(n + 1) + hr
	var dy := y0 - y1
	var rl := sqrt(run * run + dy * dy)
	var th := atan2(run, dy)
	part(L, "cyl", v(0, (y0 + y1) * 0.5, z), v(0.08, rl + 0.3, 0), chrome(), v(rad_to_deg(th), 0, 0))
	for t: float in [0.0, 0.5, 1.0]:
		var pz := z + run * 0.5 - t * run
		var py := y0 - t * dy
		var base := ph * (1.0 - t) + ph / float(n + 1) * t
		part(L, "cyl", v(0, (py + base) * 0.5, pz), v(0.07, py - base, 0), chrome())
	# Skater die de leuning af boardslidet
	var dir := Vector3(0, dy, run).normalized()
	var g := grp(v(0, (y0 + y1) * 0.5 + 0.05, z), Vector3.ZERO, {"mode": "bob", "axis": dir, "amount": rl * 0.4, "speed": 1.2})
	_skater(g, v(0, -0.05, 0), Vector3.ZERO)
	_hitbox(g, v(0, 0.5, 0), v(0.6, 0.8, 0.4))
	# Hubba (schuine richel) aan de kant
	part(L, "box", v(bw * 0.38, (ph + ph / float(n + 1)) * 0.5 + 0.1, z), v(0.5, 0.25, rl), _conc(), v(-rad_to_deg(atan2(dy - hr * 0.0, run)) + 0.0, 0, 0))
	gap("Handrail", 500, v(0, (y0 + y1) * 0.5 + 0.55, z), v(0.8, 0.5, 2.5))
	gap("Stair Set", 300, v(-bw * 0.3, ph + 0.5, z), v(bw * 0.3, 0.6, run))


func _o_sk_full_pipe(z: float) -> void:
	var R := minf(minf(H * 0.4, W * 0.5 - 0.7), 2.2)
	var c := v(0, R + 0.1, z)
	var n := 20
	var length := 7.0
	for k in n:
		var a := TAU * (k + 0.5) / n
		var seg := 2.0 * R * sin(PI / n) + 0.04
		var m: Material = skin_mat("graffiti") if k % 7 == 3 else _conc()
		part(L, "box", c + v(sin(a) * (R + 0.06), -cos(a) * (R + 0.06), 0), v(seg, 0.12, length), m, v(0, 0, rad_to_deg(a)))
	for e: float in [-1.0, 1.0]:
		part(L, "torus", c + v(0, 0, e * length * 0.5), v(R * 2.0 + 0.5, 0, 0.3), _conc(), v(90, 0, 0))
	for sx: float in [-1.0, 1.0]:
		part(L, "box", v(sx * R * 0.7, 0.3, z), v(0.4, 0.6, length * 0.8), _conc())
	# Skater die rondjes in de pijp rijdt
	var g := grp(c, Vector3.ZERO, {"mode": "spin", "axis": Vector3.BACK, "speed": 1.5})
	_skater(g, v(0, -R + 0.08, 0), Vector3.ZERO)
	_hitbox(g, v(0, -R + 0.5, 0), v(0.6, 0.8, 0.4))
	gap("Full Pipe", 650, c, v(R * 1.1, R * 1.1, length))


func _o_sk_funbox(z: float) -> void:
	var hb := 0.55
	var bw := W * 0.5
	var x0 := float(pick([-1.0, 1.0])) * W * 0.12
	part(L, "box", v(x0, hb * 0.5, z), v(bw, hb, 2.2), _conc())
	var kl := 1.5
	var al := atan2(hb, kl)
	var sl := sqrt(kl * kl + hb * hb)
	for e: float in [-1.0, 1.0]:
		part(L, "box", v(x0, hb * 0.5 - 0.03, z + e * (1.1 + kl * 0.5)), v(bw, 0.08, sl), _conc(), v(rad_to_deg(al) * e, 0, 0))
		part(L, "box", v(x0, hb * 0.25, z + e * (1.1 + kl * 0.65)), v(bw - 0.05, hb * 0.5, kl * 0.7), _conc())
	# Vlakke rail op de funbox en een richel met coping aan de kant
	part(L, "box", v(x0, hb + 0.35, z), v(0.06, 0.06, 2.8), chrome())
	for e: float in [-1.0, 1.0]:
		part(L, "box", v(x0, hb + 0.17, z + e * 1.2), v(0.06, 0.35, 0.06), chrome())
	var lx := -x0 + signf(-x0 if x0 != 0.0 else 1.0) * W * 0.12
	part(L, "box", v(lx, 0.22, z), v(0.5, 0.45, 3.5), _conc())
	part(L, "box", v(lx + 0.24, 0.46, z), v(0.04, 0.04, 3.5), chrome(), Vector3.ZERO, false)
	# Skater die eroverheen olliet
	var g := grp(v(x0, hb + 0.05, z), Vector3.ZERO, {"mode": "bob", "axis": Vector3.BACK, "amount": 2.6, "speed": 0.9})
	_skater(g, Vector3.ZERO, v(0, 90, 0), true, 0.4)
	_hitbox(g, v(0, 0.5, 0), v(0.4, 0.8, 0.6))
	gap("Funbox Air", 400, v(x0, hb + 1.2, z), v(bw * 0.7, 0.6, 3.0))


func _o_sk_bowl(z: float) -> void:
	var D := minf(W - 1.2, 5.0)
	var rim := D * 0.5
	var hb := minf(1.5, minf(H * 0.3, rim * 0.6))
	var ri := rim - hb
	var n := 18
	for i in n:
		var phi := TAU * i / n
		var sec := Node3D.new()
		sec.position = v(0, 0, z) * s
		sec.rotation.y = -phi
		L.add_child(sec)
		for k in 4:
			var a := (k + 0.5) * (PI * 0.5) / 4.0
			var r := ri + (hb - 0.05) * sin(a)
			var y := hb - (hb - 0.05) * cos(a)
			var tl := 2.0 * r * sin(PI / n) + 0.06
			var arc := 2.0 * hb * sin(PI * 0.25 / 4.0) + 0.03
			part(sec, "box", v(r, y, 0), v(arc, 0.1, tl), _conc(), v(0, 0, rad_to_deg(a)))
		part(sec, "box", v(rim + 0.35, hb * 0.5, 0), v(0.7, hb, 2.0 * (rim + 0.7) * sin(PI / n) + 0.06), _conc())
	part(L, "torus", v(0, hb + 0.02, z), v(D + 0.08, 0, 0.09), chrome(), Vector3.ZERO, false)
	part(L, "torus", v(0, hb - 0.12, z), v(D - 0.02, 0, 0.1), mat(Color(0.15, 0.45, 0.85), 0.3), Vector3.ZERO, false)
	part(L, "cyl", v(0, 0.01, z), v(ri * 2.0, 0.02, 0), mat(Color(0.55, 0.62, 0.68), 0.6), Vector3.ZERO, false)
	# Skater die rond de bowl carvet
	var g := grp(v(0, 0, z), Vector3.ZERO, {"mode": "spin", "axis": Vector3.UP, "speed": 1.4})
	_skater(g, v(ri + hb * 0.35, hb * 0.18, 0), v(0, 90, 35))
	_hitbox(g, v(ri + hb * 0.35, hb * 0.18 + 0.4, 0), v(0.5, 0.8, 0.5))
	gap("Deep End", 550, v(0, 0.5, z), v(ri * 1.2, 0.7, ri * 1.2))
	gap("Over the Bowl", 300, v(0, hb + 0.8, z), v(D * 0.6, 0.6, D * 0.6))


func _o_sk_rail_garden(z: float) -> void:
	# Ronde rail op paaltjes
	var rx := -W * 0.25
	part(L, "cyl", v(rx, 0.55, z + 1.8), v(0.08, 3.2, 0), chrome(), v(90, 0, 0))
	for t: float in [-1.4, 0.0, 1.4]:
		part(L, "cyl", v(rx, 0.27, z + 1.8 + t), v(0.06, 0.55, 0), chrome())
	gap("50-50", 350, v(rx, 0.95, z + 1.8), v(0.5, 0.4, 3.0))
	var g := grp(v(rx, 0.59, z + 1.8), Vector3.ZERO, {"mode": "bob", "axis": Vector3.BACK, "amount": 1.2, "speed": 1.4})
	_skater(g, Vector3.ZERO, v(0, 90, 0))
	_hitbox(g, v(0, 0.5, 0), v(0.4, 0.8, 0.6))
	# Platte flatbar
	var fx := W * 0.2
	part(L, "box", v(fx, 0.35, z - 1.6), v(0.05, 0.06, 3.0), mat(Color(0.2, 0.2, 0.22), 0.4))
	for t: float in [-1.2, 1.2]:
		part(L, "box", v(fx, 0.17, z - 1.6 + t), v(0.12, 0.35, 0.05), mat(Color(0.2, 0.2, 0.22), 0.4))
	gap("Flatbar", 350, v(fx, 0.7, z - 1.6), v(0.5, 0.4, 2.8))
	# Kinked rail: vlak, dan naar beneden
	var kx := W * 0.05
	part(L, "cyl", v(kx, 0.95, z + 3.2), v(0.08, 1.2, 0), chrome(), v(90, 0, 0))
	var kd := Vector2(2.2, 0.55)
	part(L, "cyl", v(kx, 0.95 - kd.y * 0.5, z + 2.6 - kd.x * 0.5), v(0.08, kd.length(), 0), chrome(), v(rad_to_deg(atan2(kd.x, kd.y)), 0, 0))
	for t: Vector2 in [Vector2(3.7, 0.95), Vector2(2.6, 0.95), Vector2(0.4, 0.4)]:
		part(L, "cyl", v(kx, t.y * 0.5, z + t.x), v(0.06, t.y, 0), chrome())
	gap("Kinked", 450, v(kx, 1.3, z + 2.4), v(0.5, 0.4, 2.5))
	# Richel met hoekijzer en een picknicktafel
	part(L, "box", v(-W * 0.3, 0.22, z - 2.5), v(0.6, 0.45, 2.6), _conc())
	part(L, "box", v(-W * 0.3 + 0.29, 0.45, z - 2.5), v(0.04, 0.04, 2.6), chrome(), Vector3.ZERO, false)
	var wood := _wood()
	part(L, "box", v(W * 0.32, 0.7, z + 0.5), v(0.8, 0.06, 1.8), wood)
	for e: float in [-1.0, 1.0]:
		part(L, "box", v(W * 0.32 + e * 0.6, 0.4, z + 0.5), v(0.3, 0.05, 1.8), wood)
		part(L, "box", v(W * 0.32, 0.35, z + 0.5 + e * 0.75), v(0.06, 0.7, 0.06), wood, Vector3.ZERO, false)


func _o_sk_kicker_gap(z: float) -> void:
	var x0 := float(pick([-1.0, 1.0])) * W * 0.2
	var rl := 1.6
	var al := deg_to_rad(25.0)
	var lip := rl * sin(al)
	for e: float in [-1.0, 1.0]:
		# e=+1: afzetramp (stijgt naar -z), e=-1: landing (stijgt naar +z)
		part(L, "box", v(x0, lip * 0.5, z + e * 3.0), v(1.6, 0.08, rl), mat(Color(0.55, 0.42, 0.28), 0.7), v(rad_to_deg(al) * e, 0, 0))
		part(L, "box", v(x0, lip * 0.25, z + e * (3.0 + rl * 0.15)), v(1.55, lip * 0.5, rl * 0.6), mat(Color(0.35, 0.27, 0.2), 0.8))
	# Skater die over het gat vliegt met een kickflip (omgekeerde slinger: hoogste punt in het midden)
	var Lp := 6.0
	var peak := 1.7
	var g := grp(v(x0, peak - Lp, z), Vector3.ZERO, {"mode": "swing", "axis": Vector3.RIGHT, "amount": asin(3.0 / Lp), "speed": 1.1})
	_skater(g, v(0, Lp, 0), v(0, 90, 0), true)
	_hitbox(g, v(0, Lp + 0.45, 0), v(0.4, 0.8, 0.6))
	gap("Under the Kickflip", 550, v(x0, 0.55, z), v(1.0, 0.7, 3.0))
	# Pionnen in het gat en aan de andere kant
	for i in 4:
		part(L, "cone", v(-x0 + rng.randf_range(-0.8, 0.8), 0.25, z + rng.randf_range(-3.0, 3.0)), v(0.3, 0.5, 0), mat(Color(1.0, 0.42, 0.1), 0.5))


func _o_sk_skaters(z: float) -> void:
	for i in 3:
		var g := grp(v(0, 0, z + (i - 1) * 2.4), Vector3.ZERO,
			{"mode": "bob", "axis": Vector3.RIGHT, "amount": W * 0.38, "speed": rng.randf_range(0.7, 1.1), "phase": i * 2.0})
		_skater(g, Vector3.ZERO, v(0, 180 if i % 2 == 0 else 0, 0), i != 1, 0.45 if i != 1 else 0.0)
		_hitbox(g, v(0, 0.6, 0), v(0.6, 1.0, 0.4))
	# Manual pad in het midden
	part(L, "box", v(0, 0.15, z), v(W * 0.35, 0.3, 1.2), _conc())
	part(L, "box", v(0, 0.31, z + 0.6), v(W * 0.35, 0.03, 0.03), chrome(), Vector3.ZERO, false)
	gap("Session", 400, v(0, 1.4, z), v(W * 0.8, 0.6, 5.5))


# ---------------------------------------------------------------- skatepark: drone-obstakels
# Dingen om doorheen en omheen te vliegen (niet alleen skate-elementen op de grond).

## Lichttruss over de baan: een stalen boog met schijnwerpers, en daaronder twee openingen.
func _o_sk_light_truss(z: float) -> void:
	var th := minf(H - 0.4, 2.6)
	var steel := mat(Color(0.25, 0.26, 0.28), 0.4)
	for sx: float in [-1.0, 1.0]:
		part(L, "box", v(sx * (W * 0.5 - 0.25), th * 0.5, z), v(0.25, th, 0.25), steel)
	part(L, "box", v(0, th, z), v(W - 0.3, 0.25, 0.3), steel)
	# Middelste staander met een dwarsbalk: links boven, rechts onder door (of andersom)
	part(L, "box", v(0, th * 0.5, z), v(0.2, th, 0.2), steel)
	var lo := rng.randf() < 0.5
	for sx: float in [-1.0, 1.0]:
		var y := th * (0.38 if (sx < 0.0) == lo else 0.62)
		part(L, "box", v(sx * W * 0.25, y, z), v(W * 0.5 - 0.4, 0.14, 0.2), steel)
		var gy := y * 0.5 if (sx < 0.0) == lo else (y + th) * 0.5
		var gh := y - 0.1 if (sx < 0.0) == lo else th - y - 0.2
		gap("Under the Lights" if (sx < 0.0) == lo else "Over the Bar", 380, v(sx * W * 0.25, gy, z), v(W * 0.35, gh * 0.8, 0.5))
	for k in 4:
		var x := -W * 0.38 + k * W * 0.25
		part(L, "box", v(x, th - 0.22, z + 0.12), v(0.22, 0.18, 0.12), mat(Color(0.12, 0.12, 0.12), 0.5), Vector3.ZERO, false)
		part(L, "box", v(x, th - 0.22, z + 0.19), v(0.16, 0.12, 0.02), neon(Color(1.0, 0.92, 0.7), 3.0), Vector3.ZERO, false)
	light(v(0, th - 0.4, z + 0.6), Color(1.0, 0.9, 0.7), 2.5, 5.0)


## Sponsorbanner over de hele baan, met twee of drie uitgesneden gaten.
func _o_sk_banner_wall(z: float) -> void:
	var bh := minf(H - 0.2, 3.0)
	var cols := [Color(0.95, 0.25, 0.3), Color(0.15, 0.5, 0.95), Color(1.0, 0.8, 0.15)]
	var c: Color = pick(cols)
	var n := rng.randi_range(2, 3)
	var hw := rng.randf_range(0.9, 1.25)
	var holes: Array[Vector2] = []
	for i in n:
		var x := -W * 0.5 + W * (i + 0.5) / n + rng.randf_range(-0.3, 0.3)
		holes.append(Vector2(x, rng.randf_range(hw * 0.5 + 0.3, bh - hw * 0.5 - 0.2)))
	# Banner in stroken opbouwen rond de gaten (kolommen tussen en naast de gaten, en boven/onder elk gat)
	var edges: Array[float] = [-W * 0.5]
	for h: Vector2 in holes:
		edges.append(h.x - hw * 0.5)
		edges.append(h.x + hw * 0.5)
	edges.append(W * 0.5)
	var m: Material = skin_mat("graffiti") if rng.randf() < 0.5 else mat(c, 0.6)
	for i in range(0, edges.size(), 2):
		var w0: float = edges[i + 1] - edges[i]
		if w0 > 0.02:
			part(L, "box", v((edges[i] + edges[i + 1]) * 0.5, bh * 0.5, z), v(w0, bh, 0.06), m)
	for h: Vector2 in holes:
		var below := h.y - hw * 0.5
		var above := bh - (h.y + hw * 0.5)
		part(L, "box", v(h.x, below * 0.5, z), v(hw, below, 0.06), m)
		if above > 0.02:
			part(L, "box", v(h.x, bh - above * 0.5, z), v(hw, above, 0.06), m)
		part(L, "torus", v(h.x, h.y, z), v(hw * 1.05, 0, 0.06), neon(Color(1, 1, 1), 2.0), v(90, 0, 0), false)
		gap("Banner Punch", 420, v(h.x, h.y, z), v(hw * 0.7, hw * 0.7, 0.4))


## Twee gestapelde zeecontainers met open deuren: door de onderste heen, of door de kier ertussen.
func _o_sk_containers(z: float) -> void:
	var ch := minf(1.15, (H - 0.6) * 0.45)
	var cw := minf(1.2, W * 0.3)
	var x0 := float(pick([-1.0, 1.0])) * (W * 0.5 - cw * 0.5 - 0.3)
	var lenz := 3.0
	var cols := [Color(0.75, 0.2, 0.15), Color(0.15, 0.4, 0.7), Color(0.2, 0.55, 0.3), Color(0.85, 0.55, 0.1)]
	var kier := 0.75
	for lvl in 2:
		var y0 := lvl * (ch + kier)
		var m := mat(cols[rng.randi() % cols.size()], 0.6)
		# Bodem, dak en zijwanden: een open buis die je door kunt vliegen
		part(L, "box", v(x0, y0 + 0.04, z), v(cw, 0.08, lenz), m)
		part(L, "box", v(x0, y0 + ch - 0.04, z), v(cw, 0.08, lenz), m)
		for sx: float in [-1.0, 1.0]:
			part(L, "box", v(x0 + sx * (cw * 0.5 - 0.04), y0 + ch * 0.5, z), v(0.08, ch, lenz), m)
		gap("Container Run" if lvl == 0 else "Top Box", 450, v(x0, y0 + ch * 0.5, z), v(cw * 0.6, ch * 0.6, lenz))
	# Steunen onder de bovenste container
	for e: float in [-1.0, 1.0]:
		part(L, "box", v(x0, ch + kier * 0.5, z + e * (lenz * 0.5 - 0.15)), v(cw, kier, 0.2), mat(Color(0.3, 0.3, 0.32), 0.5))
	gap("Mail Slot", 520, v(x0, ch + kier * 0.5, z), v(cw * 0.7, kier * 0.5, lenz * 0.4))
	# Graffiti op de buitenkant
	part(L, "box", v(x0 - signf(x0) * (cw * 0.5 + 0.01), ch * 0.5, z), v(0.02, ch * 0.8, lenz * 0.8), skin_mat("graffiti"), Vector3.ZERO, false)


## Hoge reclameborden om en om links en rechts: slalommen, met een gat in het laatste bord.
func _o_sk_billboards(z: float) -> void:
	var bh := minf(H - 0.3, 2.8)
	var bw := W * 0.62
	var side := float(pick([-1.0, 1.0]))
	for i in 3:
		var zz := z + 3.0 - i * 3.0
		var x := side * (W * 0.5 - bw * 0.5)
		var m: Material = skin_mat("graffiti") if i % 2 == 0 else mat([Color(0.1, 0.1, 0.12), Color(0.95, 0.95, 0.9)][i % 2], 0.5)
		if i == 2:
			# Laatste bord met een rond gat: erdoor of erlangs
			var hr := 0.55
			var hy := bh * 0.55
			part(L, "box", v(x, (hy - hr) * 0.5, zz), v(bw, hy - hr, 0.08), m)
			part(L, "box", v(x, (hy + hr + bh) * 0.5, zz), v(bw, bh - hy - hr, 0.08), m)
			for sx: float in [-1.0, 1.0]:
				part(L, "box", v(x + sx * (bw * 0.25 + hr * 0.5), hy, zz), v(bw * 0.5 - hr, hr * 2.0, 0.08), m)
			part(L, "torus", v(x, hy, zz), v(hr * 2.0, 0, 0.08), neon(Color(1.0, 0.4, 0.8), 2.0), v(90, 0, 0), false)
			gap("Billboard Hole", 480, v(x, hy, zz), v(hr * 0.7, hr * 0.7, 0.4))
		else:
			part(L, "box", v(x, bh * 0.5, zz), v(bw, bh, 0.08), m)
			gap("Billboard Slalom", 300, v(-side * (W * 0.5 - (W - bw) * 0.5), bh * 0.5, zz), v((W - bw) * 0.4, bh * 0.4, 0.5))
		side = -side
