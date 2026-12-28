class_name Level
extends Node3D
## Bouwt een lineair level procedureel op uit een level-definitie (zie LevelDefs).
##
## Het level is een lange route richting -Z, opgedeeld in segmenten.
## Elk segment heeft een eigen breedte/hoogte (smalle gangen, brede hallen),
## een checkpoint aan het begin, een hoofdobstakel en vaak een extra race-gate.
## Sfeer: late-night drive – donker, neonlampen in blauw/oranje/geel.

signal finished
signal checkpoint_reached(index: int)
signal gap_cleared(gap_name: String, points: int)
## Een gate-plek langs de baan is gehaald (zie _gap).
signal gate_slot_cleared(slot: int)
## Alle gate-plekken van deze baan (slot -> true).
var gate_slots: Dictionary = {}
## Raam van een ladder doorvlogen (zie ObjectTricks).
signal ladder_window(ladder_id: int, index: int, total: int)

## Welke trick een bord vóór dit obstakel vraagt.
const SIGN_TRICKS := {
	"window": ["Juicy Flick"], "bar": ["Power Loop"], "pillars": ["Trippy Spin", "360 Yaw"],
	"table": ["Dive", "Matty Flip"], "tunnel": ["Barrel Roll", "Roll"], "spinner": ["Juicy Flick"],
	"race_gate": ["Front Flip", "Back Flip"], "slalom": ["Barrel Roll", "Corkscrew"],
	"split_s": ["Split-S"], "pole": ["Trippy Spin", "360 Yaw"],
}
const SICK_SIGN_TRICKS := ["Power Loop", "Matty Flip", "Rubik's Cube", "Corkscrew", "Juicy Flick", "Back Flip"]
const SIGN_ICONS := {
	"Power Loop": "↻", "Matty Flip": "⤵", "Rubik's Cube": "◈", "Corkscrew": "⟲", "Juicy Flick": "⇋",
	"Back Flip": "↺", "Front Flip": "↻", "Trippy Spin": "✺", "360 Yaw": "⟳", "Dive": "⇓",
	"Barrel Roll": "⇄", "Roll": "⇄", "Split-S": "⤸", "Reverse Split-S": "⤴",
}

const SPINNER_SCRIPT := preload("res://scripts/level/spinner.gd")

const BLUE := Color(0.25, 0.55, 1.0)
const ORANGE := Color(1.0, 0.45, 0.12)
const YELLOW := Color(1.0, 0.85, 0.2)

const THEMES := {
	"home": {floor_a = Color("2a2232"), floor_b = Color("251e2c"), wall = Color("2c2838"),
		obstacle = Color("3b3450"), sky_top = Color("04050c"), sky_horizon = Color("1d1530"),
		ambient = Color("2a2f55"), fog = Color("0c0d1e")},
	"garage": {floor_a = Color("1d1f25"), floor_b = Color("191a1f"), wall = Color("2a2c33"),
		obstacle = Color("3a2f33"), sky_top = Color("03040a"), sky_horizon = Color("181a2c"),
		ambient = Color("262c48"), fog = Color("0a0c18")},
	"gym": {floor_a = Color("2e2320"), floor_b = Color("281e1b"), wall = Color("262a36"),
		obstacle = Color("1f3a36"), sky_top = Color("04060d"), sky_horizon = Color("1a1a30"),
		ambient = Color("2a3050"), fog = Color("0b0d1c")},
	"concrete": {floor_a = Color("1c1d21"), floor_b = Color("18191c"), wall = Color("27282d"),
		obstacle = Color("33302a"), sky_top = Color("02030a"), sky_horizon = Color("1c1830"),
		ambient = Color("242a45"), fog = Color("0a0b18")},
	"park": {floor_a = Color("1a2422"), floor_b = Color("16201e"), wall = Color("262a30"),
		obstacle = Color("3a2a3c"), sky_top = Color("02040c"), sky_horizon = Color("1a1c38"),
		ambient = Color("23304c"), fog = Color("0a0e1c")},
	"bando": {floor_a = Color("1e1d22"), floor_b = Color("19181c"), wall = Color("2c2a2e"),
		obstacle = Color("3a2e2a"), sky_top = Color("05040e"), sky_horizon = Color("3a1e2a"),
		ambient = Color("2e2a4a"), fog = Color("1a1020")},
	"jungle": {floor_a = Color("1f3a1a"), floor_b = Color("1a3216"), wall = Color("1f4a22"),
		obstacle = Color("3a2a1e"), sky_top = Color("041208"), sky_horizon = Color("1a4a24"),
		ambient = Color("3a6a2c"), fog = Color("0c2a12"), jungle = true},
	"quarry": {floor_a = Color("2a2220"), floor_b = Color("241d1b"), wall = Color("2e2622"),
		obstacle = Color("2a3346"), sky_top = Color("05040c"), sky_horizon = Color("2a1a28"),
		ambient = Color("30284a"), fog = Color("120c18")},
}

var def: Dictionary
var theme: Dictionary
var s: float = 1.0
var indoor: bool = true
## Basismaten; width/height hieronder zijn die van het segment dat nu gebouwd wordt.
var base_width: float
var base_height: float
var width: float
var height: float
var seg_len: float
var spawn_transform: Transform3D
var checkpoints: Array[Transform3D] = []
var last_checkpoint: int = 0
var finish_z: float
var rng := RandomNumberGenerator.new()
var _mats: Dictionary = {}
var _lamp_index: int = 0
## Gaps die een trip veroorzaken (gevuld door SickObstacles).
var trip_gaps: Dictionary = {}
var sick: SickObstacles
var bando: BandoMap
var jungle: JungleObstacles
## Trick-zones (borden, palen) voor ObjectTricks.
var trick_zones: Array = []
## Race-gates (alleen in race-modus van vrije maps), in volgorde.
var race_gates: Array = []
var _ladder_count: int = 0
var is_jungle: bool = false
## Aankleding per thema (null in de jungle).
var dress: ThemeDress
## Bochten: elk stuk gang wordt "recht" gebouwd en daarna met een draaipunt op de route gezet.
var trng := RandomNumberGenerator.new()
var _plain := false  # bochtstukken: geen inrichting/lampen per plakje
var _path: PackedVector3Array = []
var _path_d: PackedFloat32Array = []
var _path_len: float = 0.0
var _seg_map: Array = []  # [z_entry, z_exit, pivot_xf] van de rechte stukken
var _piece_n: int = 0
var corners: int = 0
const DRESS_FOR_THEME := {"home": "home", "garage": "garage", "gym": "gym", "park": "skatepark",
	"bando": "bando", "quarry": "quarry"}


func build(d: Dictionary) -> void:
	def = d
	theme = THEMES.get(d.get("theme", "home"), THEMES["home"])
	s = d.get("scale", 1.0)
	indoor = d.get("indoor", true)
	rng.seed = int(d.get("seed", 1))
	is_jungle = theme.get("jungle", false)
	if not is_jungle and not d.has("map") and not d.get("arena", false) and not d.get("bando", false):
		var tn: String = d.get("theme", "home")
		var st: String = d.get("dress", DRESS_FOR_THEME.get(tn, "parking" if indoor else "bando"))
		dress = ThemeDress.new(self, st)
		theme = theme.duplicate()
		var fc := dress.floor_colors()
		theme.floor_a = fc[0]
		theme.floor_b = fc[1]
		theme.wall = dress.wall_color()
	base_width = (6.0 if is_jungle else 5.0) * s
	base_height = (4.2 if is_jungle else (3.2 if indoor else 5.0)) * s
	width = base_width
	height = base_height
	seg_len = 10.0 * s
	if d.get("arena", false):
		_build_arena()
		return
	if d.get("bando", false):
		_build_bando()
		return
	if d.has("map"):
		_build_free_map(String(d.map))
		return
	var segments: int = d.get("segments", 10)
	var start_len := 8.0 * s
	finish_z = -(start_len + segments * seg_len)

	# Startgebied + achterwand
	_room(3.0 * s, -start_len, base_width, base_height)
	_box(Vector3(0, base_height * 0.5, 3.1 * s), Vector3(base_width, base_height, 0.2 * s), theme.wall)
	_seal_end(3.1 * s, base_width, base_height)
	_box(Vector3(0, 0.02 * s, -1.0 * s), Vector3(1.2 * s, 0.04 * s, 1.2 * s), theme.obstacle)
	_neon_frame_flat(Vector3(0, 0.045 * s, -1.0 * s), 1.2 * s, ORANGE)
	spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.15 * s, -1.0 * s))
	checkpoints.append(spawn_transform)
	trng.seed = hash("bochten%d" % rng.seed)
	var turn_chance: float = d.get("turns", 0.5)
	var pose := Transform3D(Basis.IDENTITY, Vector3(0, 0, -start_len))
	var yaw_total := 0.0
	_path_add(Vector3(0, 0, 0))
	_path_add(pose.origin)
	_seg_map.append([3.0 * s, -start_len, Transform3D.IDENTITY])

	sick = ThemeObstacles.new(self)
	var all_sick0: bool = d.get("all_sick", false)
	# Races met een thema: obstakels die bij de baan passen (en thema-uiterlijk), behalve Fever Dream
	var theme_pool: Array[String] = []
	if dress != null and not all_sick0:
		sick.skin = dress.style
		theme_pool = ThemeObstacles.pool(dress.style)
	var theme_queue: Array[String] = []
	# Fever Dream: ook alle jungle-obstakels ertussen (elke 7e kamer)
	var jungle_mix: bool = d.get("jungle_mix", false)
	var jungle_mix_i := 0
	var sick_i := 0
	if is_jungle or jungle_mix:
		jungle = JungleObstacles.new(self)
	var sick_queue: Array[String] = SickObstacles.KINDS.duplicate()
	var jungle_queue: Array[String] = []
	var focus: Array = d.get("focus", [])
	_shuffle(sick_queue)
	var all_sick: bool = d.get("all_sick", false)
	var sick_chance: float = d.get("sick_chance", 0.72 if not theme_pool.is_empty() else 0.6)
	var main_kinds := ["window", "window", "bar", "pillars", "table", "tunnel", "spinner",
		"race_gate", "slalom", "slalom", "split_s", "ladder", "pole", "glass"]
	var size_steps := [0.8, 1.0, 1.0, 1.25, 1.5]
	var height_steps := [0.9, 1.0, 1.15, 1.35] if indoor else [1.0, 1.0, 1.3]
	var prev_w := base_width
	var prev_h := base_height
	var z := -start_len
	var last_kind := ""
	var drng := RandomNumberGenerator.new()
	drng.seed = hash("duik%d" % rng.seed)
	for i in segments:
		# Elk segment een eigen formaat (behalve het eerste: rustig beginnen).
		var w: float = base_width * (1.0 if i == 0 else size_steps[rng.randi_range(0, size_steps.size() - 1)])
		var h: float = base_height * (1.0 if i == 0 else height_steps[rng.randi_range(0, height_steps.size() - 1)])
		# Soms een hoge schacht met een raam-ladder (Split-S naar beneden, raam voor raam).
		var ladder_seg: bool = not is_jungle and not all_sick and d.get("ladders", true) and i > 1 and i < segments - 1 and rng.randf() < 0.13
		if ladder_seg:
			h = base_height * rng.randf_range(2.2, 3.0)
			w = maxf(w, base_width)
		# Duik: hoge kamer met een gate onder het plafond en een gate vlak boven de vloer.
		# Eigen random-reeks, zodat de rest van het level hetzelfde blijft.
		var dive_seg: bool = not is_jungle and not all_sick and not ladder_seg and d.get("dives", true) \
			and i > 1 and i < segments - 1 and drng.randf() < 0.16
		if dive_seg:
			h = base_height * 2.6
			w = maxf(w, base_width)
		# Bocht vóór dit segment (niet meteen na de start)
		if i > 0 and trng.randf() < turn_chance:
			var opts: Array = []
			for a: float in [30.0, 45.0, 60.0, 90.0, -30.0, -45.0, -60.0, -90.0]:
				if absf(yaw_total + a) <= 75.0:
					opts.append(a)
			# Liever de andere kant op dan de vorige bocht (slingerend parcours)
			var turn: float = opts[trng.randi_range(0, opts.size() - 1)]
			pose = _corner(pose, prev_w, prev_h, turn)
			yaw_total += turn
		var piece := _piece_begin()
		_room(z, z - seg_len, w, h)
		# Naad met het vorige segment dichtmaken als het formaat verandert (anders kan je
		# naast de smallere gang naar buiten vliegen).
		if not is_equal_approx(w, prev_w) or not is_equal_approx(h, prev_h):
			_transition(z, prev_w, prev_h, w, h)
		width = w
		height = h
		_add_checkpoint(z, i + 1)

		if jungle_mix and i > 0 and i % 7 == 0 and jungle_mix_i < JungleObstacles.JUNGLE_KINDS.size():
			var jm: String = JungleObstacles.JUNGLE_KINDS[jungle_mix_i]
			jungle_mix_i += 1
			jungle.build(jm, z - seg_len * 0.55)
			last_kind = jm
		elif is_jungle:
			# Jungle: alleen jungle-obstakels; het "thema" van het level komt vaker terug.
			if i == 0:
				jungle.build("roots", z - seg_len * 0.55)
			else:
				if jungle_queue.is_empty():
					jungle_queue = JungleObstacles.JUNGLE_KINDS.duplicate()
					_shuffle(jungle_queue)
				var jk: String = jungle_queue.pop_back()
				if not focus.is_empty() and rng.randf() < 0.4:
					jk = focus[rng.randi_range(0, focus.size() - 1)]
				if jk == last_kind:
					jk = jungle_queue.pop_back() if not jungle_queue.is_empty() else "branches"
				if d.get("jungle_order", false):
					jk = JungleObstacles.JUNGLE_KINDS[(i - 1) % JungleObstacles.JUNGLE_KINDS.size()]
				jungle.build(jk, z - seg_len * 0.55)
				last_kind = jk
		elif dive_seg:
			_dive(z)
			last_kind = "dive"
		elif ladder_seg:
			window_ladder(Vector3(rng.randf_range(-0.2, 0.2) * w, 0, z - seg_len * 0.55), w, h, 0)
			last_kind = "window_ladder"
		elif i > 0 and (all_sick or rng.randf() < sick_chance):
			# Gek obstakel uit de bibliotheek (elk obstakel één keer, daarna opnieuw schudden).
			if sick_queue.is_empty():
				sick_queue = SickObstacles.KINDS.duplicate()
				_shuffle(sick_queue)
			var sk: String = sick_queue.pop_back()
			if not theme_pool.is_empty():
				if theme_queue.is_empty():
					theme_queue = theme_pool.duplicate()
					_shuffle(theme_queue)
				sk = theme_queue.pop_back()
				if sk == last_kind and not theme_queue.is_empty():
					sk = theme_queue.pop_back()
			if all_sick and d.has("sick_order"):
				sk = SickObstacles.KINDS[sick_i % SickObstacles.KINDS.size()]
				sick_i += 1
			sick.build(sk, z - seg_len * 0.55)
			last_kind = sk
			if rng.randf() < 0.35:
				trick_sign(z, SICK_SIGN_TRICKS[rng.randi_range(0, SICK_SIGN_TRICKS.size() - 1)])
		else:
			var kind: String = main_kinds[rng.randi_range(0, main_kinds.size() - 1)]
			while kind == last_kind:
				kind = main_kinds[rng.randi_range(0, main_kinds.size() - 1)]
			last_kind = kind
			_add_obstacle(kind, z - seg_len * 0.55)
			if SIGN_TRICKS.has(kind) and rng.randf() < 0.55:
				var opts: Array = SIGN_TRICKS[kind]
				trick_sign(z, opts[rng.randi_range(0, opts.size() - 1)])
			# Vaak nog een losse race-gate vóór het obstakel.
			if i > 0 and kind not in ["race_gate", "slalom", "ladder"] and rng.randf() < 0.6:
				_race_gate(z - seg_len * 0.18, 0.9)
		var pxf := pose * Transform3D(Basis.IDENTITY, Vector3(0, 0, -z))
		_piece_end(piece, pxf)
		_seg_map.append([z, z - seg_len, pxf])
		pose = pose * Transform3D(Basis.IDENTITY, Vector3(0, 0, -seg_len))
		for k in 5:
			_path_add(pxf * Vector3(0, 0, z - seg_len * (k + 1) / 5.0))
		prev_w = w
		prev_h = h
		z -= seg_len

	# Finish-stuk
	var fpiece := _piece_begin()
	_transition(z, prev_w, prev_h, base_width, base_height)
	width = base_width
	height = base_height
	_room(z, finish_z - 6.0 * s, base_width, base_height)
	_add_finish(finish_z)
	var fxf := pose * Transform3D(Basis.IDENTITY, Vector3(0, 0, -z))
	_piece_end(fpiece, fxf)
	_seg_map.append([z, finish_z - 6.0 * s, fxf])
	_path_add(fxf * Vector3(0, 0, finish_z))
	if not indoor:
		_outdoor_scenery()


## Andere vrije maps (school, huiskamer, eiland…). Ze gebruiken de helpers van BandoMap.
func _build_free_map(id: String) -> void:
	width = 30.0 * s
	height = 16.0 * s
	finish_z = -1000000.0
	match id:
		"school":
			bando = SchoolMap.new(self)
		"living":
			bando = LivingMap.new(self)
		"island":
			bando = IslandMap.new(self)
		"swarm":
			bando = SwarmMap.new(self)
		"defend_town":
			bando = TownMap.new(self)
		"station":
			bando = SpaceMap.new(self)
		"circuit":
			bando = CircuitMap.new(self)
		"coop_relay":
			bando = CoopRelayMap.new(self)
		"sim":
			bando = SBSimMap.new(self)
		"dojo":
			bando = DojoMap.new(self)
		"planet":
			bando = SBPlanetMap.new(self)
		_:
			bando = LivingMap.new(self)
	spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3 * s, 8.0 * s))
	bando.build_map()
	checkpoints.append(spawn_transform)


## Middens van gates die al een frame hebben (dan krijgt de gap geen extra markering).
var _framed: Array = []


## Race-gate voor de race-modus (pos in wereld-eenheden).
func add_race_gate(pos: Vector3, yaw_deg: float, size: Vector2, pitch_deg: float = 0.0) -> void:
	var g := RaceGate.new()
	g.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)), pos)
	add_child(g)
	g.setup(race_gates.size(), size, 0.08 * s)
	race_gates.append(g)


## Open bando-map (zie BandoMap).
func _build_bando() -> void:
	width = 30.0 * s
	height = 16.0 * s
	finish_z = -1000000.0
	spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3 * s, 8.0 * s))
	checkpoints.append(spawn_transform)
	bando = BandoMap.new(self)
	bando.build_map()


## Open oefenarena voor de Trick School: loop-poort, duiktoren, gates en veel ruimte.
func _build_arena() -> void:
	var A := 56.0 * s  # breedte/diepte (ruim: de trick-paden hebben lange aanlopen)
	var H := 14.0 * s
	width = A
	height = H * 0.5
	finish_z = -1000000.0
	var cz := -A * 0.5 + 2.0 * s  # midden van de arena
	# Vloer met neon-raster (Tron) voor oriëntatie.
	_box(Vector3(0, -0.1 * s, cz), Vector3(A, 0.2 * s, A), theme.floor_a)
	var step := 4.0 * s
	var x := -A * 0.5 + step
	while x < A * 0.5 - 0.1 * s:
		_neon_box(Vector3(x, 0.004 * s, cz), Vector3(0.04 * s, 0.008 * s, A), BLUE.darkened(0.3), 0.7)
		_neon_box(Vector3(0, 0.004 * s, cz + x), Vector3(A, 0.008 * s, 0.04 * s), ORANGE.darkened(0.4), 0.5)
		x += step
	# Lage muren rondom met neon, en onzichtbare grenzen hoger op.
	for side in [-1.0, 1.0]:
		_box(Vector3(side * A * 0.5, 1.0 * s, cz), Vector3(0.3 * s, 2.0 * s, A), theme.wall)
		_box(Vector3(0, 1.0 * s, cz + side * A * 0.5), Vector3(A, 2.0 * s, 0.3 * s), theme.wall)
		_neon_box(Vector3(side * (A * 0.5 - 0.16 * s), 2.0 * s, cz), Vector3(0.04 * s, 0.04 * s, A), BLUE if side < 0 else ORANGE, 2.0)
		_neon_box(Vector3(0, 2.0 * s, cz + side * (A * 0.5 - 0.16 * s)), Vector3(A, 0.04 * s, 0.04 * s), YELLOW, 1.4)
		_invisible_box(Vector3(side * A * 0.5, H, cz), Vector3(0.3 * s, H * 2.0, A))
		_invisible_box(Vector3(0, H, cz + side * A * 0.5), Vector3(A, H * 2.0, 0.3 * s))
	_invisible_box(Vector3(0, H * 2.0, cz), Vector3(A, 0.3 * s, A))
	# Lampen rondom
	for i in 8:
		var a := i * TAU / 8.0
		var p := Vector3(sin(a) * A * 0.45, 3.0 * s, cz + cos(a) * A * 0.45)
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = [BLUE, ORANGE, YELLOW, BLUE][i % 4]
		l.light_energy = 5.0
		l.omni_range = A * 0.6
		l.omni_attenuation = 0.9
		add_child(l)
		_neon_box(p, Vector3(0.3, 0.3, 0.3) * s, l.light_color, 4.0, false)

	# Extra licht bij de belangrijke obstakels.
	for lp in [[Vector3(0, 5.0, -8.0), ORANGE], [Vector3(-8.0, 6.0, -20.0), BLUE], [Vector3(9.0, 7.5, -22.0), YELLOW],
			[Vector3(0, 9.0, -18.0), Color(0.7, 0.75, 1.0)]]:
		var el := OmniLight3D.new()
		el.position = lp[0] * s
		el.light_color = lp[1]
		el.light_energy = 4.0
		el.omni_range = 12.0 * s
		el.omni_attenuation = 0.8
		add_child(el)

	# Startplatform
	_box(Vector3(0, 0.02 * s, -1.0 * s), Vector3(1.2 * s, 0.04 * s, 1.2 * s), theme.obstacle)
	_neon_frame_flat(Vector3(0, 0.045 * s, -1.0 * s), 1.2 * s, ORANGE)
	spawn_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.15 * s, -1.0 * s))
	checkpoints.append(spawn_transform)

	# 1. Loop-poort (power loops, matty flips): grote zwevende poort op een paal.
	var lz := -10.0 * s
	_gate_frame(Vector3(0, 2.6 * s, lz), Vector2(3.0, 2.6) * s, ORANGE)
	_gap("Loop Gate", 300, Vector3(0, 2.6 * s, lz), Vector3(3.0, 2.6, 0.4) * s)
	_label_bar(Vector3(0, 4.9 * s, lz), "LOOP")

	# 2. Duiktoren (dives, split-S): hoge toren met neon-randen en een platform erop.
	var tp := Vector3(-11.0 * s, 0, -22.0 * s)
	var th := 9.0 * s
	_box(tp + Vector3(0, th * 0.5, 0), Vector3(3.0 * s, th, 3.0 * s), theme.wall.lightened(0.05))
	for cx in [-1.0, 1.0]:
		for czz in [-1.0, 1.0]:
			_neon_box(tp + Vector3(cx * 1.5 * s, th * 0.5, czz * 1.5 * s), Vector3(0.06 * s, th, 0.06 * s), BLUE, 2.2)
	for k in 4:
		_neon_box(tp + Vector3(1.52 * s, th * (0.2 + k * 0.2), 0), Vector3(0.02 * s, 0.4 * s, 1.6 * s), YELLOW.darkened(0.2), 1.4)
	_neon_frame_flat(tp + Vector3(0, th + 0.02 * s, 0), 2.8 * s, ORANGE)
	_label_bar(tp + Vector3(0, th + 1.6 * s, 0), "DIVE")

	# 3. Hoge stang tussen twee palen (split-S / trippy spins eronder door).
	var bz := -24.0 * s
	for px in [5.0, 13.0]:
		_box(Vector3(px * s, 3.0 * s, bz), Vector3(0.3 * s, 6.0 * s, 0.3 * s), theme.obstacle)
	_neon_box(Vector3(9.0 * s, 6.0 * s, bz), Vector3(8.3 * s, 0.15 * s, 0.15 * s), YELLOW, 2.4, true)
	_gap("Under The Bar", 250, Vector3(9.0 * s, 3.0 * s, bz), Vector3(7.5, 5.5, 0.4) * s)

	# 4. Een paar gates op verschillende hoogtes, in een rondje.
	var gates := [
		[Vector3(10.0, 1.2, -8.0), Vector2(1.6, 1.2), BLUE],
		[Vector3(13.0, 4.0, -15.0), Vector2(1.6, 1.6), ORANGE],
		[Vector3(-6.0, 1.0, -31.0), Vector2(1.6, 1.2), BLUE],
		[Vector3(-13.0, 3.5, -10.0), Vector2(1.8, 1.4), YELLOW],
		[Vector3(3.0, 7.0, -30.0), Vector2(2.0, 2.0), ORANGE],
	]
	for g in gates:
		var gp: Vector3 = g[0] * s
		_gate_frame(gp, g[1] * s, g[2])
		_gap("Arena Gate", 150, gp, Vector3(g[1].x, g[1].y, 0.4) * s)

	# 5. Laag 'tafel'-blok om rakelings over te skimmen.
	_box(Vector3(8.0 * s, 0.4 * s, -33.0 * s), Vector3(6.0 * s, 0.8 * s, 2.0 * s), theme.obstacle)
	_neon_box(Vector3(8.0 * s, 0.81 * s, -33.0 * s), Vector3(6.0 * s, 0.02 * s, 0.05 * s), BLUE, 2.0)

	# Skyline rondom
	var deco := RandomNumberGenerator.new()
	deco.seed = 99
	for i in 26:
		var a := i * TAU / 26.0 + deco.randf_range(-0.05, 0.05)
		var r := A * deco.randf_range(0.75, 1.2)
		var bw := deco.randf_range(3.0, 7.0) * s
		var bh := deco.randf_range(6.0, 26.0) * s
		var bp := Vector3(sin(a) * r, bh * 0.5, cz + cos(a) * r)
		_box(bp, Vector3(bw, bh, bw), theme.wall.darkened(deco.randf_range(0.3, 0.6)), false)
		for k in deco.randi_range(3, 9):
			var c := YELLOW if deco.randf() < 0.5 else (ORANGE if deco.randf() < 0.6 else BLUE)
			var wp := bp + Vector3(deco.randf_range(-0.4, 0.4) * bw, deco.randf_range(-0.45, 0.45) * bh, 0)
			wp += (Vector3(0, 0, cz) - Vector3(bp.x, 0, bp.z)).normalized() * (bw * 0.5 + 0.02 * s)
			_neon_box(wp, Vector3(0.35, 0.35, 0.35) * s, c.darkened(0.25), 1.4, false)
	_box(Vector3(0, -0.4 * s, cz), Vector3(A * 3.0, 0.2 * s, A * 3.0), theme.floor_b.darkened(0.4), false)


## Een zwevend neon-bordje met een woord, opgebouwd uit blokjes (3x5 pixelfont).
func _label_bar(center: Vector3, word: String) -> void:
	const FONT := {
		"L": ["100", "100", "100", "100", "111"], "O": ["111", "101", "101", "101", "111"],
		"P": ["111", "101", "111", "100", "100"], "D": ["110", "101", "101", "101", "110"],
		"I": ["111", "010", "010", "010", "111"], "V": ["101", "101", "101", "101", "010"],
		"E": ["111", "100", "111", "100", "111"],
	}
	var px := 0.26 * s
	var total := word.length() * 4 * px - px
	for ci in word.length():
		var rows: Array = FONT.get(word[ci], [])
		for r in rows.size():
			for c in 3:
				if String(rows[r])[c] == "1":
					var pos := center + Vector3(-total * 0.5 + (ci * 4 + c) * px, (2 - r) * px, 0)
					_neon_box(pos, Vector3(px * 0.9, px * 0.9, px * 0.3), YELLOW, 3.0, false)
					_neon_box(pos + Vector3(0, 0, 0.05 * s), Vector3(px * 0.9, px * 0.9, px * 0.3), YELLOW, 3.0, false)


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func respawn_transform() -> Transform3D:
	return checkpoints[last_checkpoint]


func progress(p: Vector3) -> float:
	if _path.size() < 2:
		return clampf(p.z / finish_z, 0.0, 1.0)
	var best := INF
	var bd := 0.0
	for k in _path.size():
		var dd := _path[k].distance_squared_to(p)
		if dd < best:
			best = dd
			bd = _path_d[k]
	return clampf(bd / _path_len, 0.0, 1.0)


## Positie uit de "rechte" bouw-coördinaten (z langs de gang) naar de echte wereld (met bochten).
func straight_to_world(p: Vector3) -> Transform3D:
	for e: Array in _seg_map:
		if p.z <= float(e[0]) and p.z >= float(e[1]):
			return (e[2] as Transform3D) * Transform3D(Basis.IDENTITY, p)
	return Transform3D(Basis.IDENTITY, p)


func _path_add(p: Vector3) -> void:
	if _path.size() > 0:
		_path_len += _path[_path.size() - 1].distance_to(p)
	_path.append(p)
	_path_d.append(_path_len)


func _piece_begin() -> Dictionary:
	return {n = get_child_count(), cp = checkpoints.size()}


## Alles wat sinds _piece_begin is gebouwd onder één draaipunt hangen.
func _piece_end(st: Dictionary, xf: Transform3D) -> void:
	var kids: Array[Node] = []
	for k in range(int(st.n), get_child_count()):
		kids.append(get_child(k))
	for k in range(int(st.cp), checkpoints.size()):
		checkpoints[k] = xf * checkpoints[k]
	if xf.is_equal_approx(Transform3D.IDENTITY):
		return
	var pivot := Node3D.new()
	pivot.name = "Piece%d" % _piece_n
	_piece_n += 1
	pivot.transform = xf
	add_child(pivot)
	for c in kids:
		remove_child(c)
		pivot.add_child(c)


## Een bocht van `deg` graden (+ = links) als boog van smalle plakjes. Geeft de pose na de bocht.
func _corner(pose: Transform3D, w: float, h: float, deg: float) -> Transform3D:
	corners += 1
	var th := deg_to_rad(absf(deg))
	var sg := signf(deg)
	var r_in := trng.randf_range(0.6, 2.4) * s
	var R := r_in + w * 0.5
	var n := maxi(3, int(ceil(absf(deg) / 9.0)))
	var d := th / n
	var lc := 2.0 * (R + w * 0.5 + 0.3 * s) * sin(d * 0.5) + 0.03 * s
	var gate_k := n / 2 if trng.randf() < 0.55 else -1
	var lamp_k := n / 2
	_plain = true
	for k in n:
		var am := (k + 0.5) * d
		var lp := Vector3(sg * (-R + R * cos(am)), 0, -R * sin(am))
		var spose := pose * Transform3D(Basis(Vector3.UP, sg * am), lp)
		var zc := -(5000.0 + _piece_n * 40.0) * s
		var st := _piece_begin()
		width = w
		height = h
		_room(zc + lc * 0.5, zc - lc * 0.5, w, h)
		# Pijlen op de buitenmuur: deze kant op!
		if k >= 1 and k <= n - 2 and k % 2 == 1:
			_chevron(Vector3(-sg * (w * 0.5 - 0.02 * s), h * 0.55, zc), sg, minf(h * 0.35, 0.9 * s))
		if k == gate_k:
			_race_gate(zc, 0.9)
		if k == lamp_k:
			var c := YELLOW if trng.randf() < 0.5 else ORANGE
			if is_jungle:
				_mushroom_lamp(Vector3(sg * (w * 0.5 - 0.35 * s), 0, zc), JUNGLE_GLOW[2], h)
			else:
				_lamp(Vector3(0, h - 0.12 * s, zc), c, h)
		_piece_end(st, spose * Transform3D(Basis.IDENTITY, Vector3(0, 0, -zc)))
		_path_add(spose.origin)
	_plain = false
	var end_l := Vector3(sg * (-R + R * cos(th)), 0, -R * sin(th))
	return pose * Transform3D(Basis(Vector3.UP, sg * th), end_l)


## Neon-pijl (chevron) op een zijmuur die de bocht in wijst. dir: +1 = links, -1 = rechts.
func _chevron(pos: Vector3, dir: float, size: float) -> void:
	var col := YELLOW if corners % 2 == 0 else ORANGE
	var side := signf(pos.x)
	for k in 3:
		var cz := pos.z + (k - 1) * size * 0.7
		for up: float in [1.0, -1.0]:
			var bar := _neon_box(Vector3(pos.x, pos.y + up * size * 0.25, cz), Vector3(0.03 * s, size * 0.6, 0.09 * s), col, 3.0, false)
			# Punt wijst in de vliegrichting (-z)
			bar.rotation.x = up * deg_to_rad(45.0)
			bar.position.z += size * 0.2
	# backplate
	_box(Vector3(pos.x + side * 0.005 * s, pos.y, pos.z), Vector3(0.02 * s, size * 0.9, size * 2.6), Color(0.04, 0.04, 0.05), false)


# ------------------------------------------------------------------ ruimtes

## Een stuk gang van z0 naar z1 (z1 < z0) met vloer, muren, plafond, lampen en neon.
func _room(z0: float, z1: float, w: float, h: float) -> void:
	if is_jungle:
		_jungle_room(z0, z1, w, h)
		return
	var length := z0 - z1
	var mid := (z0 + z1) * 0.5
	# Vloer in twee tegels (afwisselende kleur geeft snelheidsgevoel).
	var tiles := maxi(1, int(round(length / (seg_len * 0.5))))
	var tl := length / tiles
	for i in tiles:
		var col: Color = theme.floor_a if (int(-z0 / tl) + i) % 2 == 0 else theme.floor_b
		_box(Vector3(0, -0.1 * s, z0 - (i + 0.5) * tl), Vector3(w + 0.4 * s, 0.2 * s, tl), col)
	var nd := dress == null or dress.night_drive()
	# Wegmarkering: gele streepjes in het midden, witte zijlijnen (alleen night drive).
	var dash := 1.2 * s if nd else 1e9
	var zz := z0 - dash * 0.5
	while zz > z1 + dash * 0.5:
		_neon_box(Vector3(0, 0.003 * s, zz), Vector3(0.08 * s, 0.006 * s, dash * 0.6), YELLOW, 0.6)
		zz -= dash * 1.6
	for side in [-1.0, 1.0]:
		if nd:
			_box(Vector3(side * (w * 0.5 - 0.25 * s), 0.003 * s, mid), Vector3(0.05 * s, 0.006 * s, length),
				Color(0.55, 0.55, 0.6), false)
	# Muren
	var open := dress != null and dress.open_walls()
	for side in [-1.0, 1.0]:
		if open:
			_invisible_box(Vector3(side * (w * 0.5 + 0.1 * s), h * 0.5, mid), Vector3(0.2 * s, h, length))
			continue
		_box(Vector3(side * (w * 0.5 + 0.1 * s), h * 0.5, mid), Vector3(0.2 * s, h, length), theme.wall)
		# Neonstrip onderlangs de muur: links blauw, rechts oranje.
		_neon_box(Vector3(side * (w * 0.5 - 0.01 * s), 0.12 * s, mid), Vector3(0.03 * s, 0.03 * s, length),
			BLUE if side < 0 else ORANGE, 1.6)
	if indoor:
		var ceiling := _box(Vector3(0, h + 0.1 * s, mid), Vector3(w + 0.4 * s, 0.2 * s, length), theme.wall)
		(ceiling.get_child(1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		# Onzichtbare grens zodat je de route niet over de muren afsnijdt.
		for side in [-1.0, 1.0]:
			_invisible_box(Vector3(side * (w * 0.5 + 0.1 * s), h * 2.0, mid), Vector3(0.2 * s, h * 2.0, length))
		_invisible_box(Vector3(0, h * 3.0, mid), Vector3(w, 0.2 * s, length))
	if dress != null and (not _plain or open):
		dress.dress(z0, z1, w, h)
	if not nd:
		return
	if _plain:
		_guardrail(z0, z1, w)
		return
	# Night drive: lantaarnpalen (aan het plafond of langs de kant), vangrail en struiken.
	var n_lamps := maxi(1, int(round(length / (seg_len * 0.5))))
	for i in n_lamps:
		var lz := z0 - (i + 0.5) * length / n_lamps
		var side := -1.0 if _lamp_index % 2 == 0 else 1.0
		var col := Color(1.0, 0.62, 0.25)  # natrium-oranje
		match _lamp_index % 5:
			1, 3:
				col = Color(0.55, 0.75, 1.0)  # koel LED-blauw
			4:
				col = YELLOW if rng.randf() < 0.5 else ORANGE
		_street_lamp(side, lz, w, h, col)
		_lamp_index += 1
	_guardrail(z0, z1, w)


## Overgang tussen twee segmenten met een ander formaat: dichtmaken met panelen.
func _transition(z: float, w1: float, h1: float, w2: float, h2: float) -> void:
	var t := 0.2 * s
	var accent := Color(0.3, 1.0, 0.55) if is_jungle else YELLOW
	if not is_equal_approx(w1, w2):
		var wmin := minf(w1, w2)
		var wmax := maxf(w1, w2)
		var hmax := maxf(h1, h2)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * (wmin + wmax) * 0.25, hmax * 0.5, z), Vector3((wmax - wmin) * 0.5 + 0.2 * s, hmax, t), theme.wall)
			_neon_box(Vector3(side * wmin * 0.5, hmax * 0.5, z), Vector3(0.04 * s, hmax, t * 1.2), accent, 1.2, false)
	if not indoor:
		# Buiten: de naad tussen twee segmenten ook boven de muren dichtmaken (tot het dak op 3x de
		# hoogte), anders kan je via de bredere/hogere kant om de muur heen naar buiten.
		var hm := maxf(h1, h2)
		var wmin2 := minf(w1, w2)
		var wmax2 := maxf(w1, w2)
		for side in [-1.0, 1.0]:
			var x0 := wmin2 * 0.5
			var x1 := wmax2 * 0.5 + 0.6 * s
			_invisible_box(Vector3(side * (x0 + x1) * 0.5, hm * 1.6, z), Vector3(x1 - x0 + 0.2 * s, hm * 3.4, 0.4 * s))
		if not is_equal_approx(h1, h2):
			var y0 := minf(h1, h2) * 3.0 - 0.2 * s
			var y1 := hm * 3.0 + 0.2 * s
			_invisible_box(Vector3(0, (y0 + y1) * 0.5, z), Vector3(wmax2 + 0.6 * s, y1 - y0, 0.4 * s))
	if indoor and not is_equal_approx(h1, h2):
		var hmin := minf(h1, h2)
		var hmax2 := maxf(h1, h2)
		var w := minf(w1, w2)
		_box(Vector3(0, (hmin + hmax2) * 0.5, z), Vector3(w + 0.4 * s, hmax2 - hmin, t), theme.wall)
		_neon_box(Vector3(0, hmin, z), Vector3(w, 0.04 * s, t * 1.2), accent, 1.2, false)


## Jungle-tunnel: mossige vloer, muren van bladeren en boomstammen, een bladerdak,
## hangende lianen en lichtgevende paddenstoelen in plaats van neonlampen.
## Jungle-kleuren: 60% groen, 30% oranje/bruin, 10% blauw.
const JUNGLE_GLOW := [Color(0.35, 1.0, 0.3), Color(1.0, 0.5, 0.12), Color(0.25, 0.6, 1.0)]
const JUNGLE_LAMP_ORDER := [0, 1, 0, 0, 1, 0, 2, 0, 1, 0]


func _jglow(r: RandomNumberGenerator) -> Color:
	var x := r.randf()
	return JUNGLE_GLOW[0] if x < 0.6 else (JUNGLE_GLOW[1] if x < 0.9 else JUNGLE_GLOW[2])


func _jungle_room(z0: float, z1: float, w: float, h: float) -> void:
	var length := z0 - z1
	var mid := (z0 + z1) * 0.5
	var deco := RandomNumberGenerator.new()
	deco.seed = int(z0 * 13.0) + rng.seed
	var tiles := maxi(1, int(round(length / (seg_len * 0.5))))
	var tl := length / tiles
	for i in tiles:
		var col: Color = theme.floor_a if (int(-z0 / tl) + i) % 2 == 0 else theme.floor_b
		_box(Vector3(0, -0.1 * s, z0 - (i + 0.5) * tl), Vector3(w + 0.4 * s, 0.2 * s, tl), col)
	# Muren + bladerdak (dicht, je kunt er niet uit).
	var leaf_dark := Color("1f5a22")
	for side in [-1.0, 1.0]:
		_box(Vector3(side * (w * 0.5 + 0.1 * s), h * 0.5, mid), Vector3(0.2 * s, h, length), theme.wall)
	var ceiling := _box(Vector3(0, h + 0.1 * s, mid), Vector3(w + 0.4 * s, 0.2 * s, length), leaf_dark)
	(ceiling.get_child(1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var leaf_cols := [Color("2f8a2a"), Color("3fa53a"), Color("1f6e26"), Color("5ab83a"), Color("2a7a3a")]
	var bark := Color("3a2a1e")
	# Boomstammen tegen de muren (half in de muur, dus de gang blijft vrij).
	var zz := z0 - deco.randf_range(0.5, 2.0) * s
	while zz > z1 + 0.5 * s:
		var side := -1.0 if deco.randf() < 0.5 else 1.0
		var r := deco.randf_range(0.35, 0.6) * s
		_jcyl(Vector3(side * (w * 0.5 + r * 0.2), h * 0.5, zz), r, h, bark.darkened(deco.randf_range(0.0, 0.3)), true)
		# Wortels aan de voet
		for k in 3:
			var ang := deco.randf_range(-0.8, 0.8)
			var root := _jbox(Vector3(side * (w * 0.5 - r * 0.6), 0.12 * s, zz + ang * r * 1.5),
				Vector3(r * 1.6, 0.18 * s, 0.14 * s), bark, false)
			root.rotation = Vector3(0, ang, side * 0.35)
		zz -= deco.randf_range(2.0, 4.0) * s
	# Bladerclusters op de muren en onder het dak (alleen beeld).
	var n_leaf := int(length / s * 3.2)
	for i in n_leaf:
		var lz := deco.randf_range(z1, z0)
		var on_roof := deco.randf() < 0.45
		var pos: Vector3
		var sz := Vector3.ONE * deco.randf_range(0.5, 1.2) * s
		if on_roof:
			pos = Vector3(deco.randf_range(-w * 0.5, w * 0.5), h - sz.y * 0.15, lz)
			sz.y *= 0.4
		else:
			var side2 := -1.0 if deco.randf() < 0.5 else 1.0
			pos = Vector3(side2 * (w * 0.5 + 0.05 * s), deco.randf_range(0.2, 1.0) * h, lz)
			sz.x *= 0.35
		_jleaf(pos, sz, leaf_cols[deco.randi_range(0, leaf_cols.size() - 1)])
	# Varens en struiken langs de voet van de muren (waaier van bladeren).
	for i in int(length / s * 1.4):
		var fside := -1.0 if deco.randf() < 0.5 else 1.0
		var fp := Vector3(fside * (w * 0.5 - deco.randf_range(0.1, 0.35) * s), 0.0, deco.randf_range(z1, z0))
		var fcol: Color = leaf_cols[deco.randi_range(0, leaf_cols.size() - 1)].lightened(0.08)
		var fl := deco.randf_range(0.35, 0.7) * s
		for k in 6:
			var fr := _jbox(fp + Vector3(0, fl * 0.3, 0), Vector3(0.07 * s, 0.015 * s, fl), fcol, false)
			fr.rotation = Vector3(deco.randf_range(-0.7, -0.3), k * TAU / 6.0 + deco.randf(), 0)
			fr.position += fr.basis.z * fl * -0.35
	# Hangende lianen (alleen beeld, langs de randen zodat het midden vrij blijft).
	for i in int(length / s * 0.9):
		var vx := deco.randf_range(0.25, 0.48) * w * (-1.0 if deco.randf() < 0.5 else 1.0)
		var vl := deco.randf_range(0.2, 0.55) * h
		var vine := _jbox(Vector3(vx, h - vl * 0.5, deco.randf_range(z1, z0)),
			Vector3(0.03 * s, vl, 0.03 * s), Color("2f5a22"), false)
		vine.rotation.z = deco.randf_range(-0.12, 0.12)
		if deco.randf() < 0.35:
			_neon_box(vine.position + Vector3(0, -vl * 0.5, 0), Vector3(0.07, 0.07, 0.07) * s,
				_jglow(deco), 3.0, false)
	# Gloeiende wortels onderlangs de muur (in plaats van neonstrips).
	for side in [-1.0, 1.0]:
		_neon_box(Vector3(side * (w * 0.5 - 0.02 * s), 0.08 * s, mid), Vector3(0.04 * s, 0.04 * s, length),
			JUNGLE_GLOW[0], 1.0)
	# Lichtgevende paddenstoelen als lampen, om en om links/rechts.
	if _plain:
		return
	var n_lamps := maxi(1, int(round(length / (seg_len * 0.5))))
	for i in n_lamps:
		var lz2 := z0 - (i + 0.5) * length / n_lamps
		var side3 := -1.0 if _lamp_index % 2 == 0 else 1.0
		var col: Color = JUNGLE_GLOW[JUNGLE_LAMP_ORDER[_lamp_index % 10]]
		_mushroom_lamp(Vector3(side3 * (w * 0.5 - 0.35 * s), 0, lz2), col, h)
		_lamp_index += 1


func _mushroom_lamp(pos: Vector3, col: Color, h: float) -> void:
	for k in 3:
		var off := Vector3((k - 1) * 0.18 * s * -signf(pos.x), 0, (k - 1) * 0.22 * s)
		var stem_h := (0.35 + 0.18 * float(k % 2)) * s
		_jbox(pos + off + Vector3(0, stem_h * 0.5, 0), Vector3(0.06 * s, stem_h, 0.06 * s), Color(0.85, 0.85, 0.75), false)
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = (0.16 + 0.05 * float(k == 1)) * s
		sm.height = sm.radius
		sm.is_hemisphere = true
		sm.radial_segments = 10
		sm.rings = 4
		sm.material = _neon(col, 3.0)
		cap.mesh = sm
		cap.position = pos + off + Vector3(0, stem_h, 0)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cap)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(-signf(pos.x) * 0.3 * s, 0.6 * s, 0)
	light.light_color = col
	light.light_energy = 2.6
	light.omni_range = maxf(h * 1.2, 2.5 * s)
	light.omni_attenuation = 1.3
	add_child(light)


func _jcyl(pos: Vector3, r: float, h: float, col: Color, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.8
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.material = _mat(col)
	mi.mesh = cm
	if not collide:
		mi.position = pos
		add_child(mi)
		return
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	body.add_child(mi)
	add_child(body)


func _jbox(pos: Vector3, size: Vector3, col: Color, collide: bool) -> Node3D:
	if collide:
		return _box(pos, size, col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(col)
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _jleaf(pos: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 7
	sm.rings = 3
	sm.material = _mat(col)
	mi.mesh = sm
	mi.position = pos
	mi.scale = size
	mi.rotation.y = pos.z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Straatlantaarn: binnen hangt hij aan het plafond, buiten staat hij op een paal met een arm.
func _street_lamp(side: float, z: float, w: float, h: float, col: Color) -> void:
	var dark := Color(0.12, 0.12, 0.14)
	var x := side * w * 0.22
	var top := h - 0.05 * s
	if indoor:
		_jbox(Vector3(x, top - 0.25 * s, z), Vector3(0.04, 0.5, 0.04) * s, dark, false)
	else:
		var px := side * (w * 0.5 - 0.15 * s)
		top = h * 0.9
		_jbox(Vector3(px, top * 0.5, z), Vector3(0.08 * s, top, 0.08 * s), dark, false)
		_jbox(Vector3((px + x) * 0.5, top, z), Vector3(absf(px - x), 0.05 * s, 0.05 * s), dark, false)
	var head_y := top - (0.5 * s if indoor else 0.0)
	_jbox(Vector3(x, head_y, z), Vector3(0.45, 0.1, 0.22) * s, dark, false)
	_neon_box(Vector3(x, head_y - 0.055 * s, z), Vector3(0.38, 0.02, 0.16) * s, col, 4.0, false)
	var spot := SpotLight3D.new()
	spot.position = Vector3(x, head_y - 0.08 * s, z)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.light_color = col
	spot.light_energy = 4.0
	spot.spot_range = head_y * 1.6
	spot.spot_angle = 58.0
	spot.spot_attenuation = 0.8
	add_child(spot)
	# Zwak vullicht zodat muren niet pikzwart zijn.
	var fill := OmniLight3D.new()
	fill.position = Vector3(x, head_y - 0.3 * s, z)
	fill.light_color = col
	fill.light_energy = 0.6
	fill.omni_range = w * 0.9
	add_child(fill)


## Vangrail langs beide kanten, met reflectoren, en struiken tegen de muur.
func _guardrail(z0: float, z1: float, w: float) -> void:
	var length := z0 - z1
	var mid := (z0 + z1) * 0.5
	var steel := Color(0.55, 0.57, 0.6)
	var deco := RandomNumberGenerator.new()
	deco.seed = int(z0 * 7.0) + rng.seed
	for side in [-1.0, 1.0]:
		var x: float = side * (w * 0.5 - 0.12 * s)
		var rail := _mesh_box(Vector3(x, 0.3 * s, mid), Vector3(0.03 * s, 0.16 * s, length), _metal(steel), false)
		rail.name = "Guardrail"
		var n := maxi(1, int(length / (1.6 * s)))
		for k in n:
			var pz := z0 - (k + 0.5) * length / n
			_jbox(Vector3(x + side * 0.04 * s, 0.17 * s, pz), Vector3(0.05, 0.34, 0.05) * s, Color(0.4, 0.4, 0.42), false)
			_neon_box(Vector3(x - side * 0.02 * s, 0.32 * s, pz), Vector3(0.01, 0.05, 0.05) * s,
				ORANGE if side > 0 else Color(0.9, 0.95, 1.0), 2.5, false)
		# Struiken achter de vangrail
		var zz := z0 - deco.randf_range(0.3, 1.5) * s
		while zz > z1:
			var bs := deco.randf_range(0.35, 0.6) * s
			var bush := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 8
			sm.rings = 4
			sm.material = _mat(Color(0.12, 0.3, 0.14).lerp(Color(0.2, 0.35, 0.12), deco.randf()))
			bush.mesh = sm
			bush.scale = Vector3(bs * 0.7, bs, bs * 1.4)
			bush.position = Vector3(side * (w * 0.5 - 0.05 * s), bs * 0.35, zz)
			add_child(bush)
			zz -= deco.randf_range(1.0, 2.6) * s


func _metal(col: Color) -> StandardMaterial3D:
	var key := "metal_" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = 0.85
		m.roughness = 0.3
		_mats[key] = m
	return _mats[key]


## Verkeersbord met een trick vóór het obstakel van dit segment (z = begin van het segment).
func trick_sign(z: float, trick: String) -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var sx := side * (width * 0.5 - 0.35 * s)
	var sz := z - seg_len * 0.1
	var post_h := minf(height * 0.55, 1.8 * s)
	_jbox(Vector3(sx, post_h * 0.5, sz), Vector3(0.05 * s, post_h, 0.05 * s), Color(0.6, 0.6, 0.62), false)
	var panel := _mesh_box(Vector3(sx, post_h + 0.25 * s, sz), Vector3(0.9, 0.5, 0.03) * s, _neon(Color(0.12, 0.35, 0.9), 1.2), false) as MeshInstance3D
	_neon_box(Vector3(sx, post_h + 0.25 * s, sz + 0.016 * s), Vector3(0.84, 0.44, 0.005) * s, Color(0.05, 0.12, 0.4), 0.5, false)
	var lbl := Label3D.new()
	lbl.text = "%s  %s\n×2 BONUS" % [SIGN_ICONS.get(trick, "★"), trick.to_upper()]
	lbl.font_size = 64
	lbl.pixel_size = 0.0022 * s
	lbl.outline_size = 8
	lbl.modulate = Color(1, 1, 1)
	lbl.position = Vector3(sx, post_h + 0.25 * s, sz + 0.03 * s)
	lbl.shaded = false
	add_child(lbl)
	var tz := TrickZone.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height * 1.3, seg_len * 0.85)
	tz.position = Vector3(0, height * 0.5, z - seg_len * 0.55)
	add_child(tz)
	tz.setup("sign", trick, [trick], 400, box)
	tz.sign_mesh = panel
	trick_zones.append(tz)


## Neon-paal (kapperspaal-strepen). Trippy Spin/360 Yaw ernaast = Barber Pole, rondje eromheen = Orbit.
func add_pole(base: Vector3, h: float, r: float) -> void:
	var body := StaticBody3D.new()
	body.position = base + Vector3(0, h * 0.5, 0)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.material = _mat(Color(0.85, 0.85, 0.9))
	mi.mesh = cm
	body.add_child(mi)
	add_child(body)
	var stripes := int(h / (0.35 * s))
	for k in stripes:
		var st := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r * 0.98
		tm.outer_radius = r * 1.08
		tm.material = _neon(ORANGE if k % 2 == 0 else BLUE, 2.5)
		st.mesh = tm
		st.position = base + Vector3(0, (k + 0.5) * h / stripes, 0)
		st.rotation.z = 0.35
		add_child(st)
	var tz := TrickZone.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r + 1.4 * s
	cyl.height = h
	tz.position = base + Vector3(0, h * 0.5, 0)
	add_child(tz)
	tz.setup("pole", "Pole", ["Trippy Spin", "360 Yaw"], 500, cyl)
	tz.orbit_radius = r + 2.2 * s
	trick_zones.append(tz)
	var l := OmniLight3D.new()
	l.position = base + Vector3(0, h * 0.6, 0)
	l.light_color = ORANGE
	l.light_energy = 1.2
	l.omni_range = 2.5 * s
	add_child(l)


## Muur met ramen boven elkaar (pos = midden onderaan). n = 0: zoveel als er passen.
func window_ladder(pos: Vector3, wall_w: float, wall_h: float, n: int, wall_col: Color = Color(-1, 0, 0),
		wall_cx: float = 0.0, win_scale: float = 1.0) -> void:
	var col: Color = theme.obstacle if wall_col.r < 0.0 else wall_col
	var win := Vector2(1.1, 0.75) * s * win_scale
	var bar := 0.5 * s * win_scale
	var pitch := win.y + bar
	if n <= 0:
		n = clampi(int((wall_h - 0.3 * s * win_scale) / pitch), 2, 10)
	var t := 0.15 * s
	var x0 := pos.x
	var ladder_h := n * pitch + 0.3 * s
	# Zijmuren links/rechts van de ramenkolom
	var left := wall_cx - wall_w * 0.5
	var right := wall_cx + wall_w * 0.5
	var lw := x0 - win.x * 0.5 - left
	var rw := right - (x0 + win.x * 0.5)
	var by := pos.y
	if lw > 0.01:
		_box(Vector3(left + lw * 0.5, by + wall_h * 0.5, pos.z), Vector3(lw, wall_h, t), col)
	if rw > 0.01:
		_box(Vector3(x0 + win.x * 0.5 + rw * 0.5, by + wall_h * 0.5, pos.z), Vector3(rw, wall_h, t), col)
	# Borstweringen tussen de ramen + alles boven de ladder dicht
	var y := 0.3 * s * win_scale
	_box(Vector3(x0, by + y * 0.5, pos.z), Vector3(win.x, y, t), col)
	_ladder_count += 1
	for k in n:
		var cy := by + y + win.y * 0.5
		# Neon raamkozijn, onderste raam = index 0
		_gate_frame(Vector3(x0, cy, pos.z), win, YELLOW if k == n - 1 else (BLUE if k % 2 == 0 else ORANGE))
		var lbl := Label3D.new()
		lbl.text = str(k + 1)
		lbl.font_size = 48
		lbl.pixel_size = 0.004 * s * win_scale
		lbl.position = Vector3(x0 + win.x * 0.5 + 0.2 * s * win_scale, cy, pos.z + t)
		lbl.modulate = YELLOW
		add_child(lbl)
		var p := TrickZone.Passage.new()
		p.ladder_id = _ladder_count
		p.index = k
		p.total = n
		p.level = self
		p.position = Vector3(x0, cy, pos.z)
		add_child(p)
		p.setup(Vector3(win.x * 0.9, win.y * 0.9, t * 3.0))
		y += win.y
		var bh := bar if k < n - 1 else maxf(wall_h - y, 0.01)
		_box(Vector3(x0, by + y + bh * 0.5, pos.z), Vector3(win.x, bh, t), col)
		y += bar
	var sign_lbl := Label3D.new()
	sign_lbl.text = "SPLIT-S LADDER  ×%d\nwindow → Split-S → window below" % n
	sign_lbl.font_size = 56
	sign_lbl.pixel_size = 0.003 * s * win_scale
	sign_lbl.outline_size = 8
	sign_lbl.modulate = YELLOW
	sign_lbl.position = Vector3(x0, by + minf(ladder_h + 0.5 * s, wall_h - 0.3 * s), pos.z + t)
	add_child(sign_lbl)


## Glazen wanden met openingen: je ziet erdoorheen, maar ze zijn hard!
func _glass_maze(z: float) -> void:
	for k in 3:
		var gz := z + seg_len * 0.3 - k * seg_len * 0.3
		var gap_w := rng.randf_range(1.0, 1.5) * s
		var cx := rng.randf_range(-width * 0.5 + gap_w * 0.5 + 0.2 * s, width * 0.5 - gap_w * 0.5 - 0.2 * s)
		var lw := cx - gap_w * 0.5 + width * 0.5
		var rw := width * 0.5 - (cx + gap_w * 0.5)
		for part in [[-width * 0.5 + lw * 0.5, lw], [cx + gap_w * 0.5 + rw * 0.5, rw]]:
			if part[1] > 0.05 * s:
				_mesh_box(Vector3(part[0], height * 0.5, gz), Vector3(part[1], height, 0.05 * s), _glass(), true)
				_neon_box(Vector3(part[0], 0.02 * s, gz), Vector3(part[1], 0.03 * s, 0.07 * s), BLUE, 1.5, false)
		_gap("Glass Slider", 350, Vector3(cx, height * 0.5, gz), Vector3(gap_w * 0.9, height * 0.9, 0.3 * s))


func _lamp(pos: Vector3, col: Color, h: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos + Vector3(-signf(pos.x) * 0.3 * s, -0.1 * s, 0)
	light.light_color = col
	light.light_energy = 2.8
	light.omni_range = maxf(h * 1.3, 2.5 * s)
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	add_child(light)
	_neon_box(pos, Vector3(0.06 * s, 0.08 * s, 0.6 * s), col, 4.0, false)


func _outdoor_scenery() -> void:
	# Donkere gebouwen met verlichte ramen langs de route (ook langs de bochten, zonder in de route te staan).
	var deco := RandomNumberGenerator.new()
	deco.seed = rng.seed + 1
	var placed: Array = []  # [pos, radius]
	var dist := 0.0
	var k := 1
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p in _path:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	while dist < _path_len and k < _path.size():
		while k < _path.size() - 1 and _path_d[k] < dist:
			k += 1
		var a := _path[k - 1]
		var b := _path[k]
		var tan := (b - a).normalized() if a.distance_to(b) > 0.001 else Vector3.FORWARD
		var nrm := Vector3(-tan.z, 0, tan.x)
		for side: float in [-1.0, 1.0]:
			var bw := deco.randf_range(0.6, 1.6) * base_width
			var bh := deco.randf_range(1.2, 4.0) * base_height
			var gap := deco.randf_range(1.5, 8.0) * s
			var c := a + nrm * side * (base_width * 0.8 + bw * 0.5 + gap)
			var ok := true
			var need := base_width * 0.9 + bw * 0.75
			for p in _path:
				if Vector2(p.x - c.x, p.z - c.z).length() < need:
					ok = false
					break
			if ok:
				for q: Array in placed:
					if (q[0] as Vector3).distance_to(c) < (float(q[1]) + bw) * 0.6:
						ok = false
						break
			if not ok:
				continue
			placed.append([c, bw])
			var st := _piece_begin()
			_box(Vector3(0, bh * 0.5, 0), Vector3(bw, bh, bw), theme.wall.darkened(deco.randf_range(0.2, 0.5)), false)
			var face_x: float = -side * (bw * 0.5 + 0.01 * s)
			for j in deco.randi_range(2, 7):
				var wy := deco.randf_range(0.1, 0.9) * bh
				var wz := deco.randf_range(-0.4, 0.4) * bw
				var wc := YELLOW if deco.randf() < 0.5 else (ORANGE if deco.randf() < 0.6 else BLUE)
				_neon_box(Vector3(face_x, wy, wz), Vector3(0.02 * s, 0.35 * s, 0.25 * s), wc.darkened(0.2), 1.5, false)
			var yaw := atan2(-tan.x, -tan.z)
			_piece_end(st, Transform3D(Basis(Vector3.UP, yaw), c))
		dist += deco.randf_range(0.5, 1.0) * base_width * 1.6
	var mid := (lo + hi) * 0.5
	_box(Vector3(mid.x, -0.3 * s, mid.z), Vector3(hi.x - lo.x + base_width * 40.0, 0.2 * s, hi.z - lo.z + base_width * 40.0),
		Color("3a5a2a") if dress != null and dress.style == "skatepark" else theme.floor_b.darkened(0.3), false)


func _add_checkpoint(z: float, index: int) -> void:
	checkpoints.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.15 * s, z - 0.6 * s)))
	var area := Area3D.new()
	area.position = Vector3(0, height * 0.5, z)
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height * 3.0, 0.4 * s)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Drone and index > last_checkpoint:
			last_checkpoint = index
			checkpoint_reached.emit(index))


func _add_finish(z: float) -> void:
	var post_w := 0.25 * s
	for i in 8:
		var col := YELLOW if i % 2 == 0 else Color(0.05, 0.05, 0.06)
		var y := (i + 0.5) * height / 8.0
		for side in [-1.0, 1.0]:
			if i % 2 == 0:
				_neon_box(Vector3(side * (width * 0.5 - post_w * 0.5), y, z), Vector3(post_w, height / 8.0, post_w), col, 2.0, false)
			else:
				_box(Vector3(side * (width * 0.5 - post_w * 0.5), y, z), Vector3(post_w, height / 8.0, post_w), col, false)
	var area := Area3D.new()
	area.position = Vector3(0, height * 0.5, z)
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height * 3.0, 0.5 * s)
	cs.shape = box
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Drone:
			finished.emit())
	_box(Vector3(0, height * 0.5, z - 5.5 * s), Vector3(width, height, 0.2 * s), theme.wall)
	_seal_end(z - 5.5 * s, width, height)


## Buiten (geen plafond): een onzichtbare wand boven een eindmuur tot aan het onzichtbare dak,
## anders vlieg je er zo overheen en uit de baan.
func _seal_end(z: float, w: float, h: float) -> void:
	if indoor:
		return
	_invisible_box(Vector3(0, h * 2.0 + 0.2 * s, z), Vector3(w + 0.6 * s, h * 2.4, 0.4 * s))


# ------------------------------------------------------------------ obstakels

func _add_obstacle(kind: String, z: float) -> void:
	match kind:
		"window":
			_window_wall(z)
		"bar":
			_bar(z)
		"pillars":
			_pillars(z)
		"table":
			_table(z)
		"tunnel":
			_tunnel(z)
		"spinner":
			_spinner(z)
		"race_gate":
			_race_gate(z, 1.0)
			_race_gate(z - seg_len * 0.3, 1.0)
		"slalom":
			_slalom(z)
		"split_s":
			_split_s(z)
		"ladder":
			_ladder(z)
		"pole":
			add_pole(Vector3(rng.randf_range(-0.25, 0.25) * width, 0, z), height, 0.18 * s)
			_race_gate(z - seg_len * 0.35, 0.9)
		"glass":
			_glass_maze(z)


## Muur over de hele gang met een raam erin. Je moet erdoor.
func _window_wall(z: float) -> void:
	var hw := rng.randf_range(0.9, 1.5) * s
	var hh := rng.randf_range(0.8, 1.2) * s
	var cx := rng.randf_range(-width * 0.5 + hw * 0.5 + 0.2 * s, width * 0.5 - hw * 0.5 - 0.2 * s)
	var cy := rng.randf_range(hh * 0.5 + 0.2 * s, height - hh * 0.5 - 0.2 * s)
	var t := 0.15 * s
	_wall_with_hole(z, Vector2(cx, cy), Vector2(hw, hh), t, theme.obstacle)
	# Kapot glas: scherven rond het gat en glinsterend glas op de vloer.
	for k in rng.randi_range(4, 7):
		var edge := rng.randi_range(0, 3)
		var px := cx + (rng.randf_range(-0.5, 0.5) * hw if edge < 2 else (-0.5 if edge == 2 else 0.5) * hw)
		var py := cy + (rng.randf_range(-0.5, 0.5) * hh if edge >= 2 else (-0.5 if edge == 0 else 0.5) * hh)
		var shard := _mesh_box(Vector3(px, py, z + t * 0.3), Vector3(rng.randf_range(0.12, 0.3), rng.randf_range(0.15, 0.4), 0.01) * s, _glass(), false)
		shard.rotation.z = rng.randf_range(-1.0, 1.0)
	for k in 8:
		var fl := _mesh_box(Vector3(cx + rng.randf_range(-0.8, 0.8) * s, 0.01 * s, z + rng.randf_range(0.2, 1.2) * s), Vector3(0.12, 0.005, 0.08) * s, _glass(), false)
		fl.rotation.y = rng.randf() * TAU
	var pts := int(600.0 / (hw * hh / (s * s)))
	_gap("Window Shopping" if hw * hh > 1.2 * s * s else "Thread the Needle", clampi(pts, 400, 900),
		Vector3(cx, cy, z), Vector3(hw * 0.9, hh * 0.9, t * 3.0))


## Losse race-gate (vierkant neon frame) ergens in de gang. Blokkeert de gang niet.
func _race_gate(z: float, size_mult: float) -> void:
	var gw := rng.randf_range(1.0, 1.4) * s * size_mult
	var gh := gw * rng.randf_range(0.8, 1.0)
	var cx := rng.randf_range(-width * 0.5 + gw * 0.5 + 0.3 * s, width * 0.5 - gw * 0.5 - 0.3 * s)
	var cy := rng.randf_range(gh * 0.5 + 0.15 * s, height - gh * 0.5 - 0.2 * s)
	var col := BLUE if rng.randf() < 0.6 else (ORANGE if rng.randf() < 0.75 else YELLOW)
	if rng.randf() < 0.5:
		var r := gw * 0.5
		_ring_frame(Vector3(cx, cy, z), r, col)
		_gap("Ring", 320, Vector3(cx, cy, z), Vector3(r * 1.3, r * 1.3, 0.3 * s))
	else:
		_gate_frame(Vector3(cx, cy, z), Vector2(gw, gh), col)
		_gap("Gate", 300, Vector3(cx, cy, z), Vector3(gw * 0.85, gh * 0.85, 0.3 * s))


## Drie gates zigzag: links, rechts, links (of andersom).
func _slalom(z: float) -> void:
	var gw := 1.1 * s
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for i in 3:
		var cx := side * (width * 0.5 - gw * 0.5 - 0.4 * s) * 0.75
		var cy := rng.randf_range(0.35, 0.6) * height
		var gz := z + seg_len * 0.3 - i * seg_len * 0.3
		_gate_frame(Vector3(cx, cy, gz), Vector2(gw, gw), [BLUE, ORANGE, BLUE][i])
		_gap("Slalom", 350, Vector3(cx, cy, gz), Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
		side = -side


## Split-S: hoge gate, daarna meteen een lage gate (duiken!).
func _split_s(z: float) -> void:
	var gw := 1.2 * s
	var cx := rng.randf_range(-width * 0.2, width * 0.2)
	var hi_y := height - gw * 0.5 - 0.2 * s
	var lo_y := gw * 0.5 + 0.15 * s
	_gate_frame(Vector3(cx, hi_y, z + seg_len * 0.15), Vector2(gw, gw), ORANGE)
	_gate_frame(Vector3(cx, lo_y, z - seg_len * 0.2), Vector2(gw, gw), YELLOW)
	_gap("Split-S High", 350, Vector3(cx, hi_y, z + seg_len * 0.15), Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
	_gap("Split-S Dive", 500, Vector3(cx, lo_y, z - seg_len * 0.2), Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
	# Balk ertussen dwingt je over de top.
	_box(Vector3(cx, height * 0.5, z), Vector3(gw * 1.6, 0.15 * s, 0.15 * s), theme.obstacle)


## Duik: een gate hoog onder het plafond, daarna een steile duik naar een gate vlak
## boven de vloer. Beide halen binnen korte tijd = DIVE BOMB-bonus (in flight_session).
func _dive(z: float) -> void:
	var gw := 1.25 * s
	var cx := rng.randf_range(-width * 0.2, width * 0.2)
	var hi := Vector3(cx, height - gw * 0.5 - 0.25 * s, z + seg_len * 0.3)
	var lo := Vector3(cx + rng.randf_range(-0.15, 0.15) * width, gw * 0.5 + 0.12 * s, z - seg_len * 0.38)
	_gate_frame(hi, Vector2(gw, gw), ORANGE)
	_gate_frame(lo, Vector2(gw, gw), YELLOW)
	_gap("Dive Drop", 400, hi, Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
	_gap("Dive Bomb", 600, lo, Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
	# Neon pijlen naar beneden tussen de twee gates
	for k in 3:
		var t := (k + 1) / 4.0
		var p := hi.lerp(lo, t)
		for sd: float in [-1.0, 1.0]:
			var bar := _neon_box(p + Vector3(sd * 0.18 * s, 0, 0), Vector3(0.05 * s, 0.4 * s, 0.05 * s), ORANGE, 3.0, false)
			bar.rotation.z = sd * deg_to_rad(40.0)


## Twee gates achter elkaar: eerst laag, dan hoog.
func _ladder(z: float) -> void:
	var gw := 1.1 * s
	var cx := rng.randf_range(-width * 0.5 + gw, width * 0.5 - gw)
	var lo := Vector2(cx, gw * 0.5 + 0.15 * s)
	var hi := Vector2(cx, minf(height - gw * 0.5 - 0.2 * s, lo.y + gw * 1.5))
	# Eerst laag, dan een stuk verder hoog: twee gates achter elkaar (omhoog trekken)
	var z2 := z - 4.0 * s
	_gate_frame(Vector3(lo.x, lo.y, z), Vector2(gw, gw), BLUE)
	_gate_frame(Vector3(hi.x, hi.y, z2), Vector2(gw, gw), ORANGE)
	_gap("Low Road", 300, Vector3(lo.x, lo.y, z), Vector3(gw * 0.85, gw * 0.85, 0.3 * s))
	_gap("High Road", 400, Vector3(hi.x, hi.y, z2), Vector3(gw * 0.85, gw * 0.85, 0.3 * s))


## Horizontale balk: erover of eronder (onder = gap).
func _bar(z: float) -> void:
	var y := rng.randf_range(0.35, 0.6) * height
	var t := 0.18 * s
	_box(Vector3(0, y, z), Vector3(width, t, t), theme.obstacle)
	_neon_box(Vector3(0, y - t * 0.5, z + t * 0.5), Vector3(width, 0.03 * s, 0.03 * s), ORANGE, 2.0, false)
	_gap("Limbo", 450, Vector3(0, (y - t * 0.5) * 0.5, z), Vector3(width * 0.95, y - t * 0.5, t * 3.0))


## Een paar pilaren om omheen te slalommen.
func _pillars(z: float) -> void:
	var n := rng.randi_range(3, 6)
	for i in n:
		var r := rng.randf_range(0.12, 0.25) * s
		var x := rng.randf_range(-width * 0.5 + r + 0.3 * s, width * 0.5 - r - 0.3 * s)
		var pz := z + rng.randf_range(-seg_len * 0.3, seg_len * 0.3)
		_cylinder(Vector3(x, height * 0.5, pz), r, height, theme.obstacle)
		# Neonring rond de pilaar
		_neon_box(Vector3(x, height * 0.35, pz), Vector3(r * 2.1, 0.04 * s, r * 2.1),
			BLUE if i % 2 == 0 else ORANGE, 2.0, false)


## Tafel / brug: optioneel eronder door voor punten.
func _table(z: float) -> void:
	var tw := width * rng.randf_range(0.45, 0.7)
	var td := rng.randf_range(1.5, 3.0) * s
	var ty := rng.randf_range(0.28, 0.4) * height
	var cx := rng.randf_range(-width * 0.5 + tw * 0.5, width * 0.5 - tw * 0.5)
	var top_t := 0.06 * s
	_box(Vector3(cx, ty, z), Vector3(tw, top_t, td), theme.obstacle)
	_neon_box(Vector3(cx, ty - top_t * 0.6, z + td * 0.5), Vector3(tw, 0.03 * s, 0.03 * s), YELLOW, 1.8, false)
	var leg := 0.06 * s
	for lx in [-1.0, 1.0]:
		for lz in [-1.0, 1.0]:
			_box(Vector3(cx + lx * (tw * 0.5 - leg), ty * 0.5, z + lz * (td * 0.5 - leg)),
				Vector3(leg, ty, leg), theme.wall)
	var gap_name := "Under the Table" if indoor else "Under the Bridge"
	_gap(gap_name, 550, Vector3(cx, ty * 0.45, z), Vector3(tw - leg * 2.5, ty * 0.85, td))


## Tunnel aan de zijkant: ruim genoeg om met snelheid doorheen te knallen.
func _tunnel(z: float) -> void:
	var tw := 1.7 * s
	var th := minf(1.4 * s, height * 0.6)
	var tl := rng.randf_range(3.0, 5.0) * s
	var cx := (width * 0.5 - tw * 0.5 - 0.15 * s) * (-1.0 if rng.randf() < 0.5 else 1.0)
	var cy := th * 0.5 + 0.05 * s
	var t := 0.08 * s
	_box(Vector3(cx, cy + th * 0.5 + t * 0.5, z), Vector3(tw + t * 2.0, t, tl), theme.obstacle)
	_box(Vector3(cx - tw * 0.5 - t * 0.5, cy, z), Vector3(t, th, tl), theme.obstacle)
	_box(Vector3(cx + tw * 0.5 + t * 0.5, cy, z), Vector3(t, th, tl), theme.obstacle)
	# Neon-ingang en lichtjes binnenin.
	_gate_frame(Vector3(cx, cy, z + tl * 0.5), Vector2(tw, th), ORANGE, false)
	_gate_frame(Vector3(cx, cy, z - tl * 0.5), Vector2(tw, th), BLUE, false)
	var light := OmniLight3D.new()
	light.position = Vector3(cx, cy + th * 0.3, z)
	light.light_color = ORANGE
	light.light_energy = 1.5
	light.omni_range = tl * 0.7
	add_child(light)
	_gap("Tunnel Vision", 650, Vector3(cx, cy, z), Vector3(tw * 0.9, th * 0.9, tl))


## Draaiende ventilator midden in de gang.
func _spinner(z: float) -> void:
	var body := AnimatableBody3D.new()
	body.set_script(SPINNER_SCRIPT)
	body.position = Vector3(0, height * 0.5, z)
	body.set("speed", rng.randf_range(0.8, 1.6) * (-1.0 if rng.randf() < 0.5 else 1.0))
	add_child(body)
	var blade_len := minf(width, height) * 0.8
	var t := 0.12 * s
	for angle in [0.0, PI * 0.5]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(blade_len, t, t)
		cs.shape = box
		cs.rotation.z = angle
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = box.size
		bm.material = _neon(ORANGE, 1.5)
		mi.mesh = bm
		mi.rotation.z = angle
		body.add_child(mi)
	_cylinder(Vector3(0, height * 0.25, z + t), 0.08 * s, height * 0.5, theme.obstacle)
	_gap("Blender", 700, Vector3(0, height * 0.5, z), Vector3(blade_len * 0.9, blade_len * 0.9, t * 3.0))


# ------------------------------------------------------------------ helpers

func _wall_with_hole(z: float, c: Vector2, size: Vector2, t: float, col: Color) -> void:
	var left := -width * 0.5
	var right := width * 0.5
	var x0 := c.x - size.x * 0.5
	var x1 := c.x + size.x * 0.5
	var y0 := c.y - size.y * 0.5
	var y1 := c.y + size.y * 0.5
	_box(Vector3((left + x0) * 0.5, height * 0.5, z), Vector3(x0 - left, height, t), col)
	_box(Vector3((x1 + right) * 0.5, height * 0.5, z), Vector3(right - x1, height, t), col)
	_box(Vector3(c.x, y0 * 0.5, z), Vector3(size.x, y0, t), col)
	_box(Vector3(c.x, (y1 + height) * 0.5, z), Vector3(size.x, height - y1, t), col)
	_gate_frame(Vector3(c.x, c.y, z), size, YELLOW, false)


## Neon frame (4 balken). collide = false voor alleen visueel.
## Gates zijn niet fysiek: je vliegt er doorheen zonder crash (alleen het licht).
func _gate_frame(center: Vector3, size: Vector2, col: Color, collide: bool = false) -> void:
	var b := 0.07 * s
	var d := 0.07 * s
	var pieces := [
		[Vector3(0, size.y * 0.5 + b * 0.5, 0), Vector3(size.x + b * 2.0, b, d)],
		[Vector3(0, -size.y * 0.5 - b * 0.5, 0), Vector3(size.x + b * 2.0, b, d)],
		[Vector3(-size.x * 0.5 - b * 0.5, 0, 0), Vector3(b, size.y, d)],
		[Vector3(size.x * 0.5 + b * 0.5, 0, 0), Vector3(b, size.y, d)],
	]
	for p in pieces:
		_neon_box(center + p[0], p[1], col, 2.6, collide)
	# Gates zweven gewoon in de lucht (geen paal eronder).
	_framed.append(center)


## Ronde gate: een zwevende neon-ring (met botsing in stukjes rond de rand).
func _ring_frame(center: Vector3, radius: float, col: Color, collide: bool = false) -> void:
	var tor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.09 * s
	tm.rings = 40
	tm.ring_segments = 8
	tm.material = _neon(col, 2.6)
	tor.mesh = tm
	tor.rotation_degrees = Vector3(90, 0, 0)
	tor.position = center
	tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tor)
	if collide:
		var body := StaticBody3D.new()
		body.position = center
		for k in 16:
			var a := TAU * k / 16.0
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(2.0 * PI * radius / 16.0 * 1.05, 0.09 * s, 0.09 * s)
			cs.shape = bx
			cs.position = Vector3(cos(a), sin(a), 0) * (radius + 0.045 * s)
			cs.rotation.z = a + PI * 0.5
			body.add_child(cs)
		add_child(body)
	_framed.append(center)


## Markering voor een gat of open deur met een gap: een dunne zwevende neon-rand (zonder botsing),
## zodat je ziet dat er punten te halen zijn. Vierkant-achtig = ring, anders een raam.
func _gap_marker(pos: Vector3, size: Vector3) -> void:
	for c: Vector3 in _framed:
		if c.distance_to(pos) < 0.15 * s:
			return
	if size.z > 1.0 * s or size.x > 3.5 * s or size.y > 3.5 * s or minf(size.x, size.y) < 0.3 * s:
		return
	var col := YELLOW.lerp(ORANGE, 0.3)
	var aspect := size.x / maxf(size.y, 0.001)
	var b := 0.03 * s
	if aspect > 0.8 and aspect < 1.25:
		var tor := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = minf(size.x, size.y) * 0.5
		tm.outer_radius = tm.inner_radius + b
		tm.rings = 32
		tm.ring_segments = 6
		tm.material = _neon(col, 2.0)
		tor.mesh = tm
		tor.rotation_degrees = Vector3(90, 0, 0)
		tor.position = pos
		tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tor)
	else:
		for p: Array in [[Vector3(0, size.y * 0.5, 0), Vector3(size.x, b, b)], [Vector3(0, -size.y * 0.5, 0), Vector3(size.x, b, b)],
				[Vector3(-size.x * 0.5, 0, 0), Vector3(b, size.y, b)], [Vector3(size.x * 0.5, 0, 0), Vector3(b, size.y, b)]]:
			_neon_box(pos + p[0], p[1], col, 2.0, false)
	_framed.append(pos)


func _neon_frame_flat(center: Vector3, size: float, col: Color) -> void:
	var b := 0.04 * s
	_neon_box(center + Vector3(0, 0, size * 0.5), Vector3(size, b * 0.3, b), col, 2.0, false)
	_neon_box(center + Vector3(0, 0, -size * 0.5), Vector3(size, b * 0.3, b), col, 2.0, false)
	_neon_box(center + Vector3(size * 0.5, 0, 0), Vector3(b, b * 0.3, size), col, 2.0, false)
	_neon_box(center + Vector3(-size * 0.5, 0, 0), Vector3(b, b * 0.3, size), col, 2.0, false)


func _gap(gap_name: String, pts: int, pos: Vector3, size: Vector3) -> void:
	_gap_marker(pos, size)
	var g := GapZone.new()
	g.position = pos
	add_child(g)
	g.setup(gap_name, pts, size, false)
	g.gap_cleared.connect(func(n: String, p: int) -> void: gap_cleared.emit(n, p))
	# Racescore: elke gate heeft een plek langs de baan (z, per 2 m). Gates naast of boven
	# elkaar op dezelfde plek tellen samen maar één keer; achter elkaar tellen ze los.
	var slot := gate_slot(pos.z)
	gate_slots[slot] = true
	g.gap_cleared.connect(func(_n: String, _p: int) -> void: gate_slot_cleared.emit(slot))


## Plek van een gate langs de baan (de baan loopt langs -Z).
func gate_slot(z: float) -> int:
	return int(round(z / (2.0 * s)))


func _box(pos: Vector3, size: Vector3, col: Color, collide: bool = true) -> Node3D:
	return _mesh_box(pos, size, _mat(col), collide)


func _neon_box(pos: Vector3, size: Vector3, col: Color, energy: float, collide: bool = false) -> Node3D:
	var n := _mesh_box(pos, size, _neon(col, energy), collide)
	var mi := (n.get_child(1) if collide else n) as MeshInstance3D
	if mi != null:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _mesh_box(pos: Vector3, size: Vector3, mat: Material, collide: bool) -> Node3D:
	if size.x <= 0.001 or size.y <= 0.001 or size.z <= 0.001:
		return Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	if not collide:
		mi.position = pos
		add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.add_child(mi)
	add_child(body)
	return body


func _invisible_box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)


func _cylinder(pos: Vector3, r: float, h: float, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.material = _mat(col)
	mi.mesh = cm
	body.add_child(mi)
	add_child(body)


## Glas: doorzichtig, glanzend, met een lichte blauwe rand-gloed.
func _glass(tint: Color = Color(0.6, 0.85, 1.0)) -> StandardMaterial3D:
	var key := "glass_" + tint.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint, 0.18)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.3
		m.roughness = 0.04
		m.rim_enabled = true
		m.rim = 0.8
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = 0.08
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


func _mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col.lightened(0.12)  # iets lichter: objecten waren te donker
		m.roughness = 0.7
		m.metallic_specular = 0.6
		_mats[key] = m
	return _mats[key]


func _neon(col: Color, energy: float) -> StandardMaterial3D:
	var key := "neon_%s_%.2f" % [col.to_html(), energy]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy * 0.55  # niet te fel, anders wordt neon wit
		_mats[key] = m
	return _mats[key]
