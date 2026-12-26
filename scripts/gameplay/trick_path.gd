class_name TrickPath
extends Node3D
## Trick School: een pad van zwevende gates dat een trick stap voor stap voordoet.
##
## Elke gate staat haaks op de vliegrichting en draait mee met de drone (bij een roll draait het
## vierkant dus geleidelijk om, zoals op de tekening van de Split-S). In elke gate hangt een kleine
## doorzichtige "spookdrone" die laat zien hoe JOUW drone op dat punt moet hangen: daarmee zie je
## ook flips en yaw-spins, waarbij het vierkant zelf niet draait.
##
## Het pad wordt "uitgevlogen" met een paar bouwstenen (zie PATHS). Per stap:
##   n      aantal gates in deze stap
##   step   afstand tussen gates (× schaal s)
##   axis   om welke as de drone draait: "x" = flip (pitch), "y" = yaw, "z" = roll, "d" = schuin (corkscrew)
##   deg    totale draaiing van de drone in deze stap (+x = neus omhoog/back flip, -z = roll naar rechts)
##   carry  true = de vliegrichting draait mee (zoals een vliegtuig: loops, split-S, duiken)
##   bend   graden waarmee alleen de vliegrichting afbuigt (de drone zelf draait niet mee)
##   rise   boogje omhoog (× s) tijdens de stap, fall = hoeveel lager je eindigt (× s)
##   helix  straal van een spiraal rond de vliegrichting (barrel roll)

signal gate_hit(index: int, attitude_ok: bool)
signal gate_missed(index: int)
signal path_started
signal path_done(hits: int, matched: int, total: int)
signal path_reset(reason: String)

const PATHS := {
	"roll": {y = 3.0, cmds = [
		{n = 2, step = 2.0},
		{n = 6, step = 1.5, axis = "z", deg = -360.0},
		{n = 2, step = 2.0}]},
	"front_flip": {y = 3.0, cmds = [
		{n = 2, step = 2.0},
		{n = 6, step = 1.2, axis = "x", deg = -360.0, rise = 1.4, fall = 0.8},
		{n = 2, step = 1.8}]},
	"back_flip": {y = 3.0, cmds = [
		{n = 2, step = 2.0},
		{n = 6, step = 1.2, axis = "x", deg = 360.0, rise = 1.4, fall = 0.8},
		{n = 2, step = 1.8}]},
	"yaw_spin": {y = 2.5, cmds = [
		{n = 2, step = 1.8},
		{n = 6, step = 1.0, axis = "y", deg = -360.0},
		{n = 2, step = 1.8}]},
	"juicy_flick": {y = 3.0, cmds = [
		{n = 2, step = 2.0},
		{n = 3, step = 1.3, axis = "z", deg = -180.0},
		{n = 3, step = 1.3, axis = "z", deg = 180.0},
		{n = 2, step = 2.0}]},
	"barrel_roll": {y = 3.5, cmds = [
		{n = 2, step = 2.4},
		{n = 8, step = 1.8, axis = "z", deg = -360.0, helix = 0.9},
		{n = 1, step = 2.4}]},
	"power_loop": {y = 2.0, cmds = [
		{n = 2, step = 2.0},
		{n = 10, step = 2.0, axis = "x", deg = 360.0, carry = true},
		{n = 2, step = 2.0}]},
	"split_s": {y = 8.5, cmds = [
		{n = 2, step = 2.0},
		{n = 4, step = 1.6, axis = "z", deg = -180.0},
		{n = 6, step = 1.6, axis = "x", deg = 180.0, carry = true},
		{n = 2, step = 2.0}]},
	"matty_flip": {y = 6.0, cmds = [
		{n = 2, step = 2.0},
		{n = 3, step = 1.2, axis = "x", deg = 180.0, rise = 1.2},
		{n = 3, step = 1.5, bend = -90.0},
		{n = 4, step = 1.6, axis = "z", deg = -180.0, bend = -90.0},
		{n = 1, step = 2.0}]},
	"dive": {y = 12.5, cmds = [
		{n = 2, step = 2.0},
		{n = 3, step = 1.5, axis = "x", deg = -90.0, carry = true},
		{n = 3, step = 1.8},
		{n = 3, step = 1.5, axis = "x", deg = 90.0, carry = true},
		{n = 2, step = 2.0}]},
	"trippy_spin": {y = 6.0, cmds = [
		{n = 2, step = 2.0},
		{n = 3, step = 1.3, axis = "z", deg = -180.0},
		{n = 5, step = 1.0, axis = "y", deg = -360.0, fall = 1.6},
		{n = 3, step = 1.3, axis = "z", deg = -180.0},
		{n = 2, step = 2.0}]},
	"corkscrew": {y = 3.5, cmds = [
		{n = 2, step = 2.0},
		{n = 7, step = 1.3, axis = "d", deg = -360.0, rise = 1.4, fall = 0.8},
		{n = 2, step = 2.0}]},
	"rubiks_cube": {y = 3.0, cmds = [
		{n = 2, step = 2.0},
		{n = 1, step = 1.4, axis = "z", deg = -90.0},
		{n = 1, step = 1.2},
		{n = 1, step = 1.4, axis = "x", deg = -90.0},
		{n = 1, step = 1.2},
		{n = 1, step = 1.4, axis = "y", deg = -90.0},
		{n = 2, step = 2.0}]},
}

## Waar het pad in de arena begint (x, z × s): links van de loop-poort, richting -Z, vrij van obstakels.
## Ruim 8 m van het startplatform, zodat je eerst kunt opstijgen en aanloop nemen.
const START_XZ := Vector2(-3.0, -9.0)
const GATE := 3.4  # zijde van een gate (× s)
## Afstand tussen gates ruimer dan in PATHS (grotere gates hebben meer lucht nodig)
const STEP_MUL := 1.3
## Barrel roll: snelheid = [stap tussen gates, straal van de spiraal]
const BR_SPEEDS := [["CHILL", 2.4, 1.3], ["FAST", 3.2, 1.6], ["SEND IT", 3.5, 1.9]]
const COL_NEXT := Color(1.0, 0.85, 0.2)
const COL_AHEAD := Color(0.3, 0.75, 1.0)
const COL_HIT := Color(0.3, 1.0, 0.45)
const COL_OFF := Color(1.0, 0.6, 0.15)
const COL_MISS := Color(1.0, 0.25, 0.2)

var s := 1.0
var drone: Drone
## Per gate: {xf: Transform3D (frame, -Z = vliegrichting), att: Basis (gewenste houding), axis: String, node: Node3D}
var gates: Array[Dictionary] = []
var next_idx := 0
var hits := 0
var matched := 0
var _prev_z: Array[float] = []
var _idle := 0.0
var _done_t := -1.0
var _t := 0.0
var _mats: Dictionary = {}
var _pillar: MeshInstance3D
var lesson_id := ""
## Barrel roll: richting ("both" wisselt na elke geslaagde run) en snelheid (index in BR_SPEEDS)
var br_dir := "both"
var br_speed := 1
var _br_left := false


static func has_path(lesson_id: String) -> bool:
	return PATHS.has(lesson_id)


func setup(lesson_id: String, scale: float, the_drone: Drone) -> void:
	s = scale
	drone = the_drone
	self.lesson_id = lesson_id
	_generate(_def())
	_build_visuals()
	_reset_state()


## Pad-definitie, voor de barrel roll aangepast aan richting en snelheid.
func _def() -> Dictionary:
	var def: Dictionary = (PATHS[lesson_id] as Dictionary).duplicate(true)
	if lesson_id == "barrel_roll":
		var sp: Array = BR_SPEEDS[br_speed]
		var c: Dictionary = def.cmds[1]
		c.step = float(sp[1]) / STEP_MUL
		c.helix = float(sp[2])
		c.deg = 360.0 if is_left() else -360.0
		c.mirror = is_left()
	return def


func is_left() -> bool:
	return br_dir == "left" or (br_dir == "both" and _br_left)


## Opnieuw opbouwen (na een andere richting of snelheid).
func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	gates.clear()
	_mats.clear()
	_generate(_def())
	_build_visuals()
	_reset_state()


# =================================================================== pad uitvliegen

func _generate(def: Dictionary) -> void:
	var pos := Vector3.ZERO
	var T := Basis.IDENTITY  # vliegrichting = -T.z
	var A := Basis.IDENTITY  # houding van de drone
	var last_up := Vector3.UP
	var raw: Array[Dictionary] = []
	var cmds: Array = (def.cmds as Array).duplicate(true)
	# Altijd een ruime aanloop: 3 rechte gates met wat meer afstand, zodat je op snelheid en hoogte komt
	if not cmds.is_empty() and String((cmds[0] as Dictionary).get("axis", "")) == "":
		cmds[0] = {n = 3, step = 3.4 / STEP_MUL}
	for c: Dictionary in cmds:
		var n := int(c.n)
		var step := float(c.get("step", 2.0)) * s * STEP_MUL
		var mirror := bool(c.get("mirror", false))
		var deg := float(c.get("deg", 0.0))
		var axis := String(c.get("axis", ""))
		var carry := bool(c.get("carry", false))
		var bend := float(c.get("bend", 0.0))
		var rise := float(c.get("rise", 0.0)) * s
		var fall := float(c.get("fall", 0.0)) * s
		var helix := float(c.get("helix", 0.0)) * s
		var helix_c := pos
		var helix_T := T
		var y_prev := 0.0
		for i in n:
			var u := float(i + 1) / float(n)
			# Halve draai, stap, halve draai: zo liggen de gates netjes op een boog
			var half := deg_to_rad(deg / float(n)) * 0.5
			var bhalf := deg_to_rad(bend / float(n)) * 0.5
			for pass_i in 2:
				if axis != "" and half != 0.0:
					var ax := _axis(A, axis)
					var r := Basis(ax, half)
					A = (r * A).orthonormalized()
					if carry:
						T = (r * T).orthonormalized()
				if bhalf != 0.0:
					var rb := Basis(T.x, bhalf)
					T = (rb * T).orthonormalized()
				if pass_i == 0:
					pos += -T.z * step
					var y := rise * 4.0 * u * (1.0 - u) - fall * u
					pos.y += y - y_prev
					y_prev = y
			var gp := pos
			if helix > 0.0:
				var ang := u * TAU
				var travelled := (pos - helix_c).dot(-helix_T.z)
				gp = helix_c + -helix_T.z * travelled \
					+ helix_T.x * (cos(ang) - 1.0) * (helix if mirror else -helix) + helix_T.y * sin(ang) * helix
			# Frame: haaks op de vliegrichting, "boven" = bovenkant van de drone (geprojecteerd)
			var fwd := -T.z
			var up := A.y - fwd * A.y.dot(fwd)
			if up.length() < 0.2:
				up = last_up - fwd * last_up.dot(fwd)
			up = up.normalized()
			last_up = up
			var xf := Transform3D(Basis.looking_at(fwd, up), gp)
			raw.append({xf = xf, att = A, axis = axis})
	# In de arena zetten: start links van de loop-poort, nergens lager dan 1,4 m (× s)
	var min_y := INF
	for g in raw:
		min_y = minf(min_y, (g.xf as Transform3D).origin.y)
	var base := Vector3(START_XZ.x * s, float(def.y) * s, START_XZ.y * s)
	var lift := maxf(0.0, 1.4 * s - (base.y + min_y))
	for g in raw:
		var xf: Transform3D = g.xf
		xf.origin += base + Vector3(0, lift, 0)
		g.xf = xf
		gates.append(g)


static func _axis(A: Basis, axis: String) -> Vector3:
	match axis:
		"x":
			return A.x.normalized()
		"y":
			return A.y.normalized()
		"z":
			return A.z.normalized()
		_:
			return (A.x + A.z).normalized()


# =================================================================== beeld

func _mat(col: Color, a := 1.0) -> StandardMaterial3D:
	var key := col.to_html() + str(a)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, a)
	if a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.transform = Transform3D(rot, pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_visuals() -> void:
	var h := GATE * 0.5 * s
	var t := 0.085 * s
	for i in gates.size():
		var g := gates[i]
		var root := Node3D.new()
		root.transform = g.xf
		add_child(root)
		var frame := Node3D.new()
		root.add_child(frame)
		# Vierkant van 4 balken, met een dikke streep aan de bovenkant (= bovenkant van je drone)
		_box(frame, Vector3(0, h, 0), Vector3(h * 2 + t, t * 2.2, t), _mat(Color.WHITE))
		_box(frame, Vector3(0, -h, 0), Vector3(h * 2 + t, t, t), _mat(Color.WHITE))
		_box(frame, Vector3(-h, 0, 0), Vector3(t, h * 2, t), _mat(Color.WHITE))
		_box(frame, Vector3(h, 0, 0), Vector3(t, h * 2, t), _mat(Color.WHITE))
		g.frame = frame
		# Spookdrone in het midden: de houding die je hier moet hebben
		var ghost := Node3D.new()
		ghost.basis = (g.xf as Transform3D).basis.inverse() * (g.att as Basis)
		root.add_child(ghost)
		var gm := _mat(Color(0.75, 0.95, 1.0), 0.55)
		var gs := 0.42 * s
		_box(ghost, Vector3.ZERO, Vector3(0.5, 0.1, 0.6) * gs, gm)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(ghost, Vector3(sx * 0.42, 0.04, sz * 0.42) * gs, Vector3(0.36, 0.02, 0.36) * gs, gm)
		# Neus (oranje) en bovenkant (geel vinnetje): zo zie je welke kant voor en boven is
		_box(ghost, Vector3(0, 0.02, -0.42) * gs, Vector3(0.18, 0.12, 0.3) * gs, _mat(Color(1.0, 0.5, 0.1), 0.85))
		_box(ghost, Vector3(0, 0.16, 0.05) * gs, Vector3(0.06, 0.24, 0.3) * gs, _mat(Color(1.0, 0.9, 0.2), 0.85))
		g.node = root
		g.ghost = ghost
	# Lichtzuil onder de startgate, zodat je hem vanaf de grond ziet
	_pillar = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1 * s
	cm.bottom_radius = 0.1 * s
	cm.height = 1.0
	_pillar.mesh = cm
	_pillar.material_override = _mat(COL_NEXT.darkened(0.45), 0.14)
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pillar)


func _paint() -> void:
	for i in gates.size():
		var g := gates[i]
		var col: Color
		var a := 1.0
		if i < next_idx:
			col = g.get("state_col", COL_HIT)
			a = 0.35
		elif i == next_idx:
			col = COL_NEXT
		else:
			col = COL_AHEAD
			a = 0.55 if i <= next_idx + 3 else 0.25
		var m := _mat(col, a)
		for b in (g.frame as Node3D).get_children():
			(b as MeshInstance3D).material_override = m
		(g.ghost as Node3D).visible = i >= next_idx and i <= next_idx + 4
	# Zuil onder de volgende gate zolang je nog niet begonnen bent
	_pillar.visible = next_idx == 0
	if next_idx == 0 and not gates.is_empty():
		var p: Vector3 = (gates[0].xf as Transform3D).origin
		var hgt := maxf(0.5, p.y - GATE * 0.5 * s)
		_pillar.scale = Vector3(1, hgt, 1)
		_pillar.position = Vector3(p.x, hgt * 0.5, p.z)


# =================================================================== volgen

func _reset_state() -> void:
	next_idx = 0
	hits = 0
	matched = 0
	_idle = 0.0
	_done_t = -1.0
	_prev_z.clear()
	for g in gates:
		g.erase("state_col")
		_prev_z.append(INF)
	_paint()


func restart(reason := "") -> void:
	var was := next_idx > 0
	_reset_state()
	if was:
		path_reset.emit(reason)


func _physics_process(delta: float) -> void:
	if drone == null or gates.is_empty():
		return
	_t += delta
	# Startgate laten pulseren
	if next_idx < gates.size():
		var pulse := 1.0 + 0.06 * sin(_t * 6.0)
		(gates[next_idx].frame as Node3D).scale = Vector3(pulse, pulse, 1)
	if _done_t >= 0.0:
		_done_t += delta
		if _done_t > 2.0:
			# Barrel roll "both": de volgende run de andere kant op
			if lesson_id == "barrel_roll" and br_dir == "both":
				_br_left = not _br_left
				rebuild()
			else:
				_reset_state()
		return
	var p := drone.global_position
	# Spookdrones krimpen weg als je er vlakbij bent, anders hangen ze vlak voor je camera
	for k in range(next_idx, mini(next_idx + 5, gates.size())):
		var gh := gates[k].ghost as Node3D
		var dd := p.distance_to((gates[k].xf as Transform3D).origin)
		var sc := clampf((dd - 0.5 * s) / (1.4 * s), 0.0, 1.0)
		gh.scale = Vector3.ONE * maxf(sc, 0.001)
	# Kijk naar de volgende paar gates (je mag er één overslaan)
	for k in range(next_idx, mini(next_idx + 3, gates.size())):
		var g := gates[k]
		var xf: Transform3D = g.xf
		var lp := xf.affine_inverse() * p
		var pz := _prev_z[k]
		_prev_z[k] = lp.z
		# Voor de gate ligt +Z (lokaal), erdoor = naar -Z
		if pz == INF or not (pz > 0.0 and lp.z <= 0.0):
			continue
		var lim := GATE * 0.5 * s * 1.35
		if absf(lp.x) > lim * 1.6 or absf(lp.y) > lim * 1.6:
			continue  # ver ernaast: telt niet als langs deze gate
		# Overgeslagen gates = gemist
		for j in range(next_idx, k):
			gates[j].state_col = COL_MISS
			gate_missed.emit(j)
		var inside := absf(lp.x) <= lim and absf(lp.y) <= lim
		if inside:
			hits += 1
			var att: Basis = g.att
			var b := drone.global_transform.basis
			var ok := b.y.normalized().dot(att.y.normalized()) > 0.6 and b.z.normalized().dot(att.z.normalized()) > 0.3
			if ok:
				matched += 1
			g.state_col = COL_HIT if ok else COL_OFF
			if k == 0:
				path_started.emit()
			gate_hit.emit(k, ok)
			Sound.play("ding", 1.0 + 0.04 * k, -8.0)
		else:
			g.state_col = COL_MISS
			gate_missed.emit(k)
		(g.frame as Node3D).scale = Vector3.ONE
		next_idx = k + 1
		_idle = 0.0
		_paint()
		if next_idx >= gates.size():
			_done_t = 0.0
			path_done.emit(hits, matched, gates.size())
		break
	# Halverwege afgehaakt? Na een tijdje opnieuw vanaf de start.
	if next_idx > 0 and next_idx < gates.size():
		_idle += delta
		var far := p.distance_to((gates[next_idx].xf as Transform3D).origin) > 14.0 * s
		if _idle > 6.0 or far:
			restart("far" if far else "slow")


## De houding-as van de volgende gate (voor tips van de coach).
func next_axis() -> String:
	if next_idx < gates.size():
		return String(gates[next_idx].axis)
	return ""


func start_position() -> Vector3:
	return (gates[0].xf as Transform3D).origin if not gates.is_empty() else Vector3.ZERO
