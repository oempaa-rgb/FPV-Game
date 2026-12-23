class_name FlightExtras
extends Node
## Extra's tijdens het vliegen, gebaseerd op hoe echte FPV werkt:
##
## * Videoverbinding – analoog (beeld wordt geleidelijk ruizig/sneeuw bij afstand, achter
##   muren en bij een crash) of digitaal HD (blijft scherp, dan ineens blokjes en haperen).
## * Proximity – laag en snel langs muren/vloer/plafond scheren geeft doorlopend punten.
## * Krappe gaps – hoe kleiner de opening t.o.v. je drone, hoe meer punten (Tight / Needle).
## * Ghost – je beste run vliegt als doorzichtige drone met je mee (zoals een DVR-ghost).

var session: FlightSession
var drone: Drone
var level: Level
var hud: HUD
var shader: ShaderMaterial

# --- videolink
var link_mode: int = 2  # 0 schoon, 1 analoog, 2 HD
var loss: float = 0.0
var link_quality: float = 1.0  # 0..1 (voor OSD: LQ / RSSI)
var _crash_burst: float = 0.0
var _obstructed: float = 0.0
var _ray_t: float = 0.0
var _pilot := Vector3.ZERO

# --- proximity
var _prox_t: float = 0.0
var _prox_hold: float = 0.0
var prox_active: bool = false

# --- ghost
const GHOST_HZ := 20.0
var _rec_pos := PackedVector3Array()
var _rec_rot := PackedVector4Array()
var _rec_t: float = 0.0
var _recording: bool = false
var _run_clock: float = 0.0
var _ghost: Node3D
var _ghost_pos := PackedVector3Array()
var _ghost_rot := PackedVector4Array()
var _ghost_label: Label3D


## Videoverbinding opnieuw instellen (na een wijziging in het pauzemenu).
func apply_link_setting() -> void:
	link_mode = {"clean": 0, "analog": 1, "hd": 2}.get(GameState.video_link, 2)
	shader.set_shader_parameter("link_mode", link_mode)
	hud.link_mode = link_mode


func setup(s: FlightSession) -> void:
	session = s
	drone = s.drone
	level = s.level
	hud = s.hud
	shader = s.view_container.material as ShaderMaterial
	link_mode = {"clean": 0, "analog": 1, "hd": 2}.get(GameState.video_link, 2)
	shader.set_shader_parameter("link_mode", link_mode)
	_pilot = level.spawn_transform.origin + Vector3(0, 1.5 * level.s, 2.0 * level.s)
	drone.crashed.connect(func(impact: float) -> void:
		_crash_burst = clampf(impact / maxf(drone.build.size_m() * 40.0, 1.0), 0.4, 1.0))
	drone.armed_changed.connect(func(on: bool) -> void:
		if on and not _recording and _rec_pos.is_empty():
			_recording = true)
	if GameState.ghost_enabled and (not session.free_mode or session.race_mode):
		_load_ghost()


## Reset/herstart: ghost weer vanaf het begin laten meevliegen en de opname opnieuw starten
## (begint vanzelf zodra je weer armt).
func restart_run() -> void:
	_recording = false
	_run_clock = 0.0
	_rec_t = 0.0
	_rec_pos.clear()
	_rec_rot.clear()
	if _ghost != null:
		_ghost.visible = true


func _ghost_key() -> String:
	return "%s%s" % [session.level_def.id, "_race" if session.race_mode else ""]


func _physics_process(delta: float) -> void:
	if session == null or session.done:
		return
	_update_link(delta)
	_update_proximity(delta)
	_update_ghost(delta)


# ------------------------------------------------------------------ videolink

func _update_link(delta: float) -> void:
	var s := level.s
	var p := drone.global_position
	# Obstructie: zit er dichtbij iets tussen jou en de piloot? (dichtbij = binnen ~14 m)
	_ray_t -= delta
	if _ray_t <= 0.0:
		_ray_t = 0.15
		var to_pilot := _pilot - p
		var look := to_pilot.normalized() * minf(to_pilot.length(), 14.0 * s)
		var q := PhysicsRayQueryParameters3D.create(p, p + look)
		q.exclude = [drone.get_rid()]
		var hit := drone.get_world_3d().direct_space_state.intersect_ray(q)
		var target := 0.0
		if not hit.is_empty():
			# Hoe dikker/dichterbij de muur, hoe meer storing
			target = 0.45 if p.distance_to(hit.position) < 3.0 * s else 0.3
		# In de lineaire levels "loop je mee" met je drone: minder storing
		_obstructed = target * (1.0 if session.free_mode else 0.55)
	# Afstand telt alleen in de vrije maps (daar sta je als piloot op één plek).
	var dist_loss := 0.0
	if session.free_mode:
		dist_loss = clampf((p.distance_to(_pilot) / s - float(session.level_def.get("link_range", 170.0))) / 320.0, 0.0, 0.35)
	_crash_burst = maxf(0.0, _crash_burst - delta * 1.6)
	var target_loss := clampf(dist_loss + _obstructed + _crash_burst, 0.0, 1.0)
	loss = lerpf(loss, target_loss, clampf(delta * 6.0, 0.0, 1.0))
	link_quality = 1.0 - loss
	if link_mode > 0:
		shader.set_shader_parameter("link_loss", loss)
	hud.link_quality = link_quality
	hud.link_mode = link_mode


# ------------------------------------------------------------------ proximity

func _update_proximity(delta: float) -> void:
	if not drone.armed:
		return
	var sz := drone.build.size_m()
	var spd := drone.linear_velocity.length()
	if spd < sz * 25.0:
		_prox_hold = maxf(0.0, _prox_hold - delta)
		prox_active = false
		return
	_prox_t -= delta
	if _prox_t <= 0.0:
		_prox_t = 0.05
		var space := drone.get_world_3d().direct_space_state
		var b := drone.global_basis
		var reach := maxf(sz * 3.5, 0.12 * level.s)
		var close := false
		for dir: Vector3 in [-b.y, b.y, b.x, -b.x, Vector3.DOWN]:
			var q := PhysicsRayQueryParameters3D.create(drone.global_position, drone.global_position + dir * reach)
			q.exclude = [drone.get_rid()]
			if not space.intersect_ray(q).is_empty():
				close = true
				break
		prox_active = close
	if prox_active:
		_prox_hold += delta
		if _prox_hold > 0.35:
			session.combo.add_continuous("Proximity", 260.0 * delta * clampf(spd / (sz * 60.0), 0.6, 2.0))
	else:
		_prox_hold = maxf(0.0, _prox_hold - delta * 2.0)


## Bonus voor krappe gaps. Geeft extra punten terug (0 = niet krap).
func tight_bonus(points: int) -> int:
	var r := GapZone.last_ratio
	var extra := 0
	if r < 3.0:
		extra = points
		hud.add_feed("🧵 NEEDLE THREADER  ×2")
		session.combo.add_trick("Needle Threader", points)
	elif r < 5.0:
		extra = points / 2
		session.combo.add_trick("Tight Gap", extra)
	elif GapZone.last_offset > 0.78:
		extra = points / 3
		session.combo.add_trick("Close Shave", extra)
	return extra


# ------------------------------------------------------------------ ghost

func _update_ghost(delta: float) -> void:
	if not _recording:
		return
	_run_clock += delta
	_rec_t -= delta
	if _rec_t <= 0.0:
		_rec_t += 1.0 / GHOST_HZ
		_rec_pos.append(drone.global_position)
		var q := drone.global_basis.get_rotation_quaternion()
		_rec_rot.append(Vector4(q.x, q.y, q.z, q.w))
	if _ghost != null and _ghost_pos.size() > 1:
		var f := _run_clock * GHOST_HZ
		var i := int(f)
		if i >= _ghost_pos.size() - 1:
			_ghost.visible = false
			return
		var a := f - i
		var r0: Vector4 = _ghost_rot[i]
		var r1: Vector4 = _ghost_rot[i + 1]
		var qa := Quaternion(r0.x, r0.y, r0.z, r0.w)
		var qb := Quaternion(r1.x, r1.y, r1.z, r1.w)
		_ghost.global_transform = Transform3D(Basis(qa.slerp(qb, a)), _ghost_pos[i].lerp(_ghost_pos[i + 1], a))
		var lv := session.level
		var ahead := lv.progress(_ghost.global_position) > lv.progress(drone.global_position)
		_ghost_label.modulate = Color(1.0, 0.5, 0.4) if ahead else Color(0.5, 1.0, 0.6)


func _ghost_path(key: String) -> String:
	# v2: levels hebben sinds de bochten-update een andere route; oude ghosts passen niet meer.
	var v := "" if session.free_mode else "_v2"
	return "user://ghost_%s%s.dat" % [key.validate_filename(), v]


func _load_ghost() -> void:
	var path := _ghost_path(_ghost_key())
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var data: Variant = f.get_var()
	if not (data is Dictionary):
		return
	_ghost_pos = data.get("pos", PackedVector3Array())
	_ghost_rot = data.get("rot", PackedVector4Array())
	if _ghost_pos.size() < 2:
		return
	_ghost = Node3D.new()
	var sz := drone.build.size_m()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.9, 1.0, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.3, 0.8, 1.0)
	m.emission_energy_multiplier = 1.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 2:
		var arm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sz * 1.1, sz * 0.06, sz * 0.12)
		bm.material = m
		arm.mesh = bm
		arm.rotation.y = PI * 0.25 + k * PI * 0.5
		_ghost.add_child(arm)
	for k in 4:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.outer_radius = sz * 0.3
		tm.inner_radius = sz * 0.26
		tm.material = m
		ring.mesh = tm
		var a := PI * 0.25 + k * PI * 0.5
		ring.position = Vector3(cos(a), 0, sin(a)) * sz * 0.48
		_ghost.add_child(ring)
	_ghost_label = Label3D.new()
	_ghost_label.text = "GHOST  " + str(data.get("label", ""))
	_ghost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ghost_label.no_depth_test = true
	_ghost_label.fixed_size = true
	_ghost_label.pixel_size = 0.0012
	_ghost_label.font_size = 28
	_ghost_label.position = Vector3(0, sz * 0.8, 0)
	_ghost.add_child(_ghost_label)
	level.add_child(_ghost)
	_ghost.global_position = _ghost_pos[0]
	hud.add_feed("Ghost: your best run flies along (%s)" % str(data.get("label", "")))


## Aan het eind van een run: is dit een nieuwe beste? Dan opslaan als ghost.
func finish_run(result: Dictionary) -> void:
	if _rec_pos.size() < 10 or (session.free_mode and not session.race_mode):
		return
	var key := _ghost_key()
	var better := false
	var label := ""
	var path := _ghost_path(key)
	var old: Dictionary = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var d: Variant = f.get_var()
			if d is Dictionary:
				old = d
	if session.race_mode:
		var t: float = result.get("race_time", 0.0)
		if not result.get("race_done", false):
			return
		better = old.is_empty() or t < float(old.get("value", 1e9))
		label = "%.2fs" % t
		if better:
			old = {"value": t}
	else:
		var sc: int = result.get("score", 0)
		better = old.is_empty() or sc > int(old.get("value", -1))
		label = "%d pts" % sc
		if better:
			old = {"value": sc}
	if not better:
		return
	old["pos"] = _rec_pos
	old["rot"] = _rec_rot
	old["label"] = label
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w != null:
		w.store_var(old)
		result["new_ghost"] = true
